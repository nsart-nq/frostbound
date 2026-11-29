--!strict
-- Build-book structures made from parts. Used by the server (real buildings)
-- and the client (transparent placement ghost). Origin = ground centre.

local Structures = {}

local WOOD = Color3.fromRGB(110, 78, 50)
local WOOD2 = Color3.fromRGB(128, 92, 60)
local STONE = Color3.fromRGB(110, 108, 104)
local HIDE = Color3.fromRGB(140, 100, 66)

local function part(model: Model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end
Structures.part = part

-- A log (cylinder) between two points relative to the structure origin
local function log(model: Model, origin: CFrame, a: Vector3, b: Vector3, r: number, color: Color3?)
	local wa = origin:PointToWorldSpace(a)
	local wb = origin:PointToWorldSpace(b)
	local len = (wb - wa).Magnitude
	local cf = CFrame.lookAt((wa + wb) / 2, wb) * CFrame.Angles(0, math.pi / 2, 0)
	local c = color or (if math.random() < 0.5 then WOOD else WOOD2)
	part(model, Vector3.new(len, r * 2, r * 2), cf, c, Enum.Material.Wood, Enum.PartType.Cylinder)
end
Structures.log = log

local function box(model: Model, origin: CFrame, center: Vector3, size: Vector3, color: Color3, material: Enum.Material, rot: CFrame?): BasePart
	return part(model, size, origin * CFrame.new(center) * (rot or CFrame.identity), color, material)
end

local builders: { [string]: (Model, CFrame) -> () } = {}

builders.campfire = function(m, o)
	for i = 0, 8 do
		local a = math.pi * 2 * i / 9
		part(m, Vector3.new(0.9, 0.7, 0.8), o * CFrame.new(math.cos(a) * 1.7, 0.3, math.sin(a) * 1.7) * CFrame.Angles(0, a, 0.2), STONE, Enum.Material.Slate)
	end
	for i = 0, 5 do
		local a = math.pi * 2 * i / 6
		log(m, o, Vector3.new(math.cos(a) * 1.1, 0, math.sin(a) * 1.1), Vector3.new(0, 1.6, 0), 0.12)
	end
	local fire = part(m, Vector3.new(0.6, 0.6, 0.6), o * CFrame.new(0, 0.5, 0), Color3.new(0, 0, 0), Enum.Material.Wood)
	fire.Transparency = 1
	fire.Name = "FireSpot"
end
builders.big_fire = function(m, o)
	for i = 0, 13 do
		local a = math.pi * 2 * i / 14
		part(m, Vector3.new(1.2, 0.9, 1.1), o * CFrame.new(math.cos(a) * 2.6, 0.4, math.sin(a) * 2.6) * CFrame.Angles(0, a, 0.2), STONE, Enum.Material.Slate)
	end
	for i = 0, 7 do
		local a = math.pi * 2 * i / 8
		log(m, o, Vector3.new(math.cos(a) * 1.8, 0, math.sin(a) * 1.8), Vector3.new(0, 2.4, 0), 0.2)
	end
	local fire = part(m, Vector3.new(1, 1, 1), o * CFrame.new(0, 0.6, 0), Color3.new(0, 0, 0), Enum.Material.Wood)
	fire.Transparency = 1
	fire.Name = "FireSpot"
end
builders.lean_to = function(m, o)
	for _, x in { -4.0, 4.0 } do
		log(m, o, Vector3.new(x, 0, 3.2), Vector3.new(x, 6.2, -0.5), 0.3)
		log(m, o, Vector3.new(x, 0, -3.4), Vector3.new(x, 6.2, -0.5), 0.3)
	end
	log(m, o, Vector3.new(-4.6, 6.1, -0.5), Vector3.new(4.6, 6.1, -0.5), 0.35)
	for i = 0, 10 do
		local x = -3.8 + i * 0.76
		log(m, o, Vector3.new(x, 0.1, 3.3), Vector3.new(x, 6.1, -0.4), 0.18, Color3.fromRGB(86, 104, 52))
	end
end
builders.log_cabin = function(m, o)
	local h = 0
	for row = 0, 7 do
		local y = 0.6 + row * 1.15
		local off = if row % 2 == 0 then 0 else 0.4
		log(m, o, Vector3.new(-7.6, y, -7 - off), Vector3.new(7.6, y, -7 - off), 0.6)
		log(m, o, Vector3.new(-7 - off, y + 0.55, -7.6), Vector3.new(-7 - off, y + 0.55, 7.6), 0.6)
		log(m, o, Vector3.new(7 + off, y + 0.55, -7.6), Vector3.new(7 + off, y + 0.55, 7.6), 0.6)
		if row > 5 then
			log(m, o, Vector3.new(-7.6, y, 7 + off), Vector3.new(7.6, y, 7 + off), 0.6)
		else
			log(m, o, Vector3.new(-7.6, y, 7 + off), Vector3.new(-2, y, 7 + off), 0.6)
			log(m, o, Vector3.new(2, y, 7 + off), Vector3.new(7.6, y, 7 + off), 0.6)
		end
		h = y
	end
	for i = 0, 11 do
		local z = -8 + i * 1.45
		log(m, o, Vector3.new(-8.8, h + 0.8, z), Vector3.new(0, h + 4.6, z), 0.5)
		log(m, o, Vector3.new(8.8, h + 0.8, z), Vector3.new(0, h + 4.6, z), 0.5)
	end
end
builders.log_wall = function(m, o)
	for row = 0, 5 do
		log(m, o, Vector3.new(-6, 0.65 + row * 1.25, 0), Vector3.new(6, 0.65 + row * 1.25, 0), 0.62)
	end
end
builders.log_floor = function(m, o)
	for i = 0, 9 do
		local z = -5.4 + i * 1.2
		log(m, o, Vector3.new(-6, 0.9, z), Vector3.new(6, 0.9, z), 0.6)
	end
	log(m, o, Vector3.new(-5.4, 0.3, -6), Vector3.new(-5.4, 0.3, 6), 0.6)
	log(m, o, Vector3.new(5.4, 0.3, -6), Vector3.new(5.4, 0.3, 6), 0.6)
end
builders.bed = function(m, o)
	log(m, o, Vector3.new(-1.6, 0.6, -3.1), Vector3.new(-1.6, 0.6, 3.1), 0.4)
	log(m, o, Vector3.new(1.6, 0.6, -3.1), Vector3.new(1.6, 0.6, 3.1), 0.4)
	log(m, o, Vector3.new(-1.8, 1.4, 3.1), Vector3.new(1.8, 1.4, 3.1), 0.3)
	box(m, o, Vector3.new(0, 1.1, 0), Vector3.new(3.1, 0.4, 5.8), HIDE, Enum.Material.Fabric)
	box(m, o, Vector3.new(0, 1.4, -2.2), Vector3.new(2, 0.3, 1), Color3.fromRGB(200, 185, 160), Enum.Material.Fabric)
end
builders.leaf_bed = function(m, o)
	log(m, o, Vector3.new(-1.8, 0.25, -3.3), Vector3.new(-1.8, 0.25, 3.3), 0.25)
	log(m, o, Vector3.new(1.8, 0.25, -3.3), Vector3.new(1.8, 0.25, 3.3), 0.25)
	box(m, o, Vector3.new(0, 0.35, 0), Vector3.new(3.2, 0.4, 6.4), Color3.fromRGB(92, 110, 46), Enum.Material.Grass)
end
builders.storage_box = function(m, o)
	box(m, o, Vector3.new(0, 1.2, 0), Vector3.new(3.6, 2.4, 2.4), WOOD2, Enum.Material.WoodPlanks)
	box(m, o, Vector3.new(0, 2.45, 0), Vector3.new(3.8, 0.2, 2.6), WOOD, Enum.Material.WoodPlanks)
end
builders.chair = function(m, o)
	for _, p in { Vector3.new(-0.9, 0, -0.9), Vector3.new(0.9, 0, -0.9), Vector3.new(-0.9, 0, 0.9), Vector3.new(0.9, 0, 0.9) } do
		log(m, o, p, p + Vector3.new(0, 1.4, 0), 0.12)
	end
	box(m, o, Vector3.new(0, 1.45, 0), Vector3.new(2.1, 0.2, 2.1), WOOD2, Enum.Material.WoodPlanks)
	box(m, o, Vector3.new(0, 2.5, 1.0), Vector3.new(2.1, 2, 0.2), WOOD2, Enum.Material.WoodPlanks)
end
builders.drying_rack = function(m, o)
	for _, x in { -2.6, 2.6 } do
		log(m, o, Vector3.new(x, 0, -1.1), Vector3.new(x, 4.6, 0), 0.15)
		log(m, o, Vector3.new(x, 0, 1.1), Vector3.new(x, 4.6, 0), 0.15)
	end
	log(m, o, Vector3.new(-2.9, 4.5, 0), Vector3.new(2.9, 4.5, 0), 0.15)
	log(m, o, Vector3.new(-2.9, 3.0, 0), Vector3.new(2.9, 3.0, 0), 0.12)
end
builders.rain_collector = function(m, o)
	for i = 0, 3 do
		local a = math.pi * 2 * i / 4 + 0.78
		log(m, o, Vector3.new(math.cos(a) * 1.6, 0, math.sin(a) * 1.6), Vector3.new(math.cos(a) * 1.2, 3.5, math.sin(a) * 1.2), 0.12)
	end
	box(m, o, Vector3.new(0, 3.5, 0), Vector3.new(3.2, 0.3, 3.2), HIDE, Enum.Material.Fabric)
	part(m, Vector3.new(0.8, 1.6, 1.6), o * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.pi / 2), WOOD, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
end
builders.solar_lamp = function(m, o)
	box(m, o, Vector3.new(0, 3, 0), Vector3.new(0.25, 6, 0.25), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
	box(m, o, Vector3.new(0, 6.1, 0), Vector3.new(2.2, 0.12, 1.4), Color3.fromRGB(20, 30, 70), Enum.Material.Glass, CFrame.Angles(math.rad(25), 0, 0))
	local bulb = part(m, Vector3.new(0.6, 0.6, 0.6), o * CFrame.new(0, 5.4, 0.6), Color3.fromRGB(255, 235, 190), Enum.Material.Neon, Enum.PartType.Ball)
	bulb.Name = "Bulb"
end
builders.spike_wall = function(m, o)
	for i = 0, 10 do
		local x = -5.6 + i * 1.12
		log(m, o, Vector3.new(x, -0.5, 0), Vector3.new(x, 5.6 + (i % 2) * 0.6, 0.8), 0.35)
	end
	log(m, o, Vector3.new(-6, 2, 0.15), Vector3.new(6, 2, 0.15), 0.3)
end

function Structures.has(id: string): boolean
	return builders[id] ~= nil
end

-- Build a structure model at cf. Ghost = transparent, non-colliding preview.
function Structures.build(id: string, cf: CFrame, ghost: boolean): Model
	local m = Instance.new("Model")
	m.Name = id
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.Size = Vector3.new(1, 1, 1)
	root.CFrame = cf
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = m
	m.PrimaryPart = root
	local b = builders[id]
	if b then
		b(m, cf)
	end
	if ghost then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CastShadow = false
				if d ~= root then
					d.Transparency = 0.55
					d.Material = Enum.Material.SmoothPlastic
					d.Color = Color3.fromRGB(150, 210, 255)
				end
			end
		end
	end
	return m
end

return Structures
