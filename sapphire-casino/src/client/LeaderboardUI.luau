-- Leaderboard window: global top players for Most Chips and Biggest Win.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Cosmetics = require(script.Parent.Cosmetics)

local C = Kit.Colors
local SIZE = Config.Leaderboards.Size
local MEDALS = { "🥇", "🥈", "🥉" }

local LeaderboardUI = {}

-- Names go into rich text, so <, > and & must be escaped.
local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

function LeaderboardUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "🏆 LEADERBOARDS", 560, 470, C.Gold)
	local body = panel.Body
	local tab = "Chips"
	local data = nil
	local tabButtons = {}

	local list = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.new(1, 0, 1, -54),
		Position = UDim2.fromOffset(0, 54),
		Parent = body,
	}, {
		Kit.corner(12),
		Kit.padding(8),
		Kit.make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	local rows = {}
	for i = 1, SIZE do
		local row = Kit.make("Frame", {
			BackgroundColor3 = if i % 2 == 0 then C.Panel else C.PanelLight,
			Size = UDim2.new(1, 0, 1 / SIZE, -3),
			LayoutOrder = i,
			Parent = list,
		}, { Kit.corner(6) })
		local rank = Kit.label(MEDALS[i] or tostring(i), {
			Size = UDim2.new(0, 40, 1, -4),
			Position = UDim2.fromOffset(4, 2),
			TextColor3 = C.Gold,
			MaxTextSize = 20,
			Parent = row,
		})
		local name = Kit.label("—", {
			Size = UDim2.new(0.6, -50, 1, -4),
			Position = UDim2.fromOffset(50, 2),
			TextXAlignment = Enum.TextXAlignment.Left,
			RichText = true,
			MaxTextSize = 20,
			Parent = row,
		})
		local value = Kit.label("", {
			Size = UDim2.new(0.4, -12, 1, -4),
			Position = UDim2.new(0.6, 0, 0, 2),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.Gold,
			MaxTextSize = 20,
			Parent = row,
		})
		rows[i] = { Frame = row, Rank = rank, Name = name, Value = value }
	end

	local function render()
		for key, btn in tabButtons do
			Kit.setEnabled(btn, true)
			btn.BackgroundTransparency = if key == tab then 0 else 0.55
		end
		local entries = data and data[tab] or {}
		local me = Players.LocalPlayer.UserId
		for i, row in rows do
			local e = entries[i]
			local title = e and Cosmetics.Title(e.Title or false)
			row.Name.Text = if not e
				then "—"
				elseif title then string.format('%s  <font color="#%s">%s</font>', escape(e.Name), title.Color:ToHex(), escape(title.Text))
				else escape(e.Name)
			row.Value.Text = if e then "💎 " .. Util.FormatChips(e.Value) else ""
			row.Name.TextColor3 = if e and e.UserId == me then Color3.fromRGB(120, 255, 140) else C.White
		end
	end

	local function refresh()
		local result = ctx.Remotes.GetState:InvokeServer("Leaderboards")
		if result then
			data = result
			render()
		end
	end

	for i, def in { { "Chips", "MOST CHIPS" }, { "BiggestWin", "BIGGEST WIN" } } do
		tabButtons[def[1]] = Kit.button(def[2], if i == 1 then C.Sapphire else Color3.fromRGB(130, 50, 200), function()
			tab = def[1]
			render()
		end, {
			Size = UDim2.new(0.5, -6, 0, 42),
			Position = UDim2.new((i - 1) * 0.5, (i - 1) * 6, 0, 0),
			Font = Kit.TitleFont,
			Parent = body,
		})
	end
	render()

	return {
		Panel = panel,
		Open = function()
			task.spawn(refresh)
		end,
		Busy = function()
			return false
		end,
	}
end

return LeaderboardUI
