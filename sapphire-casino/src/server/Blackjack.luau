-- Blackjack: one private hand per player against the house dealer.
-- 6-deck shoe, dealer stands on all 17s, blackjack pays 3:2, double on any first two cards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

type Card = { Rank: string, Suit: string }
type Hand = { Card }
type Table = {
	Shoe: { Card },
	Phase: string, -- "Idle" | "Playing"
	Bet: number,
	Player: Hand,
	Dealer: Hand,
	Result: string?,
	Payout: number,
}

local Blackjack = {}

local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
local SUITS = { "♠", "♥", "♦", "♣" }
local rng = Random.new()
local tables: { [Player]: Table } = {}

local function newShoe(): { Card }
	local shoe = {}
	for _ = 1, Config.Blackjack.Decks do
		for _, suit in SUITS do
			for _, rank in RANKS do
				table.insert(shoe, { Rank = rank, Suit = suit })
			end
		end
	end
	-- Fisher-Yates shuffle
	for i = #shoe, 2, -1 do
		local j = rng:NextInteger(1, i)
		shoe[i], shoe[j] = shoe[j], shoe[i]
	end
	return shoe
end

local function draw(t: Table): Card
	if #t.Shoe == 0 then
		t.Shoe = newShoe()
	end
	return table.remove(t.Shoe) :: Card
end

-- Returns the best total and whether it is "soft" (an ace counted as 11).
local function total(hand: Hand): (number, boolean)
	local sum, aces = 0, 0
	for _, card in hand do
		if card.Rank == "A" then
			sum += 1
			aces += 1
		elseif card.Rank == "J" or card.Rank == "Q" or card.Rank == "K" then
			sum += 10
		else
			sum += tonumber(card.Rank) :: number
		end
	end
	if aces > 0 and sum + 10 <= 21 then
		return sum + 10, true
	end
	return sum, false
end

local function isBlackjack(hand: Hand): boolean
	return #hand == 2 and (total(hand)) == 21
end

local function getTable(player: Player): Table
	local t = tables[player]
	if not t then
		t = { Shoe = newShoe(), Phase = "Idle", Bet = 0, Player = {}, Dealer = {}, Result = nil, Payout = 0 }
		tables[player] = t
	end
	return t
end

local function settle(player: Player, t: Table, result: string, multiplier: number)
	t.Phase = "Idle"
	t.Result = result
	t.Payout = math.floor(t.Bet * multiplier)
	if t.Payout > 0 then
		Economy.Credit(player, t.Payout)
		if t.Payout > t.Bet then
			Economy.RecordWin(player, t.Payout, t.Bet)
		end
	end
end

local function dealerPlays(player: Player, t: Table)
	while (total(t.Dealer)) < 17 do
		table.insert(t.Dealer, draw(t))
	end
	local p, d = total(t.Player), total(t.Dealer)
	if d > 21 then
		settle(player, t, "Dealer busts. You win!", 2)
	elseif p > d then
		settle(player, t, "You win!", 2)
	elseif p == d then
		settle(player, t, "Push. Bet returned.", 1)
	else
		settle(player, t, "Dealer wins.", 0)
	end
end

-- What the client is allowed to see. The dealer's hole card stays hidden mid-hand.
local function view(player: Player, t: Table)
	local dealerCards = {}
	for i, card in t.Dealer do
		if t.Phase == "Playing" and i == 2 then
			table.insert(dealerCards, { Rank = "?", Suit = "" })
		else
			table.insert(dealerCards, card)
		end
	end
	local dealerTotal = if t.Phase == "Playing" and #t.Dealer > 0 then (total({ t.Dealer[1] })) else (total(t.Dealer))
	return {
		ok = true,
		phase = t.Phase,
		bet = t.Bet,
		player = t.Player,
		playerTotal = (total(t.Player)),
		dealer = dealerCards,
		dealerTotal = dealerTotal,
		result = t.Result,
		payout = t.Payout,
		canDouble = t.Phase == "Playing" and #t.Player == 2 and Economy.Get(player) >= t.Bet,
		balance = Economy.Get(player),
	}
end

local function fail(message: string)
	return { ok = false, message = message }
end

local actions = {}

function actions.Deal(player: Player, t: Table, bet: any, tableModel: any)
	if t.Phase ~= "Idle" then
		return fail("Finish your current hand first")
	end
	-- The VIP high limit table allows bigger bets, for pass holders only
	local vipTable = typeof(tableModel) == "Instance" and tableModel:HasTag("BlackjackTable") and tableModel:GetAttribute("VIP") == true
	if vipTable and not Economy.IsVIP(player) then
		return fail("This table is for VIP Lounge Pass holders")
	end
	local maxBet = if vipTable then Config.VIP.BlackjackMaxBet else Config.Blackjack.MaxBet
	local amount = Economy.CleanBet(bet, Config.Blackjack.MinBet, maxBet)
	if not amount then
		return fail("Bet must be between " .. Config.Blackjack.MinBet .. " and " .. Util.FormatChips(maxBet))
	end
	if not Economy.TryDebit(player, amount) then
		return fail("Not enough chips")
	end
	if #t.Shoe < Config.Blackjack.ReshuffleBelow then
		t.Shoe = newShoe()
	end

	t.Phase = "Playing"
	t.Bet = amount
	t.Result = nil
	t.Payout = 0
	t.Player = { draw(t) }
	t.Dealer = { draw(t) }
	table.insert(t.Player, draw(t))
	table.insert(t.Dealer, draw(t))

	local pBJ, dBJ = isBlackjack(t.Player), isBlackjack(t.Dealer)
	if pBJ and dBJ then
		settle(player, t, "Both have blackjack. Push.", 1)
	elseif pBJ then
		settle(player, t, "BLACKJACK! Pays 3 to 2.", 2.5)
	elseif dBJ then
		settle(player, t, "Dealer has blackjack.", 0)
	end
	return view(player, t)
end

function actions.Hit(player: Player, t: Table)
	if t.Phase ~= "Playing" then
		return fail("No hand in play")
	end
	table.insert(t.Player, draw(t))
	local p = total(t.Player)
	if p > 21 then
		settle(player, t, "Bust! Dealer wins.", 0)
	elseif p == 21 then
		dealerPlays(player, t)
	end
	return view(player, t)
end

function actions.Stand(player: Player, t: Table)
	if t.Phase ~= "Playing" then
		return fail("No hand in play")
	end
	dealerPlays(player, t)
	return view(player, t)
end

function actions.Double(player: Player, t: Table)
	if t.Phase ~= "Playing" or #t.Player ~= 2 then
		return fail("You can only double on your first two cards")
	end
	if not Economy.TryDebit(player, t.Bet) then
		return fail("Not enough chips to double")
	end
	t.Bet *= 2
	table.insert(t.Player, draw(t))
	if (total(t.Player)) > 21 then
		settle(player, t, "Bust! Dealer wins.", 0)
	else
		dealerPlays(player, t)
	end
	return view(player, t)
end

function actions.View(player: Player, t: Table)
	return view(player, t)
end

function Blackjack.Init()
	Remotes.Functions.Blackjack.OnServerInvoke = function(player: Player, action: any, bet: any, tableModel: any)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		return handler(player, getTable(player), bet, tableModel)
	end

	Players.PlayerRemoving:Connect(function(player)
		tables[player] = nil -- a hand in progress is forfeited
	end)
end

return Blackjack
