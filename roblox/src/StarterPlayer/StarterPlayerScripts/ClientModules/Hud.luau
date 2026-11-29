--!nonstrict
-- HUD: survival bars, clock/temperature, compass, toasts, achievements,
-- loading screen, intro story, fades and the ending flight.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(script.Parent.Ui)

local Hud = {}
local player = Players.LocalPlayer
local gui: ScreenGui
local toastBox: Frame
local fadeFrame: Frame
local bars = {}
local clock: TextLabel
local tempLbl: TextLabel
local compass: Frame
local compassItems = {}
Hud.stamina = 100
Hud.edges = {} :: { any }
Hud.crosshair = nil :: Frame?

local ROWS = {
	{ "Leben", Color3.fromRGB(220, 64, 56) },
	{ "Essen", Color3.fromRGB(230, 158, 64) },
	{ "Wasser", Color3.fromRGB(90, 166, 242) },
	{ "Wärme", Color3.fromRGB(250, 200, 90) },
	{ "Nässe", Color3.fromRGB(116, 190, 230) },
	{ "Ausdauer", Color3.fromRGB(140, 216, 116) },
}

function Hud.gui(): ScreenGui
	return gui
end

function Hud.init()
	gui = Ui.new("ScreenGui", { Name = "FrostboundHud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	-- survival panel (bottom left)
	local panel = Ui.panel(gui, UDim2.fromOffset(300, 200), UDim2.new(0, 20, 1, -220))
	panel.BackgroundTransparency = 0.45
	Ui.padding(panel, 12)
	Ui.list(panel, 4)
	for i, r in ROWS do
		local row = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = i }, panel)
		Ui.label(row, r[1]:upper(), 13, Color3.fromRGB(205, 215, 226), Enum.Font.Oswald, { Size = UDim2.new(0, 90, 1, 0) })
		local back = Ui.new("Frame", { Size = UDim2.new(1, -100, 0, 9), Position = UDim2.new(0, 96, 0.5, -4), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, BorderSizePixel = 0 }, row)
		Ui.corner(back, 4)
		local fill = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = r[2], BorderSizePixel = 0 }, back)
		Ui.corner(fill, 4)
		bars[r[1]] = fill
	end
	clock = Ui.label(gui, "", 22, Ui.TEXT, Enum.Font.Oswald, { Position = UDim2.fromOffset(22, 18), Size = UDim2.fromOffset(300, 28) })
	tempLbl = Ui.label(gui, "", 16, Ui.DIM, Enum.Font.GothamMedium, { Position = UDim2.fromOffset(22, 48), Size = UDim2.fromOffset(300, 22) })
	-- compass strip
	compass = Ui.new("Frame", { Size = UDim2.fromOffset(560, 30), Position = UDim2.new(0.5, 0, 0, 16), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.65, ClipsDescendants = true, BorderSizePixel = 0 }, gui)
	Ui.corner(compass, 4)
	for _, n in { "N", "O", "S", "W", "N" } do
		local l = Ui.label(compass, n, 18, Ui.ACCENT, Enum.Font.Oswald, { Size = UDim2.fromOffset(20, 30), TextXAlignment = Enum.TextXAlignment.Center })
		table.insert(compassItems, l)
	end
	Ui.new("Frame", { Size = UDim2.fromOffset(2, 30), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, compass)
	-- toasts (top right)
	toastBox = Ui.new("Frame", { Size = UDim2.fromOffset(420, 400), Position = UDim2.new(1, -20, 0, 20), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1 }, gui)
	Ui.list(toastBox, 6)
	-- edge vignette: frost blue when freezing, red when hurt
	Hud.edges = {}
	for _, e in { { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0), 90 }, { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0.78), -90 }, { UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0, 0), 0 }, { UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0.84, 0), 180 } } do
		local fr = Ui.new("Frame", { Size = e[1], Position = e[2], BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0 }, gui)
		local g = Ui.new("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new(0, 1) }, fr)
		table.insert(Hud.edges, { fr, g })
	end
	Hud.crosshair = Ui.new("Frame", { Size = UDim2.fromOffset(4, 4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false }, gui)
	Ui.corner(Hud.crosshair, 2)
	fadeFrame = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50, BorderSizePixel = 0 }, gui)
	RunService.RenderStepped:Connect(Hud.update)
end

local function stat(name: string, default: number): number
	local s = player:FindFirstChild("Stats")
	local v = s and s:FindFirstChild(name)
	return if v then v.Value else default
end

function Hud.update()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local vals = {
		Leben = if hum then hum.Health / hum.MaxHealth * 100 else 100,
		Essen = stat("Food", 80), Wasser = stat("Water", 80), ["Wärme"] = stat("Warmth", 80), ["Nässe"] = stat("Wet", 0),
		Ausdauer = Hud.stamina,
	}
	for k, fill in bars do
		local v = math.clamp(vals[k] / 100, 0, 1)
		fill.Size = UDim2.fromScale(v, 1)
		local low = (k ~= "Nässe" and v < 0.25) or (k == "Nässe" and v > 0.7)
		fill.BackgroundTransparency = if low and (os.clock() % 0.6) < 0.3 then 0.5 else 0
	end
	-- vignette strength
	local cold = math.clamp((35 - vals["Wärme"]) / 35, 0, 1)
	local hurt = math.clamp((45 - vals.Leben) / 45, 0, 1)
	local col = if hurt > cold then Color3.fromRGB(170, 20, 16) else Color3.fromRGB(190, 225, 255)
	local amount = math.max(cold, hurt)
	for _, e in Hud.edges do
		e[1].BackgroundColor3 = col
		e[1].Visible = amount > 0.02
		e[2].Transparency = NumberSequence.new(1 - amount * 0.75, 1)
	end
	Hud.crosshair.Visible = game:GetService("UserInputService").MouseBehavior == Enum.MouseBehavior.LockCenter
	local t = Lighting.ClockTime
	clock.Text = ("Tag %d   %02d:%02d"):format(workspace:GetAttribute("Day") or 1, math.floor(t), math.floor((t % 1) * 60))
	local weather = ({ clear = "Klar", cloudy = "Bewölkt", rain = "Regen", storm = "Sturm" })[workspace:GetAttribute("Weather") or "clear"] or ""
	tempLbl.Text = ("%d °C  ·  %s"):format(math.floor(stat("Temp", 8) + 0.5), weather)
	-- compass
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local heading = math.atan2(look.X, -look.Z) -- 0 = north (-Z)
	for i, l in compassItems do
		local ang = (i - 1) * math.pi / 2
		local d = (ang - heading + math.pi) % (math.pi * 2) - math.pi
		l.Position = UDim2.new(0.5, d / (math.pi * 0.9) * 560 - 10, 0, 0)
		l.Visible = math.abs(d) < math.pi * 0.45
	end
end

function Hud.toast(text: string, kind: string?)
	local col = ({ warn = Color3.fromRGB(242, 120, 90), item = Ui.ICE, story = Ui.ACCENT, save = Color3.fromRGB(128, 228, 150) })[kind or "info"] or Ui.DIM
	local f = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(10, 14, 20), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, toastBox)
	Ui.corner(f, 6)
	Ui.stroke(f, col, 1, 0.4)
	Ui.padding(f, 10)
	Ui.label(f, text, if kind == "story" then 18 else 16, if kind == "story" then Ui.ACCENT else Ui.TEXT, Enum.Font.GothamMedium, { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0) })
	if #toastBox:GetChildren() > 7 then
		for _, c in toastBox:GetChildren() do
			if c:IsA("Frame") then c:Destroy() break end
		end
	end
	task.delay(if kind == "story" then 7 else 4, function()
		if f.Parent then
			TweenService:Create(f, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
			for _, c in f:GetDescendants() do
				if c:IsA("TextLabel") then TweenService:Create(c, TweenInfo.new(0.6), { TextTransparency = 1 }):Play() end
				if c:IsA("UIStroke") then TweenService:Create(c, TweenInfo.new(0.6), { Transparency = 1 }):Play() end
			end
			task.wait(0.7)
			f:Destroy()
		end
	end)
end

function Hud.achievement(title: string, desc: string)
	local f = Ui.panel(gui, UDim2.fromOffset(520, 92), UDim2.new(0.5, 0, 0, 70), Vector2.new(0.5, 0))
	f.BackgroundTransparency = 0.08
	Ui.stroke(f, Ui.ACCENT, 2, 0)
	Ui.padding(f, 14)
	Ui.label(f, "ERFOLG FREIGESCHALTET", 14, Ui.ACCENT, Enum.Font.Oswald)
	Ui.label(f, title, 26, Ui.TEXT, Enum.Font.Oswald, { Position = UDim2.fromOffset(0, 18) })
	Ui.label(f, desc, 15, Ui.DIM, Enum.Font.GothamMedium, { Position = UDim2.fromOffset(0, 50) })
	f.Position = UDim2.new(0.5, 0, 0, -120)
	TweenService:Create(f, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
	task.delay(5.5, function()
		TweenService:Create(f, TweenInfo.new(0.5), { Position = UDim2.new(0.5, 0, 0, -140) }):Play()
		task.wait(0.6)
		f:Destroy()
	end)
end

function Hud.fade(hold: number?)
	TweenService:Create(fadeFrame, TweenInfo.new(0.45), { BackgroundTransparency = 0 }):Play()
	task.delay(0.45 + (hold or 0.3), function()
		TweenService:Create(fadeFrame, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end)
end

-- loading screen while the server builds the island
function Hud.loading()
	if workspace:GetAttribute("WorldReady") then return end
	local f = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 10, 14), ZIndex = 60, BorderSizePixel = 0 }, gui)
	Ui.label(f, "FROSTBOUND", 72, Color3.fromRGB(236, 240, 246), Enum.Font.Oswald, { Position = UDim2.new(0.5, -300, 0.4, -60), Size = UDim2.fromOffset(600, 80), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 61 })
	local sub = Ui.label(f, "Die Insel entsteht …", 18, Ui.DIM, Enum.Font.GothamMedium, { Position = UDim2.new(0.5, -300, 0.4, 30), Size = UDim2.fromOffset(600, 24), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 61 })
	local back = Ui.new("Frame", { Size = UDim2.fromOffset(500, 6), Position = UDim2.new(0.5, -250, 0.4, 70), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, ZIndex = 61, BorderSizePixel = 0 }, f)
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.ACCENT, ZIndex = 62, BorderSizePixel = 0 }, back)
	while not workspace:GetAttribute("WorldReady") do
		local p = workspace:GetAttribute("Progress") or 0
		fill.Size = UDim2.fromScale(p, 1)
		sub.Text = if p < 0.2 then "Berg und Küste formen …" elseif p < 0.7 then "Gelände modellieren …" elseif p < 0.9 then "Wald pflanzen …" else "Wracks und Ruinen platzieren …"
		task.wait(0.1)
	end
	TweenService:Create(f, TweenInfo.new(1), { BackgroundTransparency = 1 }):Play()
	for _, c in f:GetDescendants() do
		if c:IsA("TextLabel") then TweenService:Create(c, TweenInfo.new(1), { TextTransparency = 1 }):Play() end
		if c:IsA("Frame") then TweenService:Create(c, TweenInfo.new(1), { BackgroundTransparency = 1 }):Play() end
	end
	task.wait(1.1)
	f:Destroy()
end

function Hud.intro(onReveal: (() -> ())?)
	local f = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 55, BorderSizePixel = 0 }, gui)
	local lbl = Ui.label(f, "", 30, Color3.fromRGB(232, 236, 242), Enum.Font.GothamMedium, { Position = UDim2.new(0.5, -480, 0.5, -120), Size = UDim2.fromOffset(960, 240), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 56 })
	for _, line in Config.Texts.intro do
		lbl.Text = line
		lbl.TextTransparency = 1
		TweenService:Create(lbl, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		task.wait(4.2)
	end
	TweenService:Create(lbl, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
	task.wait(0.6)
	if onReveal then onReveal() end
	TweenService:Create(f, TweenInfo.new(2.2), { BackgroundTransparency = 1 }):Play()
	task.wait(2.3)
	f:Destroy()
	Hud.toast(Config.Texts.goal, "story")
	task.delay(5, function() Hud.toast(Config.Texts.tip, "info") end)
end

-- the escape flight: the old plane leaves the mountain and flies south over the sea
function Hud.ending(hangarPos: Vector3, day: number)
	local cam = workspace.CurrentCamera
	local plane = Instance.new("Model")
	local yel = Color3.fromRGB(214, 164, 32)
	local function p(size: Vector3, off: Vector3, col: Color3)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.Color = col
		part.Material = Enum.Material.Metal
		part.CFrame = CFrame.new(off)
		part.Parent = plane
		return part
	end
	local body = p(Vector3.new(1.6, 1.6, 7), Vector3.zero, yel)
	p(Vector3.new(14.6, 0.2, 1.8), Vector3.new(0, 0.9, -0.6), yel)
	p(Vector3.new(4.6, 0.12, 1.1), Vector3.new(0, 0.3, 3.3), yel)
	p(Vector3.new(0.12, 1.6, 1.2), Vector3.new(0, 1.1, 3.4), Color3.fromRGB(150, 30, 26))
	plane.PrimaryPart = body
	plane.Parent = workspace
	pcall(function() player:RequestStreamAroundAsync(hangarPos, 8) end)
	local start = hangarPos + Vector3.new(0, 4, -8)
	local dir = Vector3.new(0, 0, 1)
	cam.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local pos = start + dir * (t * 38) + Vector3.new(0, math.max(t - 2, 0) ^ 1.4 * 6, 0)
		plane:PivotTo(CFrame.lookAt(pos, pos + dir + Vector3.new(0, if t > 2 then 0.15 else 0, 0)))
		local camPos = if t < 6 then hangarPos + Vector3.new(40, 30, 90) else pos + Vector3.new(30, 12, -40)
		cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(camPos, pos), 0.08)
	end)
	task.wait(13)
	conn:Disconnect()
	local f = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 70, BorderSizePixel = 0 }, gui)
	TweenService:Create(f, TweenInfo.new(2.5), { BackgroundTransparency = 0 }):Play()
	task.wait(2.6)
	Ui.label(f, "GERETTET", 64, Ui.ACCENT, Enum.Font.Oswald, { Position = UDim2.new(0.5, -300, 0.35, 0), Size = UDim2.fromOffset(600, 80), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 71 })
	Ui.label(f, ("Nach %d Tagen auf der Insel landest du in Port Halvard.\nDein Fortschritt bleibt gespeichert."):format(day), 22, Ui.TEXT, Enum.Font.GothamMedium, { Position = UDim2.new(0.5, -400, 0.35, 100), Size = UDim2.fromOffset(800, 70), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 71 })
	Ui.label(f, "FROSTBOUND · ein Spiel von Nigo", 16, Ui.DIM, Enum.Font.GothamMedium, { Position = UDim2.new(0.5, -300, 0.35, 190), Size = UDim2.fromOffset(600, 24), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 71 })
	Ui.button(f, "Weiterspielen", UDim2.fromOffset(260, 46), function()
		f:Destroy()
		plane:Destroy()
		local ch = player.Character
		if ch then ch:PivotTo(CFrame.new(hangarPos + Vector3.new(0, 4, 14))) end
		cam.CameraType = Enum.CameraType.Custom
	end, { Position = UDim2.new(0.5, -130, 0.35, 240), ZIndex = 72 })
end

return Hud
