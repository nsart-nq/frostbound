--!nonstrict
-- Survival stats per player (server authoritative): food, water, warmth, wetness.
-- Health is the Humanoid's health. Values live in a "Stats" folder (replicated).
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Island = require(ReplicatedStorage.Shared.Island)
local Remotes = require(script.Parent.Remotes)
local Inventory = require(script.Parent.Inventory)

local Survival = {}

function Survival.stats(player: Player): Folder
	local f = player:FindFirstChild("Stats")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Stats"
		for name, v in { Food = 85, Water = 80, Warmth = 80, Wet = 0, Temp = 8 } do
			local n = Instance.new("NumberValue")
			n.Name = name
			n.Value = v
			n.Parent = f
		end
		f.Parent = player
	end
	return f
end

function Survival.get(player: Player, k: string): number
	return Survival.stats(player)[k].Value
end

function Survival.set(player: Player, k: string, v: number)
	Survival.stats(player)[k].Value = math.clamp(v, -100, 100)
end

-- ambient temperature in °C at a position
function Survival.ambient(pos: Vector3, underground: boolean): number
	if underground then return 9 end
	local tod = Lighting.ClockTime
	local t = 4 + math.sin((tod - 9) / 24 * math.pi * 2) * 7
	t -= math.max(pos.Y - 20, 0) * 0.045
	t -= (workspace:GetAttribute("CloudCover") or 0.3) * 2 + (if workspace:GetAttribute("Raining") then 3 else 0)
	return t
end

local function nearFire(pos: Vector3): number
	local best = 0
	for _, f in CollectionService:GetTagged("Fire") do
		if f:IsA("BasePart") and f:GetAttribute("Lit") then
			local d = (f.Position - pos).Magnitude
			local r = f:GetAttribute("Radius") or 14
			if d < r then best = math.max(best, 1 - d / r) end
		end
	end
	return best
end

local function sheltered(pos: Vector3): boolean
	for _, s in CollectionService:GetTagged("Shelter") do
		local p = if s:IsA("Model") then s:GetPivot().Position else (s :: BasePart).Position
		if (p - pos).Magnitude < (s:GetAttribute("ShelterRadius") or 8) then return true end
	end
	return false
end

function Survival.run()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, pl in Players:GetPlayers() do
				local ch = pl.Character
				local hum = ch and ch:FindFirstChildOfClass("Humanoid")
				local root = ch and ch:FindFirstChild("HumanoidRootPart")
				if hum and root and hum.Health > 0 and pl:GetAttribute("Ready") then
					local pos = root.Position
					local under = pos.Y < -100
					local sprint = hum.WalkSpeed > 20 and hum.MoveDirection.Magnitude > 0.1
					local food = Survival.get(pl, "Food") - 0.045 * (if sprint then 1.6 else 1)
					local water = Survival.get(pl, "Water") - 0.075 * (if sprint then 1.6 else 1)
					local wet = Survival.get(pl, "Wet")
					local fire = nearFire(pos)
					local shelter = under or sheltered(pos)
					local swimming = hum:GetState() == Enum.HumanoidStateType.Swimming
					if swimming then
						wet = 100
					elseif workspace:GetAttribute("Raining") and not shelter then
						wet = math.min(wet + 2.2, 100)
					else
						wet = math.max(wet - (0.45 + fire * 4 + (if Lighting.ClockTime > 7 and Lighting.ClockTime < 19 then 0.4 else 0)), 0)
					end
					local amb = Survival.ambient(pos, under)
					local felt = amb - wet * 0.12 + fire * 28 + (if shelter then 6 else 0) + (if pl:GetAttribute("FurCoat") then 12 else 0) + (if sprint then 4 else 0)
					local target = math.clamp(50 + (felt - 8) * 4, 0, 100)
					local warmth = Survival.get(pl, "Warmth")
					warmth += math.clamp(target - warmth, -0.55, 1.6)
					Survival.set(pl, "Food", math.max(food, 0))
					Survival.set(pl, "Water", math.max(water, 0))
					Survival.set(pl, "Wet", wet)
					Survival.set(pl, "Warmth", warmth)
					Survival.set(pl, "Temp", amb)
					local dmg = 0
					if food <= 0 then dmg += 0.35 end
					if water <= 0 then dmg += 0.5 end
					if warmth < 15 then dmg += (15 - warmth) * 0.05 end
					if dmg > 0 then
						hum:TakeDamage(dmg)
					elseif food > 40 and water > 40 and warmth > 35 and hum.Health < hum.MaxHealth then
						hum.Health = math.min(hum.Health + 0.15, hum.MaxHealth)
					end
					-- summit achievement
					local peak = Island.places.peak
					if peak and not pl:GetAttribute("Summit") and pos.Y > peak.Y - 14 and (Vector2.new(pos.X, pos.Z) - Vector2.new(peak.X, peak.Z)).Magnitude < 60 then
						pl:SetAttribute("Summit", true)
						Remotes.Achievement:FireClient(pl, "Gipfelstürmer", "Du hast den eisigen Gipfel erreicht. Ganz schön kalt hier oben!")
					end
				end
			end
		end
	end)
end

function Survival.consume(pl: Player, id: string): boolean
	local Config = require(ReplicatedStorage.Shared.Config)
	local def = Config.Items[id]
	if not def or not Inventory.has(pl, id) then return false end
	local hum = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
	if def.kind == "food" then
		Inventory.remove(pl, id)
		Survival.set(pl, "Food", Survival.get(pl, "Food") + (def.food or 0))
		Survival.set(pl, "Water", Survival.get(pl, "Water") + (def.water or 0))
		if def.raw and math.random() < 0.35 and hum then
			hum:TakeDamage(6)
			Remotes.notify(pl, "Dir wird schlecht. Rohes Fleisch war keine gute Idee.", "warn")
		end
		return true
	elseif def.kind == "drink" then
		Inventory.remove(pl, id)
		Survival.set(pl, "Water", Survival.get(pl, "Water") + (def.water or 0))
		return true
	elseif def.kind == "medical" then
		Inventory.remove(pl, id)
		if hum then hum.Health = math.min(hum.Health + (def.heal or 0), hum.MaxHealth) end
		return true
	elseif def.kind == "wear" then
		pl:SetAttribute("FurCoat", not pl:GetAttribute("FurCoat"))
		Remotes.notify(pl, if pl:GetAttribute("FurCoat") then "Fellmantel angezogen" else "Fellmantel ausgezogen", "info")
		return true
	end
	return false
end

return Survival
