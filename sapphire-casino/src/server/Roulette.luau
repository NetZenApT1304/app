-- Single-zero roulette. The client sends a list of bets; the server checks
-- them, takes the chips, spins, and pays out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local Roulette = {}

local rng = Random.new()
local lastSpin: { [Player]: number } = {}

-- Total returned per chip (stake included) when the bet wins.
local PAYS = {
	Straight = 36,
	Red = 2,
	Black = 2,
	Odd = 2,
	Even = 2,
	Low = 2,
	High = 2,
	Dozen = 3,
	Column = 3,
}

local function wins(kind: string, value: number?, n: number): boolean
	if kind == "Straight" then
		return n == value
	end
	if n == 0 then
		return false -- zero loses every outside bet
	end
	if kind == "Red" then
		return Util.RouletteColor(n) == "Red"
	elseif kind == "Black" then
		return Util.RouletteColor(n) == "Black"
	elseif kind == "Odd" then
		return n % 2 == 1
	elseif kind == "Even" then
		return n % 2 == 0
	elseif kind == "Low" then
		return n <= 18
	elseif kind == "High" then
		return n >= 19
	elseif kind == "Dozen" then
		return math.ceil(n / 12) == value
	elseif kind == "Column" then
		return ((n - 1) % 3) + 1 == value
	end
	return false
end

type Bet = { Kind: string, Value: number?, Amount: number }

local function cleanBets(raw: any): ({ Bet }?, number)
	if type(raw) ~= "table" then
		return nil, 0
	end
	local bets: { Bet } = {}
	local sum = 0
	local count = 0
	for _, b in raw do
		count += 1
		if count > 60 or type(b) ~= "table" then
			return nil, 0
		end
		local kind = b.Kind
		if type(kind) ~= "string" or not PAYS[kind] then
			return nil, 0
		end
		local amount = Economy.CleanBet(b.Amount, Config.Roulette.MinChip, Config.Roulette.MaxTotalBet)
		if not amount then
			return nil, 0
		end
		local value: number? = nil
		if kind == "Straight" then
			value = Economy.CleanBet(b.Value, 0, 36)
			if value == nil then
				return nil, 0
			end
		elseif kind == "Dozen" or kind == "Column" then
			value = Economy.CleanBet(b.Value, 1, 3)
			if value == nil then
				return nil, 0
			end
		end
		sum += amount
		table.insert(bets, { Kind = kind, Value = value, Amount = amount })
	end
	if #bets == 0 or sum > Config.Roulette.MaxTotalBet then
		return nil, 0
	end
	return bets, sum
end

local function spinWheel(tableModel: Instance?)
	if not tableModel or not tableModel:IsDescendantOf(workspace) or not tableModel:HasTag("RouletteTable") then
		return
	end
	local wheel = tableModel:FindFirstChild("Wheel")
	if wheel and wheel:IsA("Model") and not wheel:GetAttribute("Spinning") then
		wheel:SetAttribute("Spinning", true)
		local start = wheel:GetPivot()
		local value = Instance.new("NumberValue")
		value.Changed:Connect(function(angle)
			wheel:PivotTo(start * CFrame.Angles(0, angle, 0))
		end)
		local tween = TweenService:Create(value, TweenInfo.new(3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Value = math.pi * 2 * rng:NextNumber(4, 7),
		})
		tween.Completed:Connect(function()
			value:Destroy()
			wheel:SetAttribute("Spinning", nil)
		end)
		tween:Play()
	end
end

function Roulette.Init()
	Remotes.Functions.RouletteSpin.OnServerInvoke = function(player: Player, rawBets: any, tableModel: any)
		local now = os.clock()
		if lastSpin[player] and now - lastSpin[player] < Config.Roulette.SpinCooldown then
			return { ok = false, message = "The wheel is still spinning" }
		end
		local bets, sum = cleanBets(rawBets)
		if not bets then
			return { ok = false, message = "Invalid bets (max " .. Util.FormatChips(Config.Roulette.MaxTotalBet) .. " total)" }
		end
		if not Economy.TryDebit(player, sum) then
			return { ok = false, message = "Not enough chips" }
		end
		lastSpin[player] = now

		local n = rng:NextInteger(0, 36)
		local payout = 0
		for _, bet in bets do
			if wins(bet.Kind, bet.Value, n) then
				payout += bet.Amount * PAYS[bet.Kind]
			end
		end
		if payout > 0 then
			Economy.Credit(player, payout)
			Economy.RecordWin(player, payout, sum)
		end

		if typeof(tableModel) == "Instance" then
			spinWheel(tableModel)
		end

		return {
			ok = true,
			number = n,
			color = Util.RouletteColor(n),
			staked = sum,
			payout = payout,
			balance = Economy.Get(player),
		}
	end

	Players.PlayerRemoving:Connect(function(p)
		lastSpin[p] = nil
	end)
end

return Roulette
