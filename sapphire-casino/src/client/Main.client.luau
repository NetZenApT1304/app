-- Sapphire Casino client entry point: builds the UI and opens the right
-- game window when the player uses a machine, table, kiosk or the cashier.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remoteFolder = ReplicatedStorage:WaitForChild("Remotes")

local Remotes = {}
for _, name in { "SlotsSpin", "Blackjack", "RouletteSpin", "RaceBet", "ClaimBonus", "GetState", "Shop", "Notify", "RaceState", "RaceProgress" } do
	Remotes[name] = remoteFolder:WaitForChild(name)
end

local Kit = require(script.Parent.UIKit)
local HUD = require(script.Parent.HUD)
local Sounds = require(script.Parent.Sounds)

Sounds.Preload()
Sounds.StartMusic()

local gui = Kit.make("ScreenGui", {
	Name = "SapphireCasinoUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local hud = HUD.new(gui)
local ctx = { Gui = gui, Remotes = Remotes, HUD = hud }

Remotes.Notify.OnClientEvent:Connect(function(text, kind)
	hud:Toast(text, kind)
end)

local games = {
	Slots = require(script.Parent.SlotsUI).new(ctx),
	Blackjack = require(script.Parent.BlackjackUI).new(ctx),
	Roulette = require(script.Parent.RouletteUI).new(ctx),
	Racing = require(script.Parent.RacingUI).new(ctx),
	Cashier = require(script.Parent.CashierUI).new(ctx),
	Leaderboard = require(script.Parent.LeaderboardUI).new(ctx),
	Shop = require(script.Parent.ShopUI).new(ctx),
}

-- Window management: one game window at a time, closed by the X button,
-- the Q key, or walking away from what opened it.
local current = nil
local sourcePart: BasePart? = nil

local function close()
	if current then
		current.Panel.Frame.Visible = false
		current = nil
		sourcePart = nil
	end
end

local function open(name: string, prompt: ProximityPrompt?)
	local game_ = games[name]
	if not game_ then
		return
	end
	if current and current ~= game_ then
		if current.Busy() then
			return -- don't abandon a spin halfway
		end
		close()
	end
	current = game_
	sourcePart = if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then prompt.Parent else nil
	local model = if prompt then prompt:FindFirstAncestorOfClass("Model") else nil
	game_.Open(model, prompt)
	game_.Panel.Frame.Visible = true
	Kit.pop(game_.Panel.Frame)
end

for _, g in games do
	g.Panel.Close.Activated:Connect(function()
		if current == g and not g.Busy() then
			close()
		end
	end)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who ~= player then
		return
	end
	local name = prompt:GetAttribute("Game")
	if name == "VIPBar" then
		-- No window: just pour the drink
		local ok, text = Remotes.ClaimBonus:InvokeServer("VIPDaily")
		Sounds.Play(if ok then "Coins" else "Lose")
		hud:Toast(text or "", if ok then "win" else "error")
	elseif type(name) == "string" then
		open(name, prompt)
	end
end)

-- HUD buttons under the chip counter: leaderboards and mute
Kit.button("🏆 LEADERBOARDS", Kit.Colors.Sapphire, function()
	if current == games.Leaderboard then
		close()
	else
		open("Leaderboard", nil)
	end
end, {
	Size = UDim2.fromOffset(180, 36),
	Position = UDim2.fromOffset(16, 94),
	Parent = gui,
})
Kit.button("🛍 SHOP", Color3.fromRGB(130, 50, 200), function()
	if current == games.Shop then
		close()
	else
		open("Shop", nil)
	end
end, {
	Size = UDim2.fromOffset(180, 36),
	Position = UDim2.fromOffset(16, 136),
	Parent = gui,
})
local muteButton
muteButton = Kit.button("🔊", Kit.Colors.Sapphire, function()
	Sounds.SetMuted(not Sounds.IsMuted())
	muteButton.Text = if Sounds.IsMuted() then "🔇" else "🔊"
end, {
	Size = UDim2.fromOffset(52, 36),
	Position = UDim2.fromOffset(204, 94),
	Parent = gui,
})

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.Q and current and not current.Busy() then
		close()
	end
end)

-- Close when the player walks away
task.spawn(function()
	while true do
		task.wait(0.5)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if current and sourcePart and root and not current.Busy() then
			if (root.Position - sourcePart.Position).Magnitude > 20 then
				close()
			end
		end
	end
end)

-- Spin the big sapphires (client-side, so it's smooth and costs no network)
local spinners: { [BasePart]: CFrame } = {}
local function addSpinner(inst: Instance)
	if inst:IsA("BasePart") then
		spinners[inst] = inst.CFrame
	end
end
for _, inst in CollectionService:GetTagged("Spinner") do
	addSpinner(inst)
end
CollectionService:GetInstanceAddedSignal("Spinner"):Connect(addSpinner)
CollectionService:GetInstanceRemovedSignal("Spinner"):Connect(function(inst)
	spinners[inst :: BasePart] = nil
end)

local tilt = CFrame.Angles(math.rad(45), 0, math.rad(35))
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for part, base in spinners do
		part.CFrame = CFrame.new(base.Position + Vector3.new(0, math.sin(t * 1.5) * 0.6, 0)) * CFrame.Angles(0, t * 0.8, 0) * tilt
	end
end)

hud:Toast("Welcome to Sapphire Casino! Visit the Cashier for free chips.", "info")
