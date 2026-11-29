--!nonstrict
-- UI building helpers (dark glass panels, paper pages, buttons).
local Ui = {}

Ui.BG = Color3.fromRGB(14, 18, 24)
Ui.TEXT = Color3.fromRGB(234, 238, 244)
Ui.DIM = Color3.fromRGB(160, 172, 186)
Ui.ACCENT = Color3.fromRGB(250, 184, 82)
Ui.ICE = Color3.fromRGB(158, 214, 255)
Ui.PAPER = Color3.fromRGB(224, 212, 178)
Ui.INK = Color3.fromRGB(46, 36, 26)
Ui.GREEN = Color3.fromRGB(40, 110, 46)
Ui.RED = Color3.fromRGB(160, 36, 26)

function Ui.new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then o.Parent = parent end
	return o
end

function Ui.corner(parent: Instance, r: number?)
	Ui.new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, parent)
end

function Ui.stroke(parent: Instance, color: Color3?, t: number?, trans: number?)
	Ui.new("UIStroke", { Color = color or Color3.fromRGB(200, 220, 240), Thickness = t or 1, Transparency = trans or 0.75, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

function Ui.panel(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2?): Frame
	local f = Ui.new("Frame", { Size = size, Position = pos, AnchorPoint = anchor or Vector2.zero, BackgroundColor3 = Ui.BG, BackgroundTransparency = 0.18, BorderSizePixel = 0 }, parent)
	Ui.corner(f, 10)
	Ui.stroke(f)
	return f
end

function Ui.label(parent: Instance, text: string, size: number, color: Color3?, font: Enum.Font?, props: { [string]: any }?): TextLabel
	local l = Ui.new("TextLabel", {
		Text = text, TextSize = size, TextColor3 = color or Ui.TEXT, Font = font or Enum.Font.GothamMedium,
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, size + 6), TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, parent)
	if props then for k, v in props do (l :: any)[k] = v end end
	return l
end

function Ui.button(parent: Instance, text: string, size: UDim2, onClick: () -> (), props: { [string]: any }?): TextButton
	local b = Ui.new("TextButton", {
		Text = text, TextSize = 18, TextColor3 = Ui.TEXT, Font = Enum.Font.GothamBold, AutoButtonColor = true,
		BackgroundColor3 = Color3.fromRGB(34, 44, 56), BackgroundTransparency = 0.1, Size = size, BorderSizePixel = 0,
	}, parent)
	Ui.corner(b, 6)
	Ui.stroke(b)
	if props then for k, v in props do (b :: any)[k] = v end end
	b.Activated:Connect(onClick)
	return b
end

function Ui.list(parent: Instance, pad: number?, horizontal: boolean?)
	return Ui.new("UIListLayout", {
		Padding = UDim.new(0, pad or 6), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
	}, parent)
end

function Ui.padding(parent: Instance, p: number)
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p), PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p) }, parent)
end

return Ui
