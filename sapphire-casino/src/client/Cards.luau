-- Playing card visuals shared by blackjack and poker.
-- A card is { Rank = "A", Suit = "♠" }; Rank "?" draws the equipped card back.
local Kit = require(script.Parent.UIKit)
local Cosmetics = require(script.Parent.Cosmetics)

local C = Kit.Colors

local Cards = {}

-- Paint a frame as the back of a card, using an item's Colors / Accent / Icon.
function Cards.paintBack(frame: Frame, back, iconSize: number?)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	Kit.make("UIGradient", { Color = back.Colors, Rotation = 45, Parent = frame })
	Kit.stroke(back.Accent, 2).Parent = frame
	Kit.label(back.Icon, {
		Size = UDim2.new(1, -8, 1, -8),
		Position = UDim2.fromOffset(4, 4),
		TextColor3 = back.Accent,
		Font = Kit.TitleFont,
		MaxTextSize = iconSize or 30,
		Parent = frame,
	})
end

-- Make one card. `size` defaults to a standard 62x88 card.
function Cards.make(card, parent: Instance, order: number?, size: Vector2?): Frame
	local s = size or Vector2.new(62, 88)
	local frame = Kit.make("Frame", {
		Size = UDim2.fromOffset(s.X, s.Y),
		LayoutOrder = order or 0,
		Parent = parent,
	}, { Kit.corner(math.floor(s.X / 8)) })
	if card.Rank == "?" then
		Cards.paintBack(frame, Cosmetics.CardBack(), math.floor(s.Y / 3))
	else
		local red = card.Suit == "♥" or card.Suit == "♦"
		frame.BackgroundColor3 = C.White
		Kit.stroke(Color3.fromRGB(180, 180, 190), 2).Parent = frame
		Kit.label(card.Rank .. "\n" .. card.Suit, {
			Size = UDim2.new(1, -6, 1, -6),
			Position = UDim2.fromOffset(3, 3),
			Font = Kit.TitleFont,
			TextColor3 = if red then C.Red else C.Black,
			MaxTextSize = math.floor(s.Y / 3),
			Parent = frame,
		})
	end
	return frame
end

return Cards
