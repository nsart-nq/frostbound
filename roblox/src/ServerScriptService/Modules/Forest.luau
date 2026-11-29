--!nonstrict
-- Spruce and birch forest, rocks, berry bushes and loose pickups.
-- Trees can be chopped with the axe: they fall over physically and leave logs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Island = require(ReplicatedStorage.Shared.Island)
local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(script.Parent.Util)

local Forest = {}
Forest.folder = nil :: Folder?
Forest.treeCount = 0

local rng = Random.new(4711)

local SPRUCE_DARK = { Color3.fromRGB(38, 62, 40), Color3.fromRGB(44, 70, 44), Color3.fromRGB(34, 56, 38) }
local BARK = Color3.fromRGB(86, 66, 50)

-- A conifer: trunk + stacked flattened ellipsoid tiers (rotation independent,
-- so the silhouette is always correct) shrinking towards the tip.
local function spruce(parent: Instance, pos: Vector3, scale: number, yaw: number): Model
	local m = Instance.new("Model")
	m.Name = "Spruce"
	local H = 15 * scale
	local trunk = Util.part(m, Vector3.new(H * 0.95, 1.1 * scale, 1.1 * scale), CFrame.new(pos + Vector3.new(0, H * 0.45, 0)) * CFrame.Angles(0, 0, math.pi / 2), BARK, Enum.Material.Wood, Enum.PartType.Cylinder)
	trunk.Name = "Trunk"
	local col = SPRUCE_DARK[rng:NextInteger(1, #SPRUCE_DARK)]
	local tiers = 5
	for t = 0, tiers - 1 do
		local f = t / (tiers - 1)
		local w = (9.5 - f * 7.2) * scale
		local th = (2.6 - f * 0.6) * scale
		local y = (3.2 + f * 9.6) * scale
		local c = Util.part(m, Vector3.new(w, th, w), CFrame.new(pos + Vector3.new(0, y, 0)) * CFrame.Angles(0, yaw + t, 0), col:Lerp(Color3.fromRGB(64, 92, 54), f * 0.45), Enum.Material.Grass, Enum.PartType.Ball)
		c.CastShadow = true
	end
	local tip = Util.part(m, Vector3.new(1.4, 3.2, 1.4) * scale, CFrame.new(pos + Vector3.new(0, 14.6 * scale, 0)), col, Enum.Material.Grass, Enum.PartType.Ball)
	tip.CastShadow = true
	m.PrimaryPart = trunk
	m:SetAttribute("TreeHP", 100)
	m:SetAttribute("Logs", if scale > 1.1 then 3 else 2)
	m.Parent = parent
	return m
end

local function birch(parent: Instance, pos: Vector3, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "Birch"
	local H = 11 * scale
	local trunk = Util.part(m, Vector3.new(H, 0.8 * scale, 0.8 * scale), CFrame.new(pos + Vector3.new(0, H / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(225, 222, 212), Enum.Material.Concrete, Enum.PartType.Cylinder)
	trunk.Name = "Trunk"
	for i = 1, 3 do
		local off = Vector3.new(rng:NextNumber(-2, 2), H * (0.7 + i * 0.08), rng:NextNumber(-2, 2)) * Vector3.new(scale, 1, scale)
		local r = rng:NextNumber(4.5, 6) * scale
		local leaf = Util.part(m, Vector3.new(r, r * 0.85, r), CFrame.new(pos + off), Color3.fromRGB(108, 132, 52):Lerp(Color3.fromRGB(160, 150, 60), rng:NextNumber(0, 0.35)), Enum.Material.Grass, Enum.PartType.Ball)
		leaf.CastShadow = true
	end
	m.PrimaryPart = trunk
	m:SetAttribute("TreeHP", 70)
	m:SetAttribute("Logs", 2)
	m.Parent = parent
	return m
end

local function rock(parent: Instance, pos: Vector3, scale: number)
	local p = Util.part(parent, Vector3.new(6, 4, 5) * scale, CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)), Color3.fromRGB(112, 110, 106):Lerp(Color3.fromRGB(90, 96, 80), rng:NextNumber()), Enum.Material.Slate, Enum.PartType.Ball)
	p:SetAttribute("Rock", true)
end

local function bush(parent: Instance, pos: Vector3, berries: boolean)
	local m = Instance.new("Model")
	m.Name = if berries then "BerryBush" else "Bush"
	for i = 1, 3 do
		Util.part(m, Vector3.new(3.2, 2.6, 3.2) * rng:NextNumber(0.8, 1.2), CFrame.new(pos + Vector3.new(rng:NextNumber(-1, 1), 1.1, rng:NextNumber(-1, 1))), Color3.fromRGB(52, 78, 38), Enum.Material.Grass, Enum.PartType.Ball).CanCollide = false
	end
	if berries then
		for i = 1, 10 do
			local a = rng:NextNumber(0, 6.28)
			Util.part(m, Vector3.new(0.35, 0.35, 0.35), CFrame.new(pos + Vector3.new(math.cos(a) * 1.6, rng:NextNumber(1, 2.4), math.sin(a) * 1.6)), Color3.fromRGB(70, 60, 150), Enum.Material.SmoothPlastic, Enum.PartType.Ball).CanCollide = false
		end
		local pp = Util.prompt(m:GetChildren()[1], "Beeren pflücken", "Blaubeerbusch", 0.4)
		pp:SetAttribute("Kind", "berries")
	end
	m.Parent = parent
end

-- loose pickup lying on the ground
function Forest.pickup(parent: Instance, item: string, n: number, pos: Vector3): BasePart
	local def = Config.Items[item]
	local size = Vector3.new(1, 0.5, 1)
	local shape: Enum.PartType? = nil
	local mat = Enum.Material.SmoothPlastic
	if item == "stick" then
		size = Vector3.new(3.2, 0.3, 0.3); shape = Enum.PartType.Cylinder; mat = Enum.Material.Wood
	elseif item == "stone" then
		size = Vector3.new(0.9, 0.6, 0.8); shape = Enum.PartType.Ball; mat = Enum.Material.Slate
	elseif item == "log" then
		size = Vector3.new(7, 1.4, 1.4); shape = Enum.PartType.Cylinder; mat = Enum.Material.Wood
	elseif item == "fiber" or item == "herbs" then
		size = Vector3.new(0.8, 1.4, 0.8); mat = Enum.Material.Grass
	elseif item == "mushroom" then
		size = Vector3.new(0.7, 0.6, 0.7); shape = Enum.PartType.Ball; mat = Enum.Material.SmoothPlastic
	elseif item == "map" then
		size = Vector3.new(1.4, 0.05, 1); mat = Enum.Material.Fabric
	end
	local p = Util.part(parent, size, CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), if def then def.color else Color3.new(1, 1, 1), mat, shape)
	p.CanCollide = item == "log"
	local pp = Util.prompt(p, "Aufheben", if def then def.name else item, 0, 8)
	pp:SetAttribute("Kind", "pickup")
	pp:SetAttribute("Item", item)
	pp:SetAttribute("Count", n)
	return p
end

function Forest.build(onProgress: ((number) -> ())?)
	local folder = Instance.new("Folder")
	folder.Name = "Forest"
	folder.Parent = workspace
	Forest.folder = folder
	local step = 13
	local n = Island.SIZE // step
	local count = 0
	for j = 0, n - 1 do
		for i = 0, n - 1 do
			local x = -Island.HALF + (i + rng:NextNumber()) * step
			local z = -Island.HALF + (j + rng:NextNumber()) * step
			local h = Island.height(x, z)
			if h > 3.5 and not Island.nearPlace(x, z, 1.15) and not Island.isLake(x, z) then
				local hx = Island.height(x + 2, z) - h
				local hz = Island.height(x, z + 2) - h
				local slope = math.sqrt(hx * hx + hz * hz) / 2
				local dens = Island.forestDensity(x, z)
				local alt = math.clamp((h - 140) / (Island.SNOW_LINE + 30 - 140), 0, 1)
				local r = rng:NextNumber()
				if slope < 0.55 and h < Island.SNOW_LINE + 30 and r < dens * 0.75 * (1 - alt * 0.7) + 0.01 then
					local low = h < 70 and rng:NextNumber() < 0.2 + (1 - dens) * 0.4
					local sc = rng:NextNumber(0.8, 1.3) * (1 - alt * 0.4)
					if low then
						birch(folder, Vector3.new(x, h - 0.3, z), sc)
					else
						spruce(folder, Vector3.new(x, h - 0.3, z), sc, rng:NextNumber(0, 6.28))
					end
					count += 1
				elseif r < 0.03 + slope * 0.12 then
					rock(folder, Vector3.new(x, h + 0.3, z), rng:NextNumber(0.4, 1.6) * (1 + slope))
				elseif h < Island.SNOW_LINE - 60 and slope < 0.4 and r < 0.07 + dens * 0.05 then
					bush(folder, Vector3.new(x, h, z), rng:NextNumber() < 0.25)
				elseif h < Island.SNOW_LINE and r < 0.13 + dens * 0.1 then
					local item = if r < 0.09 then "stick" elseif r < 0.11 then "stone" elseif dens > 0.4 then "mushroom" else "fiber"
					Forest.pickup(folder, item, 1, Vector3.new(x, h, z))
				end
			end
		end
		if j % 6 == 0 then
			if onProgress then onProgress(j / n) end
			task.wait()
		end
	end
	Forest.treeCount = count
end

-- Axe hit on a tree model. Returns true when the tree falls.
function Forest.damage(tree: Model, dmg: number, from: Vector3): boolean
	local hp = (tree:GetAttribute("TreeHP") or 0) - dmg
	tree:SetAttribute("TreeHP", hp)
	if hp > 0 then
		return false
	end
	tree:SetAttribute("TreeHP", nil)
	local trunk = tree.PrimaryPart
	if not trunk then
		tree:Destroy()
		return true
	end
	local base = trunk.Position - Vector3.new(0, trunk.Size.X / 2, 0)
	-- weld everything to the trunk and let physics topple it away from the player
	for _, p in tree:GetDescendants() do
		if p:IsA("BasePart") and p ~= trunk then
			local w = Instance.new("WeldConstraint")
			w.Part0 = trunk
			w.Part1 = p
			w.Parent = trunk
		end
	end
	for _, p in tree:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = p == trunk
		end
	end
	local away = (trunk.Position - from) * Vector3.new(1, 0, 1)
	if away.Magnitude < 0.1 then away = Vector3.new(1, 0, 0) end
	away = away.Unit
	trunk:ApplyImpulse(away * trunk.AssemblyMass * 6)
	trunk:ApplyAngularImpulse(away:Cross(Vector3.yAxis) * -trunk.AssemblyMass * 25)
	task.delay(3.2, function()
		local dir = away
		local logs = tree:GetAttribute("Logs") or 2
		for i = 1, logs do
			local p = base + dir * (3 + i * 5)
			Forest.pickup(Forest.folder or workspace, "log", 1, Vector3.new(p.X, Island.height(p.X, p.Z) + 0.2, p.Z))
		end
		for i = 1, 3 do
			local p = base + dir * rng:NextNumber(3, 12) + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))
			Forest.pickup(Forest.folder or workspace, "stick", 1, Vector3.new(p.X, Island.height(p.X, p.Z), p.Z))
		end
		tree:Destroy()
	end)
	return true
end

return Forest
