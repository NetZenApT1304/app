-- Blackjack Duel: two players, no dealer. Both put the stake in the pot and
-- get two cards, then hit or stand at the same time (you see your rival's
-- first card only). Closest to 21 without busting takes the whole pot. A
-- natural blackjack beats any other 21; both bust or a tie is a push.
-- After each round the next one starts automatically until someone leaves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Poker = require(script.Parent.Poker)

local PV = Config.PvP
local DC = PV.Duel

local Engine = {
	MinPlayers = 2,
	MaxPlayers = 2,
}

function Engine.Bankroll(stake: number): number
	return stake
end

local function total(hand): number
	local sum, aces = 0, 0
	for _, c in hand do
		if c.Rank == "A" then
			sum += 1
			aces += 1
		elseif c.Rank == "J" or c.Rank == "Q" or c.Rank == "K" then
			sum += 10
		else
			sum += tonumber(c.Rank) :: number
		end
	end
	if aces > 0 and sum + 10 <= 21 then
		sum += 10
	end
	return sum
end

local function natural(hand): boolean
	return #hand == 2 and total(hand) == 21
end

function Engine.Setup(room)
	room.Phase = "Waiting" -- Waiting | Starting | Playing | Results
	room.Seats = {} -- [1..2]
	room.Deck = {}
	room.Pot = 0
	room.Round = 0
	room.Deadline = 0
	room.StartsAt = 0
	room.ResultsUntil = 0
	room.Result = nil
	room.Winner = 0
end

local function seatOf(room, player: Player): number?
	for i = 1, 2 do
		if room.Seats[i] and room.Seats[i].Player == player then
			return i
		end
	end
	return nil
end

local function bothSeated(room): boolean
	return room.Seats[1] ~= nil and room.Seats[2] ~= nil
end

function Engine.OnJoin(room, player: Player)
	for i = 1, 2 do
		if not room.Seats[i] then
			room.Seats[i] = { Player = player, Hand = {}, Done = false, InHand = false, Status = "" }
			return
		end
	end
end

local function finish(room, winner: number, text: string)
	room.Phase = "Results"
	room.ResultsUntil = os.clock() + PV.ResultsTime
	room.Winner = winner
	room.Result = text
	if winner > 0 then
		local s = room.Seats[winner]
		if s then
			Economy.Credit(s.Player, room.Pot)
			Economy.RecordWin(s.Player, room.Pot, room.Stake)
		end
	else
		-- Push: everyone in the hand gets their stake back
		for i = 1, 2 do
			local s = room.Seats[i]
			if s and s.InHand then
				Economy.Credit(s.Player, room.Stake)
			end
		end
	end
end

local function resolve(room)
	local a, b = room.Seats[1], room.Seats[2]
	if not a or not b then
		return
	end
	local ta, tb = total(a.Hand), total(b.Hand)
	local bustA, bustB = ta > 21, tb > 21
	for _, s in { a, b } do
		local t = total(s.Hand)
		s.Status = if t > 21 then "Bust (" .. t .. ")" elseif natural(s.Hand) then "Blackjack!" else tostring(t)
	end
	local pot = Util.FormatChips(room.Pot)
	if bustA and bustB then
		finish(room, 0, "Both bust. Push, stakes returned.")
	elseif bustA then
		finish(room, 2, b.Player.DisplayName .. " wins " .. pot .. "!")
	elseif bustB then
		finish(room, 1, a.Player.DisplayName .. " wins " .. pot .. "!")
	elseif ta ~= tb then
		local w = if ta > tb then 1 else 2
		finish(room, w, room.Seats[w].Player.DisplayName .. " wins " .. pot .. " with " .. math.max(ta, tb) .. "!")
	elseif natural(a.Hand) ~= natural(b.Hand) then
		local w = if natural(a.Hand) then 1 else 2
		finish(room, w, room.Seats[w].Player.DisplayName .. " wins " .. pot .. " with blackjack!")
	else
		finish(room, 0, "Tie at " .. ta .. ". Push, stakes returned.")
	end
end

local function checkDone(room)
	for i = 1, 2 do
		local s = room.Seats[i]
		if s and s.InHand and not s.Done then
			return
		end
	end
	resolve(room)
end

local function startRound(room)
	local broke = {}
	for i = 1, 2 do
		local s = room.Seats[i]
		s.Hand, s.Done, s.InHand, s.Status = {}, false, false, ""
		if Economy.TryDebit(s.Player, room.Stake) then
			s.InHand = true
		else
			table.insert(broke, s.Player)
		end
	end
	if #broke > 0 then
		for i = 1, 2 do
			local s = room.Seats[i]
			if s.InHand then
				Economy.Credit(s.Player, room.Stake)
				s.InHand = false
			end
		end
		room.Phase = "Waiting"
		for _, p in broke do
			room.Kick(p, "You need " .. Util.FormatChips(room.Stake) .. " chips for this duel")
		end
		return
	end

	room.Round += 1
	room.Phase = "Playing"
	room.Pot = room.Stake * 2
	room.Result = nil
	room.Winner = 0
	room.Deck = Poker.Shuffled()
	room.Deadline = os.clock() + DC.TurnTime
	for i = 1, 2 do
		local s = room.Seats[i]
		s.Hand = { table.remove(room.Deck), table.remove(room.Deck) }
		if total(s.Hand) == 21 then
			s.Done = true
			s.Status = "Stands"
		end
	end
	checkDone(room)
end

function Engine.OnLeave(room, player: Player)
	local i = seatOf(room, player)
	if not i then
		return
	end
	local s = room.Seats[i]
	room.Seats[i] = nil
	if room.Phase == "Playing" and s.InHand then
		-- Walking out forfeits: the rival takes the pot
		local other = room.Seats[3 - i]
		if other then
			finish(room, 3 - i, player.DisplayName .. " left. " .. other.Player.DisplayName .. " wins " .. Util.FormatChips(room.Pot) .. "!")
		end
	end
	if room.Phase == "Starting" then
		room.Phase = "Waiting"
	end
end

function Engine.Action(room, player: Player, action: string): (boolean, string?)
	local i = seatOf(room, player)
	local s = i and room.Seats[i]
	if not s or room.Phase ~= "Playing" or not s.InHand then
		return false, "No round in play"
	end
	if s.Done then
		return false, "You're done this round. Waiting for your rival."
	end
	if action == "Hit" then
		table.insert(s.Hand, table.remove(room.Deck))
		local t = total(s.Hand)
		if t >= 21 then
			s.Done = true
			s.Status = if t > 21 then "Bust!" else "21!"
		end
	elseif action == "Stand" then
		s.Done = true
		s.Status = "Stands"
	else
		return false, "Unknown action"
	end
	checkDone(room)
	return true
end

function Engine.Tick(room, now: number)
	local phase = room.Phase
	if phase == "Waiting" then
		if bothSeated(room) then
			room.Phase = "Starting"
			room.StartsAt = now + PV.StartDelay
			room.Push()
		end
	elseif phase == "Starting" then
		if not bothSeated(room) then
			room.Phase = "Waiting"
			room.Push()
		elseif now >= room.StartsAt then
			startRound(room)
			room.Push()
		end
	elseif phase == "Playing" then
		if now >= room.Deadline then
			for i = 1, 2 do
				local s = room.Seats[i]
				if s and s.InHand and not s.Done then
					s.Done = true
					s.Status = "Stands (time)"
				end
			end
			checkDone(room)
			room.Push()
		end
	elseif phase == "Results" then
		if now >= room.ResultsUntil then
			room.Phase = "Waiting" -- Tick starts the rematch countdown if both are still here
			room.Push()
		end
	end
end

local function cardsFor(hand, hideAfterFirst: boolean)
	local out = {}
	for k, c in hand do
		if hideAfterFirst and k > 1 then
			table.insert(out, { Rank = "?", Suit = "" })
		else
			table.insert(out, { Rank = c.Rank, Suit = c.Suit })
		end
	end
	return out
end

function Engine.View(room, viewer: Player)
	local mySeat = seatOf(room, viewer) or 0
	local now = os.clock()
	local function seatView(i: number, isMe: boolean)
		local s = room.Seats[i]
		if not s then
			return { Empty = true }
		end
		local reveal = isMe or room.Phase == "Results"
		local title = s.Player:GetAttribute("TitleId")
		return {
			Name = s.Player.DisplayName,
			UserId = s.Player.UserId,
			Title = if type(title) == "string" then title else nil,
			Cards = cardsFor(s.Hand, not reveal),
			Total = if reveal and #s.Hand > 0 then total(s.Hand) else nil,
			Done = s.Done,
			InHand = s.InHand,
			-- Your rival's bust stays secret until the reveal
			Status = if reveal then s.Status elseif s.Done then "Stands" elseif s.InHand then "Thinking..." else "",
		}
	end
	local me = room.Seats[mySeat]
	return {
		ok = true,
		Phase = room.Phase,
		Round = room.Round,
		Pot = room.Pot,
		Me = seatView(mySeat, true),
		Rival = seatView(3 - mySeat, false),
		CanAct = room.Phase == "Playing" and me ~= nil and me.InHand and not me.Done,
		Result = room.Result,
		Won = room.Phase == "Results" and room.Winner == mySeat,
		Push = room.Phase == "Results" and room.Winner == 0,
		TimeLeft = if room.Phase == "Playing"
			then math.max(0, room.Deadline - now)
			elseif room.Phase == "Starting" then math.max(0, room.StartsAt - now)
			elseif room.Phase == "Results" then math.max(0, room.ResultsUntil - now)
			else 0,
	}
end

return Engine
