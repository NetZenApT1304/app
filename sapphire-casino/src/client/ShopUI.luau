-- Sapphire Boutique window: browse titles, trails and auras, buy them with
-- chips and equip / unequip what you own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)

local C = Kit.Colors
local SHOP = Config.Shop

local TAB_LABELS = { Title = "🏷 TITLES", Trail = "✨ TRAILS", Aura = "🔥 AURAS", Pass = "⭐ VIP" }
local DEFAULT_MESSAGE = "Spend your chips on style. Everything here is cosmetic."
local AURA_ICONS = { Sparkles = "✨", Glow = "💡", Smoke = "🌫", Fire = "🔥", Royal = "👑" }

local ShopUI = {}

function ShopUI.new(ctx)
	local panel = Kit.panel(ctx.Gui, "🛍 SAPPHIRE BOUTIQUE", 700, 540, C.SapphireLight)
	local body = panel.Body
	local tab = SHOP.Categories[1]
	local owned: { [string]: boolean } = {}
	local equipped: { [string]: string } = {}
	local busy = false
	local tabButtons = {}

	local grid = Kit.make("ScrollingFrame", {
		BackgroundColor3 = C.SapphireDark,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -96),
		Position = UDim2.fromOffset(0, 54),
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.SapphireLight,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = body,
	}, {
		Kit.corner(12),
		Kit.padding(10),
		Kit.make("UIGridLayout", {
			CellSize = UDim2.fromOffset(200, 168),
			CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local message = Kit.label(DEFAULT_MESSAGE, {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 1, -34),
		TextColor3 = C.SapphireLight,
		MaxTextSize = 18,
		Parent = body,
	})

	local render -- forward declaration

	-- The footer explains the current tab (passes show their description).
	local function tabMessage()
		message.TextColor3 = C.SapphireLight
		message.Text = DEFAULT_MESSAGE
		for _, item in SHOP.Items do
			if item.Category == tab and item.Description then
				message.Text = item.Description
				break
			end
		end
	end

	local function apply(result)
		if result and result.ok then
			owned = result.owned or owned
			equipped = result.equipped or equipped
			if result.message then
				message.TextColor3 = C.Gold
				message.Text = result.message
			end
		else
			message.TextColor3 = Color3.fromRGB(255, 140, 140)
			message.Text = if result then result.message else "Something went wrong"
			Sounds.Play("Lose")
		end
		render()
	end

	local function call(action: string, arg: any)
		if busy then
			return
		end
		busy = true
		local result = ctx.Remotes.Shop:InvokeServer(action, arg)
		busy = false
		if action == "Buy" and result and result.ok then
			Sounds.Play("Coins")
			ctx.HUD:Toast(result.message, "win")
		end
		apply(result)
	end

	-- A little picture of the item at the top of its card.
	local function preview(item, parent: Instance)
		local box = Kit.make("Frame", {
			BackgroundColor3 = C.Black,
			Size = UDim2.new(1, 0, 0, 56),
			Position = UDim2.fromOffset(0, 26),
			Parent = parent,
		}, { Kit.corner(8) })
		if item.Category == "Title" then
			local label = Kit.label(item.Text, {
				Size = UDim2.new(1, -10, 1, -10),
				Position = UDim2.fromOffset(5, 5),
				TextColor3 = item.Color,
				Font = Kit.TitleFont,
				MaxTextSize = 24,
				Parent = box,
			})
			Kit.make("UIStroke", { Thickness = 1.5, Parent = label })
		elseif item.Category == "Trail" then
			local bar = Kit.make("Frame", {
				BackgroundColor3 = C.White,
				Size = UDim2.new(1, -24, 0, 18),
				Position = UDim2.new(0, 12, 0.5, -9),
				Parent = box,
			}, { Kit.corner(9) })
			Kit.make("UIGradient", {
				Color = item.Colors,
				Transparency = NumberSequence.new(0, 0.7),
				Parent = bar,
			})
		elseif item.Category == "Pass" then
			box.BackgroundColor3 = Color3.fromRGB(25, 18, 5)
			Kit.stroke(C.Gold, 2).Parent = box
			Kit.label("⭐ VIP ⭐", {
				Size = UDim2.new(1, -10, 1, -10),
				Position = UDim2.fromOffset(5, 5),
				TextColor3 = C.Gold,
				Font = Kit.TitleFont,
				MaxTextSize = 30,
				Parent = box,
			})
		else
			local orb = Kit.make("Frame", {
				BackgroundColor3 = item.Color,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(44, 44),
				Parent = box,
			}, { Kit.corner(22), Kit.stroke(Color3.new(1, 1, 1), 2) })
			Kit.label(AURA_ICONS[item.Effect] or "✨", { Size = UDim2.fromScale(1, 1), MaxTextSize = 26, Parent = orb })
		end
	end

	local function card(item, order: number)
		local isOwned = owned[item.Id] == true
		local isEquipped = equipped[item.Category] == item.Id
		local chips = Players.LocalPlayer:GetAttribute("Chips") or 0

		local frame = Kit.make("Frame", {
			BackgroundColor3 = C.Panel,
			LayoutOrder = order,
			Parent = grid,
		}, {
			Kit.corner(10),
			Kit.stroke(if isEquipped then C.Gold elseif isOwned then C.SapphireLight else C.PanelLight, if isEquipped then 3 else 1.5),
			Kit.padding(8),
		})
		Kit.label(item.Name, { Size = UDim2.new(1, 0, 0, 22), MaxTextSize = 18, Parent = frame })
		preview(item, frame)
		Kit.label(if isOwned then "OWNED" else "💎 " .. Util.FormatChips(item.Price), {
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(0, 86),
			TextColor3 = if isOwned then Color3.fromRGB(120, 255, 140) elseif chips >= item.Price then C.Gold else Color3.fromRGB(170, 170, 190),
			MaxTextSize = 17,
			Parent = frame,
		})

		local text, color, action, arg
		if item.Category == "Pass" and isOwned then
			text, color, action = "ACTIVE ✓", C.Gold, nil
		elseif isEquipped then
			text, color, action, arg = "EQUIPPED ✓", C.Gold, "Unequip", item.Category
		elseif isOwned then
			text, color, action, arg = "EQUIP", C.Sapphire, "Equip", item.Id
		else
			text = "BUY"
			color = if chips >= item.Price then Color3.fromRGB(30, 140, 70) else Color3.fromRGB(80, 80, 100)
			action, arg = "Buy", item.Id
		end
		Kit.button(text, color, function()
			if action then
				task.spawn(call, action, arg)
			else
				message.TextColor3 = C.Gold
				message.Text = "You're a VIP! Head through the gold door behind the table games."
			end
		end, {
			Size = UDim2.new(1, 0, 0, 36),
			Position = UDim2.fromOffset(0, 112),
			TextColor3 = if isEquipped or (item.Category == "Pass" and isOwned) then C.Black else C.White,
			Font = Kit.TitleFont,
			Parent = frame,
		})
	end

	render = function()
		for key, btn in tabButtons do
			btn.BackgroundTransparency = if key == tab then 0 else 0.55
		end
		for _, child in grid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local order = 0
		for _, item in SHOP.Items do
			if item.Category == tab then
				order += 1
				card(item, order)
			end
		end
	end

	for i, category in SHOP.Categories do
		local count = #SHOP.Categories
		tabButtons[category] = Kit.button(TAB_LABELS[category] or category, C.Sapphire, function()
			tab = category
			tabMessage()
			render()
		end, {
			Size = UDim2.new(1 / count, -6, 0, 42),
			Position = UDim2.new((i - 1) / count, 3, 0, 0),
			Font = Kit.TitleFont,
			Parent = body,
		})
	end
	render()

	-- Prices turn gold / grey as your balance changes
	Players.LocalPlayer:GetAttributeChangedSignal("Chips"):Connect(function()
		if panel.Frame.Visible and not busy then
			render()
		end
	end)

	return {
		Panel = panel,
		Open = function(_source: Instance?, prompt: ProximityPrompt?)
			local wanted = prompt and prompt:GetAttribute("Tab")
			if type(wanted) == "string" and table.find(SHOP.Categories, wanted) then
				tab = wanted -- e.g. the bouncer opens straight onto the VIP pass
			end
			tabMessage()
			task.spawn(call, "List")
		end,
		Busy = function()
			return busy
		end,
	}
end

return ShopUI
