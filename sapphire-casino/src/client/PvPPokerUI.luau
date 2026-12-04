-- Hold'em against real players. The server pushes the table state whenever
-- anything changes; this window draws it with you always at the bottom.
-- Closing the window leaves the table (folding if you're in a hand).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local Cards = require(script.Parent.Cards)
local Cosmetics = require(script.Parent.Cosmetics)
local InviteList = require(script.Parent.InviteList)

local C = Kit.Colors
local player = Players.LocalPlayer

local SMALL_CARD = Vector2.new(40, 56)
local BIG_CARD = Vector2.new(54, 76)

local PvPPokerUI = {}

function PvPPokerUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "👥 HOLD'EM VS PLAYERS", 880, 590, C.SapphireLight)
	local body = panel.Body
	local view = nil
	local deadline = 0
	local sending = false

	local area = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 390), Parent = body })
	local railStroke = Kit.stroke(Color3.fromRGB(90, 50, 25), 10)
	local felt = Kit.make("Frame", {
		BackgroundColor3 = C.Felt,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -60, 1, -40),
		Parent = area,
	}, { Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), railStroke })
	local tableLabel = Kit.label("", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(320, 26),
		TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 0.7,
		Font = Kit.TitleFont,
		MaxTextSize = 22,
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
		Size = UDim2.fromOffset(5 * BIG_CARD.X + 24, BIG_CARD.Y),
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

	-- Screen positions: 1 = you (bottom), then clockwise left, top, right.
	local LAYOUT = {
		{ Anchor = Vector2.new(0.5, 1), Pos = UDim2.new(0.5, 0, 1, 0), BetAnchor = 0, BetPos = UDim2.new(1, 8, 0.5, -11) },
		{ Anchor = Vector2.new(0, 0.5), Pos = UDim2.new(0, 0, 0.5, 0), BetAnchor = 0, BetPos = UDim2.new(1, 8, 0.5, -11) },
		{ Anchor = Vector2.new(0.5, 0), Pos = UDim2.new(0.5, 0, 0, 0), BetAnchor = 0.5, BetPos = UDim2.new(0.5, 0, 1, 2) },
		{ Anchor = Vector2.new(1, 0.5), Pos = UDim2.new(1, 0, 0.5, 0), BetAnchor = 1, BetPos = UDim2.new(0, -8, 0.5, -11) },
	}
	local spots = {}
	for k, layout in LAYOUT do
		local mine = k == 1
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
			Parent = frame,
		}, { Kit.corner(18), Kit.stroke(C.SapphireLight, 1.5) })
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
		local size = if mine then BIG_CARD else SMALL_CARD
		local cardRow = Kit.make("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.fromOffset(size.X * 2 + 6, size.Y),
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
			AnchorPoint = Vector2.new(layout.BetAnchor, 0),
			Position = layout.BetPos,
			Size = UDim2.fromOffset(90, 22),
			TextColor3 = C.Gold,
			MaxTextSize = 16,
			Parent = frame,
		})
		local timer = Kit.label("", {
			Size = UDim2.fromOffset(46, 20),
			Position = UDim2.new(1, -50, 0, 4),
			TextColor3 = C.Gold,
			MaxTextSize = 16,
			Parent = frame,
		})
		local dealer = Kit.label("D", {
			BackgroundColor3 = C.White,
			BackgroundTransparency = 0,
			TextColor3 = C.Black,
			Size = UDim2.fromOffset(22, 22),
			Position = UDim2.fromOffset(20, 30),
			Font = Kit.TitleFont,
			MaxTextSize = 16,
			Visible = false,
			Parent = frame,
		})
		Kit.corner(11).Parent = dealer
		spots[k] = {
			Frame = frame,
			Avatar = avatar,
			Name = name,
			Action = action,
			CardRow = cardRow,
			CardSize = size,
			Bet = bet,
			Timer = timer,
			Dealer = dealer,
			Highlight = highlight,
			UserId = 0,
		}
	end

	local handLabel = Kit.label("", {
		Size = UDim2.new(0.4, 0, 0, 28),
		Position = UDim2.fromOffset(0, 396),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SapphireLight,
		MaxTextSize = 20,
		Parent = body,
	})
	local banner = Kit.label("", {
		Size = UDim2.new(0.6, 0, 0, 28),
		Position = UDim2.new(0.4, 0, 0, 396),
		TextXAlignment = Enum.TextXAlignment.Right,
		MaxTextSize = 22,
		Parent = body,
	})

	local controls = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -150, 0, 50),
		Position = UDim2.fromOffset(0, 432),
		Parent = body,
	})
	local function send(action: string)
		if sending then
			return
		end
		sending = true
		local res = ctx.Remotes.PvP:InvokeServer("Act", action)
		sending = false
		if not res or not res.ok then
			Sounds.Play("Lose")
			ctx.HUD:Toast(if res then res.message else "Something went wrong", "error")
		end
	end
	local buttons = {}
	for i, def in { { "Fold", "FOLD", C.Red }, { "Passive", "CHECK", Color3.fromRGB(30, 140, 70) }, { "Aggressive", "BET", Color3.fromRGB(180, 120, 20) } } do
		buttons[def[1]] = Kit.button(def[2], def[3], function()
			local o = view and view.Options
			if not o then
				return
			end
			if def[1] == "Fold" then
				task.spawn(send, "Fold")
			elseif def[1] == "Passive" then
				task.spawn(send, if o.Call then "Call" else "Check")
			else
				task.spawn(send, if o.Raise then "Raise" else "Bet")
			end
		end, {
			Size = UDim2.new(1 / 3, -8, 1, 0),
			Position = UDim2.new((i - 1) / 3, 4, 0, 0),
			Font = Kit.TitleFont,
			Parent = controls,
		})
	end

	-- Invite more players from inside the table
	local invites = InviteList.new(ctx, body, function()
		return "Poker", view and view.Stake or 1
	end, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(420, 300),
		Visible = false,
		ZIndex = 5,
	})
	local inviteButton = Kit.button("➕ INVITE", C.Sapphire, function()
		invites.Frame.Visible = not invites.Frame.Visible
		if invites.Frame.Visible then
			invites.Refresh()
		end
	end, {
		Size = UDim2.fromOffset(140, 50),
		Position = UDim2.new(1, -140, 0, 432),
		Font = Kit.TitleFont,
		Parent = body,
	})

	Kit.label("Real players · Fixed-limit · Antes = stake · " .. Config.PvP.Poker.TurnTime .. "s per turn, then auto check/fold · Close the window to leave", {
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 492),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	local function clear(row: Instance)
		for _, child in row:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	-- Which screen spot shows seat `i`: you're always spot 1.
	local function spotFor(v, i: number): number
		local mine = if v.MySeat > 0 then v.MySeat else 1
		return (i - mine) % v.MaxSeats + 1
	end

	local function nameText(info): string
		local title = Cosmetics.Title(info.Title or false)
		local who = if info.UserId == player.UserId then "You" else info.Name
		return if title then string.format('%s <font color="#%s">%s</font>', who, title.Color:ToHex(), title.Text) else who
	end

	local function playSounds(prev, v)
		if not prev or prev.RoomId ~= v.RoomId then
			return
		end
		if v.HandId ~= prev.HandId and v.Phase == "Playing" then
			for k = 0, 3 do
				task.delay(k * 0.1, Sounds.Play, "Card")
			end
			return
		end
		if #v.Board > #prev.Board then
			for k = 0, #v.Board - #prev.Board - 1 do
				task.delay(k * 0.12, Sounds.Play, "Card")
			end
		end
		for i, info in v.Seats do
			local before = prev.Seats[i]
			if not info.Empty and before and not before.Empty and info.LastAction ~= before.LastAction and info.LastAction ~= "" then
				local a = info.LastAction
				if a:sub(1, 4) == "Fold" then
					Sounds.Play("Lose", 1.3)
				elseif a:sub(1, 5) == "Check" then
					Sounds.Play("Click")
				elseif a:sub(1, 4) == "Call" or a:sub(1, 3) == "Bet" or a:sub(1, 5) == "Raise" then
					Sounds.Play("Chip")
				end
			end
		end
		if v.Phase == "Results" and prev.Phase ~= "Results" then
			local me = v.Seats[v.MySeat]
			if me and not me.Empty and me.InHand then
				Sounds.Play(if me.Won > me.Total then "Win" elseif me.Won > 0 then "Chip" else "Lose")
			end
		end
		if v.Options and not prev.Options then
			Sounds.Play("Coins", 1.4) -- your turn
		end
	end

	local function render(v)
		playSounds(view, v)
		view = v
		deadline = os.clock() + (v.TimeLeft or 0)
		tableLabel.Text = string.format("STAKE 💎%s%s", Util.FormatChips(v.Stake), if v.Private then "  ·  PRIVATE" else "")

		for k = 1, 4 do
			spots[k].Frame.Visible = false
		end
		for i, info in v.Seats do
			local k = spotFor(v, i)
			local spot = spots[k]
			if spot and not info.Empty then
				spot.Frame.Visible = true
				spot.Name.Text = nameText(info)
				spot.Action.Text = info.LastAction
				spot.Highlight.Enabled = v.Phase == "Playing" and v.ToAct == i
				spot.Dealer.Visible = v.HandId > 0 and v.Dealer == i and info.InHand
				spot.Bet.Text = if info.Bet > 0 then "💎 " .. Util.FormatChips(info.Bet) else ""
				local out = info.Folded or not info.InHand
				spot.Frame.BackgroundTransparency = if out then 0.6 else 0.15
				clear(spot.CardRow)
				for c, card in info.Cards do
					Cards.make(card, spot.CardRow, c, spot.CardSize)
				end
				if spot.UserId ~= info.UserId then
					spot.UserId = info.UserId
					spot.Avatar.Image = ""
					task.spawn(function()
						local ok, image = pcall(function()
							return Players:GetUserThumbnailAsync(info.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
						end)
						if ok and spot.UserId == info.UserId then
							spot.Avatar.Image = image
						end
					end)
				end
			end
		end

		clear(boardRow)
		for i = 1, 5 do
			local card = v.Board[i]
			if card then
				Cards.make(card, boardRow, i, BIG_CARD)
			else
				Kit.make("Frame", {
					Size = UDim2.fromOffset(BIG_CARD.X, BIG_CARD.Y),
					BackgroundTransparency = 0.85,
					BackgroundColor3 = Color3.new(1, 1, 1),
					LayoutOrder = i,
					Parent = boardRow,
				}, { Kit.corner(7) })
			end
		end
		potLabel.Text = if v.Pot > 0 and v.Phase ~= "Waiting" then "POT 💎 " .. Util.FormatChips(v.Pot) else ""
		handLabel.Text = if v.HandName and v.Phase ~= "Waiting" then "Your hand: " .. v.HandName else ""

		local o = v.Options
		controls.Visible = v.Phase == "Playing"
		if o then
			buttons.Passive.Text = if o.Call then "CALL " .. Util.FormatChips(o.Call) else "CHECK"
			buttons.Aggressive.Text = if o.Raise
				then "RAISE TO " .. Util.FormatChips(o.Raise)
				elseif o.Bet then "BET " .. Util.FormatChips(o.Bet)
				else "RAISE"
			Kit.setEnabled(buttons.Fold, true)
			Kit.setEnabled(buttons.Passive, true)
			Kit.setEnabled(buttons.Aggressive, o.Raise ~= nil or o.Bet ~= nil)
		else
			for _, b in buttons do
				Kit.setEnabled(b, false)
			end
		end
		inviteButton.Visible = v.Members < v.MaxSeats
		if not inviteButton.Visible then
			invites.Frame.Visible = false
		end
	end

	-- Timers and the status line tick locally between server updates
	task.spawn(function()
		while true do
			task.wait(0.2)
			local v = view
			if v and panel.Frame.Visible then
				local left = math.max(0, math.ceil(deadline - os.clock()))
				for k = 1, 4 do
					spots[k].Timer.Text = ""
				end
				if v.Phase == "Playing" and v.ToAct > 0 then
					local spot = spots[spotFor(v, v.ToAct)]
					if spot then
						spot.Timer.Text = "⏱" .. left
						spot.Timer.TextColor3 = if left <= 5 then Color3.fromRGB(255, 120, 120) else C.Gold
					end
				end
				banner.TextColor3 = C.White
				if v.Phase == "Waiting" then
					banner.Text = string.format("Waiting for players (%d/%d). Invite a friend!", v.Members, v.MaxSeats)
				elseif v.Phase == "Starting" then
					banner.Text = "Next hand in " .. left .. "..."
				elseif v.Phase == "Playing" then
					local actor = v.Seats[v.ToAct]
					banner.Text = if v.Options
						then "Your move! (" .. left .. "s)"
						elseif actor and not actor.Empty then "Waiting for " .. actor.Name .. "..."
						else "..."
				elseif v.Phase == "Results" then
					local me = v.Seats[v.MySeat]
					banner.TextColor3 = if me and not me.Empty and me.Won > 0 then C.Gold else C.White
					banner.Text = v.Result or ""
				end
			end
		end
	end)

	Cosmetics.OnChanged(function()
		paintFelt()
		if view then
			render(view)
		end
	end)

	return {
		Panel = panel,
		Open = function()
			paintFelt()
			invites.Frame.Visible = false
		end,
		Update = function(v)
			render(v)
		end,
		Reset = function()
			view = nil
		end,
		OnClose = function()
			-- Updates already on their way must not reopen the window
			ctx.LeftRoomId = view and view.RoomId
			ctx.LeftAt = os.clock()
			task.spawn(function()
				ctx.Remotes.PvP:InvokeServer("Leave")
			end)
		end,
		Busy = function()
			return false
		end,
	}
end

return PvPPokerUI
