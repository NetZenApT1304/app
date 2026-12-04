-- The Sapphire Boutique: buy cosmetics with chips, equip them, and show them
-- on the player's character (titles, trails and auras). Purchases are saved
-- with the rest of the player's data in Economy.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local Shop = {}

local COSMETIC = "SapphireCosmetic" -- attribute on everything we add, so we can strip it again

local function mark(inst: Instance): Instance
	inst:SetAttribute(COSMETIC, true)
	return inst
end

local function clear(character: Model)
	for _, d in character:GetDescendants() do
		if d:GetAttribute(COSMETIC) then
			d:Destroy()
		end
	end
end

local function addTitle(item, head: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SapphireTitle"
	gui.Size = UDim2.new(7, 0, 1.1, 0)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = item.Text
	label.TextColor3 = item.Color
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = label
	label.Parent = gui
	mark(gui).Parent = head
end

local function addTrail(item, root: BasePart)
	local a0 = mark(Instance.new("Attachment")) :: Attachment
	a0.Name = "TrailTop"
	a0.Position = Vector3.new(0, 0.9, 0)
	a0.Parent = root
	local a1 = mark(Instance.new("Attachment")) :: Attachment
	a1.Name = "TrailBottom"
	a1.Position = Vector3.new(0, -0.9, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = item.Colors
	trail.Lifetime = 0.7
	trail.LightEmission = 0.8
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	mark(trail).Parent = root
end

local function particles(color: Color3, rate: number, size: number): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Color = ColorSequence.new(color)
	p.LightEmission = 1
	p.Rate = rate
	p.Lifetime = NumberRange.new(1, 2)
	p.Speed = NumberRange.new(0.5, 1.5)
	p.SpreadAngle = Vector2.new(180, 180)
	p.Size = NumberSequence.new(size, 0)
	p.Transparency = NumberSequence.new(0.2, 1)
	return p
end

local function light(color: Color3, range: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = 2
	return l
end

local function addAura(item, root: BasePart)
	local effects: { Instance } = {}
	if item.Effect == "Sparkles" then
		local s = Instance.new("Sparkles")
		s.SparkleColor = item.Color
		table.insert(effects, s)
	elseif item.Effect == "Glow" then
		table.insert(effects, light(item.Color, 12))
		table.insert(effects, particles(item.Color, 12, 0.5))
	elseif item.Effect == "Smoke" then
		local s = Instance.new("Smoke")
		s.Color = item.Color
		s.Opacity = 0.12
		s.RiseVelocity = 2
		s.Size = 2
		table.insert(effects, s)
		table.insert(effects, particles(item.Color, 6, 0.4))
	elseif item.Effect == "Fire" then
		local f = Instance.new("Fire")
		f.Color = item.Color
		f.SecondaryColor = Color3.new(1, 1, 1)
		f.Size = 4
		f.Heat = 6
		table.insert(effects, f)
		table.insert(effects, light(item.Color, 10))
	elseif item.Effect == "Royal" then
		local s = Instance.new("Sparkles")
		s.SparkleColor = Color3.fromRGB(255, 220, 100)
		table.insert(effects, s)
		table.insert(effects, light(item.Color, 16))
		table.insert(effects, particles(item.Color, 25, 0.8))
		table.insert(effects, particles(Color3.fromRGB(255, 220, 100), 10, 0.4))
	end
	for _, e in effects do
		mark(e).Parent = root
	end
end

-- Put the player's equipped cosmetics on their current character.
function Shop.Apply(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local head = character:WaitForChild("Head", 5) :: BasePart?
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not head or not root or character.Parent == nil then
		return
	end
	clear(character)
	local _, equipped = Economy.GetInventory(player)
	for _, id in equipped do
		local item = Config.ShopById[id]
		if item then
			if item.Category == "Title" then
				addTitle(item, head)
			elseif item.Category == "Trail" then
				addTrail(item, root)
			elseif item.Category == "Aura" then
				addAura(item, root)
			end
		end
	end
end

local function state(player: Player, message: string?)
	local owned, equipped = Economy.GetInventory(player)
	return { ok = true, owned = owned, equipped = equipped, balance = Economy.Get(player), message = message }
end

local function fail(message: string)
	return { ok = false, message = message }
end

local actions = {}

function actions.List(player: Player)
	return state(player)
end

function actions.Buy(player: Player, id: any)
	local item = type(id) == "string" and Config.ShopById[id]
	if not item then
		return fail("That item doesn't exist")
	end
	if Economy.Owns(player, item.Id) then
		return fail("You already own " .. item.Name)
	end
	if not Economy.TryDebit(player, item.Price) then
		return fail("You need " .. Util.FormatChips(item.Price - Economy.Get(player)) .. " more chips")
	end
	Economy.Grant(player, item.Id)
	if item.Category == "Pass" then
		return state(player, "Welcome to the club! " .. item.Name .. " unlocked.")
	end
	Economy.SetEquipped(player, item.Category, item.Id) -- wear it straight away
	task.spawn(Shop.Apply, player)
	return state(player, "Bought " .. item.Name .. "!")
end

function actions.Equip(player: Player, id: any)
	local item = type(id) == "string" and Config.ShopById[id]
	if not item or not Economy.Owns(player, item.Id) then
		return fail("You don't own that")
	end
	if item.Category == "Pass" then
		return fail("Passes are always active")
	end
	Economy.SetEquipped(player, item.Category, item.Id)
	task.spawn(Shop.Apply, player)
	return state(player)
end

function actions.Unequip(player: Player, category: any)
	if type(category) ~= "string" or not table.find(Config.Shop.Categories, category) then
		return fail("Unknown category")
	end
	Economy.SetEquipped(player, category, nil)
	task.spawn(Shop.Apply, player)
	return state(player)
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		Shop.Apply(player)
	end)
	if player.Character then
		task.spawn(Shop.Apply, player)
	end
end

function Shop.Init()
	Remotes.Functions.Shop.OnServerInvoke = function(player: Player, action: any, arg: any)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		return handler(player, arg)
	end

	-- Start dressing characters once the player's saved inventory has loaded.
	Economy.Loaded:Connect(watch)
	for _, p in Players:GetPlayers() do
		if Economy.IsReady(p) then
			watch(p)
		end
	end
end

return Shop
