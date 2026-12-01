--!strict
-- Event-Welten im Hub (Major Update): gemeinsame Daten fuer den Server (EventHubService:
-- Sammel-Objekte, Belohnungen, Event-Ei als Sammel-Ziel) und den Client (Systems.EventWorld:
-- der Marktplatz verwandelt sich je Event in eine eigene Welt).
local EventWorldData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Marktplatz (gebaut von ServerStorage.BreedADuckTools.WorldHub): Mitte, Bodenhoehe, Radien
EventWorldData.CENTER = Vector3.new(-2, 2.6, 2)
EventWorldData.FIELD_RADIUS = 52 -- heller Platz mit acht Wegen
EventWorldData.RING_RADIUS = 59 -- grauer Ring mit Fliesen
-- Hub-Insel (halbe Breite in X, halbe Tiefe in Z): hier faerben sich Wiese, Wege und Baeume um
EventWorldData.ZONE = Vector2.new(140, 71)

-- Sammel-Objekte: jeder Spieler hat seine eigenen. Der Server legt sie an, prueft den Abstand
-- der Spielfigur und vergibt die Belohnung. Der Client zeigt sie nur an.
EventWorldData.Pickup = {
	MAX_ACTIVE = 5, -- gleichzeitig je Spieler
	INTERVAL_MIN = 2.2, -- Sekunden bis zum naechsten Objekt
	INTERVAL_MAX = 3.6,
	LIFETIME = 40, -- danach verschwindet ein Objekt wieder
	RADIUS = 6, -- Einsammel-Abstand zur Spielfigur (Server)
	HEIGHT = 2.4, -- Schwebehoehe ueber dem Platz
	SPACING = 8, -- Mindestabstand zwischen zwei Objekten desselben Spielers
}

-- Bauten des Clients in Platz-Koordinaten (Winkel in Grad um CENTER, 0 = Osten/+X, 90 = Norden/+Z).
-- Dort entstehen keine Sammel-Objekte. size = Radius, der frei bleibt.
-- Die Nordseite (Bestenlisten am Brunnen, Winkel 30 bis 150) bleibt frei, damit man sie lesen kann.
-- Der Spawn liegt im Sueden (Winkel 273): der Stand steht vorne links davon, ein Bau vorne rechts
-- (mit Abstand zu NPC Stella) und je einer im Osten und Westen. Alle zwischen den Wegen und Baenken.
EventWorldData.Stand = {angle = 225, r = 25, size = 6}
EventWorldData.Landmarks = {
	{angle = 315, r = 30, size = 6.5},
	{angle = 0, r = 26, size = 6.5},
	{angle = 180, r = 23, size = 6.5},
}

function EventWorldData.spot(angle: number, r: number): Vector3
	local a = math.rad(angle)
	local center = EventWorldData.CENTER
	return Vector3.new(center.X + math.cos(a) * r, center.Y, center.Z + math.sin(a) * r)
end

-- Freie Flaechen fuer Bauten (Stand und Wahrzeichen), damit der Server dort nichts hinlegt
function EventWorldData.blocked(): {{position: Vector3, size: number}}
	local list = {}
	local stand = EventWorldData.Stand
	table.insert(list, {position = EventWorldData.spot(stand.angle, stand.r), size = stand.size})
	for _, mark in ipairs(EventWorldData.Landmarks) do
		table.insert(list, {position = EventWorldData.spot(mark.angle, mark.r), size = mark.size})
	end
	return list
end

-- Kandidaten fuer Sammel-Objekte: Polar-Raster ueber den ganzen Platz. Der Server prueft jeden
-- Punkt einmal auf Hindernisse (Baenke, Beete, Laternen, NPCs) und auf die Bauten oben.
function EventWorldData.candidates(): {Vector3}
	local list = {}
	for index, ring in ipairs({{r = 18, step = 30}, {r = 24, step = 22.5}, {r = 30, step = 18}, {r = 38, step = 15}, {r = 46, step = 12}, {r = 55, step = 10}}) do
		-- jeder zweite Ring versetzt, damit die Punkte nicht auf einer Linie liegen
		local angle = (index % 2 == 0) and ring.step / 2 or 0
		while angle < 360 - 0.01 do
			table.insert(list, EventWorldData.spot(angle, ring.r))
			angle += ring.step
		end
	end
	return list
end

-- Je Event: Sammel-Objekt, Ziel (so viele fuer das Event-Ei), Farben und Texte
EventWorldData.Themes = {
	starfall = {
		world = "Sternennacht", pickup = "Sternschnuppe", pickups = "Sternschnuppen", goal = 20,
		color = c(255, 226, 120), icon = "⭐", reward = "Coins",
		hint = "Sammle Sternschnuppen auf der ganzen Insel!",
		worldEn = "Starry Night", pickupEn = "Shooting Star", pickupsEn = "Shooting Stars",
		hintEn = "Collect shooting stars across the island!",
	},
	goldrush = {
		world = "Goldmine", pickup = "Goldnugget", pickups = "Goldnuggets", goal = 20,
		color = c(255, 196, 48), icon = "💰", reward = "Gold",
		hint = "Sammle Goldnuggets auf der ganzen Insel!",
		worldEn = "Gold Mine", pickupEn = "Gold Nugget", pickupsEn = "Gold Nuggets",
		hintEn = "Collect gold nuggets across the island!",
	},
	luckymoon = {
		world = "Mondnacht", pickup = "Mondstein", pickups = "Mondsteine", goal = 20,
		color = c(196, 160, 255), icon = "🌙", reward = "Coins + Glücks-Ei-Chance",
		hint = "Sammle Mondsteine – manche bringen ein Lucky Pet Egg!",
		worldEn = "Moon Night", pickupEn = "Moonstone", pickupsEn = "Moonstones",
		hintEn = "Collect moonstones, some of them bring a Lucky Pet Egg!",
	},
	turbohatch = {
		world = "Turbo-Brüterei", pickup = "Turbo-Zahnrad", pickups = "Turbo-Zahnräder", goal = 20,
		color = c(255, 132, 50), icon = "⚙️", reward = "Brutzeit −10 s",
		hint = "Jedes Turbo-Zahnrad lässt deine Brut-Eier 10 s schneller schlüpfen!",
		worldEn = "Turbo Hatchery", pickupEn = "Turbo Gear", pickupsEn = "Turbo Gears",
		hintEn = "Every turbo gear makes your incubator eggs hatch 10 s faster!",
	},
	candy = {
		world = "Zuckerland", pickup = "Bonbon", pickups = "Bonbons", goal = 30,
		color = c(255, 120, 190), icon = "🍬", reward = "Candy",
		hint = "Sammle Bonbons auf der ganzen Insel!",
		worldEn = "Candy Land", pickupEn = "Candy", pickupsEn = "Candies",
		hintEn = "Collect candies across the island!",
	},
}

-- Belohnungen der Sammel-Objekte (nur der Server wuerfelt)
EventWorldData.Rewards = {
	STAR_INCOME_SECONDS = 15, -- Sternschnuppe: Coins wie 15 Sekunden Einkommen
	STAR_MIN = 60,
	MOON_INCOME_SECONDS = 10, -- Mondstein: Coins wie 10 Sekunden Einkommen ...
	MOON_MIN = 50,
	MOON_LUCKY_CHANCE = 0.03, -- ... und 3 % Chance auf ein Lucky Pet Egg
	GOLD_MIN = 1.5, -- Goldnugget: 1,5 bis 3,2 Gold (mit Gold-Boni)
	GOLD_MAX = 3.2,
	TURBO_SECONDS = 10, -- Turbo-Zahnrad: alle Brut-Eier 10 s schneller
	TURBO_INCOME_SECONDS = 10, -- ohne Brut-Ei: Coins
	CANDY = 1, -- Bonbon: 1 Candy (mit Candy-Boni)
}

function EventWorldData.theme(id: string?): any
	return id and (EventWorldData.Themes :: any)[id] or nil
end

return EventWorldData
