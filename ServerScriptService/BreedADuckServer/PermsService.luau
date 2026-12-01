-- PermsService.lua  (nur SERVER, z.B. in ServerScriptService)
--
-- Speichert Raenge und extrapermissions in einem EIGENEN DataStore, getrennt vom Spielstand:
--   DataStore "BreedADuckPerms_V1"
--     Key "Ranks"            = { ["UserId"] = {"Rang1", "Rang2"} }
--     Key "Extrapermissions" = { ["UserId"] = {["perm.name"] = true/false} }
--
-- Weil das ein anderer DataStore ist, fasst ein Spielstand-Reset (DataService) ihn nie an.
-- Owner/Co-Owner stehen fest in RankData.ProtectedOwners und werden bei jedem Join
-- wieder eingetragen.
--
-- Benutzung (einmal beim Serverstart, VOR den Admin-Services):
--   local PermsService = require(...PermsService)
--   PermsService.start()

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Pfad ggf. anpassen:
local RankData = require(ReplicatedStorage.BreedADuck.Shared.RankData)

local STORE_NAME = "BreedADuckPerms_V1"
local KEY_RANKS = "Ranks"
local KEY_EXTRA = "Extrapermissions"
local REFRESH_SECONDS = 60 -- Aenderungen von anderen Servern werden so uebernommen

local PermsService = {}
PermsService.persistent = true

-- Signal fuer AdminService: wird nach jeder Cache-Aktualisierung ausgeloest.
local changedEvent = Instance.new("BindableEvent")
PermsService.Changed = changedEvent.Event

local store = DataStoreService:GetDataStore(STORE_NAME)
local ranksCache: {[string]: {string}} = {}
local extraCache: {[string]: {[string]: boolean}} = {}
local started = false

----------------------------------------------------------------------
-- Hilfsfunktionen
----------------------------------------------------------------------

local function sanitizeRanks(raw: any): {[string]: {string}}
	local clean = {}
	if type(raw) ~= "table" then
		return clean
	end
	for userId, list in pairs(raw) do
		if type(list) == "table" then
			local out, seen = {}, {}
			for _, name in ipairs(list) do
				if type(name) == "string" and RankData.get(name) and not seen[name] then
					seen[name] = true
					table.insert(out, name)
				end
			end
			clean[tostring(userId)] = out
		end
	end
	return clean
end

local function sanitizeExtra(raw: any): {[string]: {[string]: boolean}}
	local clean = {}
	if type(raw) ~= "table" then
		return clean
	end
	for userId, perms in pairs(raw) do
		if type(perms) == "table" then
			local out = {}
			for perm, value in pairs(perms) do
				if type(perm) == "string" and type(value) == "boolean" then
					out[perm] = value
				end
			end
			clean[tostring(userId)] = out
		end
	end
	return clean
end

-- Geschuetzte Raenge immer im Cache sicherstellen.
local function enforceProtectedInCache()
	for id, rankName in pairs(RankData.ProtectedOwners) do
		local list = ranksCache[id]
		if not list then
			list = {}
			ranksCache[id] = list
		end
		if not table.find(list, rankName) then
			table.insert(list, rankName)
		end
	end
end

-- Baut RankData.Members aus den Caches neu auf.
local function rebuild()
	enforceProtectedInCache()
	local members = {}
	for userId, list in pairs(ranksCache) do
		members[userId] = members[userId] or {}
		members[userId].Ranks = list
	end
	for userId, perms in pairs(extraCache) do
		members[userId] = members[userId] or {}
		members[userId].extrapermissions = perms
	end
	RankData.Members = members
	changedEvent:Fire()
end

local function buildSeed()
	local ranks, extra = {}, {}
	for userId, member in pairs(RankData.SeedMembers) do
		local id = tostring(userId)
		if type(member.Ranks) == "table" then
			ranks[id] = table.clone(member.Ranks)
		end
		if type(member.extrapermissions) == "table" then
			extra[id] = table.clone(member.extrapermissions)
		end
	end
	for id, rankName in pairs(RankData.ProtectedOwners) do
		ranks[id] = ranks[id] or {}
		if not table.find(ranks[id], rankName) then
			table.insert(ranks[id], rankName)
		end
	end
	return ranks, extra
end

-- Sicheres Schreiben: UpdateAsync liest immer den neuesten Stand, so ueberschreiben sich
-- zwei Server nicht gegenseitig. transform bekommt die komplette Tabelle des Keys.
-- Gibt transform nil zurueck, wird nichts geschrieben.
local function update(key: string, transform: ({[string]: any}) -> any): (boolean, string?)
	if not PermsService.persistent then
		return false, "DataStore nicht verfuegbar (nichts wird gespeichert)."
	end
	local ok, result = pcall(function()
		return store:UpdateAsync(key, function(old: any)
			return transform(type(old) == "table" and old or {})
		end)
	end)
	if not ok then
		warn("[PermsService] Schreiben fehlgeschlagen (" .. key .. "): " .. tostring(result))
		return false, tostring(result)
	end
	if result ~= nil then
		if key == KEY_RANKS then
			ranksCache = sanitizeRanks(result)
		else
			extraCache = sanitizeExtra(result)
		end
		rebuild()
	end
	return true, nil
end

----------------------------------------------------------------------
-- Laden
----------------------------------------------------------------------

-- Liest beide Keys neu ein. Gibt true zurueck, wenn es geklappt hat.
function PermsService.refresh(): boolean
	if not PermsService.persistent then
		return false
	end

	local ok1, ranks = pcall(function()
		return store:GetAsync(KEY_RANKS)
	end)
	local ok2, extra = pcall(function()
		return store:GetAsync(KEY_EXTRA)
	end)
	if not (ok1 and ok2) then
		warn("[PermsService] Laden fehlgeschlagen: " .. tostring(ok1 and extra or ranks))
		return false
	end
	ranksCache = sanitizeRanks(ranks)
	extraCache = sanitizeExtra(extra)
	rebuild()
	return true
end

-- Stellt sicher, dass ein geschuetzter Spieler auch im DataStore eingetragen ist.
function PermsService.ensureProtected(userId: number)
	local id = tostring(userId)
	local rankName = RankData.ProtectedOwners[id]
	if not rankName then
		return
	end
	update(KEY_RANKS, function(all)
		local list = all[id]
		if type(list) == "table" and table.find(list, rankName) then
			return nil -- schon vorhanden, nichts zu schreiben
		end
		list = type(list) == "table" and list or {}
		table.insert(list, rankName)
		all[id] = list
		return all
	end)
end

function PermsService.onPlayerAdded(player: Player)
	PermsService.refresh()
	PermsService.ensureProtected(player.UserId)
end

function PermsService.start()
	if started then
		return
	end
	started = true

	-- Zugriff pruefen (Studio ohne API-Freigabe / unveroeffentlicht).
	local accessOk = pcall(function()
		store:GetAsync(KEY_RANKS)
	end)

	if not accessOk then
		PermsService.persistent = false
		warn("[PermsService] Kein DataStore-Zugriff: Es werden die Start-Daten aus RankData.SeedMembers genutzt, nichts wird gespeichert.")
		ranksCache, extraCache = buildSeed()
		rebuild()
	else
		-- Erster Start: DataStore ist leer -> Start-Daten aus RankData.SeedMembers uebernehmen.
		local seedRanks, seedExtra = buildSeed()
		pcall(function()
			store:UpdateAsync(KEY_RANKS, function(old: any)
				if old ~= nil then
					return nil
				end
				return seedRanks
			end)
			store:UpdateAsync(KEY_EXTRA, function(old: any)
				if old ~= nil then
					return nil
				end
				return seedExtra
			end)
		end)

		if not PermsService.refresh() then
			-- Notfall: Start-Daten nutzen, bis der naechste Refresh klappt.
			ranksCache, extraCache = seedRanks, seedExtra
			rebuild()
		end
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(PermsService.onPlayerAdded, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(PermsService.onPlayerAdded, player)
	end

	if PermsService.persistent then
		task.spawn(function()
			while true do
				task.wait(REFRESH_SECONDS)
				PermsService.refresh()
			end
		end)
	end
end

----------------------------------------------------------------------
-- Aendern (fuer Admin-Panel / Commands) - alle geben (ok, fehlermeldung) zurueck
----------------------------------------------------------------------

function PermsService.addRank(userId: number, rankName: string): (boolean, string?)
	if not RankData.get(rankName) then
		return false, "Unbekannter Rang: " .. tostring(rankName)
	end
	local id = tostring(userId)
	return update(KEY_RANKS, function(all)
		local list = type(all[id]) == "table" and all[id] or {}
		if not table.find(list, rankName) then
			table.insert(list, rankName)
		end
		all[id] = list
		return all
	end)
end

function PermsService.removeRank(userId: number, rankName: string): (boolean, string?)
	local id = tostring(userId)
	if RankData.ProtectedOwners[id] == rankName then
		return false, "Dieser Rang ist fest im Code verankert und kann nicht entfernt werden."
	end
	return update(KEY_RANKS, function(all)
		local list = all[id]
		if type(list) ~= "table" then
			return nil
		end
		local index = table.find(list, rankName)
		if not index then
			return nil
		end
		table.remove(list, index)
		if #list == 0 then
			all[id] = nil
		end
		return all
	end)
end

-- Ersetzt alle Raenge eines Spielers. Geschuetzte Raenge bleiben automatisch erhalten.
function PermsService.setRanks(userId: number, rankNames: {string}): (boolean, string?)
	local id = tostring(userId)
	local list, seen = {}, {}
	for _, name in ipairs(rankNames) do
		if not RankData.get(name) then
			return false, "Unbekannter Rang: " .. tostring(name)
		end
		if not seen[name] then
			seen[name] = true
			table.insert(list, name)
		end
	end
	local protectedRank = RankData.ProtectedOwners[id]
	if protectedRank and not seen[protectedRank] then
		table.insert(list, protectedRank)
	end
	return update(KEY_RANKS, function(all)
		all[id] = list
		return all
	end)
end

-- value = true / false setzt die Berechtigung, nil entfernt sie.
function PermsService.setExtra(userId: number, permission: string, value: boolean?): (boolean, string?)
	if type(permission) ~= "string" or (value ~= nil and type(value) ~= "boolean") then
		return false, "Ungueltige Eingabe."
	end
	local id = tostring(userId)
	return update(KEY_EXTRA, function(all)
		local perms = type(all[id]) == "table" and all[id] or {}
		perms[permission] = value
		if next(perms) == nil then
			all[id] = nil
		else
			all[id] = perms
		end
		return all
	end)
end

function PermsService.clearExtra(userId: number): (boolean, string?)
	local id = tostring(userId)
	return update(KEY_EXTRA, function(all)
		if all[id] == nil then
			return nil
		end
		all[id] = nil
		return all
	end)
end


-- Gibt die individuellen Zusatzrechte eines Spielers zurueck.
-- true = explizit gegeben, false = explizit entzogen.
function PermsService.getExtra(userId: number): {[string]: boolean}
	local perms = extraCache[tostring(userId)]
	return type(perms) == "table" and table.clone(perms) or {}
end

-- Gibt die Rangliste eines Spielers als Kopie zurueck.
function PermsService.getRanks(userId: number): {string}
	local ranks = ranksCache[tostring(userId)]
	if type(ranks) == "table" then
		return table.clone(ranks)
	end
	return RankData.memberRanks(userId)
end

return PermsService
