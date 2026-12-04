-- Global leaderboards: Most Chips and Biggest Win, kept in OrderedDataStores
-- so they cover every server. Shown on two boards in the lobby and in the
-- client's leaderboard window.
--
-- Players currently in this server are merged in live, so your score shows up
-- straight away. Without DataStore access (e.g. Studio with API access off)
-- the boards just show this server's players.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Remotes = require(script.Parent.Remotes)

local LC = Config.Leaderboards

export type Entry = { UserId: number, Name: string, Value: number }
export type Boards = { Chips: SurfaceGui?, BiggestWin: SurfaceGui? }

local Leaderboards = {}

-- Which player attribute each board reads for live values
local BOARDS = {
	{ Key = "Chips", Attribute = "Chips", StoreName = LC.ChipsStore },
	{ Key = "BiggestWin", Attribute = "BiggestWin", StoreName = LC.BiggestWinStore },
}

local stores: { [string]: OrderedDataStore } = {}
local globalTop: { [string]: { Entry } } = { Chips = {}, BiggestWin = {} }
local current: { [string]: { Entry } } = { Chips = {}, BiggestWin = {} }
local names: { [number]: string } = {}
local boardGuis: Boards = {}

for _, b in BOARDS do
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(b.StoreName)
	end)
	if ok then
		stores[b.Key] = result
	end
end

local function nameFor(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		names[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok then name else "Player " .. userId
	return names[userId]
end

-- Save a player's numbers. Economy calls this every time it saves them.
function Leaderboards.Submit(player: Player, chips: number, biggestWin: number)
	local values = { Chips = chips, BiggestWin = biggestWin }
	for key, store in stores do
		local value = math.max(0, math.floor(values[key] or 0))
		local ok, err = pcall(function()
			store:SetAsync(tostring(player.UserId), value)
		end)
		if not ok then
			warn("[Sapphire] Leaderboard save failed:", err)
		end
	end
end

local function fetchGlobal(key: string)
	local store = stores[key]
	if not store then
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, LC.Size)
	end)
	if not ok then
		warn("[Sapphire] Leaderboard read failed:", pages)
		return
	end
	local list = {}
	for _, item in pages:GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			table.insert(list, { UserId = userId, Name = nameFor(userId), Value = item.value })
		end
	end
	globalTop[key] = list
end

-- Global top list + live values of players in this server, best first.
local function merged(key: string, attribute: string): { Entry }
	local byUser: { [number]: Entry } = {}
	for _, e in globalTop[key] do
		byUser[e.UserId] = { UserId = e.UserId, Name = e.Name, Value = e.Value }
	end
	for _, p in Players:GetPlayers() do
		local live = p:GetAttribute(attribute)
		if type(live) == "number" then
			local e = byUser[p.UserId]
			if key == "Chips" or not e then
				-- Chips go up and down, so the live number is the true one.
				byUser[p.UserId] = { UserId = p.UserId, Name = p.DisplayName, Value = live }
			elseif live > e.Value then
				e.Value = live
			end
		end
	end
	local list = {}
	for _, e in byUser do
		table.insert(list, e)
	end
	table.sort(list, function(a, b)
		return a.Value > b.Value
	end)
	while #list > LC.Size do
		table.remove(list)
	end
	return list
end

local function drawBoard(gui: SurfaceGui?, list: { Entry })
	if not gui then
		return
	end
	for i = 1, LC.Size do
		local row = gui:FindFirstChild("Row" .. i) :: TextLabel?
		if row then
			local e = list[i]
			row.Text = if e then string.format("%d.  %s  —  %s", i, e.Name, Util.FormatChips(e.Value)) else string.format("%d.  —", i)
			row.TextColor3 = if i == 1
				then Color3.fromRGB(255, 215, 80)
				elseif i == 2 then Color3.fromRGB(215, 220, 235)
				elseif i == 3 then Color3.fromRGB(230, 150, 90)
				else Color3.fromRGB(230, 235, 255)
		end
	end
end

local function rebuild()
	for _, b in BOARDS do
		current[b.Key] = merged(b.Key, b.Attribute)
	end
	drawBoard(boardGuis.Chips, current.Chips)
	drawBoard(boardGuis.BiggestWin, current.BiggestWin)
end

function Leaderboards.Get()
	return current
end

function Leaderboards.Init(boards: Boards)
	boardGuis = boards

	task.spawn(function()
		while true do
			for _, b in BOARDS do
				fetchGlobal(b.Key)
			end
			rebuild()
			-- Live values change often; redraw from them more often than we hit the DataStore.
			for _ = 1, math.max(1, LC.RefreshInterval // 10) do
				task.wait(10)
				rebuild()
			end
		end
	end)
end

return Leaderboards
