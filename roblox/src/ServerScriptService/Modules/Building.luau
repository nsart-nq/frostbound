--!nonstrict
-- Build book on the server: blueprints are placed as ghosts and filled with
-- materials (like Sons of the Forest), then become real structures.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Config = require(ReplicatedStorage.Shared.Config)
local Structures = require(ReplicatedStorage.Shared.Structures)
local Util = require(script.Parent.Util)
local Inventory = require(script.Parent.Inventory)
local Remotes = require(script.Parent.Remotes)

local Building = {}
Building.folder = nil :: Folder?

local function remainingText(rem: { [string]: number }): string
	local parts = {}
	for k, n in rem do
		local def = Config.Items[k]
		table.insert(parts, n .. "× " .. (if def then def.name else k))
	end
	return table.concat(parts, ", ")
end

local function setGhostLook(model: Model, progress: number)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			p.Transparency = 0.75 - progress * 0.45
		end
	end
end

local function finish(model: Model, id: string)
	local cf = model:GetPivot()
	local owner = model:GetAttribute("Owner")
	model:Destroy()
	local real = Structures.build(id, cf, false)
	real:SetAttribute("Structure", id)
	real:SetAttribute("Owner", owner)
	real:SetAttribute("Built", true)
	real.Parent = Building.folder
	Building.activate(real, id)
	return real
end

function Building.activate(real: Model, id: string)
	local root = real.PrimaryPart
	if id == "campfire" or id == "big_fire" then
		local spot = real:FindFirstChild("FireSpot") :: BasePart
		spot:AddTag("Fire")
		spot:SetAttribute("Radius", if id == "big_fire" then 22 else 14)
		spot:SetAttribute("Lit", real:GetAttribute("Lit") or false)
		local pp = Util.prompt(spot, "Feuer entzünden", "Lagerfeuer", 0.6)
		pp:SetAttribute("Kind", "campfire")
		Building.setFire(spot, spot:GetAttribute("Lit"))
	elseif id == "lean_to" or id == "log_cabin" then
		real:AddTag("Shelter")
		real:SetAttribute("ShelterRadius", if id == "lean_to" then 6 else 9)
	elseif id == "bed" or id == "leaf_bed" then
		local pp = Util.prompt(root, "Schlafen & Speichern", Config.Blueprints[id].name, 0.5)
		pp:SetAttribute("Kind", "bed")
		real:AddTag("Bed")
	elseif id == "rain_collector" then
		local pp = Util.prompt(root, "Trinken", "Regensammler", 0.5)
		pp:SetAttribute("Kind", "collector")
	elseif id == "drying_rack" then
		local pp = Util.prompt(root, "Fleisch aufhängen", "Trockengestell", 0.5)
		pp:SetAttribute("Kind", "drying")
	elseif id == "solar_lamp" then
		local bulb = real:FindFirstChild("Bulb")
		if bulb then
			local l = Util.light(bulb, Color3.fromRGB(255, 230, 190), 2.2, 28, true)
			l.Name = "LampLight"
		end
	end
	-- structures can be torn down with the axe (attribute used by Tools)
	real:SetAttribute("Structure", id)
end

function Building.setFire(spot: BasePart, lit: boolean)
	spot:SetAttribute("Lit", lit)
	local fire = spot:FindFirstChildOfClass("Fire")
	local light = spot:FindFirstChildOfClass("PointLight")
	if lit then
		if not fire then
			fire = Instance.new("Fire")
			fire.Size = 5
			fire.Heat = 8
			fire.Parent = spot
		end
		if not light then
			light = Util.light(spot, Color3.fromRGB(255, 150, 70), 2.4, 22, true)
		end
		spot:SetAttribute("Fuel", math.max(spot:GetAttribute("Fuel") or 0, 240))
		local pp = spot:FindFirstChildOfClass("ProximityPrompt")
		if pp then pp.ActionText = "Kochen / Holz nachlegen" end
	else
		if fire then fire:Destroy() end
		if light then light:Destroy() end
		local pp = spot:FindFirstChildOfClass("ProximityPrompt")
		if pp then pp.ActionText = "Feuer entzünden" end
	end
	if spot.Parent then (spot.Parent :: Instance):SetAttribute("Lit", lit) end
end

function Building.place(pl: Player, id: string, cf: CFrame, skipCheck: boolean?): Model?
	local bp = Config.Blueprints[id]
	if not bp then return nil end
	if not skipCheck then
		local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if not root or (cf.Position - root.Position).Magnitude > 40 then return nil end
	end
	local ghost = Structures.build(id, cf, true)
	ghost:SetAttribute("Blueprint", id)
	ghost:SetAttribute("Owner", pl.UserId)
	ghost:SetAttribute("Remaining", HttpService:JSONEncode(bp.cost))
	for _, p in ghost:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			p.Color = Color3.fromRGB(235, 235, 245)
		end
	end
	setGhostLook(ghost, 0)
	local anchor = ghost.PrimaryPart :: BasePart
	anchor.Size = bp.size
	anchor.CFrame = cf * CFrame.new(0, bp.size.Y / 2, 0)
	anchor.CanQuery = true
	local pp = Util.prompt(anchor, "Material hinzufügen (halten)", bp.name .. " · fehlt: " .. remainingText(bp.cost), 0.35, 10)
	pp:SetAttribute("Kind", "blueprint")
	ghost.Parent = Building.folder
	return ghost
end

-- add one unit of any missing material the player carries
function Building.addMaterial(pl: Player, ghost: Model, prompt: ProximityPrompt)
	local id = ghost:GetAttribute("Blueprint")
	local rem = HttpService:JSONDecode(ghost:GetAttribute("Remaining"))
	for k, n in rem do
		if n > 0 and Inventory.has(pl, k) then
			Inventory.remove(pl, k)
			rem[k] = n - 1
			if rem[k] <= 0 then rem[k] = nil end
			ghost:SetAttribute("Remaining", HttpService:JSONEncode(rem))
			local total, left = 0, 0
			for _, v in Config.Blueprints[id].cost do total += v end
			for _, v in rem do left += v end
			setGhostLook(ghost, 1 - left / total)
			if next(rem) == nil then
				finish(ghost, id)
				Remotes.notify(pl, Config.Blueprints[id].name .. " fertig gebaut!", "story")
				if id == "lean_to" or id == "log_cabin" then
					Remotes.Achievement:FireClient(pl, "Ein Dach über dem Kopf", "Deine erste Unterkunft gebaut.")
				end
			else
				prompt.ObjectText = Config.Blueprints[id].name .. " · fehlt: " .. remainingText(rem)
			end
			return
		end
	end
	Remotes.notify(pl, "Es fehlt: " .. remainingText(rem), "warn")
end

function Building.run()
	local f = Instance.new("Folder")
	f.Name = "Structures"
	f.Parent = workspace
	Building.folder = f
	-- fires burn down over time
	task.spawn(function()
		while true do
			task.wait(1)
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "FireSpot" and d:GetAttribute("Lit") then
					local fuel = (d:GetAttribute("Fuel") or 0) - (if workspace:GetAttribute("Raining") then 2 else 1)
					d:SetAttribute("Fuel", fuel)
					if fuel <= 0 then Building.setFire(d, false) end
				end
			end
		end
	end)
end

-- save / restore structures owned by a player
function Building.serialize(userId: number): { any }
	local out = {}
	if not Building.folder then return out end
	for _, m in Building.folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Owner") == userId then
			local cf = m:GetPivot()
			local x, y, z = cf.Position.X, cf.Position.Y, cf.Position.Z
			local _, ry, _ = cf:ToOrientation()
			table.insert(out, { id = m:GetAttribute("Blueprint") or m:GetAttribute("Structure"), p = { x, y, z }, r = ry, built = m:GetAttribute("Built") == true, rem = m:GetAttribute("Remaining") })
		end
	end
	return out
end

function Building.restore(pl: Player, list: { any })
	for _, s in list do
		if Structures.has(s.id) then
			local cf = CFrame.new(s.p[1], s.p[2], s.p[3]) * CFrame.Angles(0, s.r, 0)
			if s.built then
				local real = Structures.build(s.id, cf, false)
				real:SetAttribute("Owner", pl.UserId)
				real:SetAttribute("Built", true)
				real.Parent = Building.folder
				Building.activate(real, s.id)
			else
				local g = Building.place(pl, s.id, cf, true)
				if g and s.rem then g:SetAttribute("Remaining", s.rem) end
			end
		end
	end
end

return Building
