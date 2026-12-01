--!strict
-- Taegliche Quests: jeden Tag (00:00 UTC) vier neue Aufgaben aus dem Pool.
-- Die Auswahl haengt von Tag und Spieler ab, damit nicht alle dieselben Quests haben.
local QuestData = {}

QuestData.PER_DAY = 4

-- kind = Fortschritts-Ereignis, goals = moegliche Ziele, one/many = Text (Einzahl/Mehrzahl)
QuestData.Pool = {
	{kind = "hatch", icon = "egg", goals = {3, 5, 8}, one = "Brüte %d Ei aus", many = "Brüte %d Eier aus"},
	{kind = "earnGold", icon = "gold", goals = {150, 250, 400}, scale = true, one = "Verdiene %d Gold", many = "Verdiene %d Gold"},
	{kind = "sellDucks", icon = "coins", goals = {2, 3, 4}, one = "Verkaufe %d Ente", many = "Verkaufe %d Enten"},
	{kind = "collect", icon = "basket", goals = {40, 80, 150}, one = "Sammle %d Ei ein", many = "Sammle %d Eier ein"},
	{kind = "play", icon = "clock", goals = {10, 15, 20}, one = "Spiele %d Minute", many = "Spiele %d Minuten"},
	{kind = "hatchRare", icon = "star", goals = {1, 2}, one = "Brüte %d seltene Ente (Rare+) aus", many = "Brüte %d seltene Enten (Rare+) aus"},
	{kind = "breed", icon = "duck", goals = {1, 2}, one = "Züchte %d Love Egg", many = "Züchte %d Love Eggs"},
	{kind = "sellEggs", icon = "market", goals = {50, 100, 200}, one = "Verkaufe %d Ei", many = "Verkaufe %d Eier"},
	{kind = "getDucks", icon = "duck", goals = {3, 5, 10}, one = "Sammle %d neue Ente", many = "Sammle %d neue Enten"},
	{kind = "buyEggs", icon = "egg", goals = {3, 5}, one = "Kaufe %d Brut-Ei", many = "Kaufe %d Brut-Eier"},
}

-- Gold-Ziele wachsen mit der Hof-Stufe (mehr und seltenere Enten bringen mehr Gold)
QuestData.GOLD_SCALE = {1, 1.4, 2, 3, 4.5, 6}

-- Moegliche Belohnungen (Gold, Ducklings, Candy, Boosts, Eier)
QuestData.Rewards = {
	{gold = 120},
	{gold = 200},
	{gold = 150, candy = 4},
	{ducklings = 5},
	{candy = 8},
	{boost = "coins2x"},
	{egg = "pet_basic", amount = 1},
}

-- Extra, wenn alle Quests des Tages geschafft sind
QuestData.Bonus = {ducklings = 15, egg = "pet_rare", amount = 1}

local byKind: any = {}
for _, entry: any in ipairs(QuestData.Pool) do
	byKind[entry.kind] = entry
end

function QuestData.get(kind: string): any
	return byKind[kind]
end

function QuestData.text(quest: any): string
	local def = byKind[quest.kind]
	if not def then
		return "Quest"
	end
	return string.format(quest.goal == 1 and def.one or def.many, quest.goal)
end

-- Erzeugt die Quests eines Tages (Server). Ergebnis wird im Spielstand gespeichert.
function QuestData.generate(day: number, userId: number, plotLevel: number): {any}
	local rng = Random.new(day * 92821 + (userId % 1000003) * 7)
	local pool = table.clone(QuestData.Pool)
	local list = {}
	for _ = 1, math.min(QuestData.PER_DAY, #pool) do
		local def = table.remove(pool, rng:NextInteger(1, #pool))
		local goal = def.goals[rng:NextInteger(1, #def.goals)]
		if def.scale then
			goal = math.floor(goal * (QuestData.GOLD_SCALE[plotLevel] or 1) / 10 + 0.5) * 10
		end
		local reward = table.clone(QuestData.Rewards[rng:NextInteger(1, #QuestData.Rewards)])
		table.insert(list, {kind = def.kind, goal = goal, progress = 0, claimed = false, reward = reward})
	end
	return list
end

return QuestData
