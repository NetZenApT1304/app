-- Small helpers for building the casino's UI in code.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Sounds = require(script.Parent.Sounds)

local C = Config.Colors
local Kit = {}

Kit.Colors = C
Kit.Font = Enum.Font.GothamBold
Kit.TitleFont = Enum.Font.FredokaOne

-- make("Frame", { Size = ..., Parent = ... }, { child, child })
function Kit.make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			(inst :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Kit.corner(radius: number?): UICorner
	return Kit.make("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
end

function Kit.stroke(color: Color3?, thickness: number?): UIStroke
	return Kit.make("UIStroke", {
		Color = color or C.SapphireLight,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return Kit.make("UIPadding", { PaddingLeft = u, PaddingRight = u, PaddingTop = u, PaddingBottom = u })
end

function Kit.label(text: string, props: { [string]: any }?): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Text = text,
		Font = Kit.Font,
		TextColor3 = C.White,
		TextScaled = true,
		Size = UDim2.new(1, 0, 0, 24),
	}
	for k, v in props or {} do
		base[k] = v
	end
	local maxText = base.MaxTextSize or 28 -- not a TextLabel property, so take it out
	base.MaxTextSize = nil
	local label = Kit.make("TextLabel", base)
	Kit.make("UITextSizeConstraint", { MaxTextSize = maxText, Parent = label })
	return label
end

function Kit.button(text: string, color: Color3, onClick: () -> (), props: { [string]: any }?): TextButton
	local base = {
		BackgroundColor3 = color,
		Text = text,
		Font = Kit.Font,
		TextColor3 = C.White,
		TextScaled = true,
		AutoButtonColor = false,
		Size = UDim2.new(0, 120, 0, 40),
	}
	for k, v in props or {} do
		base[k] = v
	end
	local silent = base.Silent -- not a TextButton property: true = no click sound
	base.Silent = nil
	local btn = Kit.make("TextButton", base, { Kit.corner(8), Kit.padding(6) })
	Kit.make("UITextSizeConstraint", { MaxTextSize = 22, Parent = btn })
	local stroke = Kit.stroke(Color3.new(1, 1, 1), 1.5)
	stroke.Transparency = 0.7
	stroke.Parent = btn

	local baseColor = color
	btn.MouseEnter:Connect(function()
		if btn.Active then
			TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = baseColor:Lerp(Color3.new(1, 1, 1), 0.2) }):Play()
		end
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = baseColor }):Play()
	end)
	btn.Activated:Connect(function()
		if btn.Active then
			if not silent then
				Sounds.Play("Click")
			end
			onClick()
		end
	end)
	return btn
end

-- Grey a button out and ignore clicks while disabled.
function Kit.setEnabled(btn: GuiButton, enabled: boolean)
	btn.Active = enabled
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = if enabled then 0 else 0.6
	if btn:IsA("TextButton") then
		btn.TextTransparency = if enabled then 0 else 0.5
	end
end

export type Panel = {
	Frame: Frame,
	Body: Frame,
	Close: TextButton,
	SetTitle: (string) -> (),
}

-- A centred window with a title bar and a close button. It scales to fit small screens.
function Kit.panel(parent: Instance, title: string, width: number, height: number, accent: Color3?): Panel
	local frame = Kit.make("Frame", {
		Name = title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = C.Panel,
		Visible = false,
		Parent = parent,
	}, { Kit.corner(16), Kit.stroke(accent or C.Gold, 3) })
	Kit.make("UIGradient", {
		Color = ColorSequence.new(C.PanelLight, C.Panel),
		Rotation = 90,
		Parent = frame,
	})

	local scale = Kit.make("UIScale", { Parent = frame })
	local function fit()
		local camera = Workspace.CurrentCamera
		if camera then
			local vp = camera.ViewportSize
			local fitScale = math.clamp(math.min(vp.X / (width + 30), vp.Y / (height + 60)), 0.45, 1.25)
			scale.Scale = fitScale
			scale:SetAttribute("Target", fitScale)
		end
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local titleLabel = Kit.label(title, {
		Font = Kit.TitleFont,
		TextColor3 = accent or C.Gold,
		Size = UDim2.new(1, -100, 0, 40),
		Position = UDim2.fromOffset(50, 8),
		MaxTextSize = 34,
		Parent = frame,
	})

	local close = Kit.button("X", C.Red, function() end, {
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(1, -46, 0, 10),
		Parent = frame,
	})

	local body = Kit.make("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 56),
		Size = UDim2.new(1, -32, 1, -72),
		Parent = frame,
	})

	return {
		Frame = frame,
		Body = body,
		Close = close,
		SetTitle = function(t: string)
			titleLabel.Text = t
		end,
	}
end

export type BetSelector = { Frame: Frame, Get: () -> number, Set: (number) -> (), SetMax: (number) -> () }

local STEPS = { 1, 2, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }

-- [-]  250  [+]  stepping through common chip sizes between min and max.
function Kit.betSelector(parent: Instance, min: number, max: number, default: number, props: { [string]: any }?): BetSelector
	local steps = {}
	local function buildSteps(newMax: number)
		steps = {}
		for _, s in STEPS do
			if s >= min and s <= newMax then
				table.insert(steps, s)
			end
		end
		if steps[1] ~= min then
			table.insert(steps, 1, min)
		end
	end
	buildSteps(max)
	local index = 1
	for i, s in steps do
		if s <= default then
			index = i
		end
	end

	local frame = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.fromOffset(220, 44),
	}, { Kit.corner(10), Kit.stroke(C.Sapphire, 2) })
	for k, v in props or {} do
		(frame :: any)[k] = v
	end

	local amount = Kit.label("", {
		Size = UDim2.new(1, -100, 1, -8),
		Position = UDim2.fromOffset(50, 4),
		TextColor3 = C.Gold,
		Parent = frame,
	})
	local function render()
		amount.Text = "BET " .. Util.FormatChips(steps[index])
	end
	Kit.button("-", C.Sapphire, function()
		index = math.max(1, index - 1)
		render()
	end, { Size = UDim2.fromOffset(40, 36), Position = UDim2.fromOffset(4, 4), Parent = frame })
	Kit.button("+", C.Sapphire, function()
		index = math.min(#steps, index + 1)
		render()
	end, { Size = UDim2.fromOffset(40, 36), Position = UDim2.new(1, -44, 0, 4), Parent = frame })
	render()

	frame.Parent = parent
	return {
		Frame = frame,
		Get = function()
			return steps[index]
		end,
		Set = function(v: number)
			for i, s in steps do
				if s <= v then
					index = i
				end
			end
			render()
		end,
		-- Change the table limit (e.g. VIP tables), keeping the current bet if it still fits.
		SetMax = function(newMax: number)
			local current = steps[index]
			buildSteps(newMax)
			index = 1
			for i, s in steps do
				if s <= current then
					index = i
				end
			end
			render()
		end,
	}
end

-- Pop an element in from nothing.
-- If the element already has a UIScale (windows use one to fit the screen),
-- it grows back to that size rather than to 1.
function Kit.pop(gui: GuiObject)
	local scale = gui:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Kit.make("UIScale", { Parent = gui })
	end
	local target = scale:GetAttribute("Target") or scale.Scale
	scale:SetAttribute("Target", target)
	scale.Scale = target * 0.2
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
end

return Kit
