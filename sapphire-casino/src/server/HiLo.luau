-- Higher or Lower. Start with a bet and a face-up card, then keep guessing
-- whether the next card is higher-or-same or lower-or-same. Every right guess
-- multiplies the pot by Edge / chance; a wrong guess loses it. Cash out any
-- time after your first right guess. Cards come from an endless shoe, so
-- every rank is equally likely each draw.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local HC = Config.HiLo
local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
local SUITS = { "♠", "♥", "♦", "♣" }
local HISTORY = 8

local HiLo = {}

local rng = Random.new()
local games: { [Player]: any } = {}

local function draw()
	local v = rng:NextInteger(1, 13)
	return { Rank = RANKS[v], Suit = SUITS[rng:NextInteger(1, 4)], V = v }
end

-- Chance that the next card is higher-or-same / lower-or-same than value v.
local function chance(direction: string, v: number): number
	return if direction == "Higher" then (14 - v) / 13 else v / 13
end

local function getGame(player: Player)
	local g = games[player]
	if not g then
		g = { Phase = "Idle", Bet = 0, Pot = 0, Card = draw(), History = {}, Steps = 0, Result = nil, Payout = 0 }
		games[player] = g
	end
	return g
end

local function view(player: Player, g)
	local odds = {}
	for _, dir in { "Higher", "Lower" } do
		local p = chance(dir, g.Card.V)
		odds[dir] = { Chance = p, Multiplier = if p < 1 then HC.Edge / p else nil }
	end
	local history = {}
	for _, c in g.History do
		table.insert(history, { Rank = c.Rank, Suit = c.Suit })
	end
	return {
		ok = true,
		phase = g.Phase,
		bet = g.Bet,
		pot = math.floor(g.Pot),
		multiplier = if g.Bet > 0 then g.Pot / g.Bet else 1,
		steps = g.Steps,
		card = { Rank = g.Card.Rank, Suit = g.Card.Suit },
		history = history,
		odds = odds,
		result = g.Result,
		payout = g.Payout,
		balance = Economy.Get(player),
	}
end

local function fail(message: string)
	return { ok = false, message = message }
end

local function pushHistory(g)
	table.insert(g.History, g.Card)
	while #g.History > HISTORY do
		table.remove(g.History, 1)
	end
end

local function cashOut(player: Player, g, text: string)
	local payout = math.floor(g.Pot)
	g.Phase = "Idle"
	g.Payout = payout
	g.Result = text .. " +" .. Util.FormatChips(payout)
	if payout > 0 then
		Economy.Credit(player, payout)
		if payout > g.Bet then
			Economy.RecordWin(player, payout, g.Bet)
		end
	end
end

local actions = {}

function actions.View(player: Player, g)
	return view(player, g)
end

function actions.Start(player: Player, g, bet: any)
	if g.Phase ~= "Idle" then
		return fail("Finish this round first")
	end
	local amount = Economy.CleanBet(bet, HC.MinBet, HC.MaxBet)
	if not amount then
		return fail("Bet must be between " .. HC.MinBet .. " and " .. Util.FormatChips(HC.MaxBet))
	end
	if not Economy.TryDebit(player, amount) then
		return fail("Not enough chips")
	end
	g.Phase = "Playing"
	g.Bet = amount
	g.Pot = amount
	g.Steps = 0
	g.Result = nil
	g.Payout = 0
	g.History = {}
	g.Card = draw()
	return view(player, g)
end

function actions.Guess(player: Player, g, direction: any)
	if g.Phase ~= "Playing" then
		return fail("Press START first")
	end
	if direction ~= "Higher" and direction ~= "Lower" then
		return fail("Higher or lower?")
	end
	local p = chance(direction, g.Card.V)
	if p >= 1 then
		return fail("That's a sure thing, so it pays nothing. Pick the other one or skip.")
	end
	local nextCard = draw()
	local correct = if direction == "Higher" then nextCard.V >= g.Card.V else nextCard.V <= g.Card.V
	pushHistory(g)
	g.Card = nextCard
	if correct then
		g.Steps += 1
		g.Pot *= HC.Edge / p
		if g.Pot >= g.Bet * HC.MaxMultiplier then
			g.Pot = g.Bet * HC.MaxMultiplier
			cashOut(player, g, "Max win! Cashed out")
		end
	else
		g.Phase = "Idle"
		g.Payout = 0
		g.Pot = 0
		g.Result = "Wrong! It was " .. nextCard.Rank .. nextCard.Suit .. "."
	end
	return view(player, g)
end

function actions.Skip(player: Player, g)
	if g.Phase ~= "Playing" then
		return fail("Press START first")
	end
	pushHistory(g)
	g.Card = draw()
	return view(player, g)
end

function actions.CashOut(player: Player, g)
	if g.Phase ~= "Playing" then
		return fail("Nothing to cash out")
	end
	if g.Steps < 1 then
		return fail("Make at least one right guess first")
	end
	cashOut(player, g, "Cashed out!")
	return view(player, g)
end

function HiLo.Init()
	Remotes.Functions.HiLo.OnServerInvoke = function(player: Player, action: any, arg: any)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		return handler(player, getGame(player), arg)
	end
	Players.PlayerRemoving:Connect(function(p)
		games[p] = nil -- a round in progress is lost
	end)
end

return HiLo
