-- Blackjack Duel window: your rival's hand on top, yours at the bottom.
-- Both of you hit or stand at the same time; closest to 21 takes the pot.
-- Closing the window leaves the duel (forfeiting a round in progress).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local Cards = require(script.Parent.Cards)
local Cosmetics = require(script.Parent.Cosmetics)
local InviteList = require(script.Parent.InviteList)

local C = Kit.Colors

local DuelUI = {}

function DuelUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "⚔ BLACKJACK DUEL ⚔", 640, 560, C.Gold)
	local body = panel.Body
	local view = nil
	local deadline = 0
	local sending = false

	local railStroke = Kit.stroke(Color3.fromRGB(90, 50, 25), 6)
	local felt = Kit.make("Frame", {
		BackgroundColor3 = C.Felt,
		Size = UDim2.new(1, 0, 0, 330),
		Parent = body,
	}, { Kit.corner(16), railStroke })
	local function paintFelt()
		local look = Cosmetics.Felt()
		felt.BackgroundColor3 = look.Color
		railStroke.Color = look.Rail
	end
	paintFelt()

	local function side(y: number)
		local avatar = Kit.make("ImageLabel", {
			BackgroundColor3 = C.SapphireDark,
			Size = UDim2.fromOffset(26, 26),
			Position = UDim2.fromOffset(12, y),
			Parent = felt,
		}, { Kit.corner(13) })
		local name = Kit.label("", {
			Size = UDim2.new(0.6, -50, 0, 24),
			Position = UDim2.fromOffset(46, y + 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			RichText = true,
			Font = Kit.TitleFont,
			MaxTextSize = 20,
			Parent = felt,
		})
		local status = Kit.label("", {
			Size = UDim2.new(0.4, -12, 0, 24),
			Position = UDim2.new(0.6, 0, 0, y + 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.Gold,
			MaxTextSize = 20,
			Parent = felt,
		})
		local row = Kit.make("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -20, 0, 88),
			Position = UDim2.fromOffset(10, y + 30),
			Parent = felt,
		}, {
			Kit.make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		return { Avatar = avatar, Name = name, Status = status, Row = row, UserId = 0 }
	end
	local rival = side(8)
	local me = side(196)

	local potLabel = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 28),
		Position = UDim2.fromOffset(0, 134),
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 26,
		Parent = felt,
	})
	local timerLabel = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 164),
		TextColor3 = C.White,
		MaxTextSize = 16,
		Parent = felt,
	})

	local banner = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 338),
		MaxTextSize = 22,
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
	local hit = Kit.button("HIT", Color3.fromRGB(30, 140, 70), function()
		task.spawn(send, "Hit")
	end, { Size = UDim2.new(0.5, -6, 0, 52), Position = UDim2.fromOffset(0, 378), Font = Kit.TitleFont, Parent = body })
	local stand = Kit.button("STAND", C.Red, function()
		task.spawn(send, "Stand")
	end, { Size = UDim2.new(0.5, -6, 0, 52), Position = UDim2.new(0.5, 6, 0, 378), Font = Kit.TitleFont, Parent = body })

	local invites = InviteList.new(ctx, body, function()
		return "Duel", view and view.Stake or 1
	end, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.fromOffset(420, 280),
		Visible = false,
		ZIndex = 5,
	})
	local inviteButton = Kit.button("➕ INVITE A FRIEND", C.Sapphire, function()
		invites.Frame.Visible = not invites.Frame.Visible
		if invites.Frame.Visible then
			invites.Refresh()
		end
	end, { Size = UDim2.new(1, 0, 0, 52), Position = UDim2.fromOffset(0, 378), Font = Kit.TitleFont, Visible = false, Parent = body })

	Kit.label("No dealer: closest to 21 wins the pot · Natural blackjack beats any other 21 · Ties and double busts push", {
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 440),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	local function drawSide(s, info)
		for _, child in s.Row:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		if info.Empty then
			s.Name.Text = "Waiting for a rival..."
			s.Status.Text = ""
			s.Avatar.Image = ""
			s.UserId = 0
			return
		end
		local title = Cosmetics.Title(info.Title or false)
		local who = if info.UserId == Players.LocalPlayer.UserId then "You" else info.Name
		s.Name.Text = if title then string.format('%s <font color="#%s">%s</font>', who, title.Color:ToHex(), title.Text) else who
		local status = info.Status or ""
		if info.Total and not status:find("%(") and status ~= tostring(info.Total) then
			status = (if status == "" then "" else status .. "  ") .. "(" .. info.Total .. ")"
		end
		s.Status.Text = status
		s.Status.TextColor3 = if info.Total and info.Total > 21 then Color3.fromRGB(255, 120, 120) else C.Gold
		for i, card in info.Cards do
			Cards.make(card, s.Row, i)
		end
		if s.UserId ~= info.UserId then
			s.UserId = info.UserId
			s.Avatar.Image = ""
			task.spawn(function()
				local ok, image = pcall(function()
					return Players:GetUserThumbnailAsync(info.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
				end)
				if ok and s.UserId == info.UserId then
					s.Avatar.Image = image
				end
			end)
		end
	end

	local function playSounds(old, v)
		if not old or old.RoomId ~= v.RoomId then
			return
		end
		if v.Round ~= old.Round then
			for k = 0, 3 do
				task.delay(k * 0.1, Sounds.Play, "Card")
			end
		elseif not v.Me.Empty and not old.Me.Empty and #v.Me.Cards > #old.Me.Cards then
			Sounds.Play("Card")
		end
		if not v.Rival.Empty and not old.Rival.Empty and v.Rival.Status ~= old.Rival.Status and v.Rival.Status == "Stands" then
			Sounds.Play("Click")
		end
		if v.Phase == "Results" and old.Phase ~= "Results" then
			Sounds.Play(if v.Won then "BigWin" elseif v.Push then "Chip" else "Lose")
		end
	end

	local function render(v)
		playSounds(view, v)
		view = v
		deadline = os.clock() + (v.TimeLeft or 0)
		drawSide(rival, v.Rival)
		drawSide(me, v.Me)
		potLabel.Text = if v.Phase == "Playing" or v.Phase == "Results"
			then "POT 💎 " .. Util.FormatChips(v.Pot)
			else "STAKE 💎 " .. Util.FormatChips(v.Stake)
		local waitingAlone = v.Rival.Empty
		inviteButton.Visible = waitingAlone
		hit.Visible = not waitingAlone
		stand.Visible = not waitingAlone
		if not waitingAlone then
			invites.Frame.Visible = false
		end
		Kit.setEnabled(hit, v.CanAct)
		Kit.setEnabled(stand, v.CanAct)
	end

	task.spawn(function()
		while true do
			task.wait(0.2)
			local v = view
			if v and panel.Frame.Visible then
				local left = math.max(0, math.ceil(deadline - os.clock()))
				banner.TextColor3 = C.White
				timerLabel.Text = ""
				if v.Phase == "Waiting" then
					banner.Text = if v.Rival.Empty then "Waiting for an opponent. Invite a friend!" else "Getting ready..."
				elseif v.Phase == "Starting" then
					banner.Text = (if v.Round > 0 then "Rematch" else "Duel starts") .. " in " .. left .. "..."
				elseif v.Phase == "Playing" then
					timerLabel.Text = "⏱ " .. left .. "s"
					timerLabel.TextColor3 = if left <= 5 then Color3.fromRGB(255, 120, 120) else C.White
					banner.Text = if v.CanAct then "Hit or stand?" else "Waiting for your rival..."
				elseif v.Phase == "Results" then
					banner.TextColor3 = if v.Won then C.Gold elseif v.Push then C.White else Color3.fromRGB(255, 140, 140)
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

return DuelUI
