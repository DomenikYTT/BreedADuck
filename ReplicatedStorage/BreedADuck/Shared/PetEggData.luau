--!strict
-- Pet Eggs: ein eigenes System neben den Enten-Eiern. Aus Pet Eggs kommen nur Pets (keine Enten).
-- Pet Eggs bruetet man nicht aus: Man kauft sie und knackt sie sofort mit Goldbarren
-- (PetService + Systems.PetCrack). crackHits = noetige Treffer, die zaehlt der Server.
-- Jede Chancen-Liste ergibt genau 100 %.
local PetData = require(script.Parent.PetData)

local PetEggData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local WHITE = c(255, 255, 255)

local function pets(list: {any}): {any}
	local out = {}
	for _, entry in ipairs(list) do
		table.insert(out, {pet = entry[1], chance = entry[2]})
	end
	return out
end

PetEggData.Eggs = {
	pet_basic = {
		nameKey = "data.petEggs.pet_basic.name",
		descKey = "data.petEggs.pet_basic.desc",
		tier = "Common", currency = "gold", cost = 85, crackHits = 6,
		base = c(196, 236, 180), accent = WHITE, pattern = "spots", paw = c(110, 180, 100),
		pets = pets({{"puppy", 27}, {"kitty", 30}, {"bunny", 22}, {"piglet", 15}, {"fox", 6}})
	},

	pet_uncommon = {
		nameKey = "data.petEggs.pet_uncommon.name",
		descKey = "data.petEggs.pet_uncommon.desc",
		tier = "Uncommon", currency = "gold", cost = 208, crackHits = 7,
		base = c(176, 214, 140), accent = c(110, 160, 70), decor = "vines", paw = c(80, 130, 50),
		pets = pets({{"fox", 27}, {"raccoon", 28}, {"hedgehog", 22}, {"frog", 17}, {"wolf", 6}})
	},

	pet_rare = {
		nameKey = "data.petEggs.pet_rare.name",
		descKey = "data.petEggs.pet_rare.desc",
		tier = "Rare", currency = "gold", cost = 559, crackHits = 8,
		base = c(170, 220, 255), accent = WHITE, decor = "frost", paw = WHITE, glow = c(170, 230, 255),
		pets = pets({{"penguin", 24}, {"wolf", 24}, {"polarbear", 22}, {"seal", 18}, {"owl", 8}, {"tiger", 4}})
	},

	pet_epic = {
		nameKey = "data.petEggs.pet_epic.name",
		descKey = "data.petEggs.pet_epic.desc",
		tier = "Epic", currency = "gold", cost = 1690, crackHits = 10,
		base = c(210, 184, 255), accent = c(170, 110, 255), decor = "gems", paw = c(150, 90, 230), glow = c(200, 160, 255),
		pets = pets({{"tiger", 21}, {"panda", 23}, {"monkey", 18}, {"axolotl", 14}, {"capygamer", 18}, {"unicorn", 6}})
	},

	pet_legendary = {
		nameKey = "data.petEggs.pet_legendary.name",
		descKey = "data.petEggs.pet_legendary.desc",
		tier = "Legendary", currency = "gold", cost = 5616, crackHits = 12,
		base = c(255, 218, 130), accent = WHITE, decor = "wings", paw = c(230, 170, 60), glow = c(255, 220, 120),
		pets = pets({{"unicorn", 27}, {"dragon", 28}, {"phoenix", 22}, {"griffin", 17}, {"kitsune", 6}})
	},

	pet_mythic = {
		nameKey = "data.petEggs.pet_mythic.name",
		descKey = "data.petEggs.pet_mythic.desc",
		tier = "Mythic", currency = "gold", cost = 11934, crackHits = 14,
		base = c(70, 30, 100), accent = c(255, 120, 220), pattern = "neonspots", decor = "halo", paw = c(255, 140, 230), glow = c(255, 120, 220),
		pets = pets({{"kitsune", 27}, {"icedragon", 28}, {"skywhale", 22}, {"crystaldeer", 17}, {"cosmiccat", 6}})
	},

	pet_secret = {
		nameKey = "data.petEggs.pet_secret.name",
		descKey = "data.petEggs.pet_secret.desc",
		tier = "Secret", currency = "gold", cost = 30940, crackHits = 16,
		base = c(20, 20, 30), accent = c(0, 255, 200), decor = "glitch", paw = c(0, 255, 200), glow = c(0, 255, 200),
		pets = pets({{"cosmiccat", 15}, {"voiddragon", 35}, {"prismcorn", 50}})
	},

	-- Event-Eier
	pet_candy = {
		nameKey = "data.petEggs.pet_candy.name",
		descKey = "data.petEggs.pet_candy.desc",
		tier = "Rare", currency = "candy", cost = 16, crackHits = 9, eventOnly = "candy",
		base = c(255, 186, 222), accent = WHITE, decor = "candy", glow = c(255, 170, 220),
		pets = pets({{"gummybear", 32}, {"chocobunny", 34}, {"cottonsheep", 22}, {"lollidragon", 12}})
	},

	pet_star = {
		nameKey = "data.petEggs.pet_star.name",
		descKey = "data.petEggs.pet_star.desc",
		tier = "Epic", currency = "gold", cost = 1261, crackHits = 10, eventOnly = "starfall",
		base = c(40, 44, 120), accent = c(255, 240, 180), decor = "stars", paw = c(255, 240, 180), glow = c(180, 160, 255),
		pets = pets({{"starbunny", 47}, {"cometcat", 37}, {"nebulaowl", 16}})
	},

	pet_goldrush = {
		nameKey = "data.petEggs.pet_goldrush.name",
		descKey = "data.petEggs.pet_goldrush.desc",
		tier = "Epic", currency = "gold", cost = 1261, crackHits = 10, eventOnly = "goldrush",
		base = c(255, 196, 40), accent = c(160, 100, 30), pattern = "band", material = "Metal", decor = "miniCrown", glow = c(255, 210, 90),
		pets = pets({{"goldmole", 47}, {"nuggetdog", 37}, {"mimic", 16}})
	},

	pet_moon = {
		nameKey = "data.petEggs.pet_moon.name",
		descKey = "data.petEggs.pet_moon.desc",
		tier = "Epic", currency = "gold", cost = 1261, crackHits = 10, eventOnly = "luckymoon",
		base = c(120, 96, 210), accent = c(255, 240, 170), decor = "clover", paw = c(255, 240, 170), glow = c(200, 180, 255),
		pets = pets({{"moonrabbit", 47}, {"cloverfox", 37}, {"luckycat", 16}})
	},

	pet_lava = {
		nameKey = "data.petEggs.pet_lava.name",
		descKey = "data.petEggs.pet_lava.desc",
		tier = "Epic", currency = "gold", cost = 1261, crackHits = 10, eventOnly = "turbohatch",
		base = c(70, 30, 30), accent = c(255, 140, 40), decor = "lava", glow = c(255, 90, 40),
		pets = pets({{"lavalizard", 47}, {"magmagolem", 37}, {"emberdragon", 16}})
	},

	-- Besondere Eier
	pet_vip = {
		nameKey = "data.petEggs.pet_vip.name",
		descKey = "data.petEggs.pet_vip.desc",
		tier = "Legendary", currency = "gold", cost = 845, crackHits = 11, vipOnly = true,
		base = c(96, 44, 170), accent = c(255, 200, 60), decor = "vip", glow = c(255, 210, 90),
		pets = pets({{"tiger", 28}, {"panda", 25}, {"royalcorgi", 25}, {"goldlion", 18}, {"kitsune", 4}})
	},

	pet_premium = {
		nameKey = "data.petEggs.pet_premium.name",
		descKey = "data.petEggs.pet_premium.desc",
		tier = "Mythic", currency = "ducklings", cost = 150, crackHits = 12, paidRandom = true,
		base = c(46, 124, 240), accent = c(150, 220, 255), decor = "gems", paw = c(200, 236, 255), glow = c(100, 180, 255), material = "Glass",
		pets = pets({{"unicorn", 26}, {"dragon", 28}, {"crystaldeer", 20}, {"sapphiredragon", 18}, {"prismcorn", 8}})
	},

	pet_lucky = {
		nameKey = "data.petEggs.pet_lucky.name",
		descKey = "data.petEggs.pet_lucky.desc",
		tier = "Epic", currency = "reward", cost = 0, crackHits = 10, rewardOnly = true,
		base = c(150, 236, 150), accent = c(255, 230, 90), decor = "clover", glow = c(170, 255, 150),
		pets = pets({{"owl", 26}, {"axolotl", 28}, {"cloverfox", 24}, {"griffin", 14}, {"luckycat", 8}})
	},
}

-- Im Pet-Laden (Reihenfolge), Event-Eier je Event, Anzeige-Reihenfolge im Inventar
PetEggData.ShopOrder = {"pet_basic", "pet_uncommon", "pet_rare", "pet_epic", "pet_legendary", "pet_mythic", "pet_secret", "pet_vip", "pet_premium"}
PetEggData.EventEggs = {candy = "pet_candy", starfall = "pet_star", goldrush = "pet_goldrush", luckymoon = "pet_moon", turbohatch = "pet_lava"}
PetEggData.EventOrder = {"pet_star", "pet_goldrush", "pet_moon", "pet_lava", "pet_candy"}
PetEggData.AllOrder = {}
for _, list in ipairs({PetEggData.ShopOrder, PetEggData.EventOrder, {"pet_lucky"}}) do
	for _, id in ipairs(list) do
		table.insert(PetEggData.AllOrder, id)
	end
end
-- Diese Ids waren frueher Enten-Eier (Brutkasten) und werden beim Laden ins Pet-Inventar verschoben
PetEggData.LegacyIds = {"pet_basic", "pet_rare", "pet_epic", "pet_legendary", "pet_candy", "pet_lucky", "pet_vip", "pet_premium"}

for id, egg in pairs(PetEggData.Eggs) do
	local entry: any = egg
	entry.id = id
	entry.pet = true
	entry.detail = true
	entry.price = 0
	local total = 0
	for _, drop in ipairs(entry.pets) do
		assert(PetData.get(drop.pet), "PetEggData: unbekanntes Pet " .. tostring(drop.pet) .. " in " .. id)
		total += drop.chance
	end
	if math.abs(total - 100) > 0.001 then
		warn("[PetEggData] Chancen von " .. id .. " ergeben " .. total .. " % statt 100 %")
	end
end

function PetEggData.getName(egg: any): string
	if not egg then
		return ""
	end

	return egg.nameKey or ""
end

function PetEggData.getDescription(egg: any): string
	if not egg then
		return ""
	end

	return egg.descKey or ""
end

function PetEggData.get(id: any): any
	return type(id) == "string" and (PetEggData.Eggs :: any)[id] or nil
end

-- Zieht ein Pet (nur auf dem Server benutzen)
function PetEggData.roll(egg: any, rng: Random): string
	local roll = rng:NextNumber() * 100
	for _, drop in ipairs(egg.pets) do
		roll -= drop.chance
		if roll <= 0 then
			return drop.pet
		end
	end
	return egg.pets[#egg.pets].pet
end

-- Warum ein Ei gerade nicht kaufbar ist (nil = kaufbar). activeEvent/isVip kommen vom Aufrufer.
function PetEggData.lockReason(egg: any, activeEvent: string?, isVip: boolean, paidAllowed: boolean): string?
	if egg.rewardOnly then
		return "data.petEggs.lock.rewardOnly"
	end

	if egg.vipOnly and not isVip then
		return "data.petEggs.lock.vipOnly"
	end

	if egg.eventOnly and activeEvent ~= egg.eventOnly then
		return "data.petEggs.lock.eventOnly"
	end

	if egg.paidRandom and not paidAllowed then
		return "data.petEggs.lock.paidUnavailable"
	end

	return nil
end


local Localization = require(script.Parent.DisplayText)

-- Übersetzter Name eines Pet Eggs (nicht die ID)
function PetEggData.displayName(id: any): string
	local egg: any = PetEggData.get(id)

	if egg and egg.nameKey then
		return Localization.t(egg.nameKey)
	end

	return tostring(id)
end



return PetEggData
