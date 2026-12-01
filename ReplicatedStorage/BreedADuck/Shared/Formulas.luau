--!strict
-- Spielformeln, die Server und UI gleichermassen benutzen.
-- data ist immer der Spieler-Datensatz (oder der Client-Spiegel davon).
local Config = require(script.Parent.Config)
local DuckData = require(script.Parent.DuckData)
local EggData = require(script.Parent.EggData)
local UpgradeData = require(script.Parent.UpgradeData)
local BiomeData = require(script.Parent.BiomeData)
local ProgressData = require(script.Parent.ProgressData)
local EventData = require(script.Parent.EventData)
local PetData = require(script.Parent.PetData)
local MutationData = require(script.Parent.MutationData)

local Formulas = {}

function Formulas.level(data: any, id: string): number
	return data.upgrades[id] or 0
end

-- Gamepasses und Boosts ----------------------------------------------------------------
-- data.passes wird nur vom Server geschrieben (MarketplaceService-Pruefung).
function Formulas.hasPass(data: any, key: string): boolean
	return type(data.passes) == "table" and data.passes[key] == true
end

function Formulas.isVip(data: any): boolean
	return Formulas.hasPass(data, "vip")
end

-- Restzeit eines Boosts in Sekunden (data.boosts[id] = Ablaufzeit, Serverzeit)
function Formulas.boostLeft(data: any, id: string, time: number?): number
	local ends = type(data.boosts) == "table" and data.boosts[id] or nil
	if type(ends) ~= "number" then
		return 0
	end
	return math.max(0, ends - (time or workspace:GetServerTimeNow()))
end

function Formulas.boostActive(data: any, id: string): boolean
	return Formulas.boostLeft(data, id) > 0
end

-- Pets --------------------------------------------------------------------------------------
-- data.pets = {[petId] = Anzahl}, data.petEquip = {petId, ...} (gleiche Art darf mehrfach)
function Formulas.petTotal(data: any): number
	local total = 0
	if type(data.pets) == "table" then
		for _, count in pairs(data.pets) do
			total += count
		end
	end
	return total
end

-- Ist ein Ausruest-Platz freigeschaltet? (1 = gratis, 2 = fuer Gold gekauft, 3/4 = Gamepass)
function Formulas.petSlotOwned(data: any, index: number): boolean
	local slot = PetData.SLOTS[index]
	if not slot then
		return false
	end
	if slot.kind == "free" then
		return true
	elseif slot.kind == "gold" then
		return data.petSlotGold == true
	end
	return Formulas.hasPass(data, slot.pass)
end

-- Anzahl freigeschalteter Plaetze (zaehlt jeden freigeschalteten Platz, Reihenfolge egal)
function Formulas.petSlots(data: any): number
	local count = 0
	for index in ipairs(PetData.SLOTS) do
		if Formulas.petSlotOwned(data, index) then
			count += 1
		end
	end
	return count
end

function Formulas.maxPets(data: any): number
	return PetData.MAX_PETS
end

-- Summe der Boni aller ausgeruesteten Pets einer Art (Obergrenze nur, wenn eine gesetzt ist: Brutzeit/Glueck)
function Formulas.petBonus(data: any, kind: string): number
	local equip = data.petEquip
	if type(equip) ~= "table" then
		return 0
	end
	local total = 0
	local slots = Formulas.petSlots(data)
	for index, petId in ipairs(equip) do
		if index > slots then
			break
		end
		local pet = PetData.get(petId)
		if pet and pet.bonus.kind == kind then
			total += pet.bonus.value
		end
	end
	local info = (PetData.Bonuses :: any)[kind]
	if info and info.cap then
		return math.min(total, info.cap)
	end
	return total
end

-- Faktor fuer verdientes Gold (Eier, Verkaeufe, Spielzeit)
function Formulas.goldMultiplier(data: any): number
	local multiplier = 1
	if Formulas.hasPass(data, "gold2x") then
		multiplier *= 2
	end
	if Formulas.isVip(data) then
		multiplier *= 1.25
	end
	if Formulas.boostActive(data, "gold2x") then
		multiplier *= 2
	end
	multiplier *= 1 + Formulas.petBonus(data, "gold")
	return multiplier
end

function Formulas.upgradeCost(id: string, level: number): number
	local upgrade = UpgradeData.get(id)
	return math.floor(upgrade.base * upgrade.growth ^ level / 5 + 0.5) * 5
end

function Formulas.plotLevelInfo(data: any): any
	return Config.PlotLevels[data.plotLevel] or Config.PlotLevels[1]
end

function Formulas.capacity(data: any): number
	local extra = Formulas.hasPass(data, "slots") and 5 or 0
	return Formulas.plotLevelInfo(data).capacity + Formulas.level(data, "capacity") + extra
end

function Formulas.hatchSlots(data: any): number
	local extra = Formulas.hasPass(data, "slots") and 1 or 0
	return Formulas.plotLevelInfo(data).hatchSlots + Formulas.level(data, "hatchslots") + extra
end

function Formulas.magnetRadius(data: any): number
	return 7 + 2.5 * Formulas.level(data, "magnet")
end

function Formulas.autoInterval(data: any): number?
	-- Automatisch einsammeln gibt es nur mit dem Gamepass AutoCollect (jede Sekunde).
	-- Der fruehere Werkstatt-Auto-Sammler ist entfernt (Rueckerstattung in Features).
	if Formulas.hasPass(data, "autocollect") then
		return 1
	end
	return nil
end

function Formulas.maxEggsOnPlot(placedDucks: number): number
	return math.min(Config.MAX_EGGS_ON_PLOT, Config.BASE_EGGS_ON_PLOT + placedDucks * Config.EGGS_PER_DUCK)
end

-- Sekunden zwischen zwei Eiern einer Ente
function Formulas.layInterval(duck: any, data: any): number
	local def = DuckData.get(duck.id)
	local interval = def.interval * 0.96 ^ Formulas.level(data, "layspeed")
	interval /= duck.q or 1
	if duck.s then
		interval *= Config.SHINY_LAY_SPEED
	end
	if EventData.active() == "starfall" then
		interval *= 0.5
	end
	return interval
end

function Formulas.hatchTime(egg: any, data: any): number
	local time = egg.hatchTime * 0.95 ^ Formulas.level(data, "hatchspeed")
	if EventData.active() == "turbohatch" then
		time *= 0.5
	end
	if Formulas.boostActive(data, "turbo") then
		time *= 0.5
	end
	time *= 1 - Formulas.petBonus(data, "hatch")
	return math.max(3, time)
end

-- Multiplikator auf alle Eier-Verkaufe
function Formulas.coinMultiplier(data: any): number
	local biome = BiomeData.get(data.biome)
	local multiplier = (1 + 0.12 * Formulas.level(data, "coins")) * (1 + biome.bonus)
	if EventData.active() == "goldrush" then
		multiplier *= 2
	end
	if Formulas.boostActive(data, "coins2x") then
		multiplier *= 2
	end
	-- Pets mit Coin-Bonus: mehr Coins beim Einsammeln und Verkaufen von Eiern
	multiplier *= 1 + Formulas.petBonus(data, "coins")
	return multiplier
end

function Formulas.eggValue(laidId: string, data: any): number
	local egg = EggData.laid(laidId)
	return egg.value * Formulas.coinMultiplier(data)
end

function Formulas.collectBonus(laidId: string, data: any): number
	return math.max(1, math.floor(Formulas.eggValue(laidId, data) * Config.COLLECT_BONUS))
end

function Formulas.basketValue(data: any): number
	local total = 0
	for laidId, count in pairs(data.basket) do
		if EggData.laid(laidId) then
			total += count * Formulas.eggValue(laidId, data)
		end
	end
	return math.floor(total)
end

function Formulas.basketCount(data: any): number
	local total = 0
	for _, count in pairs(data.basket) do
		total += count
	end
	return total
end

-- Individueller Verkaufswert einer Ente
function Formulas.duckValue(duck: any): number
	local def = DuckData.get(duck.id)
	local value = def.value * (duck.q or 1)
	if duck.s then
		value *= 3
	end
	-- Mutationen heben den Verkaufswert leicht an (MutationData.SELL_SHARE)
	value *= MutationData.sellFactor(duck.m)
	return math.floor(value)
end


-- Coins pro Sekunde einer Ente (Eierwert inkl. Mutations-Multiplikator + Einsammel-Bonus)
function Formulas.duckIncome(duck: any, data: any): number
	local def = type(duck.id) == "string" and DuckData.get(duck.id) or nil
	if not def or not def.laid then
		return 0
	end

	-- Mutierte Enten legen mutierte Eier: Schluessel "sky@charged" (siehe EggData.laid)
	local laidKey = EggData.laidKey(def.laid, duck.m)
	if not EggData.laid(laidKey) then
		return 0
	end

	local interval = Formulas.layInterval(duck, data)
	if interval <= 0 then
		return 0
	end

	return Formulas.eggValue(laidKey, data)
		* (1 + Config.COLLECT_BONUS)
		/ interval
end


function Formulas.income(data: any): number
	local total = 0
	for _, duck in pairs(data.ducks) do
		if duck.p then
			total += Formulas.duckIncome(duck, data)
		end
	end
	return total
end

function Formulas.placedCount(data: any): number
	local total = 0
	for _, duck in pairs(data.ducks) do
		if duck.p then
			total += 1
		end
	end
	return total
end

function Formulas.quality(duck: any): number
	-- 1 bis 5 Sterne aus dem Qualitaetswert
	local t = ((duck.q or 1) - Config.QUALITY_MIN) / (Config.QUALITY_MAX - Config.QUALITY_MIN)
	return math.clamp(math.floor(t * 5) + 1, 1, 5)
end

function Formulas.dailyDay(time: number): number
	return math.floor(time / 86400)
end

function Formulas.dailyAvailable(data: any, time: number): boolean
	return Formulas.dailyDay(time) > (data.daily.lastDay or 0)
end

-- Welcher Tag (1-7) als Naechstes abgeholt wird
function Formulas.nextDailyIndex(data: any, time: number): number
	local today = Formulas.dailyDay(time)
	local lastDay = data.daily.lastDay or 0
	local streak = data.daily.streak or 0
	if today > lastDay + 1 then
		streak = 0 -- Serie gerissen
	end
	if today == lastDay then
		return ((streak - 1) % #ProgressData.Daily) + 1
	end
	return (streak % #ProgressData.Daily) + 1
end

function Formulas.dailyReward(index: number, plotLevel: number): any
	local reward = ProgressData.Daily[index]
	local scale = ProgressData.DAILY_LEVEL_SCALE[plotLevel] or 1
	return {coins = reward.coins and reward.coins * scale or nil, egg = reward.egg, amount = reward.amount}
end

function Formulas.breedTier(rarityIndexA: number, rarityIndexB: number): number
	return math.max(rarityIndexA, rarityIndexB)
end

return Formulas
