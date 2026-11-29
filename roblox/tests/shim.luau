-- Minimal Roblox datatype shims so shared modules can be tested with the standalone luau CLI.
local V2 = {}
V2.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y) end
	return V2[k]
end
function V2.new(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end
V2.__add = function(a, b) return V2.new(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) return V2.new(a.X - b.X, a.Y - b.Y) end
V2.__mul = function(a, b) if type(b) == "number" then return V2.new(a.X * b, a.Y * b) end return V2.new(a.X * b.X, a.Y * b.Y) end
function V2.Dot(a, b) return a.X * b.X + a.Y * b.Y end
local V3 = {}
V3.__index = V3
function V3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
return { Vector2 = V2, Vector3 = V3 }
