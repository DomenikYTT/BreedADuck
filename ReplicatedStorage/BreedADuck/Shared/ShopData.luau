--!strict
-- Shop-Inhalte und Waehrungen. Preise von Eiern und Deko stehen in EggData/DecorData,
-- hier steht, welche Artikel wo angeboten werden.
--   Coins     = Hauptwaehrung (Eier verkaufen)
--   Gold      = normale Spielwaehrung: Eier sammeln, verkaufen, spielen, Quests
--   Ducklings = Premium-Waehrung: Robux-Pakete, Login, Quests, Events
--   Candy     = Event-Waehrung: nur im Candy-Event und ueber Quests, nie fuer Robux
local ShopData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

ShopData.Currencies = {
	coins = {name = "Coins", icon = "coin", color = c(255, 204, 52)},
	gold = {name = "Gold", icon = "gold", color = c(255, 186, 40)},
	ducklings = {name = "Ducklings", icon = "ducklings", color = c(60, 150, 255)},
	candy = {name = "Candy", icon = "candy", color = c(255, 110, 180)},
}

-- Gold-Einnahmen --------------------------------------------------------------------
-- Pro eingesammeltem Ernte-Ei, nach Seltenheit des Eis (Common .. Secret)
ShopData.GOLD_PER_EGG = {0.2, 0.4, 0.8, 1.6, 3.2, 6.4, 12.8, 20.6 , 28.2}
-- Verkaufte Eier bringen zusaetzlich diesen Anteil davon
ShopData.GOLD_SELL_FACTOR = 1.0
-- Pro verkaufter Ente, nach Seltenheit
ShopData.GOLD_PER_DUCK = {3, 8, 20, 50, 150, 500, 2000, 2500, 3000}
-- Pro voller Spielminute
ShopData.GOLD_PER_MINUTE = 5

-- Boosts --------------------------------------------------------------------------------
-- duration in Sekunden. Mehrfach kaufen verlaengert, hoechstens bis BOOST_MAX.
ShopData.Boosts = {
	{id = "coins2x", name = "2x Coins", desc = "Alle Eier sind doppelt so viel wert.", duration = 900, currency = "ducklings", price = 40, icon = "boost_coins2x", badge = "2×", color = c(255, 204, 52)},
	{id = "gold2x", name = "2x Gold", desc = "Doppeltes Gold aus Eiern, Verkäufen und Spielzeit.", duration = 900, currency = "ducklings", price = 40, icon = "boost_gold2x", badge = "2×", color = c(255, 170, 30)},
	{id = "luck", name = "Glücks-Boost", desc = "Jedes Ei würfelt zweimal – die seltenere Ente gewinnt.", duration = 900, currency = "ducklings", price = 60, icon = "boost_luck", color = c(88, 200, 110)},
	{id = "turbo", name = "Turbo-Brüten", desc = "Neue Brut-Eier schlüpfen doppelt so schnell.", duration = 900, currency = "ducklings", price = 50, icon = "boost_turbo", badge = "2×", color = c(48, 184, 214)},
	{id = "candy", name = "Candy-Boost", desc = "Doppelte Candy und doppelte Candy-Enten-Chance im Event.", duration = 900, currency = "candy", price = 20, icon = "boost_candy", badge = "2×", color = c(255, 110, 180)},
}
ShopData.BOOST_MAX = 2 * 3600

-- Ducklings-Shop: besondere Inhalte (kind = egg | duck)
ShopData.Premium = {
	{id = "pet_premium", kind = "egg"},
	{id = "sapphire", kind = "duck", currency = "ducklings", price = 750, name = "Sapphire Duck",
		desc = "Exklusive Legendary-Ente, blau wie ein Smaragd. Nur im Ducklings-Shop."},
}

-- Limitierte Deko: jede Woche (Montag 00:00 UTC) wechseln drei Artikel, je einmal pro Woche kaufbar.
ShopData.LimitedPool = {"crystalduck", "rainbowarch", "goldfountain", "starlamp", "duckcastle", "cloudbench"}
ShopData.LIMITED_PER_WEEK = 3
local WEEK = 7 * 86400
local WEEK_OFFSET = 4 * 86400 -- 1.1.1970 war ein Donnerstag

function ShopData.week(time: number): number
	return math.floor((time - WEEK_OFFSET) / WEEK)
end

function ShopData.weekEnds(time: number): number
	return (ShopData.week(time) + 1) * WEEK + WEEK_OFFSET
end

-- Die drei Artikel einer Woche (gleich auf Server und Client)
function ShopData.limitedFor(week: number): {string}
	local pool = table.clone(ShopData.LimitedPool)
	local rng = Random.new(week * 7349 + 11)
	local picked = {}
	for _ = 1, math.min(ShopData.LIMITED_PER_WEEK, #pool) do
		table.insert(picked, table.remove(pool, rng:NextInteger(1, #pool)))
	end
	return picked
end

-- Event-Shop (Candy). kind = egg | boost | decor
ShopData.EventShop = {
	{id = "candy_duck", kind = "egg"},
	{id = "pet_candy", kind = "egg"},
	{id = "candy", kind = "boost"},
	{id = "lollipop", kind = "decor"},
	{id = "candycane", kind = "decor"},
	{id = "cupcake", kind = "decor"},
	{id = "gummybear", kind = "decor"},
	{id = "gingerhouse", kind = "decor"},
}

local boostById: any = {}
for _, boost: any in ipairs(ShopData.Boosts) do
	boostById[boost.id] = boost
end

function ShopData.boost(id: string): any
	return boostById[id]
end

function ShopData.premium(id: string): any
	for _, item in ipairs(ShopData.Premium) do
		if item.id == id then
			return item
		end
	end
	return nil
end

function ShopData.inEventShop(id: string): boolean
	for _, item in ipairs(ShopData.EventShop) do
		if item.id == id then
			return true
		end
	end
	return false
end

return ShopData
