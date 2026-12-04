-- Chip counter (top left) and toast messages (top centre).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)

local C = Kit.Colors
local player = Players.LocalPlayer

local HUD = {}
HUD.__index = HUD

export type HUD = typeof(setmetatable({} :: {
	Gui: ScreenGui,
	ChipsLabel: TextLabel,
	BestLabel: TextLabel,
	Toasts: Frame,
	Shown: number,
	Frozen: boolean,
	Version: number,
	ToastCount: number,
}, HUD))

function HUD.new(gui: ScreenGui): HUD
	local self = setmetatable({}, HUD) :: any
	self.Gui = gui
	self.Shown = 0
	self.Frozen = false
	self.Version = 0
	self.ToastCount = 0

	local box = Kit.make("Frame", {
		Name = "Chips",
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.fromOffset(240, 70),
		BackgroundColor3 = C.Panel,
		Parent = gui,
	}, { Kit.corner(14), Kit.stroke(C.Gold, 2) })
	Kit.label("💎", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 6), MaxTextSize = 36, Parent = box })
	self.ChipsLabel = Kit.label("0", {
		Size = UDim2.new(1, -64, 0, 36),
		Position = UDim2.fromOffset(56, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 34,
		Parent = box,
	})
	self.BestLabel = Kit.label("Biggest win: 0", {
		Size = UDim2.new(1, -64, 0, 18),
		Position = UDim2.fromOffset(56, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SapphireLight,
		MaxTextSize = 16,
		Parent = box,
	})

	self.Toasts = Kit.make("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(460, 300),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		Kit.make("UIListLayout", {
			Padding = UDim.new(0, 6),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	player:GetAttributeChangedSignal("Chips"):Connect(function()
		self:Refresh()
	end)
	player:GetAttributeChangedSignal("BiggestWin"):Connect(function()
		self.BestLabel.Text = "Biggest win: " .. Util.FormatChips(player:GetAttribute("BiggestWin") or 0)
	end)
	self:Refresh()
	return self
end

-- Count the display up or down to the real balance.
function HUD.Refresh(self: HUD)
	if self.Frozen then
		return
	end
	local target = player:GetAttribute("Chips") or 0
	local from = self.Shown
	self.Shown = target
	self.Version += 1
	local version = self.Version
	if from == target then
		self.ChipsLabel.Text = Util.FormatChips(target)
		return
	end
	local value = Instance.new("NumberValue")
	value.Value = from
	value.Changed:Connect(function(v)
		if version == self.Version then
			self.ChipsLabel.Text = Util.FormatChips(v)
		end
	end)
	local tween = TweenService:Create(value, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Value = target })
	tween.Completed:Connect(function()
		value:Destroy()
		if version == self.Version then
			self.ChipsLabel.Text = Util.FormatChips(target)
		end
	end)
	tween:Play()
	self.ChipsLabel.TextColor3 = if target > from then Color3.fromRGB(120, 255, 140) else C.Gold
	task.delay(0.8, function()
		self.ChipsLabel.TextColor3 = C.Gold
	end)
end

-- Hold the number still while a game animates, so a win isn't spoiled early.
function HUD.Freeze(self: HUD)
	self.Frozen = true
end

function HUD.Unfreeze(self: HUD)
	self.Frozen = false
	self:Refresh()
end

local TOAST_COLORS = {
	info = C.Sapphire,
	win = Color3.fromRGB(30, 140, 70),
	error = C.Red,
}

function HUD.Toast(self: HUD, text: string, kind: string?)
	self.ToastCount += 1
	local toast = Kit.make("Frame", {
		Size = UDim2.fromOffset(440, 44),
		BackgroundColor3 = TOAST_COLORS[kind or "info"] or C.Sapphire,
		LayoutOrder = self.ToastCount,
		Parent = self.Toasts,
	}, { Kit.corner(10), Kit.stroke(C.Gold, 1.5) })
	Kit.label(text, { Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), MaxTextSize = 20, Parent = toast })
	Kit.pop(toast)
	task.delay(3.5, function()
		for _, d in toast:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
		end
		TweenService:Create(toast, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		task.wait(0.45)
		toast:Destroy()
	end)
end

return HUD
