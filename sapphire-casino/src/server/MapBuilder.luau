-- Builds the whole casino out of parts when the server starts:
-- a Vegas-style plaza and facade, the lobby, the slots floor,
-- the table games pit and the Electric Derby horse track.
--
-- Layout (top view, entrance at +Z, players walk in facing -Z):
--   x < -40       Slots
--   -40..40       Lobby (front) and Table Games (back)
--   x > 40        Electric Derby
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local C = Config.Colors
local MapBuilder = {}

local HEIGHT = 36 -- ceiling height
local root: Folder

-- Helpers ----------------------------------------------------------------

local function box(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or root
	return p
end

-- A cylinder standing upright: `height` along world Y.
local function cylinder(name: string, height: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = box(name, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, parent)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(name: string, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = box(name, Vector3.one * diameter, cf, color, material, parent)
	p.Shape = Enum.PartType.Ball
	return p
end

local function model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or root
	return m
end

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

-- Glowing text on one face of a part.
local function sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?, background: Color3?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if background then 0 else 1
	label.BackgroundColor3 = background or Color3.new()
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.FredokaOne
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

local function prompt(parent: BasePart, gameName: string, action: string, object: string)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.HoldDuration = 0
	pp:SetAttribute("Game", gameName)
	pp.Parent = parent
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
end

-- A neon-framed hanging sign facing `facing`.
local function bigSign(text: string, pos: Vector3, facing: Vector3, size: Vector2, textColor: Color3, frameColor: Color3)
	local cf = CFrame.lookAt(pos, pos + facing)
	box("SignFrame", Vector3.new(size.X + 1, size.Y + 1, 0.4), cf * CFrame.new(0, 0, 0.4), frameColor, Enum.Material.Neon)
	local face = box("Sign", Vector3.new(size.X, size.Y, 0.6), cf, C.SapphireDark)
	sign(face, Enum.NormalId.Front, text, textColor)
	return face
end

-- A simple blocky casino worker standing at `cf` (facing its LookVector).
local function staff(cf: CFrame, vest: Color3, parent: Instance)
	local m = model("Dealer", parent)
	box("Legs", Vector3.new(1.6, 2.4, 1), cf * CFrame.new(0, 1.2, 0), C.Black, nil, m)
	box("Torso", Vector3.new(2, 2.2, 1), cf * CFrame.new(0, 3.5, 0), C.White, nil, m)
	box("Vest", Vector3.new(2.05, 1.8, 1.05), cf * CFrame.new(0, 3.4, 0), vest, nil, m)
	box("Head", Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(0, 5.2, 0), Color3.fromRGB(234, 184, 146), nil, m)
	box("Bowtie", Vector3.new(0.8, 0.3, 0.1), cf * CFrame.new(0, 4.45, -0.55), C.Red, nil, m)
end

-- World setup -------------------------------------------------------------

local function setupLighting()
	Lighting.ClockTime = 20.5 -- Vegas is best at night
	Lighting.Brightness = 1.5
	Lighting.Ambient = Color3.fromRGB(45, 45, 70)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 70, 110)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.6

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.9
	bloom.Size = 28
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.15
	cc.Contrast = 0.08
	cc.Parent = Lighting
end

local function clearDefaults()
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	for _, inst in workspace:GetChildren() do
		if inst:IsA("SpawnLocation") then
			inst:Destroy()
		end
	end
end

-- Building shell ------------------------------------------------------------

local function buildShell()
	local f = folder("Building")
	local W, D = 240, 160 -- inside: x -120..120, z -80..80

	-- Floors (top surface at y = 0)
	box("Floor", Vector3.new(W + 4, 1, D + 4), CFrame.new(0, -0.5, 0), Color3.fromRGB(30, 30, 40), Enum.Material.Marble, f)
	box("SlotsCarpet", Vector3.new(80, 0.2, 135), CFrame.new(-80, 0.1, -12.5), Color3.fromRGB(70, 20, 90), Enum.Material.Fabric, f)
	box("TablesCarpet", Vector3.new(80, 0.2, 95), CFrame.new(0, 0.1, -32.5), Color3.fromRGB(110, 20, 35), Enum.Material.Fabric, f)
	box("DerbyFloor", Vector3.new(80, 0.2, 135), CFrame.new(80, 0.1, -12.5), Color3.fromRGB(12, 35, 80), Enum.Material.Fabric, f)
	box("LobbyInlay", Vector3.new(40, 0.15, 40), CFrame.new(0, 0.075, 42), C.Sapphire, Enum.Material.Glass, f)

	-- Walls
	local wallColor = Color3.fromRGB(22, 26, 48)
	-- Back wall, with a doorway in the middle that leads to the VIP Lounge
	local vipDoor = 6 -- half-width
	local backW = (W / 2 + 2) - vipDoor
	box("BackWallL", Vector3.new(backW, HEIGHT, 2), CFrame.new(-(vipDoor + backW / 2), HEIGHT / 2, -81), wallColor, nil, f)
	box("BackWallR", Vector3.new(backW, HEIGHT, 2), CFrame.new(vipDoor + backW / 2, HEIGHT / 2, -81), wallColor, nil, f)
	box("BackLintel", Vector3.new(vipDoor * 2, HEIGHT - 12, 2), CFrame.new(0, 12 + (HEIGHT - 12) / 2, -81), wallColor, nil, f)
	box("LeftWall", Vector3.new(2, HEIGHT, D + 4), CFrame.new(-121, HEIGHT / 2, 0), wallColor, nil, f)
	box("RightWall", Vector3.new(2, HEIGHT, D + 4), CFrame.new(121, HEIGHT / 2, 0), wallColor, nil, f)
	local door = 14 -- half-width of the entrance
	local sideW = (W / 2 + 2) - door
	box("FrontWallL", Vector3.new(sideW, HEIGHT, 2), CFrame.new(-(door + sideW / 2), HEIGHT / 2, 81), wallColor, nil, f)
	box("FrontWallR", Vector3.new(sideW, HEIGHT, 2), CFrame.new(door + sideW / 2, HEIGHT / 2, 81), wallColor, nil, f)
	box("Lintel", Vector3.new(door * 2, HEIGHT - 16, 2), CFrame.new(0, 16 + (HEIGHT - 16) / 2, 81), wallColor, nil, f)
	box("Ceiling", Vector3.new(W + 4, 1, D + 4), CFrame.new(0, HEIGHT + 0.5, 0), Color3.fromRGB(10, 12, 25), nil, f)

	-- Neon trim around the room, top and bottom
	for _, y in { 0.6, HEIGHT - 1.5 } do
		-- (split around the VIP doorway)
		box("Trim", Vector3.new(W / 2 - 7, 0.5, 0.3), CFrame.new(-(W / 4 + 3.5), y, -79.9), C.SapphireLight, Enum.Material.Neon, f)
		box("Trim", Vector3.new(W / 2 - 7, 0.5, 0.3), CFrame.new(W / 4 + 3.5, y, -79.9), C.SapphireLight, Enum.Material.Neon, f)
		box("Trim", Vector3.new(0.3, 0.5, D), CFrame.new(-119.9, y, 0), C.SapphireLight, Enum.Material.Neon, f)
		box("Trim", Vector3.new(0.3, 0.5, D), CFrame.new(119.9, y, 0), C.SapphireLight, Enum.Material.Neon, f)
	end

	-- Gold columns by the door
	for _, x in { -door - 1, door + 1 } do
		box("DoorColumn", Vector3.new(2, 16, 3), CFrame.new(x, 8, 81), C.Gold, Enum.Material.Metal, f)
	end

	-- Ceiling light panels
	for x = -90, 90, 45 do
		for z = -60, 60, 40 do
			local panel = box("CeilingLight", Vector3.new(10, 0.3, 10), CFrame.new(x, HEIGHT - 0.2, z), Color3.fromRGB(200, 215, 255), Enum.Material.Neon, f)
			light(panel, Color3.fromRGB(190, 205, 255), 45, 1.2)
		end
	end
end

-- Outside: plaza, facade sign, pylon sign and palm trees ----------------------

local function palm(pos: Vector3, parent: Instance)
	local m = model("Palm", parent)
	local trunkH = 22
	for i = 0, 5 do
		local seg = trunkH / 6
		cylinder("Trunk", seg + 0.2, 1.6 - i * 0.12, CFrame.new(pos + Vector3.new(i * 0.25, seg * i + seg / 2, 0)), Color3.fromRGB(120, 85, 50), Enum.Material.Wood, m)
	end
	local top = pos + Vector3.new(1.5, trunkH, 0)
	for i = 0, 6 do
		local angle = i / 7 * math.pi * 2
		local cf = CFrame.new(top) * CFrame.Angles(0, angle, 0) * CFrame.Angles(math.rad(20), 0, 0) * CFrame.new(0, 0, -4)
		box("Frond", Vector3.new(2.2, 0.3, 9), cf, Color3.fromRGB(40, 140, 60), Enum.Material.Grass, m)
	end
end

local function buildOutside()
	local f = folder("Outside")
	box("Plaza", Vector3.new(260, 1, 90), CFrame.new(0, -0.5, 127), Color3.fromRGB(70, 70, 80), Enum.Material.Concrete, f)
	box("Street", Vector3.new(900, 1, 900), CFrame.new(0, -1.6, 0), Color3.fromRGB(25, 25, 30), Enum.Material.Asphalt, f)
	box("RedCarpet", Vector3.new(16, 0.2, 40), CFrame.new(0, 0.1, 102), C.Red, Enum.Material.Fabric, f)

	-- Facade sign above the door, plus a border of "marquee bulbs"
	local signPos = Vector3.new(0, HEIGHT - 8, 82.9)
	bigSign("SAPPHIRE CASINO", signPos, Vector3.zAxis, Vector2.new(70, 12), C.SapphireLight, C.Gold)
	for x = -36, 36, 4 do
		for _, y in { HEIGHT - 1.4, HEIGHT - 14.6 } do
			ball("Bulb", 1, CFrame.new(x, y, 83.4), Color3.fromRGB(255, 230, 150), Enum.Material.Neon, f)
		end
	end
	-- Inside, above the door
	bigSign("WELCOME TO SAPPHIRE", Vector3.new(0, 26, 79.4), -Vector3.zAxis, Vector2.new(40, 6), C.Gold, C.SapphireLight)

	-- Tall roadside pylon
	local pylonPos = Vector3.new(-50, 0, 140)
	box("PylonPole", Vector3.new(3, 30, 3), CFrame.new(pylonPos + Vector3.new(0, 15, 0)), Color3.fromRGB(150, 150, 160), Enum.Material.Metal, f)
	local pylon = box("Pylon", Vector3.new(14, 26, 3), CFrame.new(pylonPos + Vector3.new(0, 43, 0)), C.SapphireDark, nil, f)
	sign(pylon, Enum.NormalId.Front, "SAPPHIRE\n\nCASINO", C.SapphireLight)
	sign(pylon, Enum.NormalId.Back, "SAPPHIRE\n\nCASINO", C.SapphireLight)
	box("PylonFrame", Vector3.new(15, 27, 2.6), CFrame.new(pylonPos + Vector3.new(0, 43, 0)), C.Gold, Enum.Material.Neon, f)
	local gem = box("PylonGem", Vector3.new(7, 7, 7), CFrame.new(pylonPos + Vector3.new(0, 62, 0)), C.SapphireLight, Enum.Material.Neon, f)
	gem:AddTag("Spinner")
	light(gem, C.SapphireLight, 40, 3)

	for _, x in { -30, 30, -70, 70, -110, 110 } do
		palm(Vector3.new(x, 0, 95), f)
	end

	-- Spawn on the red carpet, facing the doors
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.4, 8)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 0.2, 115), Vector3.new(0, 0.2, 0))
	spawn.Color = C.Gold
	spawn.Material = Enum.Material.Neon
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = f
end

-- Lobby: sapphire statue, chandeliers, cashier --------------------------------

local function buildLobby()
	local f = folder("Lobby")

	cylinder("Pedestal", 6, 10, CFrame.new(0, 3, 42), C.Gold, Enum.Material.Metal, f)
	cylinder("Pool", 1, 18, CFrame.new(0, 0.5, 42), Color3.fromRGB(40, 120, 220), Enum.Material.Glass, f).Transparency = 0.3
	local gem = box("Gem", Vector3.new(6, 6, 6), CFrame.new(0, 12, 42), C.SapphireLight, Enum.Material.Neon, f)
	gem:AddTag("Spinner")
	light(gem, C.SapphireLight, 35, 4)

	-- Chandeliers
	for _, pos in { Vector3.new(-25, HEIGHT - 6, 45), Vector3.new(25, HEIGHT - 6, 45) } do
		local m = model("Chandelier", f)
		box("Chain", Vector3.new(0.3, 5, 0.3), CFrame.new(pos + Vector3.new(0, 3.5, 0)), C.Gold, Enum.Material.Metal, m)
		for ring = 1, 2 do
			local r = ring * 2.5
			for i = 0, 9 do
				local a = i / 10 * math.pi * 2
				ball("Crystal", 0.9, CFrame.new(pos + Vector3.new(math.cos(a) * r, -ring * 1.2, math.sin(a) * r)), Color3.fromRGB(220, 235, 255), Enum.Material.Neon, m)
			end
		end
		local center = ball("Core", 2, CFrame.new(pos), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, m)
		light(center, Color3.fromRGB(255, 235, 200), 40, 2)
	end

	-- Cashier cage: free chips (daily bonus / refill)
	local cage = model("Cashier", f)
	local cf = CFrame.lookAt(Vector3.new(30, 0, 62), Vector3.new(0, 0, 62))
	local counter = box("Counter", Vector3.new(12, 4, 3), cf * CFrame.new(0, 2, 0), Color3.fromRGB(60, 35, 20), Enum.Material.Wood, cage)
	box("CounterTop", Vector3.new(12.4, 0.3, 3.4), cf * CFrame.new(0, 4.15, 0), C.Gold, Enum.Material.Metal, cage)
	for x = -6, 6, 1.5 do
		box("Bar", Vector3.new(0.15, 5, 0.15), cf * CFrame.new(x, 6.8, 0.8), C.Gold, Enum.Material.Metal, cage)
	end
	local header = box("Header", Vector3.new(13, 2.5, 1), cf * CFrame.new(0, 10.5, 0.8), C.SapphireDark, nil, cage)
	sign(header, Enum.NormalId.Front, "CASHIER · FREE CHIPS", C.Gold)
	staff(cf * CFrame.new(0, 0, 3), C.Sapphire, cage)
	prompt(counter, "Cashier", "Get Free Chips", "Cashier")

	-- Sapphire Boutique (the chip shop), opposite the cashier
	local shop = model("Boutique", f)
	local scf = CFrame.lookAt(Vector3.new(-30, 0, 62), Vector3.new(0, 0, 62))
	local shopCounter = box("Counter", Vector3.new(12, 4, 3), scf * CFrame.new(0, 2, 0), Color3.fromRGB(235, 235, 245), Enum.Material.Marble, shop)
	box("CounterTop", Vector3.new(12.4, 0.3, 3.4), scf * CFrame.new(0, 4.15, 0), C.Sapphire, Enum.Material.Neon, shop)
	box("BackWall", Vector3.new(14, 12, 0.6), scf * CFrame.new(0, 6, 4.5), C.SapphireDark, nil, shop)
	local shopHeader = box("Header", Vector3.new(13, 2.5, 1), scf * CFrame.new(0, 10.5, 0.8), C.SapphireDark, nil, shop)
	sign(shopHeader, Enum.NormalId.Front, "🛍 SAPPHIRE BOUTIQUE", C.SapphireLight)
	-- Display shelves with glowing "items"
	for i, x in { -4.5, 0, 4.5 } do
		local colors = { Color3.fromRGB(255, 90, 200), C.Gold, C.SapphireLight }
		box("Shelf", Vector3.new(3.5, 0.3, 1.2), scf * CFrame.new(x, 6.5, 3.8), C.Gold, Enum.Material.Metal, shop)
		local gem = box("Display", Vector3.new(1.2, 1.2, 1.2), scf * CFrame.new(x, 7.5, 3.8), colors[i], Enum.Material.Neon, shop)
		gem:AddTag("Spinner")
	end
	-- Mannequin showing off a title
	local mannequin = box("Mannequin", Vector3.new(2, 5, 1), scf * CFrame.new(8, 2.5, -1), Color3.fromRGB(220, 220, 230), Enum.Material.SmoothPlastic, shop)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.new(6, 0, 1, 0)
	tag.StudsOffset = Vector3.new(0, 3.6, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 60
	local tagLabel = Instance.new("TextLabel")
	tagLabel.Size = UDim2.fromScale(1, 1)
	tagLabel.BackgroundTransparency = 1
	tagLabel.Text = "💰 High Roller"
	tagLabel.TextColor3 = C.Gold
	tagLabel.TextScaled = true
	tagLabel.Font = Enum.Font.FredokaOne
	tagLabel.Parent = tag
	tag.Parent = mannequin
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = C.Gold
	sparkle.Parent = mannequin
	staff(scf * CFrame.new(0, 0, 3), Color3.fromRGB(130, 50, 200), shop)
	prompt(shopCounter, "Shop", "Browse the Boutique", "Sapphire Boutique")

	-- Zone signs
	bigSign("🎰 SLOTS", Vector3.new(-80, 22, 56), Vector3.zAxis, Vector2.new(30, 7), C.Gold, Color3.fromRGB(200, 60, 255))
	bigSign("♠ TABLE GAMES ♥", Vector3.new(0, 24, 14), Vector3.zAxis, Vector2.new(36, 7), C.White, C.Red)
	bigSign("⚡ ELECTRIC DERBY", Vector3.new(80, 22, 56), Vector3.zAxis, Vector2.new(34, 7), Color3.fromRGB(255, 230, 80), C.SapphireLight)
end

-- Slots ---------------------------------------------------------------------

local SLOT_TOPPERS = { C.SapphireLight, C.Gold, Color3.fromRGB(200, 60, 255), Color3.fromRGB(255, 60, 120) }

local function slotMachine(cf: CFrame, index: number, parent: Instance, vip: boolean?)
	local m = model(if vip then "VIPSlotMachine" else "SlotMachine", parent)
	local topperColor = if vip then C.Gold else SLOT_TOPPERS[(index % #SLOT_TOPPERS) + 1]

	local cabinet = box("Cabinet", Vector3.new(4, 6, 3), cf * CFrame.new(0, 3.2, 0), Color3.fromRGB(30, 32, 50), Enum.Material.Metal, m)
	box("Trim", Vector3.new(4.2, 0.3, 3.2), cf * CFrame.new(0, 5.2, 0), C.Gold, Enum.Material.Metal, m)
	local topper = box("Topper", Vector3.new(4.2, 1.4, 3.2), cf * CFrame.new(0, 6.9, 0), topperColor, Enum.Material.Neon, m)
	sign(topper, Enum.NormalId.Front, if vip then "💎 DIAMOND VIP" else "SAPPHIRE 7s", if vip then C.Black else C.White)
	box("ButtonPanel", Vector3.new(3.6, 0.3, 1.1), cf * CFrame.new(0, 2.8, -1.9), C.Gold, Enum.Material.Metal, m)
	box("SpinButton", Vector3.new(0.6, 0.2, 0.6), cf * CFrame.new(1.1, 3.0, -2.0), C.Red, Enum.Material.Neon, m)

	local screen = box("Screen", Vector3.new(3.2, 2, 0.2), cf * CFrame.new(0, 4.1, -1.55), Color3.new(0, 0, 0), Enum.Material.Glass, m)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	for i = 1, 3 do
		local reel = Instance.new("TextLabel")
		reel.Name = "Reel" .. i
		reel.Size = UDim2.new(1 / 3, -6, 1, -8)
		reel.Position = UDim2.new((i - 1) / 3, 3, 0, 4)
		reel.BackgroundColor3 = C.White
		reel.Text = "7"
		reel.TextScaled = true
		reel.Font = Enum.Font.FredokaOne
		reel.TextColor3 = C.Red
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.15, 0)
		corner.Parent = reel
		reel.Parent = gui
	end
	gui.Parent = screen

	-- Stool
	cylinder("StoolSeat", 0.5, 2.4, cf * CFrame.new(0, 2.3, -4.2), C.Red, Enum.Material.Fabric, m)
	box("StoolLeg", Vector3.new(0.4, 2.1, 0.4), cf * CFrame.new(0, 1.05, -4.2), C.Gold, Enum.Material.Metal, m)

	prompt(cabinet, "Slots", "Play Slots", if vip then "Diamond VIP Slots" else "Sapphire 7s")
	m:AddTag("SlotMachine")
	if vip then
		m:SetAttribute("VIP", true)
	end
end

local function buildSlots()
	local f = folder("Slots")
	-- Banks of machines; each pair faces into a shared aisle.
	local banks = {
		{ x = -114, dir = 1 },
		{ x = -96, dir = -1 },
		{ x = -90, dir = 1 },
		{ x = -72, dir = -1 },
		{ x = -66, dir = 1 },
		{ x = -48, dir = -1 },
	}
	local index = 0
	for b, bank in banks do
		-- Back-to-back banks share a neon divider
		if bank.dir == 1 and b > 1 then
			box("BankDivider", Vector3.new(0.6, 9, 120), CFrame.new(bank.x - 3, 4.5, -12), C.SapphireLight, Enum.Material.Neon, f)
		end
		for z = -68, 44, 8 do
			index += 1
			local pos = Vector3.new(bank.x, 0.2, z)
			slotMachine(CFrame.lookAt(pos, pos + Vector3.new(bank.dir, 0, 0)), index, f)
		end
	end

	-- A progressive-style jackpot board on the back wall
	local board = box("JackpotBoard", Vector3.new(50, 10, 1), CFrame.lookAt(Vector3.new(-80, 20, -78.5), Vector3.new(-80, 20, 0)), C.SapphireDark, nil, f)
	sign(board, Enum.NormalId.Front, "💎💎💎 PAYS 300x 💎💎💎", C.Gold)
end

-- Table games ---------------------------------------------------------------

local function blackjackTable(cf: CFrame, parent: Instance, vip: boolean?)
	local m = model(if vip then "VIPBlackjackTable" else "BlackjackTable", parent)
	box("Base", Vector3.new(6, 3, 3), cf * CFrame.new(0, 1.7, 0), Color3.fromRGB(40, 25, 15), Enum.Material.Wood, m)
	cylinder("Rail", 0.7, 15, cf * CFrame.new(0, 3.4, 0), Color3.fromRGB(70, 35, 20), Enum.Material.Wood, m)
	local felt = cylinder("Felt", 0.5, 14, cf * CFrame.new(0, 3.6, 0), if vip then Color3.fromRGB(15, 15, 20) else C.Felt, Enum.Material.Fabric, m)
	local banner = box("FeltText", Vector3.new(8, 0.05, 2), cf * CFrame.new(0, 3.88, -1.5), C.Felt, Enum.Material.Fabric, m)
	if vip then
		banner.Color = felt.Color
	end
	sign(banner, Enum.NormalId.Top, if vip then "VIP HIGH LIMIT · PAYS 3 TO 2" else "BLACKJACK PAYS 3 TO 2", C.Gold)
	box("ChipRack", Vector3.new(4, 0.5, 1.2), cf * CFrame.new(0, 4.1, 5), C.Black, nil, m)
	for i = -1.5, 1.5, 0.5 do
		cylinder("Chips", 0.4, 0.5, cf * CFrame.new(i, 4.5, 5), if i % 1 == 0 then C.Red else C.Sapphire, nil, m)
	end
	staff(cf * CFrame.new(0, 0, 8.2), C.Red, m)
	for i = 0, 4 do
		local a = math.rad(-60 + i * 30)
		local pos = cf * CFrame.new(math.sin(a) * 8.6, 0, -math.cos(a) * 8.6)
		cylinder("StoolSeat", 0.5, 2.4, pos * CFrame.new(0, 2.5, 0), C.Red, Enum.Material.Fabric, m)
		box("StoolLeg", Vector3.new(0.4, 2.3, 0.4), pos * CFrame.new(0, 1.15, 0), C.Gold, Enum.Material.Metal, m)
	end
	prompt(felt, "Blackjack", "Play Blackjack", if vip then "VIP High Limit Blackjack" else "Blackjack Table")
	m:AddTag("BlackjackTable")
	if vip then
		m:SetAttribute("VIP", true)
		local rail = m:FindFirstChild("Rail") :: BasePart?
		if rail then
			rail.Color = C.Gold
			rail.Material = Enum.Material.Metal
		end
	end
end

local function rouletteTable(cf: CFrame, parent: Instance)
	local m = model("RouletteTable", parent)
	box("Base", Vector3.new(14, 3, 5), cf * CFrame.new(-2, 1.7, 0), Color3.fromRGB(40, 25, 15), Enum.Material.Wood, m)
	box("Rail", Vector3.new(18, 0.6, 8), cf * CFrame.new(-2, 3.4, 0), Color3.fromRGB(70, 35, 20), Enum.Material.Wood, m)
	local felt = box("Felt", Vector3.new(17, 0.3, 7), cf * CFrame.new(-2, 3.75, 0), C.Felt, Enum.Material.Fabric, m)
	sign(felt, Enum.NormalId.Top, "0 · 1-36 · SINGLE ZERO ROULETTE", C.Gold)

	-- Wheel bowl and the spinning wheel itself (a Model so the server can pivot it)
	cylinder("Bowl", 1.2, 8, cf * CFrame.new(9, 3.9, 0), Color3.fromRGB(70, 35, 20), Enum.Material.Wood, m)
	local wheel = model("Wheel", m)
	local center = cf * CFrame.new(9, 4.6, 0)
	cylinder("Disc", 0.3, 6.6, center, C.Black, nil, wheel)
	for i = 0, 5 do
		box("Spoke", Vector3.new(6.4, 0.34, 0.6), center * CFrame.Angles(0, math.rad(i * 30), 0), if i % 2 == 0 then C.Red else C.Black, nil, wheel)
	end
	cylinder("Pocket0", 0.36, 1.6, center, C.Felt, nil, wheel)
	cylinder("Turret", 1, 0.9, center * CFrame.new(0, 0.5, 0), C.Gold, Enum.Material.Metal, wheel)
	wheel.WorldPivot = center

	staff(cf * CFrame.new(-2, 0, 5.5), Color3.fromRGB(20, 20, 20), m)
	for x = -8, 4, 4 do
		local pos = cf * CFrame.new(x, 0, -5.5)
		cylinder("StoolSeat", 0.5, 2.4, pos * CFrame.new(0, 2.5, 0), C.Red, Enum.Material.Fabric, m)
		box("StoolLeg", Vector3.new(0.4, 2.3, 0.4), pos * CFrame.new(0, 1.15, 0), C.Gold, Enum.Material.Metal, m)
	end
	prompt(felt, "Roulette", "Play Roulette", "Roulette Table")
	m:AddTag("RouletteTable")
end

local function buildTables()
	local f = folder("TableGames")
	for _, z in { -62, -38, -14 } do
		-- Each table's LookVector points toward the lobby, where the players sit;
		-- the dealer stands on the far side facing them.
		local bj = Vector3.new(-22, 0.2, z)
		blackjackTable(CFrame.lookAt(bj, bj + Vector3.zAxis), f)
		local rl = Vector3.new(20, 0.2, z)
		rouletteTable(CFrame.lookAt(rl, rl + Vector3.zAxis), f)
	end
end

-- VIP Lounge: a private room behind the table games ----------------------------

local function buildLounge()
	local f = folder("VIPLounge")
	local x0, x1, z0, z1, h = -40, 40, -130, -82, 24 -- interior bounds
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local w, d = x1 - x0, z1 - z0
	local wall = Color3.fromRGB(18, 12, 6)

	-- Shell
	box("Floor", Vector3.new(w + 4, 1, d + 2), CFrame.new(cx, -0.5, cz - 1), Color3.fromRGB(15, 15, 18), Enum.Material.Marble, f)
	box("Runner", Vector3.new(8, 0.2, d - 6), CFrame.new(0, 0.1, cz - 1), Color3.fromRGB(120, 20, 30), Enum.Material.Fabric, f)
	box("WallL", Vector3.new(2, h, d + 2), CFrame.new(x0 - 1, h / 2, cz - 1), wall, Enum.Material.Wood, f)
	box("WallR", Vector3.new(2, h, d + 2), CFrame.new(x1 + 1, h / 2, cz - 1), wall, Enum.Material.Wood, f)
	box("WallBack", Vector3.new(w + 4, h, 2), CFrame.new(cx, h / 2, z0 - 1), wall, Enum.Material.Wood, f)
	box("Ceiling", Vector3.new(w + 4, 1, d + 4), CFrame.new(cx, h + 0.5, cz - 1), Color3.fromRGB(10, 8, 5), nil, f)
	for _, y in { 0.6, h - 1.5 } do
		box("Trim", Vector3.new(0.3, 0.5, d), CFrame.new(x0 + 0.1, y, cz), C.Gold, Enum.Material.Neon, f)
		box("Trim", Vector3.new(0.3, 0.5, d), CFrame.new(x1 - 0.1, y, cz), C.Gold, Enum.Material.Neon, f)
		box("Trim", Vector3.new(w, 0.5, 0.3), CFrame.new(cx, y, z0 + 0.1), C.Gold, Enum.Material.Neon, f)
	end

	-- Chandelier
	local chPos = Vector3.new(0, h - 5, cz)
	for ring = 1, 3 do
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			ball("Crystal", 0.8, CFrame.new(chPos + Vector3.new(math.cos(a) * ring * 1.6, -ring, math.sin(a) * ring * 1.6)), Color3.fromRGB(255, 235, 190), Enum.Material.Neon, f)
		end
	end
	local core = ball("ChandelierCore", 2.2, CFrame.new(chPos), C.Gold, Enum.Material.Neon, f)
	light(core, Color3.fromRGB(255, 220, 160), 50, 2)

	-- The door: a gold force field that only VIP players can walk through
	local door = box("VIPDoor", Vector3.new(12, 12, 1), CFrame.new(0, 6, -81), C.Gold, Enum.Material.ForceField, f)
	door.Transparency = 0.2
	door.CollisionGroup = "VIPDoor"
	for _, x in { -6.6, 6.6 } do
		box("DoorPillar", Vector3.new(1.2, 12, 2.4), CFrame.new(x, 6, -81), C.Gold, Enum.Material.Metal, f)
	end
	bigSign("⭐ VIP LOUNGE ⭐", Vector3.new(0, 16, -79.4), Vector3.zAxis, Vector2.new(20, 4), C.Gold, C.Red)

	-- Velvet ropes leading up to the door
	for _, x in { -6, 6 } do
		for _, z in { -78, -72 } do
			cylinder("Stanchion", 3, 0.5, CFrame.new(x, 1.5, z), C.Gold, Enum.Material.Metal, f)
			ball("StanchionTop", 0.8, CFrame.new(x, 3.1, z), C.Gold, Enum.Material.Metal, f)
		end
		box("Rope", Vector3.new(0.3, 0.3, 6), CFrame.new(x, 2.7, -75), C.Red, Enum.Material.Fabric, f)
	end

	-- Bouncer: talk to him to buy the pass
	local bouncerCf = CFrame.lookAt(Vector3.new(10, 0, -78), Vector3.new(10, 0, -60))
	staff(bouncerCf, C.Black, f)
	local podium = box("BouncerPodium", Vector3.new(2.4, 3.6, 1.6), bouncerCf * CFrame.new(0, 1.8, -2), C.Black, Enum.Material.Metal, f)
	local podiumSign = box("PodiumSign", Vector3.new(2.2, 1, 0.2), bouncerCf * CFrame.new(0, 3, -2.85), C.Black, nil, f)
	sign(podiumSign, Enum.NormalId.Front, "VIP ONLY", C.Gold)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Talk to the Bouncer"
	pp.ObjectText = "VIP Lounge"
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp:SetAttribute("Game", "Shop")
	pp:SetAttribute("Tab", "Pass")
	pp.Parent = podium

	-- Diamond VIP slots along the left wall
	local i = 0
	for z = -92, -120, -7 do
		i += 1
		local pos = Vector3.new(x0 + 4, 0.2, z)
		slotMachine(CFrame.lookAt(pos, pos + Vector3.xAxis), i, f, true)
	end

	-- High limit blackjack
	local bj = Vector3.new(16, 0.2, -98)
	blackjackTable(CFrame.lookAt(bj, bj + Vector3.zAxis), f, true)

	-- VIP bar along the back wall
	local barCf = CFrame.lookAt(Vector3.new(0, 0, z0 + 6), Vector3.new(0, 0, 0))
	local bar = box("BarCounter", Vector3.new(26, 4, 3), barCf * CFrame.new(0, 2, 0), Color3.fromRGB(40, 20, 10), Enum.Material.Wood, f)
	box("BarTop", Vector3.new(26.4, 0.3, 3.4), barCf * CFrame.new(0, 4.15, 0), C.Gold, Enum.Material.Metal, f)
	box("BarShelf", Vector3.new(24, 0.3, 1.2), barCf * CFrame.new(0, 7, 4.4), C.Gold, Enum.Material.Metal, f)
	local bottleColors = { C.SapphireLight, C.Red, Color3.fromRGB(80, 220, 120), C.Gold, Color3.fromRGB(200, 80, 255) }
	for b = 0, 10 do
		cylinder("Bottle", 1.6, 0.6, barCf * CFrame.new(-10 + b * 2, 8, 4.4), bottleColors[(b % #bottleColors) + 1], Enum.Material.Neon, f)
	end
	for sx = -9, 9, 4.5 do
		cylinder("BarStool", 0.5, 2.2, barCf * CFrame.new(sx, 2.6, -3.2), C.Red, Enum.Material.Fabric, f)
		box("BarStoolLeg", Vector3.new(0.4, 2.4, 0.4), barCf * CFrame.new(sx, 1.2, -3.2), C.Gold, Enum.Material.Metal, f)
	end
	staff(barCf * CFrame.new(0, 0, 3), C.Gold, f)
	local barSign = box("BarSign", Vector3.new(14, 3, 0.6), barCf * CFrame.new(0, 13, 5), C.Black, nil, f)
	sign(barSign, Enum.NormalId.Front, "🍸 VIP BAR", C.Gold)
	prompt(bar, "VIPBar", "Grab a VIP Drink", "+" .. Config.VIP.DailyBonus .. " chips daily")

	-- Lounge seating
	for _, z in { -88, -96 } do
		local facing = if z == -88 then -1 else 1
		local seatCf = CFrame.lookAt(Vector3.new(30, 0, z), Vector3.new(30, 0, z + facing))
		box("Couch", Vector3.new(10, 1.6, 3.5), seatCf * CFrame.new(0, 0.8, 0), Color3.fromRGB(110, 20, 40), Enum.Material.Fabric, f)
		box("CouchBack", Vector3.new(10, 3, 1), seatCf * CFrame.new(0, 2, 1.6), Color3.fromRGB(110, 20, 40), Enum.Material.Fabric, f)
	end
	box("CoffeeTable", Vector3.new(6, 1.4, 3), CFrame.new(30, 0.7, -92), C.Gold, Enum.Material.Glass, f)

	-- Aquarium wall
	local tank = box("Aquarium", Vector3.new(0.6, 10, 22), CFrame.new(x1 - 0.5, 7, -112), Color3.fromRGB(40, 140, 255), Enum.Material.Glass, f)
	tank.Transparency = 0.35
	light(tank, Color3.fromRGB(60, 160, 255), 25, 1.5)
	local fishColors = { C.Gold, Color3.fromRGB(255, 120, 40), C.Red, C.White }
	for fsh = 1, 8 do
		local fish = box("Fish", Vector3.new(0.3, 0.6, 1.2), CFrame.new(x1 - 0.5, 3.5 + (fsh * 1.3) % 7, -121 + fsh * 2.2), fishColors[(fsh % #fishColors) + 1], Enum.Material.Neon, f)
		fish.CanCollide = false
	end

	return {
		Door = door,
		Min = Vector3.new(x0, -5, z0),
		Max = Vector3.new(x1, h + 5, z1),
		Outside = CFrame.new(0, 3, -70),
	}
end

-- Electric Derby (horse racing) ------------------------------------------------

local function buildHorse(index: number, start: CFrame, color: Color3, parent: Instance): Model
	local m = model("Horse" .. index, parent)
	local function p(name: string, size: Vector3, offset: CFrame, col: Color3, mat: Enum.Material?)
		local part = box(name, size, start * offset, col, mat, m)
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		return part
	end
	local body = p("Body", Vector3.new(1.6, 1.6, 4), CFrame.new(), color, Enum.Material.Metal)
	p("Neck", Vector3.new(0.9, 1.8, 0.9), CFrame.new(0, 1.0, -1.9) * CFrame.Angles(math.rad(-30), 0, 0), color, Enum.Material.Metal)
	p("Head", Vector3.new(0.9, 0.9, 1.7), CFrame.new(0, 1.9, -2.7), color, Enum.Material.Metal)
	p("Mane", Vector3.new(0.3, 1.6, 0.4), CFrame.new(0, 1.3, -1.6) * CFrame.Angles(math.rad(-30), 0, 0), C.Black)
	for _, x in { -0.5, 0.5 } do
		for _, z in { -1.4, 1.4 } do
			p("Leg", Vector3.new(0.4, 2, 0.4), CFrame.new(x, -1.6, z), color, Enum.Material.Metal)
		end
	end
	p("Tail", Vector3.new(0.3, 1.4, 0.3), CFrame.new(0, 0.1, 2.3) * CFrame.Angles(math.rad(35), 0, 0), C.Black)
	p("Jockey", Vector3.new(1, 1.2, 0.8), CFrame.new(0, 1.4, -0.2), C.White)
	local helmet = p("Helmet", Vector3.new(0.8, 0.8, 0.8), CFrame.new(0, 2.4, -0.3), color, Enum.Material.Neon)
	helmet.Shape = Enum.PartType.Ball
	p("Pole", Vector3.new(0.25, 1.8, 0.25), CFrame.new(0, -1.5, 0), Color3.fromRGB(160, 160, 170), Enum.Material.Metal)
	sign(body, Enum.NormalId.Left, tostring(index), C.White)
	sign(body, Enum.NormalId.Right, tostring(index), C.White)
	light(body, color, 8, 1)
	m.PrimaryPart = body
	m.WorldPivot = start
	return m
end

local function kiosk(cf: CFrame, parent: Instance)
	local m = model("DerbyKiosk", parent)
	local stand = box("Stand", Vector3.new(3, 4.5, 2), cf * CFrame.new(0, 2.45, 0), Color3.fromRGB(30, 32, 50), Enum.Material.Metal, m)
	local screen = box("Screen", Vector3.new(2.6, 1.8, 0.2), cf * CFrame.new(0, 3.6, -1.05), Color3.new(0, 0, 0), Enum.Material.Glass, m)
	sign(screen, Enum.NormalId.Front, "⚡ BET\nHERE", Color3.fromRGB(255, 230, 80))
	box("Top", Vector3.new(3.2, 0.5, 2.2), cf * CFrame.new(0, 4.95, 0), C.SapphireLight, Enum.Material.Neon, m)
	prompt(stand, "Racing", "Bet on the Race", "Electric Derby")
end

local function buildDerby()
	local f = folder("ElectricDerby")
	local horsesFolder = folder("DerbyHorses")
	local lanes = #Config.Racing.Horses
	local laneW = 5
	local x0 = 60 -- left edge of the track
	local trackW = lanes * laneW
	local cx = x0 + trackW / 2
	local zStart, zFinish = 50, -50
	local top = 3

	-- Raised track deck
	box("Deck", Vector3.new(trackW + 4, top, 116), CFrame.new(cx, top / 2, 0), Color3.fromRGB(20, 22, 35), Enum.Material.Metal, f)
	for i = 1, lanes do
		local lx = x0 + (i - 0.5) * laneW
		box("Lane", Vector3.new(laneW - 0.3, 0.1, 112), CFrame.new(lx, top + 0.05, 0), if i % 2 == 0 then Color3.fromRGB(30, 50, 100) else Color3.fromRGB(25, 40, 85), Enum.Material.SmoothPlastic, f)
		box("Slot", Vector3.new(0.3, 0.12, 112), CFrame.new(lx, top + 0.06, 0), Config.Racing.Horses[i].Color, Enum.Material.Neon, f)
	end
	for i = 0, lanes do
		box("Divider", Vector3.new(0.3, 0.4, 112), CFrame.new(x0 + i * laneW, top + 0.2, 0), C.White, Enum.Material.Neon, f)
	end
	-- Glass rail around the deck
	local glass = Color3.fromRGB(150, 200, 255)
	for _, side in { -1, 1 } do
		local g = box("Glass", Vector3.new(0.4, 2.5, 116), CFrame.new(cx + side * (trackW / 2 + 2), top + 1.25, 0), glass, Enum.Material.Glass, f)
		g.Transparency = 0.6
		local e = box("Glass", Vector3.new(trackW + 4, 2.5, 0.4), CFrame.new(cx, top + 1.25, side * 58), glass, Enum.Material.Glass, f)
		e.Transparency = 0.6
	end

	-- Start gate and finish line
	box("Gate", Vector3.new(trackW + 2, 0.8, 0.8), CFrame.new(cx, top + 7, zStart + 2), C.Gold, Enum.Material.Metal, f)
	for _, side in { -1, 1 } do
		box("GatePost", Vector3.new(0.8, 7, 0.8), CFrame.new(cx + side * (trackW / 2 + 1), top + 3.5, zStart + 2), C.Gold, Enum.Material.Metal, f)
		box("FinishPost", Vector3.new(0.8, 9, 0.8), CFrame.new(cx + side * (trackW / 2 + 1), top + 4.5, zFinish), C.White, Enum.Material.Metal, f)
	end
	local cols = trackW / 2.5
	for i = 0, cols - 1 do
		for row = 0, 1 do
			local white = (i + row) % 2 == 0
			box("Check", Vector3.new(2.5, 0.14, 1), CFrame.new(x0 + 1.25 + i * 2.5, top + 0.07, zFinish - 0.5 + row), if white then C.White else C.Black, nil, f)
		end
	end
	local finish = box("FinishBanner", Vector3.new(trackW + 2, 3, 0.4), CFrame.lookAt(Vector3.new(cx, top + 10.5, zFinish), Vector3.new(cx, top + 10.5, zFinish + 1)), C.SapphireDark, nil, f)
	sign(finish, Enum.NormalId.Front, "🏁 FINISH 🏁", C.White)

	-- Horses (anchored, moved by the race script)
	local horses = {}
	local starts = {}
	for i, h in Config.Racing.Horses do
		local lx = x0 + (i - 0.5) * laneW
		local start = CFrame.lookAt(Vector3.new(lx, top + 2.6, zStart), Vector3.new(lx, top + 2.6, zFinish))
		starts[i] = start
		horses[i] = buildHorse(i, start, h.Color, horsesFolder)
	end

	-- Tote board
	local boardPos = Vector3.new(cx, 20, -66)
	box("BoardFrame", Vector3.new(42, 18, 0.5), CFrame.lookAt(boardPos, boardPos + Vector3.zAxis) * CFrame.new(0, 0, 0.5), C.SapphireLight, Enum.Material.Neon, f)
	local board = box("ToteBoard", Vector3.new(40, 16, 0.6), CFrame.lookAt(boardPos, boardPos + Vector3.zAxis), Color3.new(0, 0, 0), nil, f)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = gui
	local rows = 1 + lanes
	for i = 0, lanes do
		local label = Instance.new("TextLabel")
		label.Name = if i == 0 then "Title" else "Line" .. i
		label.LayoutOrder = i
		label.Size = UDim2.fromScale(1, 1 / rows)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = if i == 0 then Enum.Font.FredokaOne else Enum.Font.GothamBold
		label.TextColor3 = if i == 0 then Color3.fromRGB(255, 230, 80) else C.White
		label.TextXAlignment = if i == 0 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		label.Text = if i == 0 then "ELECTRIC DERBY" else ""
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.05, 0)
		pad.PaddingTop = UDim.new(0.1, 0)
		pad.PaddingBottom = UDim.new(0.1, 0)
		pad.Parent = label
		label.Parent = gui
	end
	gui.Parent = board

	-- Betting kiosks: three in front of the start, three along the right side
	for _, x in { cx - 10, cx, cx + 10 } do
		local pos = Vector3.new(x, 0.2, 66)
		kiosk(CFrame.lookAt(pos, pos + Vector3.zAxis), f)
	end
	for _, z in { 35, 10, -15 } do
		local pos = Vector3.new(106, 0.2, z)
		kiosk(CFrame.lookAt(pos, pos - Vector3.xAxis), f)
	end

	-- Grandstand on the left side of the track
	for step = 0, 3 do
		local h = 1 + step * 1.4
		box("Bleacher", Vector3.new(3, h, 90), CFrame.new(x0 - 4 - step * 3, h / 2, 0), Color3.fromRGB(40, 45, 70), Enum.Material.Metal, f)
		box("BleacherEdge", Vector3.new(0.3, 0.2, 90), CFrame.new(x0 - 2.6 - step * 3, h + 0.1, 0), C.SapphireLight, Enum.Material.Neon, f)
	end

	return {
		Horses = horses,
		LaneStarts = starts,
		Length = zStart - zFinish,
		Board = gui,
	}
end

-- Leaderboards: two glowing boards in the lobby ---------------------------------

local function leaderboardBoard(title: string, accent: Color3, pos: Vector3, parent: Instance): SurfaceGui
	local cf = CFrame.lookAt(pos, pos + Vector3.zAxis)
	local m = model(title, parent)
	box("Stand", Vector3.new(3, pos.Y - 9, 2), CFrame.new(pos.X, (pos.Y - 9) / 2, pos.Z - 0.6), C.Gold, Enum.Material.Metal, m)
	box("Frame", Vector3.new(19, 19, 0.4), cf * CFrame.new(0, 0, 0.5), accent, Enum.Material.Neon, m)
	local face = box("Board", Vector3.new(18, 18, 0.6), cf, C.SapphireDark, nil, m)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = gui
	local size = Config.Leaderboards.Size
	for i = 0, size do
		local label = Instance.new("TextLabel")
		label.Name = if i == 0 then "Title" else "Row" .. i
		label.LayoutOrder = i
		label.Size = UDim2.fromScale(1, if i == 0 then 0.16 else 0.84 / size)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = if i == 0 then Enum.Font.FredokaOne else Enum.Font.GothamBold
		label.TextColor3 = if i == 0 then accent else C.White
		label.TextXAlignment = if i == 0 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		label.Text = if i == 0 then title else string.format("%d.  —", i)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.06, 0)
		pad.PaddingRight = UDim.new(0.06, 0)
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = label
		label.Parent = gui
	end
	gui.Parent = face
	prompt(face, "Leaderboard", "View Leaderboards", title)
	return gui
end

local function buildLeaderboards()
	local f = folder("Leaderboards")
	return {
		Chips = leaderboardBoard("🏆 MOST CHIPS", C.Gold, Vector3.new(-28, 13, 24), f),
		BiggestWin = leaderboardBoard("💎 BIGGEST WIN", C.SapphireLight, Vector3.new(28, 13, 24), f),
	}
end

-- Entry point ----------------------------------------------------------------

function MapBuilder.Build()
	clearDefaults()
	setupLighting()

	-- Collision groups for the VIP door: VIP players pass through it, everyone else bumps into it.
	for _, group in { "VIPDoor", "VIPPlayer" } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("VIPDoor", "VIPPlayer", false)

	root = Instance.new("Folder")
	root.Name = "SapphireCasino"
	root.Parent = workspace

	buildShell()
	buildOutside()
	buildLobby()
	buildSlots()
	buildTables()
	return {
		Track = buildDerby(),
		Leaderboards = buildLeaderboards(),
		Lounge = buildLounge(),
	}
end

return MapBuilder
