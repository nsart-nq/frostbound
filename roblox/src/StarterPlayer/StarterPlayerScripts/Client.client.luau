--!nonstrict
-- Frostbound – Roblox Edition: client boot.
-- HUD, menus, controls (keyboard/mouse, controller, touch), sprint & stamina,
-- weather particles, lightning, intro camera and the reactions to server events.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Modules = script.Parent:WaitForChild("ClientModules")
local Ui = require(Modules.Ui)
local Hud = require(Modules.Hud)
local Menus = require(Modules.Menus)
local Placement = require(Modules.Placement)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Island = require(ReplicatedStorage.Shared.Island)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

Island.init()
Hud.init()
Menus.init(Hud.gui())
Placement.init(Hud.gui())
task.spawn(Hud.loading)

-- ------------------------------------------------------------------ sounds
-- Config.Sounds holds optional asset ids (see README_ROBLOX.md). Empty = silent.
local function sound(key: string, volume: number?, looped: boolean?): Sound?
	local id = Config.Sounds[key]
	if not id or id == "" then return nil end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.5
	s.Looped = looped or false
	s.Parent = SoundService
	return s
end
local function oneShot(key: string, volume: number?)
	local s = sound(key, volume)
	if s then
		s:Play()
		s.Ended:Once(function() s:Destroy() end)
	end
end
local wind = sound("wind", 0, true)
local ocean = sound("ocean", 0, true)
if wind then wind:Play() end
if ocean then ocean:Play() end
local combatMusic = sound("music_combat", 0, true)
if combatMusic then combatMusic:Play() end

-- ------------------------------------------------------------------ menus & actions
local function startPlacement(id: string)
	Placement.start(id)
end

local function toggle(name: string, open: () -> any)
	if Placement.active then Placement.stop() end
	if Menus.open == name then
		Menus.close()
	else
		open()
	end
end

local function openInventory() toggle("inventory", Menus.inventory) end
local function openBook() toggle("book", function() Menus.book(startPlacement) end) end
local function openMap()
	toggle("map", function()
		if not Menus.map() then Hud.toast("Du hast noch keine Karte. Am Strand soll eine liegen …", "warn") end
	end)
end

local EAT_ORDER = { "cooked_meat", "canned_food", "mre", "energy_bar", "berries", "mushroom", "raw_meat" }
local function quickEat()
	local inv = player:FindFirstChild("Inventory")
	local stats = player:FindFirstChild("Stats")
	if not inv or not stats then return end
	local function has(id: string): boolean
		local v = inv:FindFirstChild(id)
		return v ~= nil and v.Value > 0
	end
	if stats.Water.Value < stats.Food.Value and has("water_bottle") then
		Remotes.UseItem:FireServer("water_bottle")
		return
	end
	for _, id in EAT_ORDER do
		if has(id) then
			Remotes.UseItem:FireServer(id)
			return
		end
	end
	if has("water_bottle") then
		Remotes.UseItem:FireServer("water_bottle")
		return
	end
	Hud.toast("Du hast nichts zu essen. Beeren, Pilze oder Fleisch suchen!", "warn")
end

-- sprint + stamina
local sprintHeld = false
local exhausted = false
local function setSprint(on: boolean)
	sprintHeld = on
end

local function bind(name: string, fn: () -> (), ...: any)
	ContextActionService:BindAction(name, function(_, state)
		if state == Enum.UserInputState.Begin then fn() end
		return Enum.ContextActionResult.Pass
	end, false, ...)
end
bind("FB_Inventory", openInventory, Enum.KeyCode.Tab, Enum.KeyCode.I, Enum.KeyCode.ButtonY)
bind("FB_Book", openBook, Enum.KeyCode.B, Enum.KeyCode.DPadUp)
bind("FB_Map", openMap, Enum.KeyCode.M, Enum.KeyCode.DPadDown)
bind("FB_Eat", quickEat, Enum.KeyCode.F, Enum.KeyCode.DPadLeft)
ContextActionService:BindAction("FB_Sprint", function(_, state, input)
	if input.KeyCode == Enum.KeyCode.ButtonL3 then
		if state == Enum.UserInputState.Begin then setSprint(not sprintHeld) end
	else
		setSprint(state == Enum.UserInputState.Begin)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
bind("FB_Close", function()
	if Menus.open then Menus.close() end
end, Enum.KeyCode.ButtonB)

local Rifle: { [string]: any } = {} -- filled in below (scope toggle for the touch button)

-- touch buttons (phone / tablet)
if UserInputService.TouchEnabled then
	local col = Ui.new("Frame", { Size = UDim2.fromOffset(120, 330), Position = UDim2.new(1, -132, 0.5, -230), BackgroundTransparency = 1 }, Hud.gui())
	Ui.list(col, 8)
	Ui.button(col, "Rucksack", UDim2.fromOffset(120, 50), openInventory)
	Ui.button(col, "Baubuch", UDim2.fromOffset(120, 50), openBook)
	Ui.button(col, "Karte", UDim2.fromOffset(120, 50), openMap)
	Ui.button(col, "Essen", UDim2.fromOffset(120, 50), quickEat)
	Ui.button(col, "Zielfernrohr", UDim2.fromOffset(120, 50), function()
		if Rifle.setScope then Rifle.setScope(not Rifle.isScoped()) end
	end)
	local sb
	sb = Ui.button(col, "Sprint", UDim2.fromOffset(120, 50), function()
		setSprint(not sprintHeld)
		sb.BackgroundColor3 = if sprintHeld then Color3.fromRGB(40, 110, 60) else Color3.fromRGB(34, 44, 56)
	end)
end

-- ------------------------------------------------------------------ sniper rifle (scope + shooting)
local scoped = false
local savedZoom = 12
local lastShot = 0
local function rifleEquipped(): boolean
	local ch = player.Character
	if not ch then return false end
	for _, t in ch:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("ItemId") == "rifle" then return true end
	end
	return false
end
local scopeGui = Ui.new("Frame", { Name = "Scope", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 30 }, Hud.gui())
local ring = Ui.new("Frame", { Size = UDim2.fromScale(0.86, 0.86), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 31 }, scopeGui)
Ui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, ring)
Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
local ringStroke = Ui.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 200, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ring)
for _, side in { { UDim2.new(0.5, 0, 1, 0), UDim2.fromScale(0, 0), Vector2.new(1, 0) }, { UDim2.new(0.5, 0, 1, 0), UDim2.fromScale(1, 0), Vector2.new(0, 0) } } do
	-- black bars left/right of the round scope (wide screens)
	local bar = Ui.new("Frame", { Size = side[1], Position = UDim2.new(side[2].X.Scale, 0, 0, 0), AnchorPoint = side[3], BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 30 }, ring)
	bar.Position = if side[2].X.Scale == 0 then UDim2.new(0, -200, 0, 0) else UDim2.new(1, 200, 0, 0)
	bar.Size = UDim2.new(4, 0, 1, 0)
end
for _, l in { { UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, 0.5) }, { UDim2.new(0, 1, 1, 0), UDim2.fromScale(0.5, 0) } } do
	Ui.new("Frame", { Size = l[1], Position = l[2], BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 32 }, ring)
end
for i = 1, 4 do
	local dot = Ui.new("Frame", { Size = UDim2.fromOffset(5, 5), Position = UDim2.new(0.5, -2, 0.5 + i * 0.06, -2), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 32 }, ring)
	Ui.corner(dot, 3)
end

local function setScope(on: boolean)
	if on and not rifleEquipped() then on = false end
	if on == scoped then return end
	scoped = on
	local cam = workspace.CurrentCamera
	if on then
		savedZoom = math.clamp((cam.CFrame.Position - cam.Focus.Position).Magnitude, 0.5, 60)
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = savedZoom
		task.delay(0.15, function() player.CameraMinZoomDistance = 0.5 end)
	end
end

Rifle.setScope = setScope
Rifle.isScoped = function() return scoped end

local function aimTarget(): Vector3
	local cam = workspace.CurrentCamera
	local centre = scoped or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
		or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		or UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
	local sp = if centre then cam.ViewportSize / 2 else UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(sp.X, sp.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	params.IgnoreWater = true
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 900, params)
	return if hit then hit.Position else ray.Origin + ray.Direction * 900
end

local function shoot()
	if os.clock() - lastShot < 1.1 then return end
	lastShot = os.clock()
	Remotes.Shoot:FireServer(aimTarget())
end

ContextActionService:BindAction("FB_Scope", function(_, state, input)
	if not rifleEquipped() then return Enum.ContextActionResult.Pass end
	if input.KeyCode == Enum.KeyCode.Z then
		if state == Enum.UserInputState.Begin then setScope(not scoped) end
	elseif state == Enum.UserInputState.Begin then
		setScope(true)
	elseif state == Enum.UserInputState.End then
		setScope(false)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.UserInputType.MouseButton2, Enum.KeyCode.Z, Enum.KeyCode.ButtonL2)

Remotes.ShotFx.OnClientEvent:Connect(function(origin: Vector3, hitPos: Vector3)
	local len = (hitPos - origin).Magnitude
	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 226, 170)
	tracer.Size = Vector3.new(0.06, 0.06, len)
	tracer.CFrame = CFrame.lookAt((origin + hitPos) / 2, hitPos)
	tracer.Parent = workspace.CurrentCamera
	local flash = Instance.new("Part")
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.Transparency = 1
	flash.Size = Vector3.new(0.2, 0.2, 0.2)
	flash.CFrame = CFrame.new(origin)
	flash.Parent = workspace.CurrentCamera
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Brightness = 6
	light.Range = 18
	light.Parent = flash
	TweenService:Create(tracer, TweenInfo.new(0.25), { Transparency = 1 }):Play()
	task.delay(0.3, function()
		tracer:Destroy()
		flash:Destroy()
	end)
	local s = sound("shot", 0.8)
	if s then
		s:Play()
		s.Ended:Once(function() s:Destroy() end)
	end
	-- recoil for the shooter
	local head = player.Character and player.Character:FindFirstChild("Head")
	if head and (head.Position - origin).Magnitude < 3 then
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(2.2), 0, 0)
	end
end)

-- ------------------------------------------------------------------ weather particles
local weatherPart = Instance.new("Part")
weatherPart.Name = "FrostboundWeather"
weatherPart.Anchored = true
weatherPart.CanCollide = false
weatherPart.CanQuery = false
weatherPart.CanTouch = false
weatherPart.Transparency = 1
weatherPart.Size = Vector3.new(110, 1, 110)
weatherPart.Parent = workspace.CurrentCamera

local rain = Instance.new("ParticleEmitter")
rain.Texture = "rbxasset://textures/particles/smoke_main.dds"
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.Speed = NumberRange.new(70, 85)
rain.Lifetime = NumberRange.new(0.9, 1.1)
rain.Size = NumberSequence.new(0.09)
rain.Squash = NumberSequence.new(3.2)
rain.Transparency = NumberSequence.new(0.45)
rain.Color = ColorSequence.new(Color3.fromRGB(190, 205, 220))
rain.LightInfluence = 0.6
rain.Acceleration = Vector3.new(4, -30, 0)
rain.Rate = 0
rain.Parent = weatherPart

local snow = Instance.new("ParticleEmitter")
snow.Texture = "rbxasset://textures/particles/smoke_main.dds"
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Speed = NumberRange.new(5, 9)
snow.Lifetime = NumberRange.new(5, 7)
snow.Size = NumberSequence.new(0.22)
snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) })
snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
snow.LightInfluence = 0.8
snow.SpreadAngle = Vector2.new(25, 25)
snow.RotSpeed = NumberRange.new(-60, 60)
snow.Acceleration = Vector3.new(3, -1, 1.5)
snow.Rate = 0
snow.Parent = weatherPart

local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local nextFlash = os.clock() + 30

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local cpos = cam.CFrame.Position
	local underground = cpos.Y < -100
	weatherPart.CFrame = CFrame.new(cpos + Vector3.new(0, 34, 0) + cam.CFrame.LookVector * Vector3.new(20, 0, 20))
	local raining = workspace:GetAttribute("Raining") and not underground
	local high = cpos.Y > Island.SNOW_LINE - 40
	local stormy = workspace:GetAttribute("Weather") == "storm"
	rain.Rate = if raining and not high then (if stormy then 1600 else 900) else 0
	snow.Rate = if underground then 0 elseif raining and high then 900 elseif high then 90 else 0
	-- lightning in storms
	if stormy and not underground and os.clock() > nextFlash then
		nextFlash = os.clock() + math.random(14, 40)
		if cc then
			local base = cc.Brightness
			cc.Brightness = base + 0.45
			task.delay(0.08, function()
				cc.Brightness = base + 0.1
				task.wait(0.08)
				cc.Brightness = base + 0.35
				TweenService:Create(cc, TweenInfo.new(0.4), { Brightness = base }):Play()
			end)
		end
	end
	-- ambience volumes
	if wind then wind.Volume = if underground then 0 else math.clamp(0.15 + (cpos.Y - 40) / 500, 0.1, 0.8) end
	if ocean then
		local h = Island.height(cpos.X, cpos.Z)
		ocean.Volume = if underground then 0 else math.clamp(1 - math.abs(h) / 30, 0, 0.6)
	end
	-- scope zoom
	if scoped and not rifleEquipped() then setScope(false) end
	local wantFov = if scoped then 14 else 70
	cam.FieldOfView += (wantFov - cam.FieldOfView) * math.min(dt * 14, 1)
	scopeGui.Visible = scoped and cam.FieldOfView < 40
	ringStroke.Thickness = cam.ViewportSize.Y * 0.86 * 0.22
	UserInputService.MouseDeltaSensitivity = if scoped then 0.3 else 1
	-- sprint & stamina
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		local moving = hum.MoveDirection.Magnitude > 0.1
		local running = sprintHeld and moving and not exhausted and not Menus.open
		if running then
			Hud.stamina = math.max(Hud.stamina - dt * 16, 0)
			if Hud.stamina <= 0 then exhausted = true end
		else
			Hud.stamina = math.min(Hud.stamina + dt * (if moving then 8 else 14), 100)
			if exhausted and Hud.stamina > 30 then exhausted = false end
		end
		local stats = player:FindFirstChild("Stats")
		local slow = stats and (stats.Food.Value < 10 or stats.Water.Value < 10)
		hum.WalkSpeed = if running then 25 elseif slow then 12 else 16
	end
	-- combat music when something hunts you
	if combatMusic then
		local danger = false
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local animals = workspace:FindFirstChild("Animals")
		if root and animals then
			for _, m in animals:GetChildren() do
				if m:GetAttribute("State") == "chase" and m.PrimaryPart and (m.PrimaryPart.Position - root.Position).Magnitude < 60 then
					danger = true
					break
				end
			end
		end
		combatMusic.Volume += ((if danger then 0.55 else 0) - combatMusic.Volume) * math.min(dt * 1.5, 1)
	end
end)

-- ------------------------------------------------------------------ server events
Remotes.Notify.OnClientEvent:Connect(function(text: string, kind: string?)
	Hud.toast(text, kind)
	if kind == "item" then oneShot("pickup", 0.4) end
end)

Remotes.Achievement.OnClientEvent:Connect(function(title: string, desc: string)
	Hud.achievement(title, desc)
	oneShot("music_discovery", 0.6)
end)

Remotes.Sleep.OnClientEvent:Connect(function()
	Hud.fade(1.4)
end)

Remotes.OpenUI.OnClientEvent:Connect(function(kind: string, arg: any)
	if kind == "fade" then
		Hud.fade(0.5)
	elseif kind == "keypad" then
		Menus.keypad()
	elseif kind == "keypad_ok" then
		Menus.keypadResult(true)
	elseif kind == "keypad_wrong" then
		Menus.keypadResult(false)
	elseif kind == "note" then
		Menus.note(arg)
	elseif kind == "map" then
		if Menus.open ~= "map" then Menus.map() end
	elseif kind == "ending_choice" then
		Menus.endingChoice()
	end
end)

Remotes.Ending.OnClientEvent:Connect(function(_hangarCenter: Vector3, outside: Vector3, day: number)
	Menus.close()
	Placement.stop()
	Hud.ending(outside, day)
end)

-- ------------------------------------------------------------------ character life cycle
local function onCharacter(ch: Model)
	local hum = ch:WaitForChild("Humanoid") :: Humanoid
	hum.Died:Connect(function()
		Menus.close()
		Placement.stop()
		Hud.toast("Dir wird schwarz vor Augen … Du wachst am Strand wieder auf.", "warn")
	end)
	-- tool swing sound
	ch.ChildAdded:Connect(function(t)
		if t:IsA("Tool") then
			t.Activated:Connect(function()
				local id = t:GetAttribute("ItemId")
				if id == "axe" then oneShot("chop", 0.5) end
				if id == "rifle" then shoot() end
			end)
			t.Unequipped:Connect(function()
				if t:GetAttribute("ItemId") == "rifle" then setScope(false) end
			end)
		end
	end)
end
if player.Character then task.spawn(onCharacter, player.Character) end
player.CharacterAdded:Connect(onCharacter)

-- ------------------------------------------------------------------ intro (first visit only)
task.spawn(function()
	while not workspace:GetAttribute("WorldReady") or not player:GetAttribute("Ready") do
		task.wait(0.2)
	end
	if player:GetAttribute("SeenIntro") then
		Hud.toast(Config.Texts.tip, "info")
		return
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local ship = Island.places.ship
	cam.CFrame = CFrame.lookAt(ship + Vector3.new(46, 16, 70), ship + Vector3.new(0, 6, 0))
	Hud.intro(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			cam.CameraType = Enum.CameraType.Custom
			return
		end
		local target = root.CFrame * CFrame.new(0, 4, 13)
		TweenService:Create(cam, TweenInfo.new(7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			CFrame = CFrame.lookAt(target.Position, root.Position + root.CFrame.LookVector * 20 + Vector3.new(0, 2, 0)),
		}):Play()
		task.delay(7.1, function()
			cam.CameraType = Enum.CameraType.Custom
		end)
	end)
end)
