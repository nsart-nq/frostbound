--!nonstrict
-- Wildlife and temple creatures: part-built bodies driven by a Humanoid.
-- Deer flee (and sometimes charge when surprised), wolves hunt at night,
-- bears defend their space, creatures guard their camp and roam at night.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Island = require(ReplicatedStorage.Shared.Island)
local Util = require(script.Parent.Util)
local Remotes = require(script.Parent.Remotes)

local Animals = {}
Animals.list = {} :: { Model }

local folder = Instance.new("Folder")
folder.Name = "Animals"
folder.Parent = workspace

local SPECIES = {
	deer = { hp = 50, walk = 6, run = 26, dmg = 12, sense = 34, size = 1.0, color = Color3.fromRGB(122, 88, 56), loot = { raw_meat = 3, hide = 2, bone = 2 } },
	rabbit = { hp = 10, walk = 5, run = 22, dmg = 0, sense = 18, size = 0.35, color = Color3.fromRGB(150, 140, 126), loot = { raw_meat = 1, hide = 1 } },
	wolf = { hp = 60, walk = 8, run = 24, dmg = 10, sense = 55, size = 0.9, color = Color3.fromRGB(110, 110, 106), loot = { raw_meat = 2, hide = 1, bone = 2 } },
	bear = { hp = 230, walk = 6, run = 22, dmg = 28, sense = 22, size = 1.6, color = Color3.fromRGB(74, 54, 38), loot = { raw_meat = 6, hide = 4, bone = 4 } },
	creature = { hp = 90, walk = 7, run = 19, dmg = 14, sense = 46, size = 1.0, color = Color3.fromRGB(140, 146, 128), loot = { bone = 3, hide = 1, cloth = 1, feather = 3 } },
}
Animals.SPECIES = SPECIES

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t < 5 or t > 21
end

local function body(m: Model, root: BasePart, size: Vector3, offset: Vector3, color: Color3, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.CFrame = root.CFrame * CFrame.new(offset)
	p.CanCollide = false
	p.Massless = true
	if shape then p.Shape = shape end
	p.Parent = m
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	return p
end

function Animals.spawn(species: string, pos: Vector3, home: Vector3?): Model
	local spec = SPECIES[species]
	local s = spec.size
	local m = Instance.new("Model")
	m.Name = species
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = if species == "creature" then Vector3.new(2, 2, 1) else Vector3.new(1.6, 1.6, 3.2) * s
	root.Transparency = 1
	root.CFrame = CFrame.new(pos)
	root.Parent = m
	local c = spec.color
	if species == "creature" then
		body(m, root, Vector3.new(1.8, 2.4, 1.1), Vector3.new(0, 1.2, 0), c)
		local head = body(m, root, Vector3.new(1.2, 1.3, 1.2), Vector3.new(0, 3.1, -0.1), c:Lerp(Color3.new(1, 1, 1), 0.1), Enum.PartType.Ball)
		head.Name = "Head"
		for side = -1, 1, 2 do
			body(m, root, Vector3.new(0.35, 3.0, 0.35), Vector3.new(side * 1.25, 0.9, 0), c)          -- long arms
			body(m, root, Vector3.new(0.45, 2.4, 0.45), Vector3.new(side * 0.5, -1.0, 0), c:Lerp(Color3.new(0, 0, 0), 0.15)) -- legs
			local eye = body(m, root, Vector3.new(0.22, 0.22, 0.1), Vector3.new(side * 0.25, 3.2, -0.66), Color3.fromRGB(80, 255, 210), Enum.PartType.Ball)
			eye.Material = Enum.Material.Neon
			local horn = body(m, root, Vector3.new(0.18, 0.9, 0.18), Vector3.new(side * 0.35, 3.9, 0.1), Color3.fromRGB(220, 214, 190))
			horn.CFrame = horn.CFrame * CFrame.Angles(0, 0, side * -0.5)
		end
		local _ = head
	else
		body(m, root, Vector3.new(1.4, 1.5, 3.0) * s, Vector3.new(0, 0.4, 0) * s, c, Enum.PartType.Ball)
		local headPos = Vector3.new(0, 1.2, -1.7) * s
		if species == "deer" then headPos = Vector3.new(0, 2.0, -1.9) end
		body(m, root, Vector3.new(0.8, 0.8, 1.1) * s, headPos, c:Lerp(Color3.new(0, 0, 0), 0.1), Enum.PartType.Ball).Name = "Head"
		if species == "deer" then
			body(m, root, Vector3.new(0.4, 1.4, 0.4), Vector3.new(0, 1.3, -1.6), c)
			for side = -1, 1, 2 do
				local a = body(m, root, Vector3.new(0.12, 1.2, 0.12), Vector3.new(side * 0.35, 2.8, -1.8), Color3.fromRGB(200, 186, 150))
				a.CFrame = a.CFrame * CFrame.Angles(0, 0, side * -0.5)
			end
		elseif species == "rabbit" then
			for side = -1, 1, 2 do body(m, root, Vector3.new(0.12, 0.5, 0.08), Vector3.new(side * 0.1, 1.6, -1.6) * s, c) end
		elseif species == "wolf" then
			body(m, root, Vector3.new(0.25, 0.25, 1.1), Vector3.new(0, 0.6, 1.8), c)
			for side = -1, 1, 2 do
				local e = body(m, root, Vector3.new(0.12, 0.12, 0.05), Vector3.new(side * 0.2, 1.35, -2.25), Color3.fromRGB(255, 200, 90), Enum.PartType.Ball)
				e.Material = Enum.Material.Neon
			end
		end
		for _, lp in { Vector3.new(-0.5, -0.9, -1.0), Vector3.new(0.5, -0.9, -1.0), Vector3.new(-0.5, -0.9, 1.0), Vector3.new(0.5, -0.9, 1.0) } do
			body(m, root, Vector3.new(0.3, 1.6, 0.3) * s, lp * s, c:Lerp(Color3.new(0, 0, 0), 0.2))
		end
	end
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = spec.hp
	hum.Health = spec.hp
	hum.WalkSpeed = spec.walk
	hum.HipHeight = if species == "creature" then 2.2 else 1.6 * s
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("Animal", species)
	m:SetAttribute("Home", home or pos)
	m:SetAttribute("State", "wander")
	m.Parent = folder
	root:SetNetworkOwner(nil)
	hum.Died:Connect(function()
		m:SetAttribute("State", "dead")
		root.Anchored = true
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p ~= root then
				p.CFrame = p.CFrame * CFrame.Angles(0, 0, 0)
			end
		end
		root.CFrame = root.CFrame * CFrame.Angles(0, 0, math.pi / 2)
		local pp = Util.prompt(root, "Häuten", "Erlegtes Tier", 1.2)
		pp:SetAttribute("Kind", "corpse")
		task.delay(300, function() if m.Parent then m:Destroy() end end)
	end)
	table.insert(Animals.list, m)
	return m
end

local function nearestPlayer(pos: Vector3): (Player?, number)
	local best, bd = nil, math.huge
	for _, pl in Players:GetPlayers() do
		local ch = pl.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local h = ch and ch:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local d = (r.Position - pos).Magnitude
			if d < bd then best, bd = pl, d end
		end
	end
	return best, bd
end
Animals.nearestPlayer = nearestPlayer

local function think(m: Model)
	local species = m:GetAttribute("Animal")
	local spec = SPECIES[species]
	local hum = m:FindFirstChildOfClass("Humanoid")
	local root = m.PrimaryPart
	if not hum or not root or hum.Health <= 0 then return end
	local pl, d = nearestPlayer(root.Position)
	local state = m:GetAttribute("State")
	local home = m:GetAttribute("Home") or root.Position
	local prPos = pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") and pl.Character.HumanoidRootPart.Position
	local sense = spec.sense
	if pl and pl.Character and pl.Character:FindFirstChildOfClass("Humanoid") and pl.Character.Humanoid.MoveDirection.Magnitude < 0.1 then
		sense *= 0.6
	end
	local hurt = hum.Health < spec.hp
	local function wander()
		if math.random() < 0.35 then
			local a = math.random() * math.pi * 2
			local r = math.random(8, 30)
			local tgt = root.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			if (tgt - home).Magnitude > 80 then tgt = home end
			hum.WalkSpeed = spec.walk
			hum:MoveTo(Vector3.new(tgt.X, Island.height(tgt.X, tgt.Z) + 2, tgt.Z))
		end
		m:SetAttribute("State", "wander")
	end
	local function chase()
		hum.WalkSpeed = spec.run
		hum:MoveTo(prPos)
		m:SetAttribute("State", "chase")
		if d < 5 * math.max(spec.size, 1) and (m:GetAttribute("AttackCd") or 0) < os.clock() then
			m:SetAttribute("AttackCd", os.clock() + 1.4)
			local ph = pl.Character:FindFirstChildOfClass("Humanoid")
			if ph then ph:TakeDamage(spec.dmg * (0.8 + math.random() * 0.4)) end
			Remotes.notify(pl, if species == "bear" then "Der Bär greift an!" elseif species == "creature" then "Eine Kreatur greift an!" elseif species == "wolf" then "Ein Wolf beißt zu!" else "Der Hirsch greift an!", "warn")
		end
	end
	local function flee()
		hum.WalkSpeed = spec.run
		local away = (root.Position - prPos) * Vector3.new(1, 0, 1)
		if away.Magnitude < 0.1 then away = Vector3.new(1, 0, 0) end
		local tgt = root.Position + away.Unit * 40
		hum:MoveTo(Vector3.new(tgt.X, Island.height(tgt.X, tgt.Z) + 2, tgt.Z))
		m:SetAttribute("State", "flee")
	end
	if not pl then wander() return end
	if species == "deer" or species == "rabbit" then
		if state == "chase" and d < 8 then chase() return end
		if d < sense or hurt then
			if species == "deer" and d < 7 and state ~= "flee" and math.random() < 0.4 then chase() return end
			flee()
		else
			wander()
		end
	elseif species == "wolf" then
		if hum.Health < spec.hp * 0.3 then flee()
		elseif (isNight() or hurt) and d < sense then chase()
		else wander() end
	elseif species == "bear" then
		if d < sense or (hurt and d < 70) then chase() else wander() end
	elseif species == "creature" then
		local range = sense * (if isNight() then 1.6 else 1)
		if d < range and ((root.Position - home).Magnitude < 90 or isNight() or hurt) then chase()
		elseif (root.Position - home).Magnitude > 70 and not isNight() then
			hum.WalkSpeed = spec.walk
			hum:MoveTo(home)
		else wander() end
	end
end

local function spawnPoint(center: Vector3, minR: number, maxR: number, maxH: number): Vector3?
	for _ = 1, 8 do
		local a = math.random() * math.pi * 2
		local r = minR + math.random() * (maxR - minR)
		local x, z = center.X + math.cos(a) * r, center.Z + math.sin(a) * r
		if math.abs(x) < 1000 and math.abs(z) < 1000 then
			local h = Island.height(x, z)
			if h > 3 and h < maxH and not Island.isLake(x, z) then
				return Vector3.new(x, h + 3, z)
			end
		end
	end
	return nil
end

function Animals.run(campSpawns: { Vector3 })
	local reported = {}
	-- AI tick
	task.spawn(function()
		while true do
			for i = #Animals.list, 1, -1 do
				local m = Animals.list[i]
				if not m.Parent then
					table.remove(Animals.list, i)
				else
					local ok, err = pcall(think, m)
					if not ok and not reported[tostring(err)] then
						reported[tostring(err)] = true
						warn("[Frostbound] animal AI: " .. tostring(err))
					end
				end
			end
			task.wait(0.4)
		end
	end)
	-- population manager around players
	task.spawn(function()
		while true do
			task.wait(3)
			local counts = {}
			for _, m in Animals.list do
				local sp = m:GetAttribute("Animal")
				counts[sp] = (counts[sp] or 0) + 1
				-- despawn animals far away from everyone
				local _, d = nearestPlayer(m.PrimaryPart and m.PrimaryPart.Position or Vector3.zero)
				if sp ~= "creature" and d > 450 then m:Destroy() end
			end
			local players = Players:GetPlayers()
			if #players > 0 then
				local pl = players[math.random(1, #players)]
				local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
				if r then
					local want = { deer = 4 + #players * 2, rabbit = 3 + #players, wolf = if isNight() then 3 + #players else 0, bear = 1 }
					for sp, n in want do
						if (counts[sp] or 0) < n then
							local pos = spawnPoint(r.Position, 110, 220, if sp == "bear" then Island.SNOW_LINE + 30 else Island.SNOW_LINE)
							if pos then
								local pack = if sp == "wolf" then 3 else 1
								for k = 1, pack do
									Animals.spawn(sp, pos + Vector3.new(k * 3, 0, k * 2))
								end
							end
						end
					end
				end
			end
			if (counts.creature or 0) < 5 and #campSpawns > 0 then
				local cp = campSpawns[math.random(1, #campSpawns)]
				Animals.spawn("creature", cp, Island.places.camp)
			end
		end
	end)
end

return Animals
