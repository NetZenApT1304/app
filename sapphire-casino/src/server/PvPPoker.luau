-- Hold'em between real players (2 to Config.PvP.Poker.MaxPlayers), fixed-limit
-- with antes, the same structure as the house game: bets are 1x the stake
-- on the first two streets and 2x on the turn and river, max 3 raises a street.
-- Each player has Config.PvP.Poker.TurnTime seconds to act, then they
-- check if they can, or fold. The pot goes to the best hand; no house cut.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Poker = require(script.Parent.Poker)

local PV = Config.PvP
local PP = PV.Poker
local MAX = PP.MaxPlayers

local Engine = {
	MinPlayers = 2,
	MaxPlayers = MAX,
}

function Engine.Bankroll(stake: number): number
	return stake * Config.Poker.BankrollMultiple
end

function Engine.Setup(room)
	room.Phase = "Waiting" -- Waiting | Starting | Playing | Results
	room.Seats = {} -- [1..MAX] = seat or nil
	room.Board = {}
	room.Deck = {}
	room.Pot = 0
	room.Dealer = 0
	room.HandId = 0
	room.Street = ""
	room.CurrentBet = 0
	room.Raises = 0
	room.ToAct = 0
	room.NeedAct = {}
	room.Deadline = 0
	room.StartsAt = 0
	room.ResultsUntil = 0
	room.Revealed = false
	room.Result = nil
end

local function seatOf(room, player: Player): number?
	for i = 1, MAX do
		local s = room.Seats[i]
		if s and s.Player == player then
			return i
		end
	end
	return nil
end

local function seatedCount(room): number
	local n = 0
	for i = 1, MAX do
		if room.Seats[i] then
			n += 1
		end
	end
	return n
end

local function activeCount(room): number
	local n = 0
	for i = 1, MAX do
		local s = room.Seats[i]
		if s and s.InHand and not s.Folded then
			n += 1
		end
	end
	return n
end

local function nextSeat(room, from: number, needsAction: boolean): number?
	for step = 1, MAX do
		local i = (from - 1 + step) % MAX + 1
		local s = room.Seats[i]
		if s and s.InHand and not s.Folded and (not needsAction or room.NeedAct[i]) then
			return i
		end
	end
	return nil
end

local function betSize(room): number
	return if room.Street == "Preflop" or room.Street == "Flop" then room.Stake else room.Stake * 2
end

function Engine.OnJoin(room, player: Player)
	for i = 1, MAX do
		if not room.Seats[i] then
			room.Seats[i] = {
				Player = player,
				Hole = {},
				InHand = false,
				Folded = true,
				Bet = 0,
				Total = 0,
				LastAction = if room.Phase == "Playing" then "Joins next hand" else "",
			}
			return
		end
	end
end

local function settle(room, winners: { number }, reveal: boolean, how: string?)
	room.Phase = "Results"
	room.ResultsUntil = os.clock() + PV.ResultsTime
	room.Revealed = reveal
	room.ToAct = 0
	local share = math.floor(room.Pot / #winners)
	local names = {}
	for _, i in winners do
		local s = room.Seats[i]
		if s then
			table.insert(names, s.Player.DisplayName)
			s.Won = share
			Economy.Credit(s.Player, share)
			if share > s.Total then
				Economy.RecordWin(s.Player, share, s.Total)
			end
		end
	end
	local who = table.concat(names, " & ")
	if #winners > 1 then
		room.Result = "Split pot: " .. who .. (if how then " (" .. how .. ")" else "")
	else
		room.Result = who .. " wins " .. Util.FormatChips(room.Pot) .. (if how then " with " .. how else "")
	end
end

local function showdown(room)
	local best, winners = -1, {}
	for i = 1, MAX do
		local s = room.Seats[i]
		if s and s.InHand and not s.Folded then
			local cards = Poker.Combine(s.Hole, room.Board)
			local value = Poker.Evaluate(cards)
			s.LastAction = Poker.HandName(cards)
			if value > best then
				best, winners = value, { i }
			elseif value == best then
				table.insert(winners, i)
			end
		end
	end
	settle(room, winners, true, room.Seats[winners[1]].LastAction)
end

local function startStreet(room, street: string)
	room.Street = street
	room.CurrentBet = 0
	room.Raises = 0
	table.clear(room.NeedAct)
	for i = 1, MAX do
		local s = room.Seats[i]
		if s and s.InHand then
			s.Bet = 0
			if not s.Folded then
				room.NeedAct[i] = true
				s.LastAction = ""
			end
		end
	end
	local deal = if street == "Flop" then 3 elseif street == "Turn" or street == "River" then 1 else 0
	for _ = 1, deal do
		table.insert(room.Board, table.remove(room.Deck))
	end
	room.ToAct = nextSeat(room, room.Dealer, true) or 0
	room.Deadline = os.clock() + PP.TurnTime
end

local NEXT_STREET = { Preflop = "Flop", Flop = "Turn", Turn = "River" }

local function advance(room, actor: number)
	if activeCount(room) <= 1 then
		local winner = nextSeat(room, actor, false)
		if winner then
			settle(room, { winner }, false, nil)
		else
			room.Phase = "Results"
			room.ResultsUntil = os.clock() + PV.ResultsTime
			room.Result = "Everyone left the hand"
		end
		return
	end
	local nextToAct = nextSeat(room, actor, true)
	if nextToAct then
		room.ToAct = nextToAct
		room.Deadline = os.clock() + PP.TurnTime
		return
	end
	local following = NEXT_STREET[room.Street]
	if following then
		startStreet(room, following)
	else
		showdown(room)
	end
end

local function act(room, i: number, action: string): (boolean, string?)
	local s = room.Seats[i]
	local toCall = room.CurrentBet - s.Bet
	if (action == "Bet" or action == "Raise") and room.CurrentBet > 0 and room.Raises >= Config.Poker.RaiseCap then
		action = "Call"
	end
	if action == "Check" and toCall > 0 then
		return false, "You can't check: call, raise or fold"
	end

	local pay, text = 0, ""
	if action == "Fold" then
		s.Folded = true
		text = "Fold"
	elseif action == "Check" or action == "Call" then
		pay = toCall
		text = if toCall == 0 then "Check" else "Call " .. Util.FormatChips(toCall)
	elseif action == "Bet" or action == "Raise" then
		local raising = room.CurrentBet > 0
		local newBet = room.CurrentBet + betSize(room)
		pay = newBet - s.Bet
		text = (if raising then "Raise to " else "Bet ") .. Util.FormatChips(newBet)
	else
		return false, "Unknown action"
	end

	if pay > 0 then
		if not Economy.TryDebit(s.Player, pay) then
			return false, "Not enough chips. Fold, or top up at Free Chips."
		end
		s.Bet += pay
		s.Total += pay
		room.Pot += pay
	end
	if action == "Bet" or action == "Raise" then
		if room.CurrentBet > 0 then
			room.Raises += 1
		end
		room.CurrentBet += betSize(room)
		for j = 1, MAX do
			local other = room.Seats[j]
			if j ~= i and other and other.InHand and not other.Folded then
				room.NeedAct[j] = true
			end
		end
	end
	room.NeedAct[i] = nil
	s.LastAction = text
	advance(room, i)
	return true
end

local function startHand(room)
	local broke = {}
	local playing = 0
	for i = 1, MAX do
		local s = room.Seats[i]
		if s then
			s.Hole, s.Bet, s.Total, s.Won = {}, 0, 0, 0
			s.InHand, s.Folded = false, true
			s.LastAction = ""
			if Economy.Get(s.Player) >= Engine.Bankroll(room.Stake) and Economy.TryDebit(s.Player, room.Stake) then
				s.InHand, s.Folded = true, false
				s.Total = room.Stake
				playing += 1
			else
				table.insert(broke, s.Player)
			end
		end
	end
	if playing < 2 then
		-- Not enough players can cover it: give the antes back
		for i = 1, MAX do
			local s = room.Seats[i]
			if s and s.InHand then
				Economy.Credit(s.Player, room.Stake)
				s.InHand, s.Folded, s.Total = false, true, 0
			end
		end
		room.Phase = "Waiting"
	else
		room.HandId += 1
		room.Phase = "Playing"
		room.Deck = Poker.Shuffled()
		room.Board = {}
		room.Revealed = false
		room.Result = nil
		room.Pot = room.Stake * playing
		room.Dealer = nextSeat(room, room.Dealer, false) or 1
		for i = 1, MAX do
			local s = room.Seats[i]
			if s and s.InHand then
				s.Hole = { table.remove(room.Deck), table.remove(room.Deck) }
			end
		end
		startStreet(room, "Preflop")
	end
	for _, p in broke do
		room.Kick(p, "You need " .. Util.FormatChips(Engine.Bankroll(room.Stake)) .. " chips to stay at this table")
	end
end

function Engine.OnLeave(room, player: Player)
	local i = seatOf(room, player)
	if not i then
		return
	end
	local s = room.Seats[i]
	local wasInHand = room.Phase == "Playing" and s.InHand and not s.Folded
	if wasInHand then
		s.Folded = true -- their chips stay in the pot
		room.NeedAct[i] = nil
	end
	room.Seats[i] = nil
	if wasInHand and (room.ToAct == i or activeCount(room) <= 1) then
		advance(room, i)
	end
end

function Engine.Action(room, player: Player, action: string): (boolean, string?)
	local i = seatOf(room, player)
	if not i then
		return false, "You're not seated"
	end
	if room.Phase ~= "Playing" or room.ToAct ~= i then
		return false, "It's not your turn"
	end
	return act(room, i, action)
end

function Engine.Tick(room, now: number)
	local phase = room.Phase
	if phase == "Waiting" then
		if seatedCount(room) >= 2 then
			room.Phase = "Starting"
			room.StartsAt = now + PV.StartDelay
			room.Push()
		end
	elseif phase == "Starting" then
		if seatedCount(room) < 2 then
			room.Phase = "Waiting"
			room.Push()
		elseif now >= room.StartsAt then
			startHand(room)
			room.Push()
		end
	elseif phase == "Playing" then
		if now >= room.Deadline then
			local s = room.Seats[room.ToAct]
			if s then
				local ok = act(room, room.ToAct, if room.CurrentBet - s.Bet == 0 then "Check" else "Fold")
				if not ok then
					act(room, room.ToAct, "Fold")
				end
			else
				advance(room, room.ToAct)
			end
			room.Push()
		end
	elseif phase == "Results" then
		if now >= room.ResultsUntil then
			room.Phase = "Waiting"
			room.Push()
		end
	end
end

local function publicCards(cards)
	local out = {}
	for _, c in cards do
		table.insert(out, { Rank = c.Rank, Suit = c.Suit })
	end
	return out
end

function Engine.View(room, viewer: Player)
	local mySeat = seatOf(room, viewer) or 0
	local now = os.clock()
	local seats = {}
	for i = 1, MAX do
		local s = room.Seats[i]
		if not s then
			seats[i] = { Empty = true }
		else
			local cards = {}
			local live = s.InHand and not s.Folded
			if i == mySeat or (room.Revealed and live) then
				cards = publicCards(s.Hole)
			elseif live then
				cards = { { Rank = "?", Suit = "" }, { Rank = "?", Suit = "" } }
			end
			local title = s.Player:GetAttribute("TitleId")
			seats[i] = {
				Name = s.Player.DisplayName,
				UserId = s.Player.UserId,
				Title = if type(title) == "string" then title else nil,
				InHand = s.InHand,
				Folded = s.Folded,
				Bet = s.Bet,
				Total = s.Total,
				Won = s.Won or 0,
				LastAction = s.LastAction,
				Cards = cards,
			}
		end
	end

	local me = room.Seats[mySeat]
	local options = nil
	if room.Phase == "Playing" and room.ToAct == mySeat and me then
		local toCall = room.CurrentBet - me.Bet
		local canRaise = room.CurrentBet == 0 or room.Raises < Config.Poker.RaiseCap
		options = {
			Fold = true,
			Check = toCall == 0,
			Call = if toCall > 0 then toCall else nil,
			Bet = if room.CurrentBet == 0 then betSize(room) else nil,
			Raise = if room.CurrentBet > 0 and canRaise then room.CurrentBet + betSize(room) else nil,
		}
	end

	return {
		ok = true,
		Phase = room.Phase,
		HandId = room.HandId,
		Street = room.Street,
		Pot = room.Pot,
		Board = publicCards(room.Board),
		Dealer = room.Dealer,
		ToAct = room.ToAct,
		MySeat = mySeat,
		MaxSeats = MAX,
		Seats = seats,
		HandName = if me and #me.Hole > 0 then Poker.HandName(Poker.Combine(me.Hole, room.Board)) else nil,
		Options = options,
		Result = room.Result,
		TimeLeft = if room.Phase == "Playing"
			then math.max(0, room.Deadline - now)
			elseif room.Phase == "Starting" then math.max(0, room.StartsAt - now)
			elseif room.Phase == "Results" then math.max(0, room.ResultsUntil - now)
			else 0,
		TurnTime = PP.TurnTime,
	}
end

return Engine
