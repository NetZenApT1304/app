-- VIP Lounge access. Pass holders' characters go in the "VIPPlayer" collision
-- group, which passes through the gold door; everyone else bumps into it.
-- As a backstop (e.g. exploiters noclipping), anyone without the pass found
-- inside the lounge is sent back out.
local Players = game:GetService("Players")

local Remotes = require(script.Parent.Remotes)

export type LoungeRefs = {
	Door: BasePart,
	Min: Vector3,
	Max: Vector3,
	Outside: CFrame,
}

local VIPLounge = {}

local function isVIP(player: Player): boolean
	return player:GetAttribute("VIP") == true
end

local function setGroup(character: Model, vip: boolean)
	local group = if vip then "VIPPlayer" else "Default"
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function watchCharacter(player: Player, character: Model)
	setGroup(character, isVIP(player))
	-- Accessories and tools added later need the right group too
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = if isVIP(player) then "VIPPlayer" else "Default"
		end
	end)
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	if player.Character then
		watchCharacter(player, player.Character)
	end
	-- Buying the pass mid-session opens the door straight away
	player:GetAttributeChangedSignal("VIP"):Connect(function()
		if player.Character then
			setGroup(player.Character, isVIP(player))
		end
		if isVIP(player) then
			Remotes.Toast(player, "⭐ The VIP Lounge is open to you. It's through the gold door behind the tables!", "win")
		end
	end)
end

function VIPLounge.Init(refs: LoungeRefs)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end

	local lastWarned: { [Player]: number } = {}
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				local character = p.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and not isVIP(p) then
					local pos = root.Position
					local inside = pos.X > refs.Min.X
						and pos.X < refs.Max.X
						and pos.Y > refs.Min.Y
						and pos.Y < refs.Max.Y
						and pos.Z > refs.Min.Z
						and pos.Z < refs.Max.Z
					if inside then
						root.CFrame = refs.Outside
						if os.clock() - (lastWarned[p] or 0) > 5 then
							lastWarned[p] = os.clock()
							Remotes.Toast(p, "The VIP Lounge needs a VIP Lounge Pass. Talk to the bouncer!", "error")
						end
					end
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(p)
		lastWarned[p] = nil
	end)
end

return VIPLounge
