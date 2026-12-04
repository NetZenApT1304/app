-- Electric horse racing. One shared race for the whole server, on a loop:
-- Betting (place bets at the kiosks) -> Racing (horses run on the track) -> Results (payouts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local RC = Config.Racing
local MAX_BETS_PER_RACE = 6

export type TrackRefs = {
	Horses: { Model },
	LaneStarts: { CFrame },
	Length: number,
	Board: SurfaceGui?,
}

type HorseInfo = { Name: string, Color: Color3, Odds: number, Chance: number }
type RaceBet = { Horse: number, Amount: number }

local HorseRacing = {}

local rng = Random.new()
local state = {
	Phase = "Betting",
	RaceId = 0,
	EndsAt = 0,
	Horses = {} :: { HorseInfo },
	Order = nil :: { number }?,
}
local bets: { [Player]: { RaceBet } } = {}
local refs: TrackRefs

local function publicState(player: Player?)
	local mine = {}
	if player and bets[player] then
		for _, b in bets[player] do
			table.insert(mine, { Horse = b.Horse, Amount = b.Amount })
		end
	end
	return {
		Phase = state.Phase,
		RaceId = state.RaceId,
		TimeLeft = math.max(0, math.ceil(state.EndsAt - os.clock())),
		Horses = state.Horses,
		Order = state.Order,
		MyBets = mine,
	}
end

local function broadcast()
	for _, p in Players:GetPlayers() do
		Remotes.Events.RaceState:FireClient(p, publicState(p))
	end
end

local function updateBoard()
	local board = refs.Board
	if not board then
		return
	end
	local title = board:FindFirstChild("Title") :: TextLabel?
	if title then
		local t = math.max(0, math.ceil(state.EndsAt - os.clock()))
		if state.Phase == "Betting" then
			title.Text = string.format("RACE %d - BETTING CLOSES IN %ds", state.RaceId, t)
		elseif state.Phase == "Racing" then
			title.Text = string.format("RACE %d - AND THEY'RE OFF!", state.RaceId)
		else
			local winner = state.Order and state.Horses[state.Order[1]]
			title.Text = string.format("RACE %d - WINNER: %s", state.RaceId, if winner then winner.Name:upper() else "?")
		end
	end
	for i, horse in state.Horses do
		local line = board:FindFirstChild("Line" .. i) :: TextLabel?
		if line then
			local place = ""
			if state.Order then
				local pos = table.find(state.Order, i)
				place = if pos then "  #" .. pos else ""
			end
			line.Text = string.format("%d. %s   x%.1f%s", i, horse.Name, horse.Odds, place)
			line.TextColor3 = horse.Color
		end
	end
end

local function placeHorses(progress: { number }, time: number)
	for i, model in refs.Horses do
		local p = progress[i] or 0
		-- A little gallop bob while moving
		local bob = if p > 0 and p < 1 then math.abs(math.sin(time * 14 + i)) * 0.35 else 0
		model:PivotTo(refs.LaneStarts[i] * CFrame.new(0, bob, -p * refs.Length))
	end
end

-- New race: random strengths, odds from those strengths minus the house cut.
local function setupRace()
	state.RaceId += 1
	state.Order = nil
	table.clear(bets)

	local strengths = {}
	local sum = 0
	for i = 1, #RC.Horses do
		strengths[i] = rng:NextNumber(1, 6)
		sum += strengths[i]
	end
	state.Horses = {}
	for i, h in RC.Horses do
		local chance = strengths[i] / sum
		local odds = math.max(1.2, math.floor((1 - RC.HouseCut) / chance * 10) / 10)
		state.Horses[i] = { Name = h.Name, Color = h.Color, Odds = odds, Chance = chance }
	end

	local zeros = table.create(#RC.Horses, 0)
	placeHorses(zeros, 0)
end

-- Finishing order: weighted draw without replacement using each horse's chance.
local function drawOrder(): { number }
	local remaining = {}
	for i = 1, #state.Horses do
		table.insert(remaining, i)
	end
	local order = {}
	while #remaining > 0 do
		local total = 0
		for _, i in remaining do
			total += state.Horses[i].Chance
		end
		local roll = rng:NextNumber() * total
		local pick = #remaining
		for k, i in remaining do
			roll -= state.Horses[i].Chance
			if roll <= 0 then
				pick = k
				break
			end
		end
		table.insert(order, table.remove(remaining, pick) :: number)
	end
	return order
end

local function runRace()
	local order = drawOrder()

	-- Each horse gets a finish time that respects the order, plus its own
	-- surges and fades so the lead changes during the race.
	local finishTime = {}
	local t = RC.RaceTime
	for _, horse in order do
		finishTime[horse] = t
		t += rng:NextNumber(0.25, 1.1)
	end
	local wobble = {}
	for i = 1, #state.Horses do
		wobble[i] = { Amp = rng:NextNumber(0.03, 0.08), Freq = rng:NextNumber(1, 2.5), Phase = rng:NextNumber(0, math.pi * 2) }
	end

	local start = os.clock()
	local lastSend = 0
	local done = false
	local progress = table.create(#state.Horses, 0)
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - start
		local allIn = true
		for i = 1, #state.Horses do
			local u = math.clamp(elapsed / finishTime[i], 0, 1)
			local w = wobble[i]
			-- The wobble is zero at the start and at the finish, so the order is guaranteed.
			local p = u + w.Amp * math.sin(math.pi * u) * math.sin(u * math.pi * 2 * w.Freq + w.Phase)
			progress[i] = math.clamp(p, 0, 1)
			if u < 1 then
				allIn = false
			end
		end
		placeHorses(progress, elapsed)
		if elapsed - lastSend > 0.15 then
			lastSend = elapsed
			Remotes.Events.RaceProgress:FireAllClients(progress)
		end
		if allIn then
			conn:Disconnect()
			Remotes.Events.RaceProgress:FireAllClients(progress)
			done = true
		end
	end)
	while not done do
		task.wait(0.1)
	end
	return order
end

local function payOut(order: { number })
	local winner = order[1]
	local horse = state.Horses[winner]
	for player, list in bets do
		if player.Parent == Players then
			local staked, won = 0, 0
			for _, b in list do
				staked += b.Amount
				if b.Horse == winner then
					won += math.floor(b.Amount * horse.Odds)
				end
			end
			if won > 0 then
				Economy.Credit(player, won)
				Economy.RecordWin(player, won, staked)
				Remotes.Toast(player, string.format("%s wins! You collect %s chips.", horse.Name, Util.FormatChips(won)), "win")
			else
				Remotes.Toast(player, horse.Name .. " wins. Better luck next race!", "info")
			end
		end
	end
end

local function loop()
	while true do
		-- Betting
		setupRace()
		state.Phase = "Betting"
		state.EndsAt = os.clock() + RC.BettingTime
		while os.clock() < state.EndsAt do
			updateBoard()
			broadcast()
			task.wait(1)
		end

		-- Racing
		state.Phase = "Racing"
		state.EndsAt = os.clock() + RC.RaceTime
		updateBoard()
		broadcast()
		local order = runRace()

		-- Results
		state.Order = order
		state.Phase = "Results"
		state.EndsAt = os.clock() + RC.ResultsTime
		payOut(order)
		updateBoard()
		broadcast()
		task.wait(RC.ResultsTime)
	end
end

function HorseRacing.Init(trackRefs: TrackRefs)
	refs = trackRefs

	Remotes.Functions.RaceBet.OnServerInvoke = function(player: Player, horse: any, amount: any)
		if state.Phase ~= "Betting" then
			return { ok = false, message = "Betting is closed. Wait for the next race." }
		end
		local h = Economy.CleanBet(horse, 1, #state.Horses)
		if not h then
			return { ok = false, message = "Pick a horse" }
		end
		local bet = Economy.CleanBet(amount, RC.MinBet, RC.MaxBet)
		if not bet then
			return { ok = false, message = "Bet must be between " .. RC.MinBet .. " and " .. Util.FormatChips(RC.MaxBet) }
		end
		local list = bets[player] or {}
		if #list >= MAX_BETS_PER_RACE then
			return { ok = false, message = "Max " .. MAX_BETS_PER_RACE .. " bets per race" }
		end
		if not Economy.TryDebit(player, bet) then
			return { ok = false, message = "Not enough chips" }
		end
		table.insert(list, { Horse = h, Amount = bet })
		bets[player] = list
		return { ok = true, state = publicState(player), balance = Economy.Get(player) }
	end

	Remotes.Functions.GetState.OnServerInvoke = function(player: Player, what: any)
		if what == "Race" then
			return publicState(player)
		end
		return nil
	end

	Players.PlayerRemoving:Connect(function(p)
		bets[p] = nil
	end)

	task.spawn(loop)
end

return HorseRacing
