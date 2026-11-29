--!strict
-- Small helpers shared by the server modules.
local Util = {}

function Util.part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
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
	p.Parent = parent
	return p
end

function Util.wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

function Util.corner(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): CornerWedgePart
	local p = Instance.new("CornerWedgePart")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

-- cylinder between two world points
function Util.cyl(parent: Instance, a: Vector3, b: Vector3, r: number, color: Color3, material: Enum.Material): Part
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	return Util.part(parent, Vector3.new(len, r * 2, r * 2), cf, color, material, Enum.PartType.Cylinder)
end

function Util.prompt(parent: Instance, action: string, object: string, hold: number?, dist: number?): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = hold or 0
	pp.MaxActivationDistance = dist or 9
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.Parent = parent
	return pp
end

function Util.light(parent: Instance, color: Color3, brightness: number, range: number, shadows: boolean?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = shadows or false
	l.Parent = parent
	return l
end

function Util.groundAt(x: number, z: number): number
	local Island = require(game:GetService("ReplicatedStorage").Shared.Island)
	return Island.height(x, z)
end

return Util
