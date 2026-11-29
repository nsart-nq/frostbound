--!nonstrict
-- Headless play-through of Frostbound – Roblox Edition in the simulator.
-- Run with:  python3 roblox/tests/sim/run.py
local M = require("./mock")
local V3, CF = M.Vector3, M.CFrame

M.loadSources()
local RS = M.services.ReplicatedStorage
local SSS = M.services.ServerScriptService
local Lighting = M.services.Lighting
local ws = M.workspace

local results = {}
local function check(name, cond, detail)
	local ok = cond and true or false
	table.insert(results, { name = name, ok = ok })
	print((if ok then "  PASS  " else "  FAIL  ") .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
end
local function step(title)
	print(("\n== %s  [t=%.0fs, errors so far: %d]"):format(title, M.now, #M.errors))
end

-- terrain height field for raycasts
local Island = M.require(RS.Shared.Island, "mock")
Island.init()
M.setHeightField(function(x, z)
	if math.abs(x) > Island.HALF or math.abs(z) > Island.HALF then return -30 end
	local h = Island.height(x, z)
	if Island.isLake(x, z) then return math.min(h, Island.lakeY - 3) end
	return h
end)

-- ------------------------------------------------------------------ boot
step("Server start + player join")
local real0 = os.clock()
M.startServer()
M.runFor(0.5)
local pl = M.addPlayer("Bruder", 1001)
local ready = M.runFor(1200, function()
	return ws:GetAttribute("WorldReady") == true and pl:GetAttribute("Ready") == true
end)
check("world builds and player spawns", ready, ("%.0fs game time, %.1fs real"):format(M.now, os.clock() - real0))
check("terrain written with WriteVoxels", M.stats.writeVoxels > 100, M.stats.writeVoxels .. " chunks, " .. M.stats.voxels .. " voxels")
local forest = ws:FindFirstChild("Forest")
check("forest exists", forest and #forest:GetChildren() > 2000, forest and #forest:GetChildren())
print(("   instances created: %d"):format(M.stats.instances))

local Inventory = M.require(SSS.Modules.Inventory, "server")
local Survival = M.require(SSS.Modules.Survival, "server")
local Landmarks = M.require(SSS.Modules.Landmarks, "server")
local CM = pl.PlayerScripts.ClientModules
local Menus = M.require(CM.Menus, "client")
local Placement = M.require(CM.Placement, "client")
local Hud = M.require(CM.Hud, "client")
local Remotes = RS.Remotes

local function count(id) return Inventory.count(pl, id) end
local function char() return pl.Character end
local function root() return pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") end
local function teleport(pos, look)
	local p = pos + V3.new(0, 3, 0)
	char():PivotTo(if look then CF.lookAt(p, V3.new(look.X, p.Y, look.Z)) else CF.new(p))
end
local function guiTexts() return table.concat(M.texts(pl.PlayerGui), " | ") end
local function clickText(pattern)
	local b = M.buttons(pl.PlayerGui, pattern)
	if #b == 0 then return false end
	M.click(b[1])
	M.runFor(0.2)
	return true
end

check("starting tools in inventory", count("axe") == 1 and count("knife") == 1 and count("flint") == 1)
local tools = 0
for _, t in pl.Backpack:GetChildren() do if t:IsA("Tool") then tools += 1 end end
check("3 tools in the backpack", tools == 3, tools)
local beach = Island.places.beach
check("spawned on the beach", (root().Position - beach).Magnitude < 40, root().Position)
check("HUD created", pl.PlayerGui:FindFirstChild("FrostboundHud") ~= nil)

step("Intro")
M.runFor(32)
check("intro finished, camera back to Custom", M.camera.CameraType == M.Enum.CameraType.Custom)

-- ------------------------------------------------------------------ map on the beach
step("Map on the beach")
local maps = M.prompts("pickup", function(pp) return pp:GetAttribute("Item") == "map" end)
check("one map lying around", #maps == 1, #maps)
if maps[1] then
	local mp = maps[1].Parent.Position
	check("map is near the beach", (mp - beach).Magnitude < 60, (mp - beach).Magnitude)
	M.triggerPrompt(maps[1], pl)
	M.runFor(0.5)
end
check("map picked up", count("map") == 1)
M.pressAction("FB_Map")
M.runFor(0.5)
check("map opens with [M]", Menus.open == "map")
M.pressAction("FB_Map")
M.runFor(0.2)
check("map closes with [M]", Menus.open == nil)

-- ------------------------------------------------------------------ inventory & crafting
step("Inventory + crafting")
M.pressAction("FB_Inventory")
M.runFor(0.3)
check("inventory opens", Menus.open == "inventory")
check("inventory lists the axe", guiTexts():find("Axt") ~= nil)
Inventory.add(pl, "fiber", 3)
M.runFor(0.3)
local craftBtn = M.buttons(pl.PlayerGui, "^Seil")
check("rope recipe button", #craftBtn > 0)
if craftBtn[1] then M.click(craftBtn[1]) end
M.runFor(0.3)
check("crafted rope from fiber", count("rope") == 1 and count("fiber") == 0, ("rope=%d fiber=%d"):format(count("rope"), count("fiber")))
M.pressAction("FB_Inventory")
M.runFor(0.2)
check("inventory closes", Menus.open == nil)

-- ------------------------------------------------------------------ build book + placement
step("Build book: campfire")
local function aimAtGround(dist)
	local r = root()
	local fwd = r.CFrame.LookVector * V3.new(1, 0, 1)
	fwd = if fwd.Magnitude > 0 then fwd.Unit else V3.new(0, 0, -1)
	local target = r.Position + fwd * dist
	local gy = Island.height(target.X, target.Z)
	M.camera.CFrame = CF.lookAt(r.Position + V3.new(0, 6, 0) - fwd * 8, V3.new(target.X, gy, target.Z))
end
-- stand on flat ground in the forest edge
local spot = beach + V3.new(-30, 0, -60)
spot = V3.new(spot.X, Island.height(spot.X, spot.Z), spot.Z)
teleport(spot, spot + V3.new(0, 0, -10))
M.runFor(0.3)
M.pressAction("FB_Book")
M.runFor(0.4)
check("build book opens with [B]", Menus.open == "book")
check("book shows the campfire page", guiTexts():find("Lagerfeuer") ~= nil)
check("stamp button pressed", clickText("BAUPLAN SETZEN"))
check("placement mode active", Placement.active == true)
aimAtGround(8)
M.runFor(0.4)
local structures = ws:FindFirstChild("Structures")
local before = #structures:GetChildren()
M.pressAction("FB_Place")
M.runFor(0.4)
check("blueprint placed", #structures:GetChildren() == before + 1, #structures:GetChildren())
check("placement mode ends for single items", Placement.active == false)
local bp = M.prompts("blueprint")
check("blueprint has a material prompt", #bp >= 1)
Inventory.add(pl, "stone", 5)
Inventory.add(pl, "stick", 6)
for _ = 1, 12 do
	local list = M.prompts("blueprint")
	if #list == 0 then break end
	M.triggerPrompt(list[1], pl)
	M.runFor(0.2)
end
local fires = M.prompts("campfire")
check("campfire finished after adding materials", #fires >= 1 and count("stone") == 0 and count("stick") == 0)
for _ = 1, 8 do
	if fires[1] and not fires[1].Parent:GetAttribute("Lit") then
		M.triggerPrompt(fires[1], pl)
		M.runFor(0.3)
	end
end
check("campfire lit with the flint", fires[1] and fires[1].Parent:GetAttribute("Lit") == true)
Inventory.add(pl, "raw_meat", 1)
if fires[1] then M.triggerPrompt(fires[1], pl) end
M.runFor(0.3)
check("meat cooked on the fire", count("cooked_meat") == 1)

-- walls stay in placement mode and snap
step("Build book: log wall (snapping)")
local wallSpot = spot + V3.new(0, 0, 14)
wallSpot = V3.new(wallSpot.X, Island.height(wallSpot.X, wallSpot.Z), wallSpot.Z)
teleport(wallSpot, wallSpot + V3.new(20, 0, 0))
M.pressAction("FB_Book")
M.runFor(0.3)
local shelterRibbon = M.buttons(pl.PlayerGui, "^Unterkunft")
if shelterRibbon[1] then M.click(shelterRibbon[1]) M.runFor(0.3) end
local wallEntry = M.buttons(pl.PlayerGui, "Stammwand")
check("wall entry in the shelter chapter", #wallEntry > 0)
if wallEntry[1] then M.click(wallEntry[1]) M.runFor(0.2) end
clickText("BAUPLAN SETZEN")
aimAtGround(10)
M.runFor(0.3)
M.pressAction("FB_Rotate")
M.pressAction("FB_Place")
M.runFor(0.3)
check("wall placement keeps the mode active", Placement.active == true)
local wall
for _, m in structures:GetChildren() do if m:GetAttribute("Blueprint") == "log_wall" then wall = m end end
check("wall ghost snapped to the 6-stud grid", wall and math.abs(wall:GetPivot().X % 6) < 1e-6 and math.abs(wall:GetPivot().Z % 6) < 1e-6, wall and wall:GetPivot().Position)
M.pressAction("FB_Cancel")
M.runFor(0.2)
check("placement cancelled with Q", Placement.active == false)

-- ------------------------------------------------------------------ ship: loot + solar panels
step("Ship wreck")
local ship = Island.places.ship
teleport(ship + V3.new(0, 6, 0))
local shipBoxes = M.prompts("container", function(pp) return (pp.Parent.Position - ship).Magnitude < 90 end)
check("containers on the ship", #shipBoxes >= 3, #shipBoxes)
for _, pp in shipBoxes do M.triggerPrompt(pp, pl) M.runFor(0.2) end
check("found the captain's log", count("note_ship") == 1)
local panels = M.prompts("panel")
check("solar panels on the ship", #panels >= 2, #panels)
for _, pp in panels do M.triggerPrompt(pp, pl) M.runFor(0.2) end
check("solar panels taken", count("solar_panel") >= 2, count("solar_panel"))

-- ------------------------------------------------------------------ eating
step("Eating with [F]")
Survival.set(pl, "Food", 30)
M.pressAction("FB_Eat")
M.runFor(0.3)
check("food rises after [F]", Survival.get(pl, "Food") > 30, Survival.get(pl, "Food"))

-- ------------------------------------------------------------------ plane crash: sniper + note with the code
step("Plane crash")
local planePos = Island.places.plane
teleport(planePos)
M.runFor(1.5)
check("plane discovery registered", pl:GetAttribute("Found_plane") == true)
local planeBoxes = M.prompts("container", function(pp) return (pp.Parent.Position - planePos).Magnitude < 60 end)
check("containers at the crash site", #planeBoxes >= 1, #planeBoxes)
for _, pp in planeBoxes do M.triggerPrompt(pp, pl) M.runFor(0.2) end
check("found the pilot's note", count("note_plane") == 1)
Remotes.UseItem:FireServer("note_plane")
M.runFor(0.3)
local code = ws:GetAttribute("BunkerCode")
check("note opens and shows the door code", Menus.open == "note" and guiTexts():find(code, 1, true) ~= nil, code)
check("player knows the code", pl:GetAttribute("KnowsCode") == true)
Menus.close()

-- ------------------------------------------------------------------ temple, summit
step("Temple + summit")
teleport(Island.places.temple)
M.runFor(1.5)
check("temple discovered", pl:GetAttribute("Found_temple") == true)
local peak = Island.places.peak
teleport(peak)
M.runFor(2)
check("summit achievement", pl:GetAttribute("Summit") == true)

-- ------------------------------------------------------------------ sleeping bag save
step("Sleeping bag + saving")
Inventory.add(pl, "sleeping_bag", 1)
Remotes.UseItem:FireServer("sleeping_bag")
M.runFor(3)
local store = M.dataStores["Frostbound_v1"]
local saved = false
if store then for _ in store do saved = true end end
check("game saved to the DataStore", saved)

-- ------------------------------------------------------------------ cave → bunker → hangar → ending
step("Cave, bunker keypad, hangar, ending")
local caveEnter = M.prompts("cave_enter")
check("cave entrance prompt", #caveEnter == 1, #caveEnter)
if caveEnter[1] then M.triggerPrompt(caveEnter[1], pl) end
M.runFor(1.5)
check("teleported underground", root().Position.Y < -100, root().Position)
local keypads = M.prompts("keypad")
check("keypad prompt", #keypads == 1)
if keypads[1] then M.triggerPrompt(keypads[1], pl) end
M.runFor(0.3)
check("keypad opens", Menus.open == "keypad")
local wrong = if code == "1234" then "4321" else "1234"
for d in wrong:gmatch("%d") do clickText("^" .. d .. "$") end
clickText("^OK$")
M.runFor(0.3)
check("wrong code rejected", ws:GetAttribute("BunkerOpen") ~= true and guiTexts():find("FEHLER") ~= nil)
for d in code:gmatch("%d") do clickText("^" .. d .. "$") end
clickText("^OK$")
M.runFor(1.5)
check("right code opens the bunker", ws:GetAttribute("BunkerOpen") == true)
local hp = M.prompts("hangar_panel")
check("hangar control panel", #hp == 1)
if hp[1] then M.triggerPrompt(hp[1], pl) end
M.runFor(7)
check("hangar door open", ws:GetAttribute("HangarOpen") == true)
local planes = M.prompts("plane")
check("plane prompt", #planes == 1)
if planes[1] then M.triggerPrompt(planes[1], pl) end
M.runFor(0.3)
check("ending choice shown", Menus.open == "ending")
check("take-off button clicked", clickText("Losfliegen"))
M.runFor(20)
check("ending screen shown", guiTexts():find("GERETTET") ~= nil)
check("continue button clicked", clickText("Weiterspielen"))
M.runFor(0.5)
check("back in control after the ending", M.camera.CameraType == M.Enum.CameraType.Custom and root().Position.Y > 0, root().Position)

-- ------------------------------------------------------------------ chopping a tree
step("Chopping a tree")
local tree
local best = math.huge
for _, m in forest:GetChildren() do
	if m:GetAttribute("TreeHP") and m.PrimaryPart then
		local d = (m.PrimaryPart.Position - beach).Magnitude
		if d < best then best, tree = d, m end
	end
end
check("found a tree", tree ~= nil)
if tree then
	local tp = tree:GetPivot().Position
	local base = V3.new(tp.X, Island.height(tp.X, tp.Z), tp.Z)
	local stand = base + V3.new(3.2, 0, 0)
	teleport(stand, base)
	local axe
	for _, t in pl.Backpack:GetChildren() do if t:GetAttribute("ItemId") == "axe" then axe = t end end
	char().Humanoid:EquipTool(axe)
	M.runFor(0.2)
	for _ = 1, 8 do
		M.signal(axe, "Activated"):Fire()
		M.runFor(0.8)
	end
	M.runFor(4)
	check("tree felled", tree.Parent == nil)
	local logs = M.prompts("pickup", function(pp) return pp:GetAttribute("Item") == "log" and (pp.Parent.Position - base).Magnitude < 40 end)
	check("logs dropped", #logs >= 2, #logs)
	for _, pp in logs do M.triggerPrompt(pp, pl) end
	M.runFor(0.3)
	check("logs picked up", count("log") >= 2, count("log"))
end

-- ------------------------------------------------------------------ weather + night + animals
step("Rain, night and wildlife")
ws:SetAttribute("Raining", true)
ws:SetAttribute("Weather", "rain")
teleport(beach)
M.camera.CFrame = CF.lookAt(root().Position + V3.new(0, 5, 12), root().Position)
M.runFor(1)
local weather = M.camera:FindFirstChild("FrostboundWeather")
local rainEm, snowEm
if weather then
	for _, e in weather:GetChildren() do
		if e:IsA("ParticleEmitter") then
			if e.Speed.Min > 30 then rainEm = e else snowEm = e end
		end
	end
end
check("rain particles while raining at the beach", rainEm and rainEm.Rate > 0, rainEm and rainEm.Rate)
M.camera.CFrame = CF.lookAt(Island.places.peak + V3.new(0, 5, 12), Island.places.peak)
M.runFor(0.5)
check("snow instead of rain up on the mountain", snowEm and snowEm.Rate > 0 and rainEm.Rate == 0, snowEm and snowEm.Rate)
ws:SetAttribute("Raining", false)
ws:SetAttribute("Weather", "clear")
local animals = ws:FindFirstChild("Animals")
check("animals spawned", animals and #animals:GetChildren() >= 10, animals and #animals:GetChildren())
Lighting.ClockTime = 22.5
M.runFor(12)
local wolf
for _, a in animals:GetChildren() do
	if a:GetAttribute("Animal") == "wolf" and a:GetAttribute("State") ~= "dead" then wolf = a break end
end
check("wolves come out at night", wolf ~= nil)
local hpBefore = char().Humanoid.Health
if wolf then
	local wp = wolf:GetPivot().Position
	teleport(V3.new(wp.X + 3, Island.height(wp.X + 3, wp.Z), wp.Z))
	M.runFor(3)
	check("wolf hunts the player at night", wolf:GetAttribute("State") == "chase", wolf:GetAttribute("State"))
	check("wolf bite hurts", char().Humanoid.Health < hpBefore, ("%.0f -> %.0f"):format(hpBefore, char().Humanoid.Health))
	-- fight back with the spear
	Inventory.add(pl, "stick", 2)
	Remotes.Craft:FireServer("spear")
	M.runFor(0.2)
	local spear
	for _, t in pl.Backpack:GetChildren() do if t:GetAttribute("ItemId") == "spear" then spear = t end end
	check("crafted spear becomes a tool", spear ~= nil)
	if spear then
		char().Humanoid:EquipTool(spear)
		for _ = 1, 6 do
			local wp2 = wolf:GetPivot().Position
			char():PivotTo(CF.lookAt(wp2 + V3.new(3, 0, 0), wp2))
			M.signal(spear, "Activated"):Fire()
			M.runFor(0.7)
		end
		check("wolf killed with the spear", wolf:GetAttribute("State") == "dead", wolf:GetAttribute("State"))
		local skin = M.prompts("corpse")
		if skin[1] then M.triggerPrompt(skin[1], pl) end
		M.runFor(0.5)
		check("skinning gives meat and hide", count("raw_meat") >= 1 and count("hide") >= 1)
	end
	char().Humanoid.Health = 100
end
Lighting.ClockTime = 12
M.runFor(60)
local states = {}
for _, a in animals:GetChildren() do
	local st = a:GetAttribute("State") or "?"
	states[st] = (states[st] or 0) + 1
end
local stxt = {}
for k, v in states do table.insert(stxt, k .. "=" .. v) end
print("   animal states: " .. table.concat(stxt, ", "))

-- ------------------------------------------------------------------ sniper rifle
step("Sniper rifle from the crash site")
check("rifle and ammo from the weapon case", count("rifle") == 1 and count("ammo") >= 12, ("rifle=%d ammo=%d"):format(count("rifle"), count("ammo")))
local rifle
for _, t in pl.Backpack:GetChildren() do if t:GetAttribute("ItemId") == "rifle" then rifle = t end end
check("rifle is a tool in the backpack", rifle ~= nil)
local Animals = M.require(SSS.Modules.Animals, "server")
Lighting.ClockTime = 12
local shooterPos, deer
local params = RaycastParams and nil
for k = 0, 15 do
	local a = k / 16 * math.pi * 2
	local from = beach + V3.new(math.cos(a) * 20, 0, math.sin(a) * 20)
	local to = from + V3.new(math.cos(a), 0, math.sin(a)) * 75
	local fy, ty = Island.height(from.X, from.Z), Island.height(to.X, to.Z)
	if fy > 1 and ty > 1 and math.abs(fy - ty) < 12 then
		shooterPos = V3.new(from.X, fy, from.Z)
		deer = Animals.spawn("deer", V3.new(to.X, ty + 2.5, to.Z))
		deer.PrimaryPart.Anchored = true
		local head0 = shooterPos + V3.new(0, 4.5, 0)
		local probe = ws:Raycast(head0, (deer.PrimaryPart.Position - head0) * 1.05)
		if probe and probe.Instance:IsDescendantOf(deer) then break end
		deer:Destroy()
		deer = nil
	end
end
check("found a clear shot at a deer", deer ~= nil)
if deer and rifle then
	teleport(shooterPos, deer.PrimaryPart.Position)
	char().Head.CFrame = CF.new(root().Position + V3.new(0, 1.5, 0))
	char().Humanoid:EquipTool(rifle)
	M.runFor(0.2)
	M.pressAction("FB_Scope", "Z")
	M.runFor(0.6)
	local headPos = char().Head.Position
	M.camera.CFrame = CF.lookAt(headPos, deer.PrimaryPart.Position)
	M.runFor(0.3)
	check("scope zooms in", M.camera.FieldOfView < 30 and pl.PlayerGui.FrostboundHud.Scope.Visible, ("fov %.0f"):format(M.camera.FieldOfView))
	local ammo0 = count("ammo")
	M.camera.CFrame = CF.lookAt(headPos, deer.PrimaryPart.Position)
	M.signal(rifle, "Activated"):Fire()
	M.runFor(0.5)
	check("shot uses one bullet", count("ammo") == ammo0 - 1, count("ammo"))
	check("deer hit from 75 m", deer:GetAttribute("State") == "dead", deer:GetAttribute("State"))
	check("sniper achievement", pl:GetAttribute("Sniper") == true)
	local fx = false
	for _, e in M.clientEvents do if e.name == "ShotFx" then fx = true end end
	check("shot tracer sent to clients", fx)
	M.pressAction("FB_Scope", "Z")
	M.runFor(0.8)
	check("scope off again", M.camera.FieldOfView > 60 and not pl.PlayerGui.FrostboundHud.Scope.Visible, ("fov %.0f"):format(M.camera.FieldOfView))
	char().Humanoid:UnequipTools()
end

-- ------------------------------------------------------------------ survival stats
step("Survival: cold, fire, hunger")
Lighting.ClockTime = 2
teleport(Island.places.peak + V3.new(0, 0, 30))
Survival.set(pl, "Warmth", 60)
M.runFor(20)
check("freezing up on the mountain at night", Survival.get(pl, "Warmth") < 50, ("%.0f"):format(Survival.get(pl, "Warmth")))
local lit
for _, f in M.prompts("campfire") do if f.Parent:GetAttribute("Lit") then lit = f.Parent end end
if lit then
	lit:SetAttribute("Fuel", 600)
	teleport(lit.Position + V3.new(3, 0, 0))
	local w0 = Survival.get(pl, "Warmth")
	M.runFor(15)
	check("warming up at the campfire", Survival.get(pl, "Warmth") > w0, ("%.0f -> %.0f"):format(w0, Survival.get(pl, "Warmth")))
end
Survival.set(pl, "Food", 0)
Survival.set(pl, "Water", 0)
local h0 = char().Humanoid.Health
M.runFor(10)
check("starving and thirst hurt", char().Humanoid.Health < h0, ("%.1f -> %.1f"):format(h0, char().Humanoid.Health))
Survival.set(pl, "Food", 80)
Survival.set(pl, "Water", 80)
Lighting.ClockTime = 12

-- ------------------------------------------------------------------ death & respawn
step("Death and respawn")
local oldChar = char()
oldChar.Humanoid.Health = 0
M.runFor(9)
check("respawned with a new character", char() ~= nil and char() ~= oldChar)
check("kept the three tools after death", count("axe") == 1 and count("knife") == 1 and count("flint") == 1 and count("log") == 0)

-- ------------------------------------------------------------------ leave + rejoin (save/load)
step("Leave and rejoin")
Inventory.add(pl, "rope", 4)
local savedRope = count("rope")
M.removePlayer(pl)
M.runFor(3)
local pl2 = M.addPlayer("Bruder", 1001)
local back = M.runFor(60, function() return pl2:GetAttribute("Ready") == true end)
check("rejoined", back)
M.runFor(2)
check("inventory restored from the save", Inventory.count(pl2, "rope") == savedRope, Inventory.count(pl2, "rope") .. " / " .. savedRope)
local restored = 0
for _, m in ws.Structures:GetChildren() do
	if m:GetAttribute("Owner") == 1001 then restored += 1 end
end
check("structures restored", restored >= 2, restored)
check("intro skipped on rejoin", pl2:GetAttribute("SeenIntro") == true)
M.runFor(30)

-- ------------------------------------------------------------------ summary
local events = {}
for _, e in M.clientEvents do events[e.name] = (events[e.name] or 0) + 1 end
local etxt = {}
for k, v in events do table.insert(etxt, k .. "×" .. v) end
print("\n   remote events to clients: " .. table.concat(etxt, ", "))
local pass, fail = 0, 0
for _, r in results do if r.ok then pass += 1 else fail += 1 end end
print(("\nRESULT: %d passed, %d failed, %d script errors, %d warnings (%.0fs game time, %.1fs real)"):format(pass, fail, #M.errors, #M.warnings, M.now, os.clock() - real0))
if #M.errors > 0 then
	print("\nFirst script errors:")
	for i = 1, math.min(#M.errors, 8) do print("---- " .. M.errors[i]) end
end
return { pass = pass, fail = fail, errors = #M.errors }
