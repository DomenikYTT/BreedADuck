-- Nur in Studio aktiv: Testkommandos fuer Playtests. Im veroeffentlichten Spiel laeuft das nie.
-- Kommandos kommen als JSON im Attribut "Command", Antworten stehen in "Result".
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local DataService = require(script.Parent.DataService)
local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)

local DebugBridge = {}

function DebugBridge.init()
	local bridge = Instance.new("Folder")
	bridge.Name = "BreedADuckDebug"
	bridge.Parent = ServerStorage

	local function run(command: string, ...: any): any
		local player = Players:GetPlayers()[1]
		local session = player and Session.get(player)
		if not session then
			return "no session"
		end
		local args = {...}
		if command == "coins" then
			GameService.addCoins(session, args[1])
		elseif command == "egg" then
			session.data.hatchEggs[args[1]] = (session.data.hatchEggs[args[1]] or 0) + (args[2] or 1)
			Session.touch(session, "hatchEggs")
		elseif command == "duck" then
			GameService.grantDuck(session, args[1])
		elseif command == "hatchAs" then
			local uid = GameService.grantDuck(session, args[1], args[3] or 4, args[4] or 6)
			Session.fx(session, "hatched", {
				duck = args[1], uid = uid, shiny = false, quality = 1, isNew = true, placed = true,
				egg = args[2] or "forest", x = args[3] or 4, z = args[4] or 6,
			})
		elseif command == "finishHatch" then
			for _, incubating in pairs(session.data.incubating) do
				incubating.ends = os.time()
			end
		elseif command == "action" then
			return HttpService:JSONEncode(Actions.onInvoke(player, table.unpack(args)))
		elseif command == "set" then
			session.data[args[1]] = args[2]
			Session.touch(session, args[1])
		elseif command == "save" then
			return DataService.save(player)
		elseif command == "state" then
			local copy = table.clone(session.data)
			copy.lock = nil
			copy.settings = nil
			copy.achievements = nil
			return HttpService:JSONEncode(copy)
		elseif command == "eggs" then
			return session.eggCount
		elseif command == "persistent" then
			return DataService.persistent
		elseif command == "hub" then
			-- Event-Welten: Sammel-Objekte und Fortschritt des Spielers
			return HttpService:JSONEncode(require(script.Parent.EventHubService).debug(session))
		elseif command == "tp" then
			local character = player.Character
			if character then
				character:PivotTo(CFrame.new(args[1], args[2], args[3]))
			end
		end
		return "ok"
	end

	bridge:GetAttributeChangedSignal("Command"):Connect(function()
		local ok, response = pcall(function()
			return run(table.unpack(HttpService:JSONDecode(bridge:GetAttribute("Command"))))
		end)
		bridge:SetAttribute("Result", tostring(ok) .. ": " .. tostring(response))
		bridge:SetAttribute("Seq", (bridge:GetAttribute("Seq") or 0) + 1)
	end)
end

return DebugBridge
