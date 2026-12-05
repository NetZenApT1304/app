-- Mines: a 5x5 grid with a chosen number of hidden mines (placed by the
-- server when the round starts). Flip tiles one at a time: every safe tile
-- raises the multiplier, a mine loses the bet. Cash out any time after your
-- first safe tile. The multiplier is fair odds times Config.Mines.Edge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local MC = Config.Mines
local TILES = MC.Tiles

local Mines = {}

local rng = Random.new()
local games: { [Player]: any } = {}

-- Payout multiplier after `safe` safe flips with `mines` mines.
local function multiplier(mines: number, safe: number): number
	if safe <= 0 then
		return 1
	end
	local m = MC.Edge
	for i = 0, safe - 1 do
		m *= (TILES - i) / (TILES - mines - i)
	end
	return math.min(m, MC.MaxMultiplier)
end

local function getGame(player: Player)
	local g = games[player]
	if not g then
		g = { Phase = "Idle", Bet = 0, Mines = MC.DefaultMines, Board = {}, Revealed = {}, Safe = 0, Result = nil, Payout = 0, Lost = 0 }
		games[player] = g
	end
	return g
end

local function view(player: Player, g)
	local tiles = {}
	local over = g.Phase ~= "Playing" and #g.Board > 0
	for i = 1, TILES do
		if g.Revealed[i] then
			tiles[i] = if g.Board[i] then "mine" else "gem"
		elseif over then
			tiles[i] = if g.Board[i] then "hiddenMine" else "hiddenGem"
		else
			tiles[i] = "hidden"
		end
	end
	local current = multiplier(g.Mines, g.Safe)
	local nextMult = if g.Safe < TILES - g.Mines then multiplier(g.Mines, g.Safe + 1) else nil
	return {
		ok = true,
		phase = g.Phase,
		bet = g.Bet,
		mines = g.Mines,
		safe = g.Safe,
		tiles = tiles,
		multiplier = current,
		nextMultiplier = nextMult,
		cashOut = if g.Safe > 0 then math.floor(g.Bet * current) else 0,
		lost = g.Lost,
		result = g.Result,
		payout = g.Payout,
		balance = Economy.Get(player),
	}
end

local function fail(message: string)
	return { ok = false, message = message }
end

local function cashOut(player: Player, g, text: string)
	local payout = math.floor(g.Bet * multiplier(g.Mines, g.Safe))
	g.Phase = "Idle"
	g.Payout = payout
	g.Result = text .. " +" .. Util.FormatChips(payout)
	Economy.Credit(player, payout)
	if payout > g.Bet then
		Economy.RecordWin(player, payout, g.Bet)
	end
end

local actions = {}

function actions.View(player: Player, g)
	return view(player, g)
end

function actions.Start(player: Player, g, bet: any, mines: any)
	if g.Phase ~= "Idle" then
		return fail("Finish this round first")
	end
	if type(mines) ~= "number" or mines ~= math.floor(mines) or mines < MC.MinMines or mines > MC.MaxMines then
		return fail("Pick between " .. MC.MinMines .. " and " .. MC.MaxMines .. " mines")
	end
	local amount = Economy.CleanBet(bet, MC.MinBet, MC.MaxBet)
	if not amount then
		return fail("Bet must be between " .. MC.MinBet .. " and " .. Util.FormatChips(MC.MaxBet))
	end
	if not Economy.TryDebit(player, amount) then
		return fail("Not enough chips")
	end
	-- Place the mines: shuffle tile numbers and take the first `mines`
	local order = {}
	for i = 1, TILES do
		order[i] = i
	end
	for i = TILES, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	g.Board = table.create(TILES, false)
	for i = 1, mines do
		g.Board[order[i]] = true
	end
	g.Phase = "Playing"
	g.Bet = amount
	g.Mines = mines
	g.Revealed = {}
	g.Safe = 0
	g.Result = nil
	g.Payout = 0
	g.Lost = 0
	return view(player, g)
end

function actions.Reveal(player: Player, g, index: any)
	if g.Phase ~= "Playing" then
		return fail("Press START first")
	end
	if type(index) ~= "number" or index ~= math.floor(index) or index < 1 or index > TILES or g.Revealed[index] then
		return fail("Pick a hidden tile")
	end
	g.Revealed[index] = true
	if g.Board[index] then
		g.Phase = "Idle"
		g.Payout = 0
		g.Lost = index
		g.Result = "💥 Boom! You hit a mine."
	else
		g.Safe += 1
		if g.Safe >= TILES - g.Mines or multiplier(g.Mines, g.Safe) >= MC.MaxMultiplier then
			cashOut(player, g, "Board cleared!")
		end
	end
	return view(player, g)
end

function actions.CashOut(player: Player, g)
	if g.Phase ~= "Playing" then
		return fail("Nothing to cash out")
	end
	if g.Safe < 1 then
		return fail("Flip at least one tile first")
	end
	cashOut(player, g, "Cashed out!")
	return view(player, g)
end

function Mines.Init()
	Remotes.Functions.Mines.OnServerInvoke = function(player: Player, action: any, a: any, b: any)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		return handler(player, getGame(player), a, b)
	end
	Players.PlayerRemoving:Connect(function(p)
		games[p] = nil -- a round in progress is lost
	end)
end

return Mines
