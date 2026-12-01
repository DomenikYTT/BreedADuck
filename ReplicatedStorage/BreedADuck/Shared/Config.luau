--!strict
-- Zentrale Spielkonstanten. Balancing-Werte gehoeren hierher, nicht in die Logik.
local Config = {}

Config.GAME_NAME = "BREED A DUCK"
Config.DATASTORE_NAME = "BreedADuck_Profiles_v1"
Config.SCHEMA_VERSION = 2 -- 2: Pet-System (Pet Eggs ins Pet-Inventar verschoben)

-- Start
Config.START_COINS = 60 -- Balancing v2 (schwerer)
Config.STARTER_DUCK = "puddle"

-- Speichern
Config.AUTOSAVE_SECONDS = 60
Config.SESSION_LOCK_SECONDS = 150

-- Enten
Config.MAX_DUCKS_OWNED = 200
Config.SHINY_CHANCE = 0.01
Config.SHINY_LAY_SPEED = 0.6 -- Shiny-Enten legen in 60 % der Zeit
Config.QUALITY_MIN = 0.85
Config.QUALITY_MAX = 1.15

-- Eier
Config.COLLECT_BONUS = 0.06 -- Sofort-Coins beim Einsammeln (Anteil des Eierwerts)
Config.BASE_EGGS_ON_PLOT = 30
Config.EGGS_PER_DUCK = 2
Config.MAX_EGGS_ON_PLOT = 120
Config.NEST_EGG_SLOTS = 6

-- Offline-Einnahmen
Config.OFFLINE_RATE = 0.15
Config.OFFLINE_MAX_SECONDS = 6 * 3600
Config.OFFLINE_MIN_SECONDS = 60

-- Zucht
Config.BREED_COOLDOWN = 600
Config.BREED_COST = {780, 4225, 16900, 76700, 377000, 1664000, 3432000, 6825000, 8888888}

-- Deko
Config.MAX_DECOR = 40
Config.DECOR_REFUND = 0.5

-- Welt: Terrain-Oberflaeche der flachen Bereiche und Wasserspiegel der Teiche
Config.GROUND_Y = 2
Config.WATER_Y = 0
Config.POND_CENTER = Vector2.new(-12, -12)
Config.NEST_POS = Vector2.new(11, -11)
Config.PLOT_MAX_HALF = 60
-- 8 Grundstuecke im Ring um den Marktplatz (Winkel in Grad: 0 = Osten/+X, 90 = Norden/+Z).
-- Die Front (Tor, lokal +Z) zeigt immer zur Platzmitte. Die Reihenfolge fuellt zuerst den Sueden.
Config.PLOT_RING_RADIUS = 304
Config.PLOT_ANGLES = {247.5, 292.5, 202.5, 337.5, 157.5, 22.5, 112.5, 67.5}
local plotCenters: {Vector3} = {}
local plotYaw: {number} = {}
for index, angle in ipairs(Config.PLOT_ANGLES) do
	local a = math.rad(angle)
	plotCenters[index] = Vector3.new(math.cos(a) * Config.PLOT_RING_RADIUS, 0, math.sin(a) * Config.PLOT_RING_RADIUS)
	plotYaw[index] = math.atan2(-math.cos(a), -math.sin(a))
end
Config.PLOT_CENTERS = plotCenters
Config.PLOT_YAW = plotYaw
Config.HUB_POSITION = Vector3.new(0, 6, 28)

-- half = halbe Kantenlaenge in Studs, capacity = Enten, hatchSlots = gleichzeitige Brut-Eier
Config.PlotLevels = {
	{half = 24, capacity = 3, hatchSlots = 2, pond = 7, price = 0},
	{half = 32, capacity = 6, hatchSlots = 3, pond = 8, price = 7722},
	{half = 40, capacity = 10, hatchSlots = 4, pond = 9, price = 70200},
	{half = 48, capacity = 15, hatchSlots = 5, pond = 10, price = 590200},
	{half = 54, capacity = 22, hatchSlots = 6, pond = 11, price = 4368000},
	{half = 60, capacity = 30, hatchSlots = 8, pond = 12, price = 32760000},
}

Config.FenceColors = {
	{name = "Eiche", color = Color3.fromRGB(176, 122, 74)},
	{name = "Kreide", color = Color3.fromRGB(245, 240, 228)},
	{name = "Kirsche", color = Color3.fromRGB(214, 74, 82)},
	{name = "Himmel", color = Color3.fromRGB(86, 170, 240)},
	{name = "Minze", color = Color3.fromRGB(96, 214, 164)},
	{name = "Sonne", color = Color3.fromRGB(255, 200, 60)},
	{name = "Lavendel", color = Color3.fromRGB(170, 130, 240)},
	{name = "Nacht", color = Color3.fromRGB(58, 62, 90)},
}

return Config
