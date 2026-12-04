-- Roulette window: a clickable betting layout, chip picker, spin and history.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local RC = Config.Roulette

local CHIPS = { 1, 5, 10, 50, 100 }
local CHIP_COLORS = {
	C.White,
	C.Red,
	C.Sapphire,
	Color3.fromRGB(130, 50, 200),
	C.Gold,
}

local RouletteUI = {}

local function colorFor(n: number): Color3
	local name = Util.RouletteColor(n)
	return if name == "Red" then C.Red elseif name == "Black" then C.Black else Color3.fromRGB(20, 130, 60)
end

function RouletteUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "ROULETTE · SINGLE ZERO", 760, 560, C.Gold)
	local body = panel.Body
	local tableModel: Instance? = nil
	local spinning = false

	type Bet = { Kind: string, Value: number?, Amount: number }
	local bets: { [string]: Bet } = {}
	local cells: { [string]: TextButton } = {}
	local history: { string } = {}
	local chipIndex = 1

	local totalLabel: TextLabel

	local function total(): number
		local sum = 0
		for _, b in bets do
			sum += b.Amount
		end
		return sum
	end

	local function refreshBadges()
		for key, cell in cells do
			local badge = cell:FindFirstChild("Badge") :: TextLabel
			local b = bets[key]
			badge.Visible = b ~= nil
			if b then
				badge.Text = if b.Amount >= 1000 then string.format("%gk", math.floor(b.Amount / 100) / 10) else tostring(b.Amount)
			end
		end
		totalLabel.Text = "TOTAL BET: " .. Util.FormatChips(total())
	end

	local function addBet(key: string, kind: string, value: number?)
		if spinning then
			return
		end
		local chip = CHIPS[chipIndex]
		if total() + chip > RC.MaxTotalBet then
			ctx.HUD:Toast("Table limit is " .. Util.FormatChips(RC.MaxTotalBet) .. " per spin", "error")
			return
		end
		local b = bets[key]
		if b then
			b.Amount += chip
		else
			bets[key] = { Kind = kind, Value = value, Amount = chip }
		end
		Sounds.Play("Chip")
		refreshBadges()
	end

	-- Betting layout --------------------------------------------------------
	local board = Kit.make("Frame", {
		BackgroundColor3 = C.Felt,
		Size = UDim2.fromOffset(728, 222),
		Parent = body,
	}, { Kit.corner(12), Kit.stroke(Color3.fromRGB(90, 50, 25), 4) })

	local W, H, GAP = 46, 42, 2
	local LEFT, TOP = 14, 8

	local function cell(key: string, kind: string, value: number?, text: string, color: Color3, x: number, y: number, w: number, h: number)
		local btn = Kit.button(text, color, function()
			addBet(key, kind, value)
		end, {
			Size = UDim2.fromOffset(w - GAP, h - GAP),
			Position = UDim2.fromOffset(x, y),
			Silent = true, -- placing a chip has its own sound
			Parent = board,
		})
		Kit.make("TextLabel", {
			Name = "Badge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 4, 0, -6),
			Size = UDim2.fromOffset(30, 18),
			BackgroundColor3 = C.Gold,
			TextColor3 = C.Black,
			Font = Kit.Font,
			TextScaled = true,
			Visible = false,
			ZIndex = 3,
			Parent = btn,
		}, { Kit.corner(9) })
		cells[key] = btn
	end

	cell("Straight:0", "Straight", 0, "0", colorFor(0), LEFT, TOP, W, H * 3)
	for c = 0, 11 do
		for r = 0, 2 do
			local n = 3 * (c + 1) - r
			cell("Straight:" .. n, "Straight", n, tostring(n), colorFor(n), LEFT + W + c * W, TOP + r * H, W, H)
		end
	end
	for r = 0, 2 do
		local col = 3 - r
		cell("Column:" .. col, "Column", col, "2:1", Color3.fromRGB(20, 100, 60), LEFT + W * 13, TOP + r * H, 60, H)
	end
	local dozenNames = { "1st 12", "2nd 12", "3rd 12" }
	for d = 1, 3 do
		cell("Dozen:" .. d, "Dozen", d, dozenNames[d], Color3.fromRGB(20, 100, 60), LEFT + W + (d - 1) * W * 4, TOP + H * 3 + 4, W * 4, 40)
	end
	local outside = {
		{ "Low", "1-18", Color3.fromRGB(20, 100, 60) },
		{ "Even", "EVEN", Color3.fromRGB(20, 100, 60) },
		{ "Red", "RED", C.Red },
		{ "Black", "BLACK", C.Black },
		{ "Odd", "ODD", Color3.fromRGB(20, 100, 60) },
		{ "High", "19-36", Color3.fromRGB(20, 100, 60) },
	}
	for i, o in outside do
		cell(o[1], o[1], nil, o[2], o[3], LEFT + W + (i - 1) * W * 2, TOP + H * 3 + 46, W * 2, 40)
	end

	-- Chips and controls ------------------------------------------------------
	local chipButtons = {}
	local function selectChip(i: number)
		chipIndex = i
		for j, b in chipButtons do
			local stroke = b:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = if j == i then 4 else 1.5
				stroke.Transparency = if j == i then 0 else 0.7
				stroke.Color = if j == i then C.Gold else Color3.new(1, 1, 1)
			end
		end
	end
	for i, value in CHIPS do
		local b = Kit.button(tostring(value), CHIP_COLORS[i], function()
			selectChip(i)
		end, {
			Size = UDim2.fromOffset(50, 50),
			Position = UDim2.fromOffset((i - 1) * 58, 234),
			TextColor3 = if i == 1 or i == 5 then C.Black else C.White,
			Parent = body,
		})
		b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		chipButtons[i] = b
	end
	selectChip(chipIndex)

	totalLabel = Kit.label("TOTAL BET: 0", {
		Size = UDim2.fromOffset(220, 24),
		Position = UDim2.fromOffset(0, 292),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		MaxTextSize = 20,
		Parent = body,
	})

	Kit.button("CLEAR", Color3.fromRGB(90, 90, 110), function()
		if not spinning then
			table.clear(bets)
			refreshBadges()
		end
	end, { Size = UDim2.fromOffset(110, 46), Position = UDim2.fromOffset(318, 236), Parent = body })

	-- Result display
	local resultCircle = Kit.label("-", {
		BackgroundTransparency = 0,
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.fromOffset(84, 84),
		Position = UDim2.fromOffset(0, 330),
		Font = Kit.TitleFont,
		MaxTextSize = 44,
		Parent = body,
	})
	Kit.corner(42).Parent = resultCircle
	Kit.stroke(C.Gold, 3).Parent = resultCircle

	local resultText = Kit.label("Click the table to place chips, then SPIN.", {
		Size = UDim2.new(1, -100, 0, 32),
		Position = UDim2.fromOffset(100, 334),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 22,
		Parent = body,
	})
	local historyLabel = Kit.label("History: ", {
		Size = UDim2.new(1, -100, 0, 24),
		Position = UDim2.fromOffset(100, 376),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SapphireLight,
		RichText = true,
		MaxTextSize = 18,
		Parent = body,
	})

	local spinButton: TextButton
	local function spin()
		if spinning then
			return
		end
		local list = {}
		for _, b in bets do
			table.insert(list, { Kind = b.Kind, Value = b.Value, Amount = b.Amount })
		end
		if #list == 0 then
			ctx.HUD:Toast("Place a bet first", "error")
			return
		end
		spinning = true
		Kit.setEnabled(spinButton, false)
		ctx.HUD:Freeze()
		resultText.Text = "No more bets!"
		resultText.TextColor3 = C.White

		local res
		local done = false
		task.spawn(function()
			res = ctx.Remotes.RouletteSpin:InvokeServer(list, tableModel)
			done = true
		end)
		local start = os.clock()
		while not done or (res and res.ok and os.clock() - start < 2.6) do
			local n = math.random(0, 36)
			resultCircle.Text = tostring(n)
			resultCircle.BackgroundColor3 = colorFor(n)
			Sounds.Play("BallTick")
			task.wait(0.05 + (os.clock() - start) * 0.05)
		end

		spinning = false
		Kit.setEnabled(spinButton, true)
		ctx.HUD:Unfreeze()

		if not (res and res.ok) then
			resultCircle.Text = "-"
			resultCircle.BackgroundColor3 = C.SapphireDark
			resultText.TextColor3 = C.Red
			resultText.Text = if res then res.message else "Something went wrong"
			return
		end

		resultCircle.Text = tostring(res.number)
		resultCircle.BackgroundColor3 = colorFor(res.number)
		Kit.pop(resultCircle)
		if res.payout > 0 then
			Sounds.Play(if res.payout >= res.staked * 10 then "BigWin" else "Win")
			resultText.TextColor3 = C.Gold
			resultText.Text = string.format("%d %s!  You win %s", res.number, res.color:upper(), Util.FormatChips(res.payout))
		else
			Sounds.Play("Lose")
			resultText.TextColor3 = Color3.fromRGB(255, 140, 140)
			resultText.Text = string.format("%d %s. House wins this one.", res.number, res.color:upper())
		end

		local hex = if res.color == "Red" then "#ff5060" elseif res.color == "Black" then "#cccccc" else "#40e080"
		table.insert(history, 1, string.format('<font color="%s">%d</font>', hex, res.number))
		if #history > 12 then
			table.remove(history)
		end
		historyLabel.Text = "History: " .. table.concat(history, "  ")
	end

	spinButton = Kit.button("SPIN", C.Red, function()
		task.spawn(spin)
	end, {
		Size = UDim2.fromOffset(160, 46),
		Position = UDim2.new(1, -160, 0, 236),
		Font = Kit.TitleFont,
		Parent = body,
	})

	Kit.label("Straight up 35:1 · Dozens & columns 2:1 · Red/Black, Odd/Even, 1-18/19-36 1:1 · Zero loses outside bets", {
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 430),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	refreshBadges()

	return {
		Panel = panel,
		Open = function(source: Instance?)
			tableModel = source
		end,
		Busy = function()
			return spinning
		end,
	}
end

return RouletteUI
