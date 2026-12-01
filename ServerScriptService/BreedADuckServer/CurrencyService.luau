-- Waehrungen Gold, Ducklings und Candy sowie das Vergeben von Belohnungen.
-- Nur der Server veraendert Waehrungen. Alle Betraege werden hier auf ganze Zahlen
-- gerundet und geprueft, damit kein Client-Wert ungeprueft durchrutscht.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local Rarities = require(Shared.Rarities)
local EggData = require(Shared.EggData)
local DuckData = require(Shared.DuckData)
local DecorData = require(Shared.DecorData)
local ShopData = require(Shared.ShopData)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Rewards = require(Shared.Rewards)
local PetEggData = require(Shared.PetEggData)
local PetData = require(Shared.PetData)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)

local CurrencyService = {}

local CURRENCIES = {gold = true, ducklings = true, candy = true}
local MAX_VALUE = 1e15

-- Fuer Quests und Statistiken: wer auf verdientes Gold hoert
local goldListeners: {(any, number) -> ()} = {}
function CurrencyService.onGoldEarned(callback: (any, number) -> ())
	table.insert(goldListeners, callback)
end

-- Titel-Aenderungen (Namensschild) meldet der VipService an
CurrencyService.onTitle = nil :: ((any) -> ())?
-- Pets aus Belohnungen vergibt der PetService
CurrencyService.grantPet = nil :: ((any, string) -> ())?

function CurrencyService.balance(session: any, currency: string): number
	if currency == "coins" then
		return session.data.coins
	end
	return session.data[currency] or 0
end

-- Gutschrift ohne Multiplikator. source = "earn" zaehlt als verdientes Gold (Quests).
function CurrencyService.add(session: any, currency: string, amount: number, source: string?): number
	if currency == "coins" then
		return GameService.addCoins(session, amount)
	end
	if not CURRENCIES[currency] or type(amount) ~= "number" or amount ~= amount then
		return 0
	end
	local value = math.floor(amount)
	if value <= 0 then
		return 0
	end
	local data = session.data
	data[currency] = math.min(MAX_VALUE, (data[currency] or 0) + value)
	local stats = data.stats
	if currency == "gold" then
		stats.goldEarned = (stats.goldEarned or 0) + value
		if source == "earn" then
			for _, callback in ipairs(goldListeners) do
				task.spawn(callback, session, value)
			end
		end
	elseif currency == "candy" and source == "pickup" then
		stats.candyCollected = (stats.candyCollected or 0) + value
	end
	Session.touch(session, currency, "stats")
	return value
end

-- Verdientes Gold (Eier, Verkaeufe, Spielzeit): mit Gamepass-, VIP- und Boost-Faktor.
-- Bruchteile werden pro Sitzung gesammelt, damit auch kleine Betraege zaehlen.
function CurrencyService.earnGold(session: any, raw: number): number
	if type(raw) ~= "number" or raw ~= raw or raw <= 0 then
		return 0
	end
	local total = raw * Formulas.goldMultiplier(session.data) + (session.goldCarry or 0)
	local whole = math.floor(total)
	session.goldCarry = total - whole
	if whole > 0 then
		return CurrencyService.add(session, "gold", whole, "earn")
	end
	return 0
end

-- Abbuchen. Rueckgabe: ok, Meldung fuer den Spieler
function CurrencyService.spend(session: any, currency: string, amount: number): (boolean, string?)
	local price = math.floor(amount)
	if price < 0 or price ~= price then
		return false, "Ungültiger Preis."
	end
	if price == 0 then
		return true
	end
	local info = (ShopData.Currencies :: any)[currency]
	if currency == "coins" then
		if GameService.spendCoins(session, price) then
			return true
		end
		return false, "Dafür fehlen dir noch " .. Format.short(price - session.data.coins) .. " Coins."
	end
	if not CURRENCIES[currency] then
		return false, "Unbekannte Währung."
	end
	local data = session.data
	local have = data[currency] or 0
	if have < price then
		return false, "Dafür fehlen dir noch " .. Format.commas(price - have) .. " " .. (info and info.name or currency) .. "."
	end
	data[currency] = have - price
	Session.touch(session, currency)
	return true
end

-- Boost starten oder verlaengern (hoechstens bis BOOST_MAX)
function CurrencyService.addBoost(session: any, id: string, duration: number?): boolean
	local def = ShopData.boost(id)
	if not def then
		return false
	end
	local data = session.data
	local now = os.time()
	local current = math.max(now, data.boosts[id] or 0)
	data.boosts[id] = math.min(current + (duration or def.duration), now + ShopData.BOOST_MAX)
	Session.touch(session, "boosts")
	return true
end

-- Vergibt eine Belohnung im Format von Shared.Rewards.
-- quiet = true: keine Belohnungs-Anzeige (z. B. Gluecksrad, das selbst animiert)
function CurrencyService.grant(session: any, reward: any, source: string?, quiet: boolean?): boolean
	if type(reward) ~= "table" then
		return false
	end
	local data = session.data
	if reward.coins then
		GameService.addCoins(session, reward.coins)
	end
	for currency in pairs(CURRENCIES) do
		if reward[currency] then
			CurrencyService.add(session, currency, reward[currency], source)
		end
	end
	if reward.egg then
		local amount = math.clamp(math.floor(reward.amount or 1), 1, 50)
		if PetEggData.get(reward.egg) then
			-- Pet Eggs liegen im Pet-Inventar (werden geknackt, nicht ausgebruetet)
			data.petEggs[reward.egg] = (data.petEggs[reward.egg] or 0) + amount
			Session.touch(session, "petEggs")
		elseif EggData.hatch(reward.egg) then
			data.hatchEggs[reward.egg] = (data.hatchEggs[reward.egg] or 0) + amount
			Session.touch(session, "hatchEggs")
		end
	end
	if reward.pet and PetData.get(reward.pet) and CurrencyService.grantPet then
		CurrencyService.grantPet(session, reward.pet)
	end
	if reward.duck and DuckData.get(reward.duck) then
		GameService.grantDuck(session, reward.duck)
	end
	if reward.decor and DecorData.get(reward.decor) then
		data.decorOwned[reward.decor] = (data.decorOwned[reward.decor] or 0) + math.max(1, math.floor(reward.decorAmount or 1))
		Session.touch(session, "decorOwned")
	end
	if reward.boost then
		CurrencyService.addBoost(session, reward.boost, reward.duration)
	end
	if reward.title and (Rewards.Titles :: any)[reward.title] then
		-- Titel laufen ueber den TitleService (setzt ihn ein, wenn noch keiner getragen wird)
		if CurrencyService.grantTitle then
			CurrencyService.grantTitle(session, reward.title)
		else
			data.titles[reward.title] = true
			if data.title == "" then
				data.title = reward.title
			end
			Session.touch(session, "titles", "title")
			if CurrencyService.onTitle then
				CurrencyService.onTitle(session)
			end
		end
	end
	if not quiet then
		Session.fx(session, "reward", {reward = reward, source = source})
	end
	return true
end

-- Gold aus Eiern und Enten --------------------------------------------------------------
local function eggGold(types: any, factor: number): number
	local total = 0
	for laidId, amount in pairs(types) do
		local egg = EggData.laid(laidId)
		if egg then
			-- mutMult: Mutations-Multiplikator mutierter Eier (nil = normales Ei)
			total += (ShopData.GOLD_PER_EGG[Rarities.index(egg.rarity)] or 0) * amount * factor * (egg.mutMult or 1)
		end
	end
	return total
end

function CurrencyService.init()
	GameService.on("collected", function(session: any, _count: number, types: any, payload: any)
		local gold = CurrencyService.earnGold(session, eggGold(types, 1))
		if gold > 0 then
			payload.gold = gold
		end
	end)
	GameService.on("eggsSold", function(session: any, _count: number, sold: any, payload: any)
		local gold = CurrencyService.earnGold(session, eggGold(sold, ShopData.GOLD_SELL_FACTOR))
		if gold > 0 then
			payload.gold = gold
		end
	end)
	GameService.on("duckSold", function(session: any, duck: any)
		local def = DuckData.get(duck.id)
		if def then
			session.data.stats.ducksSold = (session.data.stats.ducksSold or 0) + 1
			CurrencyService.earnGold(session, ShopData.GOLD_PER_DUCK[Rarities.index(def.rarity)] or 0)
		end
	end)
	-- Spielzeit: jede volle Minute Gold
	GameService.on("tick", function(session: any, clock: number)
		local last = session.playClock
		session.playClock = clock
		if not last then
			return
		end
		session.playSeconds = (session.playSeconds or 0) + math.min(clock - last, 1)
		if session.playSeconds >= 60 then
			session.playSeconds -= 60
			session.data.stats.playMinutes = (session.data.stats.playMinutes or 0) + 1
			CurrencyService.earnGold(session, ShopData.GOLD_PER_MINUTE)
			GameService.emit("playMinute", session)
		end
	end)
end

return CurrencyService
