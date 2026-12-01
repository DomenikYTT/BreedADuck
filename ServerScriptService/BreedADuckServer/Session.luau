-- Laufzeit-Zustand je Spieler und die Verbindung zum Client.
-- Geaenderte Datenfelder werden gesammelt und einmal pro Frame geschickt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = ReplicatedStorage.BreedADuck.Remotes

local Session = {}

local sessions: {[Player]: any} = {}

function Session.create(player: Player, data: any): any
	local session = {
		player = player,
		data = data,
		dirty = {},
		plot = nil,
		layTimers = {},
		eggs = {},
		eggCount = 0,
		nextEggId = 1,
		nestEggs = 0,
		nextAutoCollect = 0,
		checkProgress = true,
		refreshAt = 0,
		rng = Random.new(),
		offline = nil,
		ready = false,
	}
	sessions[player] = session
	return session
end

function Session.get(player: Player): any
	return sessions[player]
end

function Session.remove(player: Player)
	sessions[player] = nil
end

function Session.all(): {[Player]: any}
	return sessions
end

-- Markiert Top-Level-Felder von data als geaendert.
function Session.touch(session: any, ...: string)
	for _, key in ipairs({...}) do
		session.dirty[key] = true
	end
end

function Session.fx(session: any, kind: string, payload: any)
	Remotes.Fx:FireClient(session.player, kind, payload)
end

function Session.notify(session: any, text: string, style: string?)
	Remotes.Notify:FireClient(session.player, text, style or "info")
end

function Session.broadcast(text: string, style: string?)
	Remotes.Notify:FireAllClients(text, style or "info")
end

RunService.Heartbeat:Connect(function()
	for player, session in pairs(sessions) do
		if session.ready and next(session.dirty) then
			local patch = {}
			for key in pairs(session.dirty) do
				patch[key] = session.data[key]
			end
			session.dirty = {}
			Remotes.StateUpdate:FireClient(player, patch)
		end
	end
end)

return Session
