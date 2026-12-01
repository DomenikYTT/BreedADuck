-- Pet-System auf dem Server: Pet Eggs kaufen und knacken, Pets vergeben, ausruesten,
-- favorisieren und freilassen. Pets sind ein eigenes Sammelsystem neben den Enten.
--
-- Knacken (Goldbarren): OpenPetEgg legt ein Ticket an und zieht das Pet schon vorher (nur der
-- Server kennt es). Jeder CrackHit zaehlt einen Treffer (mit Mindestabstand). Erst beim letzten
-- noetigen Treffer wird das Ei verbraucht und das Pet vergeben. Bricht der Spieler ab oder geht,
-- bleibt das Ei im Inventar - so gibt es weder doppelte Pets noch verlorene Eier.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Root = ReplicatedStorage.BreedADuck
local Shared = Root.Shared
local PetData = require(Shared.PetData)
local PetEggData = require(Shared.PetEggData)
local Rarities = require(Shared.Rarities)
local EventData = require(Shared.EventData)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)
local MonetizationService = require(script.Parent.MonetizationService)

local PetService = {}

local isId, isNumber, result = Actions.isId, Actions.isNumber, Actions.result

local CRACK_MIN_INTERVAL = 0.07 -- Sekunden zwischen zwei gezaehlten Treffern
local CRACK_TIMEOUT = 120
local BROADCAST_RARITY = 5 -- ab Legendary erfaehrt es der ganze Server
local MAX_BUY = 10

-- Egg-Stock haengt sich hier ein (StockService): pruefen und Kauf verbuchen
PetService.stockCheck = nil :: ((any, string, number) -> (boolean, string?))?
PetService.stockCommit = nil :: ((any, string, number) -> ())?

local function currencyName(currency: string): string
	return ({gold = "Gold", candy = "Candy", ducklings = "Ducklings", coins = "Coins"} :: any)[currency] or currency
end

local function equippedCount(data: any, petId: string): number
	local count = 0
	for _, id in ipairs(data.petEquip) do
		if id == petId then
			count += 1
		end
	end
	return count
end

-- Name-Attribut fuer die folgenden Pets (alle Clients bauen daraus die Modelle)
local function syncAttribute(session: any)
	local list = {}
	for index, petId in ipairs(session.data.petEquip) do
		if index > Formulas.petSlots(session.data) then
			break
		end
		table.insert(list, petId)
	end
	session.player:SetAttribute("Pets", table.concat(list, ","))
end

-- Ungueltige oder zu viele Ausruestungen entfernen (z. B. nach Freilassen oder Pass-Verlust)
local function cleanEquip(session: any)
	local data = session.data
	local kept = {}
	local used = {}
	local slots = Formulas.petSlots(data)
	for _, petId in ipairs(data.petEquip) do
		if PetData.get(petId) and #kept < slots then
			used[petId] = (used[petId] or 0) + 1
			if used[petId] <= (data.pets[petId] or 0) then
				table.insert(kept, petId)
			end
		end
	end
	local changed = #kept ~= #data.petEquip
	data.petEquip = kept
	if changed then
		Session.touch(session, "petEquip")
	end
	syncAttribute(session)
end

-- Freie Plaetze mit den besten noch nicht ausgeruesteten Pets fuellen (nach einem Platz-Kauf)
local function fillSlots(session: any)
	local data = session.data
	local slots = Formulas.petSlots(data)
	if #data.petEquip >= slots then
		return
	end
	local pool = {}
	for petId, count in pairs(data.pets) do
		local pet = PetData.get(petId)
		if pet then
			for _ = 1, count - equippedCount(data, petId) do
				table.insert(pool, pet)
			end
		end
	end
	table.sort(pool, function(a: any, b: any): boolean
		return PetData.score(a) > PetData.score(b)
	end)
	for _, pet in ipairs(pool) do
		if #data.petEquip >= slots then
			break
		end
		table.insert(data.petEquip, pet.id)
	end
	Session.touch(session, "petEquip")
	syncAttribute(session)
end

-- Ein Platz wurde gerade freigeschaltet (Gold-Kauf oder Gamepass-Kauf im Spiel)
local function slotUnlocked(session: any, index: number)
	fillSlots(session)
	Session.fx(session, "petSlot", {index = index, slots = Formulas.petSlots(session.data)})
	GameService.emit("petSlotUnlocked", session, index)
end

-- Platz 2 fuer Gold (Platz 3 und 4 gibt es nur als Gamepass)
local function buySlot(session: any): any
	local data = session.data
	if data.petSlotGold == true then
		return result(false, "Diesen Pet-Platz hast du schon.")
	end
	local ok, message = CurrencyService.spend(session, "gold", PetData.SLOT_GOLD_COST)
	if not ok then
		return result(false, message or ("Dafür brauchst du " .. Format.short(PetData.SLOT_GOLD_COST) .. " Gold."))
	end
	data.petSlotGold = true
	Session.touch(session, "petSlotGold")
	slotUnlocked(session, 2)
	return result(true)
end

-- Vergeben ---------------------------------------------------------------------------------
function PetService.grant(session: any, petId: string, source: string?): boolean
	local data = session.data
	local pet = PetData.get(petId)
	if not pet then
		return false
	end
	data.pets[petId] = (data.pets[petId] or 0) + 1
	local entry = data.petIndex[petId]
	local isNew = entry == nil
	data.petIndex[petId] = {n = (entry and entry.n or 0) + 1, t = entry and entry.t or os.time()}
	data.stats.petsHatched = (data.stats.petsHatched or 0) + 1
	-- Freier Platz: neues Pet gleich ausruesten
	if #data.petEquip < Formulas.petSlots(data) then
		table.insert(data.petEquip, petId)
		Session.touch(session, "petEquip")
		syncAttribute(session)
	end
	Session.touch(session, "pets", "petIndex", "stats")
	session.checkProgress = true
	-- Seltene Funde verkuenden (Admin-Geschenke nicht, sonst spammt der Server-Chat)
	if source ~= "admin" and Rarities.index(pet.rarity) >= BROADCAST_RARITY then
		Session.broadcast(session.player.DisplayName .. " hat " .. pet.name .. " (" .. pet.rarity .. ") gefunden!", "rare")
		Root.Remotes.Fx:FireAllClients("globalPet", {player = session.player.DisplayName, userId = session.player.UserId, pet = petId, rarity = pet.rarity})
	end
	GameService.emit("petGranted", session, petId, isNew, source)
	return isNew
end

function PetService.giveEggs(session: any, eggId: string, amount: number): boolean
	if not PetEggData.get(eggId) then
		return false
	end
	local data = session.data
	data.petEggs[eggId] = (data.petEggs[eggId] or 0) + math.max(1, math.floor(amount))
	Session.touch(session, "petEggs")
	return true
end

-- Kaufen -----------------------------------------------------------------------------------
function PetService.buyEgg(session: any, eggId: string, amount: number): (boolean, string?)
	local data = session.data
	local egg = PetEggData.get(eggId)
	if not egg then
		return false, "Dieses Ei gibt es nicht."
	end
	amount = math.clamp(math.floor(amount or 1), 1, egg.paidRandom and 1 or MAX_BUY)
	local reason = PetEggData.lockReason(egg, EventData.active(), Formulas.isVip(data), MonetizationService.paidRandomAllowed(session))
	if reason then
		if egg.eventOnly then
			local event = EventData.get(egg.eventOnly)
			return false, "Dieses Ei gibt es nur während des Events „" .. (event and event.name or egg.eventOnly) .. "“."
		end
		return false, require(Shared.DisplayText).t(reason)
	end
	if PetService.stockCheck then
		local ok, message = PetService.stockCheck(session, eggId, amount)
		if not ok then
			return false, message
		end
	end
	local ok, message = CurrencyService.spend(session, egg.currency, egg.cost * amount)
	if not ok then
		return false, message or ("Dafür fehlen dir " .. currencyName(egg.currency) .. ".")
	end
	data.petEggs[eggId] = (data.petEggs[eggId] or 0) + amount
	Session.touch(session, "petEggs")
	if PetService.stockCommit then
		PetService.stockCommit(session, eggId, amount)
	end
	Session.fx(session, "petEggBought", {egg = eggId, amount = amount})
	GameService.emit("petEggsBought", session, eggId, amount)
	return true
end

-- Knacken ----------------------------------------------------------------------------------
local function openEgg(session: any, eggId: any): any
	if not isId(eggId) then
		return result(false)
	end
	local data = session.data
	local egg = PetEggData.get(eggId)
	if not egg then
		return result(false, "Dieses Ei gibt es nicht.")
	end
	local crack = session.crack
	if crack and os.clock() - crack.started < CRACK_TIMEOUT then
		return result(false, "Du knackst gerade schon ein Ei.")
	end
	if (data.petEggs[eggId] or 0) < 1 then
		return result(false, "Du hast dieses Pet-Ei nicht im Inventar.")
	end
	if Formulas.petTotal(data) >= Formulas.maxPets(data) then
		return result(false, "Dein Pet-Inventar ist voll (" .. Formulas.maxPets(data) .. "). Lass zuerst ein Pet frei.")
	end
	local ticket = HttpService:GenerateGUID(false)
	session.crack = {
		id = ticket, egg = eggId, pet = PetEggData.roll(egg, session.rng),
		hits = 0, need = egg.crackHits, started = os.clock(), last = 0,
	}
	return {ok = true, ticket = ticket, need = egg.crackHits, egg = eggId}
end

local function crackHit(session: any, ticket: any): any
	local crack = session.crack
	if type(ticket) ~= "string" or not crack or crack.id ~= ticket then
		return result(false)
	end
	local now = os.clock()
	if now - crack.started > CRACK_TIMEOUT then
		session.crack = nil
		return result(false, "Das hat zu lange gedauert. Versuch es noch einmal.")
	end
	if now - crack.last < CRACK_MIN_INTERVAL then
		-- zu schnell: zaehlt nicht, ist aber kein Fehler
		return {ok = true, hits = crack.hits, need = crack.need, ignored = true}
	end
	crack.last = now
	crack.hits += 1
	if crack.hits < crack.need then
		return {ok = true, hits = crack.hits, need = crack.need}
	end
	-- Letzter Treffer: Ei verbrauchen, Pet vergeben
	session.crack = nil
	local data = session.data
	if (data.petEggs[crack.egg] or 0) < 1 then
		return result(false, "Das Ei ist nicht mehr da.")
	end
	data.petEggs[crack.egg] -= 1
	if data.petEggs[crack.egg] <= 0 then
		data.petEggs[crack.egg] = nil
	end
	data.stats.petEggsOpened = (data.stats.petEggsOpened or 0) + 1
	Session.touch(session, "petEggs", "stats")
	local isNew = PetService.grant(session, crack.pet, "egg")
	return {ok = true, done = true, hits = crack.hits, need = crack.need, pet = crack.pet, egg = crack.egg, isNew = isNew,
		equipped = equippedCount(data, crack.pet) > 0}
end

-- Ausruesten, Favoriten, Freilassen -----------------------------------------------------------
local function equip(session: any, petId: any): any
	local data = session.data
	if not isId(petId) or not PetData.get(petId) then
		return result(false)
	end
	if (data.pets[petId] or 0) <= equippedCount(data, petId) then
		return result(false, "Davon hast du keins mehr übrig.")
	end
	local slots = Formulas.petSlots(data)
	if #data.petEquip >= slots then
		local more = slots < PetData.MAX_SLOTS and " oder schalte im Fenster „Pet-Plätze“ mehr frei" or ""
		return result(false, (slots == 1 and "Dein Pet-Platz ist belegt" or ("Alle " .. slots .. " Plätze sind belegt")) .. ". Leg zuerst ein Pet ab" .. more .. ".")
	end
	table.insert(data.petEquip, petId)
	Session.touch(session, "petEquip")
	syncAttribute(session)
	return result(true)
end

local function unequip(session: any, petId: any): any
	local data = session.data
	if not isId(petId) then
		return result(false)
	end
	for index = #data.petEquip, 1, -1 do
		if data.petEquip[index] == petId then
			table.remove(data.petEquip, index)
			Session.touch(session, "petEquip")
			syncAttribute(session)
			return result(true)
		end
	end
	return result(false)
end

local function equipBest(session: any): any
	local data = session.data
	local pool = {}
	for petId, count in pairs(data.pets) do
		local pet = PetData.get(petId)
		if pet then
			for _ = 1, count do
				table.insert(pool, pet)
			end
		end
	end
	table.sort(pool, function(a: any, b: any): boolean
		return PetData.score(a) > PetData.score(b)
	end)
	local slots = Formulas.petSlots(data)
	local list = {}
	for index = 1, math.min(slots, #pool) do
		table.insert(list, pool[index].id)
	end
	data.petEquip = list
	Session.touch(session, "petEquip")
	syncAttribute(session)
	return result(true, #list > 0 and "Deine besten Pets sind ausgerüstet!" or "Du hast noch keine Pets.")
end

local function unequipAll(session: any): any
	session.data.petEquip = {}
	Session.touch(session, "petEquip")
	syncAttribute(session)
	return result(true)
end

local function setFavorite(session: any, petId: any, favorite: any): any
	local data = session.data
	if not isId(petId) or not PetData.get(petId) or (data.pets[petId] or 0) <= 0 then
		return result(false)
	end
	data.petFav[petId] = favorite == true or nil
	Session.touch(session, "petFav")
	return result(true)
end

local function release(session: any, petId: any, amount: any): any
	local data = session.data
	local pet = isId(petId) and PetData.get(petId) or nil
	if not pet then
		return result(false)
	end
	local count = data.pets[petId] or 0
	local n = isNumber(amount) and math.clamp(math.floor(amount), 1, 99) or 1
	if data.petFav[petId] then
		return result(false, pet.name .. " ist ein Favorit. Entferne zuerst den Stern.")
	end
	if count < n then
		return result(false, "So viele " .. pet.name .. " hast du nicht.")
	end
	data.pets[petId] = count - n > 0 and count - n or nil
	local gold = (PetData.RELEASE_GOLD :: any)[pet.rarity] * n
	CurrencyService.add(session, "gold", gold, "release")
	Session.touch(session, "pets")
	cleanEquip(session)
	return result(true, n .. "x " .. pet.name .. " freigelassen: +" .. Format.short(gold) .. " Gold")
end

-- Admin ------------------------------------------------------------------------------------
function PetService.adminSetPet(session: any, petId: string, amount: number)
	local data = session.data
	data.pets[petId] = amount > 0 and amount or nil
	if amount > 0 and not data.petIndex[petId] then
		data.petIndex[petId] = {n = amount, t = os.time()}
		Session.touch(session, "petIndex")
	end
	Session.touch(session, "pets")
	cleanEquip(session)
end

function PetService.adminSetEgg(session: any, eggId: string, amount: number)
	session.data.petEggs[eggId] = amount > 0 and amount or nil
	Session.touch(session, "petEggs")
end

function PetService.init()
	-- Belohnungen (Glueckrad, Quests, Login, VIP) und Kaeufe aus anderen Diensten
	GameService.buyPetEgg = PetService.buyEgg
	CurrencyService.grantPet = function(session: any, petId: string)
		PetService.grant(session, petId, "reward")
	end

	Actions.register("BuyPetEgg", function(session: any, eggId: any, amount: any)
		if not isId(eggId) or (amount ~= nil and not isNumber(amount)) then
			return result(false)
		end
		return result(PetService.buyEgg(session, eggId, amount or 1))
	end)
	Actions.register("OpenPetEgg", openEgg)
	Actions.register("CrackHit", crackHit)
	Actions.register("CancelCrack", function(session: any, ticket: any)
		if session.crack and session.crack.id == ticket then
			session.crack = nil
		end
		return result(true)
	end)
	Actions.register("EquipPet", equip)
	Actions.register("UnequipPet", unequip)
	Actions.register("EquipBestPets", equipBest)
	Actions.register("UnequipAllPets", unequipAll)
	Actions.register("SetPetFavorite", setFavorite)
	Actions.register("ReleasePet", release)
	Actions.register("BuyPetSlot", buySlot)

	GameService.on("sessionStart", function(session: any)
		cleanEquip(session)
	end)
	-- Pet-Platz-Gamepasses: gekauft -> Platz fuellen und feiern, verloren -> ueberzaehlige ablegen
	MonetizationService.onPassChanged(function(session: any, key: string, owned: boolean, fromPurchase: boolean)
		if key ~= "petslot3" and key ~= "petslot4" then
			return
		end
		if not owned then
			cleanEquip(session)
		elseif fromPurchase then
			slotUnlocked(session, key == "petslot3" and 3 or 4)
		else
			fillSlots(session)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local session = Session.get(player)
		if session then
			session.crack = nil
		end
	end)
end

return PetService
