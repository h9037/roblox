--!strict
-- Small helpers for building a bright, chunky cartoon UI in code:
-- thick dark outlines, gradients, rounded corners and bouncy animations.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Theme = Config.Theme

local Ui = {}

Ui.Font = Enum.Font.FredokaOne

function Ui.make(className: string, props: { [string]: any }, children: { Instance }?): any
	local obj = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(obj :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = obj
	end
	if props.Parent then
		obj.Parent = props.Parent
	end
	return obj
end

local make = Ui.make

function Ui.corner(r: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Ui.stroke(thickness: number, color: Color3?): UIStroke
	return make("UIStroke", {
		Thickness = thickness,
		Color = color or Theme.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Ui.textStroke(thickness: number): UIStroke
	return make("UIStroke", { Thickness = thickness, Color = Theme.Ink })
end

-- Lighter on top, darker at the bottom: makes flat colors look like candy.
function Ui.gradient(color: Color3): UIGradient
	local h, s, v = color:ToHSV()
	return make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHSV(h, s * 0.75, math.min(1, v * 1.15)), Color3.fromHSV(h, math.min(1, s * 1.1), v * 0.82)),
	})
end

function Ui.padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return make("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u })
end

function Ui.tween(obj: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Every animated element gets a UIScale we can squash and stretch.
function Ui.scaleOf(obj: GuiObject): UIScale
	local s = obj:FindFirstChildOfClass("UIScale")
	if not s then
		s = make("UIScale", { Parent = obj })
	end
	return s :: UIScale
end

function Ui.pop(obj: GuiObject, amount: number?)
	local s = Ui.scaleOf(obj)
	s.Scale = 1 + (amount or 0.15)
	Ui.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- "Can't do that" wiggle: a quick side-to-side nudge (no rotation).
-- Safe to spam: it always snaps back to the original spot.
local shaking: { [GuiObject]: { Base: UDim2, Token: number } } = {}
function Ui.shake(obj: GuiObject)
	local info = shaking[obj]
	if not info then
		info = { Base = obj.Position, Token = 0 }
		shaking[obj] = info
	end
	info.Token += 1
	local token = info.Token
	local base = info.Base
	task.spawn(function()
		for _, dx in { -7, 7, -4, 4, 0 } do
			if info.Token ~= token then
				return -- a newer shake took over
			end
			obj.Position = base + UDim2.fromOffset(dx, 0)
			task.wait(0.04)
		end
		if info.Token == token then
			obj.Position = base
			shaking[obj] = nil
		end
	end)
end

-- A big candy button with an outline, a gradient and a squish on press.
function Ui.button(props: {
	Text: string,
	Color: Color3,
	Size: UDim2,
	Parent: Instance?,
	LayoutOrder: number?,
	TextSize: number?,
}): TextButton
	local b = make("TextButton", {
		Size = props.Size,
		BackgroundColor3 = Theme.White,
		Text = props.Text,
		TextColor3 = Theme.White,
		Font = Ui.Font,
		TextScaled = props.TextSize == nil,
		TextSize = props.TextSize or 14,
		AutoButtonColor = false,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, {
		Ui.corner(14),
		Ui.stroke(3),
		Ui.gradient(props.Color),
		Ui.textStroke(2.5),
		make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
		make("UITextSizeConstraint", { MaxTextSize = 30 }),
	})
	local scale = Ui.scaleOf(b)
	b.MouseEnter:Connect(function()
		Ui.tween(scale, 0.12, { Scale = 1.06 })
	end)
	b.MouseLeave:Connect(function()
		Ui.tween(scale, 0.12, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		Ui.tween(scale, 0.06, { Scale = 0.9 })
	end)
	b.MouseButton1Up:Connect(function()
		Ui.tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	return b
end

function Ui.setButtonColor(b: GuiObject, color: Color3)
	local g = b:FindFirstChildOfClass("UIGradient")
	if g then
		g:Destroy()
	end
	Ui.gradient(color).Parent = b
end

function Ui.short(n: number): string
	n = math.floor(n)
	local units = { { 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in units do
		if n >= u[1] then
			return (("%.1f%s"):format(n / u[1], u[2]):gsub("%.0(%a)", "%1"))
		end
	end
	return tostring(n)
end

return Ui
