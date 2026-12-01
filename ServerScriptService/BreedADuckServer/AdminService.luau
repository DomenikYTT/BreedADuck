-- Admin-Werkzeuge fuer das Team (Admin-Panel im Client).
-- Sicherheit: Jede Anfrage wird hier auf dem Server gegen den Rang aus RankData geprueft.
-- Was der Client behauptet oder anzeigt, spielt keine Rolle - ohne Rang und Berechtigung passiert nichts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local StarterPlayer = game:GetService("StarterPlayer")

local PermsService = require(script.Parent:WaitForChild("PermsService"))
local OfflineAdmin = require(script.Parent:WaitForChild("OfflineAdmin"))

local Root = ReplicatedStorage.BreedADuck
local Shared = Root.Shared
local Config = require(Shared.Config)
local DuckData = require(Shared.DuckData)
local EggData = require(Shared.EggData)
local UpgradeData = require(Shared.UpgradeData)
local BiomeData = require(Shared.BiomeData)
local EventData = require(Shared.EventData)
local Format = require(Shared.Format)
local MonetizationData = require(Shared.MonetizationData)
local TitleData = require(Shared.TitleData)
local DecorData = require(Shared.DecorData)
local PetData = require(Shared.PetData)
local PetEggData = require(Shared.PetEggData)
local MutationData = require(Shared.MutationData)

local DataService = require(script.Parent.DataService)
local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local PetService = require(script.Parent.PetService)
local StockService = require(script.Parent.StockService)
local PlotService = require(script.Parent.PlotService)
local EventService = require(script.Parent.EventService)
local MutationService = require(script.Parent.MutationService)
local MonetizationService = require(script.Parent.MonetizationService)
local TitleService = require(script.Parent.TitleService)
local MusicService = require(script.Parent.MusicService)
local RankData = require(Root.Shared.RankData)

local GlobalAdmin = require(script.Parent.GlobalAdmin)
local AdminService = {}

local MAX_CALLS_PER_SECOND = 12
local MAX_COINS = 1e15
-- Hoechstwerte je Waehrung (Admin-Panel)
local CURRENCY_MAX = {gold = 1e12, ducklings = 1e9, candy = 1e9}
local CURRENCY_NAMES = {coins = "Coins", gold = "Gold", ducklings = "Ducklings", candy = "Candy"}
local EGG_FOR_RARITY = {
	Common = "basic", Uncommon = "basic", Rare = "forest", Epic = "ocean",
	Legendary = "golden", Mythic = "mythic", Divine = "divine", Secret = "secret",
}
local TIMES = {morning = 7, day = 14.5, evening = 18.3, night = 0}

-- rankCache[player]: Rangliste, false = kein Rang, nil = wird noch geladen
local rankCache: {[Player]: any} = {}
local adminCache: {[Player]: boolean} = {}
local flags: {[Player]: any} = {}
local calls: {[Player]: {count: number, window: number}} = {}

local rankSignature: {[Player]: string} = {}
local nameCache: {[number]: string} = {}

local rng = Random.new()

-- Raenge ---------------------------------------------------------------------------------
local function rankOf(player: Player): any
	return RankData.highest(rankCache[player])
end

local function priorityOf(player: Player): number
	return RankData.effectivePriority(rankCache[player], player.UserId)
end

local function hasAnyAdminPermission(player: Player, ranks: any): boolean
	for _, permission in ipairs(RankData.AllPermissions) do
		if permission ~= "target.user" and RankData.has(ranks, permission, player.UserId) then
			return true
		end
	end
	return false
end

local function hasAdminRank(ranks: any): boolean
	if type(ranks) ~= "table" then
		return false
	end
	for _, rankName in ipairs(ranks) do
		local definition = RankData.get(rankName)
		if definition and definition.Admin == true then
			return true
		end
	end
	return false
end

-- Darf der Spieler "actor" den Spieler "target" verwarnen, kicken oder sperren?
local function canModerate(actor: Player, target: Player): boolean
	if rankCache[target] == nil then
		return false -- Rang noch nicht geladen
	end
	return priorityOf(actor) > priorityOf(target)
end


local function isCreatorId(userId: number): boolean
	return game.CreatorType == Enum.CreatorType.User and userId == game.CreatorId
end

-- Name zu einer UserId (auch offline). Wird zwischengespeichert.
local function nameOfUserId(userId: number): string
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

-- Raenge einer UserId: online der geladene Stand, sonst aus RankData (DataStore)
local function ranksOfUserId(userId: number): {string}
	local player = Players:GetPlayerByUserId(userId)
	local cached = player and rankCache[player]
	if type(cached) == "table" then
		return cached
	end
	return RankData.memberRanks(userId)
end

-- Kick-/Ban-Hierarchie, auch fuer Offline-Spieler.
-- Ein Bypass ersetzt nur den Rangvergleich, niemals die normale kick-/ban-Berechtigung.
-- Spiele-Ersteller und fest geschuetzte Owner/Co-Owner bleiben geschuetzt.
local function canModerateId(actor: Player, targetId: number, action: string?): boolean
	if targetId == actor.UserId or isCreatorId(targetId) or RankData.isProtected(targetId) then
		return false
	end

	local online = Players:GetPlayerByUserId(targetId)
	local targetPriority
	if online then
		if rankCache[online] == nil then
			return false
		end
		targetPriority = RankData.effectivePriority(rankCache[online], targetId)
	else
		targetPriority = RankData.effectivePriority(RankData.memberRanks(targetId), targetId)
	end

	if priorityOf(actor) > targetPriority then
		return true
	end

	if action == "kick" then
		return RankData.has(rankCache[actor], "moderation.kick.bypass", actor.UserId)
	elseif action == "ban" then
		return RankData.has(rankCache[actor], "moderation.ban.bypass", actor.UserId)
	end

	return false
end

-- Darf der Akteur Raenge/Permissions dieses Spielers aendern? (Hierarchie / perms.all)
local function canManage(actor: Player, targetId: number): boolean
	-- Selbstverwaltung ist nur fuer eigene Extra-Permissions erlaubt.
	-- Eigene Rang-Aenderungen werden in den Rang-Befehlen separat blockiert.
	if actor.UserId == targetId then
		return RankData.has(rankCache[actor], "perms.permissions", actor.UserId)
			or RankData.has(rankCache[actor], "perms.all", actor.UserId)
	end

	return RankData.canManageTarget(rankCache[actor], actor.UserId, ranksOfUserId(targetId), targetId)
end

local function resolveRanks(player: Player): {string}
	-- Alle manuell eingetragenen Raenge verwenden.
	local memberRanks = RankData.memberRanks(player.UserId)

	if #memberRanks > 0 then
		return memberRanks
	end

	-- Creator-Rang
	if game.CreatorType == Enum.CreatorType.User
		and player.UserId == game.CreatorId
		and RankData.get(RankData.CreatorRank) then

		return {RankData.CreatorRank}
	end

	-- Gruppen-Rang
	if game.CreatorType == Enum.CreatorType.Group
		and RankData.GroupRanks
		and next(RankData.GroupRanks) then

		local ok, groupRank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)

		if ok then
			local best, bestKey = nil, -1

			for minRank, rankName in pairs(RankData.GroupRanks) do
				if groupRank >= minRank
					and minRank > bestKey
					and RankData.get(rankName) then

					best = rankName
					bestKey = minRank
				end
			end

			if best then
				return {best}
			end
		end
	end

	-- Studio-Rang
	if RunService:IsStudio() and RankData.get(RankData.StudioRank) then
		return {RankData.StudioRank}
	end

	return {}
end

-- Titel passend zum Rang vergeben (aus TitleData.List) und nicht passende Staff-Titel entfernen
local function syncRankTitles(player: Player, rankNames: {string})
	local session

	for _ = 1, 120 do
		session = Session.get(player)

		if session or player.Parent ~= Players then
			break
		end

		task.wait(0.5)
	end

	if not session or player.Parent ~= Players then
		return
	end

	session.data.titles = session.data.titles or {}

	local wantedTitles = {}
	local titleRanks = {}

	-- Titel aller vorhandenen Raenge sammeln.
	for _, rankName in ipairs(rankNames) do
		local rank = RankData.get(rankName)

		if rank and type(rank.title) == "string" and rank.title ~= "" then
			wantedTitles[rank.title] = true
			titleRanks[rank.title] = rank.DisplayName or rankName
		end
	end

	-- Nicht mehr passende Staff-Titel entfernen.
	for _, def in ipairs(TitleData.List) do
		if def.staff
			and def.grantable
			and not wantedTitles[def.id]
			and session.data.titles[def.id] then

			TitleService.revoke(session, def.id)
		end
	end

	-- Vorhandenen ausgeruesteten Titel behalten, sofern er noch gehoert.
	local equipped = session.data.title

	if equipped and not session.data.titles[equipped] then
		equipped = nil
	end

	-- Alle passenden Titel vergeben.
	for _, rankName in ipairs(rankNames) do
		local rank = RankData.get(rankName)
		local wanted = rank and rank.title

		if wanted and wanted ~= "" then
			local def = TitleData.get(wanted)

			if not def then
				warn("[Admin] Titel '" .. tostring(wanted)
					.. "' von Rang " .. tostring(rankName)
					.. " existiert nicht in TitleData.List.")

			else
				local shouldEquip = not equipped

				local success = TitleService.grant(
					session,
					wanted,
					shouldEquip,
					rank.DisplayName or rankName
				)

				if success and shouldEquip then
					equipped = wanted
				elseif not success then
					warn("[Admin] Titel konnte nicht vergeben werden: " .. wanted)
				end
			end
		end
	end
end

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

local function refreshLeaderstats(session: any)
	local stats = session.player:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = session.data.coins
		stats.Enten.Value = count(session.data.ducks)
	end
end

local function characterOf(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end

local function nameOf(list: {Player}, all: boolean): string
	if all then
		return "alle Spieler (" .. #list .. ")"
	end
	return list[1] and list[1].DisplayName or "?"
end

-- Ziel: "all", "me" oder eine UserId. Rueckgabe: Spielerliste, alle?
local function targets(actor: Player, target: any): ({Player}?, boolean)
	if target == "all" then
		return Players:GetPlayers(), true
	end
	if target == nil or target == "me" or target == actor.UserId then
		return {actor}, false
	end
	if type(target) == "number" then
		local player = Players:GetPlayerByUserId(target)
		if player then
			return {player}, false
		end
	end
	return nil, false
end

local function flagsOf(player: Player): any
	local state = flags[player]
	if not state then
		state = {speed = 1, jump = 1, size = 1, frozen = false}
		flags[player] = state
	end
	return state
end

-- Tempo, Sprung, Groesse und Einfrieren auf die aktuelle Spielfigur anwenden
local function applyFlags(player: Player)
	local state = flags[player]
	local character, root, humanoid = characterOf(player)
	if not state or not character or not humanoid then
		return
	end
	humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * state.speed
	if humanoid.UseJumpPower then
		humanoid.JumpPower = StarterPlayer.CharacterJumpPower * math.sqrt(state.jump)
	else
		humanoid.JumpHeight = StarterPlayer.CharacterJumpHeight * state.jump
	end
	if math.abs(character:GetScale() - state.size) > 0.001 then
		character:ScaleTo(state.size)
	end
	if root then
		root.Anchored = state.frozen
	end
end

local function filterFor(text: string, fromUserId: number, toUserId: number?): string?
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(
			text,
			fromUserId,
			Enum.TextFilterContext.PublicChat
		)

		if toUserId then
			return filtered:GetNonChatStringForUserAsync(toUserId)
		end

		return filtered:GetNonChatStringForBroadcastAsync()
	end)

	if not ok then
		warn("[TextFilter ERROR]", tostring(result))
		warn("[TextFilter INFO] UserId:", fromUserId, "| Text:", text)
		return nil
	end

	return result
end

-- Spielstand komplett zuruecksetzen. Die Tabelle wird an Ort und Stelle ersetzt, weil der
-- DataService genau diese Tabelle speichert. Einstellungen und Besitzer-Bonus bleiben.
local function resetSession(session: any)
	local plot = session.plot
	local data = session.data
	for _, name in ipairs({"Ducks", "Eggs", "Incubators", "Decor"}) do
		local folder = plot and plot:FindFirstChild(name)
		if folder then
			folder:ClearAllChildren()
		end
	end
	session.layTimers = {}
	session.eggs = {}
	session.eggCount = 0
	session.nestEggs = 0
	session.offline = nil

	-- Titel merken, die der Reset behalten soll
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

	-- Behaltene Titel wieder vergeben
	data.titles = data.titles or {}
	for _, id in ipairs(keptTitles) do
		data.titles[id] = true
	end
	if type(keptEquipped) == "string" and data.titles[keptEquipped] then
		data.title = keptEquipped
	end
	TitleService.refresh(session)

	if plot then
		PlotService.rebuild(session)
		local clock = os.clock()
		for uid, duck in pairs(data.ducks) do
			if duck.p then
				PlotService.addDuck(session, uid)
				session.layTimers[uid] = clock + rng:NextNumber(2, 5)
			end
		end
	end
	for key in pairs(data) do
		if key ~= "lock" then
			Session.touch(session, key)
		end
	end
	refreshLeaderstats(session)
	local character = session.player.Character
	if character and plot then
		character:PivotTo(PlotService.spawnCFrame(session))
	end
end

local function unlock(session: any, what: string): {string}
	local data = session.data
	local done = {}
	if what == "upgrades" or what == "all" then
		for _, upgrade in ipairs(UpgradeData.List) do
			data.upgrades[upgrade.id] = upgrade.max
		end
		Session.touch(session, "upgrades")
		table.insert(done, "Upgrades")
	end
	if (what == "plot" or what == "all") and data.plotLevel < #Config.PlotLevels then
		data.plotLevel = #Config.PlotLevels
		data.stats.plotLevel = data.plotLevel
		PlotService.rebuild(session)
		PlotService.rehomeDucks(session)
		Session.touch(session, "plotLevel", "stats")
		Session.fx(session, "plotUpgraded", {level = data.plotLevel})
		table.insert(done, "Hof")
	end
	if what == "biomes" or what == "all" then
		for _, biome in ipairs(BiomeData.List) do
			data.biomes[biome.id] = true
		end
		data.stats.biomesUnlocked = count(data.biomes)
		Session.touch(session, "biomes", "stats")
		table.insert(done, "Biome")
	end
	if what == "collection" or what == "all" then
		for _, duck in ipairs(DuckData.List) do
			if not data.discovered[duck.id] then
				data.discovered[duck.id] = {n = 1}
			end
		end
		data.stats.uniqueDucks = count(data.discovered)
		Session.touch(session, "discovered", "stats")
		table.insert(done, "Sammlung")
	end
	if what == "hatch" or what == "all" then
		local now = os.time()
		for _, incubating in pairs(data.incubating) do
			incubating.ends = now
		end
		table.insert(done, "Brut")
	end
	session.checkProgress = true
	return done
end

-- Befehle ---------------------------------------------------------------------------------
local history = {}
local function staffRole(actor: Player): string
	local rank = rankOf(actor)
	return rank and rank.DisplayName or "Admin"
end

local function record(actor, target, kind, role, days)
	table.insert(history, 1, {at=os.time(), actor=actor.Name, target=target.Name, kind=kind, role=role or staffRole(actor), days=days})
	if #history>20 then table.remove(history) end
end

local commands = {}

-- Alle Berechtigungen des Spielers (der Client blendet damit Tabs und Knoepfe aus)
local function permissionMap(player: Player): any
	local map = {}
	for _, key in ipairs(RankData.AllPermissions) do
		map[key] = RankData.has(rankCache[player], key, player.UserId)
	end
	return map
end

function commands.info(actor: Player, _args: any)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local session = Session.get(player)
		local state = flags[player] or {}
		table.insert(list, {
			userId = player.UserId, name = player.Name, display = player.DisplayName,
			coins = session and session.data.coins or 0,
			gold = session and session.data.gold or 0,
			ducklings = session and session.data.ducklings or 0,
			candy = session and session.data.candy or 0,
			title = session and session.data.title or "",
			vip = player:GetAttribute("VIP") == true,
			ducks = session and count(session.data.ducks) or 0,
			plot = session and session.data.plotLevel or 0,
			admin = adminCache[player] == true,
			protected = RankData.isProtected(player.UserId) or isCreatorId(player.UserId),
			priority = priorityOf(player),
			fly = player:GetAttribute("AdminFly") == true,
			noclip = player:GetAttribute("AdminNoclip") == true,
			frozen = state.frozen == true, speed = state.speed or 1, jump = state.jump or 1, size = state.size or 1,
		})
	end
	local rank = rankOf(actor)
	return reply(true, nil, {
		players = list, event = Root:GetAttribute("Event"), me = actor.UserId, moderation = history,
		perms = permissionMap(actor), priority = priorityOf(actor), rank = rank and rank.DisplayName or "",
	})
end

function commands.coins(actor: Player, args: any)
	local amount = args.amount
	if not isNumber(amount) or amount < 0 or amount > MAX_COINS then
		return reply(false, "Ungültiger Betrag.")
	end
	amount = math.floor(amount)
	local mode = args.mode
	if mode ~= "give" and mode ~= "take" and mode ~= "set" then
		return reply(false)
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session then
			local data = session.data
			if mode == "give" then
				data.coins = math.min(MAX_COINS, data.coins + amount)
				Session.fx(session, "adminGift", {kind = "coins", amount = amount, from = actor.DisplayName, fromId = actor.UserId})
			elseif mode == "take" then
				data.coins = math.max(0, data.coins - amount)
			else
				data.coins = amount
			end
			Session.touch(session, "coins")
			refreshLeaderstats(session)
		end
	end
	local verb = mode == "give" and "gegeben" or (mode == "take" and "abgezogen" or "gesetzt")
	return reply(true, Format.short(amount) .. " Coins " .. verb .. ": " .. nameOf(list, all))
end

-- Gold, Ducklings, Candy (Coins laufen ueber commands.coins)
function commands.currency(actor: Player, args: any)
	local currency = args.currency
	if currency == "coins" then
		return commands.coins(actor, args)
	end
	local maxValue = CURRENCY_MAX[currency]
	if not maxValue then
		return reply(false)
	end
	local amount = args.amount
	if not isNumber(amount) or amount < 0 or amount > maxValue then
		return reply(false, "Ungültiger Betrag.")
	end
	amount = math.floor(amount)
	local mode = args.mode
	if mode ~= "give" and mode ~= "take" and mode ~= "set" then
		return reply(false)
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session then
			local data = session.data
			local current = data[currency] or 0
			if mode == "give" then
				data[currency] = math.min(maxValue, current + amount)
				Session.fx(session, "reward", {reward = {[currency] = amount}, source = "admin"})
			elseif mode == "take" then
				data[currency] = math.max(0, current - amount)
			else
				data[currency] = amount
			end
			Session.touch(session, currency)
		end
	end
	local verb = mode == "give" and "gegeben" or (mode == "take" and "abgezogen" or "gesetzt")
	return reply(true, Format.commas(amount) .. " " .. CURRENCY_NAMES[currency] .. " " .. verb .. ": " .. nameOf(list, all))
end

-- Ein einzelner Spieler als Ziel (nicht "alle")
local function single(actor: Player, target: any): (Player?, any)
	if target == "all" then
		return nil, nil
	end
	local list = targets(actor, target)
	local player = list and list[1]
	return player, player and Session.get(player)
end

-- Komplettes Inventar eines Spielers fuer den Inventar-Tab
function commands.inspect(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Wähle links einen einzelnen Spieler.")
	end
	local data = session.data
	local ducks = {}
	for uid, duck in pairs(data.ducks) do
		table.insert(ducks, {uid = uid, id = duck.id, s = duck.s == true, q = duck.q or 0, p = duck.p == true, m = MutationData.normalize(duck.m)})
	end
	local eggs = {}
	for id, amount in pairs(data.hatchEggs) do
		if type(amount) == "number" and amount > 0 then
			eggs[id] = amount
		end
	end
	local decor = {}
	for id, amount in pairs(data.decorOwned or {}) do
		if type(amount) == "number" and amount > 0 then
			decor[id] = amount
		end
	end
	local passes = {}
	for _, pass in ipairs(MonetizationData.Passes) do
		passes[pass.key] = {owned = data.passes[pass.key] == true, granted = data.passGrants ~= nil and data.passGrants[pass.key] == true}
	end
	local titles = {}
	for id in pairs(data.titles or {}) do
		titles[id] = true
	end
	local pets = {}
	for id, amount in pairs(data.pets or {}) do
		if type(amount) == "number" and amount > 0 then
			pets[id] = amount
		end
	end
	local petEggs = {}
	for id, amount in pairs(data.petEggs or {}) do
		if type(amount) == "number" and amount > 0 then
			petEggs[id] = amount
		end
	end
	return reply(true, nil, {
		userId = player.UserId, name = player.Name, display = player.DisplayName,
		coins = data.coins, gold = data.gold or 0, ducklings = data.ducklings or 0, candy = data.candy or 0,
		plotLevel = data.plotLevel, incubating = count(data.incubating),
		ducks = ducks, eggs = eggs, decor = decor, passes = passes, titles = titles, title = data.title or "",
		pets = pets, petEggs = petEggs, petEquip = table.clone(data.petEquip or {}),
		owner = TitleService.isOwner(player), actorOwner = TitleService.isOwner(actor),
		passPreview = session.passPreview == true,
	})
end

function commands.removeDuck(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	if not isString(args.uid, 40) then
		return reply(false)
	end
	local duck = session.data.ducks[args.uid]
	local def = duck and DuckData.get(duck.id)
	local ok, message = GameService.removeDuck(session, args.uid)
	if not ok then
		return reply(false, message)
	end
	return reply(true, (def and def.name or "Ente") .. " entfernt: " .. player.DisplayName)
end

function commands.setEgg(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	local egg = isString(args.egg) and EggData.hatch(args.egg)
	local amount = args.amount
	-- delta: relativ zum aktuellen Bestand (+1, -1, +10)
	local store = (egg and egg.pet) and session.data.petEggs or session.data.hatchEggs
	if egg and isNumber(args.delta) and args.delta % 1 == 0 then
		amount = math.max(0, (store[args.egg] or 0) + args.delta)
	end
	if not egg or not isNumber(amount) or amount % 1 ~= 0 or amount < 0 or amount > 100000 then
		return reply(false, "Ungültiges Ei oder Anzahl.")
	end
	if egg.pet then
		PetService.adminSetEgg(session, args.egg, amount)
	else
		session.data.hatchEggs[args.egg] = amount > 0 and amount or nil
		Session.touch(session, "hatchEggs")
	end
	return reply(true, egg.name .. ": " .. amount .. "x bei " .. player.DisplayName)
end

-- Pets geben oder Anzahl setzen: {target, pet, amount | delta}; target "all" nur mit delta > 0
function commands.pet(actor: Player, args: any)
	local pet = isString(args.pet) and PetData.get(args.pet)
	if not pet then
		return reply(false, "Unbekanntes Pet.")
	end
	if args.target == "all" then
		local delta = args.delta
		if not isNumber(delta) or delta % 1 ~= 0 or delta < 1 or delta > 100 then
			return reply(false, "Für alle Spieler nur mit +Anzahl.")
		end
		local list, all = targets(actor, "all")
		for _, player in ipairs(list or {}) do
			local session = Session.get(player)
			if session then
				for _ = 1, delta do
					PetService.grant(session, pet.id, "admin")
				end
				Session.fx(session, "adminGift", {kind = "pet", pet = pet.id, amount = delta, from = actor.DisplayName, fromId = actor.UserId})
			end
		end
		return reply(true, delta .. "x " .. pet.name .. " gegeben: " .. nameOf(list or {}, all))
	end
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	local current = session.data.pets[pet.id] or 0
	local amount = args.amount
	if isNumber(args.delta) and args.delta % 1 == 0 then
		amount = math.max(0, current + args.delta)
	end
	if not isNumber(amount) or amount % 1 ~= 0 or amount < 0 or amount > 1000 then
		return reply(false, "Ungültige Anzahl.")
	end
	if amount > current then
		for _ = 1, amount - current do
			PetService.grant(session, pet.id, "admin")
		end
		Session.fx(session, "adminGift", {kind = "pet", pet = pet.id, amount = amount - current, from = actor.DisplayName, fromId = actor.UserId})
	else
		PetService.adminSetPet(session, pet.id, amount)
	end
	return reply(true, pet.name .. ": " .. amount .. "x bei " .. player.DisplayName)
end

function commands.setDecor(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	local def = isString(args.decor) and DecorData.get(args.decor)
	local amount = args.amount
	if def and isNumber(args.delta) and args.delta % 1 == 0 then
		amount = math.max(0, (session.data.decorOwned[args.decor] or 0) + args.delta)
	end
	if not def or not def.premium or not isNumber(amount) or amount % 1 ~= 0 or amount < 0 or amount > 1000 then
		return reply(false, "Ungültige Deko oder Anzahl.")
	end
	session.data.decorOwned[args.decor] = amount > 0 and amount or nil
	Session.touch(session, "decorOwned")
	return reply(true, def.name .. ": " .. amount .. "x bei " .. player.DisplayName)
end

-- Gamepass-Vorteile schenken (wirkt wie gekauft, bleibt gespeichert) oder zuruecknehmen.
-- Ziel: ein Spieler, "all" (dieser Server) oder (per Global) jeder Spieler.
function commands.pass(actor: Player, args: any)
	local pass = isString(args.key) and MonetizationData.pass(args.key)
	if not pass then
		return reply(false)
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	local on = args.on == true
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session then
			MonetizationService.grantPass(session, pass.key, on)
			if on and player ~= actor then
				Session.fx(session, "passBought", {key = pass.key})
			end
		end
	end
	return reply(true, pass.name .. (on and " geschenkt: " or " zurückgenommen: ") .. nameOf(list, all))
end

-- Spieler-Ansicht: echte Gamepasses voruebergehend ausblenden (nur diese Sitzung). Der Ersteller
-- besitzt alle Gamepasses seines Spiels automatisch und sieht so trotzdem, was normale Spieler sehen.
function commands.passPreview(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	session.passPreview = args.on == true
	task.spawn(MonetizationService.refreshPasses, session)
	if session.passPreview then
		return reply(true, "Spieler-Ansicht an: gekaufte Gamepasses von " .. player.DisplayName .. " zählen gerade nicht (Geschenke schon).")
	end
	return reply(true, "Spieler-Ansicht aus: alle Gamepasses von " .. player.DisplayName .. " zählen wieder.")
end

-- Titel vergeben/entfernen. Owner gibt es nur einmal (automatisch fuer den Besitzer).
function commands.title(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Wähle links einen einzelnen Spieler.")
	end
	local def = isString(args.id) and TitleData.get(args.id)
	if not def then
		return reply(false)
	end
	if not def.grantable then
		return reply(false, "Den Owner-Titel trägt nur der Besitzer des Spiels.")
	end
	local on = args.on == true
	if on then
		TitleService.grant(session, def.id, args.equip == true, actor.DisplayName)
	else
		TitleService.revoke(session, def.id)
	end
	return reply(true, "Titel „" .. def.name .. "“ " .. (on and "vergeben an " or "entfernt bei ") .. player.DisplayName)
end

-- Getragenen Titel eines Spielers setzen ("" = keiner)
function commands.equipTitle(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	local id = args.id
	if type(id) ~= "string" or #id > 32 then
		return reply(false)
	end
	if not TitleService.equip(session, id) then
		return reply(false, "Diesen Titel hat der Spieler noch nicht.")
	end
	local def = TitleData.get(id)
	return reply(true, def and (def.name .. " ausgerüstet: " .. player.DisplayName) or ("Titel abgelegt: " .. player.DisplayName))
end

function commands.egg(actor: Player, args: any)
	local eggId = args.egg
	local amount = args.amount
	local egg = isString(eggId) and EggData.hatch(eggId)
	if not egg or not isNumber(amount) or amount % 1 ~= 0 or amount < 1 or amount > 1000 then
		return reply(false, "Ungültiges Ei oder Anzahl.")
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session then
			if egg.pet then
				PetService.giveEggs(session, eggId, amount)
			else
				session.data.hatchEggs[eggId] = (session.data.hatchEggs[eggId] or 0) + amount
				Session.touch(session, "hatchEggs")
			end
			Session.fx(session, "adminGift", {kind = "egg", egg = eggId, amount = amount, from = actor.DisplayName, fromId = actor.UserId})
		end
	end
	return reply(true, amount .. "x " .. egg.name .. " gegeben: " .. nameOf(list, all))
end

function commands.duck(actor: Player, args: any)
	local def = isString(args.duck) and DuckData.get(args.duck)
	if not def then
		return reply(false, "Diese Ente gibt es nicht.")
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	local given = 0
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session and session.plot then
			local data = session.data
			if count(data.ducks) + count(data.incubating) < Config.MAX_DUCKS_OWNED then
				local x, z = PlotService.randomLandPoint(session)
				local uid, duck, isNew = GameService.grantDuck(session, def.id, x, z)
				if args.shiny == true then
					duck.s = true
					data.discovered[def.id].shiny = true
					local entry = session.plot.Ducks:FindFirstChild(uid)
					if entry then
						entry:SetAttribute("Shiny", true)
					end
				end
				if args.perfect == true then
					duck.q = Config.QUALITY_MAX
				end
				-- Mutationen (stapelbar, jede nur einmal). Cutscene nur, wenn der Admin sie anfordert.
				local mutations = MutationData.normalize(args.mutations)
				if #mutations > 0 then
					MutationService.setMutations(session, uid, mutations, {cutscene = false})
				end
				Session.touch(session, "ducks", "discovered")
				if args.show == true then
					Session.fx(session, "hatched", {
						duck = def.id, uid = uid, shiny = duck.s, quality = duck.q, isNew = isNew, placed = duck.p,
						egg = EGG_FOR_RARITY[def.rarity] or "basic", x = x, z = z, mutations = duck.m,
					})
				else
					Session.fx(session, "adminGift", {kind = "duck", duck = def.id, shiny = duck.s, from = actor.DisplayName, fromId = actor.UserId})
				end
				-- Cutscene fuer die mitgegebenen Mutationen (bei "Show" erst nach der Schluepf-Animation)
				if args.cutscene == true and #mutations > 0 then
					local delay = args.show == true and 6 or 0.6
					task.delay(delay, function()
						if player.Parent == Players and session.data.ducks[uid] then
							local stepBefore = {}
							for _, mutationId in ipairs(mutations) do
								local stepAfter = MutationData.merge(stepBefore, {mutationId})
								Session.fx(session, "mutation", {
									uid = uid, duck = def.id, added = mutationId, before = stepBefore, after = stepAfter, shiny = duck.s == true,
								})
								stepBefore = stepAfter
							end
						end
					end)
				end
				given += 1
			end
		end
	end
	if given == 0 then
		return reply(false, "Niemand konnte die Ente bekommen (Entenlimit erreicht?).")
	end
	return reply(true, def.name .. " gegeben: " .. nameOf(list, all))
end

-- Egg-Stock sofort auffuellen (Kontingent der aktuellen Runde zuruecksetzen)
function commands.restock(actor: Player, args: any)
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session then
			StockService.refill(session)
			Session.fx(session, "restock", {admin = true})
		end
	end
	return reply(true, "Egg-Stock aufgefüllt: " .. nameOf(list, all))
end

function commands.unlock(actor: Player, args: any)
	local what = args.what
	if what ~= "upgrades" and what ~= "plot" and what ~= "biomes" and what ~= "collection" and what ~= "hatch" and what ~= "all" then
		return reply(false)
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	local done = {}
	for _, player in ipairs(list) do
		local session = Session.get(player)
		if session and session.plot then
			done = unlock(session, what)
		end
	end
	if #done == 0 then
		return reply(true, "Schon alles freigeschaltet: " .. nameOf(list, all))
	end
	return reply(true, "Freigeschaltet (" .. table.concat(done, ", ") .. "): " .. nameOf(list, all))
end

function commands.reset(actor: Player, args: any)
	if args.target == "all" then
		return reply(false, "Zurücksetzen geht nur für einen Spieler.")
	end
	local list = targets(actor, args.target)
	local player = list and list[1]
	local session = player and Session.get(player)
	if not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	resetSession(session)
	-- Alten DataStore-Eintrag sofort mit dem frischen Stand ueberschreiben (kein Rueckfall auf alte Daten)
	local saved = DataService.saveNow(player)
	if player ~= actor then
		Session.notify(session, "Dein Spielstand wurde von einem Admin zurückgesetzt.", "info")
	end
	if saved then
		return reply(true, "Spielstand zurückgesetzt und im DataStore gelöscht: " .. player.DisplayName)
	end
	return reply(true, "Spielstand zurückgesetzt, aber der DataStore konnte nicht aktualisiert werden: " .. player.DisplayName)
end

function commands.toggle(actor: Player, args: any)
	local kind = args.kind
	local on = args.on == true
	if kind ~= "fly" and kind ~= "noclip" and kind ~= "freeze" then
		return reply(false)
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		if kind == "fly" then
			player:SetAttribute("AdminFly", on or nil)
		elseif kind == "noclip" then
			player:SetAttribute("AdminNoclip", on or nil)
		else
			flagsOf(player).frozen = on
			applyFlags(player)
		end
	end
	local label = kind == "fly" and "Fliegen" or (kind == "noclip" and "Noclip" or "Einfrieren")
	return reply(true, label .. (on and " an: " or " aus: ") .. nameOf(list, all))
end

local LIMITS = {speed = {0.25, 12}, jump = {0, 20}, size = {0.25, 5}}

function commands.stat(actor: Player, args: any)
	local kind = args.kind
	local value = args.value
	local limit = LIMITS[kind]
	if not limit or not isNumber(value) or value < limit[1] or value > limit[2] then
		return reply(false)
	end
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		flagsOf(player)[kind] = value
		applyFlags(player)
	end
	local label = kind == "speed" and "Tempo" or (kind == "jump" and "Sprung" or "Größe")
	return reply(true, label .. " " .. value .. "x: " .. nameOf(list, all))
end

function commands.normal(actor: Player, args: any)
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	for _, player in ipairs(list) do
		flags[player] = {speed = 1, jump = 1, size = 1, frozen = false}
		player:SetAttribute("AdminFly", nil)
		player:SetAttribute("AdminNoclip", nil)
		applyFlags(player)
	end
	return reply(true, "Alles normal: " .. nameOf(list, all))
end

function commands.move(actor: Player, args: any)
	local where = args.where
	local list, all = targets(actor, args.target)
	if not list then
		return reply(false, "Spieler nicht gefunden.")
	end
	local _, actorRoot = characterOf(actor)
	if where == "goto" then
		local target = list[1]
		local _, targetRoot = characterOf(target)
		if all or not targetRoot or not actorRoot or target == actor then
			return reply(false, "Wähle einen anderen Spieler als Ziel.")
		end
		(actor.Character :: Model):PivotTo(targetRoot.CFrame * CFrame.new(0, 0, 4))
		return reply(true, "Zu " .. target.DisplayName .. " gebeamt.")
	end
	local labels = {bring = "Hergeholt", hub = "Zum Markt", plot = "Zum Hof", respawn = "Respawn", launch = "Hochgeschleudert"}
	if not labels[where] then
		return reply(false)
	end
	for index, player in ipairs(list) do
		local character, root = characterOf(player)
		local session = Session.get(player)
		if where == "respawn" then
			task.spawn(player.LoadCharacter, player)
		elseif character and root then
			if where == "bring" and actorRoot and player ~= actor then
				local angle = index / math.max(1, #list) * math.pi * 2
				character:PivotTo(actorRoot.CFrame * CFrame.new(math.cos(angle) * 6, 0, math.sin(angle) * 6 - 2))
			elseif where == "hub" then
				character:PivotTo(CFrame.new(Config.HUB_POSITION + Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))))
			elseif where == "plot" and session and session.plot then
				character:PivotTo(PlotService.spawnCFrame(session))
			elseif where == "launch" then
				Root.Remotes.Fx:FireClient(player, "adminLaunch", {power = 160})
			end
		end
	end
	return reply(true, labels[where] .. ": " .. nameOf(list, all))
end

function commands.warnPlayer(actor: Player,args: any)
	local player=single(actor,args.target)
	if not player or player==actor or not canModerate(actor, player) then return reply(false,"Wähle einen Spieler mit niedrigerem Rang.") end
	if not isString(args.reason,640) or not args.reason:match("%S") then return reply(false,"Bitte gib einen Grund ein.") end
	if (utf8.len(args.reason) or 161)>160 then return reply(false,"Maximal 160 Zeichen.") end
	local filtered=filterFor(args.reason,actor.UserId,player.UserId)
	if not filtered or filtered=="" then return reply(false,"Die Nachricht konnte nicht geprüft werden.") end
	if player.Parent~=Players then return reply(false,"Spieler ist nicht mehr online.") end
	Root.Remotes.Notify:FireClient(player,"⚠ "..actor.DisplayName.." · "..filtered,"error")
	record(actor,player,"warn")
	return reply(true,"Verwarnung gesendet.")
end

local banDays = {[-1]=true, [1]=true, [3]=true, [7]=true, [14]=true, [30]=true}
local pendingBans = {}

function commands.ban(actor: Player, args: any)
	local targetId = type(args.target) == "number" and args.target or nil
	if not targetId or targetId <= 0 or targetId % 1 ~= 0 or targetId == actor.UserId then
		return reply(false, "Wähle einen anderen Spieler.")
	end
	local targetPlayer = Players:GetPlayerByUserId(targetId)
	if not targetPlayer and not RankData.has(rankCache[actor], "target.user", actor.UserId) then
		return reply(false, "Keine Berechtigung (target.user).")
	end
	if not canModerateId(actor, targetId, "ban") then
		return reply(false, "Du darfst nur Spieler mit niedrigerem Rang bannen (oder benötigst moderation.ban.bypass).")
	end
	if type(args.days) ~= "number" or not banDays[args.days] then return reply(false, "Ungültige Sperrdauer.") end
	if not isString(args.reason,640) or not args.reason:match("%S") then return reply(false,"Bitte gib einen Grund ein.") end
	if (utf8.len(args.reason) or 161) > 160 then return reply(false,"Maximal 160 Zeichen.") end
	if pendingBans[targetId] then return reply(false,"Sperre wird bereits verarbeitet.") end
	pendingBans[targetId] = true
	local ok, result = pcall(function()
		-- Offline-Spieler: Text fuer alle filtern (GetNonChatStringForUserAsync braucht einen Spieler im Spiel)
		local reason = filterFor(args.reason, actor.UserId, targetPlayer and targetId or nil)
		if not reason or not reason:match("%S") then return reply(false,"Die Nachricht konnte nicht geprüft werden.") end
		local role = staffRole(actor)
		local by = role .. " @" .. actor.Name
		local days = args.days
		local config = {
			UserIds = {targetId}, Duration = days == -1 and -1 or days * 86400,
			DisplayReason = by .. " · " .. reason,
			PrivateReason = ("%s (%d) · %s"):format(by, actor.UserId, reason),
			ApplyToUniverse = true, ExcludeAltAccounts = true,
		}
		Players:BanAsync(config)
		record(actor, {Name = nameOfUserId(targetId)}, "ban", role, days)
		return reply(true,"Sperre erfolgreich gesetzt.")
	end)
	pendingBans[targetId] = nil
	if not ok then
		warn("[Admin] BanAsync failed for " .. targetId .. ": " .. tostring(result))
		return reply(false,"Sperre fehlgeschlagen.")
	end
	return result
end

function commands.unban(actor: Player, args: any)
	local userId = args.userId
	if not isNumber(userId) or userId <= 0 or userId % 1 ~= 0 then
		return reply(false, "Ungültige User-ID.")
	end
	local ok, err = pcall(function()
		Players:UnbanAsync({UserIds = {userId}, ApplyToUniverse = true})
	end)
	if not ok then
		warn("[Admin] UnbanAsync failed for " .. userId .. ": " .. tostring(err))
		return reply(false, "Entsperren fehlgeschlagen.")
	end
	local name = nameOfUserId(userId)
	record(actor, {Name = name}, "unban")
	return reply(true, name .. " wurde entsperrt.")
end

function commands.kick(actor: Player, args: any)
	local list, all = targets(actor, args.target)
	local player = list and list[1]
	if all then
		return reply(false, "Wähle einen einzelnen Spieler.")
	end
	local targetId = player and player.UserId or (type(args.target) == "number" and args.target or nil)
	if not targetId or targetId <= 0 or targetId % 1 ~= 0 then
		return reply(false, "Spieler nicht gefunden.")
	end
	if targetId == actor.UserId or not canModerateId(actor, targetId, "kick") then
		return reply(false, "Du darfst nur Spieler mit niedrigerem Rang kicken (oder benötigst moderation.kick.bypass).")
	end
	if not player and not RankData.has(rankCache[actor], "target.user", actor.UserId) then
		return reply(false, "Keine Berechtigung (target.user).")
	end
	local role = staffRole(actor)
	local reason = ("Du wurdest von %s @%s aus dem Server entfernt."):format(role, actor.Name)
	if args.reason ~= nil and args.reason ~= "" then
		if not isString(args.reason,640) or (utf8.len(args.reason) or 161)>160 then return reply(false,"Maximal 160 Zeichen.") end
		local filtered = filterFor(args.reason, actor.UserId, player and targetId or nil)
		if not filtered or filtered == "" then return reply(false,"Die Nachricht konnte nicht geprüft werden.") end
		reason ..= " Grund: " .. filtered
	end
	if player then
		if player.Parent ~= Players then return reply(false,"Spieler ist nicht mehr online.") end
		player:Kick(reason)
		record(actor,player,"kick",role)
		return reply(true, player.DisplayName .. " wurde gekickt.")
	end
	-- Spieler ist nicht auf diesem Server: Kick an alle Server schicken
	pcall(GlobalAdmin.send, {action = "kickUser", userId = targetId, reason = reason})
	local name = nameOfUserId(targetId)
	record(actor, {Name = name}, "kick", role)
	return reply(true, "Kick an alle Server gesendet: " .. name)
end

-- Perms: Raenge und Permissions (auch offline) -----------------------------------------------
local function targetIdOf(args: any): number?
	local target = args.target
	if type(target) == "number" and target > 0 and target % 1 == 0 then
		return target
	end
	return nil
end

-- Andere Server sofort neu laden lassen
local function broadcastPerms()
	pcall(GlobalAdmin.send, {action = "permsRefresh"})
end

function commands.permsInfo(actor: Player, args: any)
	local targetId = targetIdOf(args)
	if not targetId then
		return reply(false, "Wähle einen einzelnen Spieler.")
	end
	if args.refresh == true then
		PermsService.refresh()
	end
	local actorRanks = rankCache[actor]
	local ranks = ranksOfUserId(targetId)
	local extra = PermsService.getExtra(targetId)

	local rankList = {}
	for name, def in pairs(RankData.Ranks) do
		table.insert(rankList, {
			id = name, display = def.DisplayName or name, priority = def.priority or 0,
			has = table.find(ranks, name) ~= nil,
			grantable = RankData.canGrantRank(actorRanks, actor.UserId, name),
		})
	end
	table.sort(rankList, function(a: any, b: any): boolean
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.id < b.id
	end)

	local permList = {}
	for _, key in ipairs(RankData.AllPermissions) do
		table.insert(permList, {
			id = key,
			on = RankData.has(ranks, key, targetId),
			extra = extra[key], -- true = extra gegeben, false = extra entzogen, nil = nur ueber Rang
			-- perms.*-Rechte sind absichtlich nicht ueber das Panel editierbar.
			grantable = not key:match("^perms%.")
				and RankData.canGrantPermission(actorRanks, actor.UserId, key) or false,
		})
	end

	local highest = RankData.highest(ranks)
	return reply(true, nil, {
		userId = targetId, name = nameOfUserId(targetId), ranks = rankList, perms = permList,
		highest = highest and highest.DisplayName or nil,
		manageable = canManage(actor, targetId),
		rankManageable = targetId ~= actor.UserId and canManage(actor, targetId),
		protected = RankData.isProtected(targetId),
	})
end

-- Eine einzelne Permission ein-/ausschalten (live, auch offline)
function commands.permsSetEnabled(actor: Player, args: any)
	local targetId = targetIdOf(args)
	local permission = args.permission
	if not targetId or not isString(permission, 60) or not table.find(RankData.AllPermissions, permission) then
		return reply(false, "Ungültige Eingabe.")
	end
	if permission:match("^perms%.") then
		return reply(false, "Berechtigungen aus dem Bereich 'perms' können nicht über das Panel geändert werden.")
	end
	if RankData.isProtected(targetId) then
		return reply(false, "Owner und Co-Owner haben immer alle Rechte.")
	end
	if not canManage(actor, targetId) then
		return reply(false, "Du kannst nur Spieler mit niedrigerem Rang ändern.")
	end
	if not RankData.canGrantPermission(rankCache[actor], actor.UserId, permission) then
		return reply(false, "Du kannst nur Rechte vergeben, die du selbst hast.")
	end
	local on = args.on == true
	-- Was der Spieler allein durch seine Raenge haette (ohne extrapermissions)
	local rankOnly = RankData.has(ranksOfUserId(targetId), permission)
	local value: boolean?
	if on then
		value = (not rankOnly) and true or nil
	else
		value = rankOnly and false or nil
	end
	local ok, err = PermsService.setExtra(targetId, permission, value)
	if not ok then
		return reply(false, err)
	end
	broadcastPerms()
	return reply(true, permission .. (on and " gegeben: " or " entzogen: ") .. nameOfUserId(targetId))
end

-- Einen Rang vergeben/entfernen (live, auch offline)
function commands.permsRank(actor: Player, args: any)
	local targetId = targetIdOf(args)
	local rankName = args.rank
	if not targetId or not RankData.get(rankName) then
		return reply(false, "Ungültige Eingabe.")
	end
	if targetId == actor.UserId then
		return reply(false, "Du kannst deine eigenen Ränge nicht über das Panel ändern.")
	end
	if not canManage(actor, targetId) then
		return reply(false, "Du kannst nur Spieler mit niedrigerem Rang ändern.")
	end
	if not RankData.canGrantRank(rankCache[actor], actor.UserId, rankName) then
		return reply(false, "Du kannst nur Ränge vergeben, die niedriger sind als dein höchster Rang.")
	end
	local on = args.on == true
	local ok, err
	if on then
		ok, err = PermsService.addRank(targetId, rankName)
	else
		ok, err = PermsService.removeRank(targetId, rankName)
	end
	if not ok then
		return reply(false, err)
	end
	broadcastPerms()
	local def = RankData.get(rankName)
	return reply(true, (def.DisplayName or rankName) .. (on and " vergeben: " or " entfernt: ") .. nameOfUserId(targetId))
end

-- Alle Raenge geben, die der Akteur vergeben darf
function commands.permsAllRanks(actor: Player, args: any)
	local targetId = targetIdOf(args)
	if not targetId then
		return reply(false, "Wähle einen einzelnen Spieler.")
	end
	if targetId == actor.UserId then
		return reply(false, "Du kannst deine eigenen Ränge nicht über das Panel ändern.")
	end
	if not canManage(actor, targetId) then
		return reply(false, "Du kannst nur Spieler mit niedrigerem Rang ändern.")
	end
	local list = table.clone(PermsService.getRanks(targetId))
	local added = 0
	for name in pairs(RankData.Ranks) do
		if not table.find(list, name) and RankData.canGrantRank(rankCache[actor], actor.UserId, name) then
			table.insert(list, name)
			added += 1
		end
	end
	if added == 0 then
		return reply(true, "Es gibt keine weiteren Ränge, die du vergeben darfst.")
	end
	local ok, err = PermsService.setRanks(targetId, list)
	if not ok then
		return reply(false, err)
	end
	broadcastPerms()
	return reply(true, added .. " Ränge vergeben: " .. nameOfUserId(targetId))
end
-- ENDE BLOCK 4

function commands.event(_actor: Player, args: any)
	local id = args.id
	if id == "stop" then
		EventService.stop()
		return reply(true, "Event beendet.")
	end
	local event = isString(id) and EventData.get(id)
	if not event then
		return reply(false)
	end
	EventService.stop()
	EventService.start(id)
	return reply(true, "Event gestartet: " .. event.name)
end

-- Mutation Events -----------------------------------------------------------------------------
-- args = {id = Mutations-Id, mode = "start" | "stop" | "stopAll"}; es koennen mehrere Events gleichzeitig laufen
function commands.mutationEvent(_actor: Player, args: any)
	local mode = args.mode
	if mode == "stopAll" then
		local stopped = MutationService.stopAll()
		return reply(true, stopped .. " Mutation Event(s) beendet.")
	end
	local mutation = isString(args.id) and MutationData.get(args.id)
	if not mutation then
		return reply(false, "Unbekannte Mutation.")
	end
	if mode == "stop" then
		MutationService.stopEvent(mutation.id)
		return reply(true, "Mutation Event beendet: " .. mutation.name)
	end
	local ok, message = MutationService.startEvent(mutation.id, {source = "admin"})
	if not ok then
		return reply(false, message)
	end
	return reply(true, "Mutation Event gestartet: " .. mutation.name)
end

function commands.globalMutationEvent(_actor: Player, args: any)
	local mode = args.mode
	if mode ~= "start" and mode ~= "stop" and mode ~= "stopAll" then
		return reply(false)
	end
	if mode ~= "stopAll" and not (isString(args.id) and MutationData.get(args.id)) then
		return reply(false, "Unbekannte Mutation.")
	end
	return reply(GlobalAdmin.send({action = "mutationEvent", mode = mode, id = args.id}))
end

-- Mutation einer bestimmten Ente eines Spielers hinzufuegen/entfernen: {target, uid, mutation, on, cutscene}
function commands.setMutation(actor: Player, args: any)
	local player, session = single(actor, args.target)
	if not player or not session then
		return reply(false, "Spieler nicht gefunden.")
	end
	local mutation = isString(args.mutation) and MutationData.get(args.mutation)
	if not mutation or not isString(args.uid, 40) then
		return reply(false)
	end
	local ok, message
	if args.on == true then
		ok, message = MutationService.add(session, args.uid, mutation.id, {cutscene = args.cutscene == true})
	else
		ok, message = MutationService.remove(session, args.uid, mutation.id)
	end
	if not ok then
		return reply(false, message)
	end
	return reply(true, mutation.name .. (args.on == true and " hinzugefügt: " or " entfernt: ") .. player.DisplayName)
end

function commands.announce(actor: Player | string, args: any)
	local text = args.text

	if not isString(text, 400) or not text:match("%S") then
		return reply(false, "Schreib zuerst eine Nachricht.")
	end

	local displayName: string
	local filtered: string?

	if typeof(actor) == "Instance" and actor:IsA("Player") then
		-- Normale Admin-Ankündigung
		displayName = actor.DisplayName
		filtered = filterFor(text, actor.UserId)

	elseif type(actor) == "string" then
		-- Systemnachricht
		displayName = actor

		-- Nur für vertrauenswürdige, serverseitig erzeugte Systemtexte
		filtered = text
	else
		return reply(false, "Ungültiger Absender.")
	end

	if not filtered then
		warn("[Admin Announce] Textfilter fehlgeschlagen für Absender:", displayName)
		return reply(false, "Die Nachricht konnte gerade nicht geprüft werden.")
	end

	Root.Remotes.Fx:FireAllClients("adminAnnounce", {
		text = filtered,
		from = displayName,
		duration = args.duration,
	})

	return reply(true, "Durchsage gesendet.")
end

function commands.globalEvent(_actor: Player, args: any)
	if not isString(args.id) or (args.id ~= "stop" and not EventData.get(args.id)) then
		return reply(false, "Unbekanntes Event.")
	end
	return reply(GlobalAdmin.send({action = "event", id = args.id}))
end

function commands.globalAnnounce(actor: Player, args: any)
	if not isString(args.text, 640) or not args.text:match("%S") then
		return reply(false, "Schreib zuerst eine Nachricht.")
	end
	local filtered = filterFor(args.text, actor.UserId)
	if not filtered then return reply(false, "Die Nachricht konnte nicht geprüft werden.") end
	return reply(GlobalAdmin.send({action = "announce", text = filtered, from = actor.DisplayName}))
end

function commands.coinRain(actor: Player, args: any)
	local amount = args.amount
	if not isNumber(amount) or amount < 1 or amount > 1e12 then
		return reply(false, "Ungültiger Betrag.")
	end
	amount = math.floor(amount)
	for _, player in ipairs(Players:GetPlayers()) do
		local session = Session.get(player)
		if session then
			session.data.coins = math.min(MAX_COINS, session.data.coins + amount)
			Session.touch(session, "coins")
			refreshLeaderstats(session)
		end
	end
	Root.Remotes.Fx:FireAllClients("adminCoinRain", {amount = amount, from = actor.DisplayName})
	return reply(true, "Coin-Regen: " .. Format.short(amount) .. " für alle!")
end

function commands.fun(actor: Player, args: any)
	local kind = args.kind
	if kind == "party" then
		Root.Remotes.Fx:FireAllClients("adminParty", {seconds = 30, from = actor.DisplayName})
		return reply(true, "Party-Modus für 30 Sekunden!")
	elseif kind == "duckRain" then
		Root.Remotes.Fx:FireAllClients("adminDuckRain", {count = 28, seed = rng:NextInteger(1, 1000000), from = actor.DisplayName})
		return reply(true, "Es regnet Enten!")
	end
	return reply(false)
end

function commands.time(_actor: Player, args: any)
	local target = TIMES[args.preset]
	if not target then
		return reply(false)
	end
	EventService.setWorldHour(target)
	return reply(true, "Tageszeit geändert.")
end


function commands.music(_actor: Player, args: any)
	if args.action == "stop" then
		MusicService:StopMusic()
		return reply(true, "Musik gestoppt.")
	elseif args.action == "play" then
		local id = args.id
		if type(id) ~= "string" or #id > 40 or not id:match("^rbxassetid://%d+$") then
			return reply(false, "Ungültige Sound-ID.")
		end
		MusicService:StopMusic() -- altes Lied zuerst beenden
		MusicService:PlayMusic(id)
		return reply(true, "Musik gestartet.")
	end
	return reply(false)
end

-- Globale Varianten: schicken die Aktion an alle Server (GlobalAdmin)
function commands.globalCoinRain(actor: Player, args: any)
	local amount = args.amount
	if not isNumber(amount) or amount < 1 or amount > 1e12 then
		return reply(false, "Ungültiger Betrag.")
	end
	return reply(GlobalAdmin.send({action = "coinRain", amount = math.floor(amount), from = actor.DisplayName}))
end

function commands.globalFun(actor: Player, args: any)
	if args.kind ~= "party" and args.kind ~= "duckRain" then
		return reply(false)
	end
	return reply(GlobalAdmin.send({action = "fun", kind = args.kind, from = actor.DisplayName}))
end

function commands.globalTime(_actor: Player, args: any)
	if not TIMES[args.preset] then
		return reply(false)
	end
	return reply(GlobalAdmin.send({action = "time", preset = args.preset}))
end

function commands.globalMusic(_actor: Player, args: any)
	if args.action == "play" then
		local id = args.id
		if type(id) ~= "string" or #id > 40 or not id:match("^rbxassetid://%d+$") then
			return reply(false, "Ungültige Sound-ID.")
		end
		return reply(GlobalAdmin.send({action = "music", mode = "play", id = id}))
	elseif args.action == "stop" then
		return reply(GlobalAdmin.send({action = "music", mode = "stop"}))
	end
	return reply(false)
end

-- Globale Vergaben: wirken auf alle Spieler, die gerade auf allen laufenden Servern online sind.
-- Nur diese freigegebenen Befehle werden akzeptiert (Titel, Inventar, Reset, Kick, Ban gehoeren nicht dazu).
local GLOBAL_GRANT_COMMANDS = {
	coins = true,
	currency = true,
	egg = true,
	duck = true,
	pet = true,
	pass = true,
	unlock = true,
	restock = true,
	toggle = true,
	stat = true,
	normal = true,
	move = true,
}

function commands.globalGrant(_actor: Player, args: any)
	local command = args.command
	local grantArgs = args.args

	if type(command) ~= "string" or not GLOBAL_GRANT_COMMANDS[command] then
		return reply(false, "Diese globale Aktion ist nicht erlaubt.")
	end
	if type(grantArgs) ~= "table" then
		return reply(false, "Ungültige Daten.")
	end
	if command == "move" and grantArgs.where ~= "plot" and grantArgs.where ~= "hub"
		and grantArgs.where ~= "respawn" and grantArgs.where ~= "launch" then
		return reply(false, "Herholen und Hinbeamen gehen nicht für alle Server.")
	end

	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, grantArgs)
	if not ok or #encoded > 700 then
		return reply(false, "Die Daten sind ungültig oder zu umfangreich.")
	end

	return reply(GlobalAdmin.send({
		action = "adminCommand",
		command = command,
		args = grantArgs,
		from = _actor.DisplayName,
	}))
end

-- Wird auf jedem Server aufgerufen, wenn eine globale Nachricht ankommt.
-- Die Berechtigung wurde schon auf dem Server geprueft, der die Aktion gestartet hat.
function AdminService.applyGlobal(message: any)
	if type(message) ~= "table" then
		return
	end

	local action = message.action

	if action == "adminCommand" then
		local command = message.command
		local grantArgs = message.args

		if type(command) ~= "string"
			or not GLOBAL_GRANT_COMMANDS[command]
			or type(grantArgs) ~= "table" then
			return
		end
		if command == "move" and grantArgs.where ~= "plot" and grantArgs.where ~= "hub"
			and grantArgs.where ~= "respawn" and grantArgs.where ~= "launch" then
			return
		end

		local handler = commands[command]
		if not handler then
			return
		end

		local succeeded = 0
		for _, player in ipairs(Players:GetPlayers()) do
			local session = Session.get(player)
			if session and player.Parent == Players then
				-- Jeder Server fuehrt die Aktion fuer seine eigenen Online-Spieler aus.
				local playerArgs = table.clone(grantArgs)
				playerArgs.target = player.UserId

				local ok, result = pcall(handler, player, playerArgs)
				if ok and type(result) == "table" and result.ok then
					succeeded += 1
				elseif not ok then
					warn("[Admin] Globale Vergabe fehlgeschlagen für " .. player.Name .. ": " .. tostring(result))
				end
			end
		end
		print(("[Admin] Globale Aktion %s: %d Spieler auf diesem Server."):format(command, succeeded))

	elseif action == "coinRain" and isNumber(message.amount) then
		for _, player in ipairs(Players:GetPlayers()) do
			local session = Session.get(player)
			if session then
				session.data.coins = math.min(MAX_COINS, session.data.coins + message.amount)
				Session.touch(session, "coins")
				refreshLeaderstats(session)
			end
		end
		Root.Remotes.Fx:FireAllClients("adminCoinRain", {amount = message.amount, from = message.from})

	elseif action == "fun" then
		if message.kind == "party" then
			Root.Remotes.Fx:FireAllClients("adminParty", {seconds = 30, from = message.from})
		elseif message.kind == "duckRain" then
			Root.Remotes.Fx:FireAllClients("adminDuckRain", {count = 28, seed = rng:NextInteger(1, 1000000), from = message.from})
		end

	elseif action == "mutationEvent" then
		MutationService.applyGlobal(message)

	elseif action == "event" then
		-- Globales (normales) Event: auf jedem Server starten oder beenden
		if message.id == "stop" then
			EventService.stop()
		elseif isString(message.id) and EventData.get(message.id) then
			EventService.stop()
			EventService.start(message.id)
		end

	elseif action == "time" and TIMES[message.preset] then
		EventService.setWorldHour(TIMES[message.preset])

	elseif action == "kickUser" and isNumber(message.userId) then
		local target = Players:GetPlayerByUserId(message.userId)
		if target then
			target:Kick(type(message.reason) == "string" and message.reason or "Du wurdest von einem Admin entfernt.")
		end

	elseif action == "permsRefresh" then
		task.spawn(PermsService.refresh)

	elseif action == "music" then
		if message.mode == "stop" then
			MusicService:StopMusic()
		elseif message.mode == "play"
			and type(message.id) == "string"
			and #message.id <= 40
			and message.id:match("^rbxassetid://%d+$") then
			MusicService:StopMusic()
			MusicService:PlayMusic(message.id)
		end
	end
end

-- Berechtigungen ------------------------------------------------------------------------------
-- Jeder Befehl braucht eine Berechtigung aus RankData.AllPermissions.
-- Was hier nicht steht, ist gesperrt (Standard: verboten).
local function perMode(args: any): string
	return "currency." .. tostring(args.mode)
end

local function perFun(args: any): string
	return args.kind == "party" and "abuse.party" or "abuse.duckRain"
end

local REQUIRED: {[string]: any} = {
	info = {},
	coins = perMode,
	currency = perMode,
	egg = "items.egg",
	duck = function(args: any): string
		local def = isString(args.duck) and DuckData.get(args.duck)

		if def and def.rarity == "Exclusive" then
			return "items.exclusive_duck"
		end
		return "items.duck"





	end
	,
	pet = function(args: any): string
		-- Pets geben (+) gehoert zu Items, Pets abziehen/setzen zum Inventar
		if isNumber(args.delta) and args.delta > 0 then
			return "items.pet"
		end
		return "inventory.editPets"
	end,
	unlock = "items.unlock",
	restock = "items.restock",
	reset = "moderation.reset",
	pass = function(args: any): string
		return args.on == true and "paid.give" or "paid.take"
	end,
	passPreview = "paid.preview",
	removeDuck = "inventory.removeDuck",
	setEgg = "inventory.editEggs",
	setDecor = "inventory.editDecor",
	title = "titles.grant",
	equipTitle = "titles.equip",
	toggle = function(args: any): string
		return "control." .. tostring(args.kind)
	end,
	stat = function(args: any): string
		return "control." .. tostring(args.kind)
	end,
	normal = "control.normal",
	move = function(args: any): any
		local where = tostring(args.where)
		if where == "bring" and args.target == "all" then
			return {"control.bring", "abuse.bringAll"}
		end
		return "control." .. where
	end,
	warnPlayer = "moderation.warn",
	unban = "moderation.unban",
	kick = "moderation.kick",
	ban = "moderation.ban",
	event = "abuse.event",
	globalEvent = "abuse.event",
	-- Mutation Events nutzen dieselbe Berechtigung wie normale Events
	mutationEvent = "abuse.event",
	globalMutationEvent = "abuse.event",
	setMutation = "items.duck",
	announce = "abuse.announce",
	globalAnnounce = "abuse.announce",
	coinRain = "abuse.coinRain",
	globalCoinRain = "abuse.coinRain",
	fun = perFun,
	globalFun = perFun,
	time = "abuse.time",
	globalTime = "abuse.time",
	music = "abuse.music",
	globalMusic = "abuse.music",
}

-- Wer darf Inventar-Daten eines Spielers lesen (auch fuer Paid- und Titel-Tab)?
local INSPECT_PERMISSIONS = {"inventory.view", "paid.give", "paid.take", "paid.preview", "titles.grant", "titles.equip"}
-- Befehle, die auch "alle auf diesem Server" treffen koennen
local SERVER_TARGET_COMMANDS = {
	coins = true, currency = true, egg = true, duck = true, pet = true, unlock = true, restock = true,
	toggle = true, stat = true, normal = true, move = true, pass = true,
}


local PERMS_ALLOWED = {
	permsInfo = {"perms.ranks", "perms.permissions", "perms.all"},
	permsSetEnabled = {"perms.permissions", "perms.all"},
	permsRank = {"perms.ranks", "perms.all"},
	permsAllRanks = {"perms.ranks", "perms.all"},
}



-- Rueckgabe: erlaubt?, fehlende Berechtigung
local function permitted(rankName: any, command: string, args: any, userId: number): (boolean, string)
	if command == "inspect" then
		for _, permission in ipairs(INSPECT_PERMISSIONS) do
			if RankData.has(rankName, permission, userId) then
				return true, ""
			end
		end
		return false, "inventory.view"
	end

	local permsRule = PERMS_ALLOWED[command]
	if permsRule then
		for _, permission in ipairs(permsRule) do
			if RankData.has(rankName, permission, userId) then
				return true, ""
			end
		end
		return false, permsRule[1]
	end

	if command == "globalGrant" then-- Offline-Spieler / Spieler auf anderen Servern ----------------------------------------------
		-- Diese Befehle werden bei Spielern, die nicht auf diesem Server sind, direkt im DataStore ausgefuehrt.
		local OFFLINE_COMMANDS = {
			coins = true, currency = true, egg = true, duck = true, pet = true, setEgg = true, setDecor = true,
			pass = true, unlock = true, title = true, equipTitle = true, removeDuck = true, reset = true, inspect = true,
		}
		-- Diese Befehle brauchen den Spieler live auf diesem Server
		local ONLINE_ONLY_COMMANDS = {
			restock = true, toggle = true, stat = true, normal = true, move = true, warnPlayer = true, passPreview = true,
		}

		-- Rueckgabe: Antwort, wenn der Befehl hier abgehandelt wurde, sonst nil (normaler Ablauf)
		local function routeOffline(actor: Player, command: string, args: any): any
			local target = args.target
			if type(target) ~= "number" or target == actor.UserId or Players:GetPlayerByUserId(target) then
				return nil
			end
			if ONLINE_ONLY_COMMANDS[command] then
				return reply(false, "Das geht nur, wenn der Spieler auf diesem Server ist.")
			end
			if not OFFLINE_COMMANDS[command] then
				return nil -- ban, kick, unban, perms... regeln das selbst
			end
			if target <= 0 or target % 1 ~= 0 then
				return reply(false, "Ungültige User-ID.")
			end
			if not RankData.has(rankCache[actor], "target.user", actor.UserId) then
				return reply(false, "Keine Berechtigung (target.user).")
			end
			-- Zuruecksetzen: nur Spieler mit niedrigerem Rang (Owner/Co-Owner/Ersteller sind geschuetzt)
			if command == "reset" and not canModerateId(actor, target) then
				return reply(false, "Du kannst nur Spieler mit niedrigerem Rang zurücksetzen.")
			end
			if command ~= "inspect" then
				print(("[Admin] %s (%d): %s (offline %d)"):format(actor.Name, actor.UserId, command, target))
			end
			local ok, response = pcall(OfflineAdmin.run, command, args, actor)
			if not ok then
				warn("[Admin] Offline-Befehl " .. command .. " fehlgeschlagen: " .. tostring(response))
				return reply(false, "Das hat gerade nicht geklappt.")
			end
			return response
		end
		if not RankData.has(rankName, "target.global", userId) then
			return false, "target.global"
		end
		local inner = type(args.args) == "table" and args.args or {}
		local innerArgs = table.clone(inner)
		innerArgs.target = nil
		if type(args.command) ~= "string" or not GLOBAL_GRANT_COMMANDS[args.command] then
			return false, "globalGrant"
		end
		return permitted(rankName, args.command, innerArgs, userId)
	end
	local rule = REQUIRED[command]
	if rule == nil then
		return false, command
	end
	if type(rule) == "function" then
		rule = rule(args)
	end
	if type(rule) == "string" then
		rule = {rule}
	end
	for _, permission in ipairs(rule) do
		if not RankData.has(rankName, permission, userId) then
			return false, permission
		end
	end
	if SERVER_TARGET_COMMANDS[command] and args.target == "all" and not RankData.has(rankName, "target.server", userId) then
		return false, "target.server"
	end
	if command:sub(1, 6) == "global" and not RankData.has(rankName, "target.global", userId) then
		return false, "target.global"
	end
	return true, ""
end

-- Offline-Spieler / Spieler auf anderen Servern ----------------------------------------------
-- Diese Befehle werden bei Spielern, die nicht auf diesem Server sind, direkt im DataStore ausgefuehrt.
local OFFLINE_COMMANDS = {
	coins = true, currency = true, egg = true, duck = true, pet = true, setEgg = true, setDecor = true,
	pass = true, unlock = true, title = true, equipTitle = true, removeDuck = true, reset = true, inspect = true,
}
-- Diese Befehle brauchen den Spieler live auf diesem Server
local ONLINE_ONLY_COMMANDS = {
	restock = true, toggle = true, stat = true, normal = true, move = true, warnPlayer = true, passPreview = true,
}

-- Rueckgabe: Antwort, wenn der Befehl hier abgehandelt wurde, sonst nil (normaler Ablauf)
local function routeOffline(actor: Player, command: string, args: any): any
	local target = args.target
	if type(target) ~= "number" or target == actor.UserId or Players:GetPlayerByUserId(target) then
		return nil
	end
	if ONLINE_ONLY_COMMANDS[command] then
		return reply(false, "Das geht nur, wenn der Spieler auf diesem Server ist.")
	end
	if not OFFLINE_COMMANDS[command] then
		return nil -- ban, kick, unban, perms... regeln das selbst
	end
	if target <= 0 or target % 1 ~= 0 then
		return reply(false, "Ungültige User-ID.")
	end
	if not RankData.has(rankCache[actor], "target.user", actor.UserId) then
		return reply(false, "Keine Berechtigung (target.user).")
	end
	-- Zuruecksetzen: nur Spieler mit niedrigerem Rang (Owner/Co-Owner/Ersteller sind geschuetzt)
	if command == "reset" and not canModerateId(actor, target) then
		return reply(false, "Du kannst nur Spieler mit niedrigerem Rang zurücksetzen.")
	end
	if command ~= "inspect" then
		print(("[Admin] %s (%d): %s (offline %d)"):format(actor.Name, actor.UserId, command, target))
	end
	local ok, response = pcall(OfflineAdmin.run, command, args, actor)
	if not ok then
		warn("[Admin] Offline-Befehl " .. command .. " fehlgeschlagen: " .. tostring(response))
		return reply(false, "Das hat gerade nicht geklappt.")
	end
	return response
end

-- Eingang -------------------------------------------------------------------------------------
local function onInvoke(player: Player, command: any, args: any): any
	-- Direkte Remote-Aufrufe sind ebenfalls ohne admin.panel gesperrt.
	if not RankData.has(rankCache[player], "admin.panel", player.UserId) then
		return reply(false, "Keine Berechtigung (admin.panel).")
	end
	if type(command) ~= "string" or (args ~= nil and type(args) ~= "table") then
		return reply(false)
	end
	local now = os.clock()
	local bucket = calls[player]
	if not bucket or now - bucket.window >= 1 then
		bucket = {count = 0, window = now}
		calls[player] = bucket
	end
	bucket.count += 1
	if bucket.count > MAX_CALLS_PER_SECOND then
		return reply(false, "Langsam! Zu viele Befehle auf einmal.")
	end
	local handler = commands[command]
	if not handler then
		return reply(false)
	end
	local allowed, missing = permitted(rankCache[player], command, args or {}, player.UserId)
	if not allowed then
		return reply(false, "Keine Berechtigung (" .. missing .. ").")
	end

	local routed = routeOffline(player, command, args or {})
	if routed ~= nil then
		return routed
	end

	-- Nur-Lese-Befehle (laufen alle 2 Sekunden) nicht ins Log schreiben
	if command ~= "info" and command ~= "inspect" then
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, (command=="warnPlayer" or command=="kick" or command=="ban") and {target=(args or {}).target} or args or {})
		print(("[Admin] %s (%d): %s %s"):format(player.Name, player.UserId, command, ok and encoded or "?"))
	end
	local ok, response = pcall(handler, player, args or {})
	if not ok then
		warn("[Admin] Befehl " .. command .. " fehlgeschlagen: " .. tostring(response))
		return reply(false, "Das hat gerade nicht geklappt.")
	end
	return response
end

-- Hat der Spieler einen Rang in RankData?
function AdminService.isAdmin(player: Player): boolean
	-- Nur Ränge mit Admin = true gelten als Teamler.
	return hasAdminRank(resolveRanks(player))
end

-- Gibt weiterhin den hoechsten Rang zurueck (Kompatibilitaet).
function AdminService.getRank(player: Player): string?
	local ranks = rankCache[player]

	if type(ranks) ~= "table" then
		return nil
	end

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

-- Neue Funktion: Gibt alle Raenge zurueck.
function AdminService.getRanks(player: Player): {string}
	local ranks = rankCache[player]

	if type(ranks) ~= "table" then
		return {}
	end

	return table.clone(ranks)
end

function AdminService.hasPermission(player: Player, permission: string): boolean
	return RankData.has(rankCache[player], permission, player.UserId)
end

-- Raenge eines Spielers (neu) laden. Wird beim Join und bei jeder Perms-Aenderung aufgerufen.
local function loadPlayerRanks(player: Player)
	if player.Parent ~= Players then
		return
	end
	local rankNames = resolveRanks(player)

	local sorted = table.clone(rankNames)
	table.sort(sorted)
	local signature = table.concat(sorted, ",")
	local changed = rankSignature[player] ~= signature
	rankSignature[player] = signature

	rankCache[player] = #rankNames > 0 and rankNames or false

	-- Teamler-Status und Admin-Panel-Zugriff sind zwei getrennte Dinge.
	local isTeamler = hasAdminRank(rankNames)
	local canSeeAdminPanel = RankData.has(rankCache[player], "admin.panel", player.UserId)

	adminCache[player] = isTeamler
	-- BreedAdmin bleibt als Teamler-Marker kompatibel; das Panel hat ein eigenes Attribut.
	player:SetAttribute("BreedAdmin", isTeamler and true or nil)
	player:SetAttribute("BreedTeamler", isTeamler and true or nil)
	player:SetAttribute("BreedAdminPanel", canSeeAdminPanel and true or nil)

	-- Titel nur neu abgleichen, wenn sich die Raenge wirklich geaendert haben
	if changed then
		local ok, err = pcall(function()
			syncRankTitles(player, rankNames)
		end)
		if not ok then
			warn("[Admin] Rang-Titel fehlgeschlagen für " .. player.Name .. ": " .. tostring(err))
		end
	end
end

function AdminService.init()
	-- Raenge/Permissions aus dem DataStore laden (mehrfaches Starten ist harmlos)
	PermsService.start()

	GlobalAdmin.init()
	GlobalAdmin.setHandler(AdminService.applyGlobal)
	local remote = Root.Remotes:FindFirstChild("Admin")
	if not remote then
		remote = Instance.new("RemoteFunction")
		remote.Name = "Admin"
		remote.Parent = Root.Remotes
	end
	remote.OnServerInvoke = onInvoke

	local function onPlayer(player: Player)
		task.spawn(loadPlayerRanks, player)

		player.CharacterAdded:Connect(function(character: Model)
			if flags[player] then
				character:WaitForChild("Humanoid", 5)
				character:WaitForChild("HumanoidRootPart", 5)
				task.wait(0.1)
				applyFlags(player)
			end
		end)
	end
	-- Neue Spieler erkennen
	Players.PlayerAdded:Connect(onPlayer)

	-- Spieler beruecksichtigen, die bereits im Spiel sind
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayer(player)
	end

	-- Aenderungen an Raengen/Permissions (auch von anderen Servern) live uebernehmen
	PermsService.Changed:Connect(function()
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(loadPlayerRanks, player)
		end
	end)

	-- Spieler-Daten beim Verlassen aufraeumen
	Players.PlayerRemoving:Connect(function(player: Player)
		adminCache[player] = nil
		rankCache[player] = nil
		rankSignature[player] = nil
		flags[player] = nil
		calls[player] = nil
	end)
end


function AdminService.announce(actor: Player | string, args: any)
	return commands.announce(actor, args)
end

-- Neustart-Timer ------------------------------------------------------------------------------
-- Legt Endzeit/Text/Absender als Attribute an Root ab. Die Clients zeigen daraus einen
-- Banner mit Countdown; auch Spieler, die spaeter joinen, sehen den laufenden Timer.
-- Optional: fromKey/textKey = Uebersetzungs-Keys, die der Client selbst aufloest.
local timerToken = 0

local function clearTimerAttributes()
	for _, name in ipairs({"RestartTimerEnd", "RestartTimerText", "RestartTimerFrom", "RestartTimerTextKey", "RestartTimerFromKey"}) do
		Root:SetAttribute(name, nil)
	end
end

-- endsAt = Unix-Zeit in Sekunden (wie workspace:GetServerTimeNow())
function AdminService.timerAnnounce(from: string, args: any)
	local text = type(args) == "table" and args.text
	local endsAt = type(args) == "table" and args.endsAt
	local textKey = type(args) == "table" and args.textKey
	local fromKey = type(args) == "table" and args.fromKey
	if type(from) ~= "string" or type(text) ~= "string" or not isNumber(endsAt) then
		return reply(false, "Ungültige Timer-Daten.")
	end

	-- Text auf 200 Zeichen kuerzen (UTF-8-sicher)
	if (utf8.len(text) or 201) > 200 then
		text = text:sub(1, (utf8.offset(text, 201) or 201) - 1)
	end

	timerToken += 1
	local token = timerToken

	Root:SetAttribute("RestartTimerFrom", from)
	Root:SetAttribute("RestartTimerText", text)
	-- Keys immer setzen (auch nil), damit keine alten Keys vom vorigen Timer stehen bleiben
	Root:SetAttribute("RestartTimerFromKey", type(fromKey) == "string" and fromKey or nil)
	Root:SetAttribute("RestartTimerTextKey", type(textKey) == "string" and textKey or nil)
	Root:SetAttribute("RestartTimerEnd", endsAt) -- zuletzt setzen

	-- Falls der Server nach Ablauf doch weiterlaeuft, den Banner nach 5 Minuten wegraeumen
	task.delay(math.max(0, endsAt - workspace:GetServerTimeNow()) + 300, function()
		if timerToken == token then
			clearTimerAttributes()
		end
	end)

	return reply(true, "Restart-Timer gestartet.")
end

function AdminService.timerClear()
	timerToken += 1
	clearTimerAttributes()
end



return AdminService