-- Plinko. The server rolls the ball's path (left/right at each row) and pays
-- the multiplier of the slot it lands in. The client just animates the path.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local PC = Config.Plinko

local Plinko = {}

local rng = Random.new()
local lastDrop: { [Player]: number } = {}

function Plinko.Init()
	Remotes.Functions.Plinko.OnServerInvoke = function(player: Player, bet: any, risk: any)
		if not Economy.IsReady(player) then
			return { ok = false, message = "Still loading..." }
		end
		local now = os.clock()
		if lastDrop[player] and now - lastDrop[player] < PC.DropCooldown then
			return { ok = false, message = "Slow down!" }
		end
		local multipliers = type(risk) == "string" and PC.Multipliers[risk]
		if not multipliers then
			return { ok = false, message = "Pick a risk level" }
		end
		local amount = Economy.CleanBet(bet, PC.MinBet, PC.MaxBet)
		if not amount then
			return { ok = false, message = "Bet must be between " .. PC.MinBet .. " and " .. Util.FormatChips(PC.MaxBet) }
		end
		if not Economy.TryDebit(player, amount) then
			return { ok = false, message = "Not enough chips" }
		end
		lastDrop[player] = now

		local path, slot = {}, 0
		for i = 1, PC.Rows do
			local right = rng:NextInteger(0, 1)
			path[i] = right
			slot += right
		end
		local multiplier = multipliers[slot + 1]
		local payout = math.floor(amount * multiplier)
		if payout > 0 then
			Economy.Credit(player, payout)
			if payout > amount then
				Economy.RecordWin(player, payout, amount)
			end
		end
		return {
			ok = true,
			path = path,
			slot = slot,
			multiplier = multiplier,
			bet = amount,
			payout = payout,
			balance = Economy.Get(player),
		}
	end

	Players.PlayerRemoving:Connect(function(p)
		lastDrop[p] = nil
	end)
end

return Plinko
