-- Slot machine window: spinning reels, bet selector, paytable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local SC = Config.Slots

local SlotsUI = {}

function SlotsUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "💎 SAPPHIRE 7s 💎", 520, 470, C.SapphireLight)
	local body = panel.Body
	local machine: string? = nil -- "VIP" for the Diamond VIP slots
	local spinning = false

	local icons = {}
	for _, s in SC.Symbols do
		table.insert(icons, s.Icon)
	end

	-- Reels
	local reelBox = Kit.make("Frame", {
		BackgroundColor3 = C.Black,
		Size = UDim2.new(1, 0, 0, 150),
		Parent = body,
	}, { Kit.corner(12), Kit.stroke(C.Gold, 3) })
	local reels: { TextLabel } = {}
	for i = 1, 3 do
		local reel = Kit.label("7", {
			BackgroundTransparency = 0,
			BackgroundColor3 = C.White,
			TextColor3 = C.Red,
			Font = Kit.TitleFont,
			Size = UDim2.new(1 / 3, -16, 1, -20),
			Position = UDim2.new((i - 1) / 3, 8, 0, 10),
			MaxTextSize = 90,
			Parent = reelBox,
		})
		Kit.corner(10).Parent = reel
		reels[i] = reel
	end

	local result = Kit.label("Pick your bet and spin!", {
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.fromOffset(0, 160),
		TextColor3 = C.White,
		MaxTextSize = 26,
		Parent = body,
	})

	local bet = Kit.betSelector(body, SC.MinBet, SC.MaxBet, 5, {
		Position = UDim2.fromOffset(0, 204),
	})

	local spinButton: TextButton

	local function finish(res)
		spinning = false
		Kit.setEnabled(spinButton, true)
		ctx.HUD:Unfreeze()
		if res and res.ok then
			if res.payout > 0 then
				result.TextColor3 = C.Gold
				result.Text = string.format("%s  WIN %s!", res.label or "", Util.FormatChips(res.payout))
				Sounds.Play(if res.payout >= res.bet * 20 then "BigWin" else "Win")
				if res.jackpot then
					ctx.HUD:Toast("💎💎💎 SAPPHIRE JACKPOT! +" .. Util.FormatChips(res.payout), "win")
				end
			else
				result.TextColor3 = C.White
				result.Text = "No win. Spin again!"
				Sounds.Play("Lose")
			end
		end
	end

	local function spin()
		if spinning then
			return
		end
		spinning = true
		Kit.setEnabled(spinButton, false)
		result.Text = "Spinning..."
		result.TextColor3 = C.SapphireLight
		ctx.HUD:Freeze()

		local res = nil
		local gotResult = false
		task.spawn(function()
			res = ctx.Remotes.SlotsSpin:InvokeServer(bet.Get(), machine)
			gotResult = true
		end)

		-- Spin all reels, then stop them one at a time once the server has answered.
		local start = os.clock()
		local stopAt = { 0.8, 1.15, 1.5 }
		local stopped = { false, false, false }
		local lastTick = 0
		while not (stopped[1] and stopped[2] and stopped[3]) do
			local t = os.clock() - start
			for i = 1, 3 do
				if not stopped[i] then
					if gotResult and t >= stopAt[i] then
						stopped[i] = true
						if res and res.ok then
							reels[i].Text = res.icons[i]
							Kit.pop(reels[i])
							Sounds.Play("ReelStop")
						end
					else
						reels[i].Text = icons[math.random(1, #icons)]
					end
				end
			end
			if gotResult and not (res and res.ok) then
				break
			end
			if t - lastTick > 0.12 then
				lastTick = t
				Sounds.Play("ReelTick")
			end
			task.wait(0.06)
		end

		if not (res and res.ok) then
			result.TextColor3 = C.Red
			result.Text = if res then res.message else "Something went wrong"
		end
		finish(res)
	end

	spinButton = Kit.button("SPIN", C.Red, function()
		task.spawn(spin)
	end, {
		Size = UDim2.fromOffset(200, 44),
		Position = UDim2.new(1, -200, 0, 204),
		Font = Kit.TitleFont,
		Parent = body,
	})

	-- Paytable
	local pay = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.new(1, 0, 0, 130),
		Position = UDim2.fromOffset(0, 262),
		Parent = body,
	}, {
		Kit.corner(10),
		Kit.padding(8),
		Kit.make("UIGridLayout", {
			CellSize = UDim2.new(0.5, -4, 0, 18),
			CellPadding = UDim2.fromOffset(8, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i = #SC.Symbols, 1, -1 do
		local s = SC.Symbols[i]
		local text = string.format("%s %s %s  pays %dx", s.Icon, s.Icon, s.Icon, s.Three)
		Kit.label(text, { LayoutOrder = #SC.Symbols - i, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, Parent = pay })
		if s.Pair then
			Kit.label(string.format("Any two %s  pays %dx", s.Icon, s.Pair), {
				LayoutOrder = 100 + #SC.Symbols - i,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.SapphireLight,
				MaxTextSize = 16,
				Parent = pay,
			})
		end
	end

	return {
		Panel = panel,
		Open = function(source: string?)
			machine = if source == "VIP" then "VIP" else nil
			local vip = machine == "VIP"
			panel.SetTitle(if vip then "💎 DIAMOND VIP SLOTS 💎" else "💎 SAPPHIRE 7s 💎")
			bet.SetMax(if vip then Config.VIP.SlotsMaxBet else SC.MaxBet)
		end,
		Busy = function()
			return spinning
		end,
	}
end

return SlotsUI
