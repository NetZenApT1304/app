-- Texas Hold'em window: you against three house players.
-- The server decides everything; this window draws the table and plays back
-- each step (bot actions, cards being dealt) with a short pause between them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local Cards = require(script.Parent.Cards)
local Cosmetics = require(script.Parent.Cosmetics)

local C = Kit.Colors
local PC = Config.Poker
local player = Players.LocalPlayer

local YOU = 1
local SMALL_CARD = Vector2.new(40, 56)
local BIG_CARD = Vector2.new(54, 76)

local PokerUI = {}

function PokerUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "♣ TEXAS HOLD'EM ♦", 880, 590, C.SapphireLight)
	local body = panel.Body
	local busy = false
	local state = nil
	local stakes = table.clone(PC.Stakes)
	local stakeIndex = 1

	-- The table ---------------------------------------------------------------

	local area = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 390),
		Parent = body,
	})
	local railStroke = Kit.stroke(Color3.fromRGB(90, 50, 25), 10)
	local felt = Kit.make("Frame", {
		BackgroundColor3 = C.Felt,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -60, 1, -40),
		Parent = area,
	}, { Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), railStroke })
	Kit.label("SAPPHIRE NIGHTS", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(300, 30),
		TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 0.8,
		Font = Kit.TitleFont,
		MaxTextSize = 26,
		Parent = felt,
	})
	local function paintFelt()
		local look = Cosmetics.Felt()
		felt.BackgroundColor3 = look.Color
		railStroke.Color = look.Rail
	end
	paintFelt()

	local boardRow = Kit.make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(5 * BIG_CARD.X + 4 * 6, BIG_CARD.Y),
		Parent = area,
	}, {
		Kit.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local potLabel = Kit.label("", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.46, BIG_CARD.Y / 2 + 4),
		Size = UDim2.fromOffset(240, 24),
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 22,
		Parent = area,
	})

	-- Seats: you at the bottom, the house players left, top and right.
	local SEAT_LAYOUT = {
		{ Anchor = Vector2.new(0.5, 1), Pos = UDim2.new(0.5, 0, 1, 0), BetPos = UDim2.new(1, 8, 0.5, -11) },
		{ Anchor = Vector2.new(0, 0.5), Pos = UDim2.new(0, 0, 0.5, 0), BetPos = UDim2.new(1, 8, 0.5, -11) },
		{ Anchor = Vector2.new(0.5, 0), Pos = UDim2.new(0.5, 0, 0, 0), BetPos = UDim2.new(0.5, 0, 1, 2) },
		{ Anchor = Vector2.new(1, 0.5), Pos = UDim2.new(1, 0, 0.5, 0), BetPos = UDim2.new(0, -8, 0.5, -11) },
	}

	local seats = {}
	for i, layout in SEAT_LAYOUT do
		local mine = i == YOU
		local cardSize = if mine then BIG_CARD else SMALL_CARD
		local highlight = Kit.stroke(C.Gold, 3)
		highlight.Enabled = false
		local frame = Kit.make("Frame", {
			AnchorPoint = layout.Anchor,
			Position = layout.Pos,
			Size = UDim2.fromOffset(if mine then 250 else 170, if mine then 126 else 110),
			BackgroundColor3 = C.Panel,
			BackgroundTransparency = 0.15,
			Parent = area,
		}, { Kit.corner(12), highlight })
		local avatar = Kit.make("ImageLabel", {
			BackgroundColor3 = C.SapphireDark,
			Size = UDim2.fromOffset(36, 36),
			Position = UDim2.fromOffset(6, 6),
			Image = "",
			Parent = frame,
		}, { Kit.corner(18), Kit.stroke(C.SapphireLight, 1.5) })
		local emoji = Kit.label("", { Size = UDim2.fromScale(1, 1), MaxTextSize = 24, Parent = avatar })
		local name = Kit.label("", {
			Size = UDim2.new(1, -54, 0, 18),
			Position = UDim2.fromOffset(48, 6),
			TextXAlignment = Enum.TextXAlignment.Left,
			RichText = true,
			MaxTextSize = 16,
			Parent = frame,
		})
		local action = Kit.label("", {
			Size = UDim2.new(1, -54, 0, 16),
			Position = UDim2.fromOffset(48, 25),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.SapphireLight,
			MaxTextSize = 14,
			Parent = frame,
		})
		local cardRow = Kit.make("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.fromOffset(cardSize.X * 2 + 6, cardSize.Y),
			Parent = frame,
		}, {
			Kit.make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		local bet = Kit.label("", {
			AnchorPoint = Vector2.new(if i == 1 or i == 2 then 0 elseif i == 4 then 1 else 0.5, 0),
			Position = layout.BetPos,
			Size = UDim2.fromOffset(90, 22),
			TextColor3 = C.Gold,
			MaxTextSize = 16,
			Parent = frame,
		})
		local dealer = Kit.label("D", {
			BackgroundColor3 = C.White,
			BackgroundTransparency = 0,
			TextColor3 = C.Black,
			Size = UDim2.fromOffset(22, 22),
			Position = UDim2.new(1, -26, 0, 4),
			Font = Kit.TitleFont,
			MaxTextSize = 16,
			Visible = false,
			Parent = frame,
		})
		Kit.corner(11).Parent = dealer
		seats[i] = {
			Frame = frame,
			Avatar = avatar,
			Emoji = emoji,
			Name = name,
			Action = action,
			CardRow = cardRow,
			CardSize = cardSize,
			Bet = bet,
			Dealer = dealer,
			Highlight = highlight,
		}
	end

	-- Your own headshot instead of an emoji
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			seats[YOU].Avatar.Image = image
		end
	end)

	-- Controls under the table --------------------------------------------------

	local handLabel = Kit.label("", {
		Size = UDim2.new(0.4, 0, 0, 28),
		Position = UDim2.fromOffset(0, 396),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SapphireLight,
		MaxTextSize = 20,
		Parent = body,
	})
	local banner = Kit.label("Pick a table and press DEAL", {
		Size = UDim2.new(0.6, 0, 0, 28),
		Position = UDim2.new(0.4, 0, 0, 396),
		TextXAlignment = Enum.TextXAlignment.Right,
		MaxTextSize = 22,
		Parent = body,
	})

	-- While a hand is on: FOLD / CHECK-CALL / BET-RAISE
	local actionRow = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 432),
		Visible = false,
		Parent = body,
	})
	-- Between hands: pick a stake and DEAL
	local dealRow = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 432),
		Parent = body,
	})

	local act -- forward declaration
	local buttons = {}
	local BUTTON_DEFS = {
		{ "Fold", "FOLD", C.Red },
		{ "Passive", "CHECK", Color3.fromRGB(30, 140, 70) },
		{ "Aggressive", "BET", Color3.fromRGB(180, 120, 20) },
	}
	for i, def in BUTTON_DEFS do
		buttons[def[1]] = Kit.button(def[2], def[3], function()
			local name = def[1]
			if name == "Fold" then
				task.spawn(act, "Fold")
			elseif name == "Passive" then
				task.spawn(act, if state and state.options and state.options.Call then "Call" else "Check")
			else
				task.spawn(act, if state and state.options and state.options.Raise then "Raise" else "Bet")
			end
		end, {
			Size = UDim2.new(1 / 3, -8, 1, 0),
			Position = UDim2.new((i - 1) / 3, 4, 0, 0),
			Font = Kit.TitleFont,
			Parent = actionRow,
		})
	end

	local stakeBox = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.new(0, 280, 1, 0),
		Parent = dealRow,
	}, { Kit.corner(10), Kit.stroke(C.Sapphire, 2) })
	local stakeLabel = Kit.label("", {
		Size = UDim2.new(1, -100, 0, 26),
		Position = UDim2.fromOffset(50, 4),
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 22,
		Parent = stakeBox,
	})
	local needLabel = Kit.label("", {
		Size = UDim2.new(1, -100, 0, 14),
		Position = UDim2.fromOffset(50, 31),
		TextColor3 = C.SapphireLight,
		MaxTextSize = 13,
		Parent = stakeBox,
	})
	local function renderStake()
		stakeIndex = math.clamp(stakeIndex, 1, #stakes)
		local stake = stakes[stakeIndex]
		local vip = table.find(PC.VIPStakes, stake) ~= nil
		stakeLabel.Text = (if vip then "⭐ " else "") .. "TABLE 💎" .. Util.FormatChips(stake)
		local need = stake * PC.BankrollMultiple
		local chips = player:GetAttribute("Chips") or 0
		needLabel.Text = "Needs " .. Util.FormatChips(need) .. " chips to sit"
		needLabel.TextColor3 = if chips >= need then C.SapphireLight else Color3.fromRGB(255, 140, 140)
	end
	Kit.button("‹", C.Sapphire, function()
		stakeIndex -= 1
		renderStake()
	end, { Size = UDim2.fromOffset(40, 42), Position = UDim2.fromOffset(4, 4), Parent = stakeBox })
	Kit.button("›", C.Sapphire, function()
		stakeIndex += 1
		renderStake()
	end, { Size = UDim2.fromOffset(40, 42), Position = UDim2.new(1, -44, 0, 4), Parent = stakeBox })
	local dealButton = Kit.button("DEAL", C.Sapphire, function()
		task.spawn(act, "Deal")
	end, {
		Size = UDim2.new(1, -292, 1, 0),
		Position = UDim2.fromOffset(292, 0),
		Font = Kit.TitleFont,
		Parent = dealRow,
	})

	Kit.label("Fixed-limit · Everyone antes the stake · Bets are 1x the stake, 2x on the turn and river · Max 3 raises a round", {
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 492),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	-- Drawing ---------------------------------------------------------------------

	local function clearCards(row: Frame)
		for _, child in row:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	local function drawBoard(board, count: number)
		clearCards(boardRow)
		for i = 1, 5 do
			local card = board[i]
			if card and i <= count then
				Cards.make(card, boardRow, i, BIG_CARD)
			else
				-- Empty slot outline
				Kit.make("Frame", {
					Size = UDim2.fromOffset(BIG_CARD.X, BIG_CARD.Y),
					BackgroundTransparency = 0.85,
					BackgroundColor3 = Color3.new(1, 1, 1),
					LayoutOrder = i,
					Parent = boardRow,
				}, { Kit.corner(7) })
			end
		end
	end

	local function drawSeatCards(i: number, cards, folded: boolean)
		local seat = seats[i]
		clearCards(seat.CardRow)
		for k, card in cards do
			local f = Cards.make(card, seat.CardRow, k, seat.CardSize)
			if folded then
				f.BackgroundTransparency = 0.6
			end
		end
	end

	local function setBet(i: number, amount: number)
		seats[i].Bet.Text = if amount > 0 then "💎 " .. Util.FormatChips(amount) else ""
	end

	local function setFolded(i: number, folded: boolean)
		seats[i].Frame.BackgroundTransparency = if folded then 0.6 else 0.15
		seats[i].Name.TextTransparency = if folded then 0.5 else 0
	end

	local function seatName(i: number, info): string
		if i == YOU then
			local title = Cosmetics.Title()
			local me = "You"
			return if title then string.format('%s <font color="#%s">%s</font>', me, title.Color:ToHex(), title.Text) else me
		end
		return info.Name
	end

	-- Draw a full table state.
	local function render(s)
		state = s
		for i, info in s.seats do
			local seat = seats[i]
			seat.Name.Text = seatName(i, info)
			seat.Emoji.Text = if i == YOU and seat.Avatar.Image ~= "" then "" else info.Avatar
			seat.Action.Text = info.LastAction
			seat.Highlight.Enabled = s.phase == "Playing" and s.toAct == i
			seat.Dealer.Visible = s.handId > 0 and s.dealer == i
			setBet(i, info.Bet)
			setFolded(i, info.Folded)
			drawSeatCards(i, info.Cards, info.Folded)
		end
		drawBoard(s.board, #s.board)
		potLabel.Text = if s.pot > 0 then "POT 💎 " .. Util.FormatChips(s.pot) else ""
		handLabel.Text = if s.handName then "Your hand: " .. s.handName else ""

		stakes = s.stakes or stakes
		renderStake()

		local myTurn = s.options ~= nil
		local playing = s.phase == "Playing"
		actionRow.Visible = playing
		dealRow.Visible = not playing
		if myTurn then
			local o = s.options
			buttons.Passive.Text = if o.Call then "CALL " .. Util.FormatChips(o.Call) else "CHECK"
			if o.Raise then
				buttons.Aggressive.Text = "RAISE TO " .. Util.FormatChips(o.Raise)
			elseif o.Bet then
				buttons.Aggressive.Text = "BET " .. Util.FormatChips(o.Bet)
			else
				buttons.Aggressive.Text = "RAISE"
			end
			Kit.setEnabled(buttons.Fold, true)
			Kit.setEnabled(buttons.Passive, true)
			Kit.setEnabled(buttons.Aggressive, o.Raise ~= nil or o.Bet ~= nil)
		else
			for _, b in buttons do
				Kit.setEnabled(b, false)
			end
		end
		Kit.setEnabled(dealButton, not playing)

		if playing then
			banner.TextColor3 = C.White
			banner.Text = if myTurn then "Your move" else "Waiting..."
		elseif s.result then
			local won = s.payout > s.invested
			banner.TextColor3 = if won then C.Gold elseif s.payout > 0 then C.White else Color3.fromRGB(255, 140, 140)
			banner.Text = s.result
		else
			banner.TextColor3 = C.White
			banner.Text = "Pick a table and press DEAL"
		end
	end

	-- Play back the server's events one by one, then draw the final state.
	local function replay(s, newHand: boolean)
		if newHand then
			-- Fresh hand: clear the felt, deal the hole cards
			for i, info in s.seats do
				seats[i].Action.Text = ""
				seats[i].Highlight.Enabled = false
				seats[i].Dealer.Visible = s.dealer == i
				setBet(i, 0)
				setFolded(i, false)
				local cards = if i == YOU then info.Cards else { { Rank = "?" }, { Rank = "?" } }
				drawSeatCards(i, cards, false)
			end
			for _, b in buttons do
				Kit.setEnabled(b, false)
			end
			actionRow.Visible = true
			dealRow.Visible = false
			drawBoard(s.board, 0)
			handLabel.Text = ""
			banner.TextColor3 = C.White
			banner.Text = "Dealing..."
			for k = 0, 3 do
				task.delay(k * 0.1, Sounds.Play, "Card")
			end
			task.wait(0.5)
		end

		local shownBoard = -1
		for _, ev in s.events do
			if ev.Seat == 0 and ev == s.events[#s.events] and s.phase == "Idle" then
				break -- the final result is shown by render()
			end
			potLabel.Text = if ev.Pot > 0 then "POT 💎 " .. Util.FormatChips(ev.Pot) else ""
			for i in seats do
				setBet(i, ev.Bets[i] or 0)
				if ev.Folded[i] then
					setFolded(i, true)
					if i ~= YOU then
						clearCards(seats[i].CardRow)
					end
				end
			end
			if ev.BoardCount ~= shownBoard then
				if shownBoard >= 0 and ev.BoardCount > shownBoard then
					for k = 0, ev.BoardCount - shownBoard - 1 do
						task.delay(k * 0.12, Sounds.Play, "Card")
					end
				end
				shownBoard = ev.BoardCount
				drawBoard(s.board, ev.BoardCount)
				-- New street: last street's action text is stale
				if ev.Seat == 0 then
					for i in seats do
						seats[i].Action.Text = ""
					end
				end
			end
			if ev.Seat > 0 then
				local seat = seats[ev.Seat]
				for i in seats do
					seats[i].Highlight.Enabled = i == ev.Seat
				end
				seat.Action.Text = ev.Text
				Kit.pop(seat.Action)
				if ev.Text:sub(1, 4) == "Fold" then
					Sounds.Play("Lose", 1.3)
				elseif ev.Text:sub(1, 5) == "Check" then
					Sounds.Play("Click")
				else
					Sounds.Play("Chip")
				end
				task.wait(if ev.Seat == YOU then 0.3 else PC.BotThinkTime)
			else
				banner.TextColor3 = C.White
				banner.Text = ev.Text
				task.wait(0.6)
			end
		end
		render(s)
	end

	local function outcomeSound(s)
		if s.phase ~= "Idle" or not s.result or s.result == "You folded." then
			return
		end
		local sound = if s.payout >= s.invested * 4
			then "BigWin"
			elseif s.payout > s.invested then "Win"
			elseif s.payout > 0 then "Chip"
			else "Lose"
		Sounds.Play(sound)
	end

	act = function(action: string)
		if busy then
			return
		end
		busy = true
		local arg = if action == "Deal" then stakes[stakeIndex] else nil
		if action ~= "View" then
			ctx.HUD:Freeze() -- don't spoil the result on the chip counter
		end
		local s = ctx.Remotes.Poker:InvokeServer(action, arg)
		if not s or not s.ok then
			ctx.HUD:Unfreeze()
			busy = false
			banner.TextColor3 = Color3.fromRGB(255, 140, 140)
			banner.Text = if s then s.message else "Something went wrong"
			Sounds.Play("Lose")
			return
		end
		if action == "View" then
			render(s)
		else
			replay(s, action == "Deal")
			outcomeSound(s)
			ctx.HUD:Unfreeze()
		end
		busy = false
	end

	Cosmetics.OnChanged(function()
		paintFelt()
		if state and not busy then
			render(state)
		end
	end)
	player:GetAttributeChangedSignal("Chips"):Connect(function()
		if not busy then
			renderStake()
		end
	end)

	drawBoard({}, 0)
	renderStake()

	return {
		Panel = panel,
		Open = function(source: string?)
			paintFelt()
			panel.SetTitle(if source == "VIP" then "⭐ HIGH STAKES HOLD'EM ⭐" else "♣ TEXAS HOLD'EM ♦")
			task.spawn(function()
				act("View")
				if state and state.phase == "Idle" then
					-- VIP opens on the first high-stakes table; otherwise on the
					-- biggest regular table you can afford.
					local chips = player:GetAttribute("Chips") or 0
					stakeIndex = 1
					for i, stake in stakes do
						local vip = table.find(PC.VIPStakes, stake) ~= nil
						if source == "VIP" and vip then
							stakeIndex = i
							break
						elseif source ~= "VIP" and not vip and stake * PC.BankrollMultiple <= chips then
							stakeIndex = i
						end
					end
					renderStake()
				end
			end)
		end,
		Busy = function()
			return busy
		end,
	}
end

return PokerUI
