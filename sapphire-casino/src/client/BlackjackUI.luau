-- Blackjack window: dealer and player hands, Deal / Hit / Stand / Double.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local BC = Config.Blackjack

local BlackjackUI = {}

local function cardFrame(card, parent: Instance, order: number): Frame
	local hidden = card.Rank == "?"
	local red = card.Suit == "♥" or card.Suit == "♦"
	local frame = Kit.make("Frame", {
		Size = UDim2.fromOffset(62, 88),
		BackgroundColor3 = if hidden then C.Sapphire else C.White,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(8), Kit.stroke(if hidden then C.Gold else Color3.fromRGB(180, 180, 190), 2) })
	Kit.label(if hidden then "💎" else card.Rank .. "\n" .. card.Suit, {
		Size = UDim2.new(1, -8, 1, -8),
		Position = UDim2.fromOffset(4, 4),
		Font = Kit.TitleFont,
		TextColor3 = if red then C.Red else C.Black,
		MaxTextSize = 30,
		Parent = frame,
	})
	return frame
end

function BlackjackUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "♠ BLACKJACK ♥", 600, 516, C.Gold)
	local body = panel.Body
	local busy = false
	local tableModel: Instance? = nil

	local felt = Kit.make("Frame", {
		BackgroundColor3 = C.Felt,
		Size = UDim2.new(1, 0, 0, 290),
		Parent = body,
	}, { Kit.corner(14), Kit.stroke(Color3.fromRGB(90, 50, 25), 4) })

	local function handRow(y: number, title: string)
		local label = Kit.label(title, {
			Size = UDim2.new(1, -20, 0, 22),
			Position = UDim2.fromOffset(10, y),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.Gold,
			MaxTextSize = 20,
			Parent = felt,
		})
		local row = Kit.make("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -20, 0, 92),
			Position = UDim2.fromOffset(10, y + 24),
			Parent = felt,
		}, {
			Kit.make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		return label, row
	end

	local dealerLabel, dealerRow = handRow(8, "DEALER")
	local playerLabel, playerRow = handRow(150, "YOU")

	local result = Kit.label("Place your bet and press DEAL", {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 298),
		MaxTextSize = 24,
		Parent = body,
	})

	local bet = Kit.betSelector(body, BC.MinBet, BC.MaxBet, 5, { Position = UDim2.fromOffset(0, 336) })

	local buttons = {}
	local shown = { dealer = 0, player = 0 }

	local function render(state)
		if not state.ok then
			result.TextColor3 = C.Red
			result.Text = state.message or "Something went wrong"
			return
		end

		-- Re-draw both hands; cards that are new since last time pop in.
		local function draw(row: Frame, cards, key: string)
			for _, child in row:GetChildren() do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			local newCards = 0
			for i, card in cards do
				local f = cardFrame(card, row, i)
				if i > shown[key] then
					Kit.pop(f)
					task.delay(newCards * 0.12, Sounds.Play, "Card")
					newCards += 1
				end
			end
			shown[key] = #cards
		end
		draw(dealerRow, state.dealer, "dealer")
		draw(playerRow, state.player, "player")

		dealerLabel.Text = if #state.dealer > 0 then "DEALER  ·  " .. state.dealerTotal else "DEALER"
		playerLabel.Text = if #state.player > 0
			then string.format("YOU  ·  %d     (bet %s)", state.playerTotal, Util.FormatChips(state.bet))
			else "YOU"

		local playing = state.phase == "Playing"
		Kit.setEnabled(buttons.Deal, not playing)
		Kit.setEnabled(buttons.Hit, playing)
		Kit.setEnabled(buttons.Stand, playing)
		Kit.setEnabled(buttons.Double, state.canDouble)
		bet.Frame.Visible = not playing

		if playing then
			result.TextColor3 = C.White
			result.Text = "Hit, stand or double?"
		elseif state.result then
			local won = state.payout > state.bet
			result.TextColor3 = if won then C.Gold elseif state.payout == state.bet then C.White else Color3.fromRGB(255, 120, 120)
			result.Text = state.result .. (if state.payout > 0 then "  +" .. Util.FormatChips(state.payout) else "")
		else
			result.TextColor3 = C.White
			result.Text = "Place your bet and press DEAL"
		end
	end

	local function act(action: string)
		if busy then
			return
		end
		busy = true
		if action == "Deal" then
			shown.dealer, shown.player = 0, 0
		end
		local state = ctx.Remotes.Blackjack:InvokeServer(action, bet.Get(), tableModel)
		busy = false
		if state then
			render(state)
			-- The hand just ended (not merely re-opened): play the outcome
			if action ~= "View" and state.ok and state.phase == "Idle" and state.result then
				local sound = if state.payout >= state.bet * 2.5
					then "BigWin"
					elseif state.payout > state.bet then "Win"
					elseif state.payout == 0 then "Lose"
					else "Chip"
				task.delay(0.4, Sounds.Play, sound)
			end
		end
	end

	local defs = {
		{ "Deal", "DEAL", C.Sapphire },
		{ "Hit", "HIT", Color3.fromRGB(30, 140, 70) },
		{ "Stand", "STAND", C.Red },
		{ "Double", "DOUBLE", Color3.fromRGB(180, 120, 20) },
	}
	for i, d in defs do
		buttons[d[1]] = Kit.button(d[2], d[3], function()
			task.spawn(act, d[1])
		end, {
			Size = UDim2.new(0.25, -8, 0, 44),
			Position = UDim2.new((i - 1) * 0.25, 4, 0, 386),
			Font = Kit.TitleFont,
			Parent = body,
		})
	end
	Kit.setEnabled(buttons.Hit, false)
	Kit.setEnabled(buttons.Stand, false)
	Kit.setEnabled(buttons.Double, false)

	Kit.label("Dealer stands on 17 · Blackjack pays 3:2 · Double on first two cards", {
		Size = UDim2.new(1, -240, 0, 40),
		Position = UDim2.fromOffset(232, 338),
		TextColor3 = C.SapphireLight,
		MaxTextSize = 14,
		TextWrapped = true,
		Parent = body,
	})

	return {
		Panel = panel,
		Open = function(source: Instance?)
			tableModel = source
			local vip = source ~= nil and source:GetAttribute("VIP") == true
			panel.SetTitle(if vip then "⭐ VIP HIGH LIMIT BLACKJACK ⭐" else "♠ BLACKJACK ♥")
			bet.SetMax(if vip then Config.VIP.BlackjackMaxBet else BC.MaxBet)
			-- Pick up a hand that was left in progress
			task.spawn(act, "View")
		end,
		Busy = function()
			return busy
		end,
	}
end

return BlackjackUI
