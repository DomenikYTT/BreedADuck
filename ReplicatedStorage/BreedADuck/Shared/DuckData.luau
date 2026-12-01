--!strict
-- Alle Enten: Name, Seltenheit, Wert, Eierproduktion und Aussehen.
local DuckData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local ORANGE = c(255, 140, 40)
local GOLD = c(255, 200, 50)

DuckData.List = {
	-- Common -------------------------------------------------------------
	{id = "puddle", name = "Puddle Duck", rarity = "Common", laid = "white", interval = 12, value = 25,
		desc = "Klein, gelb und wahnsinnig stolz auf ihre erste Pfütze.",
		look = {body = c(255, 214, 64), belly = c(255, 234, 140), head = c(255, 214, 64), wing = c(248, 194, 44), beak = ORANGE, feet = ORANGE}},
	{id = "pekin", name = "Pekin Duck", rarity = "Common", laid = "white", interval = 11, value = 30,
		desc = "Schneeweiß, flauschig und immer gut gelaunt.",
		look = {body = c(250, 248, 240), belly = c(255, 255, 255), head = c(250, 248, 240), wing = c(232, 228, 216), beak = c(255, 170, 60), feet = c(255, 170, 60)}},
	{id = "mallard", name = "Mallard", rarity = "Common", laid = "brown", interval = 13, value = 35,
		desc = "Der Klassiker vom Stadtteich, grüner Kopf inklusive.",
		look = {body = c(150, 122, 96), belly = c(206, 192, 170), head = c(36, 128, 84), wing = c(120, 134, 160), beak = c(250, 196, 50), feet = ORANGE, ring = c(255, 255, 255)}},
	{id = "mud", name = "Muddy Duck", rarity = "Common", laid = "brown", interval = 12, value = 35,
		desc = "Hat heute schon gebadet. Im Schlamm.",
		look = {body = c(140, 98, 66), belly = c(180, 140, 100), head = c(128, 88, 58), wing = c(112, 76, 50), beak = c(230, 150, 70), feet = c(210, 130, 60), spots = c(96, 66, 44)}},
	-- Nach dem Spieler Supersimpleduck: ganz in Schwarz, Fedora, weisse Augen, dunkler Schal
	{id = "simpleduck", name = "Supersimple Duck", rarity = "Common", laid = "white", interval = 12, value = 35,
		desc = "Ganz in Schwarz, mit Hut und Schal. Sagt nie ein Wort, sieht aber alles.",
		look = {body = c(26, 26, 30), belly = c(40, 40, 46), head = c(22, 22, 26), wing = c(34, 34, 40), beak = c(46, 46, 52), feet = c(40, 40, 46),
			eyes = c(236, 236, 244), noCheeks = true, hat = "fedora", hatColor = c(30, 30, 34), scarf = c(24, 44, 66)}},

	{id = "slime", name = "Slime Duck", rarity = "Common", laid = "white", interval = 11, value = 32,
		desc = "Hinterlässt kleine Geleetropfen auf dem Steg.",
		look = {body=c(87,215,101), belly=c(193,251,160), head=c(123,238,122), wing=c(49,182,98), beak=c(244,189,79), feet=c(111,196,90), material="Glass", drips=c(77,201,99)}},
	{id = "golem", name = "Golem Duck", rarity = "Common", laid = "brown", interval = 12, value = 36,
		desc = "Unter ihren bemoosten Steinflügeln bleiben die Eier warm.",
		look = {body=c(112,119,112), belly=c(173,169,141), head=c(145,149,129), wing=c(85,98,84), beak=c(164,132,83), feet=c(110,94,72), spots=c(104,140,75), material="Slate", brows=true}},

	-- Uncommon -----------------------------------------------------------
	{id = "reed", name = "Reed Duck", rarity = "Uncommon", laid = "mint", interval = 12, value = 148,
		desc = "Im Schilf verraten sie nur die zwei wippenden Rohrkolben.",
		look = {body=c(146,155,91), belly=c(233,210,155), head=c(119,142,79), wing=c(104,116,68), beak=c(212,156,69), feet=c(179,128,62), ring=c(236,215,162), hat="reeds", hatColor=c(99,139,65)}},
	{id = "peach", name = "Peach Duck", rarity = "Uncommon", laid = "speckled", interval = 13, value = 120,
		desc = "Riecht ganz leicht nach Sommer.",
		look = {body = c(255, 182, 150), belly = c(255, 216, 192), head = c(255, 182, 150), wing = c(250, 158, 128), beak = c(255, 120, 90), feet = c(255, 120, 90), hat = "flower", hatColor = c(255, 96, 140)}},
	{id = "clover", name = "Clover Duck", rarity = "Uncommon", laid = "mint", interval = 13, value = 130,
		desc = "Bringt angeblich Glück. Die Eier sind jedenfalls Gold wert.",
		look = {body = c(126, 214, 134), belly = c(190, 240, 184), head = c(126, 214, 134), wing = c(92, 190, 112), beak = c(255, 176, 60), feet = c(255, 176, 60), hat = "clover", hatColor = c(52, 168, 84)}},
	{id = "sky", name = "Sky Duck", rarity = "Uncommon", laid = "speckled", interval = 12, value = 140,
		desc = "Starrt gern in die Wolken und vergisst dabei das Laufen.",
		look = {body = c(150, 214, 255), belly = c(214, 240, 255), head = c(150, 214, 255), wing = c(116, 190, 244), beak = c(255, 176, 60), feet = c(255, 176, 60), hat = "sailor", hatColor = c(255, 255, 255)}},
	{id = "acorn", name = "Acorn Duck", rarity = "Uncommon", laid = "mint", interval = 12, value = 150,
		desc = "Trägt ihre Lieblingseichel als Hut. Immer.",
		look = {body = c(206, 150, 90), belly = c(236, 200, 150), head = c(206, 150, 90), wing = c(176, 120, 70), beak = c(255, 160, 60), feet = c(255, 160, 60), hat = "acorn", hatColor = c(120, 80, 46)}},

	-- T-Rex-Ente: im gruenen Dino-Kostuem mit Kristall-Stacheln und Pixel-Sonnenbrille
	{id = "trex", name = "T-Rex Duck", rarity = "Uncommon", laid = "mint", interval = 12, value = 145,
		desc = "RAAAWR! … quak.",
		look = {body = c(26, 74, 36), belly = c(255, 210, 56), head = c(255, 212, 60), wing = c(20, 60, 30), beak = c(255, 132, 30), feet = c(255, 132, 30),
			shades = c(10, 10, 12), pixelShades = true, noCheeks = true, hat = "dino", hatColor = c(26, 74, 36), spikes = c(110, 240, 70)}},

	-- Rare ---------------------------------------------------------------
	{id = "lavender", name = "Lavender Duck", rarity = "Rare", laid = "sky", interval = 12, value = 600,
		desc = "Beruhigt den ganzen Teich mit ihrem Duft.",
		look = {body = c(196, 166, 250), belly = c(226, 208, 255), head = c(196, 166, 250), wing = c(170, 136, 236), beak = c(255, 150, 190), feet = c(255, 150, 190), hat = "bow", hatColor = c(240, 90, 170)}},
	{id = "moss", name = "Moss Duck", rarity = "Rare", laid = "sky", interval = 12, value = 650,
		desc = "Saß so lange still im Wald, dass ihr ein Pilz gewachsen ist.",
		look = {body = c(102, 148, 84), belly = c(160, 196, 120), head = c(102, 148, 84), wing = c(78, 122, 66), beak = c(214, 170, 70), feet = c(214, 170, 70), hat = "mushroom", hatColor = c(232, 70, 70)}},
	{id = "coral", name = "Coral Duck", rarity = "Rare", laid = "rose", interval = 11, value = 700,
		desc = "Lebt am liebsten dort, wo es bunt und salzig ist.",
		look = {body = c(255, 122, 122), belly = c(255, 190, 176), head = c(255, 122, 122), wing = c(240, 92, 104), beak = c(255, 214, 90), feet = c(255, 214, 90), hat = "flower", hatColor = c(255, 236, 110), sparkle = c(255, 180, 180)}},
	{id = "tide", name = "Tide Duck", rarity = "Rare", laid = "rose", interval = 11, value = 750,
		desc = "Reitet die Wellen schon, bevor sie schlüpft.",
		look = {body = c(40, 176, 196), belly = c(150, 236, 232), head = c(40, 176, 196), wing = c(24, 140, 172), beak = c(255, 200, 80), feet = c(255, 200, 80), hat = "crest", hatColor = c(210, 250, 255), sparkle = c(150, 240, 255)}},
	-- Relaxio-Ente: gelbe Ente im lila Kuschel-Hoodie mit Sonnenbrille, total entspannt
	{id = "relaxio", name = "Relaxio Duck", rarity = "Rare", laid = "sky", interval = 12, value = 680,
		desc = "Hat heute schon genug gemacht. Und gestern auch.",
		look = {body = c(22, 82, 120), belly = c(247, 226, 170), head = c(255, 196, 20), wing = c(20, 74, 108),
			beak = c(255, 140, 20), feet = c(240, 215, 160), paws = c(247, 226, 170),
			noCheeks = true, hat = "snorhood", hatColor = c(22, 82, 120)}},
	-- Ketchup-Ente: tomatenrot, Quetschflaschen-Deckel als Hut, Ketchup tropft vom Kopf
	{id = "ketchup", name = "Ketchup Duck", rarity = "Rare", laid = "rose", interval = 11, value = 700,
		desc = "Passt zu allem. Bitte nicht auf Pommes legen.",
		look = {body = c(206, 30, 26), belly = c(236, 70, 56), head = c(206, 30, 26), wing = c(170, 18, 20), beak = c(255, 196, 60), feet = c(255, 196, 60),
			hat = "ketchup", hatColor = c(250, 250, 246), drips = c(128, 4, 10), sparkle = c(255, 120, 100)}},

	-- Epic ---------------------------------------------------------------
	{id = "ember", name = "Ember Duck", rarity = "Epic", laid = "ember", interval = 11, value = 3000,
		desc = "Ihre Federn glimmen. Nicht anfassen.",
		look = {body = c(232, 70, 40), belly = c(255, 160, 60), head = c(232, 70, 40), wing = c(190, 44, 30), beak = c(255, 214, 90), feet = c(255, 214, 90), hat = "flame", hatColor = c(255, 150, 30), glow = c(255, 110, 40), aura = "fire"}},
	{id = "frost", name = "Frost Duck", rarity = "Epic", laid = "frost", interval = 11, value = 3200,
		desc = "Wo sie hinwatschelt, gefriert die Pfütze.",
		look = {body = c(170, 226, 255), belly = c(234, 250, 255), head = c(170, 226, 255), wing = c(130, 200, 250), beak = c(120, 190, 250), feet = c(120, 190, 250), hat = "crystals", hatColor = c(200, 245, 255), glow = c(150, 225, 255), aura = "snow", material = "Ice"}},
	{id = "thunder", name = "Thunder Duck", rarity = "Epic", laid = "storm", interval = 10, value = 3400,
		desc = "Ihr Quaken kommt immer ein paar Sekunden später an.",
		look = {body = c(74, 60, 150), belly = c(120, 100, 200), head = c(74, 60, 150), wing = c(58, 44, 124), beak = c(255, 226, 70), feet = c(255, 226, 70), hat = "bolt", hatColor = c(255, 232, 70), glow = c(255, 232, 90), aura = "spark"}},
	{id = "toxic", name = "Toxic Duck", rarity = "Epic", laid = "toxic", interval = 10, value = 3600,
		desc = "Hat im Forschungsteich gebadet und findet das super.",
		look = {body = c(150, 240, 60), belly = c(214, 255, 130), head = c(150, 240, 60), wing = c(110, 206, 44), beak = c(180, 90, 240), feet = c(180, 90, 240), hat = "antennae", hatColor = c(180, 90, 240), glow = c(150, 255, 70), aura = "bubble"}},

	{id = "cactus", name = "Cactus Duck", rarity = "Epic", laid = "mint", interval = 12, value = 4000,
		desc = "Sieht stachelig aus, ist aber ganz weich im Herzen.",
		look = {body = c(92, 168, 46), belly = c(110, 185, 55), head = c(100, 178, 50), wing = c(130, 200, 60), tailColor = c(82, 150, 40),
			beak = ORANGE, feet = ORANGE, hat = "cactusflower", hatColor = c(255, 90, 160), cactus = true}},

	{id = "burger", name = "Burger Duck", rarity = "Epic", laid = "rose", interval = 11, value = 4500,
		desc = "Mit allem. Auch mit Schnabel.",
		look = {body = c(96, 52, 30), belly = c(236, 152, 52), head = c(255, 232, 150), wing = c(236, 152, 52), tailColor = c(236, 152, 52),
			beak = ORANGE, feet = ORANGE, noChest = true, hat = "burgerbun", hatColor = c(240, 160, 56), burger = true}},

	-- Legendary ----------------------------------------------------------
	{id = "gold", name = "Golden Duck", rarity = "Legendary", laid = "golden", interval = 10, value = 20000, size = 1.1,
		desc = "Die Legende stimmt: Sie legt wirklich goldene Eier.",
		look = {body = c(255, 200, 40), belly = c(255, 226, 110), head = c(255, 200, 40), wing = c(240, 170, 20), beak = c(255, 240, 180), feet = c(255, 240, 180), hat = "crown", hatColor = GOLD, glow = c(255, 210, 90), aura = "sparkle", material = "Metal"}},
	{id = "diamond", name = "Diamond Duck", rarity = "Legendary", laid = "diamond", interval = 10, value = 24000, size = 1.1,
		desc = "Unter Druck entstanden. Gelassen wie nie.",
		look = {body = c(170, 240, 255), belly = c(230, 252, 255), head = c(170, 240, 255), wing = c(130, 220, 250), beak = c(255, 255, 255), feet = c(200, 240, 255), hat = "crystals", hatColor = c(120, 230, 255), glow = c(120, 230, 255), aura = "sparkle", material = "Glass"}},
	{id = "phoenix", name = "Phoenix Duck", rarity = "Legendary", laid = "phoenix", interval = 9, value = 26000, size = 1.15,
		desc = "Steigt aus der Asche auf und will sofort Frühstück.",
		look = {body = c(255, 92, 30), belly = c(255, 200, 70), head = c(255, 120, 30), wing = c(255, 60, 40), beak = c(255, 226, 110), feet = c(255, 226, 110), hat = "flame", hatColor = c(255, 210, 70), glow = c(255, 130, 40), aura = "fire", neonWings = true, bigTail = true}},
	{id = "abyss", name = "Abyss Duck", rarity = "Legendary", laid = "abyss", interval = 9, value = 28000, size = 1.1,
		desc = "Niemand weiß, wie tief sie tauchen kann. Sie auch nicht.",
		look = {body = c(18, 34, 84), belly = c(30, 70, 130), head = c(18, 34, 84), wing = c(12, 24, 66), beak = c(40, 220, 210), feet = c(40, 220, 210), hat = "lure", hatColor = c(60, 255, 230), glow = c(60, 255, 230), aura = "sparkle", neonSpots = c(60, 255, 230)}},

	-- Mythic -------------------------------------------------------------
	{id = "eclipse", name = "Eclipse Duck", rarity = "Mythic", laid = "eclipse", interval = 9, value = 150000, size = 1.2,
		desc = "Wenn sie die Flügel ausbreitet, wird es kurz Nacht.",
		look = {body = c(24, 20, 36), belly = c(50, 36, 74), head = c(24, 20, 36), wing = c(16, 14, 26), beak = c(190, 90, 255), feet = c(190, 90, 255), hat = "horns", hatColor = c(190, 90, 255), glow = c(170, 80, 255), aura = "void", neonWings = false}},
	{id = "seraph", name = "Seraph Duck", rarity = "Mythic", laid = "halo", interval = 8, value = 170000, size = 1.2,
		desc = "Schwebt knapp über dem Boden. Aus Prinzip.",
		look = {body = c(255, 252, 240), belly = c(255, 255, 255), head = c(255, 252, 240), wing = c(255, 240, 200), beak = c(255, 210, 90), feet = c(255, 210, 90), hat = "halo", hatColor = c(255, 220, 90), glow = c(255, 235, 170), aura = "sparkle", extraWings = true, hover = 0.8}},
	{id = "galaxy", name = "Galaxy Duck", rarity = "Mythic", laid = "galaxy", interval = 8, value = 190000, size = 1.2,
		desc = "Hat ein ganzes Sternensystem im Gefieder.",
		look = {body = c(44, 28, 110), belly = c(84, 48, 170), head = c(44, 28, 110), wing = c(30, 20, 84), beak = c(255, 130, 220), feet = c(255, 130, 220), hat = "orbit", hatColor = c(255, 210, 120), glow = c(170, 110, 255), aura = "stars", neonSpots = c(255, 240, 200)}},

	-- Secret -------------------------------------------------------------
	{id = "alien", name = "Alien Duck", rarity = "Secret", laid = "signal", interval = 7, value = 3100000, size = 1.15,
		desc = "Drei Sonden kreisen um sie. Ihr nächstes Ei sendet schon ein Signal.",
		look = {body=c(69,69,110), belly=c(129,238,192), head=c(148,221,147), wing=c(78,66,132), beak=c(118,103,150), feet=c(88,76,128), eyes=c(39,19,65), hat="saucer", hatColor=c(99,255,202), glow=c(109,247,199), hover=0.55, noCheeks=true}},
	{id = "mega", name = "Mega Duck", rarity = "Secret", laid = "reactor", interval = 8, value = 3400000, size = 1.38,
		desc = "Selbst im Nebel sieht man die Glutstreifen auf ihren Schulterplatten.",
		look = {body=c(50,53,73), belly=c(190,123,60), head=c(77,82,103), wing=c(50,51,66), beak=c(239,161,65), feet=c(107,83,65), armor=c(119,128,157), glow=c(255,146,46), eyes=c(255,180,67), cape=c(126,44,40), material="Metal", brows=true, noCheeks=true}},
	{id = "rainbow", name = "Rainbow Duck", rarity = "Secret", laid = "rainbow", interval = 8, value = 1500000, size = 1.25,
		desc = "Am Ende des Regenbogens liegt kein Gold. Sondern sie.",
		look = {body = c(255, 90, 120), belly = c(255, 230, 160), head = c(255, 90, 120), wing = c(120, 200, 255), beak = c(255, 220, 90), feet = c(255, 220, 90), hat = "halo", hatColor = c(255, 255, 255), glow = c(255, 255, 255), aura = "sparkle", fx = "rainbow"}},
	{id = "glitch", name = "Glitch Duck", rarity = "Secret", laid = "glitch", interval = 7, value = 2000000, size = 1.25,
		desc = "D̷i̷e̷s̷e̷ Ente sollte es eigentlich nicht geben.",
		look = {body = c(20, 20, 26), belly = c(255, 0, 170), head = c(20, 20, 26), wing = c(0, 240, 255), beak = c(255, 0, 170), feet = c(0, 240, 255), hat = "antennae", hatColor = c(0, 255, 160), glow = c(0, 255, 200), aura = "spark", fx = "glitch"}},	


	{id = "king", name = "King Quack", rarity = "Secret", laid = "royal", interval = 7, value = 3000000, size = 1.45,
		desc = "Herrscher aller Teiche. Bitte nicht in die Augen schauen.",
		look = {body = c(255, 226, 90), belly = c(255, 246, 190), head = c(255, 226, 90), wing = c(170, 30, 60), beak = c(255, 150, 40), feet = c(255, 150, 40), hat = "bigcrown", hatColor = GOLD, glow = c(255, 220, 110), aura = "sparkle", cape = c(170, 30, 60), material = "Metal"}},

	{
		id = "duckra",
		name = "Duckra",
		rarity = "Secret",
		laid = "duckra",
		interval = 6,
		value = 3600000,
		size = 1.5,
		exclusive = true,
		source = "Secret Egg",
		desc = "Inspiriert von einem echten Rapper.",
		look = {
			body = c(26, 26, 30),
			belly = c(18, 18, 22),
			head = c(255, 200, 20),
			wing = c(38, 38, 44),
			tailColor = c(255, 196, 20),
			beak = c(255, 130, 20),
			feet = c(240, 240, 244),
			shades = c(12, 12, 16),
			pixelShades = true,
			pixelShadesColor = c(150, 150, 158),
			noCheeks = true,
			hat = "backcap",
			hatColor = c(22, 22, 26),
			rapper = true,
			glow = c(255, 215, 90),
			aura = "sparkle",
		}
	},


	{id = "chocolate", name = "Chocolate Duck", rarity = "Secret", laid = "chocolate", interval = 10, value = 3200000,
		desc = "Halb ausgepackt und doppelt süß. Schmilzt bei Aufregung, bleibt deshalb immer cool.",
		look = {body = c(104, 58, 34), belly = c(150, 92, 56), head = c(128, 72, 42), wing = c(92, 50, 30), tailColor = c(104, 58, 34),
			beak = c(255, 176, 90), feet = c(255, 176, 90), material = "SmoothPlastic",
			hat = "chocotop", hatColor = c(146, 84, 50), chocolate = true,
			glow = c(255, 190, 220), aura = "sugar"}},


	-- DIVINE ----------------------------------------------------------------------------
	-- Die "Glitched Relaxio Duck" gibt es nicht mehr als eigene Ente: Das ist jetzt die Relaxio Duck
	-- mit der Mutation "Glitched" (siehe MutationData). Alte Besitzer werden beim Laden umgestellt.
	{
		id = "chilogia",
		name = "Chi-Logia Duck",
		rarity = "Divine",
		laid = "flamed_duck",
		interval = 10,
		value = 22000,
		size = 1.2,
		desc = "Ihr blaues Kristallfeuer brennt, ohne etwas zu verbrennen. Außer Pfützen.",
		look = {
			body = c(24, 62, 170),
			belly = c(70, 176, 232),
			head = c(36, 98, 214),
			wing = c(20, 52, 150),
			tailColor = c(24, 62, 170),
			beak = c(255, 176, 40),
			feet = c(255, 176, 40),
			noCheeks = true,
			material = "Glass",
			hat = "azurecrest",
			hatColor = c(30, 84, 200),
			azure = true,
			glow = c(70, 225, 255),
			aura = "fire",
		}
	},

	{
		id = "developer",
		name = "Developer Duck",
		rarity = "Divine",
		laid = "developer",
		interval = 10,
		value = 22500,
		size = 1.1,
		desc = "Coded gerne....",
		look = {
			body = c(22, 22, 28),
			belly = c(16, 16, 22),
			head = c(255, 196, 20),
			wing = c(26, 26, 34),
			tailColor = c(255, 196, 20),
			beak = c(255, 120, 20),
			feet = c(255, 110, 20),
			shades = c(10, 10, 12),
			pixelShades = true,
			noCheeks = true,
			hat = "devcap",
			hatColor = c(18, 18, 24),
			devHoodie = true,
			glow = c(0, 220, 255),
			aura = "spark",
		}
	},



	{
		id = "myabichan",
		name = "Myabi-Chan Duck",
		rarity = "Divine",
		laid = "myabichan",
		interval = 9,
		value = 22750,
		size = 1.1,
		desc = "Lächelt höflich. Ihr Schwanz verrät, was sie wirklich denkt.",
		look = {
			body = c(24, 98, 110),
			belly = c(242, 238, 238),
			head = c(252, 246, 242),
			wing = c(28, 112, 124),
			tailColor = c(30, 52, 62),
			beak = c(255, 140, 20),
			feet = c(255, 120, 20),
			noCheeks = true,
			hat = "foxhair",
			hatColor = c(22, 54, 60),
			myabi = true,
			foxTail = true,
		}
	},




	{
		id = "xatolex",
		name = "Xatolex's Duck",
		rarity = "Divine",
		laid = "sleepy", -- ggf. durch deine Divine-Eiersorte ersetzen
		interval = 10,
		value = 23000,
		size = 1.1,
		desc = "Schläft Häufig",
		look = {
			body = c(244, 98, 138),
			belly = c(240, 214, 168),
			head = c(255, 196, 20),
			wing = c(226, 84, 122),
			beak = c(255, 140, 20),
			feet = c(250, 132, 30),
			noCheeks = true,
			hat = "slowhood",
			hatColor = c(244, 98, 138),
			slowTail = true,
			sleepy = true,
		}
	},
	{
		id = "banned",
		name = "Banned Duck",
		rarity = "Divine",
		laid = "banned",
		interval = 10,
		value = 260000,
		size = 1.5,
		desc = "Diese Ente Sollte eigentlich gebannt sein.",
		look = {
			body = c(20, 20, 24),
			belly = c(16, 16, 20),
			head = c(255, 196, 20),
			wing = c(24, 24, 30),
			tailColor = c(255, 196, 20),
			beak = c(255, 120, 20),
			feet = c(255, 110, 20),
			shades = c(10, 10, 12),
			pixelShades = true,
			pixelShadesColor = c(255, 40, 40),
			noCheeks = true,
			smallerChest = true,
			hat = "bancap",
			hatColor = c(18, 18, 22),
			banned = true,
			glow = c(255, 30, 30),
			aura = "spark",
		}
	},

	{
		id = "demon",
		name = "Demon Duck",
		rarity = "Divine",
		laid = "demon",
		interval = 9,
		value = 270000,
		size = 2.0,
		desc = "Hat mit dem Teufel verhandelt. Der hat verloren.",
		look = {
			body = c(44, 32, 36),
			belly = c(64, 36, 34),
			head = c(255, 236, 180),
			wing = c(58, 40, 44),
			tailColor = c(52, 36, 40),
			beak = c(255, 150, 30),
			feet = c(52, 36, 40),
			hat = "demonhood",
			hatColor = c(48, 34, 38),
			demon = true,
			glow = c(255, 90, 30),
			aura = "fire",
		}
	},

	{
		id = "hacker",
		name = "Hacker Duck",
		rarity = "Divine",
		laid = "hacker",
		interval = 9,
		value = 275000,
		size = 1.25,
		desc = "Schreibt nachts Code und gibt nie zu, dass sie es war.",
		look = {
			body = c(24, 26, 32),
			belly = c(18, 20, 26),
			head = c(255, 204, 20),
			wing = c(28, 30, 38),
			tailColor = c(255, 204, 20),
			beak = c(255, 120, 20),
			feet = c(255, 110, 20),
			noCheeks = true,
			hat = "hackerhood",
			hatColor = c(24, 26, 32),
			hacker = true,
			glow = c(40, 255, 110),
			aura = "spark",
		}
	},

	{
		id = "ellenchan",
		name = "Ellen-Chan Duck",
		rarity = "Secret",
		laid = "ellenchan",
		interval = 9,
		value = 280000,
		desc = "Dient mit Stil. Der Lutscher ist Trinkgeld.",
		look = {
			body = c(34, 28, 44),
			belly = c(228, 216, 250),
			head = c(255, 236, 232),
			wing = c(40, 32, 54),
			tailColor = c(72, 64, 104),
			beak = c(255, 140, 20),
			feet = c(255, 120, 20),
			hat = "maidhair",
			hatColor = c(34, 28, 44),
			maid = true,
			sharkTail = true,
			lollipop = true,
		}
	},	


	-- EXCLUSIVE

	{
		id = "chocolatecake", 
		name = "Chocolate Cake Duck", 
		rarity = "Exclusive", 
		laid = "chocolatecake",
		interval = 10, 
		value = 4500000,
		desc = "Stück für Stück ein Genuss. Die Kirsche ist nicht verhandelbar.",
		look = {
			body = c(255, 226, 140),
			belly = c(255, 226, 140),
			head = c(255, 232, 150), 
			wing = c(98, 50, 26),
			tailColor = c(255, 250, 240),
			beak = ORANGE, 
			feet = ORANGE,
			noChest = true, 
			hat = "cakecream",
			hatColor = c(104, 54, 28), 
			cake = true
		}
	},






	{
		id = "hebelnik",
		name = "Hebelnik Duck", 
		rarity = "Exclusive", 
		laid = "hebelnik", 
		interval = 8, 
		value = 4600000,
		desc = "Zieh den Hebel. Was soll schon passieren?",
		look = {
			body = c(255, 208, 40),
			belly = c(255, 226, 90), 
			head = c(255, 208, 40), 
			wing = c(248, 190, 30), 
			beak = c(255, 120, 20), feet = c(255, 120, 20),
			noCheeks = true, lever = true
		}
	},






	-- Exklusiv (schluepfen nie aus normalen Eiern, exclusive = true) ----------------------
	{id = "candy", name = "Candy Duck", rarity = "Rare", laid = "sugar", interval = 11, value = 900, exclusive = true, source = "Candy-Event",
		desc = "Riecht nach Zuckerwatte und quakt in Rosa.",
		look = {body = c(255, 150, 204), belly = c(255, 236, 246), head = c(255, 150, 204), wing = c(255, 108, 172), beak = c(255, 206, 90), feet = c(255, 206, 90), hat = "lollipop", hatColor = c(255, 70, 150), sparkle = c(255, 206, 236)}},
	{id = "gummy", name = "Gummy Duck", rarity = "Epic", laid = "gummy", interval = 10, value = 4000, exclusive = true, source = "Candy-Event",
		desc = "Wabbelt bei jedem Schritt. Schmeckt nach Apfel.",
		look = {body = c(110, 226, 120), belly = c(196, 255, 190), head = c(110, 226, 120), wing = c(80, 200, 96), beak = c(255, 110, 150), feet = c(255, 110, 150), hat = "gumdrop", hatColor = c(255, 80, 120), glow = c(150, 255, 150), aura = "bubble", material = "Glass"}},
	{id = "lollipop", name = "Lollipop Duck", rarity = "Legendary", laid = "swirl", interval = 9, value = 30000, size = 1.1, exclusive = true, source = "Candy-Event",
		desc = "Trägt den größten Lutscher der Insel. Teilen? Niemals.",
		look = {body = c(255, 120, 186), belly = c(255, 255, 255), head = c(120, 200, 255), wing = c(176, 120, 255), beak = c(255, 222, 90), feet = c(255, 222, 90), hat = "lollipop", hatColor = c(255, 200, 50), glow = c(255, 176, 226), aura = "sparkle"}},
	{id = "cottoncandy", name = "Cotton Candy Duck", rarity = "Mythic", laid = "cloud", interval = 8, value = 200000, size = 1.2, exclusive = true, source = "50 Candy-Enten",
		desc = "Leicht wie eine Wolke. Löst sich im Regen ein bisschen auf.",
		look = {body = c(255, 196, 230), belly = c(210, 236, 255), head = c(196, 222, 255), wing = c(255, 170, 222), beak = c(255, 232, 150), feet = c(255, 232, 150), hat = "cloud", hatColor = c(255, 236, 248), glow = c(255, 206, 242), aura = "stars", hover = 0.6}},
	{id = "vipduck", name = "VIP Duck", rarity = "Legendary", laid = "golden", interval = 9, value = 32000, size = 1.15, exclusive = true, source = "VIP",
		desc = "Kommt nur mit Einladung. Und mit Krone.",
		look = {body = c(112, 60, 204), belly = c(255, 214, 96), head = c(112, 60, 204), wing = c(70, 34, 140), beak = c(255, 200, 60), feet = c(255, 200, 60), hat = "crown", hatColor = GOLD, glow = c(255, 210, 90), aura = "sparkle", cape = c(34, 20, 60)}},
	{id = "sapphire", name = "Sapphire Duck", rarity = "Legendary", laid = "diamond", interval = 9, value = 30000, size = 1.1, exclusive = true, source = "Ducklings-Shop",
		desc = "Funkelt blau wie ein Smaragd – genau wie Ducklings.",
		look = {body = c(44, 124, 255), belly = c(150, 210, 255), head = c(44, 124, 255), wing = c(24, 84, 214), beak = c(255, 230, 140), feet = c(255, 230, 140), hat = "gem", hatColor = c(110, 196, 255), glow = c(90, 170, 255), aura = "sparkle", material = "Glass"}},
	{id = "sunny", name = "Sunny Duck", rarity = "Epic", laid = "ember", interval = 10, value = 4200, exclusive = true, source = "Login-Tag 7",
		desc = "Wer jeden Tag vorbeischaut, bekommt ein bisschen Sonne.",
		look = {body = c(255, 198, 44), belly = c(255, 240, 170), head = c(255, 176, 32), wing = c(255, 142, 32), beak = c(255, 112, 40), feet = c(255, 112, 40), hat = "sun", hatColor = c(255, 222, 80), glow = c(255, 210, 90), aura = "sparkle"}},
}

local byId: any = {}
local byRarity: any = {}
local collection: any = {}
for order, duck: any in ipairs(DuckData.List) do
	duck.order = order
	byId[duck.id] = duck
	collection[duck.rarity] = collection[duck.rarity] or {}
	table.insert(collection[duck.rarity], duck.id)
	-- Exklusive Enten kommen nicht in die Zufallstabellen der normalen Eier
	if not duck.exclusive then
		byRarity[duck.rarity] = byRarity[duck.rarity] or {}
		table.insert(byRarity[duck.rarity], duck.id)
	end
end
DuckData.ById = byId
DuckData.ByRarity = byRarity
-- Alle Enten je Seltenheit (Sammlung, Admin)
DuckData.Collection = collection

-- Entfernte Enten-Ids -> Ente, durch die sie ersetzt werden (Sicherheitsnetz, falls ein alter
-- Datensatz noch nicht migriert wurde; die Mutation selbst setzt MutationData.migrateData).
-- Wird aus MutationData.LEGACY_DUCKS erzeugt: neue alte Ids nur dort eintragen.
DuckData.Legacy = {}
for oldId, legacy in pairs(require(script.Parent.MutationData).LEGACY_DUCKS :: any) do
	(DuckData.Legacy :: any)[oldId] = legacy.duck
end

function DuckData.get(id: string): any
	local legacy = (DuckData.Legacy :: any)[id]
	if legacy then
		id = legacy
	end
	return (DuckData.ById :: any)[id]
end

return DuckData