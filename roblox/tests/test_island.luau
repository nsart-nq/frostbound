local shim = require("./shim")
Vector2 = shim.Vector2
Vector3 = shim.Vector3
local Island = require("./_island_build")
local t0 = os.clock()
Island.init()
print("init s", os.clock() - t0)
for k, v in Island.places do print(k, math.floor(v.X), math.floor(v.Y), math.floor(v.Z)) end
print("lakeY", Island.lakeY)
local t1 = os.clock()
local n, mn, mx = 0, 1e9, -1e9
for j = 0, 511 do
	for i = 0, 511 do
		local h = Island.height(-1024 + i * 4, -1024 + j * 4)
		n += 1
		if h < mn then mn = h end
		if h > mx then mx = h end
	end
end
print("heights", n, "min", mn, "max", mx, "time", os.clock() - t1)
