-- Texas Hold'em: the player against three house players, fixed-limit.
--
-- Everyone antes the stake. There are four betting streets (pre-flop, flop,
-- turn, river). A bet or raise is 1x the stake on the first two streets and
-- 2x on the last two, with at most Config.Poker.RaiseCap raises a street.
-- The house players have bottomless stacks; only the real player's chips move.
--
-- Everything is decided on the server. Each request returns the new table
-- state plus a list of events (what each bot did, cards being dealt) that the
-- client plays back one at a time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local PC = Config.Poker
local YOU = 1
local SEATS = 1 + #PC.Bots
local SIMULATIONS = 220 -- Monte Carlo deals per bot hand-strength estimate

type Card = { Rank: string, Suit: string, V: number }
type Seat = {
	Name: string,
	Avatar: string,
	Bot: any?,
	Hole: { Card },
	Folded: boolean,
	Bet: number, -- put in this street
	Total: number, -- put in this hand
	LastAction: string,
	Strength: number,
	StrengthKey: string,
}
type Table = {
	Phase: string, -- "Idle" | "Playing"
	HandId: number,
	Stake: number,
	VIP: boolean,
	Deck: { Card },
	Board: { Card },
	Seats: { Seat },
	Dealer: number,
	Street: string,
	Pot: number,
	CurrentBet: number,
	Raises: number,
	ToAct: number,
	NeedAct: { [number]: boolean },
	Revealed: boolean,
	Result: string?,
	Payout: number,
	Events: { any },
}

local Poker = {}

local rng = Random.new()
local tables: { [Player]: Table } = {}

-- Cards and hand ranking -----------------------------------------------------

local RANKS = { "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A" }
local SUITS = { "♠", "♥", "♦", "♣" }
local NAME = { [2] = "Two", [3] = "Three", [4] = "Four", [5] = "Five", [6] = "Six", [7] = "Seven", [8] = "Eight", [9] = "Nine", [10] = "Ten", [11] = "Jack", [12] = "Queen", [13] = "King", [14] = "Ace" }
local PLURAL = { [2] = "Twos", [3] = "Threes", [4] = "Fours", [5] = "Fives", [6] = "Sixes", [7] = "Sevens", [8] = "Eights", [9] = "Nines", [10] = "Tens", [11] = "Jacks", [12] = "Queens", [13] = "Kings", [14] = "Aces" }

local FULL_DECK: { Card } = {}
for _, suit in SUITS do
	for i, rank in RANKS do
		table.insert(FULL_DECK, { Rank = rank, Suit = suit, V = i + 1 })
	end
end

local function shuffled(): { Card }
	local deck = table.clone(FULL_DECK)
	for i = #deck, 2, -1 do
		local j = rng:NextInteger(1, i)
		deck[i], deck[j] = deck[j], deck[i]
	end
	return deck
end

-- Highest card of a straight in a set of values (ace can be low), or nil.
local function straightHigh(present: { [number]: boolean }): number?
	for high = 14, 5, -1 do
		local ok = true
		for v = high - 4, high do
			if not present[if v == 1 then 14 else v] then
				ok = false
				break
			end
		end
		if ok then
			return high
		end
	end
	return nil
end

local function score(category: number, kickers: { number }): number
	local s = category
	for i = 1, 5 do
		s = s * 15 + (kickers[i] or 0)
	end
	return s
end

-- Best poker hand from 2 to 7 cards.
-- Returns a number (higher is better), the category 1-9 and its key values.
local function evaluate(cards: { Card }): (number, number, { number })
	local counts: { [number]: number } = {}
	local bySuit: { [string]: { number } } = {}
	local present: { [number]: boolean } = {}
	for _, c in cards do
		counts[c.V] = (counts[c.V] or 0) + 1
		present[c.V] = true
		local list = bySuit[c.Suit]
		if not list then
			list = {}
			bySuit[c.Suit] = list
		end
		table.insert(list, c.V)
	end

	local flush: { number }? = nil
	for _, values in bySuit do
		if #values >= 5 then
			local suited = {}
			for _, v in values do
				suited[v] = true
			end
			local sf = straightHigh(suited)
			if sf then
				return score(9, { sf }), 9, { sf }
			end
			table.sort(values, function(a, b)
				return a > b
			end)
			flush = { values[1], values[2], values[3], values[4], values[5] }
		end
	end

	local groups = {}
	local distinct = {}
	for v, n in counts do
		table.insert(groups, { V = v, N = n })
		table.insert(distinct, v)
	end
	table.sort(groups, function(a, b)
		if a.N ~= b.N then
			return a.N > b.N
		end
		return a.V > b.V
	end)
	table.sort(distinct, function(a, b)
		return a > b
	end)
	-- The highest `count` values not already used by the hand's groups
	local function kickers(used: { number }, count: number): { number }
		local out = {}
		for _, v in distinct do
			if #out >= count then
				break
			end
			if not table.find(used, v) then
				table.insert(out, v)
			end
		end
		return out
	end

	local g1, g2 = groups[1], groups[2]
	local function make(category: number, keys: { number }, used: { number }, extra: number)
		local all = table.clone(keys)
		for _, k in kickers(used, extra) do
			table.insert(all, k)
		end
		return score(category, all), category, all
	end

	if g1.N == 4 then
		return make(8, { g1.V }, { g1.V }, 1)
	elseif g1.N == 3 and g2 and g2.N >= 2 then
		return score(7, { g1.V, g2.V }), 7, { g1.V, g2.V }
	elseif flush then
		return score(6, flush), 6, flush
	end
	local straight = straightHigh(present)
	if straight then
		return score(5, { straight }), 5, { straight }
	elseif g1.N == 3 then
		return make(4, { g1.V }, { g1.V }, 2)
	elseif g1.N == 2 and g2 and g2.N == 2 then
		return make(3, { g1.V, g2.V }, { g1.V, g2.V }, 1)
	elseif g1.N == 2 then
		return make(2, { g1.V }, { g1.V }, 3)
	end
	return make(1, {}, {}, 5)
end

local function describe(category: number, keys: { number }): string
	local a, b = keys[1], keys[2]
	if category == 9 then
		return if a == 14 then "Royal Flush" else NAME[a] .. "-high Straight Flush"
	elseif category == 8 then
		return "Four " .. PLURAL[a]
	elseif category == 7 then
		return PLURAL[a] .. " full of " .. PLURAL[b]
	elseif category == 6 then
		return NAME[a] .. "-high Flush"
	elseif category == 5 then
		return NAME[a] .. "-high Straight"
	elseif category == 4 then
		return "Three " .. PLURAL[a]
	elseif category == 3 then
		return "Two Pair, " .. PLURAL[a] .. " and " .. PLURAL[b]
	elseif category == 2 then
		return "Pair of " .. PLURAL[a]
	end
	return (if a then NAME[a] else "No") .. " High"
end

local function handName(cards: { Card }): string
	local _, category, keys = evaluate(cards)
	return describe(category, keys)
end

local function combine(a: { Card }, b: { Card }): { Card }
	local out = table.clone(a)
	for _, c in b do
		table.insert(out, c)
	end
	return out
end

-- Chance (0-1) that `hole` wins against `opponents` random hands, by simulation.
local function equity(hole: { Card }, board: { Card }, opponents: number): number
	local known = {}
	for _, c in combine(hole, board) do
		known[c.Rank .. c.Suit] = true
	end
	local deck = {}
	for _, c in FULL_DECK do
		if not known[c.Rank .. c.Suit] then
			table.insert(deck, c)
		end
	end
	local missing = 5 - #board
	local need = missing + opponents * 2
	local wins = 0
	for _ = 1, SIMULATIONS do
		for i = 1, need do
			local j = rng:NextInteger(i, #deck)
			deck[i], deck[j] = deck[j], deck[i]
		end
		local fullBoard = table.clone(board)
		for i = 1, missing do
			table.insert(fullBoard, deck[i])
		end
		local mine = evaluate(combine(hole, fullBoard))
		local best, ties = true, 0
		for o = 0, opponents - 1 do
			local theirs = evaluate(combine({ deck[missing + o * 2 + 1], deck[missing + o * 2 + 2] }, fullBoard))
			if theirs > mine then
				best = false
				break
			elseif theirs == mine then
				ties += 1
			end
		end
		if best then
			wins += 1 / (ties + 1)
		end
	end
	return wins / SIMULATIONS
end

-- Table flow -----------------------------------------------------------------

local function getTable(player: Player): Table
	local t = tables[player]
	if not t then
		local seats = { { Name = player.DisplayName, Avatar = "🙂", Bot = nil } }
		for _, bot in PC.Bots do
			table.insert(seats, { Name = bot.Name, Avatar = bot.Avatar, Bot = bot })
		end
		for _, s in seats do
			s.Hole, s.Folded, s.Bet, s.Total, s.LastAction, s.Strength, s.StrengthKey = {}, false, 0, 0, "", 0, ""
		end
		t = {
			Phase = "Idle",
			HandId = 0,
			Stake = 0,
			VIP = false,
			Deck = {},
			Board = {},
			Seats = seats,
			Dealer = rng:NextInteger(1, SEATS),
			Street = "",
			Pot = 0,
			CurrentBet = 0,
			Raises = 0,
			ToAct = 0,
			NeedAct = {},
			Revealed = false,
			Result = nil,
			Payout = 0,
			Events = {},
		}
		tables[player] = t
	end
	return t :: Table
end

local function activeCount(t: Table): number
	local n = 0
	for _, s in t.Seats do
		if not s.Folded then
			n += 1
		end
	end
	return n
end

local function nextSeat(t: Table, from: number, needsAction: boolean): number?
	for step = 1, SEATS do
		local i = (from - 1 + step) % SEATS + 1
		local s = t.Seats[i]
		if not s.Folded and (not needsAction or t.NeedAct[i]) then
			return i
		end
	end
	return nil
end

local function betSize(t: Table): number
	return if t.Street == "Preflop" or t.Street == "Flop" then t.Stake else t.Stake * 2
end

-- Snapshot what the client needs to animate one step.
local function event(t: Table, seat: number, text: string)
	local bets, folded = {}, {}
	for i, s in t.Seats do
		bets[i] = s.Bet
		folded[i] = s.Folded
	end
	table.insert(t.Events, {
		Seat = seat,
		Text = text,
		Pot = t.Pot,
		BoardCount = #t.Board,
		Bets = bets,
		Folded = folded,
		Street = t.Street,
	})
end

local function settle(player: Player, t: Table, winners: { number }, reveal: boolean, how: string?)
	t.Phase = "Idle"
	t.Revealed = reveal
	t.ToAct = 0
	local share = math.floor(t.Pot / #winners)
	t.Payout = 0
	if table.find(winners, YOU) then
		t.Payout = share
		Economy.Credit(player, share)
		if share > t.Seats[YOU].Total then
			Economy.RecordWin(player, share, t.Seats[YOU].Total)
		end
	end
	local names = {}
	for _, i in winners do
		table.insert(names, if i == YOU then "You" else t.Seats[i].Name)
	end
	local who = table.concat(names, " & ")
	if #winners > 1 then
		t.Result = "Split pot: " .. who .. (if how then " (" .. how .. ")" else "")
	elseif winners[1] == YOU then
		t.Result = "You win " .. Util.FormatChips(t.Pot) .. "!" .. (if how then " " .. how else "")
	else
		t.Result = who .. " wins" .. (if how then " with " .. how else " the pot")
	end
	event(t, 0, t.Result)
end

local function showdown(player: Player, t: Table)
	local best, winners = -1, {}
	for i, s in t.Seats do
		if not s.Folded then
			local value = evaluate(combine(s.Hole, t.Board))
			s.LastAction = handName(combine(s.Hole, t.Board))
			if value > best then
				best, winners = value, { i }
			elseif value == best then
				table.insert(winners, i)
			end
		end
	end
	settle(player, t, winners, true, t.Seats[winners[1]].LastAction)
end

local function startStreet(player: Player, t: Table, street: string)
	t.Street = street
	t.CurrentBet = 0
	t.Raises = 0
	table.clear(t.NeedAct)
	for i, s in t.Seats do
		s.Bet = 0
		if not s.Folded then
			t.NeedAct[i] = true
			s.LastAction = ""
		end
	end
	local deal = if street == "Flop" then 3 elseif street == "Turn" or street == "River" then 1 else 0
	for _ = 1, deal do
		table.insert(t.Board, table.remove(t.Deck) :: Card)
	end
	if deal > 0 then
		event(t, 0, if street == "Flop" then "The flop" elseif street == "Turn" then "The turn" else "The river")
	end
	t.ToAct = nextSeat(t, t.Dealer, true) or YOU
end

local NEXT_STREET = { Preflop = "Flop", Flop = "Turn", Turn = "River" }

-- After someone acts: end the hand, move to the next street, or pass the action on.
local function advance(player: Player, t: Table, actor: number)
	if activeCount(t) == 1 then
		local winner = nextSeat(t, actor, false) :: number
		settle(player, t, { winner }, false, nil)
		return
	end
	local nextToAct = nextSeat(t, actor, true)
	if nextToAct then
		t.ToAct = nextToAct
		return
	end
	local following = NEXT_STREET[t.Street]
	if following then
		startStreet(player, t, following)
	else
		showdown(player, t)
	end
end

-- Seat `i` does `action`. Returns false (and a reason) if the player can't pay.
local function act(player: Player, t: Table, i: number, action: string): (boolean, string?)
	local s = t.Seats[i]
	local toCall = t.CurrentBet - s.Bet
	if (action == "Bet" or action == "Raise") and t.CurrentBet > 0 and t.Raises >= PC.RaiseCap then
		action = "Call" -- capped: the most you can do is call
	end
	if action == "Check" and toCall > 0 then
		action = "Call"
	end

	local pay, text = 0, ""
	if action == "Fold" then
		s.Folded = true
		t.NeedAct[i] = nil
		text = "Fold"
	elseif action == "Check" or action == "Call" then
		pay = toCall
		text = if toCall == 0 then "Check" else "Call " .. Util.FormatChips(toCall)
	else -- Bet / Raise
		local raising = t.CurrentBet > 0
		local newBet = t.CurrentBet + betSize(t)
		pay = newBet - s.Bet
		text = (if raising then "Raise to " else "Bet ") .. Util.FormatChips(newBet)
		if raising then
			t.Raises += 1
		end
		t.CurrentBet = newBet
	end

	if pay > 0 then
		if i == YOU and not Economy.TryDebit(player, pay) then
			return false, "Not enough chips. Fold, or top up at the Cashier."
		end
		s.Bet += pay
		s.Total += pay
		t.Pot += pay
	end
	if action == "Bet" or action == "Raise" then
		for j in t.Seats do
			if j ~= i and not t.Seats[j].Folded then
				t.NeedAct[j] = true
			end
		end
	end
	t.NeedAct[i] = nil
	s.LastAction = text
	event(t, i, text)

	if i == YOU and action == "Fold" then
		-- The house keeps the pot; no need to play the rest out.
		t.Phase = "Idle"
		t.Revealed = false
		t.ToAct = 0
		t.Payout = 0
		t.Result = "You folded."
		event(t, 0, t.Result)
		return true
	end
	advance(player, t, i)
	return true
end

local function botDecision(t: Table, i: number): string
	local s = t.Seats[i]
	local bot = s.Bot
	local opponents = activeCount(t) - 1
	local key = t.Street .. ":" .. opponents
	if s.StrengthKey ~= key then
		s.Strength = equity(s.Hole, t.Board, opponents)
		s.StrengthKey = key
	end
	local eq = s.Strength
	local relative = eq * (opponents + 1) -- 1.0 = an average hand
	local noise = rng:NextNumber(-0.15, 0.15)
	local toCall = t.CurrentBet - s.Bet
	local canRaise = t.CurrentBet == 0 or t.Raises < PC.RaiseCap

	if toCall == 0 then
		if canRaise and (relative + noise > 1.7 - bot.Aggression * 0.5 or rng:NextNumber() < bot.Bluff) then
			return "Bet"
		end
		return "Check"
	end
	if canRaise and relative + noise > 2.1 - bot.Aggression * 0.5 then
		return "Raise"
	end
	local potOdds = toCall / (t.Pot + toCall)
	if eq + bot.Looseness * 0.12 + noise * 0.5 >= potOdds or rng:NextNumber() < bot.Bluff * 0.5 then
		return "Call"
	end
	return "Fold"
end

local function runBots(player: Player, t: Table)
	local guard = 0
	while t.Phase == "Playing" and t.ToAct ~= YOU and guard < 200 do
		guard += 1
		act(player, t, t.ToAct, botDecision(t, t.ToAct))
	end
end

local function allowedStakes(player: Player): { number }
	local list = table.clone(PC.Stakes)
	if Economy.IsVIP(player) then
		for _, s in PC.VIPStakes do
			table.insert(list, s)
		end
	end
	return list
end

-- What the client may see. Bots' cards stay hidden unless they reach a showdown.
local function view(player: Player, t: Table)
	local seats = {}
	for i, s in t.Seats do
		local cards = {}
		if i == YOU or (t.Revealed and not s.Folded) then
			for _, c in s.Hole do
				table.insert(cards, { Rank = c.Rank, Suit = c.Suit })
			end
		elseif not s.Folded then
			for _ = 1, #s.Hole do
				table.insert(cards, { Rank = "?", Suit = "" })
			end
		end
		seats[i] = {
			Name = s.Name,
			Avatar = s.Avatar,
			IsBot = s.Bot ~= nil,
			Folded = s.Folded,
			Bet = s.Bet,
			Total = s.Total,
			LastAction = s.LastAction,
			Cards = cards,
		}
	end
	local board = {}
	for _, c in t.Board do
		table.insert(board, { Rank = c.Rank, Suit = c.Suit })
	end

	local me = t.Seats[YOU]
	local options = nil
	if t.Phase == "Playing" and t.ToAct == YOU then
		local toCall = t.CurrentBet - me.Bet
		local canRaise = t.CurrentBet == 0 or t.Raises < PC.RaiseCap
		options = {
			Fold = true,
			Check = toCall == 0,
			Call = if toCall > 0 then toCall else nil,
			Bet = if t.CurrentBet == 0 then betSize(t) else nil,
			Raise = if t.CurrentBet > 0 and canRaise then t.CurrentBet + betSize(t) else nil,
		}
	end

	return {
		ok = true,
		phase = t.Phase,
		handId = t.HandId,
		stake = t.Stake,
		street = t.Street,
		pot = t.Pot,
		board = board,
		dealer = t.Dealer,
		toAct = t.ToAct,
		seats = seats,
		handName = if #me.Hole > 0 then handName(combine(me.Hole, t.Board)) else nil,
		options = options,
		result = t.Result,
		payout = t.Payout,
		invested = me.Total,
		stakes = allowedStakes(player),
		events = t.Events,
		balance = Economy.Get(player),
	}
end

local function fail(message: string)
	return { ok = false, message = message }
end

local actions = {}

function actions.View(player: Player, t: Table)
	return view(player, t)
end

function actions.Deal(player: Player, t: Table, stake: any)
	if t.Phase ~= "Idle" then
		return fail("Finish this hand first")
	end
	local vipStake = table.find(PC.VIPStakes, stake) ~= nil
	if not table.find(PC.Stakes, stake) and not vipStake then
		return fail("Pick a table stake")
	end
	if vipStake and not Economy.IsVIP(player) then
		return fail("High-stakes tables need a VIP Lounge Pass")
	end
	local needed = stake * PC.BankrollMultiple
	if Economy.Get(player) < needed then
		return fail("You need " .. Util.FormatChips(needed) .. " chips to sit at the " .. Util.FormatChips(stake) .. " table")
	end
	if not Economy.TryDebit(player, stake) then
		return fail("Not enough chips")
	end

	t.HandId += 1
	t.Phase = "Playing"
	t.Stake = stake
	t.VIP = vipStake
	t.Deck = shuffled()
	t.Board = {}
	t.Revealed = false
	t.Result = nil
	t.Payout = 0
	t.Dealer = t.Dealer % SEATS + 1
	t.Pot = stake * SEATS
	for _, s in t.Seats do
		s.Folded = false
		s.Bet = 0
		s.Total = stake
		s.LastAction = ""
		s.StrengthKey = ""
		s.Hole = { table.remove(t.Deck) :: Card, table.remove(t.Deck) :: Card }
	end
	startStreet(player, t, "Preflop")
	event(t, 0, "Antes in. Cards are dealt.")
	runBots(player, t)
	return view(player, t)
end

local function playerAction(name: string)
	return function(player: Player, t: Table)
		if t.Phase ~= "Playing" or t.ToAct ~= YOU then
			return fail("It's not your turn")
		end
		local ok, reason = act(player, t, YOU, name)
		if not ok then
			return fail(reason or "You can't do that")
		end
		runBots(player, t)
		return view(player, t)
	end
end

actions.Fold = playerAction("Fold")
actions.Check = playerAction("Check")
actions.Call = playerAction("Call")
actions.Bet = playerAction("Bet")
actions.Raise = playerAction("Raise")

function Poker.Init()
	Remotes.Functions.Poker.OnServerInvoke = function(player: Player, action: any, arg: any)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		local t = getTable(player)
		t.Events = {}
		return handler(player, t, arg)
	end

	Players.PlayerRemoving:Connect(function(player)
		tables[player] = nil -- a hand in progress is forfeited
	end)
end

-- Shared with the player-vs-player tables (PvPPoker).
Poker.Evaluate = evaluate
Poker.Describe = describe
Poker.HandName = handName
Poker.Shuffled = shuffled
Poker.Combine = combine

return Poker
