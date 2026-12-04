-- Sapphire Boutique window: browse titles, card backs, table felts and the
-- VIP pass, buy them with chips and equip / unequip what you own.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local Cards = require(script.Parent.Cards)

local C = Kit.Colors
local SHOP = Config.Shop

local TAB_LABELS = { Title = "🏷 TITLES", CardBack = "🂠 BACKS", Felt = "🟩 FELTS", Pass = "⭐ VIP", Exclusive = "💠 EXCLUSIVE" }
local EXCLUSIVE_MESSAGE = "Robux-only card backs and felts. Just for looks: they never give chips or change any game."
local ROBUX_GREEN = Color3.fromRGB(0, 160, 90)
local EXCLUSIVE_GLOW = Color3.fromRGB(110, 220, 255)

-- Which tab an item is listed under
local function tabOf(item): string
	return if item.Exclusive then "Exclusive" else item.Category
end
local DEFAULT_MESSAGE = "Spend your chips on style. Everything here is cosmetic."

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
		message.Text = if tab == "Exclusive" then EXCLUSIVE_MESSAGE else DEFAULT_MESSAGE
		for _, item in SHOP.Items do
			if tabOf(item) == tab and item.Description then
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
		elseif item.Category == "CardBack" then
			-- Two fanned cards wearing this back
			for i = 0, 1 do
				local cardFrame = Kit.make("Frame", {
					Size = UDim2.fromOffset(34, 48),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, (i - 0.5) * 22, 0.5, 0),
					Rotation = (i - 0.5) * 16,
					Parent = box,
				}, { Kit.corner(5) })
				Cards.paintBack(cardFrame, item, 18)
			end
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
		elseif item.Category == "Felt" then
			box.BackgroundColor3 = item.Rail
			local cloth = Kit.make("Frame", {
				BackgroundColor3 = item.Color,
				Size = UDim2.new(1, -12, 1, -12),
				Position = UDim2.fromOffset(6, 6),
				Parent = box,
			}, { Kit.corner(20) })
			for i, rank in { "A", "K" } do
				Cards.make({ Rank = rank, Suit = "♠" }, cloth, i, Vector2.new(22, 30)).Position = UDim2.new(0.5, (i - 1.5) * 26 - 11, 0.5, -15)
			end
		end
	end

	-- Real Game Pass prices, fetched from Roblox when the shop opens
	local robuxPrices: { [number]: number } = {}
	local function fetchPrices()
		for _, item in SHOP.Items do
			local passId = item.Exclusive and item.GamePassId
			if type(passId) == "number" and passId > 0 and not robuxPrices[passId] then
				local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, passId, Enum.InfoType.GamePass)
				if ok and info and type(info.PriceInRobux) == "number" then
					robuxPrices[passId] = info.PriceInRobux
				end
			end
		end
	end

	local function exclusiveCard(item, order: number)
		local isOwned = owned[item.Id] == true
		local isEquipped = equipped[item.Category] == item.Id
		local passId = item.GamePassId or 0
		local price = robuxPrices[passId] or item.RobuxPrice or 0

		local frame = Kit.make("Frame", {
			BackgroundColor3 = Color3.fromRGB(18, 22, 50),
			LayoutOrder = order,
			Parent = grid,
		}, {
			Kit.corner(10),
			Kit.stroke(if isEquipped then C.Gold else EXCLUSIVE_GLOW, if isEquipped then 3 else 2),
			Kit.padding(8),
		})
		Kit.label("💠 " .. item.Name, { Size = UDim2.new(1, 0, 0, 22), TextColor3 = EXCLUSIVE_GLOW, MaxTextSize = 18, Parent = frame })
		preview(item, frame)
		Kit.label(if isOwned then "OWNED" else (if item.Category == "Felt" then "Table felt" else "Card back") .. "  ·  R$ " .. price, {
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(0, 86),
			TextColor3 = if isOwned then Color3.fromRGB(120, 255, 140) else C.White,
			MaxTextSize = 17,
			Parent = frame,
		})

		local text, color, onClick
		if isEquipped then
			text, color = "EQUIPPED ✓", C.Gold
			onClick = function()
				task.spawn(call, "Unequip", item.Category)
			end
		elseif isOwned then
			text, color = "EQUIP", C.Sapphire
			onClick = function()
				task.spawn(call, "Equip", item.Id)
			end
		elseif passId > 0 then
			text, color = "BUY  R$ " .. price, ROBUX_GREEN
			onClick = function()
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, passId)
			end
		else
			text, color = "COMING SOON", Color3.fromRGB(80, 80, 100)
			onClick = function()
				message.TextColor3 = C.SapphireLight
				message.Text = "This item isn't on sale yet."
			end
		end
		Kit.button(text, color, onClick, {
			Size = UDim2.new(1, 0, 0, 36),
			Position = UDim2.fromOffset(0, 112),
			TextColor3 = if isEquipped then C.Black else C.White,
			Font = Kit.TitleFont,
			Parent = frame,
		})
	end

	local function card(item, order: number)
		if item.Exclusive then
			exclusiveCard(item, order)
			return
		end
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
				message.Text = "You're a VIP! Open the VIP Lounge from the main menu."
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
			if tabOf(item) == tab then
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

	-- After a Robux purchase, the server grants the item; refresh to show it
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, _passId, purchased)
		if who == Players.LocalPlayer and purchased then
			task.wait(1)
			call("List")
		end
	end)

	-- Prices turn gold / grey as your balance changes
	Players.LocalPlayer:GetAttributeChangedSignal("Chips"):Connect(function()
		if panel.Frame.Visible and not busy then
			render()
		end
	end)

	return {
		Panel = panel,
		Open = function(wanted: string?)
			if type(wanted) == "string" and table.find(SHOP.Categories, wanted) then
				tab = wanted -- e.g. the VIP Lounge tile opens straight onto the pass
			end
			tabMessage()
			task.spawn(function()
				fetchPrices()
				call("List")
			end)
		end,
		Busy = function()
			return busy
		end,
	}
end

return ShopUI
