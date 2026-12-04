-- The vs-players lobby for a game: choose a stake, then QUICK MATCH with
-- anyone waiting at that stake, or invite someone in the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local InviteList = require(script.Parent.InviteList)

local C = Kit.Colors
local PV = Config.PvP
local player = Players.LocalPlayer

local RULES = {
	Poker = "Fixed-limit Hold'em with real players. Everyone antes the stake. You have "
		.. PV.Poker.TurnTime
		.. "s to act each turn.",
	Duel = "Both players put in the stake. Hit or stand at the same time; closest to 21 takes the pot. Rematches start automatically.",
}

local PvPLobbyUI = {}

function PvPLobbyUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "👥 VS PLAYERS", 560, 540, C.SapphireLight)
	local body = panel.Body
	local gameName = "Poker"
	local stakeIndex = 1
	local busy = false

	local rules = Kit.label("", {
		Size = UDim2.new(1, 0, 0, 40),
		TextWrapped = true,
		TextColor3 = C.SapphireLight,
		MaxTextSize = 16,
		Parent = body,
	})

	-- Stake picker
	local stakeBox = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.new(1, 0, 0, 52),
		Position = UDim2.fromOffset(0, 48),
		Parent = body,
	}, { Kit.corner(10), Kit.stroke(C.Sapphire, 2) })
	local stakeLabel = Kit.label("", {
		Size = UDim2.new(1, -110, 0, 28),
		Position = UDim2.fromOffset(55, 4),
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 24,
		Parent = stakeBox,
	})
	local needLabel = Kit.label("", {
		Size = UDim2.new(1, -110, 0, 14),
		Position = UDim2.fromOffset(55, 33),
		MaxTextSize = 13,
		Parent = stakeBox,
	})

	local function stakes(): { number }
		return PV[gameName].Stakes
	end
	local function bankroll(stake: number): number
		return if gameName == "Poker" then stake * Config.Poker.BankrollMultiple else stake
	end
	local function renderStake()
		local list = stakes()
		stakeIndex = math.clamp(stakeIndex, 1, #list)
		local stake = list[stakeIndex]
		stakeLabel.Text = "STAKE 💎" .. Util.FormatChips(stake)
		local need = bankroll(stake)
		local chips = player:GetAttribute("Chips") or 0
		needLabel.Text = "Needs " .. Util.FormatChips(need) .. " chips"
		needLabel.TextColor3 = if chips >= need then C.SapphireLight else Color3.fromRGB(255, 140, 140)
	end
	Kit.button("‹", C.Sapphire, function()
		stakeIndex -= 1
		renderStake()
	end, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(4, 4), Parent = stakeBox })
	Kit.button("›", C.Sapphire, function()
		stakeIndex += 1
		renderStake()
	end, { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -48, 0, 4), Parent = stakeBox })

	local quick = Kit.button("⚡ QUICK MATCH", Color3.fromRGB(30, 140, 70), function()
		if busy then
			return
		end
		busy = true
		local res = ctx.Remotes.PvP:InvokeServer("QuickMatch", gameName, stakes()[stakeIndex])
		busy = false
		if res and res.ok then
			ctx.HUD:Toast(res.message, "info")
			-- The table window opens when the server sends the table state
		else
			Sounds.Play("Lose")
			ctx.HUD:Toast(if res then res.message else "Couldn't find a table", "error")
		end
	end, {
		Size = UDim2.new(1, 0, 0, 64),
		Position = UDim2.fromOffset(0, 110),
		Font = Kit.TitleFont,
		Parent = body,
	})
	Kit.stroke(C.Gold, 2).Parent = quick
	Kit.label("Seats you with whoever is waiting at this stake, or opens a table for the next player.", {
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 178),
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 14,
		Parent = body,
	})

	local invites = InviteList.new(ctx, body, function()
		return gameName, stakes()[stakeIndex]
	end, {
		Size = UDim2.new(1, 0, 1, -206),
		Position = UDim2.fromOffset(0, 206),
	})

	player:GetAttributeChangedSignal("Chips"):Connect(renderStake)

	return {
		Panel = panel,
		Open = function(which: string?)
			gameName = if which == "Duel" then "Duel" else "Poker"
			panel.SetTitle(if gameName == "Duel" then "👥 BLACKJACK DUEL" else "👥 HOLD'EM VS PLAYERS")
			rules.Text = RULES[gameName]
			stakeIndex = 1
			renderStake()
			invites.Refresh()
		end,
		Busy = function()
			return busy
		end,
	}
end

return PvPLobbyUI
