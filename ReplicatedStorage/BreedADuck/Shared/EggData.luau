--!strict
-- Zwei Eier-Arten:
--   Hatch = Brut-Eier aus dem Shop, aus ihnen schluepfen Enten.
--   Laid  = Ernte-Eier, die Enten legen und die verkauft werden.
local Rarities = require(script.Parent.Rarities)
local DuckData = require(script.Parent.DuckData)
local MutationData = require(script.Parent.MutationData)

local EggData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Ernte-Eier ------------------------------------------------------------
EggData.Laid = {
	white = {name = "White Egg", rarity = "Common", value = 10, base = c(250, 246, 234)},
	brown = {name = "Brown Egg", rarity = "Common", value = 11, base = c(214, 170, 124), accent = c(186, 138, 96), pattern = "spots"},
	speckled = {name = "Speckled Egg", rarity = "Uncommon", value = 30, base = c(236, 244, 214), accent = c(120, 150, 96), pattern = "spots"},
	mint = {name = "Mint Egg", rarity = "Uncommon", value = 34, base = c(170, 240, 200), accent = c(90, 200, 150), pattern = "band"},
	sky = {name = "Sky Egg", rarity = "Rare", value = 84, base = c(150, 210, 255), accent = c(255, 255, 255), pattern = "spots"},
	rose = {name = "Rose Egg", rarity = "Rare", value = 92, base = c(255, 170, 200), accent = c(255, 100, 150), pattern = "band"},
	ember = {name = "Ember Egg", rarity = "Epic", value = 256, base = c(92, 40, 36), accent = c(255, 170, 40), decor = "lavaSmall", glow = c(255, 120, 40)},
	frost = {name = "Frost Egg", rarity = "Epic", value = 264, base = c(190, 236, 255), material = "Ice", decor = "frost", glow = c(170, 230, 255)},
	storm = {name = "Storm Egg", rarity = "Epic", value = 272, base = c(74, 60, 150), accent = c(255, 232, 70), decor = "bolt", glow = c(255, 232, 90)},
	toxic = {name = "Toxic Egg", rarity = "Epic", value = 288, base = c(120, 80, 170), accent = c(150, 240, 60), decor = "drips", glow = c(150, 255, 70)},





	cactus = {name = "Cactus Egg", rarity = "Epic", value = 300, base = c(92, 168, 46), accent = c(130, 200, 60), decor = "drips", glow = c(92, 168, 46)},
	burger = {name = "Burger Egg", rarity = "Epic", value = 328, base = c(96, 52, 30), accent = c(255, 232, 150), decor = "drips", glow = c(96, 52, 30)},



	golden = {name = "Golden Egg", rarity = "Legendary", value = 800, base = c(255, 200, 40), material = "Metal", glow = c(255, 210, 90)},
	diamond = {name = "Diamond Egg", rarity = "Legendary", value = 1120, base = c(170, 240, 255), material = "Glass", glow = c(120, 230, 255)},
	phoenix = {name = "Phoenix Egg", rarity = "Legendary", value = 1000, base = c(255, 92, 30), accent = c(255, 210, 70), decor = "flame", glow = c(255, 130, 40)},
	abyss = {name = "Abyss Egg", rarity = "Legendary", value = 960, base = c(18, 34, 84), accent = c(60, 255, 230), pattern = "neonspots", glow = c(60, 255, 230)},
	eclipse = {name = "Eclipse Egg", rarity = "Mythic", value = 2700, base = c(24, 20, 36), accent = c(190, 90, 255), pattern = "neonband", glow = c(170, 80, 255)},
	halo = {name = "Halo Egg", rarity = "Mythic", value = 3000, base = c(255, 252, 240), accent = c(255, 220, 90), decor = "halo", glow = c(255, 235, 170)},
	galaxy = {name = "Galaxy Egg", rarity = "Mythic", value = 3400, base = c(44, 28, 110), accent = c(255, 240, 200), decor = "stars", glow = c(170, 110, 255)},
	rainbow = {name = "Rainbow Egg", rarity = "Secret", value = 12800, base = c(255, 255, 255), pattern = "rainbow", glow = c(255, 255, 255)},
	glitch = {name = "Glitch Egg", rarity = "Secret", value = 15200, base = c(20, 20, 26), accent = c(0, 255, 200), decor = "glitch", glow = c(0, 255, 200)},
	signal = {name = "Signal Egg", rarity = "Secret", value = 20200, base = c(56, 52, 92), accent = c(97, 255, 189), pattern = "neonband", glow = c(97, 255, 189)},
	reactor = {name = "Reactor Egg", rarity = "Secret", value = 24000, base = c(64, 65, 85), accent = c(255, 155, 49), pattern = "neonspots", glow = c(255, 155, 49)},
	royal = {name = "Royal Egg", rarity = "Secret", value = 19200, base = c(170, 30, 60), accent = c(255, 200, 50), decor = "miniCrown", glow = c(255, 220, 110)},
	-- (glitched_galaxy entfernt: Glitched ist jetzt eine Mutation, siehe MutationData / EggData.laid)
	flamed_duck = {
		name = "Flamed Duck Egg",
		rarity = "Divine",
		value = 6100,
		base = c(30, 80, 190),
		accent = c(70, 225, 255),
		material = "Glass",
		decor = "azure",
		detail = true,
		glow = c(70, 225, 255)
	},
	sleepy = {
		name = "Sleepy Egg", 
		rarity = "Divine", 
		value = 6200, 
		base = c(212, 120, 255), 
		material = "Metal",
		accent = c(255, 130, 255), 
		decor = "Sparks",
		glow = c(255, 120, 221)
	},
	developer = {
		name = "Developer Egg", 
		rarity = "Divine", 
		value = 6150,
		base = c(255, 255, 255),
		material = "Metal",
		accent = c(255, 255, 255), 
		pattern = "band", 
		glow = c(0, 0, 0)
	},

	myabichan = {
		name = "Myabi-Chan Egg",
		rarity = "Divine",
		value = 6225,
		base = c(30, 120, 134),
		accent = c(236, 190, 70),
		material = "Plastic",
		decor = "fox",
		detail = true,
		glow = c(120, 220, 230)
	},


	banned = {
		name = "Banned Egg",
		rarity = "Divine",
		value = 6300,
		base = c(200, 18, 28),
		accent = c(255, 120, 120),
		pattern = "neonband",
		glow = c(255, 40, 40)
	},

	demon = {
		name = "Demon Egg",
		rarity = "Divine",
		value = 6400,
		base = c(44, 30, 34),
		accent = c(255, 90, 30),
		decor = "demon",
		detail = true,
		glow = c(255, 90, 30)
	},

	hacker = {
		name = "Hacker Egg",
		rarity = "Divine",
		value = 6500,
		base = c(24, 26, 32),
		accent = c(40, 255, 110),
		material = "Metal",
		decor = "hacker",
		detail = true,
		glow = c(40, 255, 110)
	},



	chocolate = {
		name = "Chocolate Egg",
		rarity = "Secret",
		value = 24000,
		base = c(104, 58, 34),
		accent = c(226, 182, 82),
		material = "SmoothPlastic",
		decor = "choco",
		detail = true,
		glow = c(255, 190, 220)
	},





	duckra = {
		name = "Duckra Egg",
		rarity = "Secret",
		value = 24200,
		base = c(255, 196, 40),
		accent = c(255, 244, 190),
		material = "Metal",
		decor = "duckra",
		detail = true,
		glow = c(255, 215, 90)
	},


	ellenchan = {
		name = "Ellen-Chan Egg",
		rarity = "Secret",
		value = 24600,
		base = c(36, 30, 48),
		accent = c(232, 222, 255),
		material = "Plastic",
		decor = "maid",
		detail = true,
		glow = c(228, 40, 100)
	},




	-- EXCLUSIVE

	chocolatecake = {
		name = "Chocolate Cake Egg",
		rarity = "Exclusive",
		value = 50000,
		base = c(255, 226, 140),
		accent = c(255, 232, 140),
		material = "Plastic",
		decor = "drips",
		detail = true,
		glow = c(255, 226, 140)
	},





	hebelnik = {
		name = "Hebelnik Egg", 
		rarity = "Exclusive", 
		value = 51000, 
		base = c(250, 246, 234),
		pattern = "spots", 
		accent = c(220, 220, 220),
		material = "Metal",
		decor = "drips",
		glow = c(255, 255, 255),
		detail = true,
	},







	-- von den exklusiven Candy-Enten
	sugar = {name = "Sugar Egg", rarity = "Rare", value = 96, base = c(255, 190, 222), accent = c(255, 255, 255), pattern = "band"},
	gummy = {name = "Gummy Egg", rarity = "Epic", value = 290, base = c(130, 236, 130), material = "Glass", glow = c(150, 255, 150)},
	swirl = {name = "Swirl Egg", rarity = "Legendary", value = 1080, base = c(255, 120, 190), accent = c(120, 210, 255), pattern = "neonband", glow = c(255, 170, 230)},
	cloud = {name = "Cloud Egg", rarity = "Mythic", value = 3300, base = c(255, 214, 240), accent = c(200, 230, 255), pattern = "spots", glow = c(255, 220, 250)},
}
EggData.LaidOrder = {
	-- COMMON
	"white", "brown", "speckled", "mint", 
	"sky", "rose", "sugar", "ember", 
	"frost", "storm", "toxic", "gummy",
	"golden", "diamond", "phoenix", "abyss", 
	"swirl", "eclipse", "halo", "galaxy", 
	"cloud", "rainbow", "glitch", "royal", 
	"flamed_duck", "sleepy", "vibecoded", "myabichan",
	"banned", "signal", "reactor", "duckra", 
	"chocolate", "hacker", "ellenchan",
	"hebelnik", "demon", "chocolatecake","myabichan",
}
for id, egg in pairs(EggData.Laid) do
	(egg :: any).id = id
end

-- Brut-Eier -------------------------------------------------------------
local function drop(rarity: string, chance: number, ducks: {string}?)
	return {rarity = rarity, chance = chance, ducks = ducks or (DuckData.ByRarity :: any)[rarity]}
end

EggData.Hatch = {
	candy_duck = {name = "Candy Duck Egg", desc = "Aus diesem Ei schlüpft eine der vier Candy-Enten.",
		currency = "candy", cost = 50, eventOnly = "candy", unlockLevel = 1, hatchTime = 90,
		base = c(255, 184, 213), accent = c(120, 224, 201), decor = "candy",
		drops = {
			drop("Rare", 70, {"candy"}), drop("Epic", 24, {"gummy"}),
			drop("Legendary", 5, {"lollipop"}), drop("Mythic", 1, {"cottoncandy"}),
		}},
	basic = {name = "Basic Egg", price = 143, hatchTime = 30, unlockLevel = 1,
		desc = "Der Start jeder Zucht. Meist Common, manchmal eine Überraschung.",
		base = c(255, 222, 84), accent = c(255, 180, 40), decor = "chick",
		drops = {
			drop("Common", 77, {"puddle", "pekin", "mallard", "mud", "simpleduck", "slime", "golem"}),
			drop("Uncommon", 17, {"peach", "clover", "trex"}),
			drop("Rare", 6, {"lavender", "ketchup", "relaxio"}),
		}},
	forest = {name = "Forest Egg", price = 4069, hatchTime = 80, unlockLevel = 1,
		desc = "Riecht nach Moos. Im Wald verstecken sich mächtige Enten.",
		base = c(166, 120, 84), accent = c(70, 176, 74), decor = "vines",
		drops = {
			drop("Common", 54.9, {"mallard", "mud"}),
			drop("Uncommon", 26, {"clover", "acorn", "trex", "reed"}),
			drop("Rare", 13, {"moss", "lavender", "ketchup"}),
			drop("Epic", 5, {"toxic"}),
			drop("Legendary", 0.9, {"phoenix"}),
			drop("Mythic", 0.2, {"eclipse"}),
		}},
	ocean = {name = "Ocean Egg", price = 40690, hatchTime = 180, unlockLevel = 2,
		desc = "Salzig, kühl und voller Tiefsee-Geheimnisse.",
		base = c(60, 170, 240), accent = c(190, 236, 255), pattern = "band", decor = "starfish",
		drops = {
			drop("Common", 25, {"pekin"}),
			drop("Uncommon", 31.6, {"sky", "peach"}),
			drop("Rare", 28, {"tide", "coral", "relaxio"}),
			drop("Epic", 12, {"frost", "thunder"}),
			drop("Legendary", 2.6, {"abyss"}),
			drop("Mythic", 0.8, {"galaxy"}),
		}},
	golden = {name = "Golden Egg", price = 336700, hatchTime = 360, unlockLevel = 3,
		desc = "Reines Gold, hoher Einsatz. Ab hier wird es ernst.",
		base = c(255, 196, 40), accent = c(255, 240, 170), decor = "crown", material = "Metal", glow = c(255, 210, 90),
		drops = {
			drop("Uncommon", 22),
			drop("Rare", 34.45),
			drop("Epic", 28),
			drop("Legendary", 11, {"gold", "diamond"}),
			drop("Mythic", 2.7, {"seraph", "galaxy"}),
			drop("Divine", 1.25),
			drop("Secret", 0.6, {"rainbow"}),
		}},
	mythic = {name = "Mythic Egg", price = 2866500, hatchTime = 650, unlockLevel = 4,
		desc = "Pulsiert leise. Niemand weiß genau, was darin schläft.",
		base = c(70, 30, 44), accent = c(255, 150, 40), decor = "lava", glow = c(255, 90, 60),
		drops = {
			drop("Rare", 22),
			drop("Epic", 32),
			drop("Legendary", 27),
			drop("Mythic", 12),
			drop("Divine", 5),
			drop("Secret", 2, {"alien", "mega", "rainbow"}),
		}},
	divine = {name = "Divine Egg", price = 1280000, hatchTime = 800, unlockLevel = 5,
		desc = "Das seltenste Ei der Insel. Die Legenden nennen einen König.",
		base = c(255, 255, 142), decor = "crown", glow = c(235, 235, 122),
		drops = {
			drop("Epic", 30),
			drop("Legendary", 22),
			drop("Mythic", 23),
			drop("Divine", 20),
			drop("Secret", 5, {"alien", "mega", "rainbow", "glitch", "king"}),
		}},
	secret = {name = "Secret Egg", price = 22522500, hatchTime = 1050, unlockLevel = 5,
		desc = "Das seltenste Ei der Insel. Die Legenden nennen einen König.",
		base = c(40, 24, 90), decor = "planet", glow = c(255, 150, 230),
		drops = {
			drop("Epic", 30),
			drop("Legendary", 27),
			drop("Mythic", 20),
			drop("Divine", 15),
			drop("Secret", 7.5, {"alien", "mega", "rainbow", "glitch", "king"}),
			drop("Secret", 0.5, {"duckra"}),
		}},
}
EggData.HatchOrder = {"basic", "forest", "ocean", "golden", "mythic", "secret", "candy_duck"}

-- Pet Eggs sind ein eigenes System (Shared.PetEggData): aus ihnen kommen Pets, keine Enten,
-- und sie werden mit Goldbarren geknackt statt ausgebruetet. EggData.hatch(id) findet sie trotzdem,
-- damit Namen und 3D-Ansichten (Belohnungen, Shop-Karten) ueberall funktionieren.
local PetEggData = require(script.Parent.PetEggData)
EggData.PetOrder = PetEggData.ShopOrder

-- Zucht-Eier je Seltenheit: gleiche Stufe, eine darunter oder eine darueber.
local LOVE_COLORS = {
	c(255, 196, 214), -- COMMON
	c(186, 240, 190), -- UNCOMMON
	c(170, 214, 255), -- RARE
	c(220, 180, 255), -- EPIC
	c(255, 216, 130), -- LEGENDARY
	c(255, 150, 170), -- MYTHIC
	c(255, 255, 170), -- DIVINE
	c(180, 255, 240), -- SECRET
	c(140, 0, 170), -- EXCLUSIVE
}
-- High-tier breeding eggs use explicit pools so a lower tier cannot bypass Secret odds.
local highTierLoveDrops = {
	Mythic = {
		drop("Epic", 28), 
		drop("Legendary", 37), 
		drop("Mythic", 34.25),
		drop("Divine", 0.75)
	},
	Divine = {
		drop("Legendary", 35.5), 
		drop("Mythic", 30), 
		drop("Divine", 27), 
		drop("Secret", 7.5)
	},
	Secret = {
		drop("Mythic", 50), 
		drop("Divine", 40), 
		drop("Secret", 10)
	},
	Exclusive = {
		drop("Mythic", 35), 
		drop("Divine", 45), 
		drop("Secret", 20)
	}
}
EggData.LoveOrder = {}
for tier, rarity in ipairs(Rarities.Order) do
	local drops = highTierLoveDrops[rarity]
	if not drops then
		drops = {}
		local lower = Rarities.Order[tier - 1]
		local upper = Rarities.Order[tier + 1]
		local sameChance = 100 - (lower and 30 or 0) - (upper and 30 or 0)
		if lower then
			table.insert(drops, drop(lower, 30))
		end
		table.insert(drops, drop(rarity, sameChance))
		if upper then
			table.insert(drops, drop(upper, 30))
		end
	end
	local id = "love_" .. tier
	local hatchEggs: any = EggData.Hatch
	hatchEggs[id] = {
		name = "Love Egg (" .. rarity .. ")", price = 0, hatchTime = 90 + 120 * (tier - 1), unlockLevel = 1,
		desc = "Aus deiner eigenen Zucht. Chance auf die nächste Seltenheit!",
		base = LOVE_COLORS[tier], accent = c(255, 70, 120), decor = "hearts", drops = drops, love = true, tier = tier,
	}
	table.insert(EggData.LoveOrder, id)
end

for id, egg in pairs(EggData.Hatch) do
	(egg :: any).id = id;
	(egg :: any).nameKey = "data.eggs.hatch." .. tostring(id) .. ".name"
end

-- Reihenfolge im Enten-Eier-Inventar: Coin-Eier, Love Eggs (Pet Eggs liegen im Pet-Inventar)
EggData.InventoryOrder = {}
for _, list in ipairs({EggData.HatchOrder, EggData.LoveOrder}) do
	for _, id in ipairs(list) do
		table.insert(EggData.InventoryOrder, id)
	end
end

-- Enten-Ei oder (nur fuer Anzeigen) Pet Egg. Pet Eggs erkennt man an egg.pet == true.
function EggData.hatch(id: string): any
	return (EggData.Hatch :: any)[id] or PetEggData.get(id)
end

-- Nur Enten-Eier (fuer Kauf, Brutkasten und Server-Pruefungen)
function EggData.duckEgg(id: string): any
	return (EggData.Hatch :: any)[id]
end

-- Schluessel eines Ernte-Eis: "sky" oder mit Mutationen "sky@charged,frozen".
-- Der Korb (data.basket) und alle Eier-Anzeigen nutzen diesen Schluessel.
function EggData.laidKey(laidId: string, mutations: any): string
	local key = MutationData.key(mutations)
	if key == "" then
		return laidId
	end
	return laidId .. "@" .. key
end

-- Zerlegt einen Schluessel in Basis-Ei und Mutationsliste
function EggData.splitKey(id: string): (string, {string})
	local legacy = (MutationData.LEGACY_EGGS :: any)[id]
	if legacy then
		return legacy.egg, MutationData.normalize(legacy.mutations)
	end
	local base, list = string.match(id, "^([^@]+)@(.+)$")
	if base then
		return base, MutationData.parse(list)
	end
	return id, {}
end

local derivedLaid: {[string]: any} = {}

-- Ernte-Ei zu einer Id oder einem Mutations-Schluessel. Mutierte Eier sind Kopien des Basis-Eis:
--   value    = Basiswert x Mutations-Multiplikator (wirkt damit auf Coins beim Einsammeln und Verkaufen)
--   mutMult  = der Multiplikator allein (fuer Gold und andere Drops)
--   mutations, baseId = fuer Optik (EggBuilder) und Anzeigen
function EggData.laid(id: string): any
	local direct = (EggData.Laid :: any)[id]
	if direct then
		return direct
	end
	if type(id) ~= "string" then
		return nil
	end
	local hit = derivedLaid[id]
	if hit then
		return hit
	end
	local baseId, mutations = EggData.splitKey(id)
	local base = (EggData.Laid :: any)[baseId]
	if not base or #mutations == 0 then
		return nil
	end
	local multiplier = MutationData.multiplier(mutations)
	local copy = table.clone(base)
	copy.id = EggData.laidKey(baseId, mutations)
	copy.baseId = baseId
	copy.mutations = mutations
	copy.mutMult = multiplier
	copy.value = base.value * multiplier
	derivedLaid[id] = copy
	if copy.id ~= id then
		derivedLaid[copy.id] = copy
	end
	return copy
end

-- Zieht eine Ente aus der Drop-Tabelle eines Brut-Eis.
function EggData.roll(egg: any, rng: Random): string
	local total = 0
	for _, entry in ipairs(egg.drops) do
		total += entry.chance
	end
	local roll = rng:NextNumber() * total
	local chosen = egg.drops[#egg.drops]
	for _, entry in ipairs(egg.drops) do
		roll -= entry.chance
		if roll <= 0 then
			chosen = entry
			break
		end
	end
	return chosen.ducks[rng:NextInteger(1, #chosen.ducks)]
end


-- in EggData.lua, vor "return EggData"
local function prettify(id: string): string
	local words = {}

	for word in string.gmatch(tostring(id), "[^_%s]+") do
		table.insert(words, string.upper(string.sub(word, 1, 1)) .. string.lower(string.sub(word, 2)))
	end

	return table.concat(words, " ")
end

function EggData.fallbackName(id: string): string
	local egg: any = EggData.hatch(id) or EggData.laid(id)

	if egg and egg.name and egg.name ~= "" then
		return egg.name
	end

	return prettify(id)
end




return EggData
