--!strict
-- Achievements und taegliche Belohnungen.
local ProgressData = {}

-- stat verweist auf data.stats[stat]. reward = Coins beim Abschluss.
ProgressData.Achievements = {
	{id = "hatch1", name = "Erster Schlupf", desc = "Brüte deine erste Ente aus.", stat = "ducksHatched", goal = 1, reward = 100},
	{id = "hatch10", name = "Entenhirte", desc = "Brüte 10 Enten aus.", stat = "ducksHatched", goal = 10, reward = 1000},
	{id = "hatch100", name = "Entenbaron", desc = "Brüte 100 Enten aus.", stat = "ducksHatched", goal = 100, reward = 50000},
	{id = "hatch1000", name = "Enten-Imperium", desc = "Brüte 1.000 Enten aus.", stat = "ducksHatched", goal = 1000, reward = 5000000},
	{id = "collect50", name = "Eiersammler", desc = "Sammle 50 Eier ein.", stat = "eggsCollected", goal = 50, reward = 250},
	{id = "collect1000", name = "Volle Körbe", desc = "Sammle 1.000 Eier ein.", stat = "eggsCollected", goal = 1000, reward = 10000},
	{id = "collect25000", name = "Eier-Lawine", desc = "Sammle 25.000 Eier ein.", stat = "eggsCollected", goal = 25000, reward = 1000000},
	{id = "coins10k", name = "Taschengeld", desc = "Verdiene insgesamt 10K Coins.", stat = "coinsEarned", goal = 10000, reward = 1000},
	{id = "coins1m", name = "Millionär", desc = "Verdiene insgesamt 1M Coins.", stat = "coinsEarned", goal = 1000000, reward = 50000},
	{id = "coins1b", name = "Milliardär", desc = "Verdiene insgesamt 1B Coins.", stat = "coinsEarned", goal = 1000000000, reward = 50000000},
	{id = "unique5", name = "Kleine Sammlung", desc = "Entdecke 5 verschiedene Enten.", stat = "uniqueDucks", goal = 5, reward = 500},
	{id = "unique13", name = "Halbe Sammlung", desc = "Entdecke 13 verschiedene Enten.", stat = "uniqueDucks", goal = 13, reward = 25000},
	{id = "unique26", name = "Enten-Lexikon", desc = "Entdecke alle 26 Enten.", stat = "uniqueDucks", goal = 26, reward = 100000000},
	{id = "rare1", name = "Blauer Schimmer", desc = "Brüte eine Rare-Ente oder besser aus.", stat = "rareHatched", goal = 1, reward = 500},
	{id = "epic1", name = "Episch!", desc = "Brüte eine Epic-Ente oder besser aus.", stat = "epicHatched", goal = 1, reward = 2500},
	{id = "legend1", name = "Eine Legende", desc = "Brüte eine Legendary-Ente oder besser aus.", stat = "legendaryHatched", goal = 1, reward = 25000},
	{id = "mythic1", name = "Mythos", desc = "Brüte eine Mythic-Ente oder besser aus.", stat = "mythicHatched", goal = 1, reward = 250000},
	{id = "secret1", name = "Das Geheimnis", desc = "Brüte eine Secret-Ente aus.", stat = "secretHatched", goal = 1, reward = 5000000},
	{id = "shiny1", name = "Es glitzert!", desc = "Brüte eine Shiny-Ente aus.", stat = "shinyHatched", goal = 1, reward = 5000},
	{id = "breed1", name = "Liebesgeschichte", desc = "Züchte dein erstes Love Egg.", stat = "eggsBred", goal = 1, reward = 750},
	{id = "breed25", name = "Zuchtmeister", desc = "Züchte 25 Love Eggs.", stat = "eggsBred", goal = 25, reward = 100000},
	{id = "plot3", name = "Großgrundbesitz", desc = "Erweitere dein Grundstück auf Stufe 3.", stat = "plotLevel", goal = 3, reward = 5000},
	{id = "plot6", name = "Entenparadies", desc = "Erweitere dein Grundstück auf Stufe 6.", stat = "plotLevel", goal = 6, reward = 20000000},
	{id = "biome3", name = "Weltenbummler", desc = "Schalte 3 Biome frei.", stat = "biomesUnlocked", goal = 3, reward = 20000},
	{id = "biome6", name = "Herr aller Welten", desc = "Schalte alle 6 Biome frei.", stat = "biomesUnlocked", goal = 6, reward = 500000000},
	{id = "streak7", name = "Treue Seele", desc = "Hole 7 Tage in Folge deine Belohnung ab.", stat = "bestStreak", goal = 7, reward = 10000},
}

ProgressData.AchievementsById = {}
for _, achievement in ipairs(ProgressData.Achievements) do
	achievement.nameKey = "achievements." .. achievement.id .. ".name"
	achievement.descKey = "achievements." .. achievement.id .. ".desc"
	
	(ProgressData.AchievementsById :: any)[achievement.id] = achievement
end

-- Tag 1-7 einer Daily-Serie. coins werden mit der Grundstueck-Stufe skaliert.
ProgressData.Daily = {
	{coins = 150},
	{coins = 300},
	{egg = "forest", amount = 1},
	{coins = 800},
	{egg = "forest", amount = 3},
	{coins = 2000},
	{egg = "ocean", amount = 2, coins = 5000},
}
ProgressData.DAILY_LEVEL_SCALE = {1, 5, 40, 300, 3000, 40000}

-- 7-Tage-Login: kommt zu den Coins und Eiern oben dazu (Format wie Shared.Rewards).
-- Tag 7 ist die exklusive Login-Belohnung (Sunny Duck gibt es nur hier).
ProgressData.DailyExtra = {
	{gold = 100},
	{ducklings = 10},
	{egg = "pet_basic", amount = 1},
	{gold = 250},
	{ducklings = 20},
	{egg = "pet_rare", amount = 1},
	{duck = "sunny", ducklings = 25},
}

return ProgressData
