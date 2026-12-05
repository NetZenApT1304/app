-- Higher or Lower window: one big card, HIGHER / LOWER buttons showing what
-- each pays, a running pot you can cash out, and the cards you've passed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local Cards = require(script.Parent.Cards)
local Cosmetics = require(script.Parent.Cosmetics)

local C = Kit.Colors
local HC = Config.HiLo

local HiLoUI = {}

function HiLoUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "⬆ HIGHER OR LOWER ⬇", 620, 560, C.Gold)
	local body = panel.Body
	local busy = false
	local state = nil

	local feltStroke = Kit.stroke(Color3.fromRGB(90, 50, 25), 5)
	local felt = Kit.make("Frame", {
		BackgroundColor3 = C.Felt,
		Size = UDim2.new(1, 0, 0, 250),
		Parent = body,
	}, { Kit.corner(14), feltStroke })
	local function paintFelt()
		local look = Cosmetics.Felt()
		felt.BackgroundColor3 = look.Color
		feltStroke.Color = look.Rail
	end
	paintFelt()

	local cardHolder = Kit.make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(120, 168),
		Parent = felt,
	})
	local historyRow = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 194),
		Size = UDim2.new(1, -20, 0, 48),
		Parent = felt,
	}, {
		Kit.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local potLabel = Kit.label("", {
		Size = UDim2.fromOffset(190, 60),
		Position = UDim2.fromOffset(14, 60),
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 26,
		TextWrapped = true,
		Parent = felt,
	})
	local streakLabel = Kit.label("", {
		Size = UDim2.fromOffset(190, 60),
		Position = UDim2.new(1, -204, 0, 60),
		TextColor3 = C.White,
		MaxTextSize = 20,
		TextWrapped = true,
		Parent = felt,
	})

	local result = Kit.label("Set your bet and press START", {
		Size = UDim2.new(1, 0, 0, 28),
		Position = UDim2.fromOffset(0, 258),
		MaxTextSize = 22,
		Parent = body,
	})

	local act -- forward declaration

	local higher = Kit.button("", Color3.fromRGB(30, 140, 70), function()
		task.spawn(act, "Guess", "Higher")
	end, { Size = UDim2.new(0.5, -6, 0, 60), Position = UDim2.fromOffset(0, 294), Font = Kit.TitleFont, Parent = body })
	local lower = Kit.button("", C.Red, function()
		task.spawn(act, "Guess", "Lower")
	end, { Size = UDim2.new(0.5, -6, 0, 60), Position = UDim2.new(0.5, 6, 0, 294), Font = Kit.TitleFont, Parent = body })

	local cashOut = Kit.button("CASH OUT", C.Gold, function()
		task.spawn(act, "CashOut")
	end, {
		Size = UDim2.new(0.65, -6, 0, 50),
		Position = UDim2.fromOffset(0, 364),
		TextColor3 = C.Black,
		Font = Kit.TitleFont,
		Parent = body,
	})
	local skip = Kit.button("SKIP CARD", Color3.fromRGB(70, 75, 110), function()
		task.spawn(act, "Skip")
	end, { Size = UDim2.new(0.35, -6, 0, 50), Position = UDim2.new(0.65, 6, 0, 364), Parent = body })

	local bet = Kit.betSelector(body, HC.MinBet, HC.MaxBet, 1, { Position = UDim2.fromOffset(0, 364) })
	local start = Kit.button("START", C.Sapphire, function()
		task.spawn(act, "Start", bet.Get())
	end, {
		Size = UDim2.new(1, -232, 0, 44),
		Position = UDim2.fromOffset(232, 364),
		Font = Kit.TitleFont,
		Parent = body,
	})

	Kit.label("Ace is low, King is high · Ties count as a right guess · Each guess returns " .. math.floor(HC.Edge * 100) .. "%", {
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.fromOffset(0, 428),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	local function multiplierText(m: number?): string
		return if m then string.format("%.2fx", m) else "—"
	end

	local function render(s, animate: boolean)
		state = s
		for _, child in cardHolder:GetChildren() do
			child:Destroy()
		end
		local big = Cards.make(s.card, cardHolder, 1, Vector2.new(120, 168))
		if animate then
			Kit.pop(big)
		end
		for _, child in historyRow:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for i, c in s.history do
			Cards.make(c, historyRow, i, Vector2.new(34, 48))
		end

		local playing = s.phase == "Playing"
		higher.Visible, lower.Visible, cashOut.Visible, skip.Visible = playing, playing, playing, playing
		bet.Frame.Visible = not playing
		start.Visible = not playing

		local h, l = s.odds.Higher, s.odds.Lower
		higher.Text = string.format("⬆ HIGHER OR SAME  %s", multiplierText(h.Multiplier))
		lower.Text = string.format("⬇ LOWER OR SAME  %s", multiplierText(l.Multiplier))
		Kit.setEnabled(higher, h.Multiplier ~= nil)
		Kit.setEnabled(lower, l.Multiplier ~= nil)
		Kit.setEnabled(cashOut, s.steps > 0)
		cashOut.Text = if s.steps > 0 then "CASH OUT  💎 " .. Util.FormatChips(s.pot) else "MAKE A GUESS FIRST"

		if playing then
			potLabel.Text = "POT\n💎 " .. Util.FormatChips(s.pot)
			streakLabel.Text = string.format("STREAK %d\n%.2fx", s.steps, s.multiplier)
			result.TextColor3 = C.White
			result.Text = "Higher or lower?"
		else
			potLabel.Text = ""
			streakLabel.Text = ""
			if s.result then
				result.TextColor3 = if s.payout > 0 then C.Gold else Color3.fromRGB(255, 140, 140)
				result.Text = s.result
			else
				result.TextColor3 = C.White
				result.Text = "Set your bet and press START"
			end
		end
	end

	act = function(action: string, arg: any)
		if busy then
			return
		end
		busy = true
		local before = state
		local s = ctx.Remotes.HiLo:InvokeServer(action, arg)
		busy = false
		if not s or not s.ok then
			result.TextColor3 = Color3.fromRGB(255, 140, 140)
			result.Text = if s then s.message else "Something went wrong"
			return
		end
		local newCard = action ~= "View" and action ~= "CashOut"
		if newCard then
			Sounds.Play("Card")
		end
		render(s, newCard)
		if action == "Guess" then
			if s.phase == "Playing" or (s.payout > 0) then
				Sounds.Play("Chip", 1 + math.min(s.steps, 10) * 0.05)
			else
				Sounds.Play("Lose")
			end
		elseif action == "CashOut" and s.payout > 0 then
			Sounds.Play(if before and s.payout >= s.bet * 10 then "BigWin" else "Win")
		end
	end

	Cosmetics.OnChanged(function()
		paintFelt()
		if state and not busy then
			render(state, false)
		end
	end)

	return {
		Panel = panel,
		Open = function()
			paintFelt()
			task.spawn(act, "View")
		end,
		Busy = function()
			return busy
		end,
	}
end

return HiLoUI
