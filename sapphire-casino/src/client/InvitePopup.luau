-- Invite cards that slide in on the right when someone invites you to a
-- PvP table, with ACCEPT / DECLINE and a countdown bar.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors

local InvitePopup = {}

function InvitePopup.new(ctx)
	local stack = Kit.make("Frame", {
		Name = "Invites",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 100),
		Size = UDim2.fromOffset(340, 420),
		Parent = ctx.Gui,
	}, { Kit.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local count = 0

	local function show(info)
		count += 1
		Sounds.Play("Coins")
		local card = Kit.make("Frame", {
			BackgroundColor3 = C.Panel,
			Size = UDim2.fromOffset(340, 132),
			LayoutOrder = count,
			Parent = stack,
		}, { Kit.corner(12), Kit.stroke(C.Gold, 2) })
		local headshot = Kit.make("ImageLabel", {
			BackgroundColor3 = C.SapphireDark,
			Size = UDim2.fromOffset(44, 44),
			Position = UDim2.fromOffset(10, 10),
			Parent = card,
		}, { Kit.corner(22) })
		task.spawn(function()
			local ok, image = pcall(function()
				return Players:GetUserThumbnailAsync(info.FromUserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok then
				headshot.Image = image
			end
		end)
		Kit.label("⚔ " .. info.From .. " invites you!", {
			Size = UDim2.new(1, -72, 0, 22),
			Position = UDim2.fromOffset(62, 10),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.Gold,
			Font = Kit.TitleFont,
			MaxTextSize = 18,
			Parent = card,
		})
		Kit.label(info.GameName .. "  ·  stake 💎" .. Util.FormatChips(info.Stake), {
			Size = UDim2.new(1, -72, 0, 18),
			Position = UDim2.fromOffset(62, 34),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 15,
			Parent = card,
		})

		local closed = false
		local function dismiss()
			if closed then
				return
			end
			closed = true
			card:Destroy()
		end
		local function respond(accept: boolean)
			if closed then
				return
			end
			dismiss()
			local res = ctx.Remotes.PvP:InvokeServer("Respond", info.Id, accept)
			if accept then
				if res and res.ok then
					ctx.HUD:Toast(res.message or "Joined!", "win")
				else
					ctx.HUD:Toast(if res then res.message else "Couldn't join", "error")
				end
			end
		end
		Kit.button("ACCEPT", Color3.fromRGB(30, 140, 70), function()
			task.spawn(respond, true)
		end, { Size = UDim2.new(0.5, -15, 0, 38), Position = UDim2.fromOffset(10, 66), Font = Kit.TitleFont, Parent = card })
		Kit.button("DECLINE", C.Red, function()
			task.spawn(respond, false)
		end, { Size = UDim2.new(0.5, -15, 0, 38), Position = UDim2.new(0.5, 5, 0, 66), Font = Kit.TitleFont, Parent = card })

		local bar = Kit.make("Frame", {
			BackgroundColor3 = C.Gold,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 10, 1, -16),
			Size = UDim2.new(1, -20, 0, 6),
			Parent = card,
		}, { Kit.corner(3) })
		TweenService:Create(bar, TweenInfo.new(info.Timeout or 30, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 6) }):Play()
		Kit.pop(card)
		task.delay(info.Timeout or 30, dismiss)
	end

	return { Show = show }
end

return InvitePopup
