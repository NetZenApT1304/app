-- Sapphire Nights: every number the games run on lives here.
-- Chips are free, play-only money. Never sell them for Robux or let
-- them be traded for anything of value (see README).

local Config = {}

Config.GameName = "Sapphire Nights"

-- Palette
Config.Colors = {
	Sapphire = Color3.fromRGB(15, 82, 186),
	SapphireLight = Color3.fromRGB(80, 150, 255),
	SapphireDark = Color3.fromRGB(8, 22, 58),
	Gold = Color3.fromRGB(240, 190, 70),
	Felt = Color3.fromRGB(10, 90, 60),
	Red = Color3.fromRGB(200, 30, 45),
	Black = Color3.fromRGB(20, 20, 24),
	White = Color3.fromRGB(245, 245, 250),
	Panel = Color3.fromRGB(14, 20, 40),
	PanelLight = Color3.fromRGB(28, 40, 75),
}

-- Economy
Config.StartingChips = 50
Config.DailyBonus = 10
Config.DailyBonusCooldown = 20 * 60 * 60 -- seconds
Config.BrokeRefillBelow = 5 -- if a player drops below this...
Config.BrokeRefillAmount = 10 -- ...they can claim this once per cooldown
Config.BrokeRefillCooldown = 10 * 60
Config.DataStoreName = "SapphireCasino_v1" -- save names: never rename, or everyone's chips reset
Config.AutosaveInterval = 120

-- Slots: 3 reels, each symbol drawn independently by weight.
-- With these numbers the machine returns about 94% of what is bet.
Config.Slots = {
	MinBet = 1,
	MaxBet = 1000,
	SpinCooldown = 1.2,
	Symbols = {
		{ Id = "Cherry", Icon = "🍒", Weight = 30, Three = 8 },
		{ Id = "Lemon", Icon = "🍋", Weight = 25, Three = 15 },
		{ Id = "Bell", Icon = "🔔", Weight = 18, Three = 25 },
		{ Id = "Bar", Icon = "BAR", Weight = 14, Three = 50, Pair = 1 },
		{ Id = "Seven", Icon = "7", Weight = 8, Three = 100, Pair = 2 },
		{ Id = "Sapphire", Icon = "💎", Weight = 5, Three = 300, Pair = 4 },
	},
}

-- Blackjack: 6-deck shoe, dealer stands on soft 17, blackjack pays 3:2.
Config.Blackjack = {
	MinBet = 5,
	MaxBet = 5000,
	Decks = 6,
	ReshuffleBelow = 60, -- cards left in the shoe
}

-- Roulette: single-zero (European) wheel.
Config.Roulette = {
	MinChip = 1,
	MaxTotalBet = 10000,
	SpinCooldown = 2,
	RedNumbers = { 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 },
}

-- Electric horse racing
-- Texas Hold'em against three house players, fixed-limit.
-- Everyone antes the stake; bets are 1x the stake before the turn and 2x
-- after it, with at most 3 raises a street. That caps a hand at 25x the stake.
Config.Poker = {
	Stakes = { 1, 2, 5, 10, 25, 50, 100, 250, 500 },
	VIPStakes = { 1000, 2500 },
	BankrollMultiple = 25, -- chips needed to sit down, as a multiple of the stake
	RaiseCap = 3,
	BotThinkTime = 0.7, -- seconds between bot actions on screen
	Bots = {
		{ Name = "Lucky Lou", Avatar = "🤠", Aggression = 0.6, Looseness = 0.55, Bluff = 0.08 },
		{ Name = "Diamond Dana", Avatar = "💃", Aggression = 0.85, Looseness = 0.4, Bluff = 0.12 },
		{ Name = "Old Sal", Avatar = "🧔", Aggression = 0.35, Looseness = 0.3, Bluff = 0.03 },
	},
}

-- Plinko: the ball bounces left or right at each of 12 rows (50/50), so it
-- lands in one of 13 slots. Every risk level returns about 96%.
Config.Plinko = {
	MinBet = 1,
	MaxBet = 1000,
	Rows = 12,
	DropCooldown = 0.25, -- seconds between balls
	Multipliers = {
		Low = { 9, 3, 1.6, 1.3, 1.1, 0.9, 0.6, 0.9, 1.1, 1.3, 1.6, 3, 9 },
		Medium = { 33, 11, 4, 2, 1.1, 0.5, 0.35, 0.5, 1.1, 2, 4, 11, 33 },
		High = { 170, 24, 8, 2, 0.6, 0.2, 0.2, 0.2, 0.6, 2, 8, 24, 170 },
	},
}

-- Higher or Lower: guess whether the next card is higher-or-same or
-- lower-or-same (ace low, king high). Each right guess multiplies your pot by
-- Edge / chance, so every guess returns 97%. Cash out whenever you like.
Config.HiLo = {
	MinBet = 1,
	MaxBet = 1000,
	Edge = 0.97,
	MaxMultiplier = 1000, -- the pot cashes out automatically at this many times the bet
}

-- Mines: a 5x5 grid hides some mines. Every safe tile you flip raises your
-- multiplier; hit a mine and the bet is lost. Returns 97% at every step.
Config.Mines = {
	MinBet = 1,
	MaxBet = 1000,
	Tiles = 25,
	MinMines = 1,
	MaxMines = 24,
	DefaultMines = 3,
	Edge = 0.97,
	MaxMultiplier = 5000,
}

-- Player vs player: real-player Hold'em tables and Blackjack Duels.
-- Chips just move between players: there's no house cut.
Config.PvP = {
	StartDelay = 5, -- seconds between enough players sitting down and the first deal
	ResultsTime = 6, -- seconds the result stays up before the next hand
	InviteTimeout = 30,
	InviteCooldown = 3, -- seconds between invites from one player
	Poker = {
		Name = "Hold'em vs Players",
		Stakes = { 1, 2, 5, 10, 25, 50, 100, 250, 500 },
		MaxPlayers = 4,
		TurnTime = 20, -- seconds to act before you auto check / fold
	},
	Duel = {
		Name = "Blackjack Duel",
		Stakes = { 1, 2, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000 },
		TurnTime = 25, -- seconds per round to hit or stand before you auto-stand
	},
}

Config.Racing = {
	MinBet = 1,
	MaxBet = 5000,
	BettingTime = 30,
	RaceTime = 18, -- roughly how long the winner takes
	ResultsTime = 8,
	HouseCut = 0.08, -- payouts are 92% of fair odds
	Horses = {
		{ Name = "Blue Lightning", Color = Color3.fromRGB(40, 110, 255) },
		{ Name = "Neon Nugget", Color = Color3.fromRGB(255, 200, 40) },
		{ Name = "Ruby Rocket", Color = Color3.fromRGB(220, 40, 60) },
		{ Name = "Emerald Volt", Color = Color3.fromRGB(40, 200, 100) },
		{ Name = "Violet Voltage", Color = Color3.fromRGB(160, 70, 230) },
		{ Name = "Silver Spark", Color = Color3.fromRGB(200, 205, 215) },
	},
}

-- Leaderboards (global, saved across all servers)
Config.Leaderboards = {
	ChipsStore = "SapphireCasino_TopChips_v1",
	BiggestWinStore = "SapphireCasino_TopWins_v1",
	Size = 10,
	RefreshInterval = 60, -- seconds between refreshes of the global boards
}

-- Sound effects. These default to sounds that ship inside Roblox itself
-- (rbxasset://sounds/...), so they work without uploading anything.
-- To use better ones, find sounds in the Creator Store (Toolbox > Audio),
-- copy each asset ID, and paste it in as "rbxassetid://123456789".
-- An empty Id turns that sound off.
Config.Sounds = {
	Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.35 },
	Chip = { Id = "rbxasset://sounds/button.wav", Volume = 0.5, Speed = 1.2 },
	ReelTick = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.2, Speed = 1.7 },
	ReelStop = { Id = "rbxasset://sounds/snap.wav", Volume = 0.6 },
	Card = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.45, Speed = 1.5 },
	BallTick = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.25, Speed = 2.4 },
	Win = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.7, Speed = 1.2 },
	BigWin = { Id = "rbxasset://sounds/victory.wav", Volume = 0.8 },
	Lose = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, Speed = 0.55 },
	Coins = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Speed = 1.5 },
	RaceStart = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 1, Speed = 0.8 },
	RaceFinish = { Id = "rbxasset://sounds/victory.wav", Volume = 1 },
	-- Background lounge music. Paste a music asset ID here to turn it on.
	Music = { Id = "", Volume = 0.2 },
}

-- Shop: cosmetics bought with chips. Prices are in chips.
-- Category is "Title" (shown next to your name), "CardBack" (face-down cards) or "Felt" (your table cloth).
-- Chip items stay chips-only. Robux is only for the Exclusive items below, which are
-- purely cosmetic. Never sell chips, odds, bet limits or VIP for Robux (see README).
local function seq(...: Color3): ColorSequence
	local colors = { ... }
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(keys)
end

Config.Shop = {
	-- Shop tabs. "Exclusive" isn't a category: it lists the Robux-only items.
	Categories = { "Title", "CardBack", "Felt", "Pass", "Exclusive" },
	Items = {
		-- Titles
		{ Id = "title_rookie", Category = "Title", Name = "Lucky Rookie", Price = 100, Text = "Lucky Rookie", Color = Color3.fromRGB(200, 230, 255) },
		{ Id = "title_regular", Category = "Title", Name = "Strip Regular", Price = 400, Text = "Strip Regular", Color = Color3.fromRGB(120, 255, 160) },
		{ Id = "title_shark", Category = "Title", Name = "Card Shark", Price = 1500, Text = "🦈 Card Shark", Color = Color3.fromRGB(80, 170, 255) },
		{ Id = "title_roller", Category = "Title", Name = "High Roller", Price = 5000, Text = "💰 High Roller", Color = Color3.fromRGB(255, 205, 70) },
		{ Id = "title_legend", Category = "Title", Name = "Jackpot Legend", Price = 20000, Text = "🎰 Jackpot Legend", Color = Color3.fromRGB(255, 90, 200) },
		{ Id = "title_royalty", Category = "Title", Name = "Sapphire Royalty", Price = 100000, Text = "👑 Sapphire Royalty", Color = Color3.fromRGB(90, 160, 255) },

		-- Card backs: the face-down cards in blackjack and poker
		{ Id = "back_ruby", Category = "CardBack", Name = "Ruby Royale", Price = 250, Colors = seq(Color3.fromRGB(200, 25, 50), Color3.fromRGB(110, 0, 25)), Accent = Color3.fromRGB(255, 200, 200), Icon = "♥" },
		{ Id = "back_emerald", Category = "CardBack", Name = "Emerald Luck", Price = 1000, Colors = seq(Color3.fromRGB(20, 170, 90), Color3.fromRGB(5, 80, 45)), Accent = Color3.fromRGB(200, 255, 210), Icon = "🍀" },
		{ Id = "back_gold", Category = "CardBack", Name = "Gold Foil", Price = 3000, Colors = seq(Color3.fromRGB(255, 225, 120), Color3.fromRGB(190, 130, 20)), Accent = Color3.fromRGB(120, 70, 0), Icon = "⭐" },
		{ Id = "back_vegas", Category = "CardBack", Name = "Neon Vegas", Price = 12000, Colors = seq(Color3.fromRGB(255, 60, 200), Color3.fromRGB(60, 140, 255), Color3.fromRGB(255, 220, 60)), Accent = Color3.new(1, 1, 1), Icon = "🎰" },
		{
			Id = "back_diamond",
			Category = "CardBack",
			Name = "Diamond Dust",
			Price = 40000,
			Colors = seq(Color3.fromRGB(230, 245, 255), Color3.fromRGB(120, 190, 255), Color3.fromRGB(200, 160, 255)),
			Accent = Color3.fromRGB(40, 60, 140),
			Icon = "👑",
		},

		-- Table felts: the cloth on your blackjack and poker tables
		{ Id = "felt_midnight", Category = "Felt", Name = "Midnight Blue", Price = 500, Color = Color3.fromRGB(15, 40, 110), Rail = Color3.fromRGB(30, 30, 45) },
		{ Id = "felt_purple", Category = "Felt", Name = "Royal Purple", Price = 2500, Color = Color3.fromRGB(80, 25, 120), Rail = Color3.fromRGB(200, 160, 60) },
		{ Id = "felt_crimson", Category = "Felt", Name = "Crimson Velvet", Price = 8000, Color = Color3.fromRGB(130, 15, 30), Rail = Color3.fromRGB(40, 20, 15) },
		{ Id = "felt_blackgold", Category = "Felt", Name = "Black & Gold", Price = 25000, Color = Color3.fromRGB(22, 22, 26), Rail = Color3.fromRGB(240, 190, 70) },
		{ Id = "felt_neon", Category = "Felt", Name = "Sapphire Neon", Price = 150000, Color = Color3.fromRGB(10, 60, 170), Rail = Color3.fromRGB(80, 220, 255) },

		-- Exclusive: Robux-only cosmetics, sold as Game Passes.
		-- PURELY COSMETIC: they must never give chips, odds, limits or VIP access.
		-- Create a Game Pass for each in Creator Hub (Monetization > Passes),
		-- set its price there, and paste its ID into GamePassId. RobuxPrice is
		-- only shown until the real price loads. GamePassId = 0 shows "Coming soon".
		{
			Id = "x_back_galaxy",
			Category = "CardBack",
			Exclusive = true,
			Name = "Midnight Galaxy",
			GamePassId = 0,
			RobuxPrice = 99,
			Colors = seq(Color3.fromRGB(20, 10, 60), Color3.fromRGB(110, 40, 200), Color3.fromRGB(10, 20, 80)),
			Accent = Color3.fromRGB(200, 170, 255),
			Icon = "🌌",
		},
		{
			Id = "x_back_supreme",
			Category = "CardBack",
			Exclusive = true,
			Name = "Sapphire Supreme",
			GamePassId = 0,
			RobuxPrice = 149,
			Colors = seq(Color3.fromRGB(0, 40, 140), Color3.fromRGB(90, 200, 255), Color3.fromRGB(0, 40, 140)),
			Accent = Color3.fromRGB(255, 215, 90),
			Icon = "💠",
		},
		{
			Id = "x_back_inferno",
			Category = "CardBack",
			Exclusive = true,
			Name = "Royal Inferno",
			GamePassId = 0,
			RobuxPrice = 199,
			Colors = seq(Color3.fromRGB(255, 200, 40), Color3.fromRGB(230, 60, 20), Color3.fromRGB(90, 0, 10)),
			Accent = Color3.fromRGB(255, 245, 200),
			Icon = "🔥",
		},
		{ Id = "x_felt_ice", Category = "Felt", Exclusive = true, Name = "Diamond Ice", GamePassId = 0, RobuxPrice = 99, Color = Color3.fromRGB(90, 170, 210), Rail = Color3.fromRGB(235, 245, 255) },
		{ Id = "x_felt_galaxy", Category = "Felt", Exclusive = true, Name = "Galaxy Velvet", GamePassId = 0, RobuxPrice = 149, Color = Color3.fromRGB(45, 15, 90), Rail = Color3.fromRGB(200, 120, 255) },
		{ Id = "x_felt_rose", Category = "Felt", Exclusive = true, Name = "Rose Gold", GamePassId = 0, RobuxPrice = 199, Color = Color3.fromRGB(150, 70, 80), Rail = Color3.fromRGB(240, 190, 160) },

		-- Passes (bought once, always active)
		{
			Id = "vip_lounge",
			Category = "Pass",
			Name = "VIP Lounge Pass",
			Price = 10000,
			Description = "Lifetime entry to the VIP Lounge: Diamond slots (max bet 10K), high-limit blackjack (max bet 50K), a high-stakes poker table and 50 free chips a day at the VIP bar.",
		},
	},
}

-- VIP Lounge (unlocked by the pass above)
Config.VIP = {
	PassId = "vip_lounge",
	DailyBonus = 50,
	DailyBonusCooldown = 20 * 60 * 60,
	SlotsMaxBet = 10000,
	BlackjackMaxBet = 50000,
}

-- Quick lookup by id
Config.ShopById = {}
for _, item in Config.Shop.Items do
	Config.ShopById[item.Id] = item
end

return Config
