--!strict
-- "The Fall of the Ducks": Story, Texte, Stimme und Aussehen des Endgegners.
-- Alles, was man am Intro sprachlich oder optisch anpassen will, steht hier an einer Stelle.
local StoryData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

StoryData.TITLE = "THE FALL OF THE DUCKS"
StoryData.BOSS_NAME = "Evil Omega King Quack"
StoryData.COMPANION = "puddle"
StoryData.COMPANION_NAME = "Puddle"
-- Nach dem Intro laeuft Puddle auf den eigenen Hof und wird dort zur ersten Ente (kein
-- Hinterherlaufen). true = Puddle folgt der Spielfigur stattdessen als Begleiter.
StoryData.COMPANION_FOLLOWS = false

-- Aussehen von Puddle im Intro (identisch mit der Puddle Duck auf dem Hof)
function StoryData.companionDef(base: any): any
	return base
end

-- Prolog im Stil eines Kinotrailers (schwarzer Grund, gesperrte Serifenschrift)
StoryData.PROLOGUE = {
	"Einst lebten alle Enten in Frieden …",
	"… bis ER den Thron der Teiche an sich riss.",
}

-- Stimme des Bosses: Roblox-Sprachausgabe (Englisch), tiefer gelegt und verzerrt,
-- dazu deutsche Untertitel.
StoryData.VOICE = {voice = "7", pitch = -7, speed = 0.84}
StoryData.LINES = {
	reveal = {text = "So. The little farmer dares to challenge the Omega King?", sub = "Soso. Der kleine Bauer wagt es, den Omega King herauszufordern?"},
	laugh = {text = "Kwa ha ha ha ha ha!", sub = "KWA HA HA HA HA!"},
	mock = {text = "Is that all you have?", sub = "Ist das etwa alles?"},
	charge = {text = "Witness the power of OMEGA!", sub = "Seht die Macht von OMEGA!"},
	farewell = {text = "Run, little duck. I will find you.", sub = "Lauf nur, kleine Ente. Ich finde dich."},
}

-- Namenskarte des Bosses
StoryData.BOSS_TITLE = "Herrscher über alle dunklen Teiche"

-- Kamerafahrt nach der Landung (Bildunterschriften)
StoryData.TOUR = {
	{title = "DEIN HOF", text = "Hier beginnt alles – dein eigenes Stück Land."},
	{title = "DEINE ENTEN", text = "Sie legen Eier – und Eier bringen Coins."},
	{title = "BRUTPLÄTZE", text = "Brüte neue Enten aus und entdecke seltene Arten."},
	{title = "DER MARKTPLATZ", text = "Eier-Laden, Upgrades, Markt und Tagesbonus."},
	{title = "DIE WELT", text = "Andere Höfe, andere Spieler – und viel zu entdecken."},
}

StoryData.GOAL_TITLE = "DEIN ZIEL"
StoryData.GOAL_TEXT = "Werde stark genug, um Evil Omega King Quack zu besiegen."

-- Der Endgegner sieht aus wie jede Ente im Spiel, nur riesig: schwarz, rote Augen,
-- Teufelshoerner, dunkle Krone und Umhang (Vorlage: das Teufelsenten-Foto).
local BLACK, SHADE, DEEP = c(30, 27, 38), c(46, 40, 60), c(20, 18, 28)
local BEAK = c(255, 138, 30)
StoryData.BOSS = {
	id = "omega_king", name = StoryData.BOSS_NAME, rarity = "Secret", size = 9,
	look = {
		body = BLACK, belly = SHADE, head = BLACK, wing = DEEP, beak = BEAK, feet = BEAK,
		hat = "omega", hatColor = c(186, 80, 255), eyes = c(255, 34, 34), brows = true, browColor = c(130, 14, 30), noCheeks = true,
		glow = c(170, 60, 255), aura = "void", cape = c(104, 16, 36), collar = c(64, 54, 82),
	},
}

-- Kleine Teufelsenten, die um den Boss kreisen
StoryData.MINION = {
	id = "omega_minion", name = "Teufelsente", rarity = "Rare", size = 1.5,
	look = {
		body = BLACK, belly = SHADE, head = BLACK, wing = DEEP, beak = BEAK, feet = BEAK,
		hat = "imp", hatColor = c(230, 34, 44), eyes = c(255, 52, 40), brows = true, browColor = c(130, 14, 30), noCheeks = true,
	},
}

-- Sprachen: Deutsch (oben) und Englisch (hier). Alle anderen Sprachen bekommen Englisch.
-- StoryData.apply(sprache) schaltet die Texte um; das Intro ruft es beim Start auf.
local TEXTS = {
	de = {
		PROLOGUE = StoryData.PROLOGUE,
		subs = {},
		BOSS_TITLE = StoryData.BOSS_TITLE,
		TOUR = StoryData.TOUR,
		GOAL_TITLE = StoryData.GOAL_TITLE,
		GOAL_TEXT = StoryData.GOAL_TEXT,
	},
	en = {
		PROLOGUE = {
			"Once, all ducks lived in peace …",
			"… until HE seized the throne of the ponds.",
		},
		subs = {
			reveal = "So. The little farmer dares to challenge the Omega King?",
			laugh = "KWA HA HA HA HA!",
			mock = "Is that all you've got?",
			charge = "Witness the power of OMEGA!",
			farewell = "Run, little duck. I will find you.",
		},
		BOSS_TITLE = "Ruler of all dark ponds",
		TOUR = {
			{title = "YOUR FARM", text = "This is where it all begins: your very own piece of land."},
			{title = "YOUR DUCKS", text = "They lay eggs, and eggs bring coins."},
			{title = "INCUBATORS", text = "Hatch new ducks and discover rare species."},
			{title = "THE MARKET SQUARE", text = "Egg shop, upgrades, market and daily bonus."},
			{title = "THE WORLD", text = "Other farms, other players, and lots to discover."},
		},
		GOAL_TITLE = "YOUR GOAL",
		GOAL_TEXT = "Become strong enough to defeat Evil Omega King Quack.",
	},
}
for key, line in pairs(StoryData.LINES) do
	TEXTS.de.subs[key] = line.sub
end

function StoryData.apply(language: string?)
	-- Deutsch fuer "de"/"de_de", sonst Englisch. Italienisch, Spanisch und Franzoesisch
	-- uebersetzt DisplayText beim Anzeigen automatisch aus dem Englischen.
	local pack = if type(language) == "string" and language:sub(1, 2) == "de" then TEXTS.de else TEXTS.en
	StoryData.PROLOGUE = pack.PROLOGUE
	StoryData.BOSS_TITLE = pack.BOSS_TITLE
	StoryData.TOUR = pack.TOUR
	StoryData.GOAL_TITLE = pack.GOAL_TITLE
	StoryData.GOAL_TEXT = pack.GOAL_TEXT
	for key, line in pairs(StoryData.LINES) do
		line.sub = pack.subs[key] or line.sub
	end
end

return StoryData
