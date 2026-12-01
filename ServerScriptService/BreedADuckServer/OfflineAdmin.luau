-- OfflineAdmin.lua  (nur SERVER, neben AdminService)
--
-- Fuehrt Admin-Aktionen bei Spielern aus, die NICHT auf diesem Server sind:
--   * Spieler ist auf einem anderen Server: dort wird er per GlobalAdmin gekickt (der Server speichert
--     dabei und gibt den Session-Lock frei), danach wird sein Spielstand im DataStore geaendert.
--   * Spieler ist offline: der Spielstand wird direkt im DataStore geaendert.
-- Spieler, die auf DIESEM Server sind, laufen weiter ueber die normalen AdminService-Befehle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Shared = Root.Shared
local Config = require(Shared.Config)
local DuckData = require(Shared.DuckData)
local EggData = require(Shared.EggData)
local UpgradeData = require(Shared.UpgradeData)
local BiomeData = require(Shared.BiomeData)
local Format = require(Shared.Format)
local MonetizationData = require(Shared.MonetizationData)
local TitleData = require(Shared.TitleData)
local DecorData = require(Shared.DecorData)
local PetData = require(Shared.PetData)

local DataService = require(script.Parent.DataService)
local GlobalAdmin = require(script.Parent.GlobalAdmin)
local TitleService = require(script.Parent.TitleService)

local OfflineAdmin = {}

local MAX_COINS = 1e15
local CURRENCY_MAX = {gold = 1e12, ducklings = 1e9, candy = 1e9}
local CURRENCY_NAMES = {coins = "Coins", gold = "Gold", ducklings = "Ducklings", candy = "Candy"}
local KICK_REASON = "Ein Admin bearbeitet deinen Spielstand. Du kannst gleich wieder beitreten."
local WAIT_SECONDS = 2
local MAX_TRIES = 12 -- 12 x 2 s = bis zu 24 s auf den Session-Lock warten

local nameCache: {[number]: string} = {}
local inspectCache: {[number]: {at: number, response: any}} = {}
local CACHE_SECONDS = 5

-- Hilfsfunktionen -----------------------------------------------------------------------
local function count(map: any): number
	local total = 0
	for _ in pairs(map) do
		total += 1
	end
	return total
end

local function reply(ok: boolean, message: string?, extra: any?): any
	local response = extra or {}
	response.ok = ok
	response.message = message
	return response
end

local function isString(value: any, maxLength: number?): boolean
	return type(value) == "string" and #value > 0 and #value <= (maxLength or 32)
end

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

local function nameOfUser(userId: number): string
	local online = Players:GetPlayerByUserId(userId)
	if online then
		return online.Name
	end
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	if ok and type(name) == "string" then
		nameCache[userId] = name
		return name
	end
	return "ID " .. tostring(userId)
end

-- Schreiben mit Kick-und-Warten ---------------------------------------------------------
-- mutate(data) darf false, "Grund" zurueckgeben, um abzubrechen.
-- Rueckgabe: ok, fehlermeldung, wurde_gekickt
function OfflineAdmin.apply(userId: number, mutate: (any) -> (boolean?, string?)): (boolean, string?, boolean)
	local kicked = false
	for _ = 1, MAX_TRIES do
		local ok, reason, detail = DataService.editOffline(userId, mutate)
		if ok then
			return true, nil, kicked
		end
		if reason == "locked" then
			if not kicked then
				kicked = true
				pcall(GlobalAdmin.send, {action = "kickUser", userId = userId, reason = KICK_REASON})
			end
			task.wait(WAIT_SECONDS)
		elseif reason == "missing" then
			return false, "Für diese User-ID gibt es keinen Spielstand.", kicked
		elseif reason == "online" then
			return false, "Der Spieler ist auf diesem Server – wähle ihn in der Liste.", kicked
		elseif reason == "cancelled" then
			return false, detail or "Aktion abgebrochen.", kicked
		else
			return false, "Speichern fehlgeschlagen: " .. tostring(detail), kicked
		end
	end
	return false, "Der Spieler ist noch auf einem anderen Server aktiv. Versuch es gleich noch einmal.", kicked
end

-- Aktionen (jede gibt mutate, zusammenfassung zurueck - oder nil, fehlermeldung) --------------
local HANDLERS: {[string]: (any) -> (((any) -> (boolean?, string?))?, string?)} = {}

function HANDLERS.currency(args: any)
	local currency = args.currency or "coins"
	local maxValue = currency == "coins" and MAX_COINS or CURRENCY_MAX[currency]
	if not maxValue then
		return nil, "Ungültige Währung."
	end
	local amount, mode = args.amount, args.mode
	if not isNumber(amount) or amount < 0 or amount > maxValue then
		return nil, "Ungültiger Betrag."
	end
	if mode ~= "give" and mode ~= "take" and mode ~= "set" then
		return nil, "Ungültiger Modus."
	end
	amount = math.floor(amount)
	local verb = mode == "give" and "gegeben" or (mode == "take" and "abgezogen" or "gesetzt")
	return function(data: any)
		local current = data[currency] or 0
		if mode == "give" then
			data[currency] = math.min(maxValue, current + amount)
		elseif mode == "take" then
			data[currency] = math.max(0, current - amount)
		else
			data[currency] = amount
		end
	end, Format.commas(amount) .. " " .. CURRENCY_NAMES[currency] .. " " .. verb
end

function HANDLERS.coins(args: any)
	args.currency = "coins"
	return HANDLERS.currency(args)
end

function HANDLERS.egg(args: any)
	local egg = isString(args.egg) and EggData.hatch(args.egg)
	local amount = args.amount
	if not egg or not isNumber(amount) or amount % 1 ~= 0 or amount < 1 or amount > 1000 then
		return nil, "Ungültiges Ei oder Anzahl."
	end
	return function(data: any)
		local store = egg.pet and data.petEggs or data.hatchEggs
		store[args.egg] = (store[args.egg] or 0) + amount
	end, amount .. "x " .. egg.name .. " gegeben"
end

function HANDLERS.setEgg(args: any)
	local egg = isString(args.egg) and EggData.hatch(args.egg)
	if not egg then
		return nil, "Ungültiges Ei."
	end
	return function(data: any)
		local store = egg.pet and data.petEggs or data.hatchEggs
		local amount = args.amount
		if isNumber(args.delta) and args.delta % 1 == 0 then
			amount = math.max(0, (store[args.egg] or 0) + args.delta)
		end
		if not isNumber(amount) or amount % 1 ~= 0 or amount < 0 or amount > 100000 then
			return false, "Ungültige Anzahl."
		end
		store[args.egg] = amount > 0 and amount or nil
		return nil
	end, egg.name .. " geändert"
end

function HANDLERS.duck(args: any)
	local def = isString(args.duck) and DuckData.get(args.duck)
	if not def then
		return nil, "Diese Ente gibt es nicht."
	end
	return function(data: any)
		if count(data.ducks) + count(data.incubating) >= Config.MAX_DUCKS_OWNED then
			return false, "Entenlimit erreicht."
		end
		local number = tonumber(data.nextUid) or (count(data.ducks) + 1)
		while data.ducks[tostring(number)] do
			number += 1
		end
		data.nextUid = number + 1
		-- Offline landet die Ente im Inventar (p = false), der Spieler stellt sie selbst auf den Hof.
		data.ducks[tostring(number)] = {
			id = def.id,
			q = args.perfect == true and Config.QUALITY_MAX or 1,
			s = args.shiny == true,
			p = false,
			t = 0,
		}
		local entry = data.discovered[def.id]
		if not entry then
			entry = {n = 0}
			data.discovered[def.id] = entry
		end
		entry.n = (entry.n or 0) + 1
		if args.shiny == true then
			entry.shiny = true
		end
		data.stats.uniqueDucks = count(data.discovered)
		return nil
	end, def.name .. " gegeben"
end

function HANDLERS.pet(args: any)
	local pet = isString(args.pet) and PetData.get(args.pet)
	if not pet then
		return nil, "Unbekanntes Pet."
	end
	return function(data: any)
		local current = data.pets[pet.id] or 0
		local amount = args.amount
		if isNumber(args.delta) and args.delta % 1 == 0 then
			amount = math.max(0, current + args.delta)
		end
		if not isNumber(amount) or amount % 1 ~= 0 or amount < 0 or amount > 1000 then
			return false, "Ungültige Anzahl."
		end
		data.pets[pet.id] = amount > 0 and amount or nil
		if amount > current then
			local index = data.petIndex[pet.id]
			if not index then
				index = {n = 0, t = os.time()}
				data.petIndex[pet.id] = index
			end
			index.n = (index.n or 0) + (amount - current)
		else
			-- Ausgeruestete Kopien entfernen, die es nicht mehr gibt
			local equipped = 0
			for _, id in ipairs(data.petEquip) do
				if id == pet.id then
					equipped += 1
				end
			end
			local excess = equipped - amount
			for i = #data.petEquip, 1, -1 do
				if excess <= 0 then
					break
				end
				if data.petEquip[i] == pet.id then
					table.remove(data.petEquip, i)
					excess -= 1
				end
			end
		end
		return nil
	end, pet.name .. " geändert"
end

function HANDLERS.setDecor(args: any)
	local def = isString(args.decor) and DecorData.get(args.decor)
	if not def or not def.premium then
		return nil, "Ungültige Deko."
	end
	return function(data: any)
		local amount = args.amount
		if isNumber(args.delta) and args.delta % 1 == 0 then
			amount = math.max(0, (data.decorOwned[args.decor] or 0) + args.delta)
		end
		if not isNumber(amount) or amount % 1 ~= 0 or amount < 0 or amount > 1000 then
			return false, "Ungültige Anzahl."
		end
		data.decorOwned[args.decor] = amount > 0 and amount or nil
		return nil
	end, def.name .. " geändert"
end

function HANDLERS.pass(args: any)
	local pass = isString(args.key) and MonetizationData.pass(args.key)
	if not pass then
		return nil, "Unbekannter Pass."
	end
	local on = args.on == true
	return function(data: any)
		data.passGrants = data.passGrants or {}
		data.passGrants[pass.key] = on and true or nil
	end, pass.name .. (on and " geschenkt" or " zurückgenommen")
end

function HANDLERS.unlock(args: any)
	local what = args.what
	if what ~= "upgrades" and what ~= "plot" and what ~= "biomes" and what ~= "collection" and what ~= "hatch" and what ~= "all" then
		return nil, "Ungültige Auswahl."
	end
	return function(data: any)
		if what == "upgrades" or what == "all" then
			for _, upgrade in ipairs(UpgradeData.List) do
				data.upgrades[upgrade.id] = upgrade.max
			end
		end
		if (what == "plot" or what == "all") and data.plotLevel < #Config.PlotLevels then
			data.plotLevel = #Config.PlotLevels
			data.stats.plotLevel = data.plotLevel
		end
		if what == "biomes" or what == "all" then
			for _, biome in ipairs(BiomeData.List) do
				data.biomes[biome.id] = true
			end
			data.stats.biomesUnlocked = count(data.biomes)
		end
		if what == "collection" or what == "all" then
			for _, duck in ipairs(DuckData.List) do
				if not data.discovered[duck.id] then
					data.discovered[duck.id] = {n = 1}
				end
			end
			data.stats.uniqueDucks = count(data.discovered)
		end
		if what == "hatch" or what == "all" then
			local now = os.time()
			for _, incubating in pairs(data.incubating) do
				incubating.ends = now
			end
		end
	end, "Freigeschaltet (" .. what .. ")"
end

function HANDLERS.title(args: any)
	local def = isString(args.id) and TitleData.get(args.id)
	if not def then
		return nil, "Unbekannter Titel."
	end
	if not def.grantable then
		return nil, "Den Owner-Titel trägt nur der Besitzer des Spiels."
	end
	local on = args.on == true
	return function(data: any)
		data.titles = data.titles or {}
		if on then
			data.titles[def.id] = true
			if args.equip == true then
				data.title = def.id
			end
		else
			data.titles[def.id] = nil
			if data.title == def.id then
				data.title = ""
			end
		end
	end, "Titel „" .. def.name .. "“ " .. (on and "vergeben" or "entfernt")
end

function HANDLERS.equipTitle(args: any)
	local id = args.id
	if type(id) ~= "string" or #id > 32 then
		return nil, "Ungültiger Titel."
	end
	return function(data: any)
		if id == "" then
			data.title = ""
			return nil
		end
		if not (data.titles and data.titles[id]) then
			return false, "Diesen Titel hat der Spieler noch nicht."
		end
		data.title = id
		return nil
	end, "Titel geändert"
end

function HANDLERS.removeDuck(args: any)
	if not isString(args.uid, 40) then
		return nil, "Ungültige Ente."
	end
	return function(data: any)
		if not data.ducks[args.uid] then
			return false, "Ente nicht gefunden."
		end
		if count(data.ducks) <= 1 then
			return false, "Die letzte Ente kann nicht entfernt werden."
		end
		data.ducks[args.uid] = nil
		return nil
	end, "Ente entfernt"
end

function HANDLERS.reset(_args: any)
	return function(data: any)
		-- Titel merken, die der Reset behalten soll (wie beim Online-Reset)
		local keptTitles = {}
		for id in pairs(data.titles or {}) do
			if TitleService.keepsOnReset(id) then
				table.insert(keptTitles, id)
			end
		end
		local keptEquipped = data.title
		local keep = {lock = data.lock, ownerGrant = data.ownerGrant}
		for key in pairs(data) do
			data[key] = nil
		end
		for key, value in pairs(DataService.newData()) do
			data[key] = value
		end
		for key, value in pairs(keep) do
			data[key] = value
		end
		data.titles = data.titles or {}
		for _, id in ipairs(keptTitles) do
			data.titles[id] = true
		end
		if type(keptEquipped) == "string" and data.titles[keptEquipped] then
			data.title = keptEquipped
		end
		return nil
	end, "Spielstand zurückgesetzt"
end

-- Inventar lesen (fuer Inventar-/Titel-/Paid-Tab und die Waehrungsanzeige) --------------------
local function inspect(userId: number, actor: Player): any
	local cached = inspectCache[userId]
	if cached and os.clock() - cached.at < CACHE_SECONDS then
		local copy = table.clone(cached.response)
		copy.actorOwner = TitleService.isOwner(actor)
		return copy
	end

	local data, ok, err = DataService.peek(userId)
	if not ok then
		warn("[OfflineAdmin] Lesen fehlgeschlagen: " .. tostring(err))
		return reply(false, "Der Spielstand konnte nicht gelesen werden.")
	end
	if not data then
		return reply(false, "Für diese User-ID gibt es keinen Spielstand.")
	end

	local name = nameOfUser(userId)
	local ducks = {}
	for uid, duck in pairs(data.ducks or {}) do
		table.insert(ducks, {uid = uid, id = duck.id, s = duck.s == true, q = duck.q or 0, p = duck.p == true})
	end
	local function positive(map: any): any
		local out = {}
		for id, amount in pairs(map or {}) do
			if type(amount) == "number" and amount > 0 then
				out[id] = amount
			end
		end
		return out
	end
	local passes = {}
	for _, pass in ipairs(MonetizationData.Passes) do
		passes[pass.key] = {
			owned = data.passes ~= nil and data.passes[pass.key] == true,
			granted = data.passGrants ~= nil and data.passGrants[pass.key] == true,
		}
	end
	local titles = {}
	for id in pairs(data.titles or {}) do
		titles[id] = true
	end

	local response = reply(true, nil, {
		userId = userId, name = name, display = name, offline = true,
		coins = data.coins or 0, gold = data.gold or 0, ducklings = data.ducklings or 0, candy = data.candy or 0,
		plotLevel = data.plotLevel or 1, incubating = count(data.incubating or {}),
		ducks = ducks, eggs = positive(data.hatchEggs), decor = positive(data.decorOwned),
		passes = passes, titles = titles, title = data.title or "",
		pets = positive(data.pets), petEggs = positive(data.petEggs), petEquip = table.clone(data.petEquip or {}),
		owner = false, actorOwner = TitleService.isOwner(actor), passPreview = false,
	})
	inspectCache[userId] = {at = os.clock(), response = response}
	return response
end

-- Eingang: args.target ist die UserId ---------------------------------------------------------
function OfflineAdmin.run(command: string, args: any, actor: Player): any
	local userId = args.target
	if type(userId) ~= "number" then
		return reply(false, "Ungültige User-ID.")
	end
	if command == "inspect" then
		return inspect(userId, actor)
	end
	local factory = HANDLERS[command]
	if not factory then
		return reply(false, "Das geht nur, wenn der Spieler auf diesem Server ist.")
	end
	local mutate, summary = factory(args)
	if not mutate then
		return reply(false, summary or "Ungültige Eingabe.")
	end
	local ok, err, kicked = OfflineAdmin.apply(userId, mutate)
	inspectCache[userId] = nil
	if not ok then
		return reply(false, err or "Das hat nicht geklappt.")
	end
	return reply(true, (summary or "Erledigt") .. ": " .. nameOfUser(userId) .. " (offline)"
		.. (kicked and " – vorher vom anderen Server gekickt" or ""))
end

return OfflineAdmin