-- "How do you want to play?" Shown when you pick Blackjack or Hold'em on the
-- main menu: against the house, or against other players.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.UIKit)

local C = Kit.Colors

local MODES = {
	Blackjack = {
		Title = "🃏 BLACKJACK",
		House = { "VS THE DEALER", "Classic blackjack against the house. Blackjack pays 3 to 2." },
		Players = { "BLACKJACK DUEL", "Go head to head. Closest to 21 takes the whole pot." },
		PvPGame = "Duel",
	},
	Poker = {
		Title = "♠ TEXAS HOLD'EM",
		House = { "VS THE HOUSE", "Take on three house players: Lucky Lou, Diamond Dana and Old Sal." },
		Players = { "VS PLAYERS", "Real players, up to " .. Config.PvP.Poker.MaxPlayers .. " at a table. Winner takes the pot." },
		PvPGame = "Poker",
	},
}

local ModeUI = {}

function ModeUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "CHOOSE YOUR GAME MODE", 600, 330, C.Gold)
	local body = panel.Body
	local chosen = "Blackjack"

	local function option(x: number, icon: string, color: Color3, onClick: () -> ())
		local btn = Kit.button("", color, onClick, {
			Size = UDim2.new(0.5, -8, 1, -10),
			Position = UDim2.new(x, if x == 0 then 0 else 8, 0, 0),
			Parent = body,
		})
		Kit.stroke(C.Gold, 2).Parent = btn
		Kit.label(icon, { Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 10), MaxTextSize = 60, Parent = btn })
		local title = Kit.label("", {
			Size = UDim2.new(1, -16, 0, 32),
			Position = UDim2.fromOffset(8, 86),
			TextColor3 = C.Gold,
			Font = Kit.TitleFont,
			MaxTextSize = 26,
			Parent = btn,
		})
		local desc = Kit.label("", {
			Size = UDim2.new(1, -20, 0, 70),
			Position = UDim2.fromOffset(10, 122),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			MaxTextSize = 16,
			Parent = btn,
		})
		return title, desc
	end

	local houseTitle, houseDesc = option(0, "🤖", Color3.fromRGB(20, 60, 140), function()
		ctx.OpenGame(chosen)
	end)
	local pvpTitle, pvpDesc = option(0.5, "👥", Color3.fromRGB(120, 40, 170), function()
		ctx.OpenGame("PvPLobby", MODES[chosen].PvPGame)
	end)

	return {
		Panel = panel,
		Open = function(gameName: string?)
			chosen = if gameName == "Poker" then "Poker" else "Blackjack"
			local mode = MODES[chosen]
			panel.SetTitle(mode.Title)
			houseTitle.Text = mode.House[1]
			houseDesc.Text = mode.House[2]
			pvpTitle.Text = mode.Players[1]
			pvpDesc.Text = mode.Players[2]
		end,
		Busy = function()
			return false
		end,
	}
end

return ModeUI
