-- RankData: Hier stellst du alles fuer das Admin-Panel ein.
--
-- 1) Ranks          = Raenge mit Anzeigename, Titel und Berechtigungen (im Code)
-- 2) ProtectedOwners = feste Owner/Co-Owner IDs (im Code, koennen NICHT entfernt werden)
-- 3) SeedMembers    = Start-Zuordnung UserId -> Raenge. Wird NUR EINMAL in den DataStore
--                     "BreedADuckPerms_V1" uebernommen, wenn dieser noch leer ist.
-- 4) Members        = Laufzeit-Daten. Werden vom PermsService aus dem DataStore befuellt.
--                     Hier NICHT von Hand eintragen.
--
-- Berechtigungen:
--   ["moderation.ban"] = true
--   ["moderation.*"] = true
--   ["*"] = true
--
-- Reihenfolge innerhalb eines Ranges:
--   Exakte Berechtigung > Gruppen-Wildcard > *
--
-- Bei mehreren Raengen gilt:
--   Hoehere Rang-Prioritaet gewinnt zuerst.
--   Bei gleicher Prioritaet gewinnt die spezifischere Regel.
--   Bei gleicher Prioritaet und Spezifitaet gewinnt false.
--   extrapermissions ueberschreiben alle Rang-Berechtigungen
--   (ausser bei geschuetzten Owner/Co-Owner IDs).
--
-- title = ID aus TitleData.List
-- priority = hoeher steht ueber niedriger.

local RankData = {}

RankData.Ranks = {
	["Owner"] = {
		DisplayName = "Owner",
		title = "owner",
		priority = 100,
		Admin = true,
		permissions = {
			["*"] = true,
			["admin.panel"] = true,
			["moderation.kick.bypass"] = true,
			["moderation.ban.bypass"] = true,
			["perms.ranks"] = true, 
			["perms.permissions"] = true, 
			["perms.all"] = true,
		},
	},

	["Co_Owner"] = {
		DisplayName = "Co-Owner",
		title = "co_owner",
		priority = 99,
		Admin = true,
		permissions = {
			["*"] = true,
			["admin.panel"] = true,
			["moderation.kick.bypass"] = true,
			["moderation.ban.bypass"] = true,
			["perms.ranks"] = true, 
			["perms.permissions"] = true, 
			["perms.all"] = true,
		},
	},

	["Developer"] = {
		DisplayName = "Developer",
		title = "developer",
		priority = 80,
		Admin = true,
		permissions = {
			["*"] = true,
			["admin.panel"] = true,
			["moderation.kick.bypass"] = false,
			["moderation.ban.bypass"] = false,
			["perms.ranks"] = false, 
			["perms.permissions"] = false, 
			["perms.all"] = false,
		},
	},

	["Admin"] = {
		DisplayName = "Admin",
		title = "admin",
		priority = 60,
		Admin = true,
		permissions = {
			["*"] = true,
			["admin.panel"] = true,
			["moderation.kick"] = false,
			["moderation.ban"] = false,
			["moderation.kick.bypass"] = false,
			["moderation.ban.bypass"] = false,
			["moderation.reset"] = false,
			["items.exclusive_duck"] = false,
			["perms.ranks"] = false, 
			["perms.permissions"] = false, 
			["perms.all"] = false,
		},
	},

	["Moderator"] = {
		DisplayName = "Moderator",
		title = "moderator",
		priority = 50,
		Admin = true,
		permissions = {
			["admin.panel"] = true,
			["moderation.warn"] = true,
			["moderation.kick"] = true,
			["moderation.ban"] = true,
			["moderation.kick.bypass"] = false,
			["moderation.ban.bypass"] = false,
			["inventory.view"] = true,
			["control.goto"] = true,
			["control.bring"] = true,
			["control.respawn"] = true,
			["control.freeze"] = true,
			["abuse.announce"] = true,
		},
	},

	["Tester"] = {
		DisplayName = "Tester",
		title = "tester",
		priority = 30,
		Admin = false,
		permissions = {
			["currency.*"] = false,
			["items.*"] = false,
			["paid.*"] = false,
			["inventory.*"] = false,
			["control.*"] = false,
			["target.server"] = false,
		},
	},
}

-- FEST IM CODE: UserId (als Text) -> Rang.
-- Diese Raenge werden bei JEDEM Join und bei jeder Abfrage automatisch wieder vergeben,
-- egal was im DataStore steht. Sie lassen sich nicht entfernen.
RankData.ProtectedOwners = {
	["2735323941"] = "Owner",    -- Xatolex_Gamer
	["1533420790"] = "Co_Owner", -- Domi22082010
}

-- Start-Daten (Seed). Wird nur einmal in den DataStore geschrieben, wenn dieser leer ist.
-- Danach werden Aenderungen ueber den PermsService gemacht, nicht mehr hier.
RankData.SeedMembers = {
	-- Xatolex_Gamer
	["2735323941"] = {
		Ranks = {"Owner", "Tester"},
	},

	-- Domi22082010
	["1533420790"] = {
		Ranks = {"Co_Owner"},
	},
}

-- Laufzeit-Daten (vom PermsService aus dem DataStore gefuellt):
-- ["UserId"] = {Ranks = {...}, extrapermissions = {...}}
RankData.Members = {}

-- Zusatz-Regeln, wenn jemand nicht in Members steht
RankData.CreatorRank = "Owner"
RankData.StudioRank = "Co_Owner"

RankData.GroupId = 367397615

-- Schluessel = Rang-Zahl (0-255) ODER Rollen-ID der Gruppe. Beides wird unterstuetzt.
-- Wert = Rang-Schluessel aus RankData.Ranks (mit Unterstrich, z.B. "Co_Owner")
RankData.GroupRanks = {
	-- [254] = "Developer",
	[255] = "Co_Owner", -- vorher "Co-Owner" (falsch, den Rang gibt es nicht)
	[250] = "Developer",
	[240] = "Admin",
	[25] = "Moderator",
	[10] = "Tester",
}

-- Laufzeit-Cache: UserId (Text) -> Rangname aus der Gruppe
RankData.GroupCache = {}

RankData.AllPermissions = {
	-- Waehrung
	"currency.give", "currency.take", "currency.set",

	-- Items
	"items.egg", "items.duck", "items.pet", "items.unlock", "items.restock", "items.exclusive_duck",

	-- Paid
	"paid.give", "paid.take", "paid.preview",

	-- Inventar
	"inventory.view", "inventory.removeDuck", "inventory.editPets", "inventory.editEggs", "inventory.editDecor",

	-- Titel
	"titles.grant", "titles.equip",

	-- Moderation
	"moderation.warn", "moderation.kick", "moderation.ban", "moderation.unban", "moderation.reset",
	"moderation.kick.bypass", "moderation.ban.bypass",

	-- Admin-Panel-Zugriff
	"admin.panel",

	-- Steuern
	"control.fly", "control.noclip", "control.freeze", "control.speed", "control.jump", 
	"control.size", "control.bring", "control.goto", "control.plot", "control.hub", 
	"control.respawn", "control.launch", "control.normal",

	-- Abuse
	"abuse.event", "abuse.coinRain", "abuse.duckRain", "abuse.party", "abuse.bringAll", 
	"abuse.announce", "abuse.time", "abuse.music",

	-- Admin-Verwaltung: Ränge und einzelne Berechtigungen verwalten
	"perms.ranks", "perms.permissions", "perms.all",

	-- Ziele
	"target.user", "target.server", "target.global",
}



local Players = game:GetService("Players")

local function fetchGroupRank(player: Player): string?
	local key = tostring(player.UserId)

	local okRank, groupRank = pcall(function()
		return player:GetRankInGroup(RankData.GroupId)
	end)

	if not okRank then
		warn("[RankData] GetRankInGroup fehlgeschlagen fuer " .. player.Name)
		return nil -- nicht cachen, naechster Versuch moeglich
	end

	local rankName = nil

	if groupRank > 0 then
		rankName = RankData.GroupRanks[groupRank]

		if not rankName then
			local okRole, roleName = pcall(function()
				return player:GetRoleInGroup(RankData.GroupId)
			end)
			if okRole then
				rankName = RankData.GroupRanks[roleName]
			end
		end
	end

	if rankName and RankData.Ranks[rankName] then
		RankData.GroupCache[key] = rankName
		return rankName
	end

	RankData.GroupCache[key] = false
	return nil
end

-- Gibt den Gruppenrang zurueck. Holt ihn bei Bedarf sofort (kann kurz yielden).
function RankData.getGroupRank(userId: number): string?
	local key = tostring(userId)
	local cached = RankData.GroupCache[key]

	if cached ~= nil then
		return cached or nil
	end

	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return nil
	end

	return fetchGroupRank(player)
end

-- Fuer manuelles Neuladen (z.B. nach Gruppenaenderung)
function RankData.refreshGroupRank(player: Player)
	RankData.GroupCache[tostring(player.UserId)] = nil
	return fetchGroupRank(player)
end

Players.PlayerAdded:Connect(function(player)
	fetchGroupRank(player)
end)

Players.PlayerRemoving:Connect(function(player)
	RankData.GroupCache[tostring(player.UserId)] = nil
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(fetchGroupRank, player)
end



function RankData.get(rankName: any): any
	if type(rankName) ~= "string" then
		return nil
	end

	return RankData.Ranks[rankName]
end

-- Gibt den geschuetzten Rang einer UserId zurueck (oder nil).
function RankData.protectedRank(userId: number | string): string?
	return RankData.ProtectedOwners[tostring(userId)]
end

function RankData.isProtected(userId: number | string): boolean
	return RankData.protectedRank(userId) ~= nil
end

-- Gibt alle Raenge eines Spielers zurueck.
-- Geschuetzte Owner/Co-Owner Raenge werden IMMER ergaenzt.
function RankData.memberRanks(userId: number): {string}
	local member = RankData.Members[tostring(userId)]
		or RankData.Members[userId]

	local result = {}
	local seen = {}

	if member then
		-- Neue Struktur: Ranks = {"Developer", "Tester"}
		if type(member.Ranks) == "table" then
			for _, rankName in ipairs(member.Ranks) do
				if type(rankName) == "string"
					and RankData.get(rankName)
					and not seen[rankName] then

					seen[rankName] = true
					table.insert(result, rankName)
				elseif type(rankName) == "string" and not RankData.get(rankName) then
					warn("[RankData] Unbekannter Rang: " .. rankName)
				end
			end

			-- Alte Struktur aus Kompatibilitaetsgruenden
		elseif type(member.Rank) == "string" and RankData.get(member.Rank) then
			seen[member.Rank] = true
			table.insert(result, member.Rank)
		end
	end

	-- Fest verankerter Rang: immer vorhanden, auch wenn aus dem DataStore entfernt.
	local protectedRank = RankData.protectedRank(userId)
	if protectedRank and not seen[protectedRank] then
		table.insert(result, protectedRank)
	end



	-- Rang aus der Roblox-Gruppe (nur zur Laufzeit, nicht im DataStore)
	local groupRank = RankData.getGroupRank(userId)
	if groupRank and not seen[groupRank] then
		seen[groupRank] = true
		table.insert(result, groupRank)
	end

	return result
end

-- Kompatibilitaet: Gibt den hoechsten Rang als einzelnen Namen zurueck.
function RankData.memberRank(userId: number): string?
	local ranks = RankData.memberRanks(userId)
	local bestName = nil
	local bestPriority = -1

	for _, rankName in ipairs(ranks) do
		local priority = RankData.priority(rankName)

		if priority > bestPriority then
			bestName = rankName
			bestPriority = priority
		end
	end

	return bestName
end

-- Akzeptiert einen einzelnen Rang oder eine Rangliste.
function RankData.priority(rankNames: any): number
	if type(rankNames) == "string" then
		local rank = RankData.get(rankNames)
		return rank and rank.priority or 0
	end

	if type(rankNames) ~= "table" then
		return 0
	end

	local highest = 0

	for _, rankName in ipairs(rankNames) do
		local rank = RankData.get(rankName)

		if rank then
			highest = math.max(highest, rank.priority or 0)
		end
	end

	return highest
end

-- Liefert den hoechsten Rang als Daten-Tabelle.
function RankData.highest(rankNames: any): any
	if type(rankNames) == "string" then
		return RankData.get(rankNames)
	end

	if type(rankNames) ~= "table" then
		return nil
	end

	local best = nil
	local bestPriority = -1

	for _, rankName in ipairs(rankNames) do
		local rank = RankData.get(rankName)
		local priority = rank and rank.priority or -1

		if rank and priority > bestPriority then
			best = rank
			bestPriority = priority
		end
	end

	return best
end

-- Gibt den Wert und die Spezifitaet einer Berechtigungsregel zurueck.
local function permissionFromMap(permissionMap: any, permission: string)
	if type(permissionMap) ~= "table" then
		return nil, 0
	end

	local value = permissionMap[permission]
	if type(value) == "boolean" then
		return value, 3 -- Exakte Berechtigung
	end

	local group = permission:match("^([^.]+)%.")
	if group then
		value = permissionMap[group .. ".*"]

		if type(value) == "boolean" then
			return value, 2 -- Gruppen-Wildcard
		end
	end

	value = permissionMap["*"]

	if type(value) == "boolean" then
		return value, 1 -- Globale Wildcard
	end

	return nil, 0
end


function RankData.has(rankNames: any, permission: string, userId: number?): boolean
	if type(permission) ~= "string" then
		return false
	end

	-- Individuelle Spielerrechte haben immer Vorrang vor allen Rangrechten.
	-- Geschuetzte Owner/Co-Owner sind ausgenommen, damit man sie nicht per
	-- extrapermissions (z.B. ["*"] = false) aussperren kann.
	if userId ~= nil and not RankData.isProtected(userId) then
		local member = RankData.Members[tostring(userId)]
			or RankData.Members[userId]

		local extraPermissions = member and member.extrapermissions
		local override = permissionFromMap(extraPermissions, permission)

		if override ~= nil then
			return override
		end
	end

	-- Einzelnen Rang fuer alte Aufrufe in eine Liste umwandeln.
	if type(rankNames) == "string" then
		rankNames = {rankNames}
	end

	if type(rankNames) ~= "table" then
		return false
	end

	local bestValue = nil
	local bestPriority = -math.huge
	local bestSpecificity = -1

	for _, rankName in ipairs(rankNames) do
		local rank = RankData.get(rankName)

		if rank then
			local priority = rank.priority or 0
			local value, specificity = permissionFromMap(
				rank.permissions,
				permission
			)

			if specificity > 0 then
				local shouldReplace = false

				-- Hoehere Rang-Prioritaet gewinnt immer.
				if priority > bestPriority then
					shouldReplace = true

					-- Bei gleicher Prioritaet gewinnt die spezifischere Regel.
				elseif priority == bestPriority then
					if specificity > bestSpecificity then
						shouldReplace = true

						-- Bei gleicher Prioritaet und Spezifitaet
						-- gewinnt false.
					elseif specificity == bestSpecificity
						and value == false
						and bestValue == true then

						shouldReplace = true
					end
				end

				if shouldReplace then
					bestValue = value
					bestPriority = priority
					bestSpecificity = specificity
				end
			end
		end
	end

	return bestValue == true
end


-- Rang-Prioritaet inklusive einzelner Zusatzrechte.
-- Mitarbeiter ohne Rang erhalten eine Basis-Prioritaet ueber ihre Admin-Rechte.
function RankData.effectivePriority(rankNames: any, userId: number): number
	local rankPriority = RankData.priority(rankNames)
	if rankPriority > 0 then
		return rankPriority
	end

	for _, permission in ipairs(RankData.AllPermissions) do
		if permission ~= "target.user" and RankData.has(rankNames, permission, userId) then
			return 1
		end
	end

	return 0
end

-- Darf der Akteur einen bestimmten Rang vergeben?
-- Owner und Co-Owner bleiben ausschliesslich ueber ProtectedOwners fest verankert.
function RankData.canGrantRank(actorRanks: any, actorUserId: number, rankName: string): boolean
	if type(rankName) ~= "string" then
		return false
	end

	if rankName == "Owner" or rankName == "Co_Owner" then
		return false
	end

	local hasAll = RankData.has(actorRanks, "perms.all", actorUserId)
	local canManageRanks = RankData.has(actorRanks, "perms.ranks", actorUserId) or hasAll

	if not canManageRanks then
		return false
	end

	local targetRank = RankData.get(rankName)
	if not targetRank then
		return false
	end

	-- perms.all darf jeden normalen Rang vergeben; Owner/Co-Owner bleiben gesperrt.
	if hasAll then
		return true
	end

	return RankData.effectivePriority(actorRanks, actorUserId) > (targetRank.priority or 0)
end

-- Darf der Akteur eine bestimmte Einzelberechtigung vergeben?
function RankData.canGrantPermission(actorRanks: any, actorUserId: number, permission: string): boolean
	if type(permission) ~= "string" then
		return false
	end

	local canManagePermissions = RankData.has(actorRanks, "perms.permissions", actorUserId)
		or RankData.has(actorRanks, "perms.all", actorUserId)

	if not canManagePermissions then
		return false
	end

	-- perms.all ist die ausdrueckliche Vollmacht fuer alle Berechtigungen.
	if RankData.has(actorRanks, "perms.all", actorUserId) then
		return true
	end

	-- Ohne Vollmacht darf nur vergeben werden, was der Akteur selbst besitzt.
	return RankData.has(actorRanks, permission, actorUserId)
end

-- Darf der Akteur die Ränge/Berechtigungen dieses Ziels verwalten?
function RankData.canManageTarget(
	actorRanks: any,
	actorUserId: number,
	targetRanks: any,
	targetUserId: number
): boolean
	if type(actorUserId) ~= "number" or type(targetUserId) ~= "number" then
		return false
	end

	-- Kein Selbst-Edit und niemals Owner/Co-Owner oder geschuetzte IDs bearbeiten.
	if actorUserId == targetUserId or RankData.isProtected(targetUserId) then
		return false
	end

	local highestTarget = RankData.highest(targetRanks)
	if highestTarget and (highestTarget == RankData.Ranks.Owner or highestTarget == RankData.Ranks.Co_Owner) then
		return false
	end

	local canManageRanks = RankData.has(actorRanks, "perms.ranks", actorUserId)
	local canManagePermissions = RankData.has(actorRanks, "perms.permissions", actorUserId)
	local hasAll = RankData.has(actorRanks, "perms.all", actorUserId)

	if not (canManageRanks or canManagePermissions or hasAll) then
		return false
	end

	-- perms.all darf die Rang-Hierarchie umgehen, aber nicht die Schutzregeln oben.
	if hasAll then
		return true
	end

	local actorPriority = RankData.effectivePriority(actorRanks, actorUserId)
	local targetPriority = RankData.effectivePriority(targetRanks, targetUserId)

	return actorPriority > targetPriority
end


return RankData