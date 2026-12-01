
--!strict
-- Pets: Begleiter, die dem Spieler folgen und Boni geben. Pets sind KEINE Enten und haben ein
-- eigenes Sammelsystem (Pet-Inventar, Pet-Index). Gebaut werden sie von Build.PetBuilder im
-- gleichen Noppen-Stil wie die Enten.
--   bonus.kind: coins (Eier-Verkauf und Einsammeln), gold, candy (nur Candy-Event),
--               hatch (kuerzere Brutzeit), luck (Chance auf einen zweiten Wurf beim Brueten)
--   move:       walk, hop, fly, float, waddle, slither

local Rarities = require(script.Parent.Rarities)

local PetData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Grenzen ----------------------------------------------------------------------------------
PetData.MAX_PETS = 60

-- Ausruest-Plaetze
PetData.SLOT_GOLD_COST = 1300
PetData.SLOTS = {
	{index = 1, kind = "free"},
	{index = 2, kind = "gold", cost = PetData.SLOT_GOLD_COST},
	{index = 3, kind = "pass", pass = "petslot3"},
	{index = 4, kind = "pass", pass = "petslot4"},
}
PetData.MAX_SLOTS = #PetData.SLOTS

-- Boni -------------------------------------------------------------------------------------
PetData.Bonuses = {
	coins = {
		key = "data.pets.bonuses.coins",
		short = "Coins",
		icon = "coins",
		cap = nil, -- kein Limit: jedes ausgeruestete Pet zaehlt voll
		color = c(255, 196, 40)
	},
	gold = {
		key = "data.pets.bonuses.gold",
		short = "Gold",
		icon = "gold",
		cap = nil, -- kein Limit
		color = c(255, 170, 30)
	},
	candy = {
		key = "data.pets.bonuses.candy",
		short = "Candy",
		icon = "candy",
		cap = nil, -- kein Limit
		color = c(255, 110, 186)
	},
	hatch = {
		key = "data.pets.bonuses.hatch",
		short = "Brutzeit",
		icon = "clock",
		cap = 0.6,
		color = c(80, 200, 255)
	},
	luck = {
		key = "data.pets.bonuses.luck",
		short = "Glück",
		icon = "clover",
		cap = 0.4,
		color = c(90, 210, 110)
	},
}

-- Gold beim Freilassen
PetData.RELEASE_GOLD = {
	Common = 8,
	Uncommon = 20,
	Rare = 50,
	Epic = 120,
	Legendary = 350,
	Mythic = 900,
	Secret = 2500
}

-- Bonus-Staffel je Seltenheit
local SCALE = {
	Common = 0.05,
	Uncommon = 0.08,
	Rare = 0.12,
	Epic = 0.18,
	Legendary = 0.25,
	Mythic = 0.35,
	Secret = 0.5
}

local HATCH = {
	Common = 0.03,
	Uncommon = 0.05,
	Rare = 0.08,
	Epic = 0.12,
	Legendary = 0.16,
	Mythic = 0.22,
	Secret = 0.3
}

local LUCK = {
	Common = 0.02,
	Uncommon = 0.02,
	Rare = 0.03,
	Epic = 0.05,
	Legendary = 0.08,
	Mythic = 0.1,
	Secret = 0.15
}

local function bonus(kind: string, rarity: string): any
	local value

	if kind == "coins" then
		value = SCALE[rarity]
	elseif kind == "gold" then
		value = SCALE[rarity] * 0.9
	elseif kind == "candy" then
		value = SCALE[rarity] * 2.6
	elseif kind == "hatch" then
		value = HATCH[rarity]
	else
		value = LUCK[rarity]
	end

	return {
		kind = kind,
		value = math.floor(value * 1000 + 0.5) / 1000
	}
end

local WHITE = c(255, 255, 255)
local INK = c(34, 30, 44)

-- Liste ------------------------------------------------------------------------------------
-- look.plan: quad, hop, biped, bird, lizard, whale, chest

PetData.List = {
	-- Common (Common Pet Egg)
	{
		id = "puppy",
		name = "Welpe",
		desc = "Liebt es, seinem Besitzer zu folgen.",
		rarity = "Common",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(214, 160, 104),
			belly = c(246, 226, 196),
			ears = "floppy",
			earColor = c(150, 100, 60),
			snout = "dog",
			nose = INK,
			tail = "wag"
		}
	},

	{
		id = "kitty",
		name = "Kätzchen",
		desc = "Schnurrt zufrieden und begleitet dich überall.",
		rarity = "Common",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(255, 170, 80),
			belly = c(255, 236, 210),
			ears = "pointy",
			snout = "cat",
			nose = c(255, 130, 150),
			tail = "thin",
			pattern = "stripes",
			patternColor = c(220, 120, 50)
		}
	},

	{
		id = "bunny",
		name = "Häschen",
		desc = "Hüpft fröhlich durch die Gegend.",
		rarity = "Common",
		kind = "gold",
		move = "hop",
		look = {
			plan = "hop",
			body = c(250, 248, 244),
			belly = WHITE,
			ears = "long",
			earInner = c(255, 170, 190),
			snout = "bunny",
			nose = c(255, 130, 160),
			tail = "puff"
		}
	},

	{
		id = "piglet",
		name = "Ferkel",
		desc = "Liebt Matsch und warme Brutplätze.",
		rarity = "Common",
		kind = "hatch",
		move = "walk",
		look = {
			plan = "quad",
			body = c(255, 176, 196),
			belly = c(255, 206, 218),
			ears = "tiny",
			snout = "pig",
			nose = c(240, 130, 160),
			tail = "curly"
		}
	},

	-- Uncommon (Uncommon Pet Egg)
	{
		id = "fox",
		name = "Fuchs",
		desc = "Schlau genug, um jeden Preis hochzuhandeln.",
		rarity = "Uncommon",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(240, 120, 40),
			belly = WHITE,
			ears = "pointy",
			earInner = INK,
			snout = "fox",
			nose = INK,
			tail = "bushy",
			tailTip = WHITE,
			paws = INK
		}
	},

	{
		id = "raccoon",
		name = "Waschbär",
		desc = "Findet Gold, wo andere nur Müll sehen.",
		rarity = "Uncommon",
		kind = "gold",
		move = "walk",
		look = {
			plan = "quad",
			body = c(140, 140, 150),
			belly = c(210, 210, 214),
			ears = "round",
			snout = "fox",
			nose = INK,
			tail = "ringed",
			pattern = "mask",
			patternColor = c(50, 48, 60)
		}
	},

	{
		id = "hedgehog",
		name = "Igel",
		desc = "Hält die Eier warm – nur nicht kuscheln.",
		rarity = "Uncommon",
		kind = "hatch",
		move = "walk",
		look = {
			plan = "quad",
			body = c(196, 156, 116),
			belly = c(236, 212, 180),
			ears = "tiny",
			snout = "mole",
			nose = INK,
			tail = "none",
			spikes = c(110, 80, 60),
			short = true
		}
	},

	{
		id = "frog",
		name = "Frosch",
		desc = "Quakt nicht, aber hüpft wie ein Profi.",
		rarity = "Uncommon",
		kind = "coins",
		move = "hop",
		look = {
			plan = "hop",
			body = c(110, 210, 90),
			belly = c(220, 246, 170),
			ears = "none",
			snout = "none",
			tail = "none",
			bigEyes = true,
			frog = true
		}
	},

	-- Rare (Rare Pet Egg)
	{
		id = "penguin",
		name = "Pinguin",
		desc = "Watschelt elegant durch jede Kälte.",
		rarity = "Rare",
		kind = "coins",
		move = "waddle",
		look = {
			plan = "bird",
			body = c(44, 46, 64),
			belly = WHITE,
			beak = c(255, 170, 40),
			feet = c(255, 170, 40),
			wings = "flipper"
		}
	},

	{
		id = "wolf",
		name = "Wolf",
		desc = "Heult bei Vollmond – und bei guten Deals.",
		rarity = "Rare",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(150, 160, 180),
			belly = c(230, 234, 240),
			ears = "pointy",
			earInner = c(90, 96, 110),
			snout = "fox",
			nose = INK,
			tail = "bushy",
			tailTip = c(230, 234, 240)
		}
	},

	{
		id = "polarbear",
		name = "Eisbärchen",
		desc = "Ein flauschiger Riese im Mini-Format.",
		rarity = "Rare",
		kind = "gold",
		move = "walk",
		look = {
			plan = "quad",
			body = c(248, 250, 255),
			belly = c(235, 242, 252),
			ears = "round",
			snout = "bear",
			nose = INK,
			tail = "stub",
			chunky = true
		}
	},

	{
		id = "seal",
		name = "Robbe",
		desc = "Schwimmt durch die Luft, als wäre es Wasser.",
		rarity = "Rare",
		kind = "hatch",
		move = "float",
		look = {
			plan = "whale",
			body = c(180, 196, 214),
			belly = c(230, 236, 244),
			fins = c(150, 166, 186),
			snout = "seal",
			nose = INK,
			small = true
		}
	},

	{
		id = "owl",
		name = "Schneeeule",
		desc = "Weise Augen sehen jedes Glück voraus.",
		rarity = "Rare",
		kind = "luck",
		move = "fly",
		look = {
			plan = "bird",
			body = c(246, 248, 252),
			belly = WHITE,
			beak = c(70, 64, 60),
			feet = c(200, 190, 170),
			wings = "feather",
			wingColor = c(220, 226, 236),
			pattern = "spots",
			patternColor = c(120, 130, 150),
			tufts = true
		}
	},

	-- Epic (Epic Pet Egg)
	{
		id = "capygamer",
		name = "Capygamer",
		desc = "Hört jeden Piepton, bevor das nächste Ei schlüpft.",
		rarity = "Epic",
		kind = "hatch",
		move = "walk",
		look = {
			plan = "quad",
			chunky = true,
			short = true,
			body = c(163, 110, 68),
			head = c(179, 128, 80),
			belly = c(211, 166, 115),
			paws = c(109, 72, 50),
			ears = "round",
			snout = "capybara",
			tail = "none",
			noCheeks = true,
			headset = c(82, 226, 217)
		}
	},

	{
		id = "tiger",
		name = "Tiger",
		desc = "Stark, stolz und gestreift.",
		rarity = "Epic",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(255, 150, 40),
			belly = WHITE,
			ears = "round",
			earInner = INK,
			snout = "cat",
			nose = c(255, 120, 140),
			tail = "thin",
			pattern = "stripes",
			patternColor = INK,
			aura = "spark",
			auraColor = c(255, 200, 80)
		}
	},

	{
		id = "panda",
		name = "Panda",
		desc = "Futtert Bambus und bringt Gold.",
		rarity = "Epic",
		kind = "gold",
		move = "walk",
		look = {
			plan = "quad",
			body = WHITE,
			belly = WHITE,
			ears = "round",
			earColor = INK,
			snout = "bear",
			nose = INK,
			tail = "stub",
			pattern = "panda",
			patternColor = INK,
			chunky = true
		}
	},

	{
		id = "monkey",
		name = "Äffchen",
		desc = "Klettert, turnt und brütet mit.",
		rarity = "Epic",
		kind = "hatch",
		move = "walk",
		look = {
			plan = "biped",
			body = c(150, 100, 60),
			belly = c(240, 206, 160),
			ears = "monkey",
			snout = "monkey",
			nose = INK,
			tail = "curly"
		}
	},

	{
		id = "axolotl",
		name = "Axolotl",
		desc = "Lächelt immer. Wirklich immer.",
		rarity = "Epic",
		kind = "luck",
		move = "slither",
		look = {
			plan = "lizard",
			body = c(255, 170, 210),
			belly = c(255, 210, 230),
			gills = c(255, 90, 160),
			tail = "fin",
			aura = "bubble",
			auraColor = c(255, 200, 230)
		}
	},

	-- Legendary (Legendary Pet Egg)
	{
		id = "unicorn",
		name = "Einhorn",
		desc = "Ein Regenbogen auf vier Hufen.",
		rarity = "Legendary",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = WHITE,
			belly = WHITE,
			ears = "pointy",
			earInner = c(255, 190, 220),
			snout = "horse",
			nose = c(255, 190, 220),
			tail = "mane",
			horn = c(255, 214, 90),
			mane = "rainbow",
			tall = true,
			aura = "stars",
			auraColor = c(255, 230, 250),
			glow = c(255, 210, 240)
		}
	},

	{
		id = "dragon",
		name = "Drache",
		desc = "Hütet Gold wie einen Schatz.",
		rarity = "Legendary",
		kind = "gold",
		move = "fly",
		look = {
			plan = "quad",
			body = c(80, 190, 110),
			belly = c(250, 226, 140),
			ears = "horns",
			hornColor = c(250, 236, 200),
			snout = "dragon",
			nose = c(40, 110, 60),
			tail = "spiked",
			wings = "dragon",
			wingColor = c(250, 200, 90),
			spines = c(250, 200, 90),
			aura = "fire",
			auraColor = c(255, 160, 60)
		}
	},

	{
		id = "phoenix",
		name = "Phönix",
		desc = "Brütet mit dem Feuer der Sonne.",
		rarity = "Legendary",
		kind = "hatch",
		move = "fly",
		look = {
			plan = "bird",
			body = c(255, 110, 40),
			belly = c(255, 210, 80),
			beak = c(255, 230, 120),
			feet = c(255, 200, 80),
			wings = "feather",
			wingColor = c(255, 70, 40),
			crest = c(255, 220, 80),
			material = "Neon",
			aura = "fire",
			auraColor = c(255, 140, 40),
			glow = c(255, 140, 40)
		}
	},

	{
		id = "griffin",
		name = "Greif",
		desc = "Halb Adler, halb Löwe, ganz Glückspilz.",
		rarity = "Legendary",
		kind = "luck",
		move = "fly",
		look = {
			plan = "quad",
			body = c(214, 170, 90),
			belly = c(246, 230, 190),
			head = WHITE,
			ears = "tufts",
			snout = "beak",
			beak = c(255, 196, 40),
			tail = "thin",
			wings = "feather",
			wingColor = c(240, 236, 226),
			aura = "spark",
			auraColor = c(255, 230, 140)
		}
	},

	-- Mythic (Mythic Pet Egg)
	{
		id = "kitsune",
		name = "Neunschwanz",
		desc = "Neun Schweife, neunfaches Glück beim Handeln.",
		rarity = "Mythic",
		kind = "coins",
		move = "float",
		look = {
			plan = "quad",
			body = WHITE,
			belly = WHITE,
			ears = "pointy",
			earInner = c(255, 90, 160),
			snout = "fox",
			nose = c(255, 90, 160),
			tail = "nine",
			tailTip = c(255, 120, 200),
			pattern = "marks",
			patternColor = c(255, 70, 140),
			aura = "spark",
			auraColor = c(255, 140, 220),
			glow = c(255, 140, 220)
		}
	},

	{
		id = "icedragon",
		name = "Eisdrache",
		desc = "Sein Atem friert Gold zu Kristallen.",
		rarity = "Mythic",
		kind = "gold",
		move = "fly",
		look = {
			plan = "quad",
			body = c(170, 226, 255),
			belly = c(236, 250, 255),
			ears = "horns",
			hornColor = WHITE,
			snout = "dragon",
			nose = c(90, 160, 220),
			tail = "spiked",
			wings = "dragon",
			wingColor = c(120, 200, 255),
			spines = WHITE,
			material = "Ice",
			aura = "snow",
			auraColor = WHITE,
			glow = c(150, 220, 255)
		}
	},

	{
		id = "skywhale",
		name = "Himmelswal",
		desc = "Schwebt majestätisch über deinem Kopf.",
		rarity = "Mythic",
		kind = "hatch",
		move = "float",
		look = {
			plan = "whale",
			body = c(90, 120, 220),
			belly = c(220, 230, 255),
			fins = c(70, 96, 190),
			snout = "none",
			pattern = "spots",
			patternColor = c(255, 240, 160),
			aura = "stars",
			auraColor = c(220, 220, 255),
			glow = c(150, 170, 255)
		}
	},

	{
		id = "crystaldeer",
		name = "Kristallhirsch",
		desc = "Sein Geweih wächst aus purem Kristall.",
		rarity = "Mythic",
		kind = "luck",
		move = "walk",
		look = {
			plan = "quad",
			body = c(150, 120, 200),
			belly = c(230, 220, 250),
			ears = "pointy",
			snout = "horse",
			nose = INK,
			tail = "stub",
			antlers = c(140, 240, 255),
			tall = true,
			material = "Glass",
			aura = "spark",
			auraColor = c(160, 240, 255),
			glow = c(140, 230, 255)
		}
	},

	-- Secret (Secret Pet Egg)
	{
		id = "cosmiccat",
		name = "Kosmos-Katze",
		desc = "Trägt eine ganze Galaxie im Fell.",
		rarity = "Secret",
		kind = "coins",
		move = "float",
		look = {
			plan = "quad",
			body = c(40, 30, 100),
			belly = c(90, 60, 180),
			ears = "pointy",
			earInner = c(255, 120, 230),
			snout = "cat",
			nose = c(255, 120, 230),
			tail = "thin",
			pattern = "galaxy",
			patternColor = c(255, 250, 220),
			eyes = c(120, 255, 240),
			aura = "stars",
			auraColor = c(220, 200, 255),
			glow = c(170, 120, 255)
		}
	},

	{
		id = "voiddragon",
		name = "Leeren-Drache",
		desc = "Aus dem Nichts geboren, liebt alles, was glänzt.",
		rarity = "Secret",
		kind = "gold",
		move = "fly",
		look = {
			plan = "quad",
			body = c(26, 20, 36),
			belly = c(60, 40, 90),
			ears = "horns",
			hornColor = c(180, 90, 255),
			snout = "dragon",
			nose = c(180, 90, 255),
			tail = "spiked",
			wings = "bat",
			wingColor = c(60, 30, 100),
			spines = c(180, 90, 255),
			eyes = c(200, 120, 255),
			aura = "void",
			auraColor = c(170, 90, 255),
			glow = c(170, 90, 255)
		}
	},

	{
		id = "prismcorn",
		name = "Prisma-Einhorn",
		desc = "Bricht das Licht in reines Glück.",
		rarity = "Secret",
		kind = "luck",
		move = "walk",
		look = {
			plan = "quad",
			body = c(240, 250, 255),
			belly = WHITE,
			ears = "pointy",
			earInner = c(180, 220, 255),
			snout = "horse",
			nose = c(180, 200, 255),
			tail = "mane",
			horn = c(200, 250, 255),
			mane = "rainbow",
			tall = true,
			material = "Glass",
			wings = "feather",
			wingColor = c(220, 240, 255),
			aura = "stars",
			auraColor = WHITE,
			glow = c(220, 240, 255)
		}
	},

	-- Candy-Event (Candy Pet Egg)
	{
		id = "gummybear",
		name = "Gummibär",
		desc = "Wackelt und duftet nach Erdbeere.",
		rarity = "Rare",
		kind = "candy",
		move = "waddle",
		look = {
			plan = "biped",
			body = c(255, 80, 90),
			belly = c(255, 120, 130),
			ears = "round",
			snout = "bear",
			nose = c(200, 40, 60),
			tail = "none",
			material = "Glass",
			glow = c(255, 90, 100)
		}
	},

	{
		id = "chocobunny",
		name = "Schoko-Hase",
		desc = "Aus feinster Vollmilch-Schokolade.",
		rarity = "Rare",
		kind = "candy",
		move = "hop",
		look = {
			plan = "hop",
			body = c(120, 70, 40),
			belly = c(170, 110, 70),
			ears = "long",
			earInner = c(90, 50, 30),
			snout = "bunny",
			nose = c(255, 120, 150),
			tail = "puff",
			bow = c(255, 90, 140)
		}
	},

	{
		id = "cottonsheep",
		name = "Zuckerwatte-Schaf",
		desc = "Flauschig, süß und federleicht.",
		rarity = "Epic",
		kind = "candy",
		move = "walk",
		look = {
			plan = "quad",
			body = c(255, 190, 230),
			belly = c(255, 220, 240),
			head = c(90, 70, 90),
			ears = "floppy",
			earColor = c(90, 70, 90),
			snout = "none",
			tail = "puff",
			wool = c(255, 200, 236),
			aura = "hearts",
			auraColor = c(255, 170, 220)
		}
	},

	{
		id = "lollidragon",
		name = "Lolli-Drache",
		desc = "Spuckt Zuckerperlen statt Feuer.",
		rarity = "Legendary",
		kind = "candy",
		move = "fly",
		look = {
			plan = "quad",
			body = c(255, 120, 190),
			belly = c(255, 236, 160),
			ears = "horns",
			hornColor = c(120, 210, 255),
			snout = "dragon",
			nose = c(200, 70, 140),
			tail = "lolli",
			wings = "dragon",
			wingColor = c(120, 210, 255),
			spines = c(255, 236, 160),
			aura = "spark",
			auraColor = c(255, 200, 240),
			glow = c(255, 150, 210)
		}
	},

	-- Sternschnuppen-Event (Sternen-Ei)
	{
		id = "starbunny",
		name = "Sternen-Hase",
		desc = "Hüpft von Sternschnuppe zu Sternschnuppe.",
		rarity = "Rare",
		kind = "coins",
		move = "hop",
		look = {
			plan = "hop",
			body = c(70, 80, 170),
			belly = c(140, 150, 230),
			ears = "long",
			earInner = c(255, 230, 140),
			snout = "bunny",
			nose = c(255, 230, 140),
			tail = "puff",
			tailTip = c(255, 230, 140),
			pattern = "galaxy",
			patternColor = c(255, 240, 180),
			aura = "stars",
			auraColor = c(255, 240, 180)
		}
	},

	{
		id = "cometcat",
		name = "Kometen-Katze",
		desc = "Ihr Schweif leuchtet wie ein Komet.",
		rarity = "Epic",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(60, 50, 120),
			belly = c(120, 110, 200),
			ears = "pointy",
			earInner = c(255, 220, 120),
			snout = "cat",
			nose = c(255, 220, 120),
			tail = "flame",
			tailTip = c(255, 230, 140),
			eyes = c(255, 240, 160),
			aura = "stars",
			auraColor = c(255, 230, 160),
			glow = c(255, 220, 120)
		}
	},

	{
		id = "nebulaowl",
		name = "Nebel-Eule",
		desc = "Fliegt durch Sternennebel und bringt Ruhe ins Nest.",
		rarity = "Legendary",
		kind = "hatch",
		move = "fly",
		look = {
			plan = "bird",
			body = c(110, 70, 190),
			belly = c(190, 160, 255),
			beak = c(255, 230, 140),
			feet = c(255, 230, 140),
			wings = "feather",
			wingColor = c(80, 50, 160),
			pattern = "galaxy",
			patternColor = WHITE,
			tufts = true,
			eyes = c(150, 255, 240),
			aura = "stars",
			auraColor = c(220, 200, 255),
			glow = c(170, 140, 255)
		}
	},

	-- Goldrausch-Event (Goldrausch-Ei)
	{
		id = "goldmole",
		name = "Gold-Maulwurf",
		desc = "Gräbt schneller, als du gucken kannst.",
		rarity = "Rare",
		kind = "gold",
		move = "walk",
		look = {
			plan = "quad",
			body = c(110, 80, 70),
			belly = c(170, 130, 110),
			ears = "none",
			snout = "mole",
			nose = c(255, 140, 160),
			tail = "stub",
			helmet = c(255, 200, 40),
			short = true
		}
	},

	{
		id = "nuggetdog",
		name = "Nugget-Hund",
		desc = "Ein Hund aus purem Gold. Er bellt sogar golden.",
		rarity = "Epic",
		kind = "gold",
		move = "walk",
		look = {
			plan = "quad",
			body = c(255, 200, 50),
			belly = c(255, 230, 140),
			ears = "floppy",
			earColor = c(220, 160, 30),
			snout = "dog",
			nose = c(140, 90, 20),
			tail = "wag",
			material = "Metal",
			aura = "spark",
			auraColor = c(255, 230, 120),
			glow = c(255, 210, 80)
		}
	},

	{
		id = "mimic",
		name = "Schatz-Mimic",
		desc = "Sieht aus wie eine Truhe. Beißt aber nur aus Liebe.",
		rarity = "Legendary",
		kind = "gold",
		move = "hop",
		look = {
			plan = "chest",
			body = c(150, 90, 40),
			trim = c(255, 200, 40),
			tongue = c(255, 90, 120),
			aura = "spark",
			auraColor = c(255, 220, 90),
			glow = c(255, 200, 60)
		}
	},

	-- Gluecksmond-Event (Mond-Ei)
	{
		id = "moonrabbit",
		name = "Mond-Hase",
		desc = "Wohnt eigentlich auf dem Mond.",
		rarity = "Rare",
		kind = "luck",
		move = "hop",
		look = {
			plan = "hop",
			body = c(240, 236, 255),
			belly = WHITE,
			ears = "long",
			earInner = c(190, 160, 255),
			snout = "bunny",
			nose = c(190, 160, 255),
			tail = "puff",
			moon = c(255, 240, 170),
			aura = "stars",
			auraColor = c(230, 220, 255)
		}
	},

	{
		id = "cloverfox",
		name = "Klee-Fuchs",
		desc = "Vier Blätter auf dem Kopf, viel Glück im Herzen.",
		rarity = "Epic",
		kind = "luck",
		move = "walk",
		look = {
			plan = "quad",
			body = c(90, 200, 110),
			belly = c(220, 250, 210),
			ears = "pointy",
			earInner = c(40, 120, 60),
			snout = "fox",
			nose = INK,
			tail = "bushy",
			tailTip = WHITE,
			clover = c(60, 200, 80),
			aura = "spark",
			auraColor = c(170, 255, 170)
		}
	},

	{
		id = "luckycat",
		name = "Glückskatze",
		desc = "Winkt dir das Glück herbei.",
		rarity = "Legendary",
		kind = "luck",
		move = "waddle",
		look = {
			plan = "biped",
			body = WHITE,
			belly = WHITE,
			ears = "pointy",
			earInner = c(255, 90, 90),
			snout = "cat",
			nose = c(255, 120, 140),
			tail = "thin",
			collar = c(230, 40, 40),
			bell = c(255, 210, 60),
			paw = true,
			pattern = "patches",
			patternColor = c(255, 170, 60),
			aura = "spark",
			auraColor = c(255, 220, 120),
			glow = c(255, 220, 140)
		}
	},

	-- Turbo-Brueten-Event (Lava-Ei)
	{
		id = "lavalizard",
		name = "Lava-Echse",
		desc = "Ihre Wärme lässt Eier schneller schlüpfen.",
		rarity = "Rare",
		kind = "hatch",
		move = "slither",
		look = {
			plan = "lizard",
			body = c(70, 40, 40),
			belly = c(255, 120, 40),
			tail = "long",
			pattern = "cracks",
			patternColor = c(255, 120, 30),
			eyes = c(255, 200, 60),
			aura = "fire",
			auraColor = c(255, 120, 40)
		}
	},

	{
		id = "magmagolem",
		name = "Magma-Golem",
		desc = "Ein Stein-Riese mit glühendem Herzen.",
		rarity = "Epic",
		kind = "hatch",
		move = "waddle",
		look = {
			plan = "biped",
			body = c(70, 60, 64),
			belly = c(255, 110, 30),
			ears = "none",
			snout = "none",
			tail = "none",
			chunky = true,
			pattern = "cracks",
			patternColor = c(255, 120, 30),
			eyes = c(255, 190, 60),
			aura = "fire",
			auraColor = c(255, 120, 40),
			glow = c(255, 110, 30)
		}
	},

	{
		id = "emberdragon",
		name = "Glut-Drache",
		desc = "Brütet Eier mit seinem warmen Atem aus.",
		rarity = "Legendary",
		kind = "hatch",
		move = "fly",
		look = {
			plan = "quad",
			body = c(200, 50, 40),
			belly = c(255, 180, 60),
			ears = "horns",
			hornColor = c(60, 40, 40),
			snout = "dragon",
			nose = c(120, 20, 20),
			tail = "spiked",
			wings = "bat",
			wingColor = c(255, 120, 40),
			spines = c(255, 200, 60),
			aura = "fire",
			auraColor = c(255, 140, 40),
			glow = c(255, 120, 40)
		}
	},

	-- VIP Pet Egg
	{
		id = "royalcorgi",
		name = "Königs-Corgi",
		desc = "Trägt die Krone mit Stolz – und kurzen Beinen.",
		rarity = "Legendary",
		kind = "coins",
		move = "walk",
		look = {
			plan = "quad",
			body = c(240, 160, 80),
			belly = WHITE,
			ears = "pointy",
			earInner = c(255, 220, 200),
			snout = "dog",
			nose = INK,
			tail = "stub",
			short = true,
			crown = c(255, 210, 60),
			cape = c(150, 60, 220),
			aura = "spark",
			auraColor = c(255, 220, 120),
			glow = c(255, 210, 120)
		}
	},

	{
		id = "goldlion",
		name = "Goldlöwe",
		desc = "Der König unter den Goldsuchern.",
		rarity = "Legendary",
		kind = "gold",
		move = "walk",
		look = {
			plan = "quad",
			body = c(255, 196, 80),
			belly = c(255, 230, 170),
			ears = "round",
			snout = "cat",
			nose = c(140, 80, 40),
			tail = "lion",
			mane = "lion",
			maneColor = c(200, 110, 30),
			material = "Metal",
			aura = "spark",
			auraColor = c(255, 230, 120),
			glow = c(255, 200, 80)
		}
	},

	-- Premium Pet Egg
	{
		id = "sapphiredragon",
		name = "Saphir-Drache",
		desc = "Glänzt wie ein Edelstein in der Sonne.",
		rarity = "Mythic",
		kind = "coins",
		move = "fly",
		look = {
			plan = "quad",
			body = c(46, 110, 240),
			belly = c(160, 210, 255),
			ears = "horns",
			hornColor = c(200, 236, 255),
			snout = "dragon",
			nose = c(20, 60, 160),
			tail = "spiked",
			wings = "dragon",
			wingColor = c(120, 190, 255),
			spines = c(200, 236, 255),
			material = "Glass",
			aura = "spark",
			auraColor = c(150, 210, 255),
			glow = c(100, 170, 255)
		}
	},
}

-- Übersetzungsschlüssel automatisch erzeugen -----------------------------------------------
local byId: any = {}
local byRarity: any = {}

for _, name in ipairs(Rarities.Order) do
	byRarity[name] = {}
end

for index, pet in ipairs(PetData.List) do
	local entry: any = pet

	entry.order = index

	-- Automatische Schlüssel anhand der Pet-ID
	entry.nameKey = "data.pets.pet." .. entry.id .. ".name"
	entry.descKey = "data.pets.pet." .. entry.id .. ".desc"

	-- Bonus berechnen
	entry.bonus = bonus(entry.kind, entry.rarity)

	byId[entry.id] = entry
	table.insert(byRarity[entry.rarity], entry.id)
end

PetData.ById = byId
PetData.ByRarity = byRarity

-- Pet anhand der ID abrufen
function PetData.get(id: any): any
	return type(id) == "string" and (PetData.ById :: any)[id] or nil
end

-- Übersetzungsschlüssel für den Namen
function PetData.getName(pet: any): string
	if not pet then
		return ""
	end

	return pet.nameKey
end

-- Übersetzungsschlüssel für die Beschreibung
function PetData.getDescription(pet: any): string
	if not pet then
		return ""
	end

	return pet.descKey
end

-- Bonus als kurzer Text: "+25 % Coins"
function PetData.bonusText(pet: any, long: boolean?): string
	local info = (PetData.Bonuses :: any)[pet.bonus.kind]
	local percent = math.floor(pet.bonus.value * 100 + 0.5)

	if pet.bonus.kind == "hatch" then
		return "−" .. percent .. " % " .. (long and info.label or info.short)
	end

	return "+" .. percent .. " % " .. (long and info.label or info.short)
end

-- Sortierwert: Seltenheit zuerst, dann Bonus
function PetData.score(pet: any): number
	return Rarities.index(pet.rarity) * 1000 + pet.bonus.value * 100
end

return PetData
