-- Mines window: a 5x5 grid of tiles. Choose your bet and how many mines,
-- then flip tiles: 💎 raises your multiplier, 💣 ends the round. Cash out
-- whenever you like after your first gem.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local MC = Config.Mines
local SIDE = 5
local TILE = 66
local GAP = 8

local MinesUI = {}

function MinesUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "💣 MINES 💎", 640, 600, C.SapphireLight)
	local body = panel.Body
	local busy = false
	local state = nil
	local mines = MC.DefaultMines

	local gridSize = SIDE * TILE + (SIDE - 1) * GAP
	local grid = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.fromOffset(gridSize + 20, gridSize + 20),
		Parent = body,
	}, { Kit.corner(14), Kit.stroke(C.Sapphire, 2) })

	local act -- forward declaration
	local tiles = {}
	for i = 1, SIDE * SIDE do
		local col, row = (i - 1) % SIDE, (i - 1) // SIDE
		local tile = Kit.make("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Position = UDim2.fromOffset(10 + col * (TILE + GAP), 10 + row * (TILE + GAP)),
			Size = UDim2.fromOffset(TILE, TILE),
			BackgroundColor3 = C.PanelLight,
			Font = Kit.Font,
			TextScaled = true,
			Parent = grid,
		}, { Kit.corner(10), Kit.padding(10) })
		local stroke = Kit.stroke(C.Sapphire, 2)
		stroke.Parent = tile
		tile.Activated:Connect(function()
			if state and state.phase == "Playing" and state.tiles[i] == "hidden" then
				task.spawn(act, "Reveal", i)
			end
		end)
		tile.MouseEnter:Connect(function()
			if state and state.phase == "Playing" and state.tiles[i] == "hidden" then
				tile.BackgroundColor3 = C.Sapphire
			end
		end)
		tile.MouseLeave:Connect(function()
			if state and state.tiles[i] == "hidden" then
				tile.BackgroundColor3 = C.PanelLight
			end
		end)
		tiles[i] = { Button = tile, Stroke = stroke }
	end

	-- Side panel: multipliers and buttons
	local side = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(gridSize + 34, 0),
		Size = UDim2.new(1, -(gridSize + 34), 0, gridSize + 20),
		Parent = body,
	})
	local function info(y: number, title: string)
		Kit.label(title, {
			Size = UDim2.new(1, 0, 0, 16),
			Position = UDim2.fromOffset(0, y),
			TextColor3 = C.SapphireLight,
			MaxTextSize = 14,
			Parent = side,
		})
		return Kit.label("", {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, y + 16),
			TextColor3 = C.Gold,
			Font = Kit.TitleFont,
			MaxTextSize = 26,
			Parent = side,
		})
	end
	local currentLabel = info(0, "MULTIPLIER")
	local nextLabel = info(56, "NEXT GEM")
	local gemsLabel = info(112, "GEMS FOUND")

	-- Mine count picker (between rounds)
	local mineBox = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Position = UDim2.fromOffset(0, 176),
		Size = UDim2.new(1, 0, 0, 44),
		Parent = side,
	}, { Kit.corner(10), Kit.stroke(C.Sapphire, 2) })
	local mineLabel = Kit.label("", {
		Size = UDim2.new(1, -88, 1, -8),
		Position = UDim2.fromOffset(44, 4),
		MaxTextSize = 20,
		Parent = mineBox,
	})
	local function renderMines()
		mineLabel.Text = "💣 " .. mines .. (if mines == 1 then " MINE" else " MINES")
	end
	local function stepMines(delta: number)
		mines = math.clamp(mines + delta, MC.MinMines, MC.MaxMines)
		renderMines()
	end
	Kit.button("-", C.Sapphire, function()
		stepMines(-1)
	end, { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(4, 4), Parent = mineBox })
	Kit.button("+", C.Sapphire, function()
		stepMines(1)
	end, { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(1, -40, 0, 4), Parent = mineBox })
	renderMines()

	local cashOut = Kit.button("CASH OUT", C.Gold, function()
		task.spawn(act, "CashOut")
	end, {
		Size = UDim2.new(1, 0, 0, 64),
		Position = UDim2.fromOffset(0, 228),
		TextColor3 = C.Black,
		Font = Kit.TitleFont,
		Visible = false,
		Parent = side,
	})

	local result = Kit.label("Pick your mines, set your bet and press START", {
		Size = UDim2.new(1, 0, 0, 28),
		Position = UDim2.fromOffset(0, gridSize + 28),
		MaxTextSize = 20,
		Parent = body,
	})
	local bet = Kit.betSelector(body, MC.MinBet, MC.MaxBet, 1, { Position = UDim2.fromOffset(0, gridSize + 62) })
	local start = Kit.button("START", Color3.fromRGB(30, 140, 70), function()
		task.spawn(act, "Start", bet.Get(), mines)
	end, {
		Size = UDim2.new(1, -232, 0, 44),
		Position = UDim2.fromOffset(232, gridSize + 62),
		Font = Kit.TitleFont,
		Parent = body,
	})
	Kit.label("More mines = bigger multipliers · Returns " .. math.floor(MC.Edge * 100) .. "% on average", {
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.fromOffset(0, gridSize + 114),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	local LOOKS = {
		hidden = { Color = C.PanelLight, Text = "", Stroke = C.Sapphire, Transparency = 0 },
		gem = { Color = Color3.fromRGB(20, 110, 70), Text = "💎", Stroke = Color3.fromRGB(120, 255, 170), Transparency = 0 },
		mine = { Color = Color3.fromRGB(170, 25, 40), Text = "💣", Stroke = Color3.fromRGB(255, 160, 160), Transparency = 0 },
		hiddenGem = { Color = C.Panel, Text = "💎", Stroke = C.PanelLight, Transparency = 0.6 },
		hiddenMine = { Color = C.Panel, Text = "💣", Stroke = C.PanelLight, Transparency = 0.3 },
	}

	local function render(s, revealed: number?)
		state = s
		for i, t in tiles do
			local look = LOOKS[s.tiles[i]] or LOOKS.hidden
			t.Button.BackgroundColor3 = look.Color
			t.Button.Text = look.Text
			t.Button.TextTransparency = look.Transparency
			t.Stroke.Color = look.Stroke
		end
		if revealed and tiles[revealed] then
			Kit.pop(tiles[revealed].Button)
		end

		local playing = s.phase == "Playing"
		currentLabel.Text = if s.safe > 0 then string.format("%.2fx", s.multiplier) else "1.00x"
		nextLabel.Text = if playing and s.nextMultiplier then string.format("%.2fx", s.nextMultiplier) else "—"
		gemsLabel.Text = string.format("%d / %d", s.safe, MC.Tiles - s.mines)
		mineBox.Visible = not playing
		cashOut.Visible = playing
		Kit.setEnabled(cashOut, s.safe > 0)
		cashOut.Text = if s.safe > 0 then "CASH OUT\n💎 " .. Util.FormatChips(s.cashOut) else "FLIP A TILE"
		bet.Frame.Visible = not playing
		start.Visible = not playing

		if playing then
			result.TextColor3 = C.White
			result.Text = if s.safe == 0 then "Flip a tile. Avoid the mines!" else "Keep going or cash out?"
		elseif s.result then
			result.TextColor3 = if s.payout > 0 then C.Gold else Color3.fromRGB(255, 140, 140)
			result.Text = s.result
		end
	end

	act = function(action: string, a: any, b: any)
		if busy then
			return
		end
		busy = true
		local s = ctx.Remotes.Mines:InvokeServer(action, a, b)
		busy = false
		if not s or not s.ok then
			result.TextColor3 = Color3.fromRGB(255, 140, 140)
			result.Text = if s then s.message else "Something went wrong"
			return
		end
		if action == "Start" then
			Sounds.Play("Chip")
		end
		render(s, if action == "Reveal" then a else nil)
		if action == "Reveal" then
			if s.lost > 0 then
				Sounds.Play("Lose")
			elseif s.phase == "Idle" and s.payout > 0 then
				Sounds.Play("BigWin")
			else
				Sounds.Play("Coins", 1 + math.min(s.safe, 12) * 0.04)
			end
		elseif action == "CashOut" and s.payout > 0 then
			Sounds.Play(if s.payout >= s.bet * 10 then "BigWin" else "Win")
		end
		if action == "View" and s.mines then
			mines = s.mines
			renderMines()
		end
	end

	return {
		Panel = panel,
		Open = function()
			task.spawn(act, "View")
		end,
		Busy = function()
			return busy
		end,
	}
end

return MinesUI
