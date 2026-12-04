-- Reads the local player's equipped cosmetics (mirrored by the server into the
-- TitleId / CardBack / Felt attributes) and turns them into colours.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local C = Config.Colors
local player = Players.LocalPlayer

local Cosmetics = {}

local DEFAULT_BACK = {
	Colors = ColorSequence.new(C.Sapphire, C.SapphireDark),
	Accent = C.Gold,
	Icon = "💎",
}
local DEFAULT_FELT = { Color = C.Felt, Rail = Color3.fromRGB(90, 50, 25) }

local function equipped(attribute: string, category: string)
	local id = player:GetAttribute(attribute)
	local item = type(id) == "string" and Config.ShopById[id]
	if item and item.Category == category then
		return item
	end
	return nil
end

function Cosmetics.CardBack()
	return equipped("CardBack", "CardBack") or DEFAULT_BACK
end

function Cosmetics.Felt()
	return equipped("Felt", "Felt") or DEFAULT_FELT
end

-- The equipped title item (with .Text and .Color), or nil.
function Cosmetics.Title(titleId: any?)
	local id = if titleId ~= nil then titleId else player:GetAttribute("TitleId")
	local item = type(id) == "string" and Config.ShopById[id]
	return if item and item.Category == "Title" then item else nil
end

-- Call `callback` whenever the player changes card back, felt or title.
function Cosmetics.OnChanged(callback: () -> ())
	for _, attribute in { "CardBack", "Felt", "TitleId" } do
		player:GetAttributeChangedSignal(attribute):Connect(callback)
	end
end

return Cosmetics
