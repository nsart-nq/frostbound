--!nonstrict
-- A small Roblox engine simulator for headless tests of Frostbound – Roblox Edition.
-- Datatypes, Instances validated against the real class database (unknown
-- properties/methods and wrong value types raise errors like in Roblox),
-- signals, a virtual-time task scheduler, RemoteEvents, TweenService, DataStores,
-- terrain voxel checks, raycasts against the island height field and GUI stubs.
local DB = require("./out/classdb")
local SOURCES = require("./out/sources")

local M = {}
M.errors = {}
M.warnings = {}
M.log = {}
M.now = 0
M.stats = { voxels = 0, writeVoxels = 0, instances = 0 }

local function report(kind, msg)
	local list = if kind == "error" then M.errors else M.warnings
	table.insert(list, msg)
	if #list <= 60 then
		print(("[%s t=%.1f] %s"):format(kind, M.now, msg))
	end
end
M.report = report

-- ======================================================================== scheduler
local queue = {}
local seq = 0
local cancelled = setmetatable({}, { __mode = "k" })

local function schedule(th, t, ...)
	seq += 1
	table.insert(queue, { t = t, s = seq, th = th, args = table.pack(...) })
end

local function resume(th, ...)
	if cancelled[th] then return end
	if coroutine.status(th) == "dead" then return end
	local ok, err = coroutine.resume(th, ...)
	if not ok then
		report("error", debug.traceback(th, tostring(err)))
	end
end

local task = {}
function task.spawn(f, ...)
	local th = if type(f) == "thread" then f else coroutine.create(f)
	resume(th, ...)
	return th
end
function task.defer(f, ...)
	local th = if type(f) == "thread" then f else coroutine.create(f)
	schedule(th, M.now, ...)
	return th
end
function task.delay(t, f, ...)
	local th = if type(f) == "thread" then f else coroutine.create(f)
	schedule(th, M.now + (t or 0), ...)
	return th
end
function task.wait(t)
	local th = coroutine.running()
	local start = M.now
	schedule(th, M.now + math.max(t or 0, 1 / 60))
	coroutine.yield()
	return M.now - start
end
function task.cancel(th)
	cancelled[th] = true
end
function task.synchronize() end
function task.desynchronize() end
M.task = task

-- run the scheduler until virtual time `untilT` (or until `stop()` returns true)
function M.run(untilT, stop)
	while true do
		if stop and stop() then return true end
		local bi, best = nil, nil
		for i, q in queue do
			if not best or q.t < best.t or (q.t == best.t and q.s < best.s) then
				bi, best = i, q
			end
		end
		if not best or best.t > untilT then
			M.now = math.max(M.now, untilT)
			return false
		end
		table.remove(queue, bi)
		M.now = math.max(M.now, best.t)
		resume(best.th, table.unpack(best.args, 1, best.args.n))
	end
end
function M.runFor(dt, stop)
	return M.run(M.now + dt, stop)
end

-- ======================================================================== typeof
local function mtypeof(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if type(mt) == "table" then
			local t = rawget(mt, "__type")
			if t then return t end
		end
	end
	return typeof(v)
end
M.typeof = mtypeof

-- ======================================================================== Vector3 / Vector2
local V3 = { __type = "Vector3" }
local V3m = {}
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		if m == 0 then return v3(0 / 0, 0 / 0, 0 / 0) end
		return v3(v.X / m, v.Y / m, v.Z / m)
	end
	local f = V3m[k]
	if f then return f end
	error(tostring(k) .. " is not a valid member of Vector3", 2)
end
V3.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
local function isV3(a) return getmetatable(a) == V3 end
V3.__add = function(a, b)
	if not (isV3(a) and isV3(b)) then error("invalid argument to Vector3 +: " .. mtypeof(a) .. ", " .. mtypeof(b), 2) end
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	if not (isV3(a) and isV3(b)) then error("invalid argument to Vector3 -: " .. mtypeof(a) .. ", " .. mtypeof(b), 2) end
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	if isV3(a) and isV3(b) then return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
	error("invalid argument to Vector3 *: " .. mtypeof(a) .. ", " .. mtypeof(b), 2)
end
V3.__div = function(a, b)
	if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end
	if isV3(a) and isV3(b) then return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
	error("invalid argument to Vector3 /", 2)
end
V3.__idiv = function(a, b)
	if type(b) == "number" then return v3(a.X // b, a.Y // b, a.Z // b) end
	return v3(a.X // b.X, a.Y // b.Y, a.Z // b.Z)
end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(a) return ("%g, %g, %g"):format(a.X, a.Y, a.Z) end
function V3m.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V3m.Cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V3m.Lerp(a, b, t) return v3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end
function V3m.Abs(a) return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end
function V3m.Floor(a) return v3(math.floor(a.X), math.floor(a.Y), math.floor(a.Z)) end
function V3m.Ceil(a) return v3(math.ceil(a.X), math.ceil(a.Y), math.ceil(a.Z)) end
function V3m.Sign(a) return v3(math.sign(a.X), math.sign(a.Y), math.sign(a.Z)) end
function V3m.Min(a, b) return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end
function V3m.Max(a, b) return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end
function V3m.FuzzyEq(a, b, eps) return (a - b).Magnitude <= (eps or 1e-5) end
function V3m.Angle(a, b) return math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)) end
local Vector3 = {
	new = function(x, y, z)
		for _, c in { x or 0, y or 0, z or 0 } do
			if type(c) ~= "number" then error("Vector3.new expects numbers, got " .. mtypeof(c), 2) end
		end
		return v3(x, y, z)
	end,
	zero = v3(0, 0, 0), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1),
}

local V2 = { __type = "Vector2" }
local V2m = {}
local function v2(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end
V2.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y) end
	if k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y)
		return v2(v.X / m, v.Y / m)
	end
	local f = V2m[k]
	if f then return f end
	error(tostring(k) .. " is not a valid member of Vector2", 2)
end
V2.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
V2.__add = function(a, b) return v2(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b)
	if getmetatable(a) ~= V2 or getmetatable(b) ~= V2 then error("invalid argument to Vector2 -", 2) end
	return v2(a.X - b.X, a.Y - b.Y)
end
V2.__mul = function(a, b)
	if type(a) == "number" then return v2(a * b.X, a * b.Y) end
	if type(b) == "number" then return v2(a.X * b, a.Y * b) end
	return v2(a.X * b.X, a.Y * b.Y)
end
V2.__div = function(a, b)
	if type(b) == "number" then return v2(a.X / b, a.Y / b) end
	return v2(a.X / b.X, a.Y / b.Y)
end
V2.__unm = function(a) return v2(-a.X, -a.Y) end
V2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
V2.__tostring = function(a) return ("%g, %g"):format(a.X, a.Y) end
function V2m.Dot(a, b) return a.X * b.X + a.Y * b.Y end
function V2m.Lerp(a, b, t) return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
function V2m.Cross(a, b) return a.X * b.Y - a.Y * b.X end
local Vector2 = { new = function(x, y) return v2(x, y) end, zero = v2(0, 0), one = v2(1, 1), xAxis = v2(1, 0), yAxis = v2(0, 1) }

-- ======================================================================== CFrame
local CF = { __type = "CFrame" }
local CFm = {}
-- p = position, r = 3x3 rotation, row major {r00,r01,r02,r10,r11,r12,r20,r21,r22}
local function cf(px, py, pz, r)
	return setmetatable({ px = px, py = py, pz = pz, r = r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, CF)
end
local function isCF(a) return getmetatable(a) == CF end
local function rotmul(a, b)
	return {
		a[1] * b[1] + a[2] * b[4] + a[3] * b[7], a[1] * b[2] + a[2] * b[5] + a[3] * b[8], a[1] * b[3] + a[2] * b[6] + a[3] * b[9],
		a[4] * b[1] + a[5] * b[4] + a[6] * b[7], a[4] * b[2] + a[5] * b[5] + a[6] * b[8], a[4] * b[3] + a[5] * b[6] + a[6] * b[9],
		a[7] * b[1] + a[8] * b[4] + a[9] * b[7], a[7] * b[2] + a[8] * b[5] + a[9] * b[8], a[7] * b[3] + a[8] * b[6] + a[9] * b[9],
	}
end
local function rotvec(r, x, y, z)
	return r[1] * x + r[2] * y + r[3] * z, r[4] * x + r[5] * y + r[6] * z, r[7] * x + r[8] * y + r[9] * z
end
local function transpose(r) return { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] } end
CF.__index = function(c, k)
	if k == "Position" or k == "p" then return v3(c.px, c.py, c.pz) end
	if k == "X" then return c.px end
	if k == "Y" then return c.py end
	if k == "Z" then return c.pz end
	local r = c.r
	if k == "LookVector" then return v3(-r[3], -r[6], -r[9]) end
	if k == "RightVector" or k == "XVector" then return v3(r[1], r[4], r[7]) end
	if k == "UpVector" or k == "YVector" then return v3(r[2], r[5], r[8]) end
	if k == "ZVector" then return v3(r[3], r[6], r[9]) end
	if k == "Rotation" then return cf(0, 0, 0, r) end
	local f = CFm[k]
	if f then return f end
	error(tostring(k) .. " is not a valid member of CFrame", 2)
end
CF.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
CF.__mul = function(a, b)
	if not isCF(a) then error("invalid argument #1 to CFrame * (" .. mtypeof(a) .. ")", 2) end
	if isCF(b) then
		local x, y, z = rotvec(a.r, b.px, b.py, b.pz)
		return cf(a.px + x, a.py + y, a.pz + z, rotmul(a.r, b.r))
	elseif isV3(b) then
		local x, y, z = rotvec(a.r, b.X, b.Y, b.Z)
		return v3(a.px + x, a.py + y, a.pz + z)
	end
	error("invalid argument #2 to CFrame * (" .. mtypeof(b) .. ")", 2)
end
CF.__add = function(a, b)
	if not (isCF(a) and isV3(b)) then error("CFrame + expects (CFrame, Vector3)", 2) end
	return cf(a.px + b.X, a.py + b.Y, a.pz + b.Z, a.r)
end
CF.__sub = function(a, b)
	if not (isCF(a) and isV3(b)) then error("CFrame - expects (CFrame, Vector3)", 2) end
	return cf(a.px - b.X, a.py - b.Y, a.pz - b.Z, a.r)
end
CF.__eq = function(a, b)
	if a.px ~= b.px or a.py ~= b.py or a.pz ~= b.pz then return false end
	for i = 1, 9 do if a.r[i] ~= b.r[i] then return false end end
	return true
end
CF.__tostring = function(c) return ("%g, %g, %g, ..."):format(c.px, c.py, c.pz) end
function CFm.Inverse(c)
	local t = transpose(c.r)
	local x, y, z = rotvec(t, -c.px, -c.py, -c.pz)
	return cf(x, y, z, t)
end
function CFm.Lerp(a, b, t)
	local r = if t < 0.5 then a.r else b.r
	return cf(a.px + (b.px - a.px) * t, a.py + (b.py - a.py) * t, a.pz + (b.pz - a.pz) * t, r)
end
function CFm.PointToWorldSpace(c, v) return c * v end
function CFm.PointToObjectSpace(c, v) return c:Inverse() * v end
function CFm.VectorToWorldSpace(c, v) return v3(rotvec(c.r, v.X, v.Y, v.Z)) end
function CFm.VectorToObjectSpace(c, v) return v3(rotvec(transpose(c.r), v.X, v.Y, v.Z)) end
function CFm.ToWorldSpace(c, o) return c * o end
function CFm.ToObjectSpace(c, o) return c:Inverse() * o end
function CFm.GetComponents(c)
	local r = c.r
	return c.px, c.py, c.pz, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]
end
CFm.components = CFm.GetComponents
function CFm.ToOrientation(c)
	local r = c.r
	local x = math.asin(math.clamp(-r[6], -1, 1))
	local y = math.atan2(r[3], r[9])
	local z = math.atan2(r[4], r[5])
	return x, y, z
end
function CFm.ToEulerAnglesXYZ(c)
	local r = c.r
	local y = math.asin(math.clamp(r[3], -1, 1))
	local x = math.atan2(-r[6], r[9])
	local z = math.atan2(-r[2], r[1])
	return x, y, z
end
function CFm.ToAxisAngle(c)
	return v3(0, 1, 0), select(2, c:ToOrientation())
end
local function rx(a)
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function ry(a)
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rz(a)
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local function lookAt(at, target, up)
	up = up or v3(0, 1, 0)
	local look = target - at
	if look.Magnitude < 1e-9 then return cf(at.X, at.Y, at.Z) end
	look = look.Unit
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then right = look:Cross(v3(0, 0, 1)) end
	right = right.Unit
	local up2 = right:Cross(look)
	return cf(at.X, at.Y, at.Z, { right.X, up2.X, -look.X, right.Y, up2.Y, -look.Y, right.Z, up2.Z, -look.Z })
end
local function checkNum(fn, ...)
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) ~= "number" then error(fn .. ": argument " .. i .. " must be a number, got " .. mtypeof(v), 3) end
	end
end
local CFrame = {
	new = function(...)
		local n = select("#", ...)
		local a, b, c2 = ...
		if n == 0 then return cf(0, 0, 0) end
		if n == 1 then
			if not isV3(a) then error("CFrame.new(Vector3) expected, got " .. mtypeof(a), 2) end
			return cf(a.X, a.Y, a.Z)
		end
		if n == 2 then
			if not (isV3(a) and isV3(b)) then error("CFrame.new(Vector3, Vector3) expected", 2) end
			return lookAt(a, b)
		end
		if n == 3 then
			checkNum("CFrame.new", a, b, c2)
			return cf(a, b, c2)
		end
		if n == 12 then
			local t = { ... }
			checkNum("CFrame.new", ...)
			return cf(t[1], t[2], t[3], { t[4], t[5], t[6], t[7], t[8], t[9], t[10], t[11], t[12] })
		end
		error("invalid number of arguments to CFrame.new: " .. n, 2)
	end,
	lookAt = function(at, target, up)
		if not (isV3(at) and isV3(target)) then error("CFrame.lookAt expects Vector3s", 2) end
		return lookAt(at, target, up)
	end,
	Angles = function(x, y, z)
		checkNum("CFrame.Angles", x, y, z)
		return cf(0, 0, 0, rotmul(rotmul(rx(x), ry(y)), rz(z)))
	end,
	fromOrientation = function(x, y, z)
		checkNum("CFrame.fromOrientation", x, y, z)
		return cf(0, 0, 0, rotmul(rotmul(ry(y), rx(x)), rz(z)))
	end,
	fromAxisAngle = function(axis, a)
		local u = axis.Unit
		local c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
		local x, y, z = u.X, u.Y, u.Z
		return cf(0, 0, 0, { t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c })
	end,
	identity = cf(0, 0, 0),
}
CFrame.fromEulerAnglesXYZ = CFrame.Angles
CFrame.fromEulerAnglesYXZ = CFrame.fromOrientation

-- ======================================================================== small datatypes
local function datatype(name, fields, methods)
	local mt = { __type = name }
	mt.__index = function(_, k)
		if methods and methods[k] then return methods[k] end
		error(tostring(k) .. " is not a valid member of " .. name, 2)
	end
	mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to (" .. name .. ")", 2) end
	return setmetatable(fields, mt), mt
end

local C3mt = { __type = "Color3" }
local C3m = {}
local function c3(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3mt) end
C3mt.__index = function(_, k)
	local f = C3m[k]
	if f then return f end
	error(tostring(k) .. " is not a valid member of Color3", 2)
end
C3mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
C3mt.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
C3mt.__tostring = function(c) return ("%g, %g, %g"):format(c.R, c.G, c.B) end
function C3m.Lerp(a, b, t)
	if getmetatable(b) ~= C3mt then error("Color3:Lerp expects a Color3", 2) end
	return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
function C3m.ToHSV(c)
	local mx, mn = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
	return 0, if mx == 0 then 0 else (mx - mn) / mx, mx
end
function C3m.ToHex(c) return ("%02X%02X%02X"):format(c.R * 255, c.G * 255, c.B * 255) end
local Color3 = {
	new = function(r, g, b)
		checkNum("Color3.new", r or 0, g or 0, b or 0)
		return c3(r or 0, g or 0, b or 0)
	end,
	fromRGB = function(r, g, b)
		checkNum("Color3.fromRGB", r or 0, g or 0, b or 0)
		return c3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
	end,
	fromHSV = function(h, s, v)
		local i = math.floor(h * 6)
		local f = h * 6 - i
		local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
		local m = i % 6
		if m == 0 then return c3(v, t, p) elseif m == 1 then return c3(q, v, p) elseif m == 2 then return c3(p, v, t) elseif m == 3 then return c3(p, q, v) elseif m == 4 then return c3(t, p, v) end
		return c3(v, p, q)
	end,
	fromHex = function(h) return c3(0.5, 0.5, 0.5) end,
}

local UDmt = { __type = "UDim" }
UDmt.__index = function(_, k) error(tostring(k) .. " is not a valid member of UDim", 2) end
UDmt.__add = function(a, b) return setmetatable({ Scale = a.Scale + b.Scale, Offset = a.Offset + b.Offset }, UDmt) end
local function udim(s, o)
	checkNum("UDim.new", s or 0, o or 0)
	return setmetatable({ Scale = s or 0, Offset = o or 0 }, UDmt)
end
local UDim = { new = udim }
local UD2mt = { __type = "UDim2" }
local UD2m = {}
UD2mt.__index = function(u, k)
	if k == "Width" then return u.X end
	if k == "Height" then return u.Y end
	if UD2m[k] then return UD2m[k] end
	error(tostring(k) .. " is not a valid member of UDim2", 2)
end
local function udim2(xs, xo, ys, yo)
	if getmetatable(xs) == UDmt then
		return setmetatable({ X = xs, Y = xo }, UD2mt)
	end
	checkNum("UDim2.new", xs or 0, xo or 0, ys or 0, yo or 0)
	return setmetatable({ X = udim(xs, xo), Y = udim(ys, yo) }, UD2mt)
end
UD2mt.__add = function(a, b) return udim2(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
UD2mt.__sub = function(a, b) return udim2(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end
UD2mt.__eq = function(a, b) return a.X.Scale == b.X.Scale and a.X.Offset == b.X.Offset and a.Y.Scale == b.Y.Scale and a.Y.Offset == b.Y.Offset end
function UD2m.Lerp(a, b, t) return udim2(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t, a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t) end
local UDim2 = {
	new = function(...) return udim2(...) end,
	fromScale = function(x, y) return udim2(x, 0, y, 0) end,
	fromOffset = function(x, y) return udim2(0, x, 0, y) end,
}

local function seqKeypoints(name, kpType, ...)
	local n = select("#", ...)
	local a, b = ...
	local kps
	if n == 1 and type(a) == "table" and getmetatable(a) == nil then
		kps = a
	elseif n >= 1 then
		kps = { { Time = 0, Value = a }, { Time = 1, Value = if n >= 2 then b else a } }
		return kps
	else
		error(name .. ".new: missing arguments", 3)
	end
	if #kps < 2 then error(name .. ": at least 2 keypoints required", 3) end
	if kps[1].Time ~= 0 then error(name .. ": first keypoint must be at time 0", 3) end
	if kps[#kps].Time ~= 1 then error(name .. ": last keypoint must be at time 1", 3) end
	for i = 2, #kps do
		if kps[i].Time < kps[i - 1].Time then error(name .. ": keypoints must be ordered by time", 3) end
		if mtypeof(kps[i]) ~= kpType then error(name .. ": keypoint " .. i .. " is not a " .. kpType, 3) end
	end
	return kps
end
local NumberSequence = {
	new = function(...)
		local first = ...
		if type(first) ~= "table" then checkNum("NumberSequence.new", ...) end
		return (datatype("NumberSequence", { Keypoints = seqKeypoints("NumberSequence", "NumberSequenceKeypoint", ...) }))
	end,
}
local NumberSequenceKeypoint = {
	new = function(t, v, e)
		checkNum("NumberSequenceKeypoint.new", t, v)
		if t < 0 or t > 1 then error("NumberSequenceKeypoint time must be between 0 and 1", 2) end
		return (datatype("NumberSequenceKeypoint", { Time = t, Value = v, Envelope = e or 0 }))
	end,
}
local ColorSequence = {
	new = function(...)
		local first = ...
		if type(first) == "table" and getmetatable(first) == C3mt then
			for i = 1, select("#", ...) do
				if mtypeof(select(i, ...)) ~= "Color3" then error("ColorSequence.new expects Color3 values", 2) end
			end
		end
		return (datatype("ColorSequence", { Keypoints = seqKeypoints("ColorSequence", "ColorSequenceKeypoint", ...) }))
	end,
}
local ColorSequenceKeypoint = {
	new = function(t, c)
		checkNum("ColorSequenceKeypoint.new", t)
		if mtypeof(c) ~= "Color3" then error("ColorSequenceKeypoint.new expects a Color3", 2) end
		return (datatype("ColorSequenceKeypoint", { Time = t, Value = c }))
	end,
}
local NumberRange = {
	new = function(a, b)
		checkNum("NumberRange.new", a, b or a)
		if (b or a) < a then error("NumberRange: invalid range", 2) end
		return (datatype("NumberRange", { Min = a, Max = b or a }))
	end,
}
local Region3 = {
	new = function(a, b)
		if not (isV3(a) and isV3(b)) then error("Region3.new expects two Vector3", 2) end
		local mn, mx = a:Min(b), a:Max(b)
		return (datatype("Region3", { CFrame = CFrame.new((mn + mx) / 2), Size = mx - mn, Min = mn, Max = mx }, {
			ExpandToGrid = function(r, res) return r end,
		}))
	end,
}
local TweenInfo = {
	new = function(time, style, dir, rep, rev, delay)
		if time ~= nil then checkNum("TweenInfo.new", time) end
		return (datatype("TweenInfo", { Time = time or 1, EasingStyle = style, EasingDirection = dir, RepeatCount = rep or 0, Reverses = rev or false, DelayTime = delay or 0 }))
	end,
}
local function paramsType(name)
	return {
		new = function()
			local t = { FilterType = nil, FilterDescendantsInstances = {}, IgnoreWater = false, CollisionGroup = "Default", RespectCanCollide = false, MaxParts = 0, BruteForceAllSlow = false }
			local mt = { __type = name }
			mt.__index = function(_, k)
				if k == "AddToFilter" then
					return function(self, x) table.insert(self.FilterDescendantsInstances, x) end
				end
				error(tostring(k) .. " is not a valid member of " .. name, 2)
			end
			return setmetatable(t, mt)
		end,
	}
end
local RaycastParams = paramsType("RaycastParams")
local OverlapParams = paramsType("OverlapParams")
local Ray = {
	new = function(o, d) return (datatype("Ray", { Origin = o, Direction = d, Unit = nil })) end,
}

local RNGmt = { __type = "Random" }
local RNGm = {}
RNGmt.__index = RNGm
local function lcg(self)
	self.s = (self.s * 1103515245 + 12345) % 2147483648
	return self.s / 2147483648
end
function RNGm.NextNumber(self, a, b)
	local u = lcg(self)
	if a == nil then return u end
	return a + (b - a) * u
end
function RNGm.NextInteger(self, a, b)
	if type(a) ~= "number" or type(b) ~= "number" then error("Random:NextInteger expects two numbers", 2) end
	if b < a then error("Random:NextInteger: invalid range", 2) end
	return a + math.floor(lcg(self) * (b - a + 1))
end
function RNGm.NextUnitVector(self)
	return v3(self:NextNumber(-1, 1), self:NextNumber(-1, 1), self:NextNumber(-1, 1)).Unit
end
function RNGm.Shuffle(self, t)
	for i = #t, 2, -1 do
		local j = self:NextInteger(1, i)
		t[i], t[j] = t[j], t[i]
	end
end
function RNGm.Clone(self) return setmetatable({ s = self.s }, RNGmt) end
local Random = {
	new = function(seed)
		return setmetatable({ s = math.floor(math.abs(seed or os.clock() * 1e6)) % 2147483647 + 1 }, RNGmt)
	end,
}

-- ======================================================================== Enum
local EnumItemMT = { __type = "EnumItem" }
EnumItemMT.__index = function(e, k)
	if k == "IsA" then return function(self, n) return self.EnumType == n end end
	error(tostring(k) .. " is not a valid member of EnumItem", 2)
end
EnumItemMT.__tostring = function(e) return "Enum." .. e.EnumType .. "." .. e.Name end
local enumCache = {}
local Enum = setmetatable({}, {
	__index = function(_, enumName)
		local items = DB.enums[enumName]
		if not items then error(tostring(enumName) .. " is not a valid member of \"Enums\"", 2) end
		local cached = enumCache[enumName]
		if cached then return cached end
		local values = {}
		for i, n in items do
			values[n] = setmetatable({ Name = n, Value = i - 1, EnumType = enumName }, EnumItemMT)
		end
		local e = setmetatable({}, {
			__type = "Enum",
			__index = function(_, k)
				if k == "GetEnumItems" then
					return function()
						local out = {}
						for _, n in items do table.insert(out, values[n]) end
						return out
					end
				end
				local v = values[k]
				if v then return v end
				error(tostring(k) .. " is not a valid EnumItem of Enum." .. enumName, 2)
			end,
		})
		enumCache[enumName] = e
		return e
	end,
})

-- ======================================================================== signals
local SignalMT = { __type = "RBXScriptSignal" }
local SignalM = {}
SignalMT.__index = SignalM
local ConnMT = { __type = "RBXScriptConnection" }
ConnMT.__index = function(c, k)
	if k == "Disconnect" then
		return function(self)
			if not rawget(self, "Connected") then return end
			rawset(self, "Connected", false)
			local list = rawget(self, "sig").conns
			for i, x in list do
				if x == self then table.remove(list, i) break end
			end
		end
	end
	error(tostring(k) .. " is not a valid member of RBXScriptConnection", 2)
end
local function newSignal(name)
	return setmetatable({ conns = {}, waiting = {}, name = name or "?" }, SignalMT)
end
function SignalM.Connect(self, fn)
	if type(fn) ~= "function" then error("Attempt to connect failed: Passed value is not a function", 2) end
	local c = setmetatable({ fn = fn, Connected = true, sig = self }, ConnMT)
	table.insert(self.conns, c)
	return c
end
SignalM.connect = SignalM.Connect
function SignalM.Once(self, fn)
	local c
	c = self:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end
function SignalM.Wait(self)
	table.insert(self.waiting, coroutine.running())
	return coroutine.yield()
end
function SignalM.ConnectParallel(self, fn) return self:Connect(fn) end
function SignalM.Fire(self, ...)
	for _, c in table.clone(self.conns) do
		if rawget(c, "Connected") then task.spawn(c.fn, ...) end
	end
	local w = self.waiting
	self.waiting = {}
	for _, th in w do task.spawn(th, ...) end
end
function SignalM.DisconnectAll(self)
	for _, c in table.clone(self.conns) do c:Disconnect() end
end
M.newSignal = newSignal

-- ======================================================================== class database helpers
local memo = {}
local function member(class, key)
	local k = class .. "." .. key
	local hit = memo[k]
	if hit ~= nil then return hit end
	local c = class
	local res = false
	while c do
		local d = DB.classes[c]
		if not d then break end
		if d.p[key] then res = { kind = "p", t = d.p[key], owner = c } break end
		if d.m[key] then res = { kind = "m", owner = c } break end
		if d.e[key] then res = { kind = "e", owner = c } break end
		c = d.s
	end
	memo[k] = res
	return res
end
local isaMemo = {}
local function classIsA(class, base)
	local k = class .. ">" .. base
	local hit = isaMemo[k]
	if hit ~= nil then return hit end
	local c = class
	local res = false
	while c do
		if c == base then res = true break end
		local d = DB.classes[c]
		c = d and d.s
	end
	isaMemo[k] = res
	return res
end
M.classIsA = classIsA

-- ======================================================================== instances
local S = setmetatable({}, { __mode = "k" })  -- instance -> state
local InstMT = { __type = "Instance" }
local IMPL = {}  -- class -> { method = fn }
local DEFAULTS = {}
local allParts = setmetatable({}, { __mode = "k" })
local tagged = {}  -- tag -> set
local game  -- DataModel

local function st(i)
	local s = S[i]
	if not s then error("not an Instance", 3) end
	return s
end
M.state = function(i) return S[i] end

local function isInstance(v) return type(v) == "table" and getmetatable(v) == InstMT end
M.isInstance = isInstance

local function fullName(i)
	local parts = {}
	local cur = i
	while cur and cur ~= game do
		table.insert(parts, 1, S[cur].props.Name or S[cur].class)
		cur = S[cur].parent
	end
	return table.concat(parts, ".")
end
M.fullName = fullName

local function sig(i, name)
	local s = st(i)
	local x = s.signals[name]
	if not x then
		x = newSignal(name)
		s.signals[name] = x
	end
	return x
end
M.signal = sig

local function isDescendantOf(i, anc)
	local cur = S[i].parent
	while cur do
		if cur == anc then return true end
		cur = S[cur].parent
	end
	return false
end

local function defaultFor(class, key, t)
	local c = class
	while c do
		local d = DEFAULTS[c]
		if d and d[key] ~= nil then
			local v = d[key]
			if type(v) == "function" then return v() end
			return v
		end
		local cd = DB.classes[c]
		c = cd and cd.s
	end
	local base = t:gsub("%?$", "")
	if base == "number" then return 0 end
	if base == "boolean" then return false end
	if base == "string" or base == "ContentId" or base == "ProtectedString" then return "" end
	if base == "Vector3" then return Vector3.zero end
	if base == "Vector2" then return Vector2.zero end
	if base == "CFrame" then return CFrame.identity end
	if base == "Color3" then return Color3.new(1, 1, 1) end
	if base == "UDim2" then return UDim2.new() end
	if base == "UDim" then return UDim.new() end
	if base == "NumberRange" then return NumberRange.new(0) end
	if base == "NumberSequence" then return NumberSequence.new(0) end
	if base == "ColorSequence" then return ColorSequence.new(Color3.new(1, 1, 1)) end
	if base:sub(1, 4) == "Enum" and DB.enums[base:sub(5)] then
		return Enum[base:sub(5)][DB.enums[base:sub(5)][1]]
	end
	return nil
end

local DATATYPES = { Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, UDim2 = true, UDim = true, NumberRange = true, NumberSequence = true, ColorSequence = true, Rect = true, Font = true, BrickColor = true, PhysicalProperties = true, Ray = true, Region3 = true }

local function checkValue(i, key, t, v)
	local base = t:gsub("%?$", "")
	if v == nil then return end
	local vt = mtypeof(v)
	if base == "number" then
		if vt ~= "number" then error(("Unable to assign property %s. Number expected, got %s"):format(key, vt), 4) end
		if v ~= v then error(("Unable to assign property %s: NaN"):format(key), 4) end
	elseif base == "boolean" then
		if vt ~= "boolean" then error(("Unable to assign property %s. Bool expected, got %s"):format(key, vt), 4) end
	elseif base == "string" or base == "ContentId" or base == "ProtectedString" then
		if vt ~= "string" and vt ~= "number" then error(("Unable to assign property %s. string expected, got %s"):format(key, vt), 4) end
	elseif DATATYPES[base] then
		if vt ~= base then error(("Unable to assign property %s. %s expected, got %s"):format(key, base, vt), 4) end
	elseif base:sub(1, 4) == "Enum" and DB.enums[base:sub(5)] then
		local en = base:sub(5)
		if vt == "EnumItem" then
			if v.EnumType ~= en then error(("Unable to assign property %s. Enum.%s expected, got Enum.%s.%s"):format(key, en, v.EnumType, v.Name), 4) end
		elseif vt == "string" then
			if not table.find(DB.enums[en], v) then error(("Unable to assign property %s: invalid enum name %s"):format(key, v), 4) end
		elseif vt ~= "number" then
			error(("Unable to assign property %s. EnumItem expected, got %s"):format(key, vt), 4)
		end
	elseif DB.classes[base] then
		if not isInstance(v) then error(("Unable to assign property %s. Instance expected, got %s"):format(key, vt), 4) end
		if not classIsA(S[v].class, base) then error(("Unable to assign property %s. %s expected, got %s"):format(key, base, S[v].class), 4) end
	end
end

local function fireChanged(i, key, value)
	local s = S[i]
	local ps = s.propSignals[key]
	if ps then ps:Fire() end
	local ch = s.signals.Changed
	if ch then
		if classIsA(s.class, "ValueBase") then
			if key == "Value" then ch:Fire(value) end
		else
			ch:Fire(key)
		end
	end
end

local setParent
local destroy

InstMT.__index = function(i, key)
	local s = S[i]
	if not s then error("attempt to index a destroyed/unknown object", 2) end
	if key == "Parent" then return s.parent end
	if key == "ClassName" then return s.class end
	if key == "Name" then return s.props.Name or s.class end
	-- implemented methods (walk the class chain)
	local c = s.class
	while c do
		local impl = IMPL[c]
		if impl and impl[key] then return impl[key] end
		local d = DB.classes[c]
		c = d and d.s
	end
	local mem = member(s.class, key)
	if mem then
		if mem.kind == "m" then
			return function(self, ...)
				local warnKey = s.class .. ":" .. key
				if not M.log[warnKey] then
					M.log[warnKey] = true
					report("warn", "unimplemented method " .. warnKey .. " (stubbed)")
				end
				return nil
			end
		elseif mem.kind == "e" then
			return sig(i, key)
		else
			local v = s.props[key]
			if v == nil then
				local getter = s.getters and s.getters[key]
				if getter then return getter(i) end
				v = defaultFor(s.class, key, mem.t)
			end
			return v
		end
	end
	for _, ch in s.children do
		if S[ch].props.Name == key or (S[ch].props.Name == nil and S[ch].class == key) then return ch end
	end
	error(("%s is not a valid member of %s \"%s\""):format(tostring(key), s.class, fullName(i)), 2)
end

InstMT.__newindex = function(i, key, value)
	local s = S[i]
	if not s then error("attempt to modify a destroyed/unknown object", 2) end
	if key == "Parent" then
		if value ~= nil and not isInstance(value) then error("Unable to assign property Parent. Instance expected, got " .. mtypeof(value), 2) end
		setParent(i, value)
		return
	end
	if key == "Name" then
		if type(value) ~= "string" then error("Unable to assign property Name. string expected", 2) end
		s.props.Name = value
		fireChanged(i, key, value)
		return
	end
	local mem = member(s.class, key)
	if not mem or mem.kind ~= "p" then
		error(("%s is not a valid member of %s \"%s\""):format(tostring(key), s.class, fullName(i)), 2)
	end
	checkValue(i, key, mem.t, value)
	local setter = s.setters and s.setters[key]
	if setter then
		setter(i, value)
	else
		s.props[key] = value
	end
	fireChanged(i, key, value)
end
InstMT.__tostring = function(i) return S[i].props.Name or S[i].class end

local humSetters
local function newInstance(class, parent)
	if not DB.classes[class] then error("Unable to create an Instance of type \"" .. tostring(class) .. "\"", 3) end
	local i = setmetatable({}, InstMT)
	S[i] = { class = class, props = {}, children = {}, parent = nil, attrs = {}, tags = {}, signals = {}, propSignals = {}, attrSignals = {} }
	M.stats.instances += 1
	if classIsA(class, "BasePart") then
		allParts[i] = true
		local s = S[i]
		s.getters = {
			Position = function(p) return (S[p].props.CFrame or CFrame.identity).Position end,
			Orientation = function(p)
				local x, y, z = (S[p].props.CFrame or CFrame.identity):ToOrientation()
				return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
			end,
			AssemblyMass = function(p)
				local sz = S[p].props.Size or Vector3.new(4, 1, 2)
				return sz.X * sz.Y * sz.Z * 0.7
			end,
		}
		s.setters = {
			Position = function(p, v)
				local c = S[p].props.CFrame or CFrame.identity
				S[p].props.CFrame = CFrame.new(v) * c.Rotation
			end,
			Orientation = function(p, v)
				local c = S[p].props.CFrame or CFrame.identity
				S[p].props.CFrame = CFrame.new(c.Position) * CFrame.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
			end,
		}
	end
	if class == "Humanoid" then S[i].setters = humSetters end
	if parent ~= nil then setParent(i, parent) end
	return i
end
M.new = newInstance

setParent = function(i, p)
	local s = S[i]
	if s.destroyed then error("The Parent property of " .. (s.props.Name or s.class) .. " is locked, current parent: NULL, new parent " .. (p and tostring(p) or "nil"), 3) end
	if p == i then error("Attempt to set " .. tostring(i) .. " as its own parent", 3) end
	if p and isDescendantOf(p, i) then error("Attempt to set parent of " .. tostring(i) .. " to " .. tostring(p) .. " would result in circular reference", 3) end
	local old = s.parent
	if old == p then return end
	if old then
		local os = S[old]
		for idx, c in os.children do
			if c == i then table.remove(os.children, idx) break end
		end
		if os.signals.ChildRemoved then os.signals.ChildRemoved:Fire(i) end
	end
	s.parent = p
	if p then
		table.insert(S[p].children, i)
		if S[p].signals.ChildAdded then S[p].signals.ChildAdded:Fire(i) end
		local anc = p
		while anc do
			local da = S[anc].signals.DescendantAdded
			if da then da:Fire(i) end
			anc = S[anc].parent
		end
		if M.onParented then M.onParented(i, p) end
	end
	local ps = s.propSignals.Parent
	if ps then ps:Fire() end
	if s.signals.AncestryChanged then s.signals.AncestryChanged:Fire(i, p) end
end

destroy = function(i)
	local s = S[i]
	if not s or s.destroyed then return end
	if s.signals.Destroying then
		for _, c in table.clone(s.signals.Destroying.conns) do
			if rawget(c, "Connected") then
				local ok, err = pcall(c.fn)
				if not ok then report("error", "Destroying handler: " .. tostring(err)) end
			end
		end
	end
	for _, c in table.clone(s.children) do destroy(c) end
	if s.parent then setParent(i, nil) end
	s.destroyed = true
	for _, sg in s.signals do sg:DisconnectAll() end
	for _, sg in s.propSignals do sg:DisconnectAll() end
	for t in s.tags do
		if tagged[t] then tagged[t][i] = nil end
	end
	allParts[i] = nil
end
M.destroy = destroy

local function descendants(i, out)
	out = out or {}
	for _, c in S[i].children do
		table.insert(out, c)
		descendants(c, out)
	end
	return out
end
M.descendants = descendants

local function validAttribute(name, v)
	if type(name) ~= "string" or #name == 0 or #name > 100 or not name:match("^[%w_]+$") then
		error("Attribute name '" .. tostring(name) .. "' is invalid (letters, digits, _ only)", 4)
	end
	if name:sub(1, 3) == "RBX" then error("Attribute names starting with RBX are reserved", 4) end
	local t = mtypeof(v)
	local ok = { ["nil"] = true, boolean = true, number = true, string = true, UDim = true, UDim2 = true, BrickColor = true, Color3 = true, Vector2 = true, Vector3 = true, CFrame = true, NumberSequence = true, ColorSequence = true, NumberRange = true, Rect = true, Font = true, EnumItem = true }
	if not ok[t] then error("Attribute '" .. name .. "': type " .. t .. " is not supported", 4) end
end

-- methods every Instance has
IMPL.Instance = {
	Destroy = function(self) destroy(self) end,
	Remove = function(self) setParent(self, nil) end,
	ClearAllChildren = function(self)
		for _, c in table.clone(S[self].children) do destroy(c) end
	end,
	FindFirstChild = function(self, name, recursive)
		if type(name) ~= "string" then error("Argument 1 missing or nil (FindFirstChild)", 2) end
		for _, c in S[self].children do
			if (S[c].props.Name or S[c].class) == name then return c end
		end
		if recursive then
			for _, c in descendants(self) do
				if (S[c].props.Name or S[c].class) == name then return c end
			end
		end
		return nil
	end,
	FindFirstChildOfClass = function(self, cls)
		for _, c in S[self].children do
			if S[c].class == cls then return c end
		end
		return nil
	end,
	FindFirstChildWhichIsA = function(self, cls, recursive)
		local list = if recursive then descendants(self) else S[self].children
		for _, c in list do
			if classIsA(S[c].class, cls) then return c end
		end
		return nil
	end,
	FindFirstAncestor = function(self, name)
		local cur = S[self].parent
		while cur do
			if (S[cur].props.Name or S[cur].class) == name then return cur end
			cur = S[cur].parent
		end
		return nil
	end,
	FindFirstAncestorOfClass = function(self, cls)
		local cur = S[self].parent
		while cur do
			if S[cur].class == cls then return cur end
			cur = S[cur].parent
		end
		return nil
	end,
	FindFirstAncestorWhichIsA = function(self, cls)
		local cur = S[self].parent
		while cur do
			if classIsA(S[cur].class, cls) then return cur end
			cur = S[cur].parent
		end
		return nil
	end,
	WaitForChild = function(self, name, timeout)
		local t0 = M.now
		local warned = false
		while true do
			local c = IMPL.Instance.FindFirstChild(self, name)
			if c then return c end
			if timeout and M.now - t0 >= timeout then return nil end
			if not warned and M.now - t0 > 5 then
				warned = true
				report("warn", "Infinite yield possible on '" .. fullName(self) .. ":WaitForChild(\"" .. name .. "\")'")
			end
			task.wait(0.05)
		end
	end,
	GetChildren = function(self) return table.clone(S[self].children) end,
	GetDescendants = function(self) return descendants(self) end,
	IsA = function(self, cls) return classIsA(S[self].class, cls) end,
	IsDescendantOf = function(self, anc) return isDescendantOf(self, anc) end,
	IsAncestorOf = function(self, d) return isDescendantOf(d, self) end,
	GetFullName = function(self) return fullName(self) end,
	SetAttribute = function(self, name, v)
		validAttribute(name, v)
		local s = S[self]
		s.attrs[name] = v
		local a = s.attrSignals[name]
		if a then a:Fire() end
		if s.signals.AttributeChanged then s.signals.AttributeChanged:Fire(name) end
	end,
	GetAttribute = function(self, name) return S[self].attrs[name] end,
	GetAttributes = function(self) return table.clone(S[self].attrs) end,
	GetAttributeChangedSignal = function(self, name)
		local s = S[self]
		s.attrSignals[name] = s.attrSignals[name] or newSignal("attr:" .. name)
		return s.attrSignals[name]
	end,
	GetPropertyChangedSignal = function(self, name)
		local s = S[self]
		if name ~= "Parent" and name ~= "Name" and not member(s.class, name) then
			error(name .. " is not a valid property name.", 2)
		end
		s.propSignals[name] = s.propSignals[name] or newSignal("prop:" .. name)
		return s.propSignals[name]
	end,
	AddTag = function(self, tag)
		S[self].tags[tag] = true
		tagged[tag] = tagged[tag] or setmetatable({}, { __mode = "k" })
		tagged[tag][self] = true
	end,
	RemoveTag = function(self, tag)
		S[self].tags[tag] = nil
		if tagged[tag] then tagged[tag][self] = nil end
	end,
	HasTag = function(self, tag) return S[self].tags[tag] == true end,
	GetTags = function(self)
		local out = {}
		for t in S[self].tags do table.insert(out, t) end
		return out
	end,
	Clone = function(self)
		local function clone(i)
			local s = S[i]
			local n = newInstance(s.class)
			local ns = S[n]
			for k, v in s.props do ns.props[k] = v end
			for k, v in s.attrs do ns.attrs[k] = v end
			for t in s.tags do IMPL.Instance.AddTag(n, t) end
			ns.source, ns.path = s.source, s.path
			local map = { [i] = n }
			for _, c in s.children do
				local cc, cmap = clone(c)
				setParent(cc, n)
				for k, v in cmap do map[k] = v end
			end
			return n, map
		end
		local n, map = clone(self)
		-- remap instance references (PrimaryPart, Part0/Part1 ...)
		for old, new in map do
			for k, v in S[new].props do
				if isInstance(v) and map[v] then S[new].props[k] = map[v] end
			end
		end
		return n
	end,
}

-- PVInstance / Model / BasePart
local function partsOf(i)
	local out = {}
	if classIsA(S[i].class, "BasePart") then table.insert(out, i) end
	for _, d in descendants(i) do
		if classIsA(S[d].class, "BasePart") then table.insert(out, d) end
	end
	return out
end
local function bbox(i)
	local mn, mx = nil, nil
	for _, p in partsOf(i) do
		local c = S[p].props.CFrame or CFrame.identity
		local sz = S[p].props.Size or Vector3.new(4, 1, 2)
		for _, sx in { -0.5, 0.5 } do
			for _, sy in { -0.5, 0.5 } do
				for _, sz2 in { -0.5, 0.5 } do
					local w = c * Vector3.new(sz.X * sx, sz.Y * sy, sz.Z * sz2)
					mn = if mn then mn:Min(w) else w
					mx = if mx then mx:Max(w) else w
				end
			end
		end
	end
	return mn or Vector3.zero, mx or Vector3.zero
end
local function getPivot(i)
	local s = S[i]
	if classIsA(s.class, "BasePart") then return s.props.CFrame or CFrame.identity end
	local pp = s.props.PrimaryPart
	if pp and S[pp] and not S[pp].destroyed then return S[pp].props.CFrame or CFrame.identity end
	if s.props.WorldPivot then return s.props.WorldPivot end
	local mn, mx = bbox(i)
	return CFrame.new((mn + mx) / 2)
end
IMPL.PVInstance = {
	GetPivot = function(self) return getPivot(self) end,
	PivotTo = function(self, target)
		if mtypeof(target) ~= "CFrame" then error("PivotTo expects a CFrame, got " .. mtypeof(target), 2) end
		local delta = target * getPivot(self):Inverse()
		for _, p in partsOf(self) do
			S[p].props.CFrame = delta * (S[p].props.CFrame or CFrame.identity)
		end
		if not classIsA(S[self].class, "BasePart") and not S[self].props.PrimaryPart then
			S[self].props.WorldPivot = target
		end
	end,
}
IMPL.Model = {
	GetExtentsSize = function(self)
		local mn, mx = bbox(self)
		return mx - mn
	end,
	GetBoundingBox = function(self)
		local mn, mx = bbox(self)
		return CFrame.new((mn + mx) / 2), mx - mn
	end,
	MoveTo = function(self, pos)
		local pv = getPivot(self)
		IMPL.PVInstance.PivotTo(self, pv.Rotation + pos)
	end,
	TranslateBy = function(self, d) IMPL.PVInstance.PivotTo(self, getPivot(self) + d) end,
	ScaleTo = function() end,
	GetScale = function() return 1 end,
}
IMPL.BasePart = {
	ApplyImpulse = function(self, v)
		if mtypeof(v) ~= "Vector3" then error("ApplyImpulse expects Vector3", 2) end
		if S[self].props.Anchored then return end
	end,
	ApplyAngularImpulse = function(self, v)
		if mtypeof(v) ~= "Vector3" then error("ApplyAngularImpulse expects Vector3", 2) end
	end,
	SetNetworkOwner = function(self, pl)
		if S[self].props.Anchored then error("Cannot call SetNetworkOwner on anchored parts", 2) end
		if pl ~= nil and not (isInstance(pl) and S[pl].class == "Player") then error("SetNetworkOwner expects a Player or nil", 2) end
	end,
	SetNetworkOwnershipAuto = function() end,
	GetMass = function(self)
		local sz = S[self].props.Size or Vector3.new(4, 1, 2)
		return sz.X * sz.Y * sz.Z * 0.7
	end,
	GetTouchingParts = function() return {} end,
	GetConnectedParts = function(self) return { self } end,
	BreakJoints = function() end,
}

-- defaults that differ from "zero"
local white = Color3.new(1, 1, 1)
DEFAULTS.BasePart = { Size = function() return Vector3.new(4, 1, 2) end, CFrame = CFrame.identity, CanCollide = true, CanQuery = true, CanTouch = true, CastShadow = true, Color = Color3.fromRGB(163, 162, 165), Material = function() return Enum.Material.Plastic end, Transparency = 0, Reflectance = 0, Locked = false, Anchored = false }
DEFAULTS.Part = { Shape = function() return Enum.PartType.Block end }
DEFAULTS.Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, HipHeight = 2, MoveDirection = Vector3.zero, RequiresNeck = true, BreakJointsOnDeath = true }
DEFAULTS.GuiObject = { Visible = true, BackgroundColor3 = Color3.fromRGB(163, 162, 165), BackgroundTransparency = 0, Size = UDim2.new(), Position = UDim2.new(), ZIndex = 1, Rotation = 0, AnchorPoint = Vector2.zero, Active = false }
DEFAULTS.GuiButton = { AutoButtonColor = true, Modal = false }
DEFAULTS.TextLabel = { Text = "Label", TextSize = 14, TextColor3 = Color3.new(0, 0, 0), TextTransparency = 0 }
DEFAULTS.TextButton = { Text = "Button", TextSize = 14, TextColor3 = Color3.new(0, 0, 0), TextTransparency = 0 }
DEFAULTS.LayerCollector = { Enabled = true, ResetOnSpawn = true }
DEFAULTS.ProximityPrompt = { Enabled = true, ActionText = "Interact", ObjectText = "", HoldDuration = 0, MaxActivationDistance = 10, RequiresLineOfSight = true }
DEFAULTS.Camera = { FieldOfView = 70, ViewportSize = Vector2.new(1920, 1080), CFrame = CFrame.new(0, 20, 20), CameraType = function() return Enum.CameraType.Custom end }
DEFAULTS.Lighting = { ClockTime = 14, Brightness = 2, GeographicLatitude = 41.7 }
DEFAULTS.Sound = { Volume = 0.5, Looped = false, Playing = false, PlaybackSpeed = 1, RollOffMaxDistance = 10000 }
DEFAULTS.ParticleEmitter = { Rate = 20, Enabled = true }
DEFAULTS.Light = { Brightness = 1, Range = 8, Enabled = true, Color = white }
DEFAULTS.Fire = { Size = 5, Heat = 9, Enabled = true }
DEFAULTS.Tool = { RequiresHandle = true, CanBeDropped = true, Enabled = true, Grip = CFrame.identity, ManualActivationOnly = false }
DEFAULTS.Atmosphere = { Density = 0.395, Offset = 0, Glare = 0, Haze = 0 }
DEFAULTS.Clouds = { Cover = 0.5, Density = 0.7, Color = white, Enabled = true }
DEFAULTS.UIGridLayout = {}
DEFAULTS.Workspace = { Gravity = 196.2, FallenPartsDestroyHeight = -500 }

-- ======================================================================== services
local services = {}
local function service(name)
	local s = services[name]
	if s then return s end
	if not DB.classes[name] then error("'" .. tostring(name) .. "' is not a valid Service name", 3) end
	s = newInstance(name)
	S[s].props.Name = name
	services[name] = s
	if game then setParent(s, game) end
	return s
end

game = newInstance("DataModel")
S[game].props.Name = "Game"
M.game = game
local bindToClose = {}
IMPL.DataModel = {
	GetService = function(self, name) return service(name) end,
	FindService = function(self, name) return services[name] end,
	BindToClose = function(self, fn) table.insert(bindToClose, fn) end,
	IsLoaded = function() return true end,
}
M.bindToClose = bindToClose
for _, n in { "Workspace", "Players", "Lighting", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "SoundService", "Chat", "RunService", "TweenService", "HttpService", "CollectionService", "UserInputService", "ContextActionService", "ProximityPromptService", "Debris", "DataStoreService", "TextService", "GuiService" } do
	service(n)
end
local workspace = services.Workspace
local terrain = newInstance("Terrain")
S[terrain].props.Name = "Terrain"
setParent(terrain, workspace)
local camera = newInstance("Camera")
S[camera].props.Name = "Camera"
setParent(camera, workspace)
S[workspace].props.CurrentCamera = camera
S[workspace].props.Terrain = terrain
M.workspace = workspace
M.camera = camera
M.terrain = terrain

local starterPlayer = services.StarterPlayer
for _, n in { "StarterPlayerScripts", "StarterCharacterScripts" } do
	local x = newInstance(n)
	S[x].props.Name = n
	setParent(x, starterPlayer)
end

-- RunService
local RunService = services.RunService
M.context = "server"
IMPL.RunService = {
	IsServer = function() return M.context == "server" end,
	IsClient = function() return M.context == "client" end,
	IsStudio = function() return true end,
	IsRunning = function() return true end,
	BindToRenderStep = function(self, name, prio, fn) sig(self, "RenderStepped"):Connect(fn) end,
	UnbindFromRenderStep = function() end,
}
-- frame loop
task.defer(function()
	local last = M.now
	while true do
		task.wait(1 / 15)
		local dt = M.now - last
		last = M.now
		sig(RunService, "Stepped"):Fire(M.now, dt)
		sig(RunService, "RenderStepped"):Fire(dt)
		sig(RunService, "Heartbeat"):Fire(dt)
	end
end)

-- TweenService
IMPL.TweenService = {
	Create = function(self, inst, info, goals)
		if not isInstance(inst) then error("TweenService:Create: argument 1 must be an Instance", 2) end
		if mtypeof(info) ~= "TweenInfo" then error("TweenService:Create: argument 2 must be TweenInfo", 2) end
		local tweenable = { number = true, boolean = true, Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, UDim2 = true, UDim = true, Rect = true, NumberRange = true, EnumItem = false }
		for k, v in goals do
			local mem = member(S[inst].class, k)
			if not mem or mem.kind ~= "p" then error(("TweenService:Create no property named '%s' for object '%s'"):format(k, tostring(inst)), 2) end
			local cur = inst[k]
			if not tweenable[mtypeof(v)] or mtypeof(cur) ~= mtypeof(v) then
				error(("TweenService:Create property named '%s' cannot be tweened due to type mismatch (property is a '%s', but given type is '%s')"):format(k, mtypeof(cur), mtypeof(v)), 2)
			end
		end
		local tw = newInstance("Tween")
		S[tw].tween = { inst = inst, info = info, goals = goals }
		return tw
	end,
	GetValue = function(self, a) return a end,
}
IMPL.Tween = {
	Play = function(self)
		local t = S[self].tween
		local myGen = (S[self].gen or 0) + 1
		S[self].gen = myGen
		task.delay(t.info.Time + (t.info.DelayTime or 0), function()
			if S[self].gen ~= myGen or S[t.inst].destroyed then return end
			for k, v in t.goals do
				local ok, err = pcall(function() t.inst[k] = v end)
				if not ok then report("error", "tween apply: " .. tostring(err)) end
			end
			sig(self, "Completed"):Fire(Enum.PlaybackState.Completed)
		end)
	end,
	Cancel = function(self) S[self].gen = (S[self].gen or 0) + 1 end,
	Pause = function(self) S[self].gen = (S[self].gen or 0) + 1 end,
}

-- Debris
IMPL.Debris = {
	AddItem = function(self, inst, t)
		task.delay(t or 10, function()
			if S[inst] and not S[inst].destroyed then destroy(inst) end
		end)
	end,
}

-- HttpService JSON
local function jsonEncode(v, strict)
	local t = type(v)
	if t == "nil" then return "null" end
	if t == "boolean" then return tostring(v) end
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		if v == math.floor(v) and math.abs(v) < 1e15 then return ("%d"):format(v) end
		return ("%.17g"):format(v)
	end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
			return map[c] or ("\\u%04x"):format(c:byte())
		end) .. '"'
	end
	if t == "table" and getmetatable(v) == nil then
		local n = #v
		local count = 0
		for _ in v do count += 1 end
		if n > 0 and count == n then
			local parts = {}
			for i = 1, n do parts[i] = jsonEncode(v[i], strict) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		if n > 0 and strict then error("Cannot store mixed tables (array + dictionary keys)", 0) end
		local parts = {}
		local keys = {}
		for k in v do
			if type(k) ~= "string" then
				if strict then error("Cannot store dictionary with non-string key " .. tostring(k), 0) end
			end
			table.insert(keys, tostring(k))
		end
		table.sort(keys)
		for _, k in keys do
			local val = v[k]
			if val == nil then val = v[tonumber(k)] end
			table.insert(parts, jsonEncode(k) .. ":" .. jsonEncode(val, strict))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	if strict then error("Cannot store value of type " .. mtypeof(v), 0) end
	return "null"
end
local function jsonDecode(str)
	local pos = 1
	local function ws()
		pos = str:find("[^ \t\r\n]", pos) or #str + 1
	end
	local value
	local function parseString()
		local out = {}
		pos += 1
		while true do
			local c = str:sub(pos, pos)
			if c == "" then error("unterminated string") end
			if c == '"' then pos += 1 break end
			if c == "\\" then
				local n = str:sub(pos + 1, pos + 1)
				local map = { n = "\n", t = "\t", r = "\r", ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f" }
				if n == "u" then
					table.insert(out, utf8.char(tonumber(str:sub(pos + 2, pos + 5), 16)))
					pos += 6
				else
					table.insert(out, map[n] or n)
					pos += 2
				end
			else
				table.insert(out, c)
				pos += 1
			end
		end
		return table.concat(out)
	end
	value = function()
		ws()
		local c = str:sub(pos, pos)
		if c == "{" then
			pos += 1
			local obj = {}
			ws()
			if str:sub(pos, pos) == "}" then pos += 1 return obj end
			while true do
				ws()
				local k = parseString()
				ws()
				if str:sub(pos, pos) ~= ":" then error("expected : at " .. pos) end
				pos += 1
				obj[k] = value()
				ws()
				local d = str:sub(pos, pos)
				pos += 1
				if d == "}" then return obj end
				if d ~= "," then error("expected , or } at " .. pos) end
			end
		elseif c == "[" then
			pos += 1
			local arr = {}
			ws()
			if str:sub(pos, pos) == "]" then pos += 1 return arr end
			while true do
				table.insert(arr, value())
				ws()
				local d = str:sub(pos, pos)
				pos += 1
				if d == "]" then return arr end
				if d ~= "," then error("expected , or ] at " .. pos) end
			end
		elseif c == '"' then
			return parseString()
		elseif str:sub(pos, pos + 3) == "true" then
			pos += 4
			return true
		elseif str:sub(pos, pos + 4) == "false" then
			pos += 5
			return false
		elseif str:sub(pos, pos + 3) == "null" then
			pos += 4
			return nil
		else
			local num = str:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
			if not num or num == "" then error("unexpected character '" .. c .. "' at " .. pos) end
			pos += #num
			return tonumber(num)
		end
	end
	local ok, res = pcall(value)
	if not ok then error("Can't parse JSON: " .. tostring(res), 3) end
	return res
end
M.jsonEncode = jsonEncode
IMPL.HttpService = {
	JSONEncode = function(self, v) return jsonEncode(v, false) end,
	JSONDecode = function(self, s)
		if type(s) ~= "string" then error("JSONDecode expects a string, got " .. mtypeof(s), 2) end
		return jsonDecode(s)
	end,
	GenerateGUID = function(self, braces)
		seq += 1
		return ("%08x-0000-4000-8000-%012x"):format(seq, seq)
	end,
}

-- DataStoreService (in memory; values must be storable)
M.dataStores = {}
M.dataStoreFails = false
IMPL.DataStoreService = {
	GetDataStore = function(self, name)
		local store = newInstance("DataStore")
		S[store].props.Name = name
		M.dataStores[name] = M.dataStores[name] or {}
		S[store].data = M.dataStores[name]
		return store
	end,
}
IMPL.DataStore = {
	GetAsync = function(self, key)
		if M.dataStoreFails then error("502: API Services rejected request (Studio access to API services disabled)", 2) end
		task.wait(0.1)
		local raw = S[self].data[key]
		if raw == nil then return nil end
		return jsonDecode(raw)
	end,
	SetAsync = function(self, key, value)
		if M.dataStoreFails then error("502: API Services rejected request", 2) end
		if type(key) ~= "string" then error("DataStore key must be a string", 2) end
		local ok, enc = pcall(jsonEncode, value, true)
		if not ok then error("104: Cannot store value in data store: " .. tostring(enc), 2) end
		if #enc > 4000000 then error("105: Serialized value exceeds 4MB limit", 2) end
		task.wait(0.1)
		S[self].data[key] = enc
	end,
	UpdateAsync = function(self, key, fn)
		local cur = IMPL.DataStore.GetAsync(self, key)
		local new = fn(cur)
		if new ~= nil then IMPL.DataStore.SetAsync(self, key, new) end
		return new
	end,
	RemoveAsync = function(self, key) S[self].data[key] = nil end,
}

-- CollectionService
IMPL.CollectionService = {
	GetTagged = function(self, tag)
		local out = {}
		for i in tagged[tag] or {} do
			if not S[i].destroyed and isDescendantOf(i, game) then table.insert(out, i) end
		end
		return out
	end,
	AddTag = function(self, i, tag) IMPL.Instance.AddTag(i, tag) end,
	RemoveTag = function(self, i, tag) IMPL.Instance.RemoveTag(i, tag) end,
	HasTag = function(self, i, tag) return S[i].tags[tag] == true end,
	GetInstanceAddedSignal = function(self, tag) return newSignal("tag+" .. tag) end,
	GetInstanceRemovedSignal = function(self, tag) return newSignal("tag-" .. tag) end,
}

-- UserInputService / ContextActionService / StarterGui / GuiService
local UIS = services.UserInputService
S[UIS].props.TouchEnabled = false
S[UIS].props.KeyboardEnabled = true
S[UIS].props.MouseEnabled = true
S[UIS].props.GamepadEnabled = false
IMPL.UserInputService = {
	GetMouseLocation = function() return Vector2.new(960, 560) end,
	GetLastInputType = function() return Enum.UserInputType.MouseMovement end,
	IsKeyDown = function() return false end,
	IsMouseButtonPressed = function() return false end,
	GetFocusedTextBox = function() return nil end,
	GetConnectedGamepads = function() return {} end,
}
M.actions = {}
local function bindAction(name, fn, touch, priority, ...)
	if type(name) ~= "string" then error("BindAction: name must be a string", 3) end
	if type(fn) ~= "function" then error("BindAction: function expected", 3) end
	for i = 1, select("#", ...) do
		local k = select(i, ...)
		if mtypeof(k) ~= "EnumItem" or (k.EnumType ~= "KeyCode" and k.EnumType ~= "UserInputType" and k.EnumType ~= "PlayerActions") then
			error("BindAction: invalid input type " .. tostring(k), 3)
		end
	end
	M.actions[name] = { fn = fn, keys = { ... }, priority = priority }
end
IMPL.ContextActionService = {
	BindAction = function(self, name, fn, touch, ...) bindAction(name, fn, touch, 2000, ...) end,
	BindActionAtPriority = function(self, name, fn, touch, prio, ...)
		if type(prio) ~= "number" then error("BindActionAtPriority: priority must be a number", 2) end
		bindAction(name, fn, touch, prio, ...)
	end,
	UnbindAction = function(self, name) M.actions[name] = nil end,
	SetTitle = function() end, SetPosition = function() end, SetImage = function() end, SetDescription = function() end,
	GetButton = function() return nil end,
}
function M.pressAction(name, keyName)
	local a = M.actions[name]
	if not a then error("no action bound: " .. name, 2) end
	local first = a.keys[1]
	local key = if keyName then Enum.KeyCode[keyName] elseif first and first.EnumType == "KeyCode" then first else nil
	local uit = if first and first.EnumType == "UserInputType" and not keyName then first else Enum.UserInputType.Keyboard
	local function input(state)
		return setmetatable({ KeyCode = key, UserInputType = uit, UserInputState = state, Position = Vector3.zero }, { __type = "InputObject" })
	end
	task.spawn(a.fn, name, Enum.UserInputState.Begin, input(Enum.UserInputState.Begin))
	task.spawn(a.fn, name, Enum.UserInputState.End, input(Enum.UserInputState.End))
end
IMPL.StarterGui = { SetCore = function() end, GetCore = function() return nil end, SetCoreGuiEnabled = function() end }

-- ProximityPrompt validity
local PROMPT_PARENTS = { BasePart = true, Attachment = true, Model = true }
M.onParented = function(i, p)
	local c = S[i].class
	if c == "ProximityPrompt" then
		local ok = false
		for k in PROMPT_PARENTS do if classIsA(S[p].class, k) then ok = true end end
		if not ok then report("warn", "ProximityPrompt '" .. fullName(i) .. "' parented to a " .. S[p].class .. " (never shown in Roblox)") end
	end
end

-- Workspace queries
local heightFn = nil
function M.setHeightField(fn) heightFn = fn end
local function excluded(params, inst)
	if not params then return false end
	local list = params.FilterDescendantsInstances or {}
	local include = params.FilterType == Enum.RaycastFilterType.Include
	local inList = false
	for _, x in list do
		if x == inst or (isInstance(x) and isDescendantOf(inst, x)) then inList = true break end
	end
	if include then return not inList end
	return inList
end
IMPL.WorldRoot = {
	Raycast = function(self, origin, dir, params)
		if mtypeof(origin) ~= "Vector3" or mtypeof(dir) ~= "Vector3" then error("Raycast expects (Vector3, Vector3, RaycastParams?)", 2) end
		if params ~= nil and mtypeof(params) ~= "RaycastParams" then error("Raycast: argument 3 must be RaycastParams", 2) end
		if dir.Magnitude > 15000 then error("Raycast: direction too long", 2) end
		local len = dir.Magnitude
		local u = dir.Unit
		local best = nil
		-- terrain (height field)
		if heightFn and not excluded(params, terrain) then
			local t = 0
			while t <= len do
				local p = origin + u * t
				local h = heightFn(p.X, p.Z)
				if p.Y <= h then
					local hx = heightFn(p.X + 1, p.Z) - h
					local hz = heightFn(p.X, p.Z + 1) - h
					local n = Vector3.new(-hx, 1, -hz).Unit
					best = { Position = Vector3.new(p.X, h, p.Z), Normal = n, Instance = terrain, Material = Enum.Material.Grass, Distance = t }
					break
				end
				t += 1
			end
		end
		-- parts (oriented boxes)
		local maxT = if best then best.Distance else len
		for part in allParts do
			local s = S[part]
			if not s.destroyed and s.props.CanQuery ~= false and isDescendantOf(part, self) then
				local c = s.props.CFrame or CFrame.identity
				local size = s.props.Size or Vector3.new(4, 1, 2)
				local center = c.Position
				local tc = math.clamp((center - origin):Dot(u), 0, maxT)
				if ((origin + u * tc) - center).Magnitude <= size.Magnitude / 2 and not excluded(params, part) then
					local lo = c:PointToObjectSpace(origin)
					local ld = c:VectorToObjectSpace(u)
					local tmin, tmax = 0, maxT
					local hitAxis = nil
					local ok = true
					for _, ax in { { lo.X, ld.X, size.X / 2, "X" }, { lo.Y, ld.Y, size.Y / 2, "Y" }, { lo.Z, ld.Z, size.Z / 2, "Z" } } do
						local o0, d0, half = ax[1], ax[2], ax[3]
						if math.abs(d0) < 1e-9 then
							if math.abs(o0) > half then ok = false break end
						else
							local t1, t2 = (-half - o0) / d0, (half - o0) / d0
							if t1 > t2 then t1, t2 = t2, t1 end
							if t1 > tmin then tmin, hitAxis = t1, ax[4] end
							tmax = math.min(tmax, t2)
							if tmin > tmax then ok = false break end
						end
					end
					if ok and tmin < maxT then
						maxT = tmin
						local ln = Vector3.new(0, 1, 0)
						if hitAxis == "X" then ln = Vector3.new(-math.sign(ld.X), 0, 0)
						elseif hitAxis == "Y" then ln = Vector3.new(0, -math.sign(ld.Y), 0)
						elseif hitAxis == "Z" then ln = Vector3.new(0, 0, -math.sign(ld.Z)) end
						best = { Position = origin + u * tmin, Normal = c:VectorToWorldSpace(ln), Instance = part, Material = s.props.Material or Enum.Material.Plastic, Distance = tmin }
					end
				end
			end
		end
		if best then return setmetatable(best, { __type = "RaycastResult" }) end
		return nil
	end,
	GetPartBoundsInRadius = function(self, center, r, params)
		local out = {}
		for p in allParts do
			local s = S[p]
			if not s.destroyed and isDescendantOf(p, self) then
				local pos = (s.props.CFrame or CFrame.identity).Position
				local sz = s.props.Size or Vector3.new(4, 1, 2)
				if (pos - center).Magnitude <= r + sz.Magnitude / 2 and not excluded(params, p) then
					table.insert(out, p)
				end
			end
		end
		return out
	end,
	GetPartBoundsInBox = function(self, cframe, size, params)
		return IMPL.WorldRoot.GetPartBoundsInRadius(self, cframe.Position, size.Magnitude / 2, params)
	end,
	GetPartsInPart = function() return {} end,
	Blockcast = function() return nil end,
	Spherecast = function() return nil end,
}

-- Camera
IMPL.Camera = {
	ViewportPointToRay = function(self, x, y, depth)
		checkNum("ViewportPointToRay", x, y)
		local vs = self.ViewportSize
		local fov = math.rad(self.FieldOfView)
		local nx = (x / vs.X) * 2 - 1
		local ny = 1 - (y / vs.Y) * 2
		local ty = math.tan(fov / 2)
		local tx = ty * vs.X / vs.Y
		local c = self.CFrame
		local d = c:VectorToWorldSpace(Vector3.new(nx * tx, ny * ty, -1).Unit)
		return setmetatable({ Origin = c.Position, Direction = d, Unit = nil }, { __type = "Ray" })
	end,
	ScreenPointToRay = function(self, x, y, depth) return IMPL.Camera.ViewportPointToRay(self, x, y + 58, depth) end,
	WorldToViewportPoint = function(self, p)
		local l = self.CFrame:PointToObjectSpace(p)
		return Vector3.new(960, 540, -l.Z), l.Z < 0
	end,
	WorldToScreenPoint = function(self, p) return IMPL.Camera.WorldToViewportPoint(self, p) end,
}

-- Terrain
IMPL.Terrain = {
	WriteVoxels = function(self, region, res, mats, occ)
		if mtypeof(region) ~= "Region3" then error("WriteVoxels: argument 1 must be a Region3", 2) end
		if res ~= 4 then error("WriteVoxels: resolution must be 4", 2) end
		local mn, sz = region.Min, region.Size
		for _, c in { mn.X, mn.Y, mn.Z, sz.X, sz.Y, sz.Z } do
			if c % 4 ~= 0 then error("WriteVoxels: Region has to be aligned to the grid (use Region3:ExpandToGrid) " .. tostring(mn) .. " / " .. tostring(sz), 2) end
		end
		local nx, ny, nz = sz.X / 4, sz.Y / 4, sz.Z / 4
		if #mats ~= nx or #occ ~= nx then error(("WriteVoxels: materials size mismatch x (%d vs %d)"):format(#mats, nx), 2) end
		for x = 1, nx do
			if #mats[x] ~= ny or #occ[x] ~= ny then error(("WriteVoxels: size mismatch y at x=%d (%d vs %d)"):format(x, #mats[x], ny), 2) end
			for y = 1, ny do
				local mr, orow = mats[x][y], occ[x][y]
				if #mr ~= nz or #orow ~= nz then error(("WriteVoxels: size mismatch z at %d,%d (%d vs %d)"):format(x, y, #mr, nz), 2) end
				for z = 1, nz do
					local m = mr[z]
					if mtypeof(m) ~= "EnumItem" or m.EnumType ~= "Material" then error("WriteVoxels: invalid material at " .. x .. "," .. y .. "," .. z .. ": " .. tostring(m), 2) end
					local o = orow[z]
					if type(o) ~= "number" or o < 0 or o > 1 then error("WriteVoxels: invalid occupancy " .. tostring(o), 2) end
				end
			end
		end
		M.stats.writeVoxels += 1
		M.stats.voxels += nx * ny * nz
	end,
	FillBlock = function(self, c, size, mat)
		if mtypeof(c) ~= "CFrame" then error("FillBlock: argument 1 must be a CFrame, got " .. mtypeof(c), 2) end
		if mtypeof(size) ~= "Vector3" then error("FillBlock: argument 2 must be a Vector3", 2) end
		if mtypeof(mat) ~= "EnumItem" or mat.EnumType ~= "Material" then error("FillBlock: argument 3 must be a Material", 2) end
	end,
	FillBall = function(self, c, r, mat)
		if mtypeof(c) ~= "Vector3" then error("FillBall: argument 1 must be a Vector3", 2) end
	end,
	FillCylinder = function() end, FillWedge = function() end, Clear = function() end,
	SetMaterialColor = function(self, mat, col)
		if mtypeof(mat) ~= "EnumItem" or mat.EnumType ~= "Material" then error("SetMaterialColor: argument 1 must be a Material", 2) end
		if mtypeof(col) ~= "Color3" then error("SetMaterialColor: argument 2 must be a Color3", 2) end
	end,
	GetMaterialColor = function() return Color3.new(0.5, 0.5, 0.5) end,
}

-- Humanoid
IMPL.Humanoid = {
	TakeDamage = function(self, n)
		checkNum("TakeDamage", n)
		self.Health = self.Health - n
	end,
	GetState = function(self)
		if S[self].dead then return Enum.HumanoidStateType.Dead end
		return Enum.HumanoidStateType.Running
	end,
	ChangeState = function() end,
	SetStateEnabled = function() end,
	MoveTo = function(self, pos, part)
		if mtypeof(pos) ~= "Vector3" then error("MoveTo expects a Vector3", 2) end
		local model = S[self].parent
		local gen = (S[self].moveGen or 0) + 1
		S[self].moveGen = gen
		local root = model and IMPL.Instance.FindFirstChild(model, "HumanoidRootPart")
		local speed = math.max(self.WalkSpeed, 1)
		local dist = if root then (root.Position - pos).Magnitude else 5
		task.delay(math.min(dist / speed, 8), function()
			if S[self].moveGen ~= gen or S[self].destroyed then return end
			if model and not S[model].destroyed and root and not S[root].destroyed then
				local cur = IMPL.PVInstance.GetPivot(model)
				local target = if dist / speed > 8 then cur.Position:Lerp(pos, 8 * speed / dist) else pos
				IMPL.PVInstance.PivotTo(model, cur.Rotation + Vector3.new(target.X, cur.Position.Y, target.Z))
			end
			sig(self, "MoveToFinished"):Fire(dist / speed <= 8)
		end)
	end,
	Move = function() end,
	UnequipTools = function(self)
		local model = S[self].parent
		local pl = model and M.playerFromCharacter(model)
		if not pl then return end
		local bp = IMPL.Instance.FindFirstChildOfClass(pl, "Backpack")
		for _, c in table.clone(S[model].children) do
			if S[c].class == "Tool" then
				setParent(c, bp)
				sig(c, "Unequipped"):Fire()
			end
		end
	end,
	EquipTool = function(self, tool)
		local model = S[self].parent
		IMPL.Humanoid.UnequipTools(self)
		setParent(tool, model)
		sig(tool, "Equipped"):Fire()
	end,
	LoadAnimation = function() return nil end,
	GetAppliedDescription = function() return nil end,
}
DEFAULTS.Humanoid.Health = 100
humSetters = {
	Health = function(h, v)
		local s = S[h]
		local maxH = s.props.MaxHealth or 100
		v = math.clamp(v, 0, maxH)
		s.props.Health = v
		if v <= 0 and not s.dead then
			s.dead = true
			sig(h, "Died"):Fire()
		end
	end,
}

-- Players & characters
local Players = services.Players
M.players = {}
function M.playerFromCharacter(model)
	for _, pl in M.players do
		if S[pl].props.Character == model then return pl end
	end
	return nil
end
IMPL.Players = {
	GetPlayers = function(self)
		local out = {}
		for _, c in S[self].children do
			if S[c].class == "Player" then table.insert(out, c) end
		end
		return out
	end,
	GetPlayerFromCharacter = function(self, model) return M.playerFromCharacter(model) end,
	GetPlayerByUserId = function(self, id)
		for _, p in M.players do if p.UserId == id then return p end end
		return nil
	end,
}
local function buildCharacter(pl)
	local ch = newInstance("Model")
	S[ch].props.Name = pl.Name
	local root = newInstance("Part")
	S[root].props.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 60, 0)
	root.Transparency = 1
	setParent(root, ch)
	for _, n in { "Head", "UpperTorso", "LowerTorso" } do
		local p = newInstance("Part")
		S[p].props.Name = n
		p.Size = Vector3.new(2, 1, 1)
		p.CFrame = CFrame.new(0, 61, 0)
		setParent(p, ch)
	end
	local hum = newInstance("Humanoid")
	setParent(hum, ch)
	S[ch].props.PrimaryPart = root
	-- StarterCharacterScripts are copied into the character
	local scs = IMPL.Instance.FindFirstChild(starterPlayer, "StarterCharacterScripts")
	for _, c in S[scs].children do
		local cl = IMPL.Instance.Clone(c)
		setParent(cl, ch)
	end
	return ch
end
IMPL.Player = {
	LoadCharacter = function(self)
		local s = S[self]
		local old = s.props.Character
		if old then
			sig(self, "CharacterRemoving"):Fire(old)
			destroy(old)
		end
		-- fresh backpack (StarterPack contents)
		local bp = IMPL.Instance.FindFirstChildOfClass(self, "Backpack")
		if bp then destroy(bp) end
		bp = newInstance("Backpack")
		S[bp].props.Name = "Backpack"
		setParent(bp, self)
		-- PlayerGui: drop ResetOnSpawn guis
		local pg = IMPL.Instance.FindFirstChildOfClass(self, "PlayerGui")
		if pg then
			for _, g in table.clone(S[pg].children) do
				if S[g].class == "ScreenGui" and g.ResetOnSpawn then destroy(g) end
			end
		end
		local ch = buildCharacter(self)
		s.props.Character = ch
		setParent(ch, workspace)
		M.runCharacterScripts(ch)
		sig(self, "CharacterAdded"):Fire(ch)
	end,
	LoadCharacterAsync = function(self) IMPL.Player.LoadCharacter(self) end,
	Kick = function(self, msg) report("warn", "player kicked: " .. tostring(msg)) end,
	RequestStreamAroundAsync = function(self, pos, timeout)
		if mtypeof(pos) ~= "Vector3" then error("RequestStreamAroundAsync expects a Vector3", 2) end
	end,
	GetMouse = function() return nil end,
	IsFriendsWith = function() return false end,
	GetNetworkPing = function() return 0.05 end,
}

-- RemoteEvents
local function copyArgs(...)
	local n = select("#", ...)
	local out = table.pack(...)
	for i = 1, n do
		local v = out[i]
		local t = mtypeof(v)
		if t == "function" or t == "thread" then error("Attempt to send a " .. t .. " through a RemoteEvent", 3) end
		if t == "table" and getmetatable(v) == nil then out[i] = table.clone(v) end
	end
	return out
end
IMPL.RemoteEvent = {
	FireServer = function(self, ...)
		local args = copyArgs(...)
		local pl = M.localPlayer
		local prev = M.context
		M.context = "server"
		sig(self, "OnServerEvent"):Fire(pl, table.unpack(args, 1, args.n))
		M.context = prev
	end,
	FireClient = function(self, pl, ...)
		if not (isInstance(pl) and S[pl].class == "Player") then error("FireClient: player argument must be a Player object", 2) end
		local args = copyArgs(...)
		table.insert(M.clientEvents, { name = self.Name, args = args })
		if pl == M.localPlayer then
			local prev = M.context
			M.context = "client"
			sig(self, "OnClientEvent"):Fire(table.unpack(args, 1, args.n))
			M.context = prev
		end
	end,
	FireAllClients = function(self, ...)
		local args = copyArgs(...)
		table.insert(M.clientEvents, { name = self.Name, args = args })
		sig(self, "OnClientEvent"):Fire(table.unpack(args, 1, args.n))
	end,
}
M.clientEvents = {}

-- Sounds, effects, GUI
IMPL.Sound = {
	Play = function(self)
		S[self].props.Playing = true
		if not self.Looped then
			task.delay(2, function()
				if S[self] and not S[self].destroyed then sig(self, "Ended"):Fire(self.SoundId) end
			end)
		end
	end,
	Stop = function(self) S[self].props.Playing = false end,
	Pause = function(self) S[self].props.Playing = false end,
	Resume = function(self) S[self].props.Playing = true end,
}
IMPL.ParticleEmitter = { Emit = function() end, Clear = function() end }
IMPL.GuiObject = {
	TweenPosition = function(self, pos) self.Position = pos return true end,
	TweenSize = function(self, size) self.Size = size return true end,
	TweenSizeAndPosition = function(self, size, pos) self.Size = size self.Position = pos return true end,
}

-- ======================================================================== scripts & require
local caches = { server = {}, client = {}, mock = {} }
local loading = {}

local GLOBAL_NAMES = { "game", "workspace", "Workspace", "Instance", "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "NumberRange", "Region3", "Random", "TweenInfo", "RaycastParams", "OverlapParams", "Ray", "Enum", "task", "typeof", "require", "os", "tick", "time", "wait", "delay", "spawn", "warn", "shared", "_G", "elapsedTime", "DateTime", "BrickColor", "PhysicalProperties", "Rect", "Font", "settings", "UserSettings" }
local HEADER = "local __M, script = ...; local " .. table.concat(GLOBAL_NAMES, ", ") .. " = " .. (function()
	local t = {}
	for _, n in GLOBAL_NAMES do table.insert(t, "__M.G." .. n) end
	return table.concat(t, ", ")
end)() .. "; "

local Instance = {
	new = function(class, parent)
		if type(class) ~= "string" then error("Instance.new: class name must be a string", 2) end
		return newInstance(class, parent)
	end,
	fromExisting = function(i) return IMPL.Instance.Clone(i) end,
}

local function makeGlobals(context)
	local G = {}
	G.game, G.workspace, G.Workspace = game, workspace, workspace
	G.Instance, G.Vector3, G.Vector2, G.CFrame, G.Color3 = Instance, Vector3, Vector2, CFrame, Color3
	G.UDim, G.UDim2, G.NumberSequence, G.NumberSequenceKeypoint = UDim, UDim2, NumberSequence, NumberSequenceKeypoint
	G.ColorSequence, G.ColorSequenceKeypoint, G.NumberRange, G.Region3 = ColorSequence, ColorSequenceKeypoint, NumberRange, Region3
	G.Random, G.TweenInfo, G.RaycastParams, G.OverlapParams, G.Ray, G.Enum = Random, TweenInfo, RaycastParams, OverlapParams, Ray, Enum
	G.task, G.typeof = task, mtypeof
	G.require = function(m) return M.require(m, context) end
	G.os = setmetatable({ clock = function() return M.now end, time = function() return 1764000000 + math.floor(M.now) end }, { __index = os })
	G.tick = function() return 1764000000 + M.now end
	G.time = function() return M.now end
	G.elapsedTime = function() return M.now end
	G.wait = function(t) return task.wait(t) end
	G.delay = function(t, f) return task.delay(t, f) end
	G.spawn = function(f) return task.defer(f) end
	G.warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do table.insert(parts, tostring(select(i, ...))) end
		report("warn", "warn(): " .. table.concat(parts, " "))
	end
	G.shared, G._G = M.shared, M.shared
	return G
end
M.shared = {}
local globalsByContext = { server = makeGlobals("server"), client = makeGlobals("client"), mock = makeGlobals("mock") }

local function compile(inst)
	local s = S[inst]
	if not s.source then error("no source for " .. fullName(inst), 3) end
	local f, err = loadstring(HEADER .. s.source, "@" .. (s.path or fullName(inst)))
	if not f then error("compile error in " .. (s.path or "?") .. ": " .. tostring(err), 3) end
	return f
end

function M.require(inst, context)
	if not isInstance(inst) then error("Attempted to call require with invalid argument(s).", 2) end
	if S[inst].class ~= "ModuleScript" then error("require: " .. fullName(inst) .. " is not a ModuleScript", 2) end
	local cache = caches[context]
	if cache[inst] ~= nil then return cache[inst] end
	if loading[inst] then error("Requested module was required recursively: " .. fullName(inst), 2) end
	loading[inst] = true
	local f = compile(inst)
	local prev = M.context
	M.context = context
	local res = table.pack(f({ G = globalsByContext[context] }, inst))
	M.context = prev
	loading[inst] = nil
	if res.n ~= 1 then error("Module code did not return exactly one value: " .. fullName(inst), 2) end
	cache[inst] = res[1]
	return res[1]
end

function M.runScript(inst, context)
	local f = compile(inst)
	task.spawn(function()
		M.context = context
		f({ G = globalsByContext[context] }, inst)
	end)
end

function M.runCharacterScripts(ch)
	for _, d in descendants(ch) do
		if S[d].class == "Script" and S[d].source then M.runScript(d, "server") end
		if S[d].class == "LocalScript" and S[d].source then M.runScript(d, "client") end
	end
end

-- build the DataModel from the source files (same mapping as build.py)
function M.loadSources()
	for path, src in SOURCES do
		local parts = string.split(path, "/")
		local parent = service(parts[1])
		for i = 2, #parts - 1 do
			local name = parts[i]
			local child = IMPL.Instance.FindFirstChild(parent, name)
			if not child then
				local cls = if name == "StarterPlayerScripts" or name == "StarterCharacterScripts" then name else "Folder"
				child = newInstance(cls)
				S[child].props.Name = name
				setParent(child, parent)
			end
			parent = child
		end
		local fname = parts[#parts]
		local cls, name
		if fname:match("%.server%.luau$") then
			cls, name = "Script", fname:gsub("%.server%.luau$", "")
		elseif fname:match("%.client%.luau$") then
			cls, name = "LocalScript", fname:gsub("%.client%.luau$", "")
		else
			cls, name = "ModuleScript", fname:gsub("%.luau$", "")
		end
		local inst = newInstance(cls)
		S[inst].props.Name = name
		S[inst].source = src
		S[inst].path = "src/" .. path
		setParent(inst, parent)
	end
	-- the no-regen Health script from build.py
	local scs = IMPL.Instance.FindFirstChild(starterPlayer, "StarterCharacterScripts")
	local h = newInstance("Script")
	S[h].props.Name = "Health"
	S[h].source = "-- disables default regen\n"
	S[h].path = "Health"
	setParent(h, scs)
end

function M.startServer()
	for _, d in descendants(services.ServerScriptService) do
		if S[d].class == "Script" then M.runScript(d, "server") end
	end
end

function M.addPlayer(name, userId)
	local pl = newInstance("Player")
	S[pl].props.Name = name
	S[pl].props.UserId = userId
	S[pl].props.DisplayName = name
	for _, cls in { "Backpack", "PlayerGui", "PlayerScripts" } do
		local x = newInstance(cls)
		S[x].props.Name = cls
		setParent(x, pl)
	end
	table.insert(M.players, pl)
	M.localPlayer = pl
	S[Players].props.LocalPlayer = pl
	setParent(pl, Players)
	sig(Players, "PlayerAdded"):Fire(pl)
	-- client: copy StarterPlayerScripts into PlayerScripts and run them
	local sps = IMPL.Instance.FindFirstChild(starterPlayer, "StarterPlayerScripts")
	local ps = IMPL.Instance.FindFirstChild(pl, "PlayerScripts")
	for _, c in S[sps].children do
		local cl = IMPL.Instance.Clone(c)
		setParent(cl, ps)
	end
	for _, d in descendants(ps) do
		if S[d].class == "LocalScript" then M.runScript(d, "client") end
	end
	return pl
end

function M.removePlayer(pl)
	sig(Players, "PlayerRemoving"):Fire(pl)
	for i, p in M.players do if p == pl then table.remove(M.players, i) end end
	local ch = S[pl].props.Character
	if ch then destroy(ch) end
	destroy(pl)
end

function M.closeServer()
	for _, fn in bindToClose do task.spawn(fn) end
end

-- helpers for scenarios
function M.findAll(root, pred)
	local out = {}
	for _, d in descendants(root) do
		if pred(d, S[d]) then table.insert(out, d) end
	end
	return out
end
function M.prompts(kind, filter)
	return M.findAll(workspace, function(d, s)
		return s.class == "ProximityPrompt" and s.attrs.Kind == kind and (not filter or filter(d))
	end)
end
function M.triggerPrompt(pp, pl)
	if not pp.Enabled then return false end
	local ppsvc = services.ProximityPromptService
	local prev = M.context
	M.context = "server"
	sig(pp, "Triggered"):Fire(pl)
	sig(ppsvc, "PromptTriggered"):Fire(pp, pl)
	M.context = prev
	return true
end
function M.buttons(root, textPattern)
	return M.findAll(root, function(d, s)
		return (s.class == "TextButton" or s.class == "ImageButton") and type(s.props.Text) == "string" and s.props.Text:find(textPattern) ~= nil
	end)
end
function M.click(btn)
	local prev = M.context
	M.context = "client"
	sig(btn, "Activated"):Fire(nil, 1)
	sig(btn, "MouseButton1Click"):Fire()
	M.context = prev
end
function M.texts(root)
	local out = {}
	for _, d in descendants(root) do
		local t = S[d].props.Text
		if type(t) == "string" and #t > 0 then table.insert(out, t) end
	end
	return out
end
M.services = services
M.Vector3, M.CFrame, M.Enum, M.Color3 = Vector3, CFrame, Enum, Color3

return M
