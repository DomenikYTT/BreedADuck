-- Event-Welten im Hub (Major Update): Sammel-Objekte waehrend eines Events.
-- Jeder Spieler bekommt eigene Objekte auf dem Marktplatz. Nur der Server legt Position und Ablauf
-- fest, prueft den Abstand der Spielfigur und vergibt die Belohnung. Wer genug sammelt, bekommt
-- einmal je Event das Event-Ei geschenkt. Der Client (Systems.EventWorld) zeigt alles nur an.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Shared = Root.Shared
local EventData = require(Shared.EventData)
local EventWorldData = require(Shared.EventWorldData)
local PetEggData = require(Shared.PetEggData)
local Formulas = require(Shared.Formulas)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local CurrencyService = require(script.Parent.CurrencyService)
local Actions = require(script.Parent.Actions)

local EventHubService = {}

local PICKUP = EventWorldData.Pickup
local REWARDS = EventWorldData.Rewards
local TELEPORT_SPEED = 140 -- schneller bewegt sich niemand ohne Teleport (Studs pro Sekunde)
local IslandSpawns = require(script.Parent.IslandSpawns)
local spotCount = 0

local function eventKey(): number
	return math.floor(Root:GetAttribute("EventEnds") or 0)
end

local function activeEvent(): (string?, any)
	local id = EventData.active()
	return id, EventWorldData.theme(id)
end

local function hubState(session: any): any
	local hub = session.data.eventHub
	if type(hub) ~= "table" then
		hub = {key = 0, event = "", count = 0, claimed = false}
		session.data.eventHub = hub
	end
	return hub
end

local function send(session: any, payload: any)
	Session.fx(session, "hubPickup", payload)
end

local function clearPickups(session: any)
	if session.hubPickups and next(session.hubPickups) then
		send(session, {op = "clear"})
	end
	session.hubPickups = {}
end

-- Neues Event: Fortschritt zuruecksetzen (bleibt beim Wiederbeitritt im selben Event erhalten)
local function setup(session: any, id: string)
	local hub = hubState(session)
	local key = eventKey()
	if hub.key ~= key or hub.event ~= id then
		hub.key = key
		hub.event = id
		hub.count = 0
		hub.claimed = false
		Session.touch(session, "eventHub")
	end
	clearPickups(session)
	session.hubKey = key
	session.hubSeq = session.hubSeq or 0
	session.hubNext = os.clock() + session.rng:NextNumber(0.5, 1.2)
end

local function candyAmount(session: any, base: number): number
	local data = session.data
	local amount = base * (Formulas.boostActive(data, "candy") and 2 or 1) * (1 + Formulas.petBonus(data, "candy"))
	local whole = math.floor(amount)
	if session.rng:NextNumber() < amount - whole then
		whole += 1
	end
	return whole
end

local function incomeCoins(data: any, seconds: number, minimum: number): number
	return math.max(minimum, math.floor(Formulas.income(data) * seconds))
end

-- Platz fuer ein neues Objekt: oft in der Naehe der Spielfigur (falls sie auf dem Platz ist), sonst irgendwo
local function spawn(session: any, id: string, root: BasePart?)
	local point = IslandSpawns.pick(session.rng, root, session.hubPickups, PICKUP.SPACING)
	if not point then
		return
	end
	session.hubSeq += 1
	local pickupId = session.hubSeq
	local position = point + Vector3.new(0, PICKUP.HEIGHT, 0)
	session.hubPickups[pickupId] = {position = position, born = os.clock(), event = id}
	send(session, {op = "add", id = pickupId, event = id, x = position.X, y = position.Y, z = position.Z, life = PICKUP.LIFETIME})
end

-- Belohnung fuer ein eingesammeltes Objekt (Inhalt je Event)
local function reward(session: any, id: string, payload: any)
	local data = session.data
	if id == "starfall" then
		payload.coins = GameService.addCoins(session, incomeCoins(data, REWARDS.STAR_INCOME_SECONDS, REWARDS.STAR_MIN))
	elseif id == "goldrush" then
		payload.gold = CurrencyService.earnGold(session, session.rng:NextNumber(REWARDS.GOLD_MIN, REWARDS.GOLD_MAX))
	elseif id == "luckymoon" then
		payload.coins = GameService.addCoins(session, incomeCoins(data, REWARDS.MOON_INCOME_SECONDS, REWARDS.MOON_MIN))
		if session.rng:NextNumber() < REWARDS.MOON_LUCKY_CHANCE then
			CurrencyService.grant(session, {egg = "pet_lucky"}, "eventHub", true)
			payload.egg = "pet_lucky"
		end
	elseif id == "turbohatch" then
		local now = os.time()
		local count = 0
		local folder = session.plot and session.plot:FindFirstChild("Incubators")
		for uid, incubating in pairs(data.incubating) do
			if incubating.ends > now then
				incubating.ends = math.max(now, incubating.ends - REWARDS.TURBO_SECONDS)
				count += 1
				-- Brutplatz im Hof: der Client liest Start/Ende aus den Attributen
				local entry = folder and folder:FindFirstChild(uid)
				if entry then
					entry:SetAttribute("End", incubating.ends)
				end
			end
		end
		if count > 0 then
			Session.touch(session, "incubating")
			payload.turbo = REWARDS.TURBO_SECONDS
			payload.eggs = count
		else
			payload.coins = GameService.addCoins(session, incomeCoins(data, REWARDS.TURBO_INCOME_SECONDS, 50))
		end
	elseif id == "candy" then
		payload.candy = CurrencyService.add(session, "candy", candyAmount(session, REWARDS.CANDY), "pickup")
	end
end

local function collect(session: any, pickupId: number, pickup: any, id: string)
	session.hubPickups[pickupId] = nil
	local payload = {op = "got", id = pickupId, event = id, x = pickup.position.X, y = pickup.position.Y, z = pickup.position.Z}
	reward(session, id, payload)
	local hub = hubState(session)
	local stats = session.data.stats
	hub.count += 1
	stats.hubPickups = (stats.hubPickups or 0) + 1
	payload.count = hub.count
	Session.touch(session, "eventHub", "stats")
	send(session, payload)
	-- Ziel erreicht: das Event-Ei gibt es geschenkt (einmal je Event)
	local theme = EventWorldData.theme(id)
	local egg = PetEggData.EventEggs[id]
	if theme and egg and not hub.claimed and hub.count >= theme.goal then
		hub.claimed = true
		CurrencyService.grant(session, {egg = egg}, "eventHub", true)
		Session.touch(session, "eventHub")
		Session.fx(session, "hubGoal", {event = id, egg = egg})
	end
end

local function tick(session: any, clock: number)
	local id, theme = activeEvent()
	if not id or not theme then
		if session.hubPickups and next(session.hubPickups) then
			clearPickups(session)
		end
		return
	end
	if session.hubKey ~= eventKey() or hubState(session).event ~= id or not session.hubPickups then
		setup(session, id)
	end
	local character = session.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local canCollect = root ~= nil and humanoid ~= nil and humanoid.Health > 0
	-- Teleport-Schutz: nach einem Sprung ueber die Karte kurz nichts einsammeln
	if root then
		local last = session.hubLastPos
		local lastClock = session.hubLastClock
		if last and lastClock and clock > lastClock then
			local speed = (root.Position - last).Magnitude / (clock - lastClock)
			if speed > TELEPORT_SPEED then
				session.hubBlockUntil = clock + 1.5
			end
		end
		session.hubLastPos = root.Position
		session.hubLastClock = clock
	end
	if clock < (session.hubBlockUntil or 0) then
		canCollect = false
	end
	for pickupId, pickup in pairs(session.hubPickups) do
		if pickup.event ~= id or clock - pickup.born > PICKUP.LIFETIME then
			session.hubPickups[pickupId] = nil
			send(session, {op = "del", id = pickupId})
		elseif canCollect and root and (root.Position - pickup.position).Magnitude <= PICKUP.RADIUS then
			collect(session, pickupId, pickup, id)
		end
	end
	if clock >= (session.hubNext or 0) then
		session.hubNext = clock + session.rng:NextNumber(PICKUP.INTERVAL_MIN, PICKUP.INTERVAL_MAX)
		local count = 0
		for _ in pairs(session.hubPickups) do
			count += 1
		end
		if count < PICKUP.MAX_ACTIVE then
			spawn(session, id, root)
		end
	end
end

-- Event vorbei: Objekte weg, kurze Bilanz fuer alle, die etwas gesammelt haben
local lastEvent: string? = nil
local function onEventChanged()
	local id = EventData.active() or Root:GetAttribute("Event")
	if type(id) == "string" and EventWorldData.theme(id) then
		lastEvent = id
		return
	end
	local endedId = lastEvent
	lastEvent = nil
	local ended = endedId and EventWorldData.theme(endedId)
	if not ended then
		return
	end
	for _, session in pairs(Session.all()) do
		if session.ready then
			clearPickups(session)
			session.hubKey = nil
			local hub = hubState(session)
			if hub.event == endedId and hub.count > 0 then
				local settings = session.data and session.data.settings
				if settings and settings.language == "de" then
					Session.notify(session, ended.world .. " ist vorbei! Du hast " .. hub.count .. " " .. (hub.count == 1 and ended.pickup or ended.pickups) .. " gesammelt.", "info")
				else
					Session.notify(session, (ended.worldEn or ended.world) .. " is over! You collected " .. hub.count .. " " .. (if hub.count == 1 then (ended.pickupEn or ended.pickup) else (ended.pickupsEn or ended.pickups)) .. ".", "info")
				end
			end
		end
	end
end

function EventHubService.init()
	spotCount = IslandSpawns.build()
	if spotCount == 0 then
		warn("[BreedADuck] EventHubService: keine freien Plaetze fuer Sammel-Objekte gefunden.")
	end

	-- Aktuelle Objekte (z. B. nach dem Beitritt mitten im Event oder wenn der Client neu baut)
	Actions.register("HubPickups", function(session: any)
		local id, theme = activeEvent()
		local list = {}
		if id and theme and session.hubPickups then
			local clock = os.clock()
			for pickupId, pickup in pairs(session.hubPickups) do
				table.insert(list, {
					id = pickupId, event = pickup.event, x = pickup.position.X, y = pickup.position.Y, z = pickup.position.Z,
					life = math.max(1, PICKUP.LIFETIME - (clock - pickup.born)),
				})
			end
		end
		return {ok = true, event = id, list = list}
	end)

	GameService.on("tick", tick)
	GameService.on("sessionStart", function(session: any)
		local id, theme = activeEvent()
		if id and theme then
			setup(session, id)
		end
	end)
	Root:GetAttributeChangedSignal("Event"):Connect(onEventChanged)
	Root:GetAttributeChangedSignal("EventEnds"):Connect(onEventChanged)
	onEventChanged()
end

-- Studio-Test (DebugBridge): Zustand der Sammel-Objekte eines Spielers
function EventHubService.debug(session: any): any
	local list = {}
	for pickupId, pickup in pairs(session.hubPickups or {}) do
		table.insert(list, {id = pickupId, x = math.floor(pickup.position.X * 10) / 10, y = math.floor(pickup.position.Y * 10) / 10, z = math.floor(pickup.position.Z * 10) / 10})
	end
	return {spots = spotCount, pickups = list, hub = session.data.eventHub}
end

return EventHubService
