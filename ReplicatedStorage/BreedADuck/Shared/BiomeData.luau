--!strict
-- Biome: Aussehen des Grundstuecks plus dauerhafter Eierwert-Bonus, solange das Biom aktiv ist.
local BiomeData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

BiomeData.List = {
	{id = "meadow", name = "Wiese", price = 0, bonus = 0, color = c(126, 200, 80),
		desc = "Saftiges Gras und bunte Blumen.",
		ground = "Grass", bank = "Sand", liquid = "water", tree = "round", plant = "tulip", ambient = "pollen"},
	{id = "forest", name = "Zauberwald", price = 10530, bonus = 0.10, color = c(52, 130, 76),
		desc = "Dichte Tannen, Pilze und Glühwürmchen.",
		ground = "LeafyGrass", bank = "Ground", liquid = "water", tree = "pine", plant = "mushroom", ambient = "fireflies"},
	{id = "beach", name = "Sonnenstrand", price = 169000, bonus = 0.25, color = c(244, 214, 140),
		desc = "Weißer Sand, Palmen und Muscheln.",
		ground = "Sand", bank = "Sand", liquid = "water", tree = "palm", plant = "shell", ambient = "pollen"},
	{id = "snow", name = "Frostland", price = 2047500, bonus = 0.50, color = c(214, 240, 255),
		desc = "Pulverschnee und ein zugefrorener Teich.",
		ground = "Snow", bank = "Snow", liquid = "ice", tree = "snowpine", plant = "crystal", ambient = "snow"},
	{id = "volcano", name = "Vulkaninsel", price = 40950000, bonus = 1.00, color = c(214, 70, 40),
		desc = "Heißer Boden und ein Teich aus Lava.",
		ground = "Basalt", bank = "CrackedLava", liquid = "lava", tree = "dead", plant = "emberrock", ambient = "embers"},
	{id = "galaxy", name = "Sternenfeld", price = 1023750000, bonus = 2.00, color = c(110, 70, 230),
		desc = "Schwereloses Land unter tausend Sternen.",
		ground = "Asphalt", bank = "Asphalt", liquid = "cosmic", tree = "spire", plant = "starorb", ambient = "stars"},
}

BiomeData.Liquids = {
	ice = {color = c(186, 232, 250), material = "Ice", transparency = 0.1},
	lava = {color = c(255, 96, 24), material = "Neon", transparency = 0},
	cosmic = {color = c(120, 70, 240), material = "Neon", transparency = 0.15},
}

local byId: any = {}
for order, biome: any in ipairs(BiomeData.List) do
	biome.order = order
	byId[biome.id] = biome
end
BiomeData.ById = byId

function BiomeData.get(id: string): any
	return (BiomeData.ById :: any)[id] or BiomeData.List[1]
end

return BiomeData
