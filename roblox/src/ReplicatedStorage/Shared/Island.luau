--!strict
-- The island: same layout as the Godot version (snowy ridge in the north,
-- lake, clearings, beach in the south with the shipwreck). 1 metre = 1 stud.
-- Shared by server (terrain, forest, landmarks) and client (map).

local Noise = require(script.Parent.Noise)

local Island = {}

Island.SIZE = 2048
Island.HALF = 1024
Island.SNOW_LINE = 235
Island.ISLAND_C = Vector2.new(0, -60)
Island.PEAK_POS = Vector2.new(-30, -440)
Island.RIDGE_A = Vector2.new(-400, -390)
Island.RIDGE_B = Vector2.new(470, -480)
Island.LAKE_POS = Vector2.new(-420, 170)
Island.LAKE_R = 105
Island.SHIP_X = 140
Island.CLEARINGS = { Vector3.new(330, 250, 95), Vector3.new(-170, -40, 75) } -- x, z, radius

local SEED = 4711
local nHills = Noise.new(SEED, 0.0023, 4)
local nDetail = Noise.new(SEED + 1, 0.03, 3)
local nRidge = Noise.new(SEED + 2, 0.0045, 5)
local nCoast = Noise.new(SEED + 3, 0.004, 3)
local nForest = Noise.new(SEED + 4, 0.006, 3)
Island.detailNoise = nDetail

local flatZones: { { pos: Vector2, r: number, h: number } } = {}
Island.lakeY = 30.0
Island.places = {} :: { [string]: Vector3 }

local function smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
Island.smoothstep = smoothstep

local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

function Island.coastRadius(p: Vector2): number
	local c = p - Island.ISLAND_C
	local ang = math.atan2(c.Y, c.X)
	return 850 + nCoast:fbm(math.cos(ang) * 260, math.sin(ang) * 260) * 170
end

function Island.baseHeight(x: number, z: number): number
	local p = Vector2.new(x, z)
	local dist = (p - Island.ISLAND_C).Magnitude
	local s = (Island.coastRadius(p) - dist) / 170
	local hills = nHills:fbm(x, z) * 0.5 + 0.5
	hills = hills * hills * 46
	local h: number
	if s < 0 then
		h = 0.5 + math.max(s, -1) * 30
	else
		local inland = smoothstep(0, 1, math.min(s, 1))
		h = 0.5 + math.min(s, 1) * 5 + (hills + 8) * inland + math.max(s - 1, 0) * 6
	end
	h += nDetail:fbm(x, z) * 1.2 * math.clamp(s * 4, 0, 1)
	local md = segDist(p, Island.RIDGE_A, Island.RIDGE_B)
	local t = math.clamp(1 - md / 560, 0, 1)
	local ridge = nRidge:ridged(x, z) * 0.5 + 0.5
	local mh = 250 * t ^ 2.1 + ridge * 130 * t * t
	local dp = (p - Island.PEAK_POS).Magnitude
	local pk = math.clamp(1 - dp / 340, 0, 1)
	mh += 190 * pk * pk * pk
	return h + mh
end

function Island.height(x: number, z: number): number
	local h = Island.baseHeight(x, z)
	local p = Vector2.new(x, z)
	local ld = (p - Island.LAKE_POS).Magnitude
	local R = Island.LAKE_R
	if ld < R * 1.4 then
		local bowl = Island.lakeY - 7 + 8.5 * (ld / R) ^ 2
		local w = smoothstep(R * 1.4, R * 0.7, ld)
		h = h + (math.min(h, bowl) - h) * w
	end
	for _, c in Island.CLEARINGS do
		local cd = (p - Vector2.new(c.X, c.Y)).Magnitude
		if cd < c.Z then
			local w2 = smoothstep(c.Z, c.Z * 0.3, cd) * 0.75
			h = h + (Island.baseHeight(c.X, c.Y) - h) * w2
		end
	end
	for _, fz in flatZones do
		local fd = (p - fz.pos).Magnitude
		if fd < fz.r then
			local w3 = smoothstep(fz.r, fz.r * 0.45, fd)
			h = h + (fz.h - h) * w3
		end
	end
	return h
end

local function addFlat(pos: Vector2, r: number, offset: number?): number
	local h = Island.height(pos.X, pos.Y) + (offset or 0)
	table.insert(flatZones, { pos = pos, r = r, h = h })
	return h
end

function Island.isLake(x: number, z: number): boolean
	return (Vector2.new(x, z) - Island.LAKE_POS).Magnitude < Island.LAKE_R * 1.3 and Island.height(x, z) < Island.lakeY
end

function Island.forestDensity(x: number, z: number): number
	local f = nForest:fbm(x, z) * 0.5 + 0.5
	f = smoothstep(0.3, 0.62, f)
	local p = Vector2.new(x, z)
	for _, c in Island.CLEARINGS do
		f *= smoothstep(c.Z * 0.75, c.Z * 1.15, (p - Vector2.new(c.X, c.Y)).Magnitude)
	end
	for _, fz in flatZones do
		f *= smoothstep(fz.r * 1.0, fz.r * 1.7, (p - fz.pos).Magnitude)
	end
	f *= smoothstep(Island.LAKE_R * 1.0, Island.LAKE_R * 1.35, (p - Island.LAKE_POS).Magnitude)
	return f
end

function Island.nearPlace(x: number, z: number, extra: number): boolean
	local p = Vector2.new(x, z)
	for _, fz in flatZones do
		if (p - fz.pos).Magnitude < fz.r * extra then
			return true
		end
	end
	return false
end

-- Plan landmark positions exactly like the Godot version
function Island.init()
	if Island.places.ship then
		return
	end
	local rim = math.huge
	for i = 0, 47 do
		local a = math.pi * 2 * i / 48
		rim = math.min(rim, Island.baseHeight(Island.LAKE_POS.X + math.cos(a) * Island.LAKE_R * 1.15, Island.LAKE_POS.Y + math.sin(a) * Island.LAKE_R * 1.15))
	end
	Island.lakeY = rim - 1.2
	local z = 300
	while z < 1100 and Island.baseHeight(Island.SHIP_X, z) > -1.2 do
		z += 2
	end
	Island.places.ship = Vector3.new(Island.SHIP_X, 0, z)
	local beachZ = z - 30
	addFlat(Vector2.new(Island.SHIP_X - 10, beachZ - 10), 45)
	Island.places.beach = Vector3.new(Island.SHIP_X - 10, 0, beachZ - 10)
	local peak = Vector3.new(Island.PEAK_POS.X, Island.baseHeight(Island.PEAK_POS.X, Island.PEAK_POS.Y), Island.PEAK_POS.Y)
	for i = 0, 399 do
		local a = i * 2.39996
		local r = math.sqrt(i) * 8
		local px, pz = Island.PEAK_POS.X + math.cos(a) * r, Island.PEAK_POS.Y + math.sin(a) * r
		local ph = Island.baseHeight(px, pz)
		if ph > peak.Y then
			peak = Vector3.new(px, ph, pz)
		end
	end
	Island.places.peak = peak
	local tp = Vector2.new(610, -420)
	Island.places.temple = Vector3.new(tp.X, addFlat(tp, 46, 1), tp.Y)
	local pp = Vector2.new(560, 160)
	Island.places.plane = Vector3.new(pp.X, addFlat(pp, 26), pp.Y)
	local cp = Vector2.new(-610, -130)
	Island.places.camp = Vector3.new(cp.X, addFlat(cp, 34), cp.Y)
	local cz, cx = -120, -150
	while cz > -520 and Island.baseHeight(cx, cz) < 135 do
		cz -= 2
	end
	local cv = Vector2.new(cx, cz + 4)
	Island.places.cave = Vector3.new(cv.X, addFlat(cv, 13), cv.Y)
	local hz = -150
	while hz > -560 and Island.baseHeight(90, hz) < 175 do
		hz -= 2
	end
	local hv = Vector2.new(90, hz + 10)
	Island.places.hangar = Vector3.new(hv.X, addFlat(hv, 26), hv.Y)
	local kb = Vector2.new(-440, 36)
	Island.places.cabin = Vector3.new(kb.X, addFlat(kb, 16, 0.3), kb.Y)
	-- final heights for beach (after flattening)
	local b = Island.places.beach
	Island.places.beach = Vector3.new(b.X, Island.height(b.X, b.Z), b.Z)
end

return Island
