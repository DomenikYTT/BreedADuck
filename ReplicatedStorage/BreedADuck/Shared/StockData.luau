--!strict
-- Egg-Stock: Jedes Ei im Eier-Laden und im Pet-Laden hat pro Runde einen begrenzten Bestand.
-- Eine Runde dauert CYCLE Sekunden (Server-Zeit). Der Bestand einer Runde wird nur aus der
-- Rundennummer berechnet und ist damit auf allen Servern und fuer alle Spieler gleich.
-- Jeder Spieler kauft aus seinem eigenen Kontingent (data.stockBought): niemand kann einem
-- anderen etwas wegkaufen. Seltene Eier haben weniger Bestand, die seltensten tauchen nur
-- in manchen Runden auf. Eier ohne Regel (z. B. Premium-Eier fuer Ducklings) sind unbegrenzt.
local StockData = {}

StockData.CYCLE = 300 -- 5 Minuten bis zum Nachschub

-- min/max = Bestand pro Runde, chance = Wahrscheinlichkeit, dass das Ei in der Runde da ist
local RULES: {[string]: {min: number, max: number, chance: number?}} = {
	-- Brut-Eier (Coins)
	basic = {min = 20, max = 35},
	forest = {min = 12, max = 20},
	ocean = {min = 8, max = 14},
	golden = {min = 5, max = 9},
	mythic = {min = 2, max = 5},
	secret = {min = 1, max = 2, chance = 0.6},
	-- Pet Eggs (Gold, Candy)
	pet_basic = {min = 10, max = 16},
	pet_uncommon = {min = 7, max = 12},
	pet_rare = {min = 5, max = 8},
	pet_epic = {min = 3, max = 5},
	pet_legendary = {min = 1, max = 3},
	pet_mythic = {min = 1, max = 2, chance = 0.75},
	pet_secret = {min = 1, max = 1, chance = 0.4},
	pet_vip = {min = 3, max = 5},
	pet_star = {min = 4, max = 7},
	pet_goldrush = {min = 4, max = 7},
	pet_moon = {min = 4, max = 7},
	pet_lava = {min = 4, max = 7},
	pet_candy = {min = 5, max = 9},
}
StockData.Rules = RULES

-- Reihenfolge der Brut-Eier auf der Bestandstafel im Hub
StockData.BoardOrder = {"basic", "forest", "ocean", "golden", "mythic", "secret"}

-- stabiler Zahlenwert je Ei-ID (fuer den Zufalls-Startwert)
local hashes: {[string]: number} = {}
local function hash(id: string): number
	local cached = hashes[id]
	if cached then
		return cached
	end
	local value = 5381
	for i = 1, #id do
		value = (value * 33 + string.byte(id, i)) % 16777213
	end
	hashes[id] = value
	return value
end

function StockData.cycleAt(time: number): number
	return math.floor(time / StockData.CYCLE)
end

-- Zeitpunkt (Server-Zeit), an dem die Runde endet und neuer Bestand kommt
function StockData.endsAt(cycle: number): number
	return (cycle + 1) * StockData.CYCLE
end

function StockData.limited(eggId: string): boolean
	return RULES[eggId] ~= nil
end

-- Bestand eines Eis in einer Runde (fuer alle gleich). nil = unbegrenzt
function StockData.amount(eggId: string, cycle: number): number?
	local rule = RULES[eggId]
	if not rule then
		return nil
	end
	local rng = Random.new(cycle * 7919 + hash(eggId) * 104729 + 1337)
	local roll = rng:NextNumber()
	if rule.chance and roll > rule.chance then
		return 0
	end
	return rng:NextInteger(rule.min, rule.max)
end

-- Was dieser Spieler in der Runde schon gekauft hat
function StockData.bought(data: any, eggId: string, cycle: number): number
	local bought = data and data.stockBought
	if type(bought) == "table" and bought.cycle == cycle and type(bought.eggs) == "table" then
		return tonumber(bought.eggs[eggId]) or 0
	end
	return 0
end

-- Restbestand fuer diesen Spieler: (uebrig, Bestand der Runde) oder nil = unbegrenzt
function StockData.left(data: any, eggId: string, cycle: number): (number?, number?)
	local max = StockData.amount(eggId, cycle)
	if max == nil then
		return nil, nil
	end
	return math.max(0, max - StockData.bought(data, eggId, cycle)), max
end

return StockData
