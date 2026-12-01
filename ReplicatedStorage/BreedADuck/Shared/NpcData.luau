--!strict
-- Bots im Hub: Name, Rolle, Akzentfarbe und was sie sagen (Begruessung, Tipps, Reaktionen).
local NpcData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

NpcData.ById = {
	henni = {
		name = "Henni", role = "Eier-Laden", color = c(255, 160, 60), action = "open:EggShop",
		greet = {"Hallöchen! Frische Brut-Eier gefällig?", "Na, Züchter! Schau dir meine Eier an!", "Willkommen im Eier-Laden!"},
		idle = {
			"Das Forest Egg riecht nach Moos – und nach seltenen Enten.",
			"Teurere Eier haben bessere Chancen auf Legendäre!",
			"Brutplätze sind knapp. Erweitere deinen Hof für mehr!",
			"Psst… im Ocean Egg schläft manchmal eine Galaxy Duck.",
		},
		interact = {"Such dir was Schönes aus!", "Die Eier sind heute besonders warm!"},
		bought = {"Gute Wahl! Viel Glück beim Brüten!", "Ein Prachtstück! Pass gut drauf auf."},
	},
	mia = {
		name = "Mia", role = "Werkstatt", color = c(54, 186, 186), action = "open:UpgradeShop",
		greet = {"Hey! Brauchst du ein Upgrade?", "Willkommen in der Werkstatt!"},
		idle = {
			"Mit Lege-Upgrades legen deine Enten schneller.",
			"Upgrades zahlen sich langfristig immer aus!",
			"Ich schraube gerade an einem neuen Brutplatz …",
			"Ein größerer Hof heißt mehr Enten und mehr Brutplätze.",
		},
		interact = {"Was darf ich für dich verbessern?", "Zeig mal, was du hast!"},
		upgraded = {"Läuft wie geschmiert!", "Frisch geölt und einsatzbereit!"},
	},
	federkiel = {
		name = "Prof. Federkiel", role = "Museum", color = c(176, 140, 236), action = "open:Collection",
		greet = {"Ah, ein Besucher! Willkommen im Museum.", "Faszinierend – ein echter Entenforscher!"},
		idle = {
			"Jede neue Ente landet in deiner Sammlung.",
			"Glänzende Enten sind extrem selten – zwei Prozent!",
			"Die Secret-Enten … kaum jemand hat sie alle gesehen.",
			"Hast du schon die Rainbow Duck entdeckt?",
		},
		interact = {"Lass uns deine Sammlung bestaunen!", "Für die Wissenschaft!"},
	},
	bruno = {
		name = "Coach Bruno", role = "Ruhmeshalle", color = c(226, 72, 80), action = "open:Achievements",
		greet = {"Auf geht's, Champion!", "Hey Sportsfreund! Bereit für Rekorde?"},
		idle = {
			"Jeder Erfolg bringt Coins! Hol sie dir!",
			"Disziplin! Jeden Tag Eier sammeln!",
			"Nur die Besten schaffen eine Mythic-Ente.",
			"Ausdauer schlägt Glück. Meistens.",
		},
		interact = {"Zeig mir deine Medaillen!", "Weiter so, Champ!"},
	},
	kurt = {
		name = "Opa Kurt", role = "Eier-Markt", color = c(86, 180, 100), action = "sell",
		greet = {"Moin! Eier zu verkaufen?", "Na, was bringste mir heute?"},
		idle = {
			"Seltene Eier bringen ein Vermögen!",
			"Erst sammeln, dann verkaufen – so einfach.",
			"Früher hab ich Eier noch mit dem Handkarren gefahren …",
			"Goldene Eier? Die kaufe ich dir sofort ab!",
		},
		interact = {"Her damit, ich zahl gut!", "Mal sehen, was du hast …"},
		sold = {"Hervorragend! Gutes Geschäft!", "Danke! Komm bald wieder!", "Na bitte, das klimpert!"},
	},
	paul = {
		name = "Postbote Paul", role = "Tagesbonus", color = c(244, 98, 112), action = "open:Daily",
		greet = {"Post für dich!", "Hallo! Dein Tagespaket wartet schon!"},
		idle = {
			"Jeden Tag ein Geschenk – verpasse keinen Tag!",
			"Deine Serie zählt! Je länger, desto besser.",
			"Am siebten Tag gibt's was ganz Besonderes!",
			"Ich trage täglich tausend Pakete aus. Na gut, fünf.",
		},
		interact = {"Unterschreib hier – fertig!", "Frisch zugestellt!"},
		daily = {"Viel Spaß mit deinem Geschenk!", "Bis morgen, gleiche Zeit!"},
	},
	lotti = {
		name = "Lotti", role = "Pet-Laden", color = c(255, 120, 170), action = "open:PetShop",
		greet = {"Hallo! Suchst du einen treuen Begleiter?", "Willkommen im Pet-Laden! Wuff!", "Na, wer will heute ein Pet knacken?"},
		idle = {
			"Pets sind keine Enten – sie folgen dir und geben dir Boni!",
			"Tipp: Je mehr Goldbarren du triffst, desto schneller ist das Ei offen.",
			"Ein Coin-Pet bringt dir mehr für jedes verkaufte Ei.",
			"Mehr Pet-Plätze? Klick im Pets-Fenster auf ein Schloss!",
			"Im Legendary Pet Egg wohnen Drachen. Ehrlich!",
		},
		interact = {"Schau dir die Eier in Ruhe an!", "Jedes Ei hat seine eigenen Pets."},
		bought = {"Viel Spaß beim Knacken!", "Oh, ein neues Ei! Hau rein!"},
		pet = {"Ooh, wie süß!", "Das ist ja ein Prachtstück!", "Gut gemacht! Gib ihm einen schönen Namen – im Kopf."},
	},
	stella = {
		name = "Stella", role = "Sternen-Events", color = c(255, 210, 90),
		greet = {"Hi! Ich bin Stella – ich kündige die Sternen-Events an!", "Schau mal nach oben – der Stern verrät die Events!"},
		idle = {
			"Wenn der Stern über dem Brunnen leuchtet, läuft ein Event!",
			"Beim Sternschnuppen-Regen legen alle Enten doppelt so schnell!",
			"Beim Goldrausch sind Eier doppelt so viel wert!",
			"Im Glücksmond schlüpfen seltenere Enten!",
		},
		event = {"Ein Sternen-Event hat begonnen! Los, nutzt es!", "Der Himmel funkelt! Jetzt zählt jede Sekunde!"},
	},
	gerda = {
		name = "Bürgermeisterin Gerda", role = "Willkommen", color = c(70, 160, 120),
		greet = {"Willkommen in Quackhausen! Ich bin Bürgermeisterin Gerda.", "Schön, dich zu sehen!"},
		idle = {
			"Dein Hof liegt hinter den großen Toren.",
			"Eier sammeln, verkaufen, neue Eier kaufen – so wächst dein Hof!",
			"Zwei Enten können ein Liebes-Ei bekommen. Schau ins Enten-Menü!",
			"Wer seinen Hof erweitert, bekommt mehr Brutplätze.",
		},
	},
}

-- Gemeinsame Reaktion auf seltene Schluepfe
NpcData.RareHatch = {"Wow! Hast du das gesehen?!", "Unglaublich, eine seltene Ente!", "Das gibt's ja nicht!"}

return NpcData
