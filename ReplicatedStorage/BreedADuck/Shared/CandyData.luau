--!strict
-- Candy-Event: Chancen, Candy-Regen, Gluecksrad und Candy-Enten-Belohnungen.
-- Das Event selbst laeuft ueber EventData/EventService (id "candy", 5 Minuten).
local CandyData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

CandyData.EVENT_ID = "candy"

-- Farbwelt des Events (Rosa, Lila, Hellblau)
CandyData.Colors = {
	pink = c(255, 120, 190),
	lilac = c(176, 120, 255),
	sky = c(120, 206, 255),
	cream = c(255, 244, 250),
	deep = c(150, 50, 140),
}

-- Chance pro Schlupf waehrend des Events, dass statt einer Common-, Uncommon- oder Rare-Ente
-- eine Candy Duck schluepft (seltenere Ergebnisse werden nie ersetzt).
CandyData.DUCK = "candy"
CandyData.DUCK_CHANCE = 0.12
-- Diese Enten zaehlen fuer die Candy-Enten-Belohnungen
CandyData.Family = {candy = true, gummy = true, lollipop = true, cottoncandy = true}

-- Candy pro Schlupf waehrend des Events und Candy-Regen auf dem eigenen Hof
CandyData.CANDY_PER_HATCH = 2
CandyData.DROP_INTERVAL_MIN = 2
CandyData.DROP_INTERVAL_MAX = 6
CandyData.DROP_MAX = 15
CandyData.DROP_RADIUS = 6 -- Aufheben im Umkreis (Studs)
CandyData.DROP_LIFETIME = 60

-- Gluecksrad: ein Gratis-Dreh pro Event, weitere kosten Candy (Candy gibt es nie fuer Robux).
CandyData.FREE_SPINS = 1
CandyData.SPIN_COST = 10
CandyData.SPIN_COOLDOWN = 4.2 -- so lange dauert die Drehung im Client

CandyData.Wheel = {
	{id = "gold100", label = "100 Gold", reward = {gold = 100}, weight = 24, color = c(255, 96, 150)},
	{id = "candy15", label = "15 Candy", reward = {candy = 15}, weight = 20, color = c(255, 170, 60)},
	{id = "gold250", label = "250 Gold", reward = {gold = 250}, weight = 16, color = c(255, 222, 70)},
	{id = "boost", label = "Candy-Boost", reward = {boost = "candy"}, weight = 12, color = c(110, 220, 120)},
	{id = "egg", label = "Lucky Egg", reward = {egg = "pet_lucky", amount = 1}, weight = 10, color = c(80, 200, 255)},
	{id = "gold500", label = "500 Gold", reward = {gold = 500}, weight = 8, color = c(110, 130, 255)},
	{id = "decor", label = "Lollipop-Baum", reward = {decor = "candytree"}, weight = 7, color = c(180, 110, 255)},
	{id = "jackpot", label = "Gummy Duck", reward = {duck = "gummy"}, weight = 3, color = c(255, 255, 255)},
}

-- Belohnungsstufen fuer ausgebruetete Candy-Enten (zaehlt alle Candy-Enten, auch aus Candy Eggs)
CandyData.Milestones = {
	{goal = 1, name = "Erste kleine Belohnung", reward = {gold = 250, candy = 10}},
	{goal = 5, name = "Erste große Belohnung", reward = {decor = "candycane", ducklings = 25}},
	{goal = 10, name = "Seltene Belohnung", reward = {egg = "pet_lucky", amount = 2, gold = 500}},
	{goal = 25, name = "Exklusive Candy-Belohnung", reward = {duck = "lollipop", ducklings = 100}},
	{goal = 50, name = "Legendäre Candy-Ente", reward = {duck = "cottoncandy", title = "candylegend"}},
}

function CandyData.totalWeight(): number
	local total = 0
	for _, segment in ipairs(CandyData.Wheel) do
		total += segment.weight
	end
	return total
end

-- Gewinnchance eines Feldes in Prozent
function CandyData.chance(index: number): number
	return CandyData.Wheel[index].weight / CandyData.totalWeight() * 100
end

function CandyData.nextMilestone(hatched: number): any
	for _, milestone in ipairs(CandyData.Milestones) do
		if hatched < milestone.goal then
			return milestone
		end
	end
	return nil
end

return CandyData
