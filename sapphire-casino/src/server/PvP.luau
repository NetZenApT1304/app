-- Player vs player rooms: Quick Match, friend invites, and the loop that
-- drives every table. The rules of each game live in an engine module
-- (PvPPoker, PvPDuel); this module seats players, moves them between rooms
-- and sends each player their own view of their table.
--
-- Remotes:
--   PvP (function): "QuickMatch" game stake | "Invite" game stake userId |
--                   "Respond" inviteId accept | "Leave" | "Act" action |
--                   "Players" | "View"
--   PvPEvent (server -> client): "Room" view | "Closed" reason | "Invite" info
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local PV = Config.PvP
local ENGINES = {
	Poker = require(script.Parent.PvPPoker),
	Duel = require(script.Parent.PvPDuel),
}

local PvP = {}

local rooms: { [number]: any } = {}
local roomOf: { [Player]: any } = {}
local invites: { [number]: any } = {}
local lastInvite: { [Player]: number } = {}
local nextId = 0

local function fail(message: string)
	return { ok = false, message = message }
end

local function send(player: Player, kind: string, payload: any)
	if player.Parent == Players then
		Remotes.Events.PvPEvent:FireClient(player, kind, payload)
	end
end

local function push(room)
	for _, p in room.Members do
		local view = room.Engine.View(room, p)
		view.Game = room.Game
		view.Stake = room.Stake
		view.RoomId = room.Id
		view.Private = room.Private
		view.Members = #room.Members
		send(p, "Room", view)
	end
end

local leave -- forward declaration

local function newRoom(gameName: string, stake: number, private: boolean)
	nextId += 1
	local room = {
		Id = nextId,
		Game = gameName,
		Stake = stake,
		Private = private,
		Members = {} :: { Player },
		Engine = ENGINES[gameName],
	}
	room.Push = function()
		push(room)
	end
	room.Kick = function(player: Player, reason: string?)
		leave(player, reason)
	end
	room.Engine.Setup(room)
	rooms[room.Id] = room
	return room
end

leave = function(player: Player, reason: string?)
	local room = roomOf[player]
	if not room then
		return
	end
	roomOf[player] = nil
	local i = table.find(room.Members, player)
	if i then
		table.remove(room.Members, i)
	end
	room.Engine.OnLeave(room, player)
	send(player, "Closed", reason)
	if #room.Members == 0 then
		rooms[room.Id] = nil
	else
		for _, p in room.Members do
			Remotes.Toast(p, player.DisplayName .. " left the table", "info")
		end
		room.Push()
	end
end

local function join(player: Player, room): (boolean, string?)
	if roomOf[player] == room then
		return true
	end
	if #room.Members >= room.Engine.MaxPlayers then
		return false, "That table is full"
	end
	local need = room.Engine.Bankroll(room.Stake)
	if Economy.Get(player) < need then
		return false, "You need " .. Util.FormatChips(need) .. " chips for this table"
	end
	leave(player)
	table.insert(room.Members, player)
	roomOf[player] = room
	room.Engine.OnJoin(room, player)
	for _, p in room.Members do
		if p ~= player then
			Remotes.Toast(p, player.DisplayName .. " sat down", "info")
		end
	end
	room.Push()
	return true
end

local function validGame(gameName: any, stake: any): boolean
	local def = type(gameName) == "string" and ENGINES[gameName] and PV[gameName]
	return def ~= nil and def ~= false and table.find(def.Stakes, stake) ~= nil
end

local actions = {}

function actions.QuickMatch(player: Player, gameName: any, stake: any)
	if not validGame(gameName, stake) then
		return fail("Pick a game and stake")
	end
	-- An open public table at this stake, fullest first so games start sooner
	local best = nil
	for _, room in rooms do
		if not room.Private and room.Game == gameName and room.Stake == stake and room ~= roomOf[player] and #room.Members < room.Engine.MaxPlayers then
			if not best or #room.Members > #best.Members then
				best = room
			end
		end
	end
	local room = best or newRoom(gameName, stake, false)
	local ok, reason = join(player, room)
	if not ok then
		if #room.Members == 0 then
			rooms[room.Id] = nil
		end
		return fail(reason or "Couldn't join")
	end
	return { ok = true, message = if best then "Found a table!" else "Waiting for an opponent..." }
end

function actions.Invite(player: Player, gameName: any, stake: any, userId: any)
	local target = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	if not target or target == player then
		return fail("That player isn't in this server")
	end
	if os.clock() - (lastInvite[player] or 0) < PV.InviteCooldown then
		return fail("Slow down a little")
	end

	-- Invite into the table you're at, or open a private one
	local room = roomOf[player]
	if not room then
		if not validGame(gameName, stake) then
			return fail("Pick a game and stake")
		end
		room = newRoom(gameName, stake, true)
		local ok, reason = join(player, room)
		if not ok then
			rooms[room.Id] = nil
			return fail(reason or "Couldn't open a table")
		end
	end
	if table.find(room.Members, target) then
		return fail(target.DisplayName .. " is already at your table")
	end
	if #room.Members >= room.Engine.MaxPlayers then
		return fail("Your table is full")
	end
	lastInvite[player] = os.clock()

	nextId += 1
	local invite = { Id = nextId, From = player, To = target, RoomId = room.Id, Expires = os.clock() + PV.InviteTimeout }
	invites[invite.Id] = invite
	send(target, "Invite", {
		Id = invite.Id,
		From = player.DisplayName,
		FromUserId = player.UserId,
		Game = room.Game,
		GameName = PV[room.Game].Name,
		Stake = room.Stake,
		Timeout = PV.InviteTimeout,
	})
	return { ok = true, message = "Invite sent to " .. target.DisplayName }
end

function actions.Respond(player: Player, inviteId: any, accept: any)
	local invite = invites[inviteId]
	if not invite or invite.To ~= player then
		return fail("That invite has expired")
	end
	invites[inviteId] = nil
	local room = rooms[invite.RoomId]
	if os.clock() > invite.Expires or not room or not table.find(room.Members, invite.From) then
		return fail("That table has closed")
	end
	if accept ~= true then
		Remotes.Toast(invite.From, player.DisplayName .. " declined your invite", "info")
		return { ok = true }
	end
	local ok, reason = join(player, room)
	if not ok then
		Remotes.Toast(invite.From, player.DisplayName .. " couldn't join: " .. (reason or "?"), "error")
		return fail(reason or "Couldn't join")
	end
	return { ok = true, message = "Joined " .. invite.From.DisplayName .. "'s table" }
end

function actions.Leave(player: Player)
	leave(player)
	return { ok = true }
end

function actions.Act(player: Player, action: any, arg: any)
	local room = roomOf[player]
	if not room then
		return fail("You're not at a table")
	end
	if type(action) ~= "string" then
		return fail("Unknown action")
	end
	local ok, reason = room.Engine.Action(room, player, action, arg)
	if not ok then
		return fail(reason or "You can't do that")
	end
	room.Push()
	return { ok = true }
end

-- Everyone else in the server, for the invite list.
function actions.Players(player: Player)
	local list = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			local room = roomOf[p]
			table.insert(list, {
				UserId = p.UserId,
				Name = p.DisplayName,
				Busy = room ~= nil and room ~= roomOf[player],
			})
		end
	end
	table.sort(list, function(a, b)
		return a.Name:lower() < b.Name:lower()
	end)
	return { ok = true, players = list }
end

function actions.View(player: Player)
	local room = roomOf[player]
	if room then
		room.Push()
	end
	return { ok = true, inRoom = room ~= nil }
end

function PvP.Init()
	Remotes.Functions.PvP.OnServerInvoke = function(player: Player, action: any, ...)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		return handler(player, ...)
	end

	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		lastInvite[player] = nil
		for id, invite in invites do
			if invite.From == player or invite.To == player then
				invites[id] = nil
			end
		end
	end)

	-- One loop drives every table: countdowns, turn timers, next hands.
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, room in rooms do
				local ok, err = pcall(room.Engine.Tick, room, now)
				if not ok then
					warn("[Sapphire] PvP table error:", err)
				end
			end
			for id, invite in invites do
				if now > invite.Expires then
					invites[id] = nil
				end
			end
		end
	end)
end

return PvP
