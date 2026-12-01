-- Spiellogik auf dem Server: Coins, Eier-Kreislauf, Enten, Upgrades und Fortschritt.
-- Jede Funktion gibt true oder false plus Meldung zurueck, damit die UI reagieren kann.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.BreedADuck.Shared
local Config = require(Shared.Config)
local Rarities = require(Shared.Rarities)
local DuckData = require(Shared.DuckData)
local EggData = require(Shared.EggData)
local UpgradeData = require(Shared.UpgradeData)
local BiomeData = require(Shared.BiomeData)
local DecorData = require(Shared.DecorData)
local ProgressData = require(Shared.ProgressData)
local Formulas = require(Shared.Formulas)
local EventData = require(Shared.EventData)
local MutationData = require(Shared.MutationData)
local Format = require(Shared.Format)

local Session = require(script.Parent.Session)
local PlotService = require(script.Parent.PlotService)
local MutationService = require(script.Parent.MutationService)

local GameService = {}

-- Erweiterungen (Gold, Quests, Candy-Event, Gamepasses) haengen sich ueber Hooks ein,
-- statt die Spiellogik hier zu veraendern. Fehler in einem Hook stoppen das Spiel nicht.
local hooks: {[string]: {(...any) -> any}} = {}

function GameService.on(name: string, callback: (...any) -> any)
	hooks[name] = hooks[name] or {}
	table.insert(hooks[name], callback)
end

local function emit(name: string, ...: any)
	for _, callback in ipairs(hooks[name] or {}) do
		local ok, err = pcall(callback, ...)
		if not ok then
			warn("[BreedADuck] Hook " .. name .. ": " .. tostring(err))
		end
	end
end
GameService.emit = emit

-- Hook, der einen Wert umformen darf (z. B. welche Ente schluepft)
local function transform(name: string, value: any, ...: any): any
	for _, callback in ipairs(hooks[name] or {}) do
		local ok, result = pcall(callback, value, ...)
		if not ok then
			warn("[BreedADuck] Hook " .. name .. ": " .. tostring(result))
		elseif result ~= nil then
			value = result
		end
	end
	return value
end

-- Kauf von Eiern mit Gold/Candy/Ducklings (setzt der ShopService)
GameService.buySpecialEgg = nil :: ((any, any, number) -> (boolean, string?))?
-- Pet Eggs (eigenes System, setzt der PetService) und Egg-Stock (setzt der StockService)
GameService.buyPetEgg = nil :: ((any, string, number) -> (boolean, string?))?
GameService.stockCheck = nil :: ((any, string, number) -> (boolean, string?))?
GameService.stockCommit = nil :: ((any, string, number) -> ())?

local HIGHLIGHT_RARITY = 5 -- ab Legendary wird der ganze Server informiert
local RARITY_STATS = {[3] = "rareHatched", [4] = "epicHatched", [5] = "legendaryHatched", [6] = "mythicHatched", [7] = "secretHatched"}

local function count(map: any): number
	local total = 0
	for _ in pairs(map) do
		total += 1
	end
	return total
end

local function nextUid(data: any): string
	local uid = tostring(data.nextUid)
	data.nextUid += 1
	return uid
end

local function updateLeaderstats(session: any)
	local stats = session.player:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = session.data.coins
		stats.Enten.Value = count(session.data.ducks)
	end
end

-- Coins ---------------------------------------------------------------------
function GameService.addCoins(session: any, amount: number): number
	local value = math.floor(amount)
	if value <= 0 then
		return 0
	end
	local data = session.data
	data.coins += value
	data.stats.coinsEarned += value
	session.checkProgress = true
	Session.touch(session, "coins", "stats")
	updateLeaderstats(session)
	return value
end

local function spend(session: any, amount: number): boolean
	local data = session.data
	if data.coins < amount then
		return false
	end
	data.coins -= amount
	Session.touch(session, "coins")
	updateLeaderstats(session)
	return true
end
GameService.spendCoins = spend

-- Start einer Sitzung ---------------------------------------------------------
function GameService.startSession(session: any)
	local data = session.data
	local player = session.player

	-- Alte Spielstaende umstellen (Glitched Relaxio -> Relaxio + Glitched) und Mutationen am Hof anzeigen
	if MutationService.migrate(data) then
		Session.touch(session, "ducks", "discovered", "stats", "basket")
	end
	for uid, duck in pairs(data.ducks) do
		if duck.p and duck.m then
			MutationService.applyToEntry(session, uid)
		end
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats
	local ducks = Instance.new("IntValue")
	ducks.Name = "Enten"
	ducks.Parent = leaderstats
	leaderstats.Parent = player
	updateLeaderstats(session)

	-- Offline-Einnahmen
	local elapsed = os.time() - (data.lastSeen or 0)
	if (data.lastSeen or 0) > 0 and elapsed >= Config.OFFLINE_MIN_SECONDS then
		local seconds = math.min(elapsed, Config.OFFLINE_MAX_SECONDS)
		local earned = GameService.addCoins(session, Formulas.income(data) * seconds * Config.OFFLINE_RATE)
		if earned > 0 then
			session.offline = {coins = earned, seconds = seconds}
		end
	end

	-- Erstes Ei kommt schnell, die weiteren versetzt
	local clock = os.clock()
	for uid, duck in pairs(data.ducks) do
		if duck.p then
			session.layTimers[uid] = clock + session.rng:NextNumber(2, 5)
		end
	end
	emit("sessionStart", session)
end

-- Enten ---------------------------------------------------------------------
local function placeDuck(session: any, uid: string, spawnX: number?, spawnZ: number?)
	local duck = session.data.ducks[uid]
	duck.p = true
	PlotService.addDuck(session, uid, spawnX, spawnZ)
	MutationService.applyToEntry(session, uid)
	session.layTimers[uid] = os.clock() + Formulas.layInterval(duck, session.data) * session.rng:NextNumber(0.3, 1)
end

local function storeDuck(session: any, uid: string)
	session.data.ducks[uid].p = false
	PlotService.removeDuck(session, uid)
	session.layTimers[uid] = nil
end

function GameService.grantDuck(session: any, duckId: string, spawnX: number?, spawnZ: number?): (string, any, boolean)
	local data = session.data
	local rng = session.rng
	local uid = nextUid(data)
	local quality = math.floor(rng:NextNumber(Config.QUALITY_MIN, Config.QUALITY_MAX) * 1000) / 1000
	local duck = {id = duckId, q = quality, s = rng:NextNumber() < Config.SHINY_CHANCE, p = false, t = os.time()}
	data.ducks[uid] = duck

	local entry = data.discovered[duckId]
	local isNew = entry == nil
	if isNew then
		entry = {n = 0}
		data.discovered[duckId] = entry
		data.stats.uniqueDucks = count(data.discovered)
	end
	entry.n += 1
	if duck.s then
		entry.shiny = true
	end

	if Formulas.placedCount(data) < Formulas.capacity(data) then
		placeDuck(session, uid, spawnX, spawnZ)
	end
	Session.touch(session, "ducks", "discovered", "stats", "nextUid")
	updateLeaderstats(session)
	session.checkProgress = true
	emit("duckGranted", session, uid, duck, isNew)
	return uid, duck, isNew
end

function GameService.setDuckPlaced(session: any, uid: string, placed: boolean): (boolean, string?)
	local data = session.data
	local duck = data.ducks[uid]
	if not duck then
		return false, "Diese Ente gibt es nicht."
	end
	if duck.p == placed then
		return true
	end
	if placed then
		if Formulas.placedCount(data) >= Formulas.capacity(data) then
			return false, "Dein Grundstück ist voll. Erweitere es oder nimm eine Ente herunter."
		end
		placeDuck(session, uid)
	else
		if Formulas.placedCount(data) <= 1 then
			return false, "Mindestens eine Ente muss auf dem Grundstück bleiben."
		end
		storeDuck(session, uid)
	end
	Session.touch(session, "ducks")
	return true
end

-- quiet = true: keine eigene Effekt-Meldung (Sammelverkauf meldet einmal fuer alle)
function GameService.sellDuck(session: any, uid: string, quiet: boolean?): (boolean, string?, number?)
	local data = session.data
	local duck = data.ducks[uid]
	if not duck then
		return false, "Diese Ente gibt es nicht."
	end
	if count(data.ducks) <= 1 then
		return false, "Deine letzte Ente kannst du nicht verkaufen."
	end
	if duck.p and Formulas.placedCount(data) <= 1 then
		return false, "Mindestens eine Ente muss auf dem Grundstück bleiben."
	end
	if duck.p then
		storeDuck(session, uid)
	end
	local value = Formulas.duckValue(duck)
	data.ducks[uid] = nil
	GameService.addCoins(session, value)
	Session.touch(session, "ducks")
	updateLeaderstats(session)
	if not quiet then
		Session.fx(session, "sold", {coins = value, count = 1, duck = true})
	end
	emit("duckSold", session, duck, value)
	return true, nil, value
end

-- Admin: Ente ohne Verkauf entfernen (keine Coins, kein Gold). Die letzte Ente bleibt.
function GameService.removeDuck(session: any, uid: string): (boolean, string?)
	local data = session.data
	local duck = data.ducks[uid]
	if not duck then
		return false, "Diese Ente gibt es nicht (mehr)."
	end
	if count(data.ducks) <= 1 then
		return false, "Die letzte Ente bleibt auf dem Hof."
	end
	if duck.p then
		storeDuck(session, uid)
	end
	data.ducks[uid] = nil
	Session.touch(session, "ducks")
	updateLeaderstats(session)
	if Formulas.placedCount(data) == 0 then
		GameService.autoPlaceBest(session)
	end
	return true
end

-- Setzt die wertvollsten Enten aufs Grundstueck.
function GameService.autoPlaceBest(session: any): (boolean, string?)
	local data = session.data
	local list = {}
	for uid, duck in pairs(data.ducks) do
		table.insert(list, {uid = uid, income = Formulas.duckIncome(duck, data)})
	end
	table.sort(list, function(a, b)
		return a.income > b.income
	end)
	local capacity = Formulas.capacity(data)
	for rank, entry in ipairs(list) do
		if rank > capacity and data.ducks[entry.uid].p then
			storeDuck(session, entry.uid)
		end
	end
	for rank, entry in ipairs(list) do
		if rank <= capacity and not data.ducks[entry.uid].p then
			placeDuck(session, entry.uid)
		end
	end
	Session.touch(session, "ducks")
	return true, "Deine besten Enten sind jetzt auf dem Grundstück."
end

-- Ernte-Eier ------------------------------------------------------------------
local function layEgg(session: any, uid: string, duck: any)
	local def = DuckData.get(duck.id)
	local rng = session.rng
	-- Mutierte Enten legen mutierte Eier (Schluessel wie "sky@charged,frozen"): Wert, Optik und Korb laufen darueber
	local laidKey = EggData.laidKey(def.laid, duck.m)
	if session.nestEggs < Config.NEST_EGG_SLOTS and rng:NextNumber() < 0.3 then
		local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.2, 1.7)
		PlotService.addEgg(session, laidKey, Config.NEST_POS.X + math.cos(angle) * distance, Config.NEST_POS.Y + math.sin(angle) * distance, uid, true)
	else
		local x, z = PlotService.randomLandPoint(session, PlotService.duckHome(session, uid), 5)
		PlotService.addEgg(session, laidKey, x, z, uid, false)
	end
end

function GameService.collect(session: any, ids: {string}): number
	local data = session.data
	local collected, bonus = 0, 0
	local best: string? = nil
	local types = {}
	for _, id in ipairs(ids) do
		local egg = session.eggs[id]
		if egg then
			PlotService.removeEgg(session, id)
			types[egg.type] = (types[egg.type] or 0) + 1
			data.basket[egg.type] = (data.basket[egg.type] or 0) + 1
			bonus += Formulas.collectBonus(egg.type, data)
			collected += 1
			if not best or EggData.laid(egg.type).value > EggData.laid(best).value then
				best = egg.type
			end
		end
	end
	if collected > 0 then
		data.stats.eggsCollected += collected
		Session.touch(session, "basket", "stats")
		GameService.addCoins(session, bonus)
		local payload = {count = collected, coins = math.floor(bonus), best = best}
		emit("collected", session, collected, types, payload)
		Session.fx(session, "collected", payload)
	end
	return collected
end

function GameService.collectAll(session: any): number
	local ids = {}
	for id in pairs(session.eggs) do
		table.insert(ids, id)
	end
	return GameService.collect(session, ids)
end

function GameService.sellAll(session: any): (boolean, string?)
	local data = session.data
	local eggs = Formulas.basketCount(data)
	if eggs == 0 then
		return false, "Dein Korb ist leer. Sammle zuerst Eier ein!"
	end
	local value = Formulas.basketValue(data)
	local sold = data.basket
	data.basket = {}
	data.stats.eggsSold += eggs
	Session.touch(session, "basket", "stats")
	GameService.addCoins(session, value)
	local payload = {coins = value, count = eggs}
	emit("eggsSold", session, eggs, sold, payload)
	Session.fx(session, "sold", payload)
	return true
end

function GameService.sellEggType(session: any, laidId: string): (boolean, string?)
	local data = session.data
	local amount = data.basket[laidId]
	if not amount or amount <= 0 or not EggData.laid(laidId) then
		return false, "Davon hast du keine Eier."
	end
	local value = math.floor(amount * Formulas.eggValue(laidId, data))
	data.basket[laidId] = nil
	data.stats.eggsSold += amount
	Session.touch(session, "basket", "stats")
	GameService.addCoins(session, value)
	local payload = {coins = value, count = amount}
	emit("eggsSold", session, amount, {[laidId] = amount}, payload)
	Session.fx(session, "sold", payload)
	return true
end

-- Brut-Eier -------------------------------------------------------------------
function GameService.buyEgg(session: any, eggId: string, amount: number): (boolean, string?)
	local data = session.data
	local egg = EggData.hatch(eggId)
	if not egg or egg.love then
		return false, "Dieses Ei gibt es nicht im Shop."
	end
	-- Pet Eggs sind ein eigenes System (Pets statt Enten): PetService
	if egg.pet then
		if GameService.buyPetEgg then
			return GameService.buyPetEgg(session, eggId, amount)
		end
		return false, "Pet Eggs gibt es gerade nicht."
	end
	-- Sonstige Eier mit eigener Waehrung laufen ueber den ShopService
	if egg.currency then
		if GameService.buySpecialEgg then
			return GameService.buySpecialEgg(session, egg, amount)
		end
		return false, "Dieses Ei gibt es gerade nicht."
	end
	if data.plotLevel < egg.unlockLevel then
		return false, "Dafür brauchst du Grundstück-Stufe " .. egg.unlockLevel .. "."
	end
	if GameService.stockCheck then
		local ok, message = GameService.stockCheck(session, eggId, amount)
		if not ok then
			return false, message
		end
	end
	local total = egg.price * amount
	if not spend(session, total) then
		return false, "Dafür fehlen dir noch " .. Format.short(total - data.coins) .. " Coins."
	end
	if GameService.stockCommit then
		GameService.stockCommit(session, eggId, amount)
	end
	data.hatchEggs[eggId] = (data.hatchEggs[eggId] or 0) + amount
	Session.touch(session, "hatchEggs")
	Session.fx(session, "bought", {egg = eggId, amount = amount})
	emit("eggsBought", session, eggId, amount)
	return true
end

function GameService.placeEgg(session: any, eggId: string, x: number, z: number): (boolean, string?)
	local data = session.data
	local egg = EggData.hatch(eggId)
	if egg and egg.pet then
		return false, "Pet Eggs werden nicht ausgebrütet – öffne sie im Pet-Menü."
	end
	if not egg or (data.hatchEggs[eggId] or 0) <= 0 then
		return false, "Du hast dieses Ei nicht im Inventar."
	end
	if count(data.incubating) >= Formulas.hatchSlots(data) then
		return false, "Alle Brutplätze sind belegt. Warte, bis ein Ei geschlüpft ist."
	end
	if count(data.ducks) + count(data.incubating) >= Config.MAX_DUCKS_OWNED then
		return false, "Du hast die maximale Entenzahl erreicht. Verkaufe zuerst eine Ente."
	end
	local free, reason = PlotService.isSpotFree(session, x, z, 1.6)
	if not free then
		return false, reason
	end
	local start = os.time()
	local uid = nextUid(data)
	data.incubating[uid] = {egg = eggId, start = start, ends = start + Formulas.hatchTime(egg, data), x = x, z = z}
	data.hatchEggs[eggId] -= 1
	if data.hatchEggs[eggId] <= 0 then
		data.hatchEggs[eggId] = nil
	end
	PlotService.addIncubator(session, uid)
	Session.touch(session, "hatchEggs", "incubating", "nextUid")
	return true
end

local function hatch(session: any, uid: string, incubating: any)
	local data = session.data
	local player = session.player
	local egg = EggData.hatch(incubating.egg)
	data.incubating[uid] = nil
	PlotService.removeIncubator(session, uid)
	Session.touch(session, "incubating")
	if not egg then
		return
	end

	local duckId = EggData.roll(egg, session.rng)
	if EventData.active() == "luckymoon" then
		local second = EggData.roll(egg, session.rng)
		if Rarities.index(DuckData.get(second).rarity) > Rarities.index(DuckData.get(duckId).rarity) then
			duckId = second
		end
	end
	-- Gluecks-Boni (Lucky Breeding, Gluecks-Boost) und Candy-Event
	duckId = transform("rollDuck", duckId, session, egg, incubating)
	if not DuckData.get(duckId) then
		duckId = EggData.roll(egg, session.rng)
	end
	local duckUid, duck, isNew = GameService.grantDuck(session, duckId, incubating.x, incubating.z)
	local def = DuckData.get(duckId)
	local rarityIndex = Rarities.index(def.rarity)

	local stats = data.stats
	stats.ducksHatched += 1
	for threshold = 3, rarityIndex do
		stats[RARITY_STATS[threshold]] += 1
	end
	if duck.s then
		stats.shinyHatched += 1
	end

	local payload = {
		duck = duckId, uid = duckUid, shiny = duck.s, quality = duck.q, isNew = isNew, placed = duck.p,
		egg = incubating.egg, x = incubating.x, z = incubating.z,
	}
	emit("hatched", session, duckUid, duck, def, egg, isNew, payload)
	-- Auto-Verkauf (QuickSell) kann die Ente schon wieder verkauft haben: dann keine Schlupf-Szene
	if data.ducks[duckUid] then
		Session.fx(session, "hatched", payload)
	end
	if rarityIndex >= HIGHLIGHT_RARITY then
		Session.broadcast(player.DisplayName .. " hat " .. def.name .. " (" .. def.rarity .. ") ausgebrütet!", "rare")
		ReplicatedStorage.BreedADuck.Remotes.Fx:FireAllClients("globalHatch", {
			player = player.DisplayName, userId = player.UserId, duck = duckId, rarity = def.rarity,
			plot = session.plot and session.plot:GetAttribute("Index"), x = incubating.x, z = incubating.z,
		})
	end
end

function GameService.breed(session: any, uidA: string, uidB: string): (boolean, string?)
	local data = session.data
	local duckA, duckB = data.ducks[uidA], data.ducks[uidB]
	if uidA == uidB or not duckA or not duckB then
		return false, "Wähle zwei verschiedene Enten aus."
	end
	local now = os.time()
	if (duckA.b or 0) > now or (duckB.b or 0) > now then
		return false, "Eine der Enten ruht sich noch aus."
	end

	local indexA = Rarities.index(DuckData.get(duckA.id).rarity)
	local indexB = Rarities.index(DuckData.get(duckB.id).rarity)

	if math.abs(indexA - indexB) > 1 then
		return false, "Diese Seltenheiten passen nicht zusammen."
	end
	local tier = math.min(math.max(indexA, indexB), #Rarities.Order)
	local cost = Config.BREED_COST[tier]
	if not cost then
		return false, "Für diese Stufe gibt es keine Zucht."
	end





	if not spend(session, cost) then
		return false, "Die Zucht kostet " .. Format.short(cost) .. " Coins."
	end
	duckA.b = now + Config.BREED_COOLDOWN
	duckB.b = now + Config.BREED_COOLDOWN
	local eggId = "love_" .. tier
	data.hatchEggs[eggId] = (data.hatchEggs[eggId] or 0) + 1
	data.stats.eggsBred += 1
	session.checkProgress = true
	Session.touch(session, "ducks", "hatchEggs", "stats")
	Session.fx(session, "bred", {egg = eggId})
	emit("bred", session, eggId)
	return true
end

-- Upgrades --------------------------------------------------------------------
function GameService.buyUpgrade(session: any, id: string): (boolean, string?)
	local data = session.data
	local upgrade = UpgradeData.get(id)
	if not upgrade then
		return false, "Dieses Upgrade gibt es nicht."
	end
	local level = Formulas.level(data, id)
	if level >= upgrade.max then
		return false, "Dieses Upgrade ist bereits auf der höchsten Stufe."
	end
	local cost = Formulas.upgradeCost(id, level)
	if not spend(session, cost) then
		return false, "Dafür fehlen dir noch " .. Format.short(cost - data.coins) .. " Coins."
	end
	data.upgrades[id] = level + 1
	Session.touch(session, "upgrades")
	Session.fx(session, "upgraded", {id = id, level = level + 1})
	return true
end

function GameService.upgradePlot(session: any): (boolean, string?)
	local data = session.data
	local nextLevel = Config.PlotLevels[data.plotLevel + 1]
	if not nextLevel then
		return false, "Dein Grundstück hat die maximale Größe."
	end
	if not spend(session, nextLevel.price) then
		return false, "Dafür fehlen dir noch " .. Format.short(nextLevel.price - data.coins) .. " Coins."
	end
	data.plotLevel += 1
	data.stats.plotLevel = data.plotLevel
	session.checkProgress = true
	PlotService.rebuild(session)
	PlotService.rehomeDucks(session)
	Session.touch(session, "plotLevel", "stats")
	Session.fx(session, "plotUpgraded", {level = data.plotLevel})
	return true
end

function GameService.buyBiome(session: any, id: string): (boolean, string?)
	local data = session.data
	local biome = BiomeData.ById[id]
	if not biome then
		return false, "Dieses Biom gibt es nicht."
	end
	if data.biomes[id] then
		return false, "Dieses Biom hast du schon."
	end
	if not spend(session, biome.price) then
		return false, "Dafür fehlen dir noch " .. Format.short(biome.price - data.coins) .. " Coins."
	end
	data.biomes[id] = true
	data.stats.biomesUnlocked = count(data.biomes)
	session.checkProgress = true
	Session.touch(session, "biomes", "stats")
	Session.fx(session, "biomeUnlocked", {id = id})
	return GameService.setBiome(session, id)
end

function GameService.setBiome(session: any, id: string): (boolean, string?)
	local data = session.data
	if not BiomeData.ById[id] or not data.biomes[id] then
		return false, "Dieses Biom ist noch nicht freigeschaltet."
	end
	if data.biome == id then
		return true
	end
	if os.clock() < session.refreshAt then
		return false, "Einen Moment bitte, dein Hof wird gerade umgebaut."
	end
	session.refreshAt = os.clock() + 3
	data.biome = id
	PlotService.rebuild(session)
	Session.touch(session, "biome")
	return true
end

function GameService.setFence(session: any, index: number): (boolean, string?)
	local data = session.data
	if not Config.FenceColors[index] then
		return false, "Diese Farbe gibt es nicht."
	end
	if data.fence == index then
		return true
	end
	if os.clock() < session.refreshAt then
		return false, "Einen Moment bitte, dein Hof wird gerade umgebaut."
	end
	session.refreshAt = os.clock() + 1.5
	data.fence = index
	PlotService.rebuild(session)
	Session.touch(session, "fence")
	return true
end

-- Deko ------------------------------------------------------------------------
function GameService.buyDecor(session: any, id: string, x: number, z: number, rotation: number): (boolean, string?)
	local data = session.data
	local def = DecorData.get(id)
	if not def then
		return false, "Dieses Objekt gibt es nicht."
	end
	if def.premium then
		return false, "Diese Deko gibt es im Shop. Danach stellst du sie aus deinem Deko-Inventar auf."
	end
	if count(data.decor) >= Config.MAX_DECOR then
		return false, "Dein Grundstück hat die maximale Menge an Deko."
	end
	local free, reason = PlotService.isSpotFree(session, x, z, def.radius)
	if not free then
		return false, reason
	end
	if not spend(session, def.price) then
		return false, "Dafür fehlen dir noch " .. Format.short(def.price - data.coins) .. " Coins."
	end
	local uid = nextUid(data)
	data.decor[uid] = {id = id, x = x, z = z, r = rotation % 360}
	PlotService.addDecor(session, uid)
	Session.touch(session, "decor", "nextUid")
	return true
end

function GameService.removeDecor(session: any, uid: string): (boolean, string?)
	local data = session.data
	local decor = data.decor[uid]
	if not decor then
		return false, "Dieses Objekt gibt es nicht."
	end
	local def = DecorData.get(decor.id)
	data.decor[uid] = nil
	PlotService.removeDecor(session, uid)
	Session.touch(session, "decor")
	if def and def.premium then
		-- Premium-Deko geht zurueck ins Deko-Inventar
		data.decorOwned[decor.id] = (data.decorOwned[decor.id] or 0) + 1
		Session.touch(session, "decorOwned")
	elseif def then
		GameService.addCoins(session, def.price * Config.DECOR_REFUND)
	end
	return true
end

-- Stellt Premium-Deko aus dem Deko-Inventar auf
function GameService.placeOwnedDecor(session: any, id: string, x: number, z: number, rotation: number): (boolean, string?)
	local data = session.data
	local def = DecorData.get(id)
	if not def or not def.premium then
		return false, "Dieses Objekt gibt es nicht."
	end
	if (data.decorOwned[id] or 0) <= 0 then
		return false, "Diese Deko hast du nicht im Inventar."
	end
	if count(data.decor) >= Config.MAX_DECOR then
		return false, "Dein Grundstück hat die maximale Menge an Deko."
	end
	local free, reason = PlotService.isSpotFree(session, x, z, def.radius)
	if not free then
		return false, reason
	end
	data.decorOwned[id] -= 1
	if data.decorOwned[id] <= 0 then
		data.decorOwned[id] = nil
	end
	local uid = nextUid(data)
	data.decor[uid] = {id = id, x = x, z = z, r = rotation % 360}
	PlotService.addDecor(session, uid)
	Session.touch(session, "decor", "decorOwned", "nextUid")
	return true
end

-- Tagesbonus ------------------------------------------------------------------
function GameService.claimDaily(session: any): (boolean, string?)
	local data = session.data
	local now = os.time()
	if not Formulas.dailyAvailable(data, now) then
		return false, "Deine Belohnung für heute hast du schon abgeholt."
	end
	local index = Formulas.nextDailyIndex(data, now)
	local today = Formulas.dailyDay(now)
	local daily = data.daily
	daily.streak = (today == daily.lastDay + 1) and daily.streak + 1 or 1
	daily.lastDay = today
	data.stats.bestStreak = math.max(data.stats.bestStreak, daily.streak)

	-- Nur noch die Tagesbelohnung aus ProgressData.DailyExtra (vergibt Features bei "dailyClaimed").
	-- Die fruehere Extra-Belohnung (Coins/Brut-Eier aus ProgressData.Daily) gibt es nicht mehr.
	session.checkProgress = true
	Session.touch(session, "daily", "stats")
	Session.fx(session, "daily", {index = index})
	emit("dailyClaimed", session, index)
	return true
end

-- Achievements -----------------------------------------------------------------
local function checkAchievements(session: any)
	local data = session.data
	for _, achievement in ipairs(ProgressData.Achievements) do
		if not data.achievements[achievement.id] and (data.stats[achievement.stat] or 0) >= achievement.goal then
			data.achievements[achievement.id] = true
			Session.touch(session, "achievements")
			GameService.addCoins(session, achievement.reward)
			Session.fx(session, "achievement", {id = achievement.id})
		end
	end
end

-- Hauptschleife -----------------------------------------------------------------
local function tickSession(session: any, clock: number, time: number)
	local data = session.data

	local limit = Formulas.maxEggsOnPlot(Formulas.placedCount(data))
	for uid, due in pairs(session.layTimers) do
		if clock >= due then
			local duck = data.ducks[uid]
			if not duck or not duck.p then
				session.layTimers[uid] = nil
			elseif session.eggCount >= limit then
				session.layTimers[uid] = clock + 2
			else
				layEgg(session, uid, duck)
				session.layTimers[uid] = clock + Formulas.layInterval(duck, data) * session.rng:NextNumber(0.9, 1.1)
			end
		end
	end

	for uid, incubating in pairs(data.incubating) do
		if time >= incubating.ends then
			hatch(session, uid, incubating)
		end
	end

	local autoInterval = Formulas.autoInterval(data)
	if autoInterval and clock >= session.nextAutoCollect then
		session.nextAutoCollect = clock + autoInterval
		if session.eggCount > 0 then
			GameService.collectAll(session)
		end
	end

	if session.checkProgress then
		session.checkProgress = false
		checkAchievements(session)
	end

	emit("tick", session, clock, time)
end

function GameService.tick()
	local clock, time = os.clock(), os.time()
	for _, session in pairs(Session.all()) do
		if session.ready and session.plot then
			local ok, err = pcall(tickSession, session, clock, time)
			if not ok then
				warn("[BreedADuck] Tick-Fehler: " .. tostring(err))
			end
		end
	end
end

function GameService.playerCount(): number
	return #Players:GetPlayers()
end

return GameService
