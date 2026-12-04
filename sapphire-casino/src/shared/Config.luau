-- Sapphire Casino: every number the games run on lives here.
-- Chips are free, play-only money. Never sell them for Robux or let
-- them be traded for anything of value (see README).

local Config = {}

Config.CasinoName = "Sapphire Casino"

-- Palette (shared by the map and the UI)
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
Config.DataStoreName = "SapphireCasino_v1"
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
-- Category is "Title" (text over your head), "Trail" (follows you) or "Aura" (effects around you).
-- Keep the shop chips-only: never sell chips or these items for Robux (see README).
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
	Categories = { "Title", "Trail", "Aura", "Pass" },
	Items = {
		-- Titles
		{ Id = "title_rookie", Category = "Title", Name = "Lucky Rookie", Price = 100, Text = "Lucky Rookie", Color = Color3.fromRGB(200, 230, 255) },
		{ Id = "title_regular", Category = "Title", Name = "Strip Regular", Price = 400, Text = "Strip Regular", Color = Color3.fromRGB(120, 255, 160) },
		{ Id = "title_shark", Category = "Title", Name = "Card Shark", Price = 1500, Text = "🦈 Card Shark", Color = Color3.fromRGB(80, 170, 255) },
		{ Id = "title_roller", Category = "Title", Name = "High Roller", Price = 5000, Text = "💰 High Roller", Color = Color3.fromRGB(255, 205, 70) },
		{ Id = "title_legend", Category = "Title", Name = "Jackpot Legend", Price = 20000, Text = "🎰 Jackpot Legend", Color = Color3.fromRGB(255, 90, 200) },
		{ Id = "title_royalty", Category = "Title", Name = "Sapphire Royalty", Price = 100000, Text = "👑 Sapphire Royalty", Color = Color3.fromRGB(90, 160, 255) },

		-- Trails
		{ Id = "trail_blue", Category = "Trail", Name = "Neon Blue", Price = 250, Colors = seq(Color3.fromRGB(40, 120, 255)) },
		{ Id = "trail_ruby", Category = "Trail", Name = "Ruby Streak", Price = 1000, Colors = seq(Color3.fromRGB(255, 40, 70), Color3.fromRGB(120, 0, 30)) },
		{ Id = "trail_gold", Category = "Trail", Name = "Gold Rush", Price = 3000, Colors = seq(Color3.fromRGB(255, 230, 120), Color3.fromRGB(200, 140, 20)) },
		{ Id = "trail_vegas", Category = "Trail", Name = "Vegas Lights", Price = 12000, Colors = seq(Color3.fromRGB(255, 60, 200), Color3.fromRGB(60, 140, 255), Color3.fromRGB(255, 220, 60)) },
		{
			Id = "trail_rainbow",
			Category = "Trail",
			Name = "Rainbow Jackpot",
			Price = 40000,
			Colors = seq(
				Color3.fromRGB(255, 60, 60),
				Color3.fromRGB(255, 180, 40),
				Color3.fromRGB(255, 255, 60),
				Color3.fromRGB(60, 220, 90),
				Color3.fromRGB(60, 140, 255),
				Color3.fromRGB(170, 70, 255)
			),
		},

		-- Auras
		{ Id = "aura_sparkle", Category = "Aura", Name = "Lucky Sparkles", Price = 500, Effect = "Sparkles", Color = Color3.fromRGB(255, 230, 120) },
		{ Id = "aura_glow", Category = "Aura", Name = "Sapphire Glow", Price = 2500, Effect = "Glow", Color = Color3.fromRGB(60, 140, 255) },
		{ Id = "aura_smoke", Category = "Aura", Name = "Golden Haze", Price = 8000, Effect = "Smoke", Color = Color3.fromRGB(255, 210, 90) },
		{ Id = "aura_fire", Category = "Aura", Name = "Blue Flames", Price = 25000, Effect = "Fire", Color = Color3.fromRGB(60, 150, 255) },
		{ Id = "aura_royal", Category = "Aura", Name = "Royal Radiance", Price = 150000, Effect = "Royal", Color = Color3.fromRGB(170, 90, 255) },

		-- Passes (bought once, always active)
		{
			Id = "vip_lounge",
			Category = "Pass",
			Name = "VIP Lounge Pass",
			Price = 10000,
			Description = "Lifetime entry to the VIP Lounge: Diamond slots (max bet 10K), a high-limit blackjack table (max bet 50K) and 50 free chips a day at the VIP bar.",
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
