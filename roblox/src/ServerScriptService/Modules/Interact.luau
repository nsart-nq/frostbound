--!nonstrict
-- Everything the player can do with [E] (ProximityPrompts) plus client requests.
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Island = require(ReplicatedStorage.Shared.Island)
local Remotes = require(script.Parent.Remotes)
local Inventory = require(script.Parent.Inventory)
local Survival = require(script.Parent.Survival)
local Building = require(script.Parent.Building)
local Landmarks = require(script.Parent.Landmarks)
local Tools = require(script.Parent.Tools)
local Saving = require(script.Parent.Saving)
local Animals = require(script.Parent.Animals)

local Interact = {}
local opened = {}   -- container id -> true (per server)
local panelsTaken = {}

function Interact.saveData(pl: Player): { [string]: any }
	local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
	local pos = if root then root.Position else Island.places.beach
	return {
		inv = Inventory.snapshot(pl),
		food = Survival.get(pl, "Food"), water = Survival.get(pl, "Water"), warmth = Survival.get(pl, "Warmth"),
		pos = { pos.X, pos.Y, pos.Z },
		structures = Building.serialize(pl.UserId),
		flags = { summit = pl:GetAttribute("Summit"), fur = pl:GetAttribute("FurCoat"), intro = true, bunker = workspace:GetAttribute("BunkerOpen") },
		day = workspace:GetAttribute("Day") or 1,
	}
end

function Interact.save(pl: Player)
	local okSave = Saving.save(pl, Interact.saveData(pl))
	Remotes.notify(pl, if okSave then "Spiel gespeichert" else "Speichern nicht möglich (Studio: API-Zugriff aktivieren)", if okSave then "save" else "warn")
end

local function sleep(pl: Player)
	for _, m in Animals.list do
		if m:GetAttribute("State") == "chase" and m.PrimaryPart and pl.Character and pl.Character.PrimaryPart then
			if (m.PrimaryPart.Position - pl.Character.PrimaryPart.Position).Magnitude < 40 then
				Remotes.notify(pl, "Du kannst nicht schlafen, Feinde sind in der Nähe!", "warn")
				return
			end
		end
	end
	Remotes.Sleep:FireClient(pl)
	task.wait(1.2)
	local t = Lighting.ClockTime
	if t > 20 or t < 6 then
		Lighting.ClockTime = 7
		workspace:SetAttribute("Day", (workspace:GetAttribute("Day") or 1) + 1)
	end
	local hum = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.Health = math.min(hum.Health + 30, hum.MaxHealth) end
	Survival.set(pl, "Food", Survival.get(pl, "Food") - 8)
	Survival.set(pl, "Water", Survival.get(pl, "Water") - 10)
	Interact.save(pl)
end
Interact.sleep = sleep

local function teleport(pl: Player, cf: CFrame)
	local ch = pl.Character
	if ch then ch:PivotTo(cf) end
end

local handlers: { [string]: (Player, ProximityPrompt) -> () } = {}

handlers.pickup = function(pl, pp)
	local item, n = pp:GetAttribute("Item"), pp:GetAttribute("Count") or 1
	if Inventory.add(pl, item, n) > 0 then
		local part = pp.Parent
		if item == "map" then Remotes.notify(pl, "Eine Karte der Insel! Öffne sie mit [M].", "story") end
		if part then part:Destroy() end
		Tools.give(pl)
	end
end

handlers.berries = function(pl, pp)
	local last = pp:GetAttribute("Picked") or -1e9
	if os.clock() - last < 240 then
		Remotes.notify(pl, "Schon abgeerntet. Wächst nach.", "warn")
		return
	end
	pp:SetAttribute("Picked", os.clock())
	Inventory.add(pl, "berries", math.random(2, 4))
	if math.random() < 0.3 then Inventory.add(pl, "seeds", 1) end
end

handlers.container = function(pl, pp)
	local id = pp:GetAttribute("Id")
	if opened[id] then
		Remotes.notify(pl, "Leer", "info")
		return
	end
	opened[id] = true
	pp.ActionText = "Leer"
	pp.Enabled = false
	local lid = pp.Parent and pp.Parent.Parent and pp.Parent.Parent:FindFirstChild("Lid")
	if lid and lid:IsA("BasePart") then
		TweenService:Create(lid, TweenInfo.new(0.5), { CFrame = lid.CFrame * CFrame.new(0, 0.6, 0.9) * CFrame.Angles(math.rad(-70), 0, 0) }):Play()
	end
	local loot = HttpService:JSONDecode(pp:GetAttribute("Loot"))
	for k, n in loot do
		Inventory.add(pl, k, n)
	end
	if loot.note_plane then Remotes.notify(pl, "Du hast eine Notiz gefunden. Lies sie im Rucksack.", "story") end
	Tools.give(pl)
end

handlers.panel = function(pl, pp)
	if not (Inventory.has(pl, "knife") or Inventory.has(pl, "axe")) then
		Remotes.notify(pl, "Du brauchst das Messer", "warn")
		return
	end
	local id = pp:GetAttribute("Id")
	if panelsTaken[id] then return end
	panelsTaken[id] = true
	Inventory.add(pl, "solar_panel", 1)
	if id == "panel_0" then Inventory.add(pl, "wire", 2) end
	if pp.Parent then pp.Parent:Destroy() end
	Remotes.Achievement:FireClient(pl, "Energiewende", "Ein Solarpanel vom Schiff gestohlen.")
end

handlers.teleport = function(pl, pp)
	local cf = pp:GetAttribute("Target")
	if typeof(cf) == "CFrame" then teleport(pl, cf) end
end

handlers.cave_enter = function(pl, pp)
	Remotes.OpenUI:FireClient(pl, "fade")
	task.wait(0.5)
	teleport(pl, CFrame.new(Landmarks.caveEntry))
	pl:SetAttribute("Underground", true)
	if not pl:GetAttribute("CaveSeen") then
		pl:SetAttribute("CaveSeen", true)
		Remotes.Achievement:FireClient(pl, "Ins Dunkel", "Die Höhle im Berg betreten.")
	end
end

handlers.cave_exit = function(pl, pp)
	Remotes.OpenUI:FireClient(pl, "fade")
	task.wait(0.5)
	teleport(pl, CFrame.new(Landmarks.caveExit))
	pl:SetAttribute("Underground", false)
end

handlers.keypad = function(pl, pp)
	if workspace:GetAttribute("BunkerOpen") then
		Remotes.notify(pl, "Die Tür ist offen", "info")
		return
	end
	Remotes.OpenUI:FireClient(pl, "keypad")
end

handlers.bed = function(pl, pp)
	sleep(pl)
end

handlers.hangar_panel = function(pl, pp)
	if workspace:GetAttribute("HangarOpen") then return end
	workspace:SetAttribute("HangarOpen", true)
	Remotes.notifyAll("Mit einem tiefen Grollen öffnet sich der Berg …", "story")
	local d = Landmarks.hangarDoor
	if d then TweenService:Create(d, TweenInfo.new(6), { CFrame = d.CFrame * CFrame.new(0, 14, 0) }):Play() end
	local od = Landmarks.outsideDoor
	if od then TweenService:Create(od, TweenInfo.new(6), { CFrame = od.CFrame * CFrame.new(0, 12, 0) }):Play() end
end

handlers.plane = function(pl, pp)
	if not workspace:GetAttribute("HangarOpen") then
		Remotes.notify(pl, "Das Hangartor ist geschlossen. Das Steuerpult muss an der Wand sein.", "warn")
		return
	end
	Remotes.OpenUI:FireClient(pl, "ending_choice")
end

handlers.drink = function(pl, pp)
	Survival.set(pl, "Water", Survival.get(pl, "Water") + 25)
	Remotes.notify(pl, "Du trinkst frisches Seewasser", "item")
end

handlers.campfire = function(pl, pp)
	local spot = pp.Parent :: BasePart
	if not spot:GetAttribute("Lit") then
		if not Inventory.has(pl, "flint") then
			Remotes.notify(pl, "Du brauchst den Feuerstein", "warn")
			return
		end
		if workspace:GetAttribute("Raining") and math.random() < 0.5 then
			Remotes.notify(pl, "Der Regen löscht die Funken. Versuch es nochmal.", "warn")
			return
		end
		Building.setFire(spot, true)
		Remotes.notify(pl, "Das Feuer brennt", "info")
		if not pl:GetAttribute("FirstFire") then
			pl:SetAttribute("FirstFire", true)
			Remotes.Achievement:FireClient(pl, "Es werde Licht", "Dein erstes Feuer entzündet.")
		end
		return
	end
	if Inventory.remove(pl, "raw_meat") then
		Inventory.add(pl, "cooked_meat", 1)
	elseif Inventory.remove(pl, "log") then
		spot:SetAttribute("Fuel", (spot:GetAttribute("Fuel") or 0) + 300)
		Remotes.notify(pl, "Holz nachgelegt", "info")
	elseif Inventory.remove(pl, "stick") then
		spot:SetAttribute("Fuel", (spot:GetAttribute("Fuel") or 0) + 60)
		Remotes.notify(pl, "Holz nachgelegt", "info")
	else
		Remotes.notify(pl, "Nichts zum Kochen oder Nachlegen", "info")
	end
end

handlers.blueprint = function(pl, pp)
	local ghost = pp.Parent and pp.Parent.Parent
	if ghost and ghost:IsA("Model") then Building.addMaterial(pl, ghost, pp) end
end

handlers.corpse = function(pl, pp)
	if not Inventory.has(pl, "knife") then
		Remotes.notify(pl, "Du brauchst das Messer", "warn")
		return
	end
	local m = pp.Parent and pp.Parent.Parent
	if not m or m:GetAttribute("Looted") then return end
	m:SetAttribute("Looted", true)
	local spec = Animals.SPECIES[m:GetAttribute("Animal")]
	for k, n in spec.loot do Inventory.add(pl, k, n) end
	pp:Destroy()
	task.delay(2, function() if m.Parent then m:Destroy() end end)
end

handlers.collector = function(pl, pp)
	local w = pp:GetAttribute("Water") or 0
	if w < 1 then
		Remotes.notify(pl, "Noch kein Wasser gesammelt", "warn")
		return
	end
	Survival.set(pl, "Water", Survival.get(pl, "Water") + w)
	pp:SetAttribute("Water", 0)
end

handlers.drying = function(pl, pp)
	local st = pp:GetAttribute("DryUntil")
	if st then
		if os.clock() >= st then
			Inventory.add(pl, "cooked_meat", pp:GetAttribute("DryCount") or 1)
			pp:SetAttribute("DryUntil", nil)
			pp.ActionText = "Fleisch aufhängen"
		else
			Remotes.notify(pl, "Trocknet noch …", "info")
		end
		return
	end
	local n = math.min(Inventory.count(pl, "raw_meat"), 4)
	if n <= 0 then
		Remotes.notify(pl, "Du hast kein rohes Fleisch", "warn")
		return
	end
	Inventory.remove(pl, "raw_meat", n)
	pp:SetAttribute("DryUntil", os.clock() + 180)
	pp:SetAttribute("DryCount", n)
	pp.ActionText = "Trockenfleisch nehmen"
end

function Interact.run()
	ProximityPromptService.PromptTriggered:Connect(function(pp: ProximityPrompt, pl: Player)
		local kind = pp:GetAttribute("Kind")
		local h = kind and handlers[kind]
		if h then
			local okRun, err = pcall(h, pl, pp)
			if not okRun then warn("prompt", kind, err) end
		end
	end)
	-- rain collectors fill while it rains
	task.spawn(function()
		while true do
			task.wait(5)
			if workspace:GetAttribute("Raining") then
				for _, d in workspace:GetDescendants() do
					if d:IsA("ProximityPrompt") and d:GetAttribute("Kind") == "collector" then
						d:SetAttribute("Water", math.min((d:GetAttribute("Water") or 0) + 4, 100))
					end
				end
			end
		end
	end)
	Remotes.Craft.OnServerEvent:Connect(function(pl, recipeId)
		for _, r in Config.Recipes do
			if r.id == recipeId then
				if r.tool and not Inventory.has(pl, r.tool) then return end
				for k, n in r.inp do
					if not Inventory.has(pl, k, n) then return end
				end
				for k, n in r.inp do Inventory.remove(pl, k, n) end
				for k, n in r.out do Inventory.add(pl, k, n) end
				Tools.give(pl)
				return
			end
		end
	end)
	Remotes.UseItem.OnServerEvent:Connect(function(pl, id)
		if type(id) ~= "string" or not Inventory.has(pl, id) then return end
		local def = Config.Items[id]
		if not def then return end
		if def.kind == "note" then
			local text = Config.Texts.notes[id] or ""
			if id == "note_plane" then text = string.format(text, workspace:GetAttribute("BunkerCode") or "????") end
			Remotes.OpenUI:FireClient(pl, "note", text)
			if id == "note_plane" then pl:SetAttribute("KnowsCode", true) end
		elseif id == "map" then
			Remotes.OpenUI:FireClient(pl, "map")
		elseif id == "sleeping_bag" then
			sleep(pl)
		else
			Survival.consume(pl, id)
		end
	end)
	Remotes.Shoot.OnServerEvent:Connect(function(pl, target)
		Tools.shoot(pl, target)
	end)
	Remotes.PlaceBlueprint.OnServerEvent:Connect(function(pl, id, cf)
		if type(id) == "string" and typeof(cf) == "CFrame" then
			Building.place(pl, id, cf)
		end
	end)
	Remotes.Keypad.OnServerEvent:Connect(function(pl, code)
		if workspace:GetAttribute("BunkerOpen") then return end
		if code == workspace:GetAttribute("BunkerCode") then
			workspace:SetAttribute("BunkerOpen", true)
			local d = Landmarks.bunkerDoor
			if d then TweenService:Create(d, TweenInfo.new(4), { CFrame = d.CFrame * CFrame.new(0, 0, 4.5) }):Play() end
			Remotes.OpenUI:FireClient(pl, "keypad_ok")
			Remotes.Achievement:FireClient(pl, "Station K-7", "Die Bunkertür geöffnet.")
		else
			Remotes.OpenUI:FireClient(pl, "keypad_wrong")
		end
	end)
	Remotes.Ending.OnServerEvent:Connect(function(pl, choice)
		if choice == "escape" then
			Remotes.Ending:FireClient(pl, Landmarks.hangarCenter, Island.places.hangar, workspace:GetAttribute("Day") or 1)
			Remotes.Achievement:FireClient(pl, "Heimflug", "Mit dem alten Flugzeug von der Insel entkommen.")
			local data = Interact.saveData(pl)
			data.flags.ended = true
			Saving.save(pl, data)
		end
	end)
end

return Interact
