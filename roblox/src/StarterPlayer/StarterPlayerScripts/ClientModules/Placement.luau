--!nonstrict
-- Blueprint placement: a glowing ghost follows the mouse (or the screen centre
-- on touch / gamepad). [Klick]/[Enter]/R2/"Setzen" places it, [R]/DPad rotates,
-- [Q]/[Backspace]/B cancels. Walls, floors and palisades stay in placement mode
-- and snap to a 6-stud grid so they line up.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Structures = require(ReplicatedStorage.Shared.Structures)
local Ui = require(script.Parent.Ui)

local Placement = {}
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

Placement.active = false
local ghost: Model? = nil
local highlight: Highlight? = nil
local current = ""
local yaw = 0
local valid = false
local target: CFrame? = nil
local stepConn: RBXScriptConnection? = nil
local hint: Frame? = nil
local gui: ScreenGui? = nil

local SNAP = { log_wall = true, log_floor = true, spike_wall = true }
local MAX_DIST = 34

function Placement.init(screen: ScreenGui)
	gui = screen
end

local function aimPoint(): (Vector3?, Vector3?)
	local cam = workspace.CurrentCamera
	local screenPos: Vector2
	local centre = (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
		or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		or UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
	if centre then
		screenPos = cam.ViewportSize / 2
	else
		screenPos = UserInputService:GetMouseLocation()
	end
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { ghost }
	if player.Character then table.insert(ignore, player.Character) end
	local forest = workspace:FindFirstChild("Forest")
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 160, params)
	if not hit then return nil, nil end
	-- do not stack blueprints on trees, bushes or loose items
	if forest and hit.Instance:IsDescendantOf(forest) and hit.Instance.Name ~= "Trunk" then
		local below = workspace:Raycast(hit.Position + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), params)
		if below and not below.Instance:IsDescendantOf(forest) then hit = below end
	end
	return hit.Position, hit.Normal
end

local function update()
	if not ghost then return end
	local pos, normal = aimPoint()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not pos or not root then
		valid = false
	else
		if SNAP[current] then
			pos = Vector3.new(math.round(pos.X / 6) * 6, pos.Y, math.round(pos.Z / 6) * 6)
		end
		local dist = (pos - root.Position).Magnitude
		valid = dist < MAX_DIST and normal.Y > 0.72 and pos.Y > 0.6
		target = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
		ghost:PivotTo(target)
	end
	if highlight then
		highlight.FillColor = if valid then Color3.fromRGB(110, 230, 150) else Color3.fromRGB(240, 90, 80)
		highlight.OutlineColor = if valid then Color3.fromRGB(200, 255, 220) else Color3.fromRGB(255, 180, 170)
	end
end

local function unbind()
	for _, a in { "FB_Place", "FB_Rotate", "FB_RotateBack", "FB_Cancel" } do
		ContextActionService:UnbindAction(a)
	end
end

function Placement.stop()
	Placement.active = false
	unbind()
	if stepConn then stepConn:Disconnect() end
	stepConn = nil
	if ghost then ghost:Destroy() end
	ghost = nil
	highlight = nil
	if hint then hint:Destroy() end
	hint = nil
end

local function place()
	if not valid or not target then
		return
	end
	Remotes.PlaceBlueprint:FireServer(current, target)
	if not SNAP[current] then
		Placement.stop()
	end
end

function Placement.start(id: string)
	Placement.stop()
	if not Config.Blueprints[id] then return end
	Placement.active = true
	current = id
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:UnequipTools() end
	ghost = Structures.build(id, CFrame.new(0, -500, 0), true)
	for _, p in ghost:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanTouch = false
			p.Locked = true
		end
	end
	highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = ghost
	ghost.Parent = workspace
	stepConn = RunService.RenderStepped:Connect(update)
	local step = if SNAP[id] then math.pi / 2 else math.pi / 8
	ContextActionService:BindActionAtPriority("FB_Place", function(_, state)
		if state == Enum.UserInputState.Begin then place() end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.UserInputType.MouseButton1, Enum.KeyCode.Return, Enum.KeyCode.ButtonR2)
	ContextActionService:BindActionAtPriority("FB_Rotate", function(_, state)
		if state == Enum.UserInputState.Begin then yaw += step end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.R, Enum.KeyCode.DPadRight)
	ContextActionService:BindActionAtPriority("FB_RotateBack", function(_, state)
		if state == Enum.UserInputState.Begin then yaw -= step end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.T, Enum.KeyCode.DPadLeft)
	ContextActionService:BindActionAtPriority("FB_Cancel", function(_, state)
		if state == Enum.UserInputState.Begin then Placement.stop() end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Q, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	if gui then
		local bp = Config.Blueprints[id]
		hint = Ui.panel(gui, UDim2.fromOffset(620, 64), UDim2.new(0.5, 0, 1, -100), Vector2.new(0.5, 0))
		Ui.padding(hint, 8)
		Ui.label(hint, "BAUPLAN: " .. bp.name:upper(), 18, Ui.ACCENT, Enum.Font.Oswald)
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local keys = if touch
			then "Ziele mit der Kamera (Bildmitte) und tippe auf Setzen."
			else "[Klick] Setzen · [R]/[T] Drehen · [Q] Abbrechen · Controller: R2 / Steuerkreuz / B"
		Ui.label(hint, keys, 15, Ui.DIM, nil, { Position = UDim2.fromOffset(0, 26) })
		if touch then
			local row = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 54), Position = UDim2.fromOffset(0, -70), BackgroundTransparency = 1 }, hint)
			Ui.list(row, 10, true)
			Ui.button(row, "Setzen", UDim2.fromOffset(180, 54), place, { BackgroundColor3 = Color3.fromRGB(40, 110, 60) })
			Ui.button(row, "Drehen", UDim2.fromOffset(180, 54), function() yaw += step end)
			Ui.button(row, "Abbrechen", UDim2.fromOffset(180, 54), Placement.stop, { BackgroundColor3 = Color3.fromRGB(120, 40, 34) })
		end
	end
end

return Placement
