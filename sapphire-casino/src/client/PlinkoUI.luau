-- Plinko window: a peg pyramid, 13 slots and a DROP button. The server picks
-- the ball's path; this window bounces the ball down that path peg by peg.
-- Several balls can be in the air at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local PC = Config.Plinko
local ROWS = PC.Rows

local BOARD_W, DX, DY, TOP = 560, 40, 29, 26
local BALL = 16
local STEP_TIME = 0.11

local PlinkoUI = {}

-- Slot colour from hot (edges, big multipliers) to cold (middle).
local function slotColor(multiplier: number): Color3
	if multiplier >= 10 then
		return Color3.fromRGB(230, 40, 70)
	elseif multiplier >= 3 then
		return Color3.fromRGB(240, 110, 40)
	elseif multiplier >= 1.5 then
		return Color3.fromRGB(240, 180, 40)
	elseif multiplier >= 1 then
		return Color3.fromRGB(120, 190, 60)
	end
	return Color3.fromRGB(60, 120, 200)
end

local function formatMultiplier(m: number): string
	if m == math.floor(m) then
		return tostring(m) .. "x"
	end
	local text = string.format("%.2f", m):gsub("0+$", "") -- 1.10 -> 1.1, 0.35 stays
	return text .. "x"
end

function PlinkoUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "🔻 PLINKO 🔻", 620, 610, C.SapphireLight)
	local body = panel.Body
	local risk = "Medium"
	local inFlight = 0
	local riskButtons = {}

	local board = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(BOARD_W + 28, TOP + ROWS * DY + 44),
		ClipsDescendants = true,
		Parent = body,
	}, { Kit.corner(14), Kit.stroke(C.Sapphire, 2) })
	local cx = (BOARD_W + 28) / 2

	-- Pegs: row r has r + 3 pegs
	local pegs = {}
	for r = 0, ROWS - 1 do
		pegs[r] = {}
		for j = 0, r + 2 do
			local x = cx + (j - 1 - r / 2) * DX
			local peg = Kit.make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, TOP + r * DY),
				Size = UDim2.fromOffset(8, 8),
				BackgroundColor3 = Color3.fromRGB(220, 230, 255),
				BorderSizePixel = 0,
				Parent = board,
			}, { Kit.corner(4) })
			pegs[r][j] = peg
		end
	end

	-- Slots along the bottom
	local slots = {}
	local slotY = TOP + ROWS * DY + 4
	for i = 0, ROWS do
		local slot = Kit.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(cx + (i - ROWS / 2) * DX, slotY),
			Size = UDim2.fromOffset(DX - 4, 28),
			Parent = board,
		}, { Kit.corner(6) })
		local label = Kit.label("", {
			Size = UDim2.new(1, -2, 1, -4),
			Position = UDim2.fromOffset(1, 2),
			TextColor3 = C.Black,
			MaxTextSize = 13,
			Parent = slot,
		})
		slots[i] = { Frame = slot, Label = label }
	end
	local function paintSlots()
		for i, m in PC.Multipliers[risk] do
			local slot = slots[i - 1]
			slot.Frame.BackgroundColor3 = slotColor(m)
			slot.Label.Text = formatMultiplier(m)
		end
	end

	local result = Kit.label("Pick a risk, set your bet and DROP!", {
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, TOP + ROWS * DY + 52),
		MaxTextSize = 20,
		Parent = body,
	})

	local controlsY = TOP + ROWS * DY + 84
	local bet = Kit.betSelector(body, PC.MinBet, PC.MaxBet, 1, { Position = UDim2.fromOffset(0, controlsY) })

	for i, name in { "Low", "Medium", "High" } do
		riskButtons[name] = Kit.button(name:upper(), C.Sapphire, function()
			if inFlight > 0 then
				return -- the slots must not change under a falling ball
			end
			risk = name
			for key, b in riskButtons do
				b.BackgroundTransparency = if key == risk then 0 else 0.55
			end
			paintSlots()
		end, {
			Size = UDim2.fromOffset(78, 44),
			Position = UDim2.fromOffset(230 + (i - 1) * 84, controlsY),
			Parent = body,
		})
	end
	for key, b in riskButtons do
		b.BackgroundTransparency = if key == risk then 0 else 0.55
	end

	-- Bounce one ball down its path, then light up the slot it lands in.
	local function animate(res)
		local ball = Kit.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(BALL, BALL),
			Position = UDim2.fromOffset(cx, TOP - 12),
			BackgroundColor3 = C.Gold,
			ZIndex = 3,
			Parent = board,
		}, { Kit.corner(BALL / 2), Kit.stroke(Color3.new(1, 1, 1), 1.5) })
		local rights = 0
		for r = 0, ROWS - 1 do
			-- Land on top of this row's peg
			local x = cx + (rights - r / 2) * DX
			local tween = TweenService:Create(ball, TweenInfo.new(STEP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(x, TOP + r * DY - 3),
			})
			tween:Play()
			tween.Completed:Wait()
			local peg = pegs[r][rights + 1]
			if peg then
				peg.BackgroundColor3 = C.Gold
				task.delay(0.15, function()
					peg.BackgroundColor3 = Color3.fromRGB(220, 230, 255)
				end)
			end
			Sounds.Play("BallTick", 1.4)
			rights += res.path[r + 1]
		end
		local slotX = cx + (rights - ROWS / 2) * DX
		local fall = TweenService:Create(ball, TweenInfo.new(STEP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(slotX, slotY + 10),
		})
		fall:Play()
		fall.Completed:Wait()
		ball:Destroy()

		local slot = slots[res.slot]
		if slot then
			Kit.pop(slot.Frame)
		end
		local text = formatMultiplier(res.multiplier) .. "  ·  " .. (if res.payout > 0 then "+" .. Util.FormatChips(res.payout) else "no win")
		result.Text = text
		result.TextColor3 = if res.payout > res.bet then C.Gold elseif res.payout > 0 then C.White else Color3.fromRGB(255, 140, 140)
		if res.multiplier >= 10 then
			Sounds.Play("BigWin")
		elseif res.payout > res.bet then
			Sounds.Play("Win")
		end
	end

	local requesting = false
	local function drop()
		if requesting then
			return
		end
		requesting = true
		ctx.HUD:Freeze()
		local res = ctx.Remotes.Plinko:InvokeServer(bet.Get(), risk)
		requesting = false
		if not res or not res.ok then
			if inFlight == 0 then
				ctx.HUD:Unfreeze()
			end
			result.TextColor3 = Color3.fromRGB(255, 140, 140)
			result.Text = if res then res.message else "Something went wrong"
			return
		end
		Sounds.Play("Chip")
		inFlight += 1
		animate(res)
		inFlight -= 1
		if inFlight == 0 then
			ctx.HUD:Unfreeze()
		end
	end

	local dropButton = Kit.button("DROP", Color3.fromRGB(30, 140, 70), function()
		task.spawn(drop)
	end, {
		Size = UDim2.new(1, -490, 0, 44),
		Position = UDim2.fromOffset(490, controlsY),
		Font = Kit.TitleFont,
		Parent = body,
	})
	Kit.stroke(C.Gold, 2).Parent = dropButton

	Kit.label("Higher risk: bigger edges, smaller middle · Every risk level returns about 96%", {
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.fromOffset(0, controlsY + 52),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	paintSlots()

	return {
		Panel = panel,
		Open = function() end,
		Busy = function()
			return inFlight > 0 or requesting
		end,
	}
end

return PlinkoUI
