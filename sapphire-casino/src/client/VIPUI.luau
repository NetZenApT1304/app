-- VIP Lounge window (pass holders only): Diamond slots, high limit blackjack,
-- high stakes poker and the VIP bar's free daily chips.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local VIP = Config.VIP

local VIPUI = {}

function VIPUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "⭐ VIP LOUNGE ⭐", 560, 470, C.Gold)
	local body = panel.Body
	local busy = false

	Kit.label("Velvet ropes, bigger limits, and the drinks are on the house.", {
		Size = UDim2.new(1, 0, 0, 24),
		TextColor3 = C.SapphireLight,
		MaxTextSize = 18,
		Parent = body,
	})

	local entries = {
		{ "💎  DIAMOND SLOTS", "Max bet " .. Util.FormatChips(VIP.SlotsMaxBet), Color3.fromRGB(20, 90, 200), "Slots" },
		{ "♠  HIGH LIMIT BLACKJACK", "Max bet " .. Util.FormatChips(VIP.BlackjackMaxBet), Color3.fromRGB(25, 25, 30), "Blackjack" },
		{ "♣  HIGH STAKES HOLD'EM", "Tables up to " .. Util.FormatChips(Config.Poker.VIPStakes[#Config.Poker.VIPStakes]), Color3.fromRGB(90, 30, 130), "Poker" },
	}
	for i, e in entries do
		local btn = Kit.button("", e[3], function()
			ctx.OpenGame(e[4], "VIP")
		end, {
			Size = UDim2.new(1, 0, 0, 70),
			Position = UDim2.fromOffset(0, 34 + (i - 1) * 80),
			Parent = body,
		})
		Kit.stroke(C.Gold, 2).Parent = btn
		Kit.label(e[1], {
			Size = UDim2.new(1, -20, 0, 32),
			Position = UDim2.fromOffset(10, 4),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.Gold,
			Font = Kit.TitleFont,
			MaxTextSize = 26,
			Parent = btn,
		})
		Kit.label(e[2] .. "  ▶", {
			Size = UDim2.new(1, -20, 0, 20),
			Position = UDim2.fromOffset(10, 36),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.White,
			MaxTextSize = 16,
			Parent = btn,
		})
	end

	local message = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 352),
		MaxTextSize = 18,
		Parent = body,
	})

	Kit.button("🍸  VIP BAR: +" .. Util.FormatChips(VIP.DailyBonus) .. " FREE CHIPS", Color3.fromRGB(150, 100, 20), function()
		if busy then
			return
		end
		busy = true
		local ok, text = ctx.Remotes.ClaimBonus:InvokeServer("VIPDaily")
		busy = false
		message.TextColor3 = if ok then C.Gold else Color3.fromRGB(255, 140, 140)
		message.Text = text or ""
		Sounds.Play(if ok then "Coins" else "Lose")
		if ok then
			ctx.HUD:Toast(text, "win")
		end
	end, {
		Size = UDim2.new(1, 0, 0, 52),
		Position = UDim2.fromOffset(0, 290),
		Font = Kit.TitleFont,
		Parent = body,
	})

	return {
		Panel = panel,
		Open = function()
			message.Text = ""
		end,
		Busy = function()
			return busy
		end,
	}
end

return VIPUI
