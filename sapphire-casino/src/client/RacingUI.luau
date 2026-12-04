-- Electric Derby betting window: live odds, countdown, race progress and your bets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local RC = Config.Racing

local RacingUI = {}

function RacingUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "⚡ ELECTRIC DERBY ⚡", 600, 540, Color3.fromRGB(255, 220, 70))
	local body = panel.Body
	local selected = 1
	local busy = false
	local state = nil
	local localEndsAt = 0

	local status = Kit.label("Connecting to the track...", {
		Size = UDim2.new(1, 0, 0, 32),
		TextColor3 = Color3.fromRGB(255, 230, 80),
		Font = Kit.TitleFont,
		MaxTextSize = 28,
		Parent = body,
	})

	local list = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 6 * 46),
		Position = UDim2.fromOffset(0, 40),
		Parent = body,
	}, {
		Kit.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	type Row = { Button: TextButton, Name: TextLabel, Odds: TextLabel, Bar: Frame, Mine: TextLabel, Stroke: UIStroke }
	local rows: { Row } = {}

	local function highlight()
		for i, row in rows do
			row.Stroke.Thickness = if i == selected then 3 else 1
			row.Stroke.Color = if i == selected then C.Gold else C.Sapphire
		end
	end

	for i, horse in RC.Horses do
		local btn = Kit.make("TextButton", {
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = C.SapphireDark,
			Size = UDim2.new(1, 0, 0, 42),
			LayoutOrder = i,
			Parent = list,
		}, { Kit.corner(8) })
		local stroke = Kit.stroke(C.Sapphire, 1)
		stroke.Parent = btn
		Kit.make("Frame", {
			BackgroundColor3 = horse.Color,
			Size = UDim2.fromOffset(30, 30),
			Position = UDim2.fromOffset(6, 6),
			Parent = btn,
		}, { Kit.corner(15) })
		Kit.label(tostring(i), { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(6, 6), MaxTextSize = 20, Parent = btn })
		local name = Kit.label(horse.Name, {
			Size = UDim2.fromOffset(170, 26),
			Position = UDim2.fromOffset(44, 8),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 20,
			Parent = btn,
		})
		local odds = Kit.label("x-", {
			Size = UDim2.fromOffset(70, 26),
			Position = UDim2.fromOffset(216, 8),
			TextColor3 = C.Gold,
			MaxTextSize = 20,
			Parent = btn,
		})
		local track = Kit.make("Frame", {
			BackgroundColor3 = Color3.fromRGB(10, 14, 30),
			Size = UDim2.fromOffset(160, 12),
			Position = UDim2.fromOffset(294, 15),
			Parent = btn,
		}, { Kit.corner(6) })
		local bar = Kit.make("Frame", {
			BackgroundColor3 = horse.Color,
			Size = UDim2.fromScale(0, 1),
			Parent = track,
		}, { Kit.corner(6) })
		local mine = Kit.label("", {
			Size = UDim2.new(1, -466, 0, 26),
			Position = UDim2.fromOffset(462, 8),
			TextColor3 = Color3.fromRGB(120, 255, 140),
			TextXAlignment = Enum.TextXAlignment.Right,
			MaxTextSize = 18,
			Parent = btn,
		})
		btn.Activated:Connect(function()
			selected = i
			highlight()
		end)
		rows[i] = { Button = btn, Name = name, Odds = odds, Bar = bar, Mine = mine, Stroke = stroke }
	end
	highlight()

	local bet = Kit.betSelector(body, RC.MinBet, RC.MaxBet, 5, { Position = UDim2.fromOffset(0, 332) })

	local betButton: TextButton
	local info = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 386),
		TextColor3 = C.SapphireLight,
		TextWrapped = true,
		MaxTextSize = 18,
		Parent = body,
	})

	local function renderStatus()
		if not state then
			return
		end
		local t = math.max(0, math.ceil(localEndsAt - os.clock()))
		if state.Phase == "Betting" then
			status.Text = string.format("RACE %d · BETTING CLOSES IN %ds", state.RaceId, t)
		elseif state.Phase == "Racing" then
			status.Text = string.format("RACE %d · AND THEY'RE OFF!", state.RaceId)
		else
			local winner = state.Order and state.Horses[state.Order[1]]
			status.Text = string.format("RACE %d · WINNER: %s", state.RaceId, if winner then winner.Name:upper() else "?")
		end
	end

	local function render()
		if not state then
			return
		end
		local mineByHorse = {}
		local myTotal = 0
		for _, b in state.MyBets do
			mineByHorse[b.Horse] = (mineByHorse[b.Horse] or 0) + b.Amount
			myTotal += b.Amount
		end
		for i, row in rows do
			local h = state.Horses[i]
			if h then
				row.Odds.Text = string.format("x%.1f", h.Odds)
				local place = state.Order and table.find(state.Order, i)
				row.Name.Text = (if place then "#" .. place .. "  " else "") .. h.Name
			end
			row.Mine.Text = if mineByHorse[i] then Util.FormatChips(mineByHorse[i]) else ""
			if state.Phase == "Betting" then
				row.Bar.Size = UDim2.fromScale(0, 1)
			end
		end
		local betting = state.Phase == "Betting"
		Kit.setEnabled(betButton, betting and not busy)
		if betting then
			info.Text = if myTotal > 0
				then "Your bets this race: " .. Util.FormatChips(myTotal) .. " chips. Payout = bet × odds if your horse wins."
				else "Pick a horse, choose your bet, and press PLACE BET. Watch the race on the track!"
		elseif state.Phase == "Racing" then
			info.Text = "Betting closed. Head to the rail and cheer them on!"
		else
			info.Text = "Next race opens for betting in a few seconds."
		end
		renderStatus()
	end

	local function placeBet()
		if busy then
			return
		end
		busy = true
		Kit.setEnabled(betButton, false)
		local res = ctx.Remotes.RaceBet:InvokeServer(selected, bet.Get())
		busy = false
		if res and res.ok then
			Sounds.Play("Chip")
			state = res.state
			ctx.HUD:Toast(string.format("Bet %s on %s", Util.FormatChips(bet.Get()), RC.Horses[selected].Name), "info")
		else
			ctx.HUD:Toast(if res then res.message else "Bet failed", "error")
		end
		render()
	end

	betButton = Kit.button("PLACE BET", Color3.fromRGB(30, 140, 70), function()
		task.spawn(placeBet)
	end, {
		Size = UDim2.fromOffset(200, 44),
		Position = UDim2.new(1, -200, 0, 332),
		Font = Kit.TitleFont,
		Parent = body,
	})

	-- Live updates from the server (kept even while the window is closed)
	-- Race sounds come from the tote board, so you hear them louder near the track.
	local function toteBoard(): BasePart?
		local casino = workspace:FindFirstChild("SapphireCasino")
		local derby = casino and casino:FindFirstChild("ElectricDerby")
		return derby and derby:FindFirstChild("ToteBoard") :: BasePart?
	end

	ctx.Remotes.RaceState.OnClientEvent:Connect(function(newState)
		local oldPhase = state and state.Phase
		if oldPhase and oldPhase ~= newState.Phase then
			if newState.Phase == "Racing" then
				-- Three-beep start
				for i = 0, 2 do
					task.delay(i * 0.45, Sounds.PlayAt, "RaceStart", toteBoard(), 220)
				end
			elseif newState.Phase == "Results" then
				Sounds.PlayAt("RaceFinish", toteBoard(), 220)
			end
		end
		state = newState
		localEndsAt = os.clock() + newState.TimeLeft
		render()
	end)
	ctx.Remotes.RaceProgress.OnClientEvent:Connect(function(progress)
		for i, row in rows do
			row.Bar.Size = UDim2.fromScale(progress[i] or 0, 1)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if panel.Frame.Visible then
				renderStatus()
			end
		end
	end)

	return {
		Panel = panel,
		Open = function()
			task.spawn(function()
				local s = ctx.Remotes.GetState:InvokeServer("Race")
				if s then
					state = s
					localEndsAt = os.clock() + s.TimeLeft
					render()
				end
			end)
		end,
		Busy = function()
			return false
		end,
	}
end

return RacingUI
