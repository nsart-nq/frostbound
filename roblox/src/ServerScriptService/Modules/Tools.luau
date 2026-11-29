--!nonstrict
-- The starting tools (axe, knife, flint) plus crafted spear and torch as Roblox Tools.
-- Hits are resolved on the server in front of the character.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Inventory = require(script.Parent.Inventory)
local Forest = require(script.Parent.Forest)
local Remotes = require(script.Parent.Remotes)

local Tools = {}

local function weldTo(handle: BasePart, p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
end

local function makeTool(id: string): Tool
	local t = Instance.new("Tool")
	t.Name = Config.Items[id].name
	t.ToolTip = Config.Items[id].name
	t.CanBeDropped = false
	t:SetAttribute("ItemId", id)
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.CanCollide = false
	h.Massless = true
	h.Material = Enum.Material.Wood
	h.Color = Color3.fromRGB(150, 104, 62)
	if id == "axe" then
		h.Size = Vector3.new(0.3, 3.2, 0.3)
		t.Grip = CFrame.new(0, -1.1, 0)
		local head = Instance.new("Part")
		head.Size = Vector3.new(0.25, 0.9, 1.4)
		head.Material = Enum.Material.Metal
		head.Color = Color3.fromRGB(150, 154, 160)
		head.CFrame = h.CFrame * CFrame.new(0, 1.35, -0.5)
		head.Parent = t
		weldTo(h, head)
	elseif id == "knife" then
		h.Size = Vector3.new(0.25, 0.8, 0.25)
		h.Color = Color3.fromRGB(46, 38, 32)
		t.Grip = CFrame.new(0, -0.1, 0)
		local blade = Instance.new("Part")
		blade.Size = Vector3.new(0.06, 1.2, 0.3)
		blade.Material = Enum.Material.Metal
		blade.Color = Color3.fromRGB(190, 194, 200)
		blade.CFrame = h.CFrame * CFrame.new(0, 1.0, 0)
		blade.Parent = t
		weldTo(h, blade)
	elseif id == "flint" then
		h.Size = Vector3.new(0.5, 0.35, 0.4)
		h.Material = Enum.Material.Slate
		h.Color = Color3.fromRGB(70, 70, 78)
		t.Grip = CFrame.new()
	elseif id == "spear" then
		h.Size = Vector3.new(0.25, 6, 0.25)
		t.Grip = CFrame.new(0, -0.8, 0)
		local tip = Instance.new("Part")
		tip.Size = Vector3.new(0.3, 0.9, 0.3)
		tip.Material = Enum.Material.Slate
		tip.Color = Color3.fromRGB(110, 106, 100)
		tip.CFrame = h.CFrame * CFrame.new(0, 3.3, 0)
		tip.Parent = t
		weldTo(h, tip)
	elseif id == "rifle" then
		-- stock + receiver along -Z (forward), barrel and scope on top
		h.Size = Vector3.new(0.26, 0.5, 2.0)
		h.Color = Color3.fromRGB(92, 64, 40)
		t.Grip = CFrame.new(0, -0.15, 0.35)
		local function metal(size: Vector3, cf: CFrame, shape: Enum.PartType?)
			local p = Instance.new("Part")
			p.Size = size
			p.Material = Enum.Material.Metal
			p.Color = Color3.fromRGB(46, 48, 50)
			if shape then p.Shape = shape end
			p.CFrame = h.CFrame * cf
			p.Parent = t
			weldTo(h, p)
			return p
		end
		metal(Vector3.new(2.6, 0.14, 0.14), CFrame.new(0, 0.12, -2.2) * CFrame.Angles(0, math.pi / 2, 0), Enum.PartType.Cylinder)
		metal(Vector3.new(1.2, 0.24, 0.24), CFrame.new(0, 0.45, -0.5) * CFrame.Angles(0, math.pi / 2, 0), Enum.PartType.Cylinder)
		metal(Vector3.new(0.08, 0.2, 0.08), CFrame.new(0, 0.3, -0.5))
		local muzzle = metal(Vector3.new(0.18, 0.18, 0.18), CFrame.new(0, 0.12, -3.5))
		muzzle.Name = "Muzzle"
		muzzle.Transparency = 1
	elseif id == "torch" then
		h.Size = Vector3.new(0.3, 2.2, 0.3)
		t.Grip = CFrame.new(0, -0.5, 0)
		local f = Instance.new("Fire")
		f.Size = 2
		f.Heat = 4
		f.Parent = h
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 160, 80)
		l.Range = 22
		l.Brightness = 2
		l.Shadows = true
		l.Parent = h
	end
	h.Parent = t
	if id == "rifle" then
		return t -- shots come from the client aim (Remotes.Shoot), see Tools.shoot
	end
	local cd = 0
	t.Activated:Connect(function()
		local ch = t.Parent
		local pl = game:GetService("Players"):GetPlayerFromCharacter(ch)
		if not pl or os.clock() < cd then return end
		cd = os.clock() + (if id == "axe" then 0.7 elseif id == "spear" then 0.65 else 0.45)
		-- play the default slash animation
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = t
		game:GetService("Debris"):AddItem(anim, 0.5)
		Tools.hit(pl, id)
	end)
	return t
end

local DMG = { axe = 22, knife = 14, spear = 26, flint = 3, torch = 8 }

function Tools.hit(pl: Player, id: string)
	local ch = pl.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local reach = if id == "spear" then 7 else 5.5
	local center = root.Position + root.CFrame.LookVector * (reach * 0.6)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ch }
	local parts = workspace:GetPartBoundsInRadius(center, reach * 0.6, params)
	local done = {}
	for _, p in parts do
		local m = p:FindFirstAncestorOfClass("Model")
		if m and not done[m] then
			done[m] = true
			if m:GetAttribute("TreeHP") then
				if id == "axe" then
					local felled = Forest.damage(m, DMG.axe, root.Position)
					if felled then
						local n = (pl:GetAttribute("TreesCut") or 0) + 1
						pl:SetAttribute("TreesCut", n)
						if n == 25 then Remotes.Achievement:FireClient(pl, "Holzfäller", "25 Bäume gefällt.") end
					end
				elseif id == "knife" and math.random() < 0.3 then
					Inventory.add(pl, "stick", 1)
				end
				return
			elseif m:GetAttribute("Animal") then
				local hum = m:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					hum:TakeDamage(DMG[id] or 4)
					m:SetAttribute("Hurt", true)
					if hum.Health <= 0 and m:GetAttribute("Animal") ~= "creature" and not pl:GetAttribute("Hunter") then
						pl:SetAttribute("Hunter", true)
						Remotes.Achievement:FireClient(pl, "Jäger", "Dein erstes Tier erlegt.")
					end
				end
				return
			elseif m.Name == "Bush" or m.Name == "BerryBush" then
				if id == "knife" then Inventory.add(pl, "fiber", 1) end
				return
			elseif m:GetAttribute("Structure") and m:GetAttribute("Built") and id == "axe" and m:GetAttribute("Owner") == pl.UserId then
				local hp = (m:GetAttribute("HP") or 60) - DMG.axe
				m:SetAttribute("HP", hp)
				if hp <= 0 then
					local cost = Config.Blueprints[m:GetAttribute("Structure")].cost
					for k, n in cost do Inventory.add(pl, k, math.ceil(n / 2)) end
					m:Destroy()
				end
				return
			end
		elseif p:GetAttribute("Rock") and id == "axe" and math.random() < 0.25 then
			Inventory.add(pl, "stone", 1)
			return
		end
	end
end

-- Rifle shot: the client sends the point it aims at, the server fires from the
-- character's head, checks equipment, ammo and cooldown and resolves the hit.
local shotCd: { [Player]: number } = {}
function Tools.shoot(pl: Player, target: Vector3)
	if typeof(target) ~= "Vector3" or target ~= target then return end
	local ch = pl.Character
	local head = ch and ch:FindFirstChild("Head")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not head or not hum or hum.Health <= 0 then return end
	local equipped = false
	for _, t in ch:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("ItemId") == "rifle" then equipped = true end
	end
	if not equipped then return end
	if (shotCd[pl] or 0) > os.clock() then return end
	shotCd[pl] = os.clock() + 1.1
	if not Inventory.remove(pl, "ammo", 1) then
		Remotes.notify(pl, "Keine Patronen mehr", "warn")
		return
	end
	local origin = (head :: BasePart).Position
	local dir = target - origin
	if dir.Magnitude < 0.5 then return end
	dir = dir.Unit * 900
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ch }
	params.IgnoreWater = true
	local hit = workspace:Raycast(origin, dir, params)
	local hitPos = if hit then hit.Position else origin + dir
	Remotes.ShotFx:FireAllClients(origin, hitPos)
	if not hit then return end
	local m = hit.Instance:FindFirstAncestorOfClass("Model")
	if m and m:GetAttribute("Animal") then
		local ah = m:FindFirstChildOfClass("Humanoid")
		if ah and ah.Health > 0 then
			ah:TakeDamage(if hit.Instance.Name == "Head" then 400 else 120)
			m:SetAttribute("Hurt", true)
			if ah.Health <= 0 and not pl:GetAttribute("Sniper") and (hitPos - origin).Magnitude > 60 then
				pl:SetAttribute("Sniper", true)
				Remotes.Achievement:FireClient(pl, "Scharfschütze", "Ein Tier aus über 60 m Entfernung erlegt.")
			end
		end
	end
end

function Tools.give(pl: Player)
	local backpack = pl:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	for _, id in Config.ToolOrder do
		local have = Inventory.has(pl, id)
		local existing = nil
		for _, t in backpack:GetChildren() do
			if t:GetAttribute("ItemId") == id then existing = t end
		end
		if pl.Character then
			for _, t in pl.Character:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("ItemId") == id then existing = t end
			end
		end
		if have and not existing then
			makeTool(id).Parent = backpack
		elseif not have and existing then
			existing:Destroy()
		end
	end
end

return Tools
