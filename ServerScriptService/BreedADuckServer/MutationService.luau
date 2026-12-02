--!nonstrict
-- Mutationen: Vergabe an Enten, Mutation Events (automatisch und per Admin-Panel) und Synchronisierung.
--
-- Pfad: ServerScriptService > BreedADuckServer > MutationService
-- Start: im Server-Hauptscript nach den anderen Services einmal  MutationService.init()  aufrufen.
--
-- Eine Ente speichert ihre Mutationen als duck.m = {"charged", "frozen"} (siehe Shared.MutationData).
-- Mutation Events laufen parallel: Admin-Panel kann beliebig viele gleichzeitig starten. Dazu gibt es
-- alle MutationData.AUTO_INTERVAL Sekunden ein automatisches Event (nicht-exklusive Mutationen). Das gilt
-- nur fuer den jeweiligen Server (eigener Zeitplan); der Timer laeuft nur, solange Spieler da sind.
-- Waehrend ein Event laeuft, wuerfelt jeder Spieler alle `tick` Sekunden mit `chance`, ob eine
-- zufaellige Ente (auf dem Hof, ohne diese Mutation) mutiert. Dabei kommt beim Besitzer die Cutscene.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local DuckData = require(Shared:WaitForChild("DuckData"))
local MutationData = require(Shared:WaitForChild("MutationData"))

local Session = require(script.Parent:WaitForChild("Session"))

local MutationService = {}

local rng = Random.new()

-- active[mutationId] = {ends = Serverzeit, nextTick = Serverzeit, source = "auto" | "admin", duration = s}
local active: {[string]: any} = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Replikation: Root-Attribut "MutationEvents" = "charged=1730000000.5;taco=1730000100.2"
-- (Id = Ende in Serverzeit). Der Client zeigt daraus die Event-Kaestchen.
local function publish()
	local parts = {}
	for id, event in pairs(active) do
		table.insert(parts, id .. "=" .. string.format("%.2f", event.ends))
	end
	table.sort(parts)
	Root:SetAttribute("MutationEvents", table.concat(parts, ";"))
end

-- Daten ------------------------------------------------------------------------------------------
-- Alte Spielstaende umstellen (glitched_relaxio -> relaxio + Glitched). Der DataService ruft das
-- direkt nach dem Laden des Spielstands auf. Rueckgabe: wurde etwas geaendert?
function MutationService.migrate(data: any): boolean
	return MutationData.migrateData(data)
end

-- Die Entry-Instanz der Ente auf dem Hof (PlotService legt sie unter plot.Ducks mit der uid als Namen an)
local function plotEntry(session: any, uid: string): Instance?
	local plot = session.plot
	local folder = plot and plot:FindFirstChild("Ducks")
	return folder and folder:FindFirstChild(uid)
end

-- Attribut "Mutations" am Ente-Eintrag: der Client baut die Ente damit mit Mutationsoptik.
-- PlotService soll beim Anlegen einer Ente ebenfalls MutationService.applyToEntry(session, uid) aufrufen.
function MutationService.applyToEntry(session: any, uid: string)
	local duck = session.data.ducks[uid]
	local entry = plotEntry(session, uid)
	if duck and entry then
		local key = MutationData.key(duck.m)
		entry:SetAttribute("Mutations", key ~= "" and key or nil)
	end
end

-- Mutationen setzen -------------------------------------------------------------------------
-- Ersetzt alle Mutationen der Ente durch "list". options.cutscene: Cutscene beim Besitzer
-- (nur fuer die neu dazugekommenen Mutationen, eine nach der anderen).
-- Rueckgabe: ok, Meldung
function MutationService.setMutations(session: any, uid: string, list: any, options: any?): (boolean, string?)
	local opts = options or {}
	local duck = session.data.ducks[uid]
	if not duck then
		return false, "Ente nicht gefunden."
	end
	local before = MutationData.normalize(duck.m)
	local after = MutationData.normalize(list)
	if #after == 0 then
		duck.m = nil
	else
		duck.m = after
	end

	local added = {}
	for _, id in ipairs(after) do
		if not table.find(before, id) then
			table.insert(added, id)
		end
	end

	MutationService.applyToEntry(session, uid)
	Session.touch(session, "ducks")

	if opts.cutscene ~= false and #added > 0 then
		-- Eine Cutscene je neue Mutation, nacheinander (Client stellt sie in eine Warteschlange)
		local stepBefore = table.clone(before)
		for _, id in ipairs(added) do
			local stepAfter = MutationData.merge(stepBefore, {id})
			Session.fx(session, "mutation", {
				uid = uid, duck = duck.id, added = id, before = stepBefore, after = stepAfter,
				shiny = duck.s == true, event = opts.event,
			})
			stepBefore = stepAfter
		end
	end
	return true
end

function MutationService.add(session: any, uid: string, id: string, options: any?): (boolean, string?)
	local duck = session.data.ducks[uid]
	if not duck then
		return false, "Ente nicht gefunden."
	end
	if not MutationData.get(id) then
		return false, "Unbekannte Mutation."
	end
	if MutationData.has(duck.m, id) then
		return false, "Die Ente hat diese Mutation schon."
	end
	return MutationService.setMutations(session, uid, MutationData.merge(duck.m, {id}), options)
end

function MutationService.remove(session: any, uid: string, id: string): (boolean, string?)
	local duck = session.data.ducks[uid]
	if not duck then
		return false, "Ente nicht gefunden."
	end
	local list = {}
	for _, existing in ipairs(MutationData.normalize(duck.m)) do
		if existing ~= id then
			table.insert(list, existing)
		end
	end
	return MutationService.setMutations(session, uid, list, {cutscene = false})
end

-- Eine zufaellige Ente des Spielers, die diese Mutation noch nicht hat (Hof bevorzugt, sonst Inventar)
local function pickDuck(session: any, id: string): string?
	local placed, other = {}, {}
	for uid, duck in pairs(session.data.ducks) do
		if DuckData.get(duck.id) and not MutationData.has(duck.m, id) then
			table.insert(duck.p and placed or other, uid)
		end
	end
	local pool = #placed > 0 and placed or other
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

-- Events ------------------------------------------------------------------------------------------
function MutationService.isActive(id: string): boolean
	local event = active[id]
	return event ~= nil and event.ends > now()
end

-- Liste der laufenden Events: {{id, ends, source}}
function MutationService.activeList(): {any}
	local list = {}
	for id, event in pairs(active) do
		table.insert(list, {id = id, ends = event.ends, source = event.source})
	end
	table.sort(list, function(a: any, b: any): boolean
		return (MutationData.get(a.id) :: any).order < (MutationData.get(b.id) :: any).order
	end)
	return list
end

-- Startet ein Event (oder verlaengert/ersetzt ein laufendes derselben Mutation).
-- options.duration in Sekunden (sonst die des Events), options.source = "auto" | "admin"
function MutationService.startEvent(id: string, options: any?): (boolean, string?)
	local mutation = MutationData.get(id)
	if not mutation then
		return false, "Unbekannte Mutation."
	end
	local opts = options or {}
	local settings = mutation.event
	local duration = tonumber(opts.duration) or settings.duration
	duration = math.clamp(duration, 5, 3600)
	local time = now()
	local wasRunning = MutationService.isActive(id)
	active[id] = {
		ends = time + duration,
		nextTick = time + settings.tick,
		source = opts.source or "admin",
		duration = duration,
	}
	publish()
	if not wasRunning then
		Root.Remotes.Fx:FireAllClients("mutationEvent", {id = id, action = "start", duration = duration})
	end
	return true
end

function MutationService.stopEvent(id: string): boolean
	if not active[id] then
		return false
	end
	active[id] = nil
	publish()
	Root.Remotes.Fx:FireAllClients("mutationEvent", {id = id, action = "stop"})
	return true
end

function MutationService.stopAll(): number
	local stopped = 0
	for id in pairs(table.clone(active)) do
		if MutationService.stopEvent(id) then
			stopped += 1
		end
	end
	return stopped
end

-- Eine Runde fuer ein Event: jeder Spieler wuerfelt
local function tickEvent(id: string, event: any)
	local settings = (MutationData.get(id) :: any).event
	for _, player in ipairs(Players:GetPlayers()) do
		local session = Session.get(player)
		if session and session.plot and rng:NextNumber() < settings.chance then
			local uid = pickDuck(session, id)
			if uid then
				MutationService.add(session, uid, id, {cutscene = true, event = true})
			end
		end
	end
end

-- Automatisches Event: gilt nur fuer DIESEN Server (jeder Server hat seinen eigenen Zeitplan).
-- Der Timer laeuft nur, solange Spieler auf dem Server sind; ist niemand da, wird er neu gestartet,
-- damit nach einer leeren Phase nicht sofort ein Event startet.
local nextAutoAt: number? = nil
local lastAutoId: string? = nil

local function scheduleAuto()
	nextAutoAt = now() + MutationData.AUTO_INTERVAL * rng:NextNumber(0.85, 1.15)
end

local function autoCycle()
	local time = now()
	if #Players:GetPlayers() == 0 then
		nextAutoAt = nil
		return
	end
	if not nextAutoAt then
		scheduleAuto()
		return
	end
	if time < nextAutoAt then
		return
	end
	local naturals = MutationData.NaturalIds
	if #naturals == 0 then
		scheduleAuto()
		return
	end
	-- zufaellige Mutation, nach Moeglichkeit nicht zweimal dieselbe hintereinander
	local pool = {}
	for _, id in ipairs(naturals) do
		if id ~= lastAutoId or #naturals == 1 then
			table.insert(pool, id)
		end
	end
	local id = pool[rng:NextInteger(1, #pool)]
	lastAutoId = id
	MutationService.startEvent(id, {source = "auto"})
	-- naechstes automatisches Event: Intervall ab Start des laufenden
	scheduleAuto()
end

-- Globale Nachricht (von AdminService.applyGlobal): action = "mutationEvent"
-- message = {mode = "start" | "stop" | "stopAll", id = Mutations-Id, duration = optional}
function MutationService.applyGlobal(message: any)
	if type(message) ~= "table" then
		return
	end
	if message.mode == "stopAll" then
		MutationService.stopAll()
	elseif message.mode == "stop" and type(message.id) == "string" then
		MutationService.stopEvent(message.id)
	elseif message.mode == "start" and type(message.id) == "string" then
		MutationService.startEvent(message.id, {source = "admin", duration = message.duration})
	end
end

local started = false
function MutationService.init()
	if started then
		return
	end
	started = true
	publish()
	task.spawn(function()
		while true do
			task.wait(1)
			local time = now()
			local changed = false
			for id, event in pairs(table.clone(active)) do
				if time >= event.ends then
					active[id] = nil
					changed = true
					Root.Remotes.Fx:FireAllClients("mutationEvent", {id = id, action = "end"})
				elseif time >= event.nextTick then
					event.nextTick = time + (MutationData.get(id) :: any).event.tick
					local ok, err = pcall(tickEvent, id, event)
					if not ok then
						warn("[Mutation] Tick fehlgeschlagen (" .. id .. "): " .. tostring(err))
					end
				end
			end
			if changed then
				publish()
			end
			local ok, err = pcall(autoCycle)
			if not ok then
				warn("[Mutation] Auto-Zyklus fehlgeschlagen: " .. tostring(err))
			end
		end
	end)
end

return MutationService