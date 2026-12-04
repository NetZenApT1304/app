-- A scrolling list of the other players in this server, each with an INVITE
-- button. Used by the vs-players lobby and inside PvP tables.
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors

local InviteList = {}

-- getChoice() returns the game and stake to invite to (ignored by the server
-- when you're already at a table: it invites to that table).
function InviteList.new(ctx, parent: Instance, getChoice: () -> (string, number), props: { [string]: any })
	local frame = Kit.make("Frame", {
		BackgroundColor3 = C.SapphireDark,
		Parent = parent,
	}, { Kit.corner(10), Kit.stroke(C.Sapphire, 1.5) })
	for k, v in props do
		(frame :: any)[k] = v
	end

	Kit.label("✉ INVITE A FRIEND", {
		Size = UDim2.new(1, -110, 0, 26),
		Position = UDim2.fromOffset(10, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		Font = Kit.TitleFont,
		MaxTextSize = 20,
		Parent = frame,
	})
	local list = Kit.make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 38),
		Size = UDim2.new(1, -16, 1, -46),
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = frame,
	}, { Kit.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local empty = Kit.label("Nobody else is in this server yet. Tell your friends to join, then press ↻.", {
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 50),
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(170, 180, 210),
		MaxTextSize = 16,
		Visible = false,
		Parent = frame,
	})

	local loading = false
	local function refresh()
		if loading then
			return
		end
		loading = true
		local result = ctx.Remotes.PvP:InvokeServer("Players")
		loading = false
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local players = result and result.players or {}
		empty.Visible = #players == 0
		for i, p in players do
			local row = Kit.make("Frame", {
				BackgroundColor3 = if i % 2 == 0 then C.Panel else C.PanelLight,
				Size = UDim2.new(1, -8, 0, 40),
				LayoutOrder = i,
				Parent = list,
			}, { Kit.corner(8) })
			Kit.label(p.Name .. (if p.Busy then "  ·  at a table" else ""), {
				Size = UDim2.new(1, -120, 1, -8),
				Position = UDim2.fromOffset(10, 4),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if p.Busy then Color3.fromRGB(170, 180, 210) else C.White,
				MaxTextSize = 18,
				Parent = row,
			})
			local btn
			btn = Kit.button("INVITE", Color3.fromRGB(30, 140, 70), function()
				local gameName, stake = getChoice()
				Kit.setEnabled(btn, false)
				local res = ctx.Remotes.PvP:InvokeServer("Invite", gameName, stake, p.UserId)
				if res and res.ok then
					btn.Text = "SENT ✓"
					ctx.HUD:Toast(res.message, "info")
				else
					Kit.setEnabled(btn, true)
					ctx.HUD:Toast(if res then res.message else "Couldn't send invite", "error")
					Sounds.Play("Lose")
				end
			end, {
				Size = UDim2.fromOffset(100, 32),
				Position = UDim2.new(1, -106, 0, 4),
				Parent = row,
			})
		end
	end

	Kit.button("↻", C.Sapphire, function()
		task.spawn(refresh)
	end, {
		Size = UDim2.fromOffset(36, 28),
		Position = UDim2.new(1, -44, 0, 6),
		Parent = frame,
	})

	return {
		Frame = frame,
		Refresh = function()
			task.spawn(refresh)
		end,
	}
end

return InviteList
