--!strict
-- Natur-Elemente der Biome und kaufbare Deko im Kloetzchen-Stil. Alles steht auf Y = 0 des Pivots.
local PartKit = require(script.Parent.PartKit)
local DuckBuilder = require(script.Parent.DuckBuilder)
local Theme = require(script.Parent.Parent.Shared.Theme)

local DecorBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad
local brick, plate, tile, glow, round = PartKit.brick, PartKit.plate, PartKit.tile, PartKit.glow, PartKit.round
local W = Theme.World

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local WHITE = c(255, 255, 255)
local STRAW = c(232, 196, 110)
local FLOWER_COLORS = {c(255, 96, 130), c(255, 206, 64), c(170, 110, 255), c(255, 140, 60), c(255, 255, 255), c(90, 170, 255)}

local function newModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	return model
end

local function pick(list: {Color3}, rng: Random): Color3
	return list[rng:NextInteger(1, #list)]
end

local function trunkCollider(model: Model, height: number, width: number)
	-- Unsichtbarer Kollider statt vieler kollidierender Kronen
	local collider = PartKit.base(V(width, height, width), WHITE)
	collider.CFrame = CF(0, height / 2, 0)
	collider.Transparency = 1
	collider.CanCollide = true
	collider.CanQuery = false
	collider.Parent = model
end

-- Baeume und Pflanzen ---------------------------------------------------
local Scenery = {}

-- Runder Laubbaum aus Noppen-Bloecken (drei Groessen, gelegentlich Herbstfarben)
function Scenery.round(rng: Random): Model
	local model = newModel("Tree")
	local big = rng:NextInteger(0, 2)
	local palette = rng:NextNumber() < 0.28 and W.Autumn or W.Leaf
	local trunkH = 5 + big
	brick(model, V(2, trunkH, 2), CF(0, trunkH / 2, 0), W.Wood[3])
	brick(model, V(1, 1, 2), CF(1.5, 0.5, 0), W.Wood[4])
	local y = trunkH
	local width = 6 + big * 2
	brick(model, V(width, 3, width), CF(0, y + 1.5, 0), pick(palette, rng))
	brick(model, V(width - 2, 2, width - 2), CF(0, y + 4, 0), pick(palette, rng))
	brick(model, V(width - 4, 1, width - 4), CF(0, y + 5.5, 0), pick(palette, rng))
	for _ = 1, 3 + big do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = width / 2 - 0.5
		local s = rng:NextInteger(2, 3)
		brick(model, V(s, s, s), CF(math.cos(a) * d, y + rng:NextNumber(0.5, 3), math.sin(a) * d), pick(palette, rng))
	end
	trunkCollider(model, trunkH, 2)
	return PartKit.finish(model)
end

local function pine(rng: Random, snowy: boolean): Model
	local model = newModel("Pine")
	local tall = rng:NextInteger(0, 1)
	local dark = {c(52, 132, 84), c(40, 116, 76), c(64, 150, 92)}
	brick(model, V(1, 3, 1), CF(0, 1.5, 0), W.Wood[4])
	local y = 2
	local layers = {7, 5, 3, 1}
	if tall == 1 then
		layers = {9, 7, 5, 3, 1}
	end
	for i, w in ipairs(layers) do
		local yaw = (i % 2 == 0) and rad(45) or 0
		brick(model, V(w, 2, w), CF(0, y + 1, 0) * CFrame.Angles(0, yaw, 0), pick(dark, rng))
		if snowy and w > 1 then
			plate(model, V(w - 1, 0.4, w - 1), CF(0, y + 2.2, 0) * CFrame.Angles(0, yaw, 0), c(244, 250, 255))
		end
		y += 2
	end
	trunkCollider(model, 5, 1.4)
	return PartKit.finish(model)
end

function Scenery.pine(rng: Random): Model
	return pine(rng, false)
end

function Scenery.snowpine(rng: Random): Model
	return pine(rng, true)
end

function Scenery.palm(rng: Random): Model
	local model = newModel("Palm")
	local lean = rng:NextNumber(0.25, 0.5)
	local position = Vector3.zero
	for i = 1, 6 do
		local tone = i % 2 == 0 and c(196, 150, 96) or c(170, 124, 78)
		brick(model, V(1.5, 1.6, 1.5), CF(position + V(0, 0.8, 0)) * CFrame.Angles(0, rad(i * 12), 0), tone, {studs = "none"})
		position += V(lean * i * 0.35, 1.5, 0)
	end
	local top = CF(position + V(0, 0.4, 0))
	for i = 1, 6 do
		local yaw = i / 6 * math.pi * 2
		local leaf = i % 2 == 0 and c(84, 190, 90) or c(56, 160, 84)
		plate(model, V(2, 0.4, 6), top * CFrame.Angles(0, yaw, 0) * CF(0, -0.4, 3) * CFrame.Angles(rad(22), 0, 0), leaf)
	end
	brick(model, V(1, 1, 1), top * CF(0.6, -0.6, 0.5), c(110, 74, 46))
	brick(model, V(1, 1, 1), top * CF(-0.6, -0.7, 0.3), c(96, 64, 40))
	trunkCollider(model, 6, 1.5)
	return PartKit.finish(model)
end

function Scenery.dead(rng: Random): Model
	local model = newModel("DeadTree")
	local bark = c(52, 44, 50)
	brick(model, V(2, 7, 2), CF(0, 3.5, 0), bark)
	brick(model, V(3, 1, 1), CF(2, 6, 0), bark)
	brick(model, V(1, 2, 1), CF(3, 7.5, 0), bark)
	brick(model, V(1, 1, 3), CF(0, 5, -1.5), bark)
	glow(model, V(0.8, 0.8, 0.8), CF(3, 8.8, 0) * CFrame.Angles(rad(45), rad(45), 0), c(255, 120, 40))
	trunkCollider(model, 7, 2)
	return PartKit.finish(model)
end

function Scenery.spire(rng: Random): Model
	local model = newModel("Spire")
	local tint = c(150, 100, 255):Lerp(c(90, 200, 255), rng:NextNumber())
	glow(model, V(1.6, 9, 1.6), CF(0, 4.5, 0) * CFrame.Angles(0, rad(45), 0), tint)
	glow(model, V(1.1, 5.5, 1.1), CF(1.6, 2.7, 0.5) * CFrame.Angles(0, rad(45), rad(-14)), tint:Lerp(WHITE, 0.3))
	glow(model, V(0.9, 4, 0.9), CF(-1.4, 2, -0.6) * CFrame.Angles(0, rad(45), rad(16)), tint:Lerp(c(255, 120, 220), 0.5))
	brick(model, V(4, 1, 4), CF(0, 0.5, 0), c(52, 40, 92))
	trunkCollider(model, 8, 2)
	return PartKit.finish(model)
end

function Scenery.tulip(rng: Random): Model
	local model = newModel("Flower")
	local color = pick(FLOWER_COLORS, rng)
	for i = 1, 3 do
		local x, z = rng:NextNumber(-0.9, 0.9), rng:NextNumber(-0.9, 0.9)
		local height = rng:NextNumber(0.9, 1.5)
		tile(model, V(0.18, height, 0.18), CF(x, height / 2, z), c(70, 160, 70))
		tile(model, V(0.6, 0.6, 0.6), CF(x, height + 0.2, z) * CFrame.Angles(0, rad(45), 0), i == 2 and color:Lerp(WHITE, 0.3) or color)
		tile(model, V(0.5, 0.1, 0.24), CF(x + 0.2, height * 0.4, z) * CFrame.Angles(0, 0, rad(30)), c(86, 180, 80))
	end
	return PartKit.finish(model)
end

function Scenery.mushroom(rng: Random): Model
	local model = newModel("Mushroom")
	local big = rng:NextInteger(0, 1)
	local cap = rng:NextInteger(1, 2) == 1 and c(226, 70, 70) or c(240, 150, 64)
	brick(model, V(1, 1 + big, 1), CF(0, (1 + big) / 2, 0), c(250, 240, 220), {studs = "none"})
	brick(model, V(2 + big, 1, 2 + big), CF(0, 1.5 + big, 0), cap, {studs = "top"})
	tile(model, V(0.4, 0.12, 0.4), CF(0.5, 2.06 + big, 0.3), WHITE)
	tile(model, V(0.34, 0.12, 0.34), CF(-0.45, 2.06 + big, -0.35), WHITE)
	return PartKit.finish(model)
end

function Scenery.shell(rng: Random): Model
	local model = newModel("Shell")
	local color = rng:NextInteger(1, 2) == 1 and c(255, 160, 130) or c(255, 220, 206)
	for i = -2, 2 do
		tile(model, V(0.36, 0.3, 1.4), CF(0, 0.15, 0) * CFrame.Angles(0, rad(i * 22), 0) * CF(0, 0, 0.6), color:Lerp(WHITE, (i + 2) * 0.06))
	end
	tile(model, V(0.6, 0.36, 0.4), CF(0, 0.18, 0), color:Lerp(WHITE, 0.3))
	return PartKit.finish(model)
end

function Scenery.crystal(rng: Random): Model
	local model = newModel("Crystal")
	local tint = c(190, 236, 255)
	local mat = {material = "Ice"}
	brick(model, V(0.8, 2.6, 0.8), CF(0, 1.3, 0) * CFrame.Angles(0, rad(45), 0), tint, mat)
	brick(model, V(0.6, 1.8, 0.6), CF(0.55, 0.9, 0.1) * CFrame.Angles(0, rad(45), rad(-20)), tint:Lerp(WHITE, 0.4), mat)
	brick(model, V(0.5, 1.4, 0.5), CF(-0.5, 0.7, -0.2) * CFrame.Angles(0, rad(45), rad(22)), tint, mat)
	return PartKit.finish(model)
end

function Scenery.emberrock(rng: Random): Model
	local model = newModel("EmberRock")
	local s = rng:NextInteger(2, 3)
	brick(model, V(s + 1, s - 0.5, s), CF(0, (s - 0.5) / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), c(56, 46, 52))
	glow(model, V(s * 0.6, 0.2, s * 0.5), CF(0, s - 0.45, 0), c(255, 110, 30))
	return PartKit.finish(model)
end

function Scenery.starorb(rng: Random): Model
	local model = newModel("StarOrb")
	local tint = c(255, 230, 150):Lerp(c(150, 210, 255), rng:NextNumber())
	tile(model, V(0.2, 2.2, 0.2), CF(0, 1.1, 0), c(120, 100, 200))
	glow(model, V(0.9, 0.9, 0.9), CF(0, 2.6, 0) * CFrame.Angles(rad(45), rad(45), 0), tint)
	return PartKit.finish(model)
end

function Scenery.rock(rng: Random): Model
	local model = newModel("Rock")
	local s = rng:NextInteger(1, 2)
	local yaw = rng:NextNumber(0, 3)
	brick(model, V(s + 1, s, s + 0.5), CF(0, s / 2 - 0.2, 0) * CFrame.Angles(0, yaw, 0), W.Stone[3])
	brick(model, V(s, 0.6, s), CF(0.3, s - 0.2 + 0.3, 0.2) * CFrame.Angles(0, yaw + 0.3, 0), W.Stone[1], {studs = "top"})
	if s > 1 then
		brick(model, V(1, 1, 1), CF(s * 0.8, 0.3, -0.4), W.Stone[4])
	end
	return PartKit.finish(model)
end

local woodlandSpecies = {
    round = {"Oak", "Birch", "Maple", "Cherry"},
    pine = {"Spruce"}, snowpine = {"SnowSpruce"}, palm = {"Palm"}, dead = {"EmberSnag"},
}
local sceneryNames = {round="Tree", pine="Pine", snowpine="Pine", palm="Palm", dead="DeadTree"}
function DecorBuilder.scenery(kind: string, rng: Random): Model
    local species = woodlandSpecies[kind]
    if species then
        local tree = script.Woodland[species[rng:NextInteger(1, #species)]]:Clone()
        tree.Name = sceneryNames[kind]
        tree:ScaleTo(rng:NextNumber(0.88, 1.13))
        return tree
    end
    return (Scenery[kind] or Scenery.rock)(rng)
end

-- Nest -------------------------------------------------------------------
function DecorBuilder.nest(scale: number?): Model
	local k = scale or 1
	local model = newModel("Nest")
	plate(model, V(5, 0.6, 5) * k, CF(0, 0.3 * k, 0), c(170, 120, 66))
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local tone = i % 2 == 0 and STRAW or c(206, 160, 84)
		brick(model, V(2.2, 1, 1) * k, CFrame.Angles(0, a, 0) * CF(0, 0.8 * k, 2.3 * k), tone, {studs = "top"})
	end
	for i = 1, 6 do
		local a = (i + 0.5) / 6 * math.pi * 2
		tile(model, V(0.3, 0.2, 1.4) * k, CFrame.Angles(0, a, 0) * CF(0, 1.38 * k, 2.4 * k) * CFrame.Angles(rad(10), rad(25), 0), c(250, 222, 140))
	end
	PartKit.separate(model)
	return PartKit.finish(model)
end

-- Kaufbare Deko ------------------------------------------------------------
local Items = {}

function Items.flowerbed(): Model
	local model = newModel("Flowerbed")
	brick(model, V(6, 1, 4), CF(0, 0.5, 0), W.Wood[1], {collide = true})
	plate(model, V(5, 0.4, 3), CF(0, 1.1, 0), c(110, 76, 52))
	local rng = Random.new(4)
	for x = -2, 2 do
		for z = -1, 1, 2 do
			local h = rng:NextNumber(0.6, 1.2)
			tile(model, V(0.16, h, 0.16), CF(x, 1.3 + h / 2, z * 0.6), c(70, 160, 70))
			tile(model, V(0.6, 0.6, 0.6), CF(x, 1.5 + h, z * 0.6) * CFrame.Angles(0, rad(45), 0), pick(FLOWER_COLORS, rng))
		end
	end
	return PartKit.finish(model)
end

function Items.haybale(): Model
	local model = newModel("Haybale")
	brick(model, V(4, 3, 3), CF(0, 1.5, 0), STRAW, {collide = true})
	tile(model, V(4.06, 3.06, 0.3), CF(0, 1.5, 0.7), c(196, 150, 70))
	tile(model, V(4.06, 3.06, 0.3), CF(0, 1.5, -0.7), c(196, 150, 70))
	return PartKit.finish(model)
end

function Items.bench(): Model
	local model = newModel("Bench")
	for x = -2.5, 2.5, 5 do
		brick(model, V(1, 2, 2), CF(x, 1, 0), W.Wood[4])
	end
	brick(model, V(7, 0.4, 2), CF(0, 2.2, 0), W.Wood[1], {studs = "top", collide = true})
	brick(model, V(7, 2, 0.6), CF(0, 3.4, 0.8), W.Wood[2], {studs = "none"})
	return PartKit.finish(model)
end

function Items.lantern(): Model
	local model = newModel("Lantern")
	local metal = c(52, 56, 72)
	brick(model, V(2, 1, 2), CF(0, 0.5, 0), metal, {collide = true})
	brick(model, V(1, 5, 1), CF(0, 3.5, 0), metal, {collide = true})
	brick(model, V(2, 0.4, 2), CF(0, 6.2, 0), metal)
	glow(model, V(1.4, 1.4, 1.4), CF(0, 7.1, 0), c(255, 220, 140))
	plate(model, V(2, 0.6, 2), CF(0, 8.1, 0), metal)
	brick(model, V(1, 0.4, 1), CF(0, 8.6, 0), metal)
	local light = Instance.new("PointLight")
	light.Color = c(255, 214, 140)
	light.Brightness = 1.4
	light.Range = 18
	light.Shadows = false
	light.Parent = model:FindFirstChildWhichIsA("BasePart")
	return PartKit.finish(model)
end

function Items.mushroomring(): Model
	local model = newModel("MushroomRing")
	local rng = Random.new(9)
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		local mushroom = Scenery.mushroom(rng)
		mushroom:PivotTo(CF(math.cos(a) * 2.6, 0, math.sin(a) * 2.6))
		mushroom.Parent = model
	end
	return PartKit.finish(model)
end

function Items.fountain(): Model
	local model = newModel("Fountain")
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		brick(model, V(4, 1.6, 1), CFrame.Angles(0, a, 0) * CF(0, 0.8, 4.2), i % 2 == 0 and W.Stone[1] or W.Stone[2], {collide = true})
	end
	local water = tile(model, V(8, 0.2, 8), CF(0, 1.1, 0), W.Water)
	water.Transparency = 0.25
	water.Reflectance = 0.1
	brick(model, V(2, 3, 2), CF(0, 2, 0), W.Stone[2])
	plate(model, V(4, 0.6, 4), CF(0, 3.8, 0) * CFrame.Angles(0, rad(45), 0), W.Stone[1])
	brick(model, V(1, 1.2, 1), CF(0, 4.7, 0), W.Stone[2])
	local jet = glow(model, V(0.6, 0.6, 0.6), CF(0, 5.4, 0), c(190, 236, 255))
	jet.Transparency = 0.4
	local spray = Instance.new("ParticleEmitter")
	spray.Name = "Water"
	spray.Color = ColorSequence.new(c(190, 235, 255))
	spray.Speed = NumberRange.new(5, 7)
	spray.SpreadAngle = Vector2.new(22, 22)
	spray.Acceleration = V(0, -24, 0)
	spray.Lifetime = NumberRange.new(0.8, 1)
	spray.Rate = 26
	spray.Size = NumberSequence.new(0.3)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Parent = jet
	return PartKit.finish(model)
end

function Items.windmill(): Model
	local model = newModel("Windmill")
	local cream = c(250, 240, 222)
	brick(model, V(6, 4, 6), CF(0, 2, 0), cream, {collide = true})
	brick(model, V(5, 4, 5), CF(0, 6, 0), cream:Lerp(c(230, 214, 190), 0.4), {collide = true})
	brick(model, V(4, 3, 4), CF(0, 9.5, 0), cream)
	for side = -1, 1, 2 do
		PartKit.slope(model, V(5, 2.5, 2.5), CF(0, 12.25, side * 1.25) * CFrame.Angles(0, side > 0 and math.pi or 0, 0), W.RoofRed[1])
	end
	brick(model, V(2, 3, 0.4), CF(0, 1.5, -3.1), W.Wood[4], {studs = "none"})
	tile(model, V(1.2, 1.2, 0.2), CF(0, 6.5, -2.55), c(120, 180, 230))
	local blades = newModel("Blades")
	blades:SetAttribute("SpinSpeed", 40)
	brick(blades, V(1, 1, 1.2), CF(0, 10, -2.6), W.Wood[4])
	for i = 0, 3 do
		local arm = CF(0, 10, -3.3) * CFrame.Angles(0, 0, i * math.pi / 2)
		tile(blades, V(0.3, 7, 0.25), arm * CF(0, 3.5, 0), W.Wood[4]).CastShadow = false
		tile(blades, V(1.6, 5.2, 0.12), arm * CF(0.8, 4.1, 0), c(250, 245, 235), {material = "Fabric"}).CastShadow = false
	end
	blades.WorldPivot = CF(0, 10, -3.3)
	blades.Parent = model
	blades:AddTag("BreedSpin")
	return PartKit.finish(model)
end

local function statue(duckId: string, color: Color3, material: any, plinth: Color3): Model
	local model = newModel("Statue")
	brick(model, V(6, 1, 6), CF(0, 0.5, 0), plinth, {collide = true})
	brick(model, V(5, 1, 5), CF(0, 1.5, 0), plinth:Lerp(WHITE, 0.15), {collide = true})
	local rig = DuckBuilder.build(duckId, {icon = true})
	DuckBuilder.recolor(rig, color, material)
	DuckBuilder.place(rig, CF(0, 2, 0))
	for _, part in ipairs(rig.parts) do
		if material == "Metal" then
			part.Reflectance = 0.25
		end
		part.CastShadow = true
	end
	rig.model.Parent = model
	return PartKit.finish(model)
end

function Items.duckstatue(): Model
	return statue("puddle", c(214, 216, 224), "Plastic", c(150, 152, 162))
end

function Items.goldstatue(): Model
	return statue("gold", c(255, 200, 40), "Metal", c(70, 64, 96))
end

function Items.balloon(): Model
	local model = newModel("Balloon")
	local colors = {c(255, 96, 96), c(255, 214, 90), c(90, 190, 255)}
	local h = 20
	local layers = {{4, -4.5}, {8, -3}, {10, -1}, {10, 1}, {8, 3}, {5, 4.5}}
	for i, spec in ipairs(layers) do
		local w = spec[1]
		brick(model, V(w, 2, w * 0.7), CF(0, h + spec[2], 0), colors[(i % 3) + 1])
		brick(model, V(w * 0.7, 2, w), CF(0, h + spec[2], 0), colors[((i + 1) % 3) + 1])
	end
	brick(model, V(3, 2, 3), CF(0, 11, 0), W.Wood[1], {collide = true})
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			tile(model, V(0.14, 5, 0.14), CF(x * 1.4, 14.4, z * 1.4) * CFrame.Angles(rad(z * -10), 0, rad(x * 10)), W.Wood[4])
		end
	end
	tile(model, V(0.16, 11, 0.16), CF(0, 5.5, 0), c(240, 230, 210))
	brick(model, V(2, 1, 2), CF(0, 0.5, 0), W.Stone[3])
	model:SetAttribute("BobHeight", 0.6)
	return PartKit.finish(model)
end

-- Premium-Deko: Candy-Event ------------------------------------------------------
local CANDY_PINK = c(255, 96, 160)
local CANDY_SKY = c(120, 206, 255)
local CANDY_LILAC = c(176, 120, 255)
local CANDY_MINT = c(120, 230, 170)
local CANDY_RED = c(236, 54, 70)

-- Scheibe mit Kringel; normal = Blickrichtung der Scheibe (Z der CFrame)
local function swirlDisc(model: Model, center: CFrame, diameter: number, colors: {Color3}, thickness: number)
	local facing = center * CFrame.Angles(math.pi / 2, 0, 0)
	for i, color in ipairs(colors) do
		local d = diameter * (1 - (i - 1) / #colors)
		round(model, thickness + i * 0.08, d, facing, color, {material = "SmoothPlastic"})
	end
end

-- Gestreifte Stange aus Segmenten
local function stripedPole(model: Model, base: Vector3, height: number, width: number, a: Color3, b: Color3)
	local segments = math.floor(height)
	for i = 1, segments do
		tile(model, V(width, 1, width), CF(base + V(0, i - 0.5, 0)) * CFrame.Angles(0, rad(i * 18), 0), i % 2 == 0 and a or b, {collide = i == 1})
	end
end

local function puff(model: Model, diameter: number, position: Vector3, color: Color3)
	local part = PartKit.ball(model, V(diameter, diameter, diameter), CF(position), color, "SmoothPlastic")
	return part
end

function Items.lollipop(): Model
	local model = newModel("Lollipop")
	round(model, 0.6, 3, CF(0, 0.3, 0), WHITE, {collide = true})
	tile(model, V(0.5, 7, 0.5), CF(0, 4, 0), c(255, 250, 240), {collide = true})
	swirlDisc(model, CF(0, 8.6, 0), 5, {CANDY_PINK, WHITE, CANDY_PINK, WHITE, CANDY_PINK}, 0.6)
	for side = -1, 1, 2 do
		tile(model, V(1.1, 0.7, 0.3), CF(side * 0.55, 6, -0.1) * CFrame.Angles(0, 0, rad(side * 20)), CANDY_SKY)
	end
	return PartKit.finish(model)
end

function Items.candycane(): Model
	local model = newModel("CandyCane")
	for side = -1, 1, 2 do
		stripedPole(model, V(side * 3, 0, 0), 7, 0.9, CANDY_RED, WHITE)
	end
	for i = 0, 8 do
		local a = math.pi * i / 8
		tile(model, V(1, 0.9, 0.9), CF(math.cos(a) * 3, 7 + math.sin(a) * 1.6, 0) * CFrame.Angles(0, 0, a - math.pi / 2), i % 2 == 0 and CANDY_RED or WHITE)
	end
	glow(model, V(0.7, 0.7, 0.7), CF(0, 8.9, 0) * CFrame.Angles(rad(45), 0, rad(45)), c(255, 236, 140))
	return PartKit.finish(model)
end

function Items.cupcake(): Model
	local model = newModel("Cupcake")
	for i = 0, 1 do
		brick(model, V(4.4, 2.4, 3.2), CF(0, 1.2, 0) * CFrame.Angles(0, rad(i * 90), 0), CANDY_LILAC, {collide = i == 0, studs = "none"})
	end
	for i = 0, 7 do
		tile(model, V(0.3, 2.4, 0.3), CFrame.Angles(0, i * math.pi / 4, 0) * CF(0, 1.2, 2.18), Theme.lighten(CANDY_LILAC, 0.4))
	end
	round(model, 1.2, 5, CF(0, 3, 0), c(255, 238, 246), {collide = true})
	round(model, 1.1, 3.8, CF(0, 4.1, 0), CANDY_PINK)
	round(model, 0.9, 2.4, CF(0, 5, 0), c(255, 238, 246))
	puff(model, 1.2, V(0, 6, 0), CANDY_RED)
	tile(model, V(0.14, 0.8, 0.14), CF(0.2, 6.8, 0) * CFrame.Angles(0, 0, rad(-20)), c(90, 150, 70))
	local rng = Random.new(12)
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(0.6, 2.3)
		tile(model, V(0.4, 0.14, 0.14), CF(math.cos(a) * r, 3.7 + (2.3 - r) * 0.5, math.sin(a) * r) * CFrame.Angles(0, a, 0), pick({CANDY_SKY, CANDY_MINT, c(255, 214, 70), WHITE}, rng))
	end
	return PartKit.finish(model)
end

function Items.gummybear(): Model
	local model = newModel("GummyBear")
	round(model, 0.8, 5, CF(0, 0.4, 0), WHITE, {collide = true})
	local gummy = c(255, 80, 110)
	local function jelly(size: Vector3, cf: CFrame)
		local part = brick(model, size, cf, gummy, {material = "Glass", studs = "none"})
		part.Transparency = 0.22
		return part
	end
	jelly(V(3, 3.4, 2.4), CF(0, 2.6, 0)).CanCollide = true
	jelly(V(2.6, 2.2, 2.2), CF(0, 5.3, 0))
	for side = -1, 1, 2 do
		jelly(V(0.8, 0.8, 0.6), CF(side * 1.05, 6.6, 0))
		jelly(V(0.9, 1.6, 0.9), CF(side * 1.8, 3.2, -0.3) * CFrame.Angles(0, 0, rad(side * 25)))
		jelly(V(1, 1.4, 1.2), CF(side * 0.85, 1.3, -0.2))
		tile(model, V(0.32, 0.36, 0.1), CF(side * 0.5, 5.5, -1.12), c(60, 20, 30))
	end
	tile(model, V(0.6, 0.4, 0.2), CF(0, 4.9, -1.15), c(255, 170, 190))
	return PartKit.finish(model)
end

function Items.gingerhouse(): Model
	local model = newModel("Gingerhouse")
	local ginger = c(176, 108, 56)
	brick(model, V(7, 4.4, 6), CF(0, 2.2, 0), ginger, {collide = true})
	for side = -1, 1, 2 do
		PartKit.slope(model, V(7.8, 2.6, 3.4), CF(0, 5.7, side * 1.7) * CFrame.Angles(0, side > 0 and math.pi or 0, 0), WHITE)
	end
	tile(model, V(1.6, 2.6, 0.2), CF(0, 1.3, -3.05), c(110, 60, 30))
	glow(model, V(0.3, 0.3, 0.2), CF(0.5, 1.4, -3.15), c(255, 214, 70))
	for side = -1, 1, 2 do
		tile(model, V(1.3, 1.2, 0.2), CF(side * 2.3, 2.8, -3.05), CANDY_SKY)
		tile(model, V(1.5, 0.2, 0.25), CF(side * 2.3, 2.2, -3.08), WHITE)
		stripedPole(model, V(side * 3.8, 0, -3.2), 4, 0.5, CANDY_RED, WHITE)
	end
	local rng = Random.new(5)
	for _ = 1, 12 do
		local side = rng:NextInteger(0, 1) == 0 and -1 or 1
		local x = rng:NextNumber(-3.4, 3.4)
		local t = rng:NextNumber(0.15, 0.9)
		PartKit.ball(model, V(0.45, 0.45, 0.45), CF(x, 4.6 + t * 2.4, side * (3.3 - t * 3.1)), pick({CANDY_PINK, CANDY_MINT, CANDY_LILAC, c(255, 214, 70)}, rng), "SmoothPlastic")
	end
	return PartKit.finish(model)
end

function Items.candytree(): Model
	local model = newModel("CandyTree")
	stripedPole(model, V(0, 0, 0), 6, 0.8, CANDY_PINK, WHITE)
	local specs = {{0, 7.6, 0, 0, 3.4, CANDY_PINK}, {-1.9, 6.2, 0.3, 30, 2.4, CANDY_SKY}, {1.9, 6.4, -0.2, -30, 2.4, CANDY_MINT}, {0.3, 5.6, 1.6, 0, 2, CANDY_LILAC}}
	for _, s in ipairs(specs) do
		swirlDisc(model, CF(s[1], s[2], s[3]) * CFrame.Angles(0, rad(s[4]), 0), s[5], {s[6], WHITE, s[6]}, 0.4)
	end
	round(model, 0.5, 3.2, CF(0, 0.25, 0), c(255, 238, 246), {collide = true})
	return PartKit.finish(model)
end

-- Premium-Deko: limitiert (Ducklings) ----------------------------------------------
function Items.crystalduck(): Model
	return statue("sapphire", c(80, 170, 255), "Glass", c(40, 64, 130))
end

function Items.rainbowarch(): Model
	local model = newModel("RainbowArch")
	local colors = {c(255, 70, 100), c(255, 160, 50), c(255, 226, 70), c(80, 220, 120), c(70, 160, 255), c(170, 90, 255)}
	for band, color in ipairs(colors) do
		local radius = 5.6 - band * 0.7
		for i = 0, 9 do
			local a = math.pi * (i + 0.5) / 10
			tile(model, V(radius * 0.36, 0.72, 0.9), CF(math.cos(a) * radius, 0.4 + math.sin(a) * radius, 0) * CFrame.Angles(0, 0, a - math.pi / 2), color)
		end
	end
	for side = -1, 1, 2 do
		for i, spec in ipairs({{0, 0.9, 0, 2.2}, {0.9, 0.7, 0.5, 1.6}, {-0.8, 0.7, -0.5, 1.5}, {0.2, 1.7, 0, 1.4}}) do
			local p = puff(model, spec[4], V(side * 3.8 + spec[1], spec[2], spec[3]), WHITE)
			p.CanCollide = i == 1
		end
	end
	return PartKit.finish(model)
end

function Items.goldfountain(): Model
	local model = Items.fountain()
	model.Name = "GoldFountain"
	local gold = c(255, 200, 50)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			if part.Material == Enum.Material.Neon then
				part.Color = c(255, 236, 160)
			elseif part.Transparency > 0 then
				part.Color = c(255, 214, 110)
			else
				part.Color = gold
				part.Material = Enum.Material.Metal
				part.Reflectance = 0.25
			end
		elseif part:IsA("ParticleEmitter") then
			part.Color = ColorSequence.new(c(255, 226, 120))
			part.LightEmission = 0.6
		end
	end
	return model
end

function Items.starlamp(): Model
	local model = newModel("StarLamp")
	local metal = c(84, 60, 150)
	round(model, 0.8, 2.2, CF(0, 0.4, 0), metal, {collide = true})
	tile(model, V(0.6, 6, 0.6), CF(0, 3.8, 0), metal, {collide = true})
	local center = CF(0, 7.6, 0)
	glow(model, V(1.2, 1.2, 0.6), center * CFrame.Angles(0, 0, rad(45)), c(255, 222, 90))
	for i = 0, 4 do
		glow(model, V(0.5, 1.1, 0.45), center * CFrame.Angles(0, 0, i * math.pi * 2 / 5) * CF(0, 0.95, 0), c(255, 236, 150))
	end
	local light = Instance.new("PointLight")
	light.Color = c(255, 226, 140)
	light.Brightness = 1.6
	light.Range = 18
	light.Shadows = false
	light.Parent = model:FindFirstChildWhichIsA("BasePart")
	return PartKit.finish(model)
end

function Items.duckcastle(): Model
	local model = newModel("DuckCastle")
	local stone = c(232, 226, 246)
	local roof = c(120, 90, 230)
	brick(model, V(8, 5, 8), CF(0, 2.5, 0), stone, {collide = true})
	brick(model, V(5, 3, 5), CF(0, 6.5, 0), stone)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			round(model, 7, 2.6, CF(x * 4, 3.5, z * 4), stone:Lerp(WHITE, 0.3), {collide = true})
			for i = 0, 2 do
				brick(model, V(2.8 - i * 0.8, 0.8, 2.8 - i * 0.8), CF(x * 4, 7.4 + i * 0.8, z * 4) * CFrame.Angles(0, rad(45), 0), roof, {studs = "none"})
			end
			tile(model, V(0.12, 1.4, 0.12), CF(x * 4, 10.2, z * 4), c(80, 70, 90))
			tile(model, V(0.9, 0.5, 0.06), CF(x * 4 + 0.45, 10.6, z * 4), c(255, 210, 60))
		end
	end
	tile(model, V(2.4, 3, 0.3), CF(0, 1.5, -4.05), c(90, 64, 120))
	for i = -2, 2 do
		brick(model, V(0.8, 0.8, 0.8), CF(i * 1.1, 8.4, -2.1), stone, {studs = "top"})
	end
	local rig = DuckBuilder.build("puddle", {icon = true})
	DuckBuilder.setScale(rig, 0.6)
	DuckBuilder.place(rig, CF(0, 8, 0))
	rig.model.Parent = model
	return PartKit.finish(model)
end

function Items.cloudbench(): Model
	local model = newModel("CloudBench")
	local cloud = c(246, 250, 255)
	local blue = c(200, 226, 255)
	for x = -2.4, 2.4, 1.6 do
		local seat = puff(model, 2, V(x, 1.8, 0), cloud)
		seat.CanCollide = true
		puff(model, 1.8, V(x + 0.3, 3.4, 0.8), blue)
	end
	for x = -2.4, 2.4, 4.8 do
		puff(model, 1.4, V(x, 0.7, 0), blue)
	end
	puff(model, 1.4, V(0, 4.3, 0.9), cloud)
	return PartKit.finish(model)
end

-- Candy zum Aufheben (Candy-Event): Bonbon mit Papier-Enden, variant 1-4 = Farbe
local PICKUP_COLORS = {CANDY_PINK, CANDY_SKY, CANDY_MINT, CANDY_LILAC}
function DecorBuilder.candyPickup(variant: number): Model
	local model = newModel("Candy")
	local color = PICKUP_COLORS[(variant - 1) % #PICKUP_COLORS + 1]
	local core = PartKit.ball(model, V(1.3, 1.3, 1.3), CF(0, 0, 0), color, "SmoothPlastic")
	core.Name = "Core"
	tile(model, V(1.36, 0.3, 0.3), CF(0, 0, 0), WHITE)
	for side = -1, 1, 2 do
		tile(model, V(0.5, 0.9, 0.9), CF(side * 0.85, 0, 0) * CFrame.Angles(rad(45), 0, 0), WHITE)
		tile(model, V(0.3, 0.55, 0.55), CF(side * 1.15, 0, 0) * CFrame.Angles(rad(45), 0, 0), color:Lerp(WHITE, 0.4))
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 1.2
	light.Range = 7
	light.Shadows = false
	light.Parent = core
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(color:Lerp(WHITE, 0.4))
	sparkle.LightEmission = 0.8
	sparkle.Rate = 6
	sparkle.Lifetime = NumberRange.new(0.5, 0.9)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 0)})
	sparkle.Parent = core
	model.PrimaryPart = core
	return PartKit.finish(model)
end

function DecorBuilder.item(id: string): Model?
	local builder = Items[id]
	local model = builder and builder() or nil
	if model then
		PartKit.separate(model)
	end
	return model
end

-- Verstreute schraege Platten (Diorama-Motiv aus den Referenzen)
function DecorBuilder.scatter(parent: Instance, center: CFrame, radius: number, count: number, palette: {Color3}, rng: Random)
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(radius * 0.7, radius)
		local w, l = rng:NextInteger(2, 4), rng:NextInteger(2, 6)
		local cf = center * CF(math.cos(a) * d, 0.15, math.sin(a) * d)
			* CFrame.Angles(rad(rng:NextNumber(-9, 9)), rng:NextNumber(0, math.pi), rad(rng:NextNumber(-9, 9)))
		plate(parent, V(w, 0.4, l), cf, pick(palette, rng), {shadow = false})
	end
end

return DecorBuilder
