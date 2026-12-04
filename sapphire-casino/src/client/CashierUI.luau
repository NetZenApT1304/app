-- Cashier window: free daily chips and a small refill for players who go broke.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors

local CashierUI = {}

function CashierUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "CASHIER", 420, 330, C.Gold)
	local body = panel.Body
	local busy = false

	Kit.label("Chips are free and just for fun. They can't be bought or cashed out.", {
		Size = UDim2.new(1, 0, 0, 44),
		TextWrapped = true,
		TextColor3 = C.SapphireLight,
		MaxTextSize = 18,
		Parent = body,
	})

	local message = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.fromOffset(0, 196),
		TextWrapped = true,
		MaxTextSize = 18,
		Parent = body,
	})

	local function claim(kind: string)
		if busy then
			return
		end
		busy = true
		local ok, text = ctx.Remotes.ClaimBonus:InvokeServer(kind)
		busy = false
		message.TextColor3 = if ok then C.Gold else Color3.fromRGB(255, 140, 140)
		message.Text = text or ""
		if ok then
			Sounds.Play("Coins")
			ctx.HUD:Toast(text, "win")
		end
	end

	Kit.button("🎁 DAILY BONUS  +" .. Util.FormatChips(Config.DailyBonus), C.Sapphire, function()
		task.spawn(claim, "Daily")
	end, { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 56), Font = Kit.TitleFont, Parent = body })

	Kit.button("💸 OUT OF CHIPS?  +" .. Config.BrokeRefillAmount, Color3.fromRGB(90, 90, 120), function()
		task.spawn(claim, "Refill")
	end, { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 126), Font = Kit.TitleFont, Parent = body })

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

return CashierUI
