-- The main menu: the casino's home screen. Game tiles open each game's
-- window; the bar along the bottom has free chips, the boutique,
-- leaderboards and sound. It stays behind every window, so closing a game
-- always brings you back here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Kit = require(script.Parent.UIKit)
local Sounds = require(script.Parent.Sounds)
local Cosmetics = require(script.Parent.Cosmetics)

local C = Kit.Colors
local player = Players.LocalPlayer

local DESIGN = Vector2.new(1100, 540) -- size the menu is laid out at, then scaled to fit
local SUITS = { "♠", "♥", "♦", "♣", "💎" }

local MainMenu = {}

local function gradient(parent: Instance, a: Color3, b: Color3, rotation: number?)
	return Kit.make("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rotation or 90, Parent = parent })
end

-- Background: deep blue gradient, drifting card suits and chasing marquee lights.
local function buildBackground(gui: ScreenGui)
	local bg = Kit.make("Frame", {
		Name = "Background",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = gui,
	})
	local grad = Kit.make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(4, 8, 24)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(12, 36, 100)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 8, 24)),
		}),
		Rotation = 90,
		Parent = bg,
	})

	local rng = Random.new()
	local floaters = {}
	for i = 1, 22 do
		local size = rng:NextInteger(28, 90)
		local symbol = SUITS[rng:NextInteger(1, #SUITS)]
		local label = Kit.label(symbol, {
			Size = UDim2.fromOffset(size, size),
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextColor3 = if symbol == "♥" or symbol == "♦" then Color3.fromRGB(255, 90, 110) else C.SapphireLight,
			TextTransparency = rng:NextNumber(0.82, 0.93),
			MaxTextSize = size,
			Parent = bg,
		})
		floaters[i] = {
			Label = label,
			X = rng:NextNumber(),
			Y = rng:NextNumber(),
			Speed = rng:NextNumber(0.008, 0.025),
			Sway = rng:NextNumber(0.005, 0.02),
			Spin = rng:NextNumber(-15, 15),
			Phase = rng:NextNumber(0, math.pi * 2),
		}
	end

	-- Marquee bulbs along the top and bottom edges
	local bulbs = {}
	local function buildBulbs()
		for _, b in bulbs do
			b:Destroy()
		end
		table.clear(bulbs)
		local camera = Workspace.CurrentCamera
		local width = if camera then camera.ViewportSize.X else 1200
		local count = math.floor(width / 30)
		for _, y in { 0, 1 } do
			for i = 0, count do
				local bulb = Kit.make("Frame", {
					AnchorPoint = Vector2.new(0.5, y),
					Position = UDim2.new(i / count, 0, y, if y == 0 then 6 else -6),
					Size = UDim2.fromOffset(10, 10),
					BackgroundColor3 = C.Gold,
					BorderSizePixel = 0,
					Parent = bg,
				}, { Kit.corner(5) })
				table.insert(bulbs, bulb)
			end
		end
	end
	buildBulbs()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(buildBulbs)
	end

	local lastChase = 0
	local chase = 0
	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled then
			return
		end
		local t = os.clock()
		grad.Rotation = 90 + math.sin(t * 0.15) * 25
		for _, f in floaters do
			f.Y -= f.Speed * dt
			if f.Y < -0.1 then
				f.Y = 1.1
				f.X = rng:NextNumber()
			end
			f.Label.Position = UDim2.fromScale(f.X + math.sin(t * 0.6 + f.Phase) * f.Sway, f.Y)
			f.Label.Rotation = math.sin(t * 0.4 + f.Phase) * f.Spin
		end
		if t - lastChase > 0.14 then
			lastChase = t
			chase += 1
			for i, bulb in bulbs do
				local on = (i + chase) % 3 == 0
				bulb.BackgroundTransparency = if on then 0 else 0.7
			end
		end
	end)
end

-- One big game tile: icon, name, tagline, badge and a PLAY pill.
local function tile(parent: Instance, def, order: number, onClick: () -> ())
	local btn = Kit.make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(18) })
	gradient(btn, def.Top, def.Bottom, 90)
	local stroke = Kit.stroke(C.Gold, 2)
	stroke.Transparency = 0.4
	stroke.Parent = btn
	local scale = Kit.make("UIScale", { Parent = btn })

	Kit.label(def.Icon, {
		Size = UDim2.fromOffset(86, 86),
		Position = UDim2.new(0, 14, 0.5, -43),
		MaxTextSize = 70,
		Parent = btn,
	})
	Kit.label(def.Name, {
		Size = UDim2.new(1, -124, 0, 36),
		Position = UDim2.fromOffset(110, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Kit.TitleFont,
		MaxTextSize = 30,
		Parent = btn,
	})
	local tagline = Kit.label(def.Tagline, {
		Size = UDim2.new(1, -124, 0, 36),
		Position = UDim2.fromOffset(110, 58),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(215, 225, 255),
		MaxTextSize = 16,
		Parent = btn,
	})
	local play = Kit.label("PLAY ▶", {
		BackgroundColor3 = C.Gold,
		BackgroundTransparency = 0,
		TextColor3 = C.Black,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(92, 30),
		Font = Kit.TitleFont,
		MaxTextSize = 18,
		Parent = btn,
	})
	Kit.corner(15).Parent = play
	local badge = Kit.label(def.Badge or "", {
		BackgroundColor3 = def.BadgeColor or C.Red,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(78, 24),
		Font = Kit.TitleFont,
		MaxTextSize = 15,
		Visible = def.Badge ~= nil,
		Parent = btn,
	})
	Kit.corner(12).Parent = badge

	btn.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 1.04 }):Play()
		stroke.Transparency = 0
		stroke.Thickness = 3
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 1 }):Play()
		stroke.Transparency = 0.4
		stroke.Thickness = 2
	end)
	btn.Activated:Connect(function()
		Sounds.Play("Click")
		onClick()
	end)

	return { Button = btn, Tagline = tagline, Badge = badge, Play = play }
end

function MainMenu.new(ctx)
	local playerGui = player:WaitForChild("PlayerGui")
	local bgGui = Kit.make("ScreenGui", {
		Name = "SapphireMenuBackground",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 0,
		Parent = playerGui,
	})
	local gui = Kit.make("ScreenGui", {
		Name = "SapphireMenu",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 1,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	buildBackground(bgGui)

	-- Everything is laid out at DESIGN size and scaled to fit the screen
	local content = Kit.make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		Parent = gui,
	})
	local fit = Kit.make("UIScale", { Parent = content })
	local function refit()
		local camera = Workspace.CurrentCamera
		if camera then
			local vp = camera.ViewportSize
			fit.Scale = math.clamp(math.min(vp.X / (DESIGN.X + 40), (vp.Y - 150) / DESIGN.Y), 0.35, 1.3)
		end
	end
	refit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	end

	-- Logo
	local logo = Kit.label("SAPPHIRE CASINO", {
		Size = UDim2.new(1, 0, 0, 64),
		Font = Kit.TitleFont,
		TextColor3 = Color3.new(1, 1, 1),
		MaxTextSize = 64,
		Parent = content,
	})
	Kit.make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)),
			ColorSequenceKeypoint.new(0.5, C.Gold),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 130, 30)),
		}),
		Rotation = 90,
		Parent = logo,
	})
	Kit.make("UIStroke", { Color = Color3.fromRGB(40, 20, 0), Thickness = 3, Parent = logo })
	Kit.label("★  L A S   V E G A S  ★", {
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 64),
		TextColor3 = C.SapphireLight,
		MaxTextSize = 20,
		Parent = content,
	})
	-- A gentle shine on the logo
	task.spawn(function()
		while logo.Parent do
			TweenService:Create(logo, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { TextTransparency = 0.15 }):Play()
			task.wait(1.6)
			TweenService:Create(logo, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { TextTransparency = 0 }):Play()
			task.wait(1.6)
		end
	end)

	-- Game tiles
	local grid = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 100),
		Size = UDim2.new(1, 0, 0, 308),
		Parent = content,
	}, {
		Kit.make("UIGridLayout", {
			CellSize = UDim2.fromOffset(356, 146),
			CellPadding = UDim2.fromOffset(16, 16),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local function isVIP(): boolean
		return player:GetAttribute("VIP") == true
	end

	local defs = {
		{
			Game = "Slots",
			Icon = "🎰",
			Name = "SLOTS",
			Tagline = "Sapphire 7s. Three 💎 pays 300x!",
			Top = Color3.fromRGB(30, 100, 220),
			Bottom = Color3.fromRGB(8, 30, 90),
		},
		{
			Game = "Blackjack",
			Icon = "🃏",
			Name = "BLACKJACK",
			Tagline = "Beat the dealer, or duel a friend to 21.",
			Badge = "👥 PVP",
			BadgeColor = Color3.fromRGB(120, 40, 170),
			Top = Color3.fromRGB(20, 130, 80),
			Bottom = Color3.fromRGB(5, 50, 30),
		},
		{
			Game = "Roulette",
			Icon = "🎡",
			Name = "ROULETTE",
			Tagline = "Single zero wheel. Straight up pays 35 to 1.",
			Top = Color3.fromRGB(190, 30, 50),
			Bottom = Color3.fromRGB(70, 8, 15),
		},
		{
			Game = "Poker",
			Icon = "♠️",
			Name = "TEXAS HOLD'EM",
			Tagline = "Outplay the house sharks or real players.",
			Top = Color3.fromRGB(110, 50, 190),
			Bottom = Color3.fromRGB(35, 12, 70),
			Badge = "👥 PVP",
			BadgeColor = Color3.fromRGB(200, 30, 120),
		},
		{
			Game = "Racing",
			Icon = "🐎",
			Name = "ELECTRIC DERBY",
			Tagline = "Live horse races every minute.",
			Top = Color3.fromRGB(0, 160, 180),
			Bottom = Color3.fromRGB(0, 50, 70),
			Badge = "● LIVE",
			BadgeColor = Color3.fromRGB(220, 30, 60),
		},
		{
			Game = "VIP",
			Icon = "⭐",
			Name = "VIP LOUNGE",
			Tagline = "High limits, high stakes and free drinks.",
			Top = Color3.fromRGB(215, 160, 40),
			Bottom = Color3.fromRGB(90, 55, 10),
			Badge = "🔒 PASS",
			BadgeColor = Color3.fromRGB(30, 30, 35),
		},
	}
	local tiles = {}
	for i, def in defs do
		tiles[def.Game] = tile(grid, def, i, function()
			if def.Game == "VIP" and not isVIP() then
				ctx.OpenGame("Shop", "Pass") -- straight to the pass
				ctx.HUD:Toast("The VIP Lounge needs a VIP Lounge Pass from the Boutique.", "info")
			elseif def.Game == "Blackjack" or def.Game == "Poker" then
				ctx.OpenGame("Mode", def.Game) -- vs the house, or vs players
			else
				ctx.OpenGame(def.Game)
			end
		end)
	end

	-- VIP tile shows whether you're in
	local function refreshVIP()
		local vip = isVIP()
		local t = tiles.VIP
		t.Badge.Text = if vip then "OPEN" else "🔒 PASS"
		t.Badge.BackgroundColor3 = if vip then Color3.fromRGB(30, 140, 70) else Color3.fromRGB(30, 30, 35)
		t.Play.Text = if vip then "ENTER ▶" else "UNLOCK"
		t.Tagline.Text = if vip
			then "Welcome back. Diamond slots, high limit tables and free drinks."
			else "Unlock with a VIP Lounge Pass (" .. Util.FormatChips(Config.ShopById[Config.VIP.PassId].Price) .. " chips)."
	end
	player:GetAttributeChangedSignal("VIP"):Connect(refreshVIP)
	refreshVIP()

	-- Derby tile counts down to the next race
	local race = { Phase = nil, EndsAt = 0 }
	ctx.Remotes.RaceState.OnClientEvent:Connect(function(s)
		race.Phase = s.Phase
		race.EndsAt = os.clock() + (s.TimeLeft or 0)
	end)
	task.spawn(function()
		local s = ctx.Remotes.GetState:InvokeServer("Race")
		if s then
			race.Phase = s.Phase
			race.EndsAt = os.clock() + (s.TimeLeft or 0)
		end
		while gui.Parent do
			local left = math.max(0, math.ceil(race.EndsAt - os.clock()))
			local t = tiles.Racing
			if race.Phase == "Betting" then
				t.Tagline.Text = string.format("Betting closes in %ds. Pick your horse!", left)
			elseif race.Phase == "Racing" then
				t.Tagline.Text = "And they're off! Race in progress."
			elseif race.Phase == "Results" then
				t.Tagline.Text = "Results are in. Next race opens soon."
			end
			t.Badge.BackgroundTransparency = if os.clock() % 1 < 0.5 then 0 else 0.4
			task.wait(0.5)
		end
	end)

	-- Bottom bar
	local bar = Kit.make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 430),
		Size = UDim2.new(1, 0, 0, 60),
		Parent = content,
	}, {
		Kit.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 16),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function barButton(order: number, text: string, color: Color3, onClick: () -> ()): TextButton
		local b = Kit.button(text, color, onClick, {
			Size = UDim2.fromOffset(254, 60),
			LayoutOrder = order,
			Font = Kit.TitleFont,
			Parent = bar,
		})
		Kit.stroke(C.Gold, 1.5).Parent = b
		return b
	end
	barButton(1, "🎁 FREE CHIPS", Color3.fromRGB(30, 140, 70), function()
		ctx.OpenGame("Cashier")
	end)
	barButton(2, "🛍 BOUTIQUE", Color3.fromRGB(130, 50, 200), function()
		ctx.OpenGame("Shop")
	end)
	barButton(3, "🏆 LEADERBOARDS", C.Sapphire, function()
		ctx.OpenGame("Leaderboard")
	end)
	local soundButton
	soundButton = barButton(4, "🔊 SOUND: ON", Color3.fromRGB(60, 65, 95), function()
		Sounds.SetMuted(not Sounds.IsMuted())
		soundButton.Text = if Sounds.IsMuted() then "🔇 SOUND: OFF" else "🔊 SOUND: ON"
	end)

	Kit.label("Chips are free and just for fun. They can't be bought, traded or cashed out.", {
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 506),
		TextColor3 = Color3.fromRGB(150, 165, 210),
		MaxTextSize = 15,
		Parent = content,
	})

	-- Profile card (top right, mirroring the chip counter on the left)
	local profile = Kit.make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(260, 70),
		BackgroundColor3 = C.Panel,
		Parent = gui,
	}, { Kit.corner(14), Kit.stroke(C.Gold, 2) })
	local headshot = Kit.make("ImageLabel", {
		BackgroundColor3 = C.SapphireDark,
		Size = UDim2.fromOffset(54, 54),
		Position = UDim2.fromOffset(8, 8),
		Parent = profile,
	}, { Kit.corner(27), Kit.stroke(C.SapphireLight, 2) })
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			headshot.Image = image
		end
	end)
	Kit.label(player.DisplayName, {
		Size = UDim2.new(1, -80, 0, 24),
		Position = UDim2.fromOffset(72, 10),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Kit.TitleFont,
		MaxTextSize = 22,
		Parent = profile,
	})
	local titleLabel = Kit.label("", {
		Size = UDim2.new(1, -80, 0, 18),
		Position = UDim2.fromOffset(72, 38),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 16,
		Parent = profile,
	})
	local function refreshProfile()
		local title = Cosmetics.Title()
		local vip = if isVIP() then "⭐ VIP  " else ""
		if title then
			titleLabel.Text = vip .. title.Text
			titleLabel.TextColor3 = title.Color
		else
			titleLabel.Text = vip .. "No title yet"
			titleLabel.TextColor3 = if vip ~= "" then C.Gold else Color3.fromRGB(150, 160, 200)
		end
	end
	Cosmetics.OnChanged(refreshProfile)
	player:GetAttributeChangedSignal("VIP"):Connect(refreshProfile)
	refreshProfile()

	return {
		Gui = gui,
	}
end

return MainMenu
