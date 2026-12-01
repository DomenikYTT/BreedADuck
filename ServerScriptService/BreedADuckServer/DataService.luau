-- DATASERVICE.lua

-- Laedt und speichert Spielstaende.
-- Session-Lock: Ein Spielstand gehoert immer nur einem Server. So kann ein schneller
-- Serverwechsel keine neueren Daten mit alten ueberschreiben.
-- Ohne DataStore-Zugriff (unveroeffentlichter Ort, Studio ohne API-Freigabe) laeuft
-- derselbe Ablauf gegen einen Speicher-Store; es wird dann nichts dauerhaft gesichert.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local Config = require(Shared.Config)
local UpgradeData = require(Shared.UpgradeData)
local PetEggData = require(Shared:WaitForChild("PetEggData"))
local MutationData = require(Shared:WaitForChild("MutationData"))

local DataService = {}
DataService.persistent = true

local LOCK_RETRY_SECONDS = 5
local LOAD_ATTEMPTS = 34
local SAVE_ATTEMPTS = 4

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in pairs(value) do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function newMemoryStore()
	local records = {}
	local store = {}
	function store:UpdateAsync(key: string, transform: (any) -> any)
		local result = transform(deepCopy(records[key]))
		if result ~= nil then
			records[key] = deepCopy(result)
		end
		return result
	end
	return store
end

local function openStore(): any
	-- Nur im Studio: Test-Modus mit frischem Spielstand im Speicher (Attribut "StudioMemoryStore"
	-- an ServerStorage). Echte Spielstaende werden dann weder gelesen noch geschrieben.
	if RunService:IsStudio() and game:GetService("ServerStorage"):GetAttribute("StudioMemoryStore") == true then
		DataService.persistent = false
		warn("[BreedADuck] Studio-Testmodus: frischer Spielstand im Speicher, es wird nichts gespeichert.")
		return newMemoryStore()
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if ok and RunService:IsStudio() then
		ok = pcall(function()
			store:GetAsync("__probe")
		end)
	end
	if ok then
		return store
	end
	DataService.persistent = false
	warn("[BreedADuck] Kein DataStore-Zugriff: Fortschritt wird nur fuer diese Sitzung gehalten.")
	return newMemoryStore()
end

local store = openStore()
local profiles: {[Player]: any} = {}

function DataService.newData(): any
	local upgrades = {}
	for _, upgrade in ipairs(UpgradeData.List) do
		upgrades[upgrade.id] = 0
	end
	return {
		schema = Config.SCHEMA_VERSION,
		coins = Config.START_COINS,
		ducks = {["1"] = {id = Config.STARTER_DUCK, q = 1, s = false, p = true, t = 0}},
		nextUid = 2,
		hatchEggs = {},
		basket = {},
		incubating = {},
		upgrades = upgrades,
		plotLevel = 1,
		biome = "meadow",
		biomes = {meadow = true},
		fence = 1,
		decor = {},
		discovered = {[Config.STARTER_DUCK] = {n = 1}},
		achievements = {},
		daily = {streak = 0, lastDay = 0},
		stats = {
			ducksHatched = 0, eggsCollected = 0, eggsSold = 0, coinsEarned = 0, uniqueDucks = 1,
			rareHatched = 0, epicHatched = 0, legendaryHatched = 0, mythicHatched = 0, secretHatched = 0,
			shinyHatched = 0, eggsBred = 0, plotLevel = 1, biomesUnlocked = 1, bestStreak = 0,
			goldEarned = 0, ducksSold = 0, candyCollected = 0, candyHatched = 0, wheelSpins = 0,
			questsDone = 0, ducklingsBought = 0, playMinutes = 0, petsHatched = 0, petEggsOpened = 0,
		},
		-- Shop-Update: Waehrungen, Gamepasses, Boosts, Quests, Candy-Event, VIP
		gold = 0,
		ducklings = 0,
		candy = 0,
		passes = {}, -- wird bei jedem Beitritt ueber MarketplaceService neu geprueft
		boosts = {}, -- id -> Ablaufzeit (os.time)
		decorOwned = {}, -- Premium-Deko im Inventar: id -> Anzahl
		quests = {day = 0, list = {}, bonus = false},
		candyEvent = {hatched = 0, claimed = {}, eventKey = 0, freeSpins = 0},
		vip = {welcome = false, lastDaily = 0},
		receipts = {}, -- zuletzt verarbeitete PurchaseIds (Schutz vor doppelten Gutschriften)
		passGrants = {}, -- vom Team geschenkte Gamepasses (Admin-Panel): key -> true
		titles = {},
		title = "",
		autoSell = {}, -- QuickSell: Seltenheit -> true
		limited = {week = 0, bought = {}},
		settings = {
			tutorialSkipped = false,
			music = 0.5,
			sfx = 0.8,
			event_music = 0.5,
			admin_abuse = 0.5,
			hatchCam = true,
			particles = true,
			shadows = true,
			duckLabels = true,
			outlines = false,
			no_quack = false,
			uiScale = 1,
			language = "en_us"
		},
		story = {intro = false, companion = false},
		-- Pet-System (Major Update): eigenes Inventar neben den Enten
		pets = {}, -- petId -> Anzahl
		petEquip = {}, -- ausgeruestete petIds (gleiche Art mehrfach moeglich)
		petFav = {}, -- petId -> true (Favoriten werden nie freigelassen)
		petEggs = {}, -- Pet Eggs im Inventar: eggId -> Anzahl
		petIndex = {}, -- Pet-Index: petId -> {n = gefunden, t = erstes Mal}
		stockBought = {cycle = 0, eggs = {}}, -- Egg-Stock: im aktuellen Restock gekaufte Eier
		petSlotGold = false, -- Pet-Platz 2 (fuer Gold gekauft); Platz 3/4 sind Gamepasses
		-- Brutplatz-Design (IncubatorService): Auswahl und gekaufte Teile ("skin:nest" -> true)
		incubatorStyle = {skin = "stone", color = "gold", effect = "sparkle", decor = "none"},
		incubatorOwned = {},
		-- Event-Welten (EventHubService): Sammel-Fortschritt im laufenden Event (key = Event-Ende)
		eventHub = {key = 0, event = "", count = 0, claimed = false},
		lastSeen = 0,
		playtime = 0,
		redeemedCodes = {},
	}
end

-- Ergaenzt fehlende Felder, wenn neue Spielversionen Daten hinzufuegen.
local function reconcile(target: any, template: any)
	for key, value in pairs(template) do
		if target[key] == nil then
			target[key] = deepCopy(value)
		elseif type(value) == "table" and type(target[key]) == "table" and key ~= "ducks" and key ~= "discovered" then
			reconcile(target[key], value)
		end
	end
end

local function migrate(data: any)
	reconcile(data, DataService.newData())
	if (data.schema or 1) < 2 then
		-- Pet Eggs waren frueher Enten-Eier: Inventar und laufende Bruten ins Pet-Inventar
		for _, id in ipairs(PetEggData.LegacyIds) do
			local amount = data.hatchEggs[id]
			if type(amount) == "number" and amount > 0 then
				data.petEggs[id] = (data.petEggs[id] or 0) + amount
			end
			data.hatchEggs[id] = nil
		end
		for uid, incubating in pairs(data.incubating) do
			if type(incubating) == "table" and PetEggData.get(incubating.egg) then
				data.petEggs[incubating.egg] = (data.petEggs[incubating.egg] or 0) + 1
				data.incubating[uid] = nil
			end
		end
	end
	-- Mutationen: Glitched Relaxio -> Relaxio + Glitched (Enten, Entdeckt-Liste, Korb). Laeuft auch fuer
	-- peek/editOffline, damit das Admin-Panel alte Spielstaende richtig sieht.
	MutationData.migrateData(data)
	data.schema = Config.SCHEMA_VERSION
end

function DataService.get(player: Player): any
	return profiles[player]
end

-- Liefert den Datensatz oder nil, wenn nicht sicher geladen werden konnte.
function DataService.load(player: Player): any
	local key = "Player_" .. player.UserId
	for attempt = 1, LOAD_ATTEMPTS do
		local loaded, lockedByOther
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old: any)
				local data = old or DataService.newData()
				local lock = data.lock
				local now = os.time()
				if lock and lock.job ~= game.JobId and now - lock.time < Config.SESSION_LOCK_SECONDS then
					lockedByOther = true
					return nil
				end
				data.lock = {job = game.JobId, time = now}
				loaded = data
				return data
			end)
		end)
		if ok and loaded then
			migrate(loaded)
			local Music = require(script.Parent:WaitForChild("MusicService"))
			if type(Music.migrate) == "function" then
				Music.migrate(loaded)
			end
			local profile = {player = player, key = key, data = loaded, released = false, invalid = false}
			profiles[player] = profile
			return loaded
		end
		if not ok then
			warn("[BreedADuck] Laden fehlgeschlagen (Versuch " .. attempt .. "): " .. tostring(err))
		end
		if not player:IsDescendantOf(game) then
			return nil
		end
		task.wait(lockedByOther and LOCK_RETRY_SECONDS or math.min(2 * attempt, LOCK_RETRY_SECONDS))
	end
	return nil
end

-- Schreibt den Spielstand. release = true gibt den Session-Lock frei.
function DataService.save(player: Player, release: boolean?): boolean
	local profile = profiles[player]
	if not profile or profile.invalid or profile.released then
		return false
	end
	while profile.saving do
		task.wait(0.1)
	end
	if profile.released then
		return false
	end
	-- Nur im Studio: Test-Sitzung ohne Speichern (Attribut "StudioNoSave" am Spieler). Der echte
	-- Spielstand bleibt unveraendert, am Ende wird nur der Session-Lock wieder freigegeben.
	if RunService:IsStudio() and player:GetAttribute("StudioNoSave") == true then
		if release then
			profile.released = true
			pcall(function()
				store:UpdateAsync(profile.key, function(old: any)
					if old and old.lock and old.lock.job == game.JobId then
						old.lock = nil
						return old
					end
					return nil
				end)
			end)
		end
		return true
	end
	profile.saving = true
	if release then
		profile.released = true
	end

	local data = profile.data
	data.lastSeen = os.time()
	local saved, stolen = false, false
	for attempt = 1, SAVE_ATTEMPTS do
		local ok, err = pcall(function()
			store:UpdateAsync(profile.key, function(old: any)
				if old and old.lock and old.lock.job ~= game.JobId then
					stolen = true
					return nil
				end
				data.lock = (not release) and {job = game.JobId, time = os.time()} or nil
				saved = true
				return data
			end)
		end)
		if ok and (saved or stolen) then
			break
		end
		if not ok then
			warn("[BreedADuck] Speichern fehlgeschlagen (Versuch " .. attempt .. "): " .. tostring(err))
		end
		task.wait(1.5 * attempt)
	end
	profile.saving = false

	if stolen then
		profile.invalid = true
		player:Kick("Dein Spielstand wird gerade auf einem anderen Server benutzt. Bitte tritt erneut bei.")
	end
	return saved
end

function DataService.remove(player: Player)
	profiles[player] = nil
end
-- Admin-Reset: schreibt den (bereits zurueckgesetzten) Spielstand sofort in den DataStore und
-- ueberschreibt damit den alten Eintrag komplett. Das Session-Lock bleibt dabei erhalten.
function DataService.saveNow(player: Player): boolean
	return DataService.save(player, false)
end


-- Liest den gespeicherten Spielstand eines beliebigen Spielers (nur eine Kopie, kein Lock,
-- nichts wird veraendert). Rueckgabe: daten (oder nil, wenn es keinen Spielstand gibt), ok, fehler
function DataService.peek(userId: number): (any, boolean, string?)
	local key = "Player_" .. userId
	local snapshot
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old: any)
			snapshot = deepCopy(old)
			return nil -- nil = nichts schreiben
		end)
	end)
	if not ok then
		return nil, false, tostring(err)
	end
	if snapshot then
		migrate(snapshot)
	end
	return snapshot, true, nil
end

-- Aendert den gespeicherten Spielstand eines Spielers, der NICHT auf diesem Server online ist.
-- mutate(data) darf false, "Grund" zurueckgeben, um abzubrechen. Das Lock bleibt unveraendert.
-- Rueckgabe: ok, grund ("missing" | "locked" | "online" | "cancelled" | "error"), detail
--   locked = ein anderer Server haelt den Spielstand gerade (Spieler dort online)
function DataService.editOffline(userId: number, mutate: (any) -> (boolean?, string?)): (boolean, string?, string?)
	local key = "Player_" .. userId
	local state: any = {}
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old: any)
			state = {}
			if game:GetService("Players"):GetPlayerByUserId(userId) then
				state.reason = "online"
				return nil
			end
			if old == nil then
				state.reason = "missing"
				return nil
			end
			local lock = old.lock
			if lock and lock.job ~= game.JobId and os.time() - lock.time < Config.SESSION_LOCK_SECONDS then
				state.reason = "locked"
				return nil
			end
			migrate(old)
			local result, message = mutate(old)
			if result == false then
				state.reason = "cancelled"
				state.message = message
				return nil
			end
			state.done = true
			return old
		end)
	end)
	if not ok then
		return false, "error", tostring(err)
	end
	if state.done then
		return true, nil, nil
	end
	return false, state.reason or "error", state.message
end




-- Loescht den gespeicherten Spielstand eines Spielers, der NICHT auf diesem Server online ist.
-- Ist er auf einem anderen Server aktiv (Lock frisch), wird nichts geloescht.
function DataService.wipeOffline(userId: number): (boolean, string?)
	local key = "Player_" .. userId
	local blocked = false
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old: any)
			if old and old.lock and old.lock.job ~= game.JobId and os.time() - old.lock.time < Config.SESSION_LOCK_SECONDS then
				blocked = true
				return nil
			end
			return nil -- nil = Eintrag unveraendert; geloescht wird gleich per RemoveAsync
		end)
		if not blocked and store.RemoveAsync then
			store:RemoveAsync(key)
		end
	end)
	if blocked then
		return false, "Der Spieler ist gerade auf einem anderen Server aktiv."
	end
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end




function DataService.saveAllAndRelease()
	local pending = 0
	for player in pairs(profiles) do
		pending += 1
		task.spawn(function()
			DataService.save(player, true)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

return DataService