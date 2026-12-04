-- Slot machines. The server picks every reel; the client only animates.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local Slots = {}

local rng = Random.new()
local symbols = Config.Slots.Symbols
local totalWeight = 0
for _, s in symbols do
	totalWeight += s.Weight
end

local lastSpin: { [Player]: number } = {}

local function drawSymbol()
	local roll = rng:NextNumber() * totalWeight
	for _, s in symbols do
		roll -= s.Weight
		if roll <= 0 then
			return s
		end
	end
	return symbols[1]
end

-- Returns the payout multiplier and a description of the win.
local function evaluate(a, b, c): (number, string?)
	if a == b and b == c then
		return a.Three, "Three " .. a.Id .. "s!"
	end
	local pair = if a == b or a == c then a elseif b == c then b else nil
	if pair and pair.Pair then
		return pair.Pair, "Pair of " .. pair.Id .. "s"
	end
	return 0, nil
end

-- Show the result on the machine's own screen, so people walking past see it too.
local function showOnMachine(machine: Instance?, icons: { string })
	if not machine or not machine:IsDescendantOf(workspace) then
		return
	end
	local screen = machine:FindFirstChild("Screen", true)
	local gui = screen and screen:FindFirstChildOfClass("SurfaceGui")
	if gui then
		for i = 1, 3 do
			local label = gui:FindFirstChild("Reel" .. i) :: TextLabel?
			if label then
				label.Text = icons[i]
			end
		end
	end
end

function Slots.Init()
	Remotes.Functions.SlotsSpin.OnServerInvoke = function(player: Player, bet: any, machine: any)
		local now = os.clock()
		if lastSpin[player] and now - lastSpin[player] < Config.Slots.SpinCooldown then
			return { ok = false, message = "Slow down!" }
		end

		-- Diamond VIP machines in the lounge allow bigger bets, for pass holders only
		local vipMachine = typeof(machine) == "Instance" and machine:HasTag("SlotMachine") and machine:GetAttribute("VIP") == true
		if vipMachine and not Economy.IsVIP(player) then
			return { ok = false, message = "Diamond VIP slots need a VIP Lounge Pass" }
		end
		local maxBet = if vipMachine then Config.VIP.SlotsMaxBet else Config.Slots.MaxBet
		local amount = Economy.CleanBet(bet, Config.Slots.MinBet, maxBet)
		if not amount then
			return { ok = false, message = "Bet must be between " .. Config.Slots.MinBet .. " and " .. maxBet }
		end
		if not Economy.TryDebit(player, amount) then
			return { ok = false, message = "Not enough chips" }
		end
		lastSpin[player] = now

		local a, b, c = drawSymbol(), drawSymbol(), drawSymbol()
		local multiplier, label = evaluate(a, b, c)
		local payout = math.floor(amount * multiplier)
		if payout > 0 then
			Economy.Credit(player, payout)
			Economy.RecordWin(player, payout, amount)
		end

		local icons = { a.Icon, b.Icon, c.Icon }
		if typeof(machine) == "Instance" and machine:HasTag("SlotMachine") then
			-- Wait for the client's reel animation before revealing it on the cabinet.
			task.delay(1.6, showOnMachine, machine, icons)
		end

		return {
			ok = true,
			reels = { a.Id, b.Id, c.Id },
			icons = icons,
			bet = amount,
			payout = payout,
			label = label,
			balance = Economy.Get(player),
			jackpot = a == b and b == c and a.Id == "Sapphire",
		}
	end

	game:GetService("Players").PlayerRemoving:Connect(function(p)
		lastSpin[p] = nil
	end)
end

return Slots
