-- Haupt-Shop auf dem Server: Pet Eggs, Boosts, limitierte Deko, Event-Shop, Ducklings-Inhalte
-- und die Gamepass-Funktionen QuickSell (Sammelverkauf, Auto-Verkauf) und Lucky Breeding.
-- Jeder Kauf prueft Artikel, Bedingung (VIP, Event, Richtlinie), Preis und Guthaben hier.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local Rarities = require(Shared.Rarities)
local DuckData = require(Shared.DuckData)
local EggData = require(Shared.EggData)
local DecorData = require(Shared.DecorData)
local ShopData = require(Shared.ShopData)
local EventData = require(Shared.EventData)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)
local MonetizationService = require(script.Parent.MonetizationService)

local ShopService = {}

local isId, isNumber, result = Actions.isId, Actions.isNumber, Actions.result

local MAX_QUICKSELL = 60
local AUTO_SELL_RARITIES = {Common = true, Uncommon = true, Rare = true}
local LUCKY_CHANCE = 0.35 -- Lucky Breeding: Chance auf einen zweiten Wurf

local function currencyName(currency: string): string
	local info = (ShopData.Currencies :: any)[currency]
	return info and info.name or currency
end

-- Pet Eggs ------------------------------------------------------------------------------
local function buySpecialEgg(session: any, egg: any, amount: number): (boolean, string?)
	-- Pet Eggs: eigenes System (PetService) mit Pets statt Enten
	if egg and egg.pet and GameService.buyPetEgg then
		return GameService.buyPetEgg(session, egg.id, amount)
	end
	local data = session.data
	if egg.rewardOnly or egg.currency == "reward" then
		return false, egg.name .. " gibt es nur als Belohnung."
	end
	if egg.vipOnly and not Formulas.isVip(data) then
		return false, egg.name .. " ist nur für VIPs."
	end
	if egg.eventOnly and EventData.active() ~= egg.eventOnly then
		return false, egg.name .. " gibt es nur während des " .. (EventData.get(egg.eventOnly) or {name = "Events"}).name .. "."
	end
	if egg.paidRandom and not MonetizationService.paidRandomAllowed(session) then
		return false, "Dieses Ei ist in deiner Region leider nicht verfügbar."
	end
	if data.plotLevel < (egg.unlockLevel or 1) then
		return false, "Dafür brauchst du Grundstück-Stufe " .. egg.unlockLevel .. "."
	end
	local ok, message = CurrencyService.spend(session, egg.currency, egg.cost * amount)
	if not ok then
		return false, message
	end
	data.hatchEggs[egg.id] = (data.hatchEggs[egg.id] or 0) + amount
	Session.touch(session, "hatchEggs")
	Session.fx(session, "bought", {egg = egg.id, amount = amount})
	GameService.emit("eggsBought", session, egg.id, amount)
	return true
end

-- Shop-Artikel ---------------------------------------------------------------------------
local function giveDecor(session: any, id: string)
	local data = session.data
	data.decorOwned[id] = (data.decorOwned[id] or 0) + 1
	Session.touch(session, "decorOwned")
end

local buyers = {}

-- Boosts (Ducklings, Candy-Boost mit Candy)
function buyers.boost(session: any, id: string): (boolean, string?)
	local def = ShopData.boost(id)
	if not def then
		return false, "Diesen Boost gibt es nicht."
	end
	if Formulas.boostLeft(session.data, id, os.time()) + def.duration > ShopData.BOOST_MAX then
		return false, "Dieser Boost läuft schon lange genug (höchstens 2 Stunden)."
	end
	local ok, message = CurrencyService.spend(session, def.currency, def.price)
	if not ok then
		return false, message
	end
	CurrencyService.addBoost(session, id)
	return true, def.name .. " ist aktiv!"
end

-- Limitierte Deko der aktuellen Woche (Ducklings, einmal pro Woche)
function buyers.limited(session: any, id: string): (boolean, string?)
	local data = session.data
	local week = ShopData.week(os.time())
	if not table.find(ShopData.limitedFor(week), id) then
		return false, "Dieser Artikel ist diese Woche nicht im Angebot."
	end
	local def = DecorData.get(id)
	if not def or not def.limited then
		return false, "Diesen Artikel gibt es nicht."
	end
	if data.limited.week ~= week then
		data.limited = {week = week, bought = {}}
	end
	if data.limited.bought[id] then
		return false, "Limitiert: Diesen Artikel hast du diese Woche schon gekauft."
	end
	local ok, message = CurrencyService.spend(session, def.currency, def.price)
	if not ok then
		return false, message
	end
	data.limited.bought[id] = true
	Session.touch(session, "limited")
	giveDecor(session, id)
	return true, def.name .. " liegt in deinem Deko-Inventar (Hof > Deko)."
end

-- Event-Shop (Candy)
function buyers.event(session: any, id: string): (boolean, string?)
	if not ShopData.inEventShop(id) then
		return false, "Diesen Artikel gibt es nicht im Event-Shop."
	end
	local egg = EggData.hatch(id)
	if egg and egg.currency then
		return buySpecialEgg(session, egg, 1)
	end
	if ShopData.boost(id) then
		return buyers.boost(session, id)
	end
	local def = DecorData.get(id)
	if not def or def.currency ~= "candy" then
		return false, "Diesen Artikel gibt es nicht."
	end
	local ok, message = CurrencyService.spend(session, "candy", def.price)
	if not ok then
		return false, message
	end
	giveDecor(session, id)
	return true, def.name .. " liegt in deinem Deko-Inventar (Hof > Deko)."
end

-- Ducklings-Inhalte: Premium Egg (ueber buySpecialEgg) und exklusive Enten
function buyers.premium(session: any, id: string): (boolean, string?)
	local item = ShopData.premium(id)
	if not item then
		return false, "Diesen Artikel gibt es nicht."
	end
	if item.kind == "egg" then
		return buySpecialEgg(session, EggData.hatch(id), 1)
	end
	if item.kind == "duck" and DuckData.get(id) then
		local ok, message = CurrencyService.spend(session, item.currency, item.price)
		if not ok then
			return false, message
		end
		CurrencyService.grant(session, {duck = id}, "shop")
		return true, DuckData.get(id).name .. " gehört jetzt dir!"
	end
	return false
end

-- QuickSell ---------------------------------------------------------------------------------
local function quickSell(session: any, uids: any): (boolean, string?)
	if not MonetizationService.owns(session, "quicksell") then
		return false, "Dafür brauchst du den QuickSell-Gamepass."
	end
	if type(uids) ~= "table" or #uids == 0 or #uids > MAX_QUICKSELL then
		return false, "Wähle zuerst Enten aus."
	end
	local seen = {}
	local sold, coins = 0, 0
	local lastMessage: string? = nil
	for _, uid in ipairs(uids) do
		if isId(uid) and not seen[uid] then
			seen[uid] = true
			local ok, message, value = GameService.sellDuck(session, uid, true)
			if ok then
				sold += 1
				coins += value or 0
			else
				lastMessage = message
			end
		end
	end
	if sold == 0 then
		return false, lastMessage or "Diese Enten kannst du nicht verkaufen."
	end
	Session.fx(session, "sold", {coins = coins, count = sold, duck = true})
	return true, sold .. (sold == 1 and " Ente" or " Enten") .. " für " .. Format.short(coins) .. " Coins verkauft." .. (lastMessage and (" " .. lastMessage) or "")
end

function ShopService.init()
	GameService.buySpecialEgg = buySpecialEgg

	Actions.register("BuyShopItem", function(session: any, category: any, id: any)
		if type(category) ~= "string" or not buyers[category] or not isId(id) then
			return result(false)
		end
		local ok, message = buyers[category](session, id)
		if ok then
			Session.fx(session, "shopBought", {category = category, id = id})
		end
		return result(ok, message)
	end)

	Actions.register("PlaceOwnedDecor", function(session: any, id: any, x: any, z: any, rotation: any)
		if not isId(id) or not isNumber(x) or not isNumber(z) or not isNumber(rotation) then
			return result(false)
		end
		return result(GameService.placeOwnedDecor(session, id, x, z, rotation))
	end)

	Actions.register("QuickSell", function(session: any, uids: any)
		return result(quickSell(session, uids))
	end)

	Actions.register("SetAutoSell", function(session: any, rarity: any, enabled: any)
		if type(rarity) ~= "string" or not AUTO_SELL_RARITIES[rarity] or type(enabled) ~= "boolean" then
			return result(false)
		end
		if not MonetizationService.owns(session, "quicksell") then
			return result(false, "Auto-Verkauf gehört zum QuickSell-Gamepass.")
		end
		session.data.autoSell[rarity] = enabled or nil
		Session.touch(session, "autoSell")
		return result(true)
	end)

	-- Auto-Verkauf frisch geschluepfter Enten (nur bekannte, keine Shinys, nie die letzte Ente)
	GameService.on("hatched", function(session: any, uid: string, duck: any, def: any, _egg: any, isNew: boolean)
		local data = session.data
		if isNew or duck.s or not data.autoSell[def.rarity] or not MonetizationService.owns(session, "quicksell") then
			return
		end
		if def.exclusive then
			return
		end
		local ok, _, value = GameService.sellDuck(session, uid, true)
		if ok then
			Session.fx(session, "autoSold", {duck = duck.id, coins = value})
		end
	end)

	-- Lucky Breeding und Gluecks-Boost: zweiter Wurf, die seltenere Ente gewinnt
	GameService.on("rollDuck", function(duckId: string, session: any, egg: any): string?
		local data = session.data
		local rolls = 0
		if Formulas.hasPass(data, "lucky") and session.rng:NextNumber() < LUCKY_CHANCE then
			rolls += 1
		end
		if Formulas.boostActive(data, "luck") then
			rolls += 1
		end
		-- Pets mit Glueck-Bonus: Chance auf einen weiteren Wurf
		if session.rng:NextNumber() < Formulas.petBonus(data, "luck") then
			rolls += 1
		end
		local best = duckId
		for _ = 1, rolls do
			local other = EggData.roll(egg, session.rng)
			if Rarities.index(DuckData.get(other).rarity) > Rarities.index(DuckData.get(best).rarity) then
				best = other
			end
		end
		return best
	end)
end

return ShopService
