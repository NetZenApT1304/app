-- Loading screen. Lives in ReplicatedFirst so it shows before anything else,
-- and replaces Roblox's default loading screen. It's self-contained (no
-- requires) because the rest of the game may not have arrived yet.
-- It fades out once the main client script sets the ClientReady attribute.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local SAPPHIRE = Color3.fromRGB(15, 82, 186)
local SAPPHIRE_LIGHT = Color3.fromRGB(80, 150, 255)
local GOLD = Color3.fromRGB(240, 190, 70)
local MIN_TIME = 3 -- seconds: long enough to enjoy the logo, short enough not to annoy

local TIPS = {
	"Shuffling the decks...",
	"Polishing the chips...",
	"Warming up the slot machines...",
	"Charging the electric horses...",
	"Spinning up the roulette wheel...",
	"Rolling out the red carpet...",
	"Dealing you in...",
}

local function new(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	inst.Parent = props.Parent
	return inst
end

local function corner(r: number)
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local gui = new("ScreenGui", {
	Name = "SapphireLoading",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 100,
	Parent = player:WaitForChild("PlayerGui"),
})
ReplicatedFirst:RemoveDefaultLoadingScreen()

local bg = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
	Parent = gui,
}, {
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(3, 6, 20)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(10, 32, 95)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(3, 6, 20)),
		}),
		Rotation = 90,
	}),
})

-- Twinkling stars
local rng = Random.new()
local stars = {}
for i = 1, 40 do
	local size = rng:NextInteger(2, 5)
	stars[i] = new("Frame", {
		Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = if rng:NextNumber() < 0.3 then GOLD else Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = bg,
	}, { corner(size) })
	stars[i]:SetAttribute("Phase", rng:NextNumber(0, math.pi * 2))
end

local center = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(640, 400),
	BackgroundTransparency = 1,
	Parent = bg,
})
-- Shrink on small screens
local scale = new("UIScale", { Parent = center })
local function fit()
	local camera = workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(math.min(camera.ViewportSize.X / 700, camera.ViewportSize.Y / 460), 0.4, 1.4)
	end
end
fit()

local glow = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 90),
	Size = UDim2.fromOffset(220, 220),
	BackgroundColor3 = SAPPHIRE_LIGHT,
	BackgroundTransparency = 0.85,
	Parent = center,
}, { corner(110) })
local gem = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 90),
	Size = UDim2.fromOffset(140, 140),
	BackgroundTransparency = 1,
	Text = "💎",
	TextScaled = true,
	Font = Enum.Font.GothamBold,
	Parent = center,
})

local title = new("TextLabel", {
	Position = UDim2.fromOffset(0, 180),
	Size = UDim2.new(1, 0, 0, 70),
	BackgroundTransparency = 1,
	Text = "SAPPHIRE CASINO",
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	Font = Enum.Font.FredokaOne,
	Parent = center,
}, {
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)),
			ColorSequenceKeypoint.new(0.5, GOLD),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 130, 30)),
		}),
		Rotation = 90,
	}),
	new("UIStroke", { Color = Color3.fromRGB(40, 20, 0), Thickness = 3 }),
})
new("TextLabel", {
	Position = UDim2.fromOffset(0, 252),
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundTransparency = 1,
	Text = "★  L A S   V E G A S  ★",
	TextColor3 = SAPPHIRE_LIGHT,
	TextScaled = true,
	Font = Enum.Font.GothamBold,
	Parent = center,
})

local barBack = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 310),
	Size = UDim2.fromOffset(420, 18),
	BackgroundColor3 = Color3.fromRGB(10, 20, 50),
	Parent = center,
}, { corner(9), new("UIStroke", { Color = GOLD, Thickness = 2 }) })
local barFill = new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Parent = barBack,
}, {
	corner(9),
	new("UIGradient", { Color = ColorSequence.new(SAPPHIRE, SAPPHIRE_LIGHT) }),
})
local status = new("TextLabel", {
	Position = UDim2.fromOffset(0, 340),
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	Text = TIPS[1],
	TextColor3 = Color3.fromRGB(200, 215, 255),
	TextScaled = true,
	Font = Enum.Font.GothamBold,
	Parent = center,
})

-- Animate the gem, glow and stars
local shown = 0
local conn = RunService.RenderStepped:Connect(function()
	local t = os.clock()
	gem.Rotation = math.sin(t * 1.5) * 12
	gem.Position = UDim2.new(0.5, 0, 0, 90 + math.sin(t * 2) * 6)
	glow.Size = UDim2.fromOffset(200 + math.sin(t * 2.5) * 20, 200 + math.sin(t * 2.5) * 20)
	for _, star in stars do
		star.BackgroundTransparency = 0.3 + 0.6 * (0.5 + 0.5 * math.sin(t * 2 + star:GetAttribute("Phase")))
	end
end)

-- Progress: game assets loaded, game scripts arrived, then the client says ready.
local started = os.clock()
local tipIndex = 1
local lastTip = os.clock()
while true do
	local target = 0.1
	if game:IsLoaded() then
		target = 0.45
	end
	if game:GetService("ReplicatedStorage"):FindFirstChild("Remotes") then
		target = 0.7
	end
	local ready = player:GetAttribute("ClientReady") == true
	if ready then
		target = 1
	end
	-- Never show more than the time spent allows, so it doesn't jump straight to full
	target = math.min(target, (os.clock() - started) / MIN_TIME)
	shown += (target - shown) * 0.15
	barFill.Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1)

	if os.clock() - lastTip > 0.9 and tipIndex < #TIPS then
		tipIndex += 1
		lastTip = os.clock()
		status.Text = TIPS[tipIndex]
	end

	if ready and shown > 0.99 then
		break
	end
	if os.clock() - started > 45 then
		break -- something went wrong; don't trap the player on the loading screen
	end
	task.wait(1 / 30)
end
status.Text = "Welcome!"
barFill.Size = UDim2.fromScale(1, 1)
task.wait(0.3)

-- Fade everything out, then clean up
local fade = TweenInfo.new(0.6, Enum.EasingStyle.Quad)
for _, d in gui:GetDescendants() do
	if d:IsA("TextLabel") then
		TweenService:Create(d, fade, { TextTransparency = 1 }):Play()
	elseif d:IsA("Frame") then
		TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, fade, { Transparency = 1 }):Play()
	end
end
task.wait(0.65)
conn:Disconnect()
gui:Destroy()
