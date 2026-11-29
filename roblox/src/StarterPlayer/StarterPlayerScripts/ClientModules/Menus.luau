--!nonstrict
-- Backpack & crafting, the leather build book with 3D previews, the island map,
-- notes, the bunker keypad and the ending choice.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Island = require(ReplicatedStorage.Shared.Island)
local Structures = require(ReplicatedStorage.Shared.Structures)
local Ui = require(script.Parent.Ui)

local Menus = {}
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local gui: ScreenGui
Menus.open = nil :: string?
local current: Instance? = nil
Menus.onPlace = nil :: ((string) -> ())?

local function inv(): { [string]: number }
	local out = {}
	local f = player:FindFirstChild("Inventory")
	if f then
		for _, v in f:GetChildren() do
			if v:IsA("IntValue") then out[v.Name] = v.Value end
		end
	end
	return out
end

function Menus.init(screen: ScreenGui)
	gui = screen
end

function Menus.close()
	if current then current:Destroy() end
	current = nil
	Menus.open = nil
end

local function dim(): Frame
	local f = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0.01, 0.02), BackgroundTransparency = 0.4, ZIndex = 20, BorderSizePixel = 0 }, gui)
	-- Modal frees the mouse in first person so the menus can be clicked
	local btn = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 20, Modal = true }, f)
	btn.Activated:Connect(Menus.close)
	return f
end

-- ------------------------------------------------------------------ backpack & crafting
function Menus.inventory()
	Menus.close()
	Menus.open = "inventory"
	local d = dim()
	current = d
	local p = Ui.panel(d, UDim2.fromOffset(1080, 620), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	p.ZIndex = 21
	Ui.padding(p, 20)
	Ui.label(p, "Rucksack", 30, Ui.TEXT, Enum.Font.Oswald, { ZIndex = 22 })
	Ui.label(p, "Klicke einen Gegenstand an: essen, trinken, lesen, anziehen.", 15, Ui.DIM, nil, { Position = UDim2.fromOffset(0, 38), ZIndex = 22 })
	local grid = Ui.new("ScrollingFrame", { Size = UDim2.new(0, 640, 1, -80), Position = UDim2.fromOffset(0, 70), BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 22, BorderSizePixel = 0 }, p)
	Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(120, 84), CellPadding = UDim2.fromOffset(8, 8) }, grid)
	Ui.label(p, "Herstellen", 30, Ui.TEXT, Enum.Font.Oswald, { Position = UDim2.fromOffset(670, 0), Size = UDim2.fromOffset(370, 36), ZIndex = 22 })
	local craft = Ui.new("ScrollingFrame", { Size = UDim2.new(0, 370, 1, -80), Position = UDim2.fromOffset(670, 70), BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 22, BorderSizePixel = 0 }, p)
	Ui.list(craft, 6)
	local function refill()
		for _, c in grid:GetChildren() do if c:IsA("GuiButton") then c:Destroy() end end
		for _, c in craft:GetChildren() do if c:IsA("GuiButton") then c:Destroy() end end
		local items = inv()
		for id, n in items do
			local def = Config.Items[id]
			if def then
				local b = Ui.button(grid, def.name .. "\n×" .. n, UDim2.fromOffset(120, 84), function()
					if def.kind == "map" or id == "map" then
						Menus.map()
					elseif def.kind ~= "tool" and def.kind ~= "resource" then
						Remotes.UseItem:FireServer(id)
						task.wait(0.15)
					end
				end, { TextSize = 15, ZIndex = 23, BackgroundColor3 = def.color:Lerp(Color3.new(0, 0, 0), 0.72), TextWrapped = true })
				Ui.stroke(b, def.color, 1, 0.3)
			end
		end
		for _, r in Config.Recipes do
			local can = r.tool == nil or (items[r.tool] or 0) > 0
			local parts = {}
			for k, n in r.inp do
				if (items[k] or 0) < n then can = false end
				table.insert(parts, n .. " " .. Config.Items[k].name)
			end
			local outId = next(r.out)
			local txt = Config.Items[outId].name .. " ×" .. r.out[outId] .. "\n" .. table.concat(parts, " + ") .. (if r.tool then " · " .. Config.Items[r.tool].name else "")
			local b = Ui.button(craft, txt, UDim2.new(1, -10, 0, 58), function()
				Remotes.Craft:FireServer(r.id)
			end, { TextSize = 15, ZIndex = 23, TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = can })
			Ui.padding(b, 8)
			if not can then b.TextTransparency = 0.55 end
		end
	end
	refill()
	local f = player:FindFirstChild("Inventory")
	if f then
		local c1 = f.ChildAdded:Connect(refill)
		local c2 = f.ChildRemoved:Connect(refill)
		local conns = {}
		for _, v in f:GetChildren() do table.insert(conns, v.Changed:Connect(refill)) end
		d.Destroying:Connect(function()
			c1:Disconnect(); c2:Disconnect()
			for _, c in conns do c:Disconnect() end
		end)
	end
end

-- ------------------------------------------------------------------ build book
function Menus.book(onPlace: (string) -> ())
	Menus.close()
	Menus.open = "book"
	local d = dim()
	current = d
	local book = Ui.new("Frame", { Size = UDim2.fromOffset(1180, 700), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(86, 52, 30), ZIndex = 21, BorderSizePixel = 0 }, d)
	Ui.corner(book, 10)
	Ui.new("UIStroke", { Color = Color3.fromRGB(210, 170, 120), Thickness = 2, Transparency = 0.4 }, book)
	local function page(x: number): Frame
		local pg = Ui.new("Frame", { Size = UDim2.new(0.5, -40, 1, -44), Position = UDim2.new(x, if x == 0 then 22 else 18, 0, 22), BackgroundColor3 = Ui.PAPER, ZIndex = 22, BorderSizePixel = 0 }, book)
		Ui.corner(pg, 4)
		Ui.new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(236, 226, 196)), ColorSequenceKeypoint.new(1, Color3.fromRGB(206, 192, 156)) }), Rotation = if x == 0 then 0 else 180 }, pg)
		Ui.padding(pg, 26)
		return pg
	end
	local left, right = page(0), page(0.5)
	Ui.new("Frame", { Size = UDim2.new(0, 16, 1, -44), Position = UDim2.new(0.5, -8, 0, 22), BackgroundColor3 = Color3.fromRGB(40, 24, 14), BackgroundTransparency = 0.3, ZIndex = 23, BorderSizePixel = 0 }, book)
	-- ribbons per category
	local ribbons = Ui.new("Frame", { Size = UDim2.fromOffset(150, 420), Position = UDim2.fromOffset(-140, 60), BackgroundTransparency = 1, ZIndex = 20 }, book)
	Ui.list(ribbons, 8)
	local title = Ui.label(left, "", 52, Ui.INK, Enum.Font.PatrickHand, { ZIndex = 23 })
	local list = Ui.new("Frame", { Size = UDim2.new(1, 0, 1, -110), Position = UDim2.fromOffset(0, 80), BackgroundTransparency = 1, ZIndex = 23 }, left)
	Ui.list(list, 4)
	Ui.label(left, "Wähle einen Bauplan. Bring dann das Material zur Baustelle.", 18, Color3.fromRGB(96, 76, 56), Enum.Font.PatrickHand, { Position = UDim2.new(0, 0, 1, -26), ZIndex = 23 })
	-- right page: polaroid with a rotating 3D preview
	local photo = Ui.new("Frame", { Size = UDim2.fromOffset(480, 300), BackgroundColor3 = Color3.fromRGB(244, 242, 232), Rotation = -1.5, ZIndex = 23, BorderSizePixel = 0 }, right)
	local vpf = Ui.new("ViewportFrame", { Size = UDim2.new(1, -20, 1, -36), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromRGB(128, 140, 148), Ambient = Color3.fromRGB(170, 170, 180), LightColor = Color3.fromRGB(255, 240, 220), LightDirection = Vector3.new(-1, -1, -0.6), ZIndex = 24, BorderSizePixel = 0 }, photo)
	local world = Ui.new("WorldModel", {}, vpf)
	local vcam = Ui.new("Camera", { FieldOfView = 40 }, vpf)
	vpf.CurrentCamera = vcam
	for _, cx in { -24, 430 } do
		Ui.new("Frame", { Size = UDim2.fromOffset(74, 22), Position = UDim2.fromOffset(cx, -10), Rotation = if cx < 0 then -8 else 9, BackgroundColor3 = Color3.fromRGB(236, 226, 180), BackgroundTransparency = 0.2, ZIndex = 25, BorderSizePixel = 0 }, photo)
	end
	local name = Ui.label(right, "", 44, Ui.INK, Enum.Font.PatrickHand, { Position = UDim2.fromOffset(0, 312), ZIndex = 23 })
	local desc = Ui.label(right, "", 22, Color3.fromRGB(96, 76, 56), Enum.Font.PatrickHand, { Position = UDim2.fromOffset(0, 360), ZIndex = 23 })
	local costs = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 120), Position = UDim2.fromOffset(0, 394), BackgroundTransparency = 1, ZIndex = 23 }, right)
	Ui.list(costs, 0)
	local selected = ""
	local stamp = Ui.button(right, "BAUPLAN SETZEN", UDim2.fromOffset(240, 50), function()
		if selected ~= "" then
			Menus.close()
			onPlace(selected)
		end
	end, { Position = UDim2.new(1, -250, 1, -60), Rotation = -5, ZIndex = 24, Font = Enum.Font.Oswald, TextSize = 26, TextColor3 = Ui.RED, BackgroundColor3 = Color3.fromRGB(230, 200, 180), BackgroundTransparency = 0.6 })
	Ui.stroke(stamp, Ui.RED, 3, 0)
	local spin = 0
	local model: Model? = nil
	local conn = RunService.RenderStepped:Connect(function(dt)
		spin += dt * 0.5
		if model then
			local size = model:GetExtentsSize()
			local ext = math.max(size.X, size.Z, size.Y * 1.4)
			local center = Vector3.new(0, size.Y * 0.45, 0)
			vcam.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(spin) * ext * 1.6, size.Y * 0.6 + ext * 0.5, math.cos(spin) * ext * 1.6), center)
		end
	end)
	d.Destroying:Connect(function() conn:Disconnect() end)
	local function select(id: string)
		selected = id
		local bp = Config.Blueprints[id]
		name.Text = bp.name
		desc.Text = bp.desc
		for _, c in costs:GetChildren() do if c:IsA("TextLabel") then c:Destroy() end end
		local items = inv()
		for k, n in bp.cost do
			local have = items[k] or 0
			local ok = have >= n
			Ui.label(costs, (if ok then "✓  " else "✗  ") .. Config.Items[k].name .. "   " .. math.min(have, 999) .. " / " .. n, 28, if ok then Ui.GREEN else Ui.RED, Enum.Font.PatrickHand, { ZIndex = 23 })
		end
		if model then model:Destroy() end
		model = Structures.build(id, CFrame.new(), false)
		model.Parent = world
	end
	local function showCat(cat: string)
		for _, c in ribbons:GetChildren() do if c:IsA("GuiButton") then c:Destroy() end end
		for i, c in Config.BuildCategories do
			local b = Ui.button(ribbons, Config.CategoryNames[c], UDim2.fromOffset(if c == cat then 150 else 136, 46), function() showCat(c) end, { LayoutOrder = i, Font = Enum.Font.PatrickHand, TextSize = 26, BackgroundColor3 = Config.CategoryColors[c], ZIndex = 20, TextXAlignment = Enum.TextXAlignment.Left })
			Ui.padding(b, 10)
		end
		title.Text = Config.CategoryNames[cat]
		title.TextColor3 = Config.CategoryColors[cat]:Lerp(Color3.new(0, 0, 0), 0.35)
		for _, c in list:GetChildren() do if c:IsA("GuiButton") then c:Destroy() end end
		local first = nil
		local items = inv()
		for _, id in Config.BlueprintOrder do
			local bp = Config.Blueprints[id]
			if bp and bp.cat == cat then
				first = first or id
				local can = true
				for k, n in bp.cost do if (items[k] or 0) < n then can = false end end
				local b = Ui.new("TextButton", { Text = (if can then "✓ " else "•  ") .. bp.name, TextSize = 34, Font = Enum.Font.PatrickHand, TextColor3 = if can then Ui.GREEN else Ui.INK, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 42), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 24 }, list)
				b.MouseEnter:Connect(function() select(id) end)
				b.Activated:Connect(function() select(id) end)
			end
		end
		-- page turn
		right.Size = UDim2.new(0, 0, 1, -44)
		TweenService:Create(right, TweenInfo.new(0.3, Enum.EasingStyle.Sine), { Size = UDim2.new(0.5, -40, 1, -44) }):Play()
		if first then select(first) end
	end
	showCat("fire")
end

-- ------------------------------------------------------------------ island map
function Menus.map()
	if (inv().map or 0) <= 0 then
		return false
	end
	Menus.close()
	Menus.open = "map"
	local d = dim()
	current = d
	local sheet = Ui.new("Frame", { Size = UDim2.fromOffset(760, 800), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.PAPER, Rotation = 0.6, ZIndex = 21, BorderSizePixel = 0 }, d)
	Ui.padding(sheet, 24)
	Ui.label(sheet, "Insel – Expeditionskarte", 40, Ui.INK, Enum.Font.PatrickHand, { ZIndex = 22 })
	local N = 64
	local px = 680 / N
	local mapf = Ui.new("Frame", { Size = UDim2.fromOffset(680, 680), Position = UDim2.fromOffset(16, 56), BackgroundColor3 = Color3.fromRGB(94, 128, 140), ZIndex = 22, BorderSizePixel = 0 }, sheet)
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local x = -Island.HALF + (i + 0.5) * Island.SIZE / N
			local z = -Island.HALF + (j + 0.5) * Island.SIZE / N
			local h = Island.height(x, z)
			local col: Color3
			if h < 0 then
				col = Color3.fromRGB(110, 150, 164):Lerp(Color3.fromRGB(80, 110, 136), math.clamp(-h / 25, 0, 1))
			elseif Island.isLake(x, z) then
				col = Color3.fromRGB(104, 146, 160)
			elseif h < 3 then
				col = Color3.fromRGB(214, 196, 150)
			elseif h > Island.SNOW_LINE then
				col = Color3.fromRGB(242, 240, 232)
			elseif h > Island.SNOW_LINE - 100 then
				col = Color3.fromRGB(150, 142, 128)
			else
				col = Color3.fromRGB(170, 180, 120):Lerp(Color3.fromRGB(92, 124, 84), math.clamp(Island.forestDensity(x, z) * 1.3, 0, 1))
			end
			local shade = math.clamp(1 + (Island.height(x - 16, z - 16) - h) * 0.012, 0.7, 1.25)
			col = Color3.new(math.min(col.R * shade, 1), math.min(col.G * shade, 1), math.min(col.B * shade, 1))
			if h > 0 and (math.floor(h / 40) ~= math.floor(Island.height(x + 32, z) / 40)) then
				col = col:Lerp(Color3.new(0.2, 0.15, 0.1), 0.3)
			end
			Ui.new("Frame", { Size = UDim2.fromOffset(px + 1, px + 1), Position = UDim2.fromOffset(i * px, j * px), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 22 }, mapf)
		end
	end
	local function mark(pos: Vector3, text: string, col: Color3)
		local u = (pos.X + Island.HALF) / Island.SIZE * 680
		local v = (pos.Z + Island.HALF) / Island.SIZE * 680
		local dot = Ui.new("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(u - 6, v - 6), BackgroundColor3 = col, ZIndex = 24, BorderSizePixel = 0 }, mapf)
		Ui.corner(dot, 6)
		Ui.label(mapf, text, 22, col, Enum.Font.PatrickHand, { Position = UDim2.fromOffset(u + 9, v - 14), Size = UDim2.fromOffset(160, 26), ZIndex = 24 })
	end
	mark(Island.places.ship, "Schiff", Color3.fromRGB(60, 30, 20))
	for key, label in { plane = "Flugzeug", temple = "Tempel", cave = "Höhle", cabin = "Hütte", camp = "Lager" } do
		if player:GetAttribute("Found_" .. key) then mark(Island.places[key], label, if key == "camp" then Ui.RED else Color3.fromRGB(60, 30, 20)) end
	end
	if player:GetAttribute("Summit") then mark(Island.places.peak, "Gipfel", Color3.fromRGB(60, 30, 20)) end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root.Position.Y > -100 then
		mark(root.Position, "Du", Color3.fromRGB(210, 30, 20))
	end
	Ui.label(sheet, "[M] oder Klick: schließen · Entdeckte Orte werden eingetragen", 20, Color3.fromRGB(96, 76, 56), Enum.Font.PatrickHand, { Position = UDim2.new(0, 0, 1, -30), ZIndex = 22 })
	return true
end

-- ------------------------------------------------------------------ notes, keypad, ending choice
function Menus.note(text: string)
	Menus.close()
	Menus.open = "note"
	local d = dim()
	current = d
	local paper = Ui.new("Frame", { Size = UDim2.fromOffset(620, 560), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.PAPER, Rotation = -1, ZIndex = 21, BorderSizePixel = 0 }, d)
	Ui.padding(paper, 34)
	Ui.label(paper, text, 26, Ui.INK, Enum.Font.PatrickHand, { Size = UDim2.fromScale(1, 1), TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 22 })
end

function Menus.keypad()
	Menus.close()
	Menus.open = "keypad"
	local d = dim()
	current = d
	local p = Ui.panel(d, UDim2.fromOffset(340, 470), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	p.ZIndex = 21
	Ui.padding(p, 18)
	Ui.label(p, "STATION K-7 · ZUGANG", 20, Ui.DIM, Enum.Font.Oswald, { ZIndex = 22 })
	local disp = Ui.label(p, "____", 46, Color3.fromRGB(80, 255, 130), Enum.Font.Code, { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 56), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 22 })
	Menus.keypadDisplay = disp
	local code = ""
	local grid = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 320), Position = UDim2.fromOffset(0, 100), BackgroundTransparency = 1, ZIndex = 22 }, p)
	Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(92, 68), CellPadding = UDim2.fromOffset(8, 8) }, grid)
	for _, k in { "1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK" } do
		Ui.button(grid, k, UDim2.fromOffset(92, 68), function()
			if k == "C" then
				code = ""
			elseif k == "OK" then
				Remotes.Keypad:FireServer(code)
				code = ""
				return
			elseif #code < 4 then
				code ..= k
			end
			disp.Text = code .. string.rep("_", 4 - #code)
			disp.TextColor3 = Color3.fromRGB(80, 255, 130)
		end, { TextSize = 26, ZIndex = 23 })
	end
end

function Menus.keypadResult(ok: boolean)
	local disp = Menus.keypadDisplay
	if disp and disp.Parent then
		disp.Text = if ok then "OFFEN" else "FEHLER"
		disp.TextColor3 = if ok then Color3.fromRGB(80, 255, 130) else Color3.fromRGB(255, 80, 60)
		if ok then task.delay(0.8, Menus.close) end
	end
end

function Menus.endingChoice()
	Menus.close()
	Menus.open = "ending"
	local d = dim()
	current = d
	local p = Ui.panel(d, UDim2.fromOffset(680, 330), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	p.ZIndex = 21
	Ui.padding(p, 22)
	Ui.list(p, 12)
	Ui.label(p, "Das alte Flugzeug", 32, Ui.ACCENT, Enum.Font.Oswald, { ZIndex = 22 })
	Ui.label(p, "Der Tank ist voll, der Motor springt an. Durch das offene Hangartor siehst du den Himmel. Port Halvard liegt rund 300 km im Südosten.", 18, Ui.TEXT, nil, { Size = UDim2.new(1, 0, 0, 50), ZIndex = 22 })
	Ui.button(p, "Losfliegen und die Insel verlassen (Spielende)", UDim2.new(1, 0, 0, 48), function()
		Menus.close()
		Remotes.Ending:FireServer("escape")
	end, { ZIndex = 23 })
	Ui.button(p, "Hierbleiben und weiterspielen", UDim2.new(1, 0, 0, 48), Menus.close, { ZIndex = 23 })
end

return Menus
