-- Sapphire Nights client entry point. The game is played entirely on screen:
-- a loading screen (ReplicatedFirst), then the main menu, from which each
-- game opens in its own window. Closing a window returns to the menu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remoteFolder = ReplicatedStorage:WaitForChild("Remotes")

local Remotes = {}
for _, name in { "SlotsSpin", "Blackjack", "RouletteSpin", "Poker", "RaceBet", "ClaimBonus", "GetState", "Shop", "PvP", "Plinko", "HiLo", "Mines", "Notify", "RaceState", "RaceProgress", "PvPEvent" } do
	Remotes[name] = remoteFolder:WaitForChild(name)
end

local Kit = require(script.Parent.UIKit)
local HUD = require(script.Parent.HUD)
local Sounds = require(script.Parent.Sounds)
local MainMenu = require(script.Parent.MainMenu)

-- No avatar, so hide the Roblox UI that only makes sense with one (chat stays).
task.spawn(function()
	for _, coreGui in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu } do
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, coreGui, false) then
				break
			end
			task.wait(0.5)
		end
	end
end)

Sounds.Preload()
Sounds.StartMusic()

-- Game windows, chip counter and toasts sit above the menu.
local gui = Kit.make("ScreenGui", {
	Name = "SapphireNightsUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 2,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Dims the menu while a window is open and stops clicks reaching it.
local backdrop = Kit.make("TextButton", {
	Name = "Backdrop",
	Text = "",
	AutoButtonColor = false,
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, -80),
	Size = UDim2.new(1, 0, 1, 80),
	ZIndex = 0,
	Visible = false,
	Parent = gui,
})

local hud = HUD.new(gui)
local ctx = { Gui = gui, Remotes = Remotes, HUD = hud, OpenGame = nil :: any, LeftRoomId = nil :: number?, LeftAt = 0 }

Remotes.Notify.OnClientEvent:Connect(function(text, kind)
	hud:Toast(text, kind)
end)

-- Window management: one window at a time.
local games = {}
local current = nil

-- `silent` skips the window's OnClose hook (used when the server already
-- removed us from a PvP table, so there's nothing to leave).
local function close(silent: boolean?)
	if current then
		local window = current
		window.Panel.Frame.Visible = false
		current = nil
		backdrop.Visible = false
		if window.OnClose and not silent then
			window.OnClose()
		end
	end
end

-- Open a window by name. `source` is passed to its Open, e.g. "VIP" for the
-- lounge's high limit games, or a tab name for the shop.
local function open(name: string, source: any?)
	local window = games[name]
	if not window then
		return
	end
	if current and current.Busy() then
		hud:Toast("Finish your current game first", "error")
		return -- don't abandon a spin halfway
	end
	close()
	current = window
	backdrop.Visible = true
	window.Open(source)
	window.Panel.Frame.Visible = true
	Kit.pop(window.Panel.Frame)
end
ctx.OpenGame = open

games.Slots = require(script.Parent.SlotsUI).new(ctx)
games.Blackjack = require(script.Parent.BlackjackUI).new(ctx)
games.Roulette = require(script.Parent.RouletteUI).new(ctx)
games.Poker = require(script.Parent.PokerUI).new(ctx)
games.Plinko = require(script.Parent.PlinkoUI).new(ctx)
games.HiLo = require(script.Parent.HiLoUI).new(ctx)
games.Mines = require(script.Parent.MinesUI).new(ctx)
games.Racing = require(script.Parent.RacingUI).new(ctx)
games.Cashier = require(script.Parent.CashierUI).new(ctx)
games.Leaderboard = require(script.Parent.LeaderboardUI).new(ctx)
games.Shop = require(script.Parent.ShopUI).new(ctx)
games.VIP = require(script.Parent.VIPUI).new(ctx)
games.Mode = require(script.Parent.ModeUI).new(ctx)
games.PvPLobby = require(script.Parent.PvPLobbyUI).new(ctx)
games.PvPPoker = require(script.Parent.PvPPokerUI).new(ctx)
games.Duel = require(script.Parent.DuelUI).new(ctx)

-- Player vs player: the server pushes table state, invites and "you left".
local invitePopup = require(script.Parent.InvitePopup).new(ctx)
local PVP_WINDOWS = { Poker = "PvPPoker", Duel = "Duel" }
Remotes.PvPEvent.OnClientEvent:Connect(function(kind, payload)
	if kind == "Room" then
		local name = PVP_WINDOWS[payload.Game]
		local window = name and games[name]
		if not window then
			return
		end
		if payload.RoomId == ctx.LeftRoomId and os.clock() - (ctx.LeftAt or 0) < 3 then
			return -- a late update from the table we just left
		end
		if current ~= window then
			if current and current.Busy() then
				-- Mid-spin elsewhere: the table keeps going; it opens on the next update
				return
			end
			window.Reset()
			open(name)
		end
		window.Update(payload)
	elseif kind == "Closed" then
		if current == games.PvPPoker or current == games.Duel then
			close(true)
		end
		if type(payload) == "string" then
			hud:Toast(payload, "error")
		end
	elseif kind == "Invite" then
		invitePopup.Show(payload)
	end
end)

for _, window in games do
	window.Panel.Close.Activated:Connect(function()
		if current == window and not window.Busy() then
			close()
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.Q and current and not current.Busy() then
		close()
	end
end)

MainMenu.new(ctx)

-- Tell the loading screen we're ready once the server has loaded our chips.
task.spawn(function()
	local started = os.clock()
	while player:GetAttribute("Chips") == nil and os.clock() - started < 20 do
		task.wait(0.1)
	end
	player:SetAttribute("ClientReady", true)
	task.wait(1.5) -- let the loading screen fade first
	hud:Toast("Welcome to Sapphire Nights! Grab your free chips at 🎁 FREE CHIPS.", "info")
end)
