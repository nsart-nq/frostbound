--!nonstrict
-- Points of interest: shipwreck, beach crates + map, plane crash, temple,
-- cave → bunker → hangar (underground), creature camp, trapper cabin.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Island = require(ReplicatedStorage.Shared.Island)
local Util = require(script.Parent.Util)
local Forest = require(script.Parent.Forest)

local Landmarks = {}
Landmarks.folder = nil :: Folder?
Landmarks.UNDER = Vector3.new(0, -420, 0)
Landmarks.caveEntry = Vector3.zero
Landmarks.caveExit = Vector3.zero
Landmarks.bunkerDoor = nil :: BasePart?
Landmarks.hangarDoor = nil :: BasePart?
Landmarks.outsideDoor = nil :: BasePart?
Landmarks.campSpawns = {} :: { Vector3 }

local M = Enum.Material
local WHITE = Color3.fromRGB(214, 214, 208)
local RED = Color3.fromRGB(128, 36, 30)
local STEEL = Color3.fromRGB(96, 100, 106)
local CONCRETE = Color3.fromRGB(140, 140, 134)
local STONE = Color3.fromRGB(126, 122, 112)

local function container(parent: Instance, id: string, cf: CFrame, loot: { [string]: number }, label: string?, color: Color3?)
	local p = Util.part(parent, Vector3.new(3, 2, 2), cf * CFrame.new(0, 1, 0), color or Color3.fromRGB(120, 88, 56), M.WoodPlanks)
	local lid = Util.part(parent, Vector3.new(3.1, 0.25, 2.1), cf * CFrame.new(0, 2.1, 0), (color or Color3.fromRGB(120, 88, 56)):Lerp(Color3.new(0, 0, 0), 0.25), M.WoodPlanks)
	lid.Name = "Lid"
	local pp = Util.prompt(p, "Durchsuchen", label or "Kiste", 0.5)
	pp:SetAttribute("Kind", "container")
	pp:SetAttribute("Id", id)
	pp:SetAttribute("Loot", HttpService:JSONEncode(loot))
	return p
end
Landmarks.container = container

local function ground(x: number, z: number): number
	return Island.height(x, z)
end

-- ------------------------------------------------------------------ ship
local function ship(f: Folder)
	local sp = Island.places.ship
	local base = CFrame.new(sp.X, -1.5, sp.Z) * CFrame.Angles(0, math.rad(-20), 0) * CFrame.Angles(0, 0, math.rad(9)) * CFrame.Angles(math.rad(-3), 0, 0)
	local m = Instance.new("Model")
	m.Name = "Shipwreck"
	-- hull (bow towards -Z = the beach)
	Util.part(m, Vector3.new(6.4, 2.6, 18), base * CFrame.new(0, 0.6, 4), RED, M.CorrodedMetal)
	Util.part(m, Vector3.new(6.5, 1.4, 18), base * CFrame.new(0, 2.6, 4), WHITE, M.Metal)
	for side = -1, 1, 2 do
		Util.part(m, Vector3.new(4.7, 4.0, 9), base * CFrame.new(side * 1.5, 1.3, -8.6) * CFrame.Angles(0, side * math.rad(-20), 0), RED, M.CorrodedMetal)
	end
	Util.part(m, Vector3.new(6, 0.3, 24), base * CFrame.new(0, 3.3, 0), Color3.fromRGB(110, 86, 62), M.WoodPlanks)
	-- bulwark rails
	for side = -1, 1, 2 do
		Util.part(m, Vector3.new(0.15, 0.15, 22), base * CFrame.new(side * 3.0, 4.3, 1), STEEL, M.Metal)
		for i = 0, 10 do
			Util.part(m, Vector3.new(0.12, 1, 0.12), base * CFrame.new(side * 3.0, 3.8, -9 + i * 2), STEEL, M.Metal)
		end
	end
	-- wheelhouse with windows
	Util.part(m, Vector3.new(4.6, 2.8, 6), base * CFrame.new(0, 4.8, 6), WHITE, M.Metal)
	Util.part(m, Vector3.new(5, 0.25, 6.6), base * CFrame.new(0, 6.3, 6), WHITE:Lerp(Color3.new(0, 0, 0), 0.1), M.Metal)
	for _, wz in { 4.0, 6.0, 8.0 } do
		for side = -1, 1, 2 do
			Util.part(m, Vector3.new(0.1, 0.9, 1.4), base * CFrame.new(side * 2.32, 5.1, wz), Color3.fromRGB(20, 28, 34), M.Glass).Transparency = 0.15
		end
	end
	Util.part(m, Vector3.new(3.6, 1.0, 0.1), base * CFrame.new(0, 5.1, 2.98), Color3.fromRGB(20, 28, 34), M.Glass)
	-- mast & crane
	Util.cyl(m, base:PointToWorldSpace(Vector3.new(0, 6.4, 7)), base:PointToWorldSpace(Vector3.new(0, 12, 7)), 0.15, STEEL, M.Metal)
	Util.cyl(m, base:PointToWorldSpace(Vector3.new(0, 3.4, -5)), base:PointToWorldSpace(Vector3.new(1.5, 8, -8)), 0.18, Color3.fromRGB(190, 140, 30), M.Metal)
	-- life rings
	for side = -1, 1, 2 do
		local lr = Util.part(m, Vector3.new(0.25, 1.1, 1.1), base * CFrame.new(side * 2.36, 4.7, 8.2), Color3.fromRGB(240, 90, 20), M.SmoothPlastic, Enum.PartType.Cylinder)
		lr.CanCollide = false
	end
	-- solar panels on the roof (can be unscrewed with knife or axe)
	for i = 0, 2 do
		local panel = Util.part(m, Vector3.new(1.4, 0.12, 1.8), base * CFrame.new(0, 6.5, 4.2 + i * 1.9), Color3.fromRGB(22, 32, 72), M.Glass)
		local pp = Util.prompt(panel, "Abschrauben", "Solarpanel", 1.5)
		pp:SetAttribute("Kind", "panel")
		pp:SetAttribute("Id", "panel_" .. i)
	end
	-- ladder to the roof
	local ladder = Util.part(m, Vector3.new(0.8, 3.2, 0.2), base * CFrame.new(1.2, 4.9, 2.85), STEEL, M.Metal)
	local lp = Util.prompt(ladder, "Hochklettern", "Leiter", 0)
	lp:SetAttribute("Kind", "teleport")
	lp:SetAttribute("Target", base * CFrame.new(1.0, 9.6, 5.5))
	-- cargo on deck
	container(m, "ship_cabin", base * CFrame.new(-1.2, 3.4, 7.5), { water_bottle = 3, canned_food = 2, cloth = 3, rope = 2, note_ship = 1 }, "Kapitänskiste")
	container(m, "ship_engine", base * CFrame.new(1.3, 3.4, -3), { wire = 3, battery = 2, scrap = 4 }, "Maschinenraum", Color3.fromRGB(80, 84, 90))
	m.Parent = f
	-- ship name painted on the bow
	for side = -1, 1, 2 do
		local sign = Util.part(m, Vector3.new(0.05, 1.2, 4), base * CFrame.new(side * 3.22, 2.2, -2), RED, M.CorrodedMetal)
		sign.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.PixelsPerStud = 50
		gui.Parent = sign
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "KESTREL"
		t.TextScaled = true
		t.Font = Enum.Font.Oswald
		t.TextColor3 = Color3.fromRGB(235, 232, 220)
		t.Parent = gui
	end
	-- beach: crates, driftwood, the island map
	local b = Island.places.beach
	container(f, "beach_1", CFrame.new(b.X + 3, ground(b.X + 3, b.Z + 2), b.Z + 2) * CFrame.Angles(0, 0.4, 0), { energy_bar = 3, water_bottle = 2, bandage = 2 })
	container(f, "beach_2", CFrame.new(b.X - 6, ground(b.X - 6, b.Z + 5), b.Z + 5) * CFrame.Angles(0, 1.2, 0), { cloth = 2, rope = 1, stick = 4 })
	local mapPart = Forest.pickup(f, "map", 1, Vector3.new(b.X + 5.5, ground(b.X + 5.5, b.Z + 0.5), b.Z + 0.5))
	mapPart.Name = "IslandMap"
	local rng = Random.new(9001)
	for i = 1, 40 do
		local x = sp.X + rng:NextNumber(-160, 160)
		local z = sp.Z - 80
		while z < sp.Z + 60 and ground(x, z) > 0.6 do z += 1.5 end
		z += rng:NextNumber(-12, 1)
		local h = ground(x, z)
		if h > -0.8 and h < 4 then
			if rng:NextNumber() < 0.4 then
				Util.part(f, Vector3.new(rng:NextNumber(5, 9), 1.1, 1.1), CFrame.new(x, h + 0.4, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.pi / 2 * 0), Color3.fromRGB(160, 150, 130), M.Wood, Enum.PartType.Cylinder)
			else
				local s = rng:NextNumber(1.5, 6)
				Util.part(f, Vector3.new(s, s * 0.7, s * 0.9), CFrame.new(x, h, z) * CFrame.Angles(rng:NextNumber(0, 0.5), rng:NextNumber(0, 6.28), 0), STONE:Lerp(Color3.fromRGB(80, 92, 70), rng:NextNumber(0, 0.4)), M.Slate, Enum.PartType.Ball)
			end
		end
	end
end

-- ------------------------------------------------------------------ plane crash
local function planeCrash(f: Folder)
	local pp = Island.places.plane
	local base = CFrame.new(pp.X, pp.Y + 1.0, pp.Z) * CFrame.Angles(0, 0.7, 0) * CFrame.Angles(0.06, 0, 0.12)
	local m = Instance.new("Model")
	m.Name = "PlaneCrash"
	local body = Color3.fromRGB(184, 188, 184)
	-- open fuselage: floor, two side walls, roof (walk-in)
	Util.part(m, Vector3.new(3, 0.2, 10), base * CFrame.new(0, -0.4, -4.5), Color3.fromRGB(60, 60, 60), M.Metal)
	for side = -1, 1, 2 do
		Util.part(m, Vector3.new(0.2, 3, 10), base * CFrame.new(side * 1.5, 1.1, -4.5), body, M.Metal)
		for _, z in { -2.0, -4.0, -6.0 } do
			Util.part(m, Vector3.new(0.22, 0.5, 0.5), base * CFrame.new(side * 1.5, 1.6, z), Color3.fromRGB(20, 26, 32), M.Glass)
		end
	end
	Util.part(m, Vector3.new(3.2, 0.2, 10), base * CFrame.new(0, 2.7, -4.5), body, M.Metal)
	Util.part(m, Vector3.new(3.2, 3.2, 1.2), base * CFrame.new(0, 1.1, -10), body, M.Metal)
	Util.part(m, Vector3.new(3.4, 0.6, 10), base * CFrame.new(0, 0.1, -4.5), Color3.fromRGB(150, 36, 30), M.Metal)
	-- broken tail
	Util.part(m, Vector3.new(2.4, 2.4, 8), base * CFrame.new(3.4, 0.8, 12) * CFrame.Angles(0, 0.3, 0.1), body, M.Metal)
	Util.part(m, Vector3.new(0.25, 3.4, 2.4), base * CFrame.new(4.6, 3.2, 15.5) * CFrame.Angles(0, 0.3, 0), body, M.Metal)
	-- wings
	Util.part(m, Vector3.new(12, 0.3, 2.6), base * CFrame.new(-7.5, 0.0, -4) * CFrame.Angles(0, 0.08, -0.12), body, M.Metal)
	Util.part(m, Vector3.new(7, 0.3, 2.4), base * CFrame.new(9, -0.2, 4) * CFrame.Angles(0, 0.7, 0.2), body:Lerp(Color3.new(0, 0, 0), 0.15), M.Metal)
	-- engine
	Util.cyl(m, base:PointToWorldSpace(Vector3.new(-4, 0.4, -5.6)), base:PointToWorldSpace(Vector3.new(-4, 0.4, -2.4)), 0.6, Color3.fromRGB(70, 70, 70), M.Metal)
	container(m, "plane_cargo", base * CFrame.new(0, -0.3, -6.5), { medkit = 1, mre = 3, rope = 2, note_plane = 1 }, "Frachtkiste", Color3.fromRGB(70, 84, 56))
	container(m, "plane_bag", base * CFrame.new(5, -0.8, 6), { wire = 2, battery = 1, energy_bar = 2, cloth = 2 }, "Seesack", Color3.fromRGB(64, 76, 110))
	container(m, "plane_rifle", base * CFrame.new(-6.5, -0.6, 2.5) * CFrame.Angles(0, 0.5, 0), { rifle = 1, ammo = 12 }, "Waffenkoffer", Color3.fromRGB(46, 50, 44))
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(80, 80, 80)
	smoke.Opacity = 0.15
	smoke.RiseVelocity = 4
	smoke.Size = 6
	local sp = Util.part(m, Vector3.new(1, 1, 1), base * CFrame.new(-4, 1.5, -4), Color3.new(0, 0, 0), M.Metal)
	sp.Transparency = 1
	sp.CanCollide = false
	smoke.Parent = sp
	m.Parent = f
end

-- ------------------------------------------------------------------ temple
local function temple(f: Folder)
	local tp = Island.places.temple
	local face = math.atan2(-tp.X, -tp.Z)
	local base = CFrame.new(tp.X, tp.Y - 0.8, tp.Z) * CFrame.Angles(0, face, 0)
	local m = Instance.new("Model")
	m.Name = "Temple"
	for i = 0, 3 do
		local s = 26 - i * 5
		Util.part(m, Vector3.new(s, 1.6, s), base * CFrame.new(0, i * 1.6 + 0.8, 0), STONE:Lerp(Color3.fromRGB(86, 100, 70), 0.3 - i * 0.07), M.Cobblestone)
	end
	for i = 0, 7 do
		Util.part(m, Vector3.new(5, 0.8, 1.3), base * CFrame.new(0, i * 0.8 + 0.4, 13 - i * 1.3), STONE, M.Slate)
	end
	local top = 4 * 1.6 + 0.4
	Util.part(m, Vector3.new(1.2, 5, 8), base * CFrame.new(-4, top + 2.5, 0), STONE, M.Cobblestone)
	Util.part(m, Vector3.new(1.2, 5, 8), base * CFrame.new(4, top + 2.5, 0), STONE, M.Cobblestone)
	Util.part(m, Vector3.new(7, 5, 1.2), base * CFrame.new(0, top + 2.5, -3.5), STONE, M.Cobblestone)
	Util.part(m, Vector3.new(10, 0.9, 9.5), base * CFrame.new(0, top + 5.4, 0), STONE:Lerp(Color3.new(0, 0, 0), 0.1), M.Slate)
	Util.part(m, Vector3.new(7, 0.9, 6.5), base * CFrame.new(0, top + 6.3, 0), STONE:Lerp(Color3.new(0, 0, 0), 0.15), M.Slate)
	for i = 0, 5 do
		for side = -1, 1, 2 do
			local h = 7.5 - (i % 3) * 1.6
			Util.part(m, Vector3.new(h, 1.1, 1.1), base * CFrame.new(side * 11.5, 2 + h / 2, -10 + i * 4) * CFrame.Angles(0, 0, math.pi / 2), STONE:Lerp(Color3.fromRGB(80, 96, 66), (i % 2) * 0.3), M.Cobblestone, Enum.PartType.Cylinder)
		end
	end
	local rune = Color3.fromRGB(80, 235, 205)
	for i = 0, 4 do
		local r = Util.part(m, Vector3.new(0.25, 0.6, 0.05), base * CFrame.new(-1.6 + i * 0.8, top + 3.2 + math.sin(i * 2) * 0.4, -2.88), rune, M.Neon)
		r.CanCollide = false
	end
	Util.light(m.PrimaryPart or m:GetChildren()[1], rune, 2, 18)
	local glow = Util.part(m, Vector3.new(0.5, 0.5, 0.5), base * CFrame.new(0, top + 3, -1.5), rune, M.Neon, Enum.PartType.Ball)
	Util.light(glow, rune, 2.5, 16, true)
	container(m, "temple_altar", base * CFrame.new(0, top, -1.8), { note_temple = 1, herbs = 4, bone = 4, feather = 6, seeds = 3 }, "Altar", STONE)
	m.Parent = f
end

-- ------------------------------------------------------------------ cave entrance + cave + bunker + hangar (underground)
local function cave(f: Folder)
	local cp = Island.places.cave
	local m = Instance.new("Model")
	m.Name = "CaveEntrance"
	local base = CFrame.new(cp.X, cp.Y - 0.3, cp.Z - 3)
	for i = 0, 8 do
		local a = math.pi * i / 8
		Util.part(m, Vector3.new(4.5, 4, 5.5), base * CFrame.new(math.cos(a) * 4.4, math.sin(a) * 4.2, -1), STONE:Lerp(Color3.new(0, 0, 0), 0.15), M.Slate, Enum.PartType.Ball)
	end
	Util.part(m, Vector3.new(14, 10, 10), base * CFrame.new(0, 3, -5.5), STONE:Lerp(Color3.new(0, 0, 0), 0.1), M.Slate, Enum.PartType.Ball)
	local dark = Util.part(m, Vector3.new(5.4, 3.8, 0.3), base * CFrame.new(0, 1.9, -2.6), Color3.new(0, 0, 0), M.SmoothPlastic)
	local pp = Util.prompt(dark, "Höhle betreten", "Dunkle Höhle", 0.8)
	pp:SetAttribute("Kind", "cave_enter")
	m.Parent = f
	Landmarks.caveExit = cp + Vector3.new(0, 3, 4)

	-- underground: tunnel → blast door → bunker → hangar
	local U = Landmarks.UNDER
	local cm = Instance.new("Model")
	cm.Name = "Underground"
	local pts = { Vector3.new(0, 0, 0), Vector3.new(4, 0, -14), Vector3.new(-3, -1.5, -28), Vector3.new(5, -2.5, -42), Vector3.new(1, -3, -56), Vector3.new(0, -3, -70) }
	for i = 1, #pts - 1 do
		local a = U + pts[i]
		local b = U + pts[i + 1]
		local mid = (a + b) / 2
		local dir = b - a
		local cf = CFrame.lookAt(mid, b)
		local len = dir.Magnitude + 6
		Util.part(cm, Vector3.new(10, 1, len), cf * CFrame.new(0, -0.5, 0), Color3.fromRGB(60, 58, 56), M.Slate)
		Util.part(cm, Vector3.new(1, 9, len), cf * CFrame.new(-5, 4, 0), Color3.fromRGB(70, 66, 62), M.Slate)
		Util.part(cm, Vector3.new(1, 9, len), cf * CFrame.new(5, 4, 0), Color3.fromRGB(70, 66, 62), M.Slate)
		Util.part(cm, Vector3.new(11, 1, len), cf * CFrame.new(0, 8, 0), Color3.fromRGB(50, 48, 46), M.Slate)
		-- glowing crystals
		for k = 1, 3 do
			local c = Util.part(cm, Vector3.new(0.3, math.random(10, 18) / 10, 0.3), cf * CFrame.new(if k % 2 == 0 then -4.3 else 4.3, 0.6, -len / 2 + k * len / 4) * CFrame.Angles(math.random() * 0.6 - 0.3, 0, math.random() * 0.6 - 0.3), Color3.fromRGB(90, 160, 255), M.Neon)
			c.CanCollide = false
		end
		Util.light(cm:GetChildren()[#cm:GetChildren()], Color3.fromRGB(90, 160, 255), 1.2, 18)
	end
	Util.part(cm, Vector3.new(10, 10, 1), CFrame.new(U + Vector3.new(0, 3, 5)), Color3.fromRGB(70, 66, 62), M.Slate)
	local exitPart = Util.part(cm, Vector3.new(4, 4, 0.5), CFrame.new(U + Vector3.new(0, 2, 4.2)), Color3.fromRGB(200, 200, 210), M.Neon)
	exitPart.Transparency = 0.7
	local ep = Util.prompt(exitPart, "Höhle verlassen", "Ausgang", 0.3)
	ep:SetAttribute("Kind", "cave_exit")
	Landmarks.caveEntry = U + Vector3.new(0, 3, 1)

	-- blast door + keypad
	local O = U + Vector3.new(0, -3, -74)
	local door = Util.part(cm, Vector3.new(0.8, 5, 5), CFrame.new(O + Vector3.new(0, 2.5, 0.2)) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(120, 124, 128), M.DiamondPlate, Enum.PartType.Cylinder)
	door.Name = "BlastDoor"
	Landmarks.bunkerDoor = door
	-- door frame: two posts + lintel around the round blast door
	Util.part(cm, Vector3.new(2.5, 8, 1), CFrame.new(O + Vector3.new(-3.75, 3, 0.8)), Color3.fromRGB(60, 62, 66), M.Metal)
	Util.part(cm, Vector3.new(2.5, 8, 1), CFrame.new(O + Vector3.new(3.75, 3, 0.8)), Color3.fromRGB(60, 62, 66), M.Metal)
	Util.part(cm, Vector3.new(10, 2.5, 1), CFrame.new(O + Vector3.new(0, 6.0, 0.8)), Color3.fromRGB(60, 62, 66), M.Metal)
	local pad = Util.part(cm, Vector3.new(0.5, 0.7, 0.2), CFrame.new(O + Vector3.new(3, 1.6, 1.5)), Color3.fromRGB(30, 30, 34), M.Metal)
	local led = Util.part(cm, Vector3.new(0.12, 0.12, 0.12), CFrame.new(O + Vector3.new(3, 2.0, 1.62)), Color3.fromRGB(255, 40, 30), M.Neon)
	led.Name = "KeypadLed"
	local kp = Util.prompt(pad, "Code eingeben", "Station K-7", 0)
	kp:SetAttribute("Kind", "keypad")
	Util.light(pad, Color3.fromRGB(255, 80, 60), 1, 8)
	-- bunker corridor & rooms (concrete)
	local lvl = O.Y
	local c0, c1 = O.Z - 1, O.Z - 56
	Util.part(cm, Vector3.new(4.5, 0.5, c0 - c1), CFrame.new(O.X, lvl - 0.25, (c0 + c1) / 2), Color3.fromRGB(90, 92, 90), M.Concrete)
	Util.part(cm, Vector3.new(4.5, 0.3, c0 - c1), CFrame.new(O.X, lvl + 3.6, (c0 + c1) / 2), Color3.fromRGB(110, 110, 106), M.Concrete)
	for side = -1, 1, 2 do
		local zs = { c0, O.Z - 8, O.Z - 12, O.Z - 22, O.Z - 26, c1 }
		for i = 1, #zs - 1, 2 do
			Util.part(cm, Vector3.new(0.3, 3.8, zs[i] - zs[i + 1]), CFrame.new(O.X + side * 2.25, lvl + 1.7, (zs[i] + zs[i + 1]) / 2), CONCRETE, M.Concrete)
		end
	end
	for i = 0, 5 do
		local lamp = Util.part(cm, Vector3.new(0.4, 0.1, 1.2), CFrame.new(O.X, lvl + 3.4, O.Z - 4 - i * 9), Color3.fromRGB(255, 240, 210), M.Neon)
		Util.light(lamp, Color3.fromRGB(255, 225, 180), 1.4, 14, true)
	end
	local rooms = { { -1, O.Z - 10, "dorm" }, { 1, O.Z - 10, "store" }, { -1, O.Z - 24, "armory" }, { 1, O.Z - 24, "command" } }
	for _, r in rooms do
		local sd, rz, kind = r[1], r[2], r[3]
		local rx = O.X + sd * 8.4
		Util.part(cm, Vector3.new(12, 0.5, 11), CFrame.new(rx, lvl - 0.25, rz), Color3.fromRGB(90, 92, 90), M.Concrete)
		Util.part(cm, Vector3.new(12, 0.3, 11), CFrame.new(rx, lvl + 3.6, rz), Color3.fromRGB(110, 110, 106), M.Concrete)
		Util.part(cm, Vector3.new(0.3, 3.8, 11), CFrame.new(rx + sd * 6, lvl + 1.7, rz), CONCRETE, M.Concrete)
		Util.part(cm, Vector3.new(12, 3.8, 0.3), CFrame.new(rx, lvl + 1.7, rz - 5.5), CONCRETE, M.Concrete)
		Util.part(cm, Vector3.new(12, 3.8, 0.3), CFrame.new(rx, lvl + 1.7, rz + 5.5), CONCRETE, M.Concrete)
		local lamp = Util.part(cm, Vector3.new(1.6, 0.1, 0.4), CFrame.new(rx, lvl + 3.4, rz), Color3.fromRGB(255, 240, 210), M.Neon)
		Util.light(lamp, Color3.fromRGB(255, 225, 180), 1.6, 16, true)
		if kind == "dorm" then
			for i = 0, 2 do
				local bed = Util.part(cm, Vector3.new(3.2, 1, 6), CFrame.new(rx + sd * 3.5, lvl + 0.5, rz - 3.5 + i * 3.5) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(70, 84, 64), M.Fabric)
				local bp = Util.prompt(bed, "Schlafen & Speichern", "Feldbett", 0.5)
				bp:SetAttribute("Kind", "bed")
			end
			container(cm, "bunker_locker", CFrame.new(rx - sd * 4.2, lvl, rz - 4), { cloth = 6, bandage = 4, fur_coat = 1, sleeping_bag = 1 }, "Spind", Color3.fromRGB(70, 96, 80))
		elseif kind == "store" then
			container(cm, "bunker_food_0", CFrame.new(rx + sd * 4, lvl, rz - 3.5), { canned_food = 6, water_bottle = 6, mre = 4 }, "Vorräte", Color3.fromRGB(70, 90, 60))
			container(cm, "bunker_food_1", CFrame.new(rx + sd * 4, lvl, rz), { mre = 6, energy_bar = 8, water_bottle = 6, seeds = 5 }, "Vorräte", Color3.fromRGB(70, 90, 60))
			container(cm, "bunker_food_2", CFrame.new(rx + sd * 4, lvl, rz + 3.5), { canned_food = 6, medkit = 2 }, "Vorräte", Color3.fromRGB(70, 90, 60))
		elseif kind == "armory" then
			container(cm, "bunker_tech", CFrame.new(rx, lvl, rz - 3), { solar_panel = 4, battery = 4, wire = 8, scrap = 10 }, "Technik", Color3.fromRGB(80, 86, 96))
			container(cm, "bunker_tools", CFrame.new(rx + sd * 3, lvl, rz + 3), { rope = 6, torch = 3, medkit = 2, ammo = 20 }, "Werkzeug", Color3.fromRGB(110, 80, 50))
		else
			for i = 0, 3 do
				Util.part(cm, Vector3.new(1, 1.2, 1.8), CFrame.new(rx + sd * 4.6, lvl + 0.6, rz - 3 + i * 2), Color3.fromRGB(60, 70, 60), M.Metal)
				local scr = Util.part(cm, Vector3.new(0.05, 0.5, 1.2), CFrame.new(rx + sd * 4.05, lvl + 1.4, rz - 3 + i * 2), Color3.fromRGB(60, 230, 110), M.Neon)
				scr.CanCollide = false
			end
		end
	end
	-- stairs down to the hangar
	for i = 0, 19 do
		Util.part(cm, Vector3.new(4.5, 0.5, 0.7), CFrame.new(O.X, lvl - 0.25 - i * 0.5, c1 - 0.5 - i * 0.6), Color3.fromRGB(90, 92, 90), M.Concrete)
	end
	Util.part(cm, Vector3.new(0.3, 10, 13), CFrame.new(O.X - 2.25, lvl - 3, c1 - 6), CONCRETE, M.Concrete)
	Util.part(cm, Vector3.new(0.3, 10, 13), CFrame.new(O.X + 2.25, lvl - 3, c1 - 6), CONCRETE, M.Concrete)
	Util.part(cm, Vector3.new(4.5, 0.3, 13), CFrame.new(O.X, lvl + 3.6, c1 - 6), CONCRETE, M.Concrete)
	-- hangar hall
	local hy = lvl - 10
	local hc = Vector3.new(O.X, hy, c1 - 12 - 22)
	Util.part(cm, Vector3.new(44, 0.5, 44), CFrame.new(hc + Vector3.new(0, -0.25, 0)), Color3.fromRGB(80, 82, 80), M.Concrete)
	Util.part(cm, Vector3.new(44, 0.5, 44), CFrame.new(hc + Vector3.new(0, 15, 0)), Color3.fromRGB(70, 70, 68), M.Concrete)
	Util.part(cm, Vector3.new(0.5, 15, 44), CFrame.new(hc + Vector3.new(-22, 7.5, 0)), CONCRETE, M.Concrete)
	Util.part(cm, Vector3.new(0.5, 15, 44), CFrame.new(hc + Vector3.new(22, 7.5, 0)), CONCRETE, M.Concrete)
	Util.part(cm, Vector3.new(20, 15, 0.5), CFrame.new(hc + Vector3.new(-12, 7.5, 22)), CONCRETE, M.Concrete)
	Util.part(cm, Vector3.new(20, 15, 0.5), CFrame.new(hc + Vector3.new(12, 7.5, 22)), CONCRETE, M.Concrete)
	Util.part(cm, Vector3.new(4, 5, 0.5), CFrame.new(hc + Vector3.new(0, 12.5, 22)), CONCRETE, M.Concrete)
	for i = 0, 7 do
		local mk = Util.part(cm, Vector3.new(0.4, 0.05, 2.5), CFrame.new(hc + Vector3.new(0, 0.02, 18 - i * 5)), Color3.fromRGB(220, 190, 50), M.SmoothPlastic)
		mk.CanCollide = false
	end
	for i = 0, 5 do
		for _, sx in { -14, 14 } do
			local lamp = Util.part(cm, Vector3.new(1.6, 0.1, 0.6), CFrame.new(hc + Vector3.new(sx, 14.7, -18 + i * 7)), Color3.fromRGB(255, 240, 210), M.Neon)
			Util.light(lamp, Color3.fromRGB(255, 225, 180), 1.6, 26, i % 2 == 0)
		end
	end
	local hdoor = Util.part(cm, Vector3.new(43, 15, 0.6), CFrame.new(hc + Vector3.new(0, 7.5, -22)), Color3.fromRGB(102, 106, 98), M.CorrodedMetal)
	hdoor.Name = "HangarDoor"
	Landmarks.hangarDoor = hdoor
	-- the old bush plane (yellow / red)
	local yel = Color3.fromRGB(214, 164, 32)
	local pl = Instance.new("Model")
	pl.Name = "BushPlane"
	local pc = CFrame.new(hc + Vector3.new(0, 0, 4))
	Util.part(pl, Vector3.new(1.6, 1.6, 7), pc * CFrame.new(0, 1.7, 0), yel, M.Metal)
	Util.part(pl, Vector3.new(1.2, 1.2, 3), pc * CFrame.new(0, 1.9, 4.6), yel, M.Metal)
	Util.part(pl, Vector3.new(14.6, 0.2, 1.8), pc * CFrame.new(0, 2.6, -0.6), yel, M.Metal)
	Util.part(pl, Vector3.new(4.6, 0.12, 1.1), pc * CFrame.new(0, 2.0, 5.3), yel, M.Metal)
	Util.part(pl, Vector3.new(0.12, 1.6, 1.2), pc * CFrame.new(0, 2.8, 5.4), Color3.fromRGB(150, 30, 26), M.Metal)
	Util.part(pl, Vector3.new(1.3, 0.6, 0.9), pc * CFrame.new(0, 2.4, -1.3), Color3.fromRGB(20, 30, 40), M.Glass)
	Util.part(pl, Vector3.new(0.2, 2.3, 0.18), pc * CFrame.new(0, 1.7, -3.7), Color3.fromRGB(30, 30, 30), M.Metal)
	for side = -1, 1, 2 do
		Util.part(pl, Vector3.new(0.5, 0.9, 0.9), pc * CFrame.new(side * 1.3, 0.45, -1.6) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(26, 26, 28), M.Rubber, Enum.PartType.Cylinder)
	end
	pl.Parent = cm
	local plp = Util.prompt(pl:GetChildren()[1], "Einsteigen", "Altes Buschflugzeug", 1)
	plp:SetAttribute("Kind", "plane")
	local panel = Util.part(cm, Vector3.new(0.8, 1.4, 0.5), CFrame.new(hc + Vector3.new(-19, 0.7, 18)), Color3.fromRGB(70, 74, 70), M.Metal)
	local btn = Util.part(cm, Vector3.new(0.3, 0.3, 0.06), CFrame.new(hc + Vector3.new(-19, 1.2, 18.28)), Color3.fromRGB(255, 50, 30), M.Neon)
	btn.CanCollide = false
	local hp = Util.prompt(panel, "Hangartor öffnen", "Steuerpult", 1.5)
	hp:SetAttribute("Kind", "hangar_panel")
	Landmarks.hangarCenter = hc
	cm.Parent = f
	-- outside: rock door in the mountain where the plane leaves
	local hpos = Island.places.hangar
	local od = Util.part(f, Vector3.new(22, 12, 0.8), CFrame.new(hpos + Vector3.new(0, 5.5, -9)), Color3.fromRGB(100, 98, 94), M.Slate)
	od.Name = "MountainDoor"
	Landmarks.outsideDoor = od
	for i = 0, 6 do
		local a = math.pi * i / 6
		Util.part(f, Vector3.new(7, 6, 6), CFrame.new(hpos + Vector3.new(math.cos(a) * 13, math.sin(a) * 10, -10)), STONE, M.Slate, Enum.PartType.Ball)
	end
end

-- ------------------------------------------------------------------ creature camp
local function camp(f: Folder)
	local cp = Island.places.camp
	local m = Instance.new("Model")
	m.Name = "CreatureCamp"
	local hide = Color3.fromRGB(118, 86, 58)
	for i = 0, 4 do
		local a = math.pi * 2 * i / 5 + 0.3
		local tp = Vector3.new(cp.X + math.cos(a) * 11, 0, cp.Z + math.sin(a) * 11)
		local h = ground(tp.X, tp.Z)
		local tcf = CFrame.new(tp.X, h, tp.Z) * CFrame.Angles(0, a, 0)
		-- A-frame tent from two leaning slabs
		Util.part(m, Vector3.new(0.3, 4.6, 4.4), tcf * CFrame.new(-1.3, 1.9, 0) * CFrame.Angles(0, 0, math.rad(-32)), hide, M.Fabric)
		Util.part(m, Vector3.new(0.3, 4.6, 4.4), tcf * CFrame.new(1.3, 1.9, 0) * CFrame.Angles(0, 0, math.rad(32)), hide:Lerp(Color3.new(0, 0, 0), 0.15), M.Fabric)
		table.insert(Landmarks.campSpawns, Vector3.new(cp.X + math.cos(a) * 14, h + 3, cp.Z + math.sin(a) * 14))
	end
	for i = 0, 3 do
		local a = math.pi * 2 * i / 4
		local p = Vector3.new(cp.X + math.cos(a) * 17, 0, cp.Z + math.sin(a) * 17)
		local h = ground(p.X, p.Z)
		Util.part(m, Vector3.new(0.3, 3.2, 0.3), CFrame.new(p.X, h + 1.6, p.Z), Color3.fromRGB(80, 60, 40), M.Wood)
		Util.part(m, Vector3.new(0.7, 0.8, 0.7), CFrame.new(p.X, h + 3.4, p.Z), Color3.fromRGB(226, 220, 196), M.Marble, Enum.PartType.Ball)
	end
	local fire = Util.part(m, Vector3.new(2, 0.4, 2), CFrame.new(cp.X, cp.Y + 0.2, cp.Z), Color3.fromRGB(50, 40, 30), M.Slate, Enum.PartType.Cylinder)
	fire.CFrame = CFrame.new(cp.X, cp.Y + 0.2, cp.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local fx = Instance.new("Fire")
	fx.Size = 6
	fx.Heat = 9
	fx.Parent = fire
	Util.light(fire, Color3.fromRGB(255, 150, 70), 2, 20, true)
	fire:SetAttribute("Lit", true)
	fire:AddTag("Fire")
	container(m, "camp_stash", CFrame.new(cp.X + 3, ground(cp.X + 3, cp.Z - 4), cp.Z - 4), { hide = 3, bone = 5, cloth = 3, raw_meat = 2 }, "Vorratshaufen", hide)
	m.Parent = f
end

-- ------------------------------------------------------------------ trapper cabin
local function cabin(f: Folder)
	local Structures = require(ReplicatedStorage.Shared.Structures)
	local cp = Island.places.cabin
	local model = Structures.build("log_cabin", CFrame.new(cp) * CFrame.Angles(0, math.pi, 0), false)
	model.Parent = f
	model:AddTag("Shelter")
	container(f, "cabin_chest", CFrame.new(cp + Vector3.new(4, 0, 3)), { spear = 1, rope = 3, cloth = 2, hide = 2 }, "Trapperkiste")
	local bed = Util.part(f, Vector3.new(3.2, 1, 6), CFrame.new(cp + Vector3.new(-4, 0.5, -3.5)), Color3.fromRGB(120, 86, 58), M.Fabric)
	local bp = Util.prompt(bed, "Schlafen & Speichern", "Trapperbett", 0.5)
	bp:SetAttribute("Kind", "bed")
end

function Landmarks.build()
	local f = Instance.new("Folder")
	f.Name = "Landmarks"
	f.Parent = workspace
	Landmarks.folder = f
	ship(f)
	planeCrash(f)
	temple(f)
	cave(f)
	camp(f)
	cabin(f)
	-- fresh water spots around the lake shore
	for i = 0, 15 do
		local a = math.pi * 2 * i / 16
		local r = Island.LAKE_R * 0.92
		local x, z = Island.LAKE_POS.X + math.cos(a) * r, Island.LAKE_POS.Y + math.sin(a) * r
		local wp = Util.part(f, Vector3.new(4, 1, 4), CFrame.new(x, Island.lakeY, z), Color3.new(0, 0, 0), M.SmoothPlastic)
		wp.Transparency = 1
		wp.CanCollide = false
		local pp = Util.prompt(wp, "Trinken", "Frisches Seewasser", 0.6, 12)
		pp:SetAttribute("Kind", "drink")
	end
end

return Landmarks
