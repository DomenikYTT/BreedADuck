--!strict
-- Event-Welten (Major Update): baut die Teile, mit denen sich der Hub je Event verwandelt.
-- Jeder Bau entsteht im Ursprung (Boden = y 0, Vorderseite = -Z) und wird vom Client platziert
-- (Systems.EventWorld). Rueckgabe: Model und eine Liste von Animationen
--   {target = Model|BasePart, rel = CFrame relativ zum Pivot, spin = Achse*Tempo, bob = {Hoehe, Tempo, Phase},
--    orbit = {Radius, Tempo, Phase}}
-- Alles ist reine Optik: keine Kollision ausser an Sockeln, keine Abfragen, keine Beruehrung.
local Build = script.Parent
local Root = Build.Parent
local Shared = Root.Shared
local Theme = require(Shared.Theme)
local PartKit = require(Build.PartKit)
local DecorBuilder = require(Build.DecorBuilder)

local EventWorldBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad
local rgb = Color3.fromRGB
local TAU = math.pi * 2
local brick, tile, glow, round = PartKit.brick, PartKit.tile, PartKit.glow, PartKit.round
local WHITE = rgb(255, 255, 255)
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

-- Grundbausteine ------------------------------------------------------------------------------
local function newModel(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	if parent then
		m.Parent = parent
	end
	return m
end

local function finish(m: Model, pivot: CFrame?): Model
	m.WorldPivot = pivot or CFrame.identity
	return m
end

local function seq(...: number): NumberSequence
	local values = {...}
	if #values == 1 then
		return NumberSequence.new(values[1])
	end
	local points = {}
	for i, value in ipairs(values) do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / (#values - 1), value))
	end
	return NumberSequence.new(points)
end

local function ball(parent: Instance, size: Vector3, cf: CFrame, color: Color3, neon: boolean?): BasePart
	local part = PartKit.ball(parent, size, cf, color, neon and "Neon" or nil)
	if neon or size.Magnitude < 1.4 then
		part.CastShadow = false
	end
	return part
end

local function neonTile(parent: Instance, size: Vector3, cf: CFrame, color: Color3, transparency: number?): BasePart
	local part = glow(parent, size, cf, color)
	if transparency then
		part.Transparency = transparency
	end
	return part
end

-- Unsichtbarer Traeger fuer Partikel und Licht
local function carrier(parent: Instance, size: Vector3, cf: CFrame, name: string?): BasePart
	local part = tile(parent, size, cf, WHITE, {transparency = 1, shadow = false})
	part.Name = name or "Fx"
	return part
end

local function emitter(parent: Instance, props: {[string]: any}): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 0
	for key, value in pairs(props) do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

local function trail(part: BasePart, from: Color3, to: Color3, length: number, lifetime: number)
	local a0 = Instance.new("Attachment")
	a0.Position = V(0, length / 2, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = V(0, -length / 2, 0)
	a1.Parent = part
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Lifetime = lifetime
	t.LightEmission = 1
	t.LightInfluence = 0
	t.FaceCamera = true
	t.Color = ColorSequence.new(from, to)
	t.Transparency = seq(0.15, 1)
	t.WidthScale = seq(1, 0.1)
	t.Parent = part
end

local function firstPart(m: Instance): BasePart
	return m:FindFirstChildWhichIsA("BasePart", true) :: BasePart
end

-- Formen ------------------------------------------------------------------------------------------
-- Flacher fuenfzackiger Stern in der XY-Ebene von cf (Vorderseite -Z). size = Spitze bis Spitze.
local function star(parent: Instance, cf: CFrame, size: number, color: Color3, neon: boolean?): Model
	local m = newModel("Star", parent)
	local depth = math.max(0.2, size * 0.2)
	local make = neon and glow or tile
	make(m, V(size * 0.36, size * 0.36, depth), cf * CFrame.Angles(0, 0, rad(18)), color)
	for i = 0, 4 do
		local a = rad(90 + i * 72)
		local dir = V(math.cos(a), math.sin(a), 0)
		local rot = CFrame.Angles(0, 0, a - math.pi / 2)
		make(m, V(size * 0.22, size * 0.3, depth * 0.96), cf * CF(dir * size * 0.27) * rot, color)
		make(m, V(size * 0.11, size * 0.18, depth * 0.9), cf * CF(dir * size * 0.43) * rot, color)
	end
	return finish(m, cf)
end

-- Mondsichel in der XY-Ebene von cf, oeffnet nach +X. radius = Aussenradius
local function crescent(parent: Instance, cf: CFrame, radius: number, width: number, depth: number, color: Color3, neon: boolean?, from: number?, to: number?): Model
	local m = newModel("Crescent", parent)
	local count = 15
	local a0, a1 = rad(from or 60), rad(to or 300)
	local step = (a1 - a0) / (count - 1)
	local segment = radius * step * 1.3
	for i = 0, count - 1 do
		local t = i / (count - 1)
		local a = a0 + step * i
		local w = math.max(width * 0.24, width * math.sin(math.pi * t))
		local r = radius - w / 2
		local part = tile(m, V(w, segment, depth), cf * CF(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a), color, {material = neon and "Neon" or nil, shadow = not neon})
		part.Name = "Arc"
	end
	return finish(m, cf)
end

-- Zahnrad in der XY-Ebene von cf (Achse = Z von cf)
local function gear(parent: Instance, cf: CFrame, radius: number, depth: number, color: Color3, teeth: number, hub: Color3?): Model
	local m = newModel("Gear", parent)
	local axis = cf * CFrame.Angles(rad(90), 0, 0)
	round(m, depth, radius * 2, axis, color, {material = "Metal"})
	round(m, depth * 1.35, radius * 0.72, axis, hub or Theme.darken(color, 0.35), {material = "Metal"})
	round(m, depth * 1.6, radius * 0.3, axis, Theme.lighten(color, 0.25), {material = "Metal"})
	local toothH = radius * 0.3
	local toothW = (TAU * radius / teeth) * 0.5
	for i = 0, teeth - 1 do
		local a = (i / teeth) * TAU
		local r = radius + toothH * 0.35
		tile(m, V(toothH, toothW, depth), cf * CF(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a), color, {material = "Metal"})
	end
	return finish(m, cf)
end

local function coin(parent: Instance, cf: CFrame, diameter: number, color: Color3): BasePart
	return round(parent, math.max(0.15, diameter * 0.12), diameter, cf, color, {material = "Foil"})
end

local function goldBar(parent: Instance, cf: CFrame, length: number, color: Color3)
	tile(parent, V(length, length * 0.3, length * 0.5), cf, color, {material = "Foil"})
	tile(parent, V(length * 0.78, length * 0.12, length * 0.34), cf * CF(0, length * 0.2, 0), Theme.lighten(color, 0.18), {material = "Foil"})
end

local function rock(parent: Instance, cf: CFrame, size: Vector3, color: Color3, rng: Random): BasePart
	return brick(parent, size, cf * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, TAU), rng:NextNumber(-0.25, 0.25)), color, {studs = "top"})
end

local function mushroom(parent: Instance, cf: CFrame, height: number, cap: Color3, neon: boolean?)
	round(parent, height, height * 0.34, cf * CF(0, height / 2, 0), rgb(244, 236, 220))
	ball(parent, V(height * 1.15, height * 0.6, height * 1.15), cf * CF(0, height * 0.98, 0), cap, neon)
	for i = 0, 2 do
		local a = rad(30 + i * 120)
		ball(parent, V(height * 0.2, height * 0.12, height * 0.2), cf * CF(math.cos(a) * height * 0.32, height * 1.18, math.sin(a) * height * 0.32), WHITE)
	end
end

local function clover(parent: Instance, cf: CFrame, size: number, color: Color3)
	local dark = Theme.darken(color, 0.18)
	tile(parent, V(size * 0.1, size, size * 0.1), cf * CF(0, size / 2, 0), Theme.darken(color, 0.35))
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		ball(parent, V(size * 0.62, size * 0.14, size * 0.62), cf * CF(math.cos(a) * size * 0.3, size, math.sin(a) * size * 0.3), i % 2 == 0 and color or dark)
	end
end

local function lantern(parent: Instance, cf: CFrame, color: Color3, frame: Color3?)
	local f = frame or rgb(48, 42, 58)
	tile(parent, V(1, 0.16, 1), cf * CF(0, 0.62, 0), f)
	tile(parent, V(1, 0.16, 1), cf * CF(0, -0.62, 0), f)
	neonTile(parent, V(0.64, 1.1, 0.64), cf, color)
	tile(parent, V(0.12, 0.2, 0.12), cf * CF(0, 0.8, 0), f)
end

-- Lollipop-Spirale: Scheibe in der XY-Ebene von cf
local function swirl(parent: Instance, cf: CFrame, diameter: number, depth: number, colors: {Color3}): Model
	local m = newModel("Swirl", parent)
	local axis = cf * CFrame.Angles(rad(90), 0, 0)
	round(m, depth, diameter, axis, WHITE)
	local radius = diameter / 2 - 0.4
	local count = math.floor(diameter * 4)
	for i = 1, count do
		local t = i / count
		local a = t * TAU * 3.2
		local r = radius * t
		local size = 0.5 + t * diameter * 0.075
		tile(m, V(size, size, depth + 0.12), cf * CF(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a), colors[(i % #colors) + 1])
	end
	return finish(m, cf)
end

-- Bonbon in Folie (Sammel-Objekt und Deko)
local function wrapped(parent: Instance, cf: CFrame, size: number, color: Color3)
	ball(parent, V(size * 1.2, size * 0.8, size * 0.8), cf, color)
	for side = -1, 1, 2 do
		tile(parent, V(size * 0.45, size * 0.7, size * 0.18), cf * CF(side * size * 0.78, 0, 0) * CFrame.Angles(0, 0, side * rad(10)), Theme.lighten(color, 0.3))
	end
	ball(parent, V(size * 0.32, size * 0.18, size * 0.2), cf * CF(-size * 0.18, size * 0.24, -size * 0.25), WHITE)
end

-- Kleines Schmuckstueck je Event (Pfosten des Stands, Laternen)
local function ornament(themeId: string, parent: Instance, cf: CFrame, size: number): Model
	local m = newModel("Ornament", parent)
	if themeId == "starfall" then
		star(m, cf, size, rgb(236, 190, 92), true)
	elseif themeId == "goldrush" then
		local c = coin(m, cf * CFrame.Angles(rad(90), 0, 0), size, rgb(255, 200, 60))
		c.CastShadow = false
		star(m, cf * CF(0, 0, -size * 0.07), size * 0.5, rgb(255, 236, 150))
	elseif themeId == "luckymoon" then
		crescent(m, cf, size * 0.55, size * 0.3, size * 0.16, rgb(150, 140, 108), true)
	elseif themeId == "turbohatch" then
		gear(m, cf, size * 0.36, size * 0.18, rgb(150, 156, 170), 8, rgb(255, 120, 40))
	else
		wrapped(m, cf, size * 0.6, rgb(255, 110, 170))
	end
	return finish(m, cf)
end
EventWorldBuilder.ornament = ornament

-- Farben je Event (Stand, Sockel) ------------------------------------------------------------
local PALETTES = {
	-- glow = Leuchtringe (nachts gedaempft), cushion = Samtkissen unter dem Event-Ei in Kontrastfarbe
	starfall = {base = rgb(40, 44, 96), stone = rgb(88, 96, 168), glow = rgb(236, 190, 92), post = rgb(62, 68, 132), roof = rgb(58, 64, 140), accent = rgb(170, 196, 255), cushion = rgb(214, 168, 72)},
	goldrush = {base = rgb(120, 84, 52), stone = rgb(214, 176, 110), glow = rgb(255, 200, 60), post = rgb(140, 96, 58), roof = rgb(176, 60, 52), accent = rgb(255, 228, 140), cushion = rgb(132, 28, 42)},
	luckymoon = {base = rgb(70, 56, 120), stone = rgb(150, 130, 206), glow = rgb(96, 214, 136), post = rgb(96, 76, 150), roof = rgb(112, 86, 178), accent = rgb(220, 196, 255), cushion = rgb(236, 220, 170)},
	turbohatch = {base = rgb(50, 44, 46), stone = rgb(100, 88, 86), glow = rgb(255, 120, 40), post = rgb(120, 124, 136), roof = rgb(84, 74, 76), accent = rgb(255, 180, 80), cushion = rgb(146, 152, 166)},
	candy = {base = rgb(240, 120, 180), stone = rgb(255, 222, 238), glow = rgb(255, 110, 170), post = rgb(255, 255, 255), roof = rgb(248, 128, 184), accent = rgb(130, 230, 200), cushion = rgb(96, 206, 182)},
}
EventWorldBuilder.Palettes = PALETTES

local Builders: {[string]: any} = {}

-- =================================================================================================
-- Sternschnuppen-Regen: "Sternennacht"
-- =================================================================================================
local NIGHT = {
	night = rgb(54, 60, 128), deep = rgb(36, 40, 92), stone = rgb(88, 96, 168), light = rgb(150, 160, 230),
	gold = rgb(255, 228, 140), pale = rgb(255, 244, 200), ice = rgb(170, 200, 255), lilac = rgb(196, 170, 255),
	stem = rgb(96, 200, 170), rock = rgb(64, 62, 92),
	-- leuchtende Mondsichel: etwas gedaempft, sonst ueberstrahlt sie nachts zu einem weissen Fleck
	moon = rgb(206, 188, 122),
}

Builders.starfall = {}

function Builders.starfall.centerpiece(): (Model, {any})
	local m = newModel("Centerpiece")
	local anims = {}
	-- Sternenstrahl aus dem Brunnen nach oben
	local beam = round(m, 24, 2.6, CF(0, 32, 0), NIGHT.ice, {material = "Neon", transparency = 0.8})
	beam.CastShadow = false
	-- leuchtende Mondsichel, dreht sich langsam
	local moon = crescent(m, CF(0, 52, 0), 8.5, 3.6, 2.2, NIGHT.moon, true)
	light(firstPart(moon), NIGHT.pale, 60, 0.8)
	table.insert(anims, {target = moon, rel = CF(0, 52, 0), spin = V(0, 0.32, 0)})
	-- kleiner Stern im Arm der Sichel
	local inner = star(m, CF(2.2, 52, 0), 3.2, NIGHT.gold, true)
	table.insert(anims, {target = inner, rel = CF(0, 52, 0), orbit = {2.2, 0.32, -math.pi / 2}, spin = V(0, 0, 0.8)})
	-- fuenf Sterne mit Kometenschweif kreisen um die Sichel
	for i = 1, 5 do
		local s = star(m, CF(0, 46, 0), 3, NIGHT.gold, true)
		trail(firstPart(s), NIGHT.gold, NIGHT.ice, 1.4, 0.8)
		table.insert(anims, {target = s, rel = CF(0, 45 + (i % 2) * 4, 0), orbit = {13.5, 0.5, (i - 1) / 5 * TAU}, spin = V(0, 0, 1.4)})
	end
	-- Funkeln rund um die Sichel
	local fx = carrier(m, V(24, 6, 24), CF(0, 50, 0))
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(NIGHT.gold, NIGHT.ice), LightEmission = 1, Rate = 12,
		Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(0.4, 1.4), SpreadAngle = Vector2.new(180, 180),
		Size = seq(0, 0.9, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
	})
	return finish(m), anims
end

function Builders.starfall.planter(index: number): (Model, {any})
	local m = newModel("Planter")
	local rng = Random.new(index * 31)
	brick(m, V(6, 1, 4), CF(0, 0.5, 0), NIGHT.deep, {collide = true})
	tile(m, V(5.2, 0.3, 3.2), CF(0, 1.05, 0), rgb(30, 28, 60))
	for i = 1, 7 do
		local x, z = rng:NextNumber(-2.2, 2.2), rng:NextNumber(-1.2, 1.2)
		local h = rng:NextNumber(0.9, 1.7)
		tile(m, V(0.16, h, 0.16), CF(x, 1.2 + h / 2, z), NIGHT.stem)
		star(m, CF(x, 1.25 + h, z) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), rng:NextNumber(0.7, 1.05), i % 3 == 0 and NIGHT.ice or NIGHT.gold, true)
	end
	for i = 1, 3 do
		local x = -2 + i * 1.1
		neonTile(m, V(0.35, rng:NextNumber(0.8, 1.4), 0.35), CF(x, 1.6, rng:NextNumber(-1, 1)) * CFrame.Angles(0.3, rng:NextNumber(0, TAU), 0.2), NIGHT.lilac)
	end
	return finish(m), {}
end

-- Observatorium mit Fernrohr
local function observatory(): (Model, {any})
	local m = newModel("Observatory")
	round(m, 3, 8.4, CF(0, 1.5, 0), NIGHT.deep, {collide = true})
	round(m, 3, 7.4, CF(0, 4.5, 0), NIGHT.stone, {collide = true})
	for i = 0, 7 do
		local a = i / 8 * TAU
		tile(m, V(0.5, 2.4, 0.3), CF(math.cos(a) * 3.72, 4.5, math.sin(a) * 3.72) * CFrame.Angles(0, -a + math.pi / 2, 0), NIGHT.gold, {material = "Neon"})
	end
	ball(m, V(7.2, 6, 7.2), CF(0, 6, 0), rgb(214, 222, 255))
	tile(m, V(1.4, 3.4, 7.3), CF(0, 7.4, 0), rgb(40, 40, 70))
	local scope = round(m, 7, 1.3, CF(0, 9.4, -2) * CFrame.Angles(rad(-40), 0, 0), rgb(70, 70, 110), {material = "Metal"})
	scope.Name = "Telescope"
	round(m, 0.6, 1.8, CF(0, 9.4, -2) * CFrame.Angles(rad(-40), 0, 0) * CF(0, 3.5, 0), NIGHT.gold, {material = "Metal"})
	tile(m, V(2.2, 3, 0.3), CF(0, 1.6, -4.15), rgb(28, 26, 50))
	lantern(m, CF(-1.8, 2.4, -4.4), NIGHT.gold)
	lantern(m, CF(1.8, 2.4, -4.4), NIGHT.gold)
	local s = star(m, CF(0, 11.2, 0), 2, NIGHT.gold, true)
	local anims = {{target = s, rel = CF(0, 11.2, 0), spin = V(0, 1.2, 0), bob = {0.3, 1.6, 0}}}
	return finish(m), anims
end

-- Meteorkrater: leuchtender Meteor in einem Steinkranz
local function meteor(): (Model, {any})
	local m = newModel("Meteor")
	local rng = Random.new(7)
	for i = 0, 11 do
		local a = i / 12 * TAU
		local r = rng:NextNumber(3.6, 4.2)
		rock(m, CF(math.cos(a) * r, 0.8, math.sin(a) * r), V(rng:NextNumber(1.6, 2.4), rng:NextNumber(1.2, 2.2), rng:NextNumber(1.6, 2.2)), NIGHT.rock, rng)
	end
	round(m, 0.4, 7, CF(0, 0.2, 0), rgb(36, 34, 58))
	local core = ball(m, V(3.6, 3.2, 3.6), CF(0, 1.6, 0), rgb(140, 176, 255), true)
	light(core, rgb(150, 180, 255), 22, 2)
	for i = 1, 5 do
		local a = rng:NextNumber(0, TAU)
		neonTile(m, V(0.5, rng:NextNumber(1.2, 2.2), 0.5), CF(math.cos(a) * 2.6, 1.4, math.sin(a) * 2.6) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), a, rng:NextNumber(-0.4, 0.4)), i % 2 == 0 and NIGHT.lilac or NIGHT.ice)
	end
	local fx = carrier(m, V(3, 1, 3), CF(0, 3, 0))
	emitter(fx, {
		Texture = SMOKE, Color = ColorSequence.new(rgb(150, 170, 255), rgb(90, 80, 160)), LightEmission = 0.3, Rate = 4,
		Lifetime = NumberRange.new(2.5, 3.5), Speed = NumberRange.new(1.5, 2.5), SpreadAngle = Vector2.new(15, 15),
		Size = seq(1.2, 3.2), Transparency = seq(0.55, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
	})
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(NIGHT.ice, WHITE), LightEmission = 1, Rate = 6,
		Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(40, 40),
		Size = seq(0.5, 0), Acceleration = V(0, -6, 0),
	})
	return finish(m), {}
end

-- Sternenturm: gestufte Saeule, oben ein grosser Stern, Kristalle kreisen
local function starTower(): (Model, {any})
	local m = newModel("StarTower")
	local y = 0
	for i, size in ipairs({5.2, 4.2, 3.4, 2.6}) do
		local h = 2.4 - i * 0.2
		brick(m, V(size, h, size), CF(0, y + h / 2, 0) * CFrame.Angles(0, rad(i * 12), 0), i % 2 == 1 and NIGHT.deep or NIGHT.stone, {collide = i == 1})
		neonTile(m, V(size + 0.1, 0.2, size + 0.1), CF(0, y + h - 0.05, 0) * CFrame.Angles(0, rad(i * 12), 0), NIGHT.gold)
		y += h
	end
	local top = star(m, CF(0, y + 2.4, 0), 3.6, NIGHT.gold, true)
	light(firstPart(top), NIGHT.gold, 18, 1.4)
	local anims = {{target = top, rel = CF(0, y + 2.4, 0), spin = V(0, 0.9, 0)}}
	for i = 1, 4 do
		local crystal = newModel("Crystal", m)
		neonTile(crystal, V(0.6, 1.5, 0.6), CF(0, y, 0) * CFrame.Angles(rad(45), 0, rad(45)), i % 2 == 0 and NIGHT.lilac or NIGHT.ice)
		finish(crystal, CF(0, y, 0))
		table.insert(anims, {target = crystal, rel = CF(0, y - 1, 0), orbit = {3.4, 0.8, i / 4 * TAU}, bob = {0.5, 1.4, i}, spin = V(0, 1.6, 0)})
	end
	return finish(m), anims
end

Builders.starfall.landmarks = {observatory, meteor, starTower}

function Builders.starfall.scatter(rng: Random): Model
	local m = newModel("Scatter")
	if rng:NextNumber() < 0.5 then
		for i = 1, rng:NextInteger(2, 3) do
			local a = rng:NextNumber(0, TAU)
			neonTile(m, V(0.5, rng:NextNumber(1, 2.2), 0.5), CF(math.cos(a) * 0.6, 0.7, math.sin(a) * 0.6) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), a, rng:NextNumber(-0.4, 0.4)), i % 2 == 0 and NIGHT.lilac or NIGHT.ice)
		end
		rock(m, CF(0, 0.3, 0), V(1.4, 0.6, 1.2), NIGHT.rock, rng)
	else
		for _ = 1, 3 do
			local x, z = rng:NextNumber(-0.9, 0.9), rng:NextNumber(-0.9, 0.9)
			local h = rng:NextNumber(0.8, 1.4)
			tile(m, V(0.14, h, 0.14), CF(x, h / 2, z), NIGHT.stem)
			star(m, CF(x, h + 0.1, z) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), 0.8, NIGHT.gold, true)
		end
	end
	return finish(m)
end

function Builders.starfall.pickup(_variant: number): Model
	local m = newModel("Pickup")
	local s = star(m, CFrame.identity, 2.1, rgb(255, 230, 130), true)
	star(s, CF(0, 0, -0.25), 1.1, WHITE, true)
	light(firstPart(s), rgb(255, 226, 140), 10, 1.4)
	emitter(firstPart(s), {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(255, 236, 160), WHITE), LightEmission = 1, Rate = 4,
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0.5, 1.2), SpreadAngle = Vector2.new(180, 180), Size = seq(0.45, 0),
	})
	return finish(m)
end

-- =================================================================================================
-- Goldrausch: "Goldmine"
-- =================================================================================================
local MINE = {
	gold = rgb(255, 200, 60), bright = rgb(255, 228, 140), wood = rgb(140, 96, 58), plank = rgb(178, 124, 72),
	dark = rgb(34, 26, 22), rock = rgb(132, 112, 92), rock2 = rgb(110, 94, 80), metal = rgb(120, 122, 132),
}

Builders.goldrush = {}

function Builders.goldrush.centerpiece(): (Model, {any})
	local m = newModel("Centerpiece")
	local anims = {}
	-- Schatztruhe mit offenem Deckel, randvoll mit Gold
	local chest = newModel("Chest", m)
	local base = CF(0, 44, 0)
	brick(chest, V(10, 5.4, 6.4), base, MINE.plank)
	for x = -4.2, 4.2, 8.4 do
		tile(chest, V(0.6, 5.5, 6.5), base * CF(x, 0, 0), MINE.gold, {material = "Foil"})
	end
	tile(chest, V(10.1, 0.6, 6.5), base * CF(0, -1.8, 0), MINE.gold, {material = "Foil"})
	tile(chest, V(1.4, 1.6, 0.3), base * CF(0, 1.4, -3.3), MINE.gold, {material = "Foil"})
	local lid = base * CF(0, 2.7, 3.2) * CFrame.Angles(rad(118), 0, 0) * CF(0, 0, -3.2)
	brick(chest, V(10, 1.4, 6.4), lid, Theme.darken(MINE.plank, 0.08))
	tile(chest, V(10.1, 0.5, 0.6), lid * CF(0, 0.3, -2.6), MINE.gold, {material = "Foil"})
	local rng = Random.new(5)
	for _ = 1, 26 do
		local cf = base * CF(rng:NextNumber(-4.2, 4.2), 2.7 + rng:NextNumber(0, 1.4), rng:NextNumber(-2.4, 2.4))
		if rng:NextNumber() < 0.45 then
			goldBar(chest, cf * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, TAU), rng:NextNumber(-0.4, 0.4)), rng:NextNumber(1.6, 2.2), MINE.gold)
		else
			coin(chest, cf * CFrame.Angles(rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-0.8, 0.8)), rng:NextNumber(1.2, 1.6), MINE.bright)
		end
	end
	finish(chest, base)
	light(firstPart(chest), MINE.bright, 40, 1.8)
	table.insert(anims, {target = chest, rel = base, spin = V(0, 0.28, 0), bob = {0.6, 0.9, 0}})
	-- Riesenmuenze darueber
	local big = newModel("BigCoin", m)
	local coinCF = CF(0, 57, 0)
	local face = coin(big, coinCF * CFrame.Angles(rad(90), 0, 0), 9, MINE.gold)
	face.CastShadow = false
	round(big, 1.3, 7.2, coinCF * CFrame.Angles(rad(90), 0, 0), MINE.bright, {material = "Foil"})
	star(big, coinCF * CF(0, 0, -0.7), 4.4, rgb(255, 240, 170))
	star(big, coinCF * CF(0, 0, 0.7) * CFrame.Angles(0, math.pi, 0), 4.4, rgb(255, 240, 170))
	finish(big, coinCF)
	table.insert(anims, {target = big, rel = coinCF, spin = V(0, 1.4, 0)})
	-- Goldbarren kreisen um die Truhe
	for i = 1, 8 do
		local bar = newModel("Bar", m)
		goldBar(bar, CF(0, 44, 0), 2.2, MINE.gold)
		finish(bar, CF(0, 44, 0))
		table.insert(anims, {target = bar, rel = CF(0, 43 + (i % 2) * 2.5, 0), orbit = {12, -0.45, i / 8 * TAU}, spin = V(0.6, 0, 0)})
	end
	local fx = carrier(m, V(18, 8, 18), CF(0, 48, 0))
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(MINE.bright, MINE.gold), LightEmission = 1, Rate = 16,
		Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(0.5, 1.6), SpreadAngle = Vector2.new(180, 180),
		Size = seq(0, 0.8, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
	})
	return finish(m), anims
end

function Builders.goldrush.planter(index: number): (Model, {any})
	local m = newModel("Planter")
	local rng = Random.new(index * 17)
	for i = 1, 6 do
		rock(m, CF(rng:NextNumber(-2, 2), 0.6, rng:NextNumber(-1.2, 1.2)), V(rng:NextNumber(1.4, 2.2), rng:NextNumber(1, 1.8), rng:NextNumber(1.2, 1.8)), i % 2 == 0 and MINE.rock or MINE.rock2, rng)
	end
	brick(m, V(5.6, 0.8, 3.6), CF(0, 0.4, 0), MINE.rock2, {collide = true})
	for _ = 1, 7 do
		brick(m, V(rng:NextNumber(0.5, 0.9), rng:NextNumber(0.5, 0.9), rng:NextNumber(0.5, 0.9)), CF(rng:NextNumber(-2.2, 2.2), rng:NextNumber(1, 1.9), rng:NextNumber(-1.3, 1.3)) * CFrame.Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0), MINE.gold, {material = "Foil", studs = "none"})
	end
	-- Spitzhacke lehnt am Haufen
	local pick = CF(2.4, 1.3, -1.6) * CFrame.Angles(0, rad(30), rad(-25))
	tile(m, V(0.22, 2.8, 0.22), pick, MINE.wood)
	tile(m, V(1.8, 0.3, 0.3), pick * CF(0, 1.4, 0), MINE.metal, {material = "Metal"})
	return finish(m), {}
end

local function rails(parent: Instance, cf: CFrame, length: number)
	for side = -1, 1, 2 do
		tile(parent, V(0.25, 0.25, length), cf * CF(side * 1.1, 0.35, 0), MINE.metal, {material = "Metal"})
	end
	for z = -length / 2 + 0.6, length / 2 - 0.4, 1.4 do
		tile(parent, V(3.2, 0.22, 0.6), cf * CF(0, 0.12, z), MINE.wood)
	end
end

local function cart(parent: Instance, cf: CFrame, rng: Random)
	brick(parent, V(3, 1.8, 3.8), cf * CF(0, 1.5, 0), MINE.metal, {material = "Metal", studs = "none"})
	tile(parent, V(3.1, 0.25, 3.9), cf * CF(0, 2.45, 0), Theme.darken(MINE.metal, 0.3), {material = "Metal"})
	for x = -1, 1, 2 do
		for z = -1.2, 1.2, 2.4 do
			round(parent, 0.3, 1.1, cf * CF(x * 1.55, 0.6, z) * CFrame.Angles(0, 0, rad(90)), rgb(60, 58, 66), {material = "Metal"})
		end
	end
	for _ = 1, 9 do
		brick(parent, V(rng:NextNumber(0.6, 1), rng:NextNumber(0.6, 1), rng:NextNumber(0.6, 1)), cf * CF(rng:NextNumber(-1, 1), 2.7 + rng:NextNumber(0, 0.5), rng:NextNumber(-1.4, 1.4)) * CFrame.Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0), MINE.gold, {material = "Foil", studs = "none"})
	end
end

-- Minenschacht mit Holzrahmen, Schienen und Lore
local function mineShaft(): (Model, {any})
	local m = newModel("MineShaft")
	local rng = Random.new(11)
	-- Felshuegel hinter dem Eingang
	for i = 1, 9 do
		local a = rng:NextNumber(-1.2, 1.2)
		rock(m, CF(math.sin(a) * 3.4, rng:NextNumber(1, 4.5), 2 + math.cos(a) * 1.6), V(rng:NextNumber(2.4, 3.6), rng:NextNumber(2, 3.4), rng:NextNumber(2.4, 3.4)), i % 2 == 0 and MINE.rock or MINE.rock2, rng)
	end
	brick(m, V(8, 6.4, 3.6), CF(0, 3.2, 2.4), MINE.rock2, {collide = true})
	tile(m, V(4, 4.6, 0.3), CF(0, 2.5, 0.55), MINE.dark)
	for x = -2.3, 2.3, 4.6 do
		brick(m, V(0.9, 5.6, 0.9), CF(x, 2.8, 0.2), MINE.wood, {collide = true})
	end
	brick(m, V(6, 1, 1.2), CF(0, 5.9, 0.2), MINE.plank)
	lantern(m, CF(-2.3, 4.6, -0.5), MINE.bright, MINE.dark)
	lantern(m, CF(2.3, 4.6, -0.5), MINE.bright, MINE.dark)
	tile(m, V(3.6, 1.1, 0.25), CF(0, 7, 0.1), MINE.plank)
	tile(m, V(3, 0.4, 0.3), CF(0, 7, -0.05), MINE.gold, {material = "Foil"})
	rails(m, CF(0, 0, -2.2), 5.4)
	cart(m, CF(0, 0, -2.6), rng)
	local fx = carrier(m, V(3, 1, 3), CF(0, 3, -2.6))
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(MINE.bright), LightEmission = 1, Rate = 5,
		Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(1, 2), Size = seq(0.5, 0),
	})
	return finish(m), {}
end

-- Goldfelsen mit glaenzenden Adern
local function goldRocks(): (Model, {any})
	local m = newModel("GoldRocks")
	local rng = Random.new(23)
	local spots = {{0, 0, 4.2}, {-2.6, 1.4, 3}, {2.4, 1.2, 3.2}, {0.4, -2.4, 2.6}}
	for i, s in ipairs(spots) do
		local size = s[3]
		local cf = CF(s[1], size * 0.45, s[2]) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, TAU), rng:NextNumber(-0.2, 0.2))
		brick(m, V(size, size * 0.9, size * 0.85), cf, i % 2 == 0 and MINE.rock2 or MINE.rock, {collide = i == 1})
		for _ = 1, 3 do
			tile(m, V(size * 0.15, size * 0.5, size * 0.88), cf * CF(rng:NextNumber(-size * 0.4, size * 0.4), rng:NextNumber(-0.2, 0.3), 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.6, 0.6)), MINE.gold, {material = "Foil"})
		end
	end
	for i = 1, 4 do
		local a = i / 4 * TAU
		brick(m, V(0.8, 1.4, 0.8), CF(math.cos(a) * 1.2, 4.6, math.sin(a) * 1.2) * CFrame.Angles(rad(20), a, 0), MINE.gold, {material = "Foil", studs = "none"})
	end
	local fx = carrier(m, V(6, 4, 6), CF(0, 3, 0))
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(MINE.bright, WHITE), LightEmission = 1, Rate = 7,
		Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(0, 0.5), Size = seq(0, 0.8, 0),
	})
	return finish(m), {}
end

-- Goldbarren-Pyramide auf einem Holzpodest, oben eine drehende Muenze
local function goldStack(): (Model, {any})
	local m = newModel("GoldStack")
	brick(m, V(7, 1, 5), CF(0, 0.5, 0), MINE.plank, {collide = true})
	tile(m, V(7.2, 0.3, 5.2), CF(0, 1.1, 0), MINE.wood)
	local y = 1.55
	for row, count in ipairs({4, 3, 2, 1}) do
		for i = 1, count do
			local x = (i - (count + 1) / 2) * 1.7
			goldBar(m, CF(x, y, -0.6) , 1.6, MINE.gold)
			goldBar(m, CF(x, y, 0.6), 1.6, MINE.gold)
		end
		y += 0.62
		if row == 4 then
			break
		end
	end
	local spin = newModel("Coin", m)
	local cf = CF(0, y + 2.4, 0)
	coin(spin, cf * CFrame.Angles(rad(90), 0, 0), 3.2, MINE.gold)
	star(spin, cf * CF(0, 0, -0.25), 1.8, MINE.bright)
	finish(spin, cf)
	light(firstPart(spin), MINE.bright, 14, 1.2)
	return finish(m), {{target = spin, rel = cf, spin = V(0, 1.8, 0), bob = {0.35, 1.5, 0}}}
end

Builders.goldrush.landmarks = {mineShaft, goldRocks, goldStack}

function Builders.goldrush.scatter(rng: Random): Model
	local m = newModel("Scatter")
	rock(m, CF(0, 0.5, 0), V(rng:NextNumber(1.6, 2.4), rng:NextNumber(1, 1.4), rng:NextNumber(1.4, 2)), rng:NextNumber() < 0.5 and MINE.rock or MINE.rock2, rng)
	for _ = 1, rng:NextInteger(2, 3) do
		brick(m, V(0.5, 0.5, 0.5), CF(rng:NextNumber(-0.7, 0.7), rng:NextNumber(0.9, 1.2), rng:NextNumber(-0.6, 0.6)) * CFrame.Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0), MINE.gold, {material = "Foil", studs = "none"})
	end
	return finish(m)
end

function Builders.goldrush.pickup(variant: number): Model
	local m = newModel("Pickup")
	local rng = Random.new(variant * 13 + 1)
	local core = brick(m, V(1.2, 1, 1.1), CFrame.Angles(0.3, 0.5, 0.2), MINE.gold, {material = "Foil", studs = "none"})
	for _ = 1, 3 do
		brick(m, V(rng:NextNumber(0.5, 0.8), rng:NextNumber(0.5, 0.8), rng:NextNumber(0.5, 0.8)), CF(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.3, 0.4), rng:NextNumber(-0.5, 0.5)) * CFrame.Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0), MINE.bright, {material = "Foil", studs = "none"})
	end
	core.CastShadow = false
	light(core, MINE.bright, 9, 1.2)
	emitter(core, {
		Texture = SPARKLE, Color = ColorSequence.new(MINE.bright, WHITE), LightEmission = 1, Rate = 5,
		Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0, 0.4), Size = seq(0, 0.7, 0),
	})
	return finish(m)
end

-- =================================================================================================
-- Gluecksmond: "Mondnacht"
-- =================================================================================================
local MOON = {
	pale = rgb(255, 246, 218), crater = rgb(226, 214, 184), mint = rgb(150, 236, 160), mintDark = rgb(90, 180, 120),
	lilac = rgb(196, 166, 255), violet = rgb(112, 86, 178), stone = rgb(150, 136, 196), deep = rgb(70, 56, 120),
	glowMint = rgb(170, 255, 190), gold = rgb(255, 222, 120),
	-- Leuchtfarben fuer den Mond: gedaempft, damit Krater und Form nachts sichtbar bleiben
	-- (Neon wird nah vor der Kamera schnell weiss: Mondtor und Schmuck etwas dunkler als der Mond am Himmel)
	skyBody = rgb(170, 160, 128), glowBody = rgb(150, 140, 108), glowCrater = rgb(112, 102, 80),
}

Builders.luckymoon = {}

function Builders.luckymoon.centerpiece(): (Model, {any})
	local m = newModel("Centerpiece")
	local anims = {}
	local moon = newModel("Moon", m)
	local cf = CF(0, 52, 0)
	local body = ball(moon, V(14, 14, 14), cf, MOON.skyBody, true)
	light(body, MOON.pale, 60, 0.8)
	local rng = Random.new(3)
	for _ = 1, 9 do
		local dir = V(rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-1, 1)).Unit
		local size = rng:NextNumber(1.6, 3.2)
		ball(moon, V(size, size, size), cf * CF(dir * 6.6), MOON.glowCrater, true)
	end
	finish(moon, cf)
	table.insert(anims, {target = moon, rel = cf, spin = V(0, 0.2, 0)})
	-- Kleeblaetter kreisen um den Mond
	for i = 1, 4 do
		local leaf = newModel("Clover", m)
		local c = CF(0, 50, 0) * CFrame.Angles(rad(90), 0, 0)
		clover(leaf, c * CF(0, -1.6, 0), 3.2, MOON.mint)
		finish(leaf, CF(0, 50, 0))
		table.insert(anims, {target = leaf, rel = CF(0, 49 + (i % 2) * 3, 0), orbit = {12.5, 0.42, i / 4 * TAU}, spin = V(0, 0, 0.9)})
	end
	for i = 1, 6 do
		local s = star(m, CF(0, 56, 0), 1.8, i % 2 == 0 and MOON.lilac or MOON.gold, true)
		table.insert(anims, {target = s, rel = CF(0, 55 + (i % 3) * 2, 0), orbit = {16, -0.3, i / 6 * TAU}, spin = V(0, 0, 1.2)})
	end
	local fx = carrier(m, V(30, 10, 30), CF(0, 50, 0))
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(MOON.glowMint, MOON.lilac), LightEmission = 1, Rate = 10,
		Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(0.3, 1), SpreadAngle = Vector2.new(180, 180),
		Size = seq(0, 0.8, 0),
	})
	return finish(m), anims
end

function Builders.luckymoon.planter(index: number): (Model, {any})
	local m = newModel("Planter")
	local rng = Random.new(index * 41)
	brick(m, V(6, 1, 4), CF(0, 0.5, 0), MOON.deep, {collide = true})
	tile(m, V(5.2, 0.3, 3.2), CF(0, 1.05, 0), rgb(54, 96, 70))
	for i = 1, 6 do
		clover(m, CF(rng:NextNumber(-2.2, 2.2), 1.15, rng:NextNumber(-1.2, 1.2)) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), rng:NextNumber(0.8, 1.3), i % 2 == 0 and MOON.mint or MOON.mintDark)
	end
	for i = 1, 3 do
		mushroom(m, CF(-2.2 + i * 1.1, 1.15, rng:NextNumber(-1, 1)), rng:NextNumber(0.7, 1.1), i % 2 == 0 and MOON.lilac or MOON.glowMint, true)
	end
	return finish(m), {}
end

-- Mondtor: aufrechte Sichel auf einem Steinsockel, kleine Sterne haengen darin
local function moonGate(): (Model, {any})
	local m = newModel("MoonGate")
	brick(m, V(7, 1.2, 3), CF(0, 0.6, 0), MOON.deep, {collide = true})
	brick(m, V(5.4, 0.8, 2.4), CF(0, 1.6, 0), MOON.stone)
	local arc = crescent(m, CF(0, 6.6, 0) * CFrame.Angles(0, 0, rad(-90)), 5, 1.6, 1.4, MOON.glowBody, true, 20, 340)
	light(firstPart(arc), MOON.pale, 18, 1.2)
	local anims = {}
	for i = 1, 3 do
		local x = (i - 2) * 1.6
		local y = 7.4 - math.abs(i - 2) * 0.8
		tile(m, V(0.06, 1.4, 0.06), CF(x, y + 0.7, 0), MOON.pale)
		local s = star(m, CF(x, y - 0.3, 0), 1, i == 2 and MOON.gold or MOON.lilac, true)
		table.insert(anims, {target = s, rel = CF(x, y - 0.3, 0), spin = V(0, 1.4 + i * 0.2, 0)})
	end
	return finish(m), anims
end

-- Gluecksbrunnen mit Daechlein, das Wasser leuchtet mintgruen
local function wishingWell(): (Model, {any})
	local m = newModel("WishingWell")
	round(m, 2.4, 6.2, CF(0, 1.2, 0), MOON.stone, {collide = true})
	round(m, 0.4, 6.6, CF(0, 2.5, 0), Theme.lighten(MOON.stone, 0.2))
	local water = round(m, 0.3, 4.8, CF(0, 2.2, 0), MOON.glowMint, {material = "Neon"})
	light(water, MOON.glowMint, 16, 1.4)
	for x = -2.6, 2.6, 5.2 do
		brick(m, V(0.7, 4.6, 0.7), CF(x, 4.8, 0), MOON.violet)
	end
	tile(m, V(0.3, 0.3, 5.6), CF(0, 6.4, 0) * CFrame.Angles(0, rad(90), 0), MOON.violet)
	for side = -1, 1, 2 do
		local roof = PartKit.wedge(m, V(7, 1.6, 2.4), CF(0, 7.9, side * 1.2) * CFrame.Angles(0, side == 1 and math.pi or 0, 0), MOON.deep)
		roof.CastShadow = true
	end
	tile(m, V(0.12, 2.2, 0.12), CF(0.6, 5.3, 0), rgb(200, 190, 170))
	round(m, 0.9, 1, CF(0.6, 3.9, 0), rgb(150, 110, 70))
	local fx = carrier(m, V(4, 0.6, 4), CF(0, 2.6, 0))
	emitter(fx, {
		Texture = SPARKLE, Color = ColorSequence.new(MOON.glowMint, MOON.lilac), LightEmission = 1, Rate = 6,
		Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(1, 2), Size = seq(0, 0.6, 0),
	})
	return finish(m), {}
end

-- Pilzring: grosser Mondpilz in der Mitte, kleine Leuchtpilze im Kreis, Gluehwuermchen
local function mushroomRing(): (Model, {any})
	local m = newModel("MushroomRing")
	local rng = Random.new(29)
	round(m, 0.25, 8.4, CF(0, 0.12, 0), rgb(60, 92, 76))
	round(m, 5, 1.6, CF(0, 2.5, 0), rgb(244, 236, 220), {collide = true})
	ball(m, V(6.4, 3, 6.4), CF(0, 5.4, 0), MOON.violet)
	ball(m, V(5.6, 0.8, 5.6), CF(0, 4.3, 0), MOON.lilac, true)
	for i = 0, 5 do
		local a = i / 6 * TAU
		ball(m, V(0.9, 0.5, 0.9), CF(math.cos(a) * 2, 6.5, math.sin(a) * 2), WHITE)
	end
	for i = 0, 7 do
		local a = i / 8 * TAU + 0.2
		mushroom(m, CF(math.cos(a) * 3.6, 0.2, math.sin(a) * 3.6), rng:NextNumber(0.8, 1.3), i % 2 == 0 and MOON.glowMint or MOON.lilac, true)
	end
	local fx = carrier(m, V(8, 4, 8), CF(0, 3, 0))
	emitter(fx, {
		Texture = "rbxasset://textures/particles/forcefield_glow_main.dds", Color = ColorSequence.new(rgb(220, 255, 140)), LightEmission = 1, Rate = 5,
		Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(0.3, 0.9), SpreadAngle = Vector2.new(180, 180), Drag = 1,
		Size = seq(0, 0.45, 0.4, 0),
	})
	return finish(m), {}
end

Builders.luckymoon.landmarks = {moonGate, wishingWell, mushroomRing}

function Builders.luckymoon.scatter(rng: Random): Model
	local m = newModel("Scatter")
	if rng:NextNumber() < 0.55 then
		for _ = 1, rng:NextInteger(2, 3) do
			clover(m, CF(rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-0.8, 0.8)) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), rng:NextNumber(0.9, 1.4), rng:NextNumber() < 0.5 and MOON.mint or MOON.mintDark)
		end
	else
		mushroom(m, CF(0, 0, 0), rng:NextNumber(1, 1.5), MOON.lilac, true)
		mushroom(m, CF(0.9, 0, 0.5), rng:NextNumber(0.6, 0.9), MOON.glowMint, true)
	end
	return finish(m)
end

function Builders.luckymoon.pickup(_variant: number): Model
	local m = newModel("Pickup")
	local core = neonTile(m, V(1, 1.6, 1), CFrame.Angles(0, rad(45), 0), MOON.lilac)
	neonTile(m, V(0.7, 1.1, 0.7), CF(0.55, -0.35, 0) * CFrame.Angles(0, 0, rad(-25)), rgb(220, 200, 255))
	neonTile(m, V(0.6, 0.9, 0.6), CF(-0.5, -0.45, 0.2) * CFrame.Angles(rad(15), 0, rad(30)), MOON.glowMint)
	light(core, MOON.lilac, 10, 1.4)
	emitter(core, {
		Texture = SPARKLE, Color = ColorSequence.new(MOON.lilac, MOON.glowMint), LightEmission = 1, Rate = 4,
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0.4, 1), SpreadAngle = Vector2.new(180, 180), Size = seq(0.45, 0),
	})
	return finish(m)
end

-- =================================================================================================
-- Turbo-Bruten: "Turbo-Bruterei" (Lava-Werkstatt)
-- =================================================================================================
local FORGE = {
	lava = rgb(255, 110, 36), ember = rgb(255, 170, 70), basalt = rgb(52, 44, 46), rock = rgb(84, 72, 72),
	metal = rgb(128, 134, 148), steel = rgb(96, 100, 114), stripe = rgb(255, 196, 40), dark = rgb(30, 26, 28),
}

Builders.turbohatch = {}

local function steam(part: BasePart, rate: number)
	emitter(part, {
		Texture = SMOKE, Color = ColorSequence.new(rgb(236, 232, 228), rgb(180, 176, 172)), LightEmission = 0.05, Rate = rate,
		Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(2.5, 4), SpreadAngle = Vector2.new(12, 12),
		Size = seq(0.8, 3), Transparency = seq(0.45, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
	})
end

local function embers(part: BasePart, rate: number)
	emitter(part, {
		Texture = SPARKLE, Color = ColorSequence.new(FORGE.ember, FORGE.lava), LightEmission = 1, Rate = rate,
		Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(35, 35),
		Size = seq(0.35, 0), Acceleration = V(0, 1.5, 0),
	})
end

function Builders.turbohatch.centerpiece(): (Model, {any})
	local m = newModel("Centerpiece")
	local anims = {}
	-- Halterung: Ring mit drei Armen
	round(m, 0.8, 11, CF(0, 41, 0), FORGE.steel, {material = "Metal"})
	round(m, 0.5, 11.6, CF(0, 41.2, 0), FORGE.stripe, {material = "Metal"})
	for i = 0, 2 do
		local a = i / 3 * TAU
		local p = V(math.cos(a) * 4.8, 0, math.sin(a) * 4.8)
		tile(m, V(0.9, 9, 0.9), CF(p + V(0, 45.2, 0)) * CFrame.Angles(0, -a, rad(14)), FORGE.metal, {material = "Metal"})
	end
	-- Gluehendes Lava-Ei mit dunklen Rissen
	local egg = newModel("LavaEgg", m)
	local eggCF = CF(0, 48, 0)
	local shell = ball(egg, V(9, 12, 9), eggCF, FORGE.lava, true)
	light(shell, FORGE.ember, 50, 2)
	local rng = Random.new(19)
	for _ = 1, 14 do
		local a = rng:NextNumber(0, TAU)
		local y = rng:NextNumber(-4.4, 4.4)
		local r = 4.5 * math.sqrt(math.max(0.05, 1 - (y / 6) ^ 2))
		tile(egg, V(0.35, rng:NextNumber(1.6, 3), 0.25), eggCF * CF(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, rng:NextNumber(-0.7, 0.7)), FORGE.basalt)
	end
	finish(egg, eggCF)
	table.insert(anims, {target = egg, rel = eggCF, spin = V(0, 0.5, 0), bob = {0.5, 2.2, 0}})
	-- zwei Zahnraeder drehen sich gegeneinander
	local left = gear(m, CF(-9.6, 48, 0), 4.2, 1, FORGE.metal, 14, FORGE.lava)
	local right = gear(m, CF(9.6, 48, 0), 4.2, 1, FORGE.metal, 14, FORGE.lava)
	table.insert(anims, {target = left, rel = CF(-9.6, 48, 0), spin = V(0, 0, 0.9)})
	table.insert(anims, {target = right, rel = CF(9.6, 48, 0), spin = V(0, 0, -0.9)})
	local small = gear(m, CF(0, 56.5, 0), 2.4, 0.8, FORGE.stripe, 10, FORGE.dark)
	table.insert(anims, {target = small, rel = CF(0, 56.5, 0), spin = V(0, 0, -1.6)})
	local fx = carrier(m, V(10, 1, 10), CF(0, 41.8, 0))
	steam(fx, 6)
	local glowFx = carrier(m, V(9, 10, 9), CF(0, 48, 0))
	embers(glowFx, 14)
	return finish(m), anims
end

function Builders.turbohatch.planter(index: number): (Model, {any})
	local m = newModel("Planter")
	local rng = Random.new(index * 53)
	for i = 0, 7 do
		local a = i / 8 * TAU
		rock(m, CF(math.cos(a) * 2.4, 0.6, math.sin(a) * 1.5), V(1.4, rng:NextNumber(1, 1.6), 1.2), i % 2 == 0 and FORGE.basalt or FORGE.rock, rng)
	end
	brick(m, V(5.4, 0.6, 3.4), CF(0, 0.3, 0), FORGE.basalt, {collide = true})
	local pool = neonTile(m, V(3.6, 0.3, 2), CF(0, 0.75, 0), FORGE.lava)
	light(pool, FORGE.ember, 12, 1.2)
	local fx = carrier(m, V(3, 0.4, 1.6), CF(0, 1, 0))
	if index % 2 == 1 then
		steam(fx, 3)
	end
	embers(fx, 3)
	return finish(m), {}
end

-- Turbo-Brutmaschine: Kessel mit Schornsteinen, Fenster mit gluehendem Ei, Foerderband
local function machine(): (Model, {any})
	local m = newModel("Machine")
	brick(m, V(7, 5, 5), CF(0, 2.5, 0.6), FORGE.steel, {collide = true})
	for y = 0.6, 4.4, 1.9 do
		tile(m, V(7.1, 0.35, 5.1), CF(0, y, 0.6), FORGE.stripe)
	end
	tile(m, V(3.2, 3, 0.3), CF(0, 2.8, -1.95), FORGE.dark)
	local egg = ball(m, V(1.8, 2.4, 1.8), CF(0, 2.8, -1.4), FORGE.lava, true)
	light(egg, FORGE.ember, 14, 1.4)
	tile(m, V(3.6, 0.35, 0.4), CF(0, 4.4, -2), FORGE.metal, {material = "Metal"})
	tile(m, V(3.6, 0.35, 0.4), CF(0, 1.2, -2), FORGE.metal, {material = "Metal"})
	for x = -2.4, 2.4, 4.8 do
		local chimney = round(m, 4, 1.4, CF(x, 7, 1.6), FORGE.metal, {material = "Metal"})
		round(m, 0.5, 1.8, CF(x, 9.1, 1.6), FORGE.dark, {material = "Metal"})
		local top = carrier(m, V(1, 0.4, 1), CF(x, 9.5, 1.6))
		steam(top, 3)
		chimney.Name = "Chimney"
	end
	for i = 0, 2 do
		neonTile(m, V(0.5, 0.5, 0.2), CF(-2.6 + i * 0.7, 4.4, -1.95), i == 1 and rgb(120, 255, 120) or FORGE.ember)
	end
	-- Foerderband mit Eiern
	tile(m, V(2.2, 0.6, 4), CF(4.6, 1, -1), FORGE.dark)
	for z = -2.4, 0.6, 1.5 do
		ball(m, V(0.9, 1.2, 0.9), CF(4.6, 1.9, z), z < 0 and rgb(255, 236, 200) or FORGE.ember, z >= 0)
	end
	local gearModel = gear(m, CF(-3.6, 2.6, -1.4) * CFrame.Angles(0, rad(90), 0), 1.4, 0.4, FORGE.metal, 10, FORGE.lava)
	return finish(m), {{target = gearModel, rel = CF(-3.6, 2.6, -1.4) * CFrame.Angles(0, rad(90), 0), spin = V(0, 0, 2)}}
end

-- Riesenzahnrad: grosses und kleines Zahnrad greifen ineinander
local function bigGear(): (Model, {any})
	local m = newModel("BigGear")
	brick(m, V(7, 1, 3), CF(0, 0.5, 0), FORGE.basalt, {collide = true})
	brick(m, V(1, 6, 1), CF(-1.4, 4, 0.9), FORGE.steel)
	brick(m, V(1, 4, 1), CF(2.8, 3, 0.9), FORGE.steel)
	local big = gear(m, CF(-1.4, 6, 0), 3.6, 1, FORGE.metal, 16, FORGE.lava)
	local small = gear(m, CF(3.2, 4.4, 0), 1.8, 0.9, FORGE.stripe, 10, FORGE.dark)
	return finish(m), {
		{target = big, rel = CF(-1.4, 6, 0), spin = V(0, 0, 0.6)},
		{target = small, rel = CF(3.2, 4.4, 0), spin = V(0, 0, -1.2)},
	}
end

-- Lavabecken mit blubbernder Lava
local function lavaPool(): (Model, {any})
	local m = newModel("LavaPool")
	local rng = Random.new(37)
	for i = 0, 11 do
		local a = i / 12 * TAU
		rock(m, CF(math.cos(a) * 3.8, 0.7, math.sin(a) * 3.8), V(rng:NextNumber(1.8, 2.6), rng:NextNumber(1.2, 2), rng:NextNumber(1.6, 2.2)), i % 2 == 0 and FORGE.basalt or FORGE.rock, rng)
	end
	local lava = round(m, 0.4, 7, CF(0, 0.6, 0), FORGE.lava, {material = "Neon"})
	lava.CastShadow = false
	light(lava, FORGE.ember, 24, 1.8)
	rock(m, CF(-1.2, 1, 0.8), V(1.6, 1.2, 1.4), FORGE.basalt, rng)
	rock(m, CF(1.4, 0.9, -1), V(1.2, 1, 1.2), FORGE.rock, rng)
	local fx = carrier(m, V(6, 0.4, 6), CF(0, 0.9, 0))
	emitter(fx, {
		Texture = FIRE, Color = ColorSequence.new(FORGE.ember, FORGE.lava), LightEmission = 0.9, Rate = 8,
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 2.4), SpreadAngle = Vector2.new(10, 10),
		Size = seq(0.9, 0.4, 0), Transparency = seq(0.2, 1),
	})
	embers(fx, 5)
	return finish(m), {}
end

Builders.turbohatch.landmarks = {machine, bigGear, lavaPool}

function Builders.turbohatch.scatter(rng: Random): Model
	local m = newModel("Scatter")
	local base = rock(m, CF(0, 0.5, 0), V(rng:NextNumber(1.6, 2.4), rng:NextNumber(1, 1.4), rng:NextNumber(1.4, 2)), FORGE.basalt, rng)
	neonTile(m, V(0.25, 0.3, 1.6), base.CFrame * CF(0, base.Size.Y / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), FORGE.lava)
	if rng:NextNumber() < 0.3 then
		local vent = carrier(m, V(0.8, 0.4, 0.8), CF(0, 1.2, 0))
		steam(vent, 1.5)
	end
	return finish(m)
end

function Builders.turbohatch.pickup(_variant: number): Model
	local m = newModel("Pickup")
	local g = gear(m, CFrame.identity, 0.85, 0.35, FORGE.metal, 8, FORGE.lava)
	local core = neonTile(g, V(0.5, 0.5, 0.5), CFrame.identity, FORGE.lava)
	light(core, FORGE.ember, 9, 1.4)
	embers(core, 3)
	return finish(m)
end

-- =================================================================================================
-- Candy-Event: "Zuckerland"
-- =================================================================================================
local SUGAR = {
	pink = rgb(255, 120, 180), rose = rgb(255, 176, 214), mint = rgb(130, 230, 200), lemon = rgb(255, 226, 110),
	sky = rgb(130, 200, 255), grape = rgb(190, 150, 255), white = WHITE, red = rgb(255, 86, 120),
}
local SPRINKLES = {SUGAR.pink, SUGAR.mint, SUGAR.lemon, SUGAR.sky, SUGAR.grape}

Builders.candy = {}

function Builders.candy.centerpiece(): (Model, {any})
	local m = newModel("Centerpiece")
	local anims = {}
	local cf = CF(0, 52, 0)
	local disc = swirl(m, cf, 14, 1.4, {SUGAR.pink, SUGAR.white, SUGAR.mint, SUGAR.white})
	table.insert(anims, {target = disc, rel = cf, spin = V(0, 0.45, 0)})
	local ringModel = newModel("SugarRing", m)
	for i = 0, 17 do
		local a = i / 18 * TAU
		ball(ringModel, V(1.4, 1.4, 1.4), CF(math.cos(a) * 9, 44, math.sin(a) * 9), SPRINKLES[(i % #SPRINKLES) + 1])
	end
	finish(ringModel, CF(0, 44, 0))
	table.insert(anims, {target = ringModel, rel = CF(0, 44, 0), spin = V(0, -0.35, 0)})
	for i = 1, 6 do
		local candyModel = newModel("Candy", m)
		wrapped(candyModel, CF(0, 47, 0), 1.6, SPRINKLES[(i % #SPRINKLES) + 1])
		finish(candyModel, CF(0, 47, 0))
		table.insert(anims, {target = candyModel, rel = CF(0, 46 + (i % 2) * 3, 0), orbit = {13, 0.5, i / 6 * TAU}, spin = V(0.8, 0, 0)})
	end
	local fx = carrier(m, V(26, 4, 26), CF(0, 50, 0))
	emitter(fx, {
		Texture = Theme.Star.Texture, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, SUGAR.pink), ColorSequenceKeypoint.new(0.33, SUGAR.lemon),
			ColorSequenceKeypoint.new(0.66, SUGAR.mint), ColorSequenceKeypoint.new(1, SUGAR.sky),
		}),
		LightEmission = 0.6, Rate = 12, Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180), Size = seq(0, 0.8, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
	})
	return finish(m), anims
end

-- Vorhandene Candy-Deko passend skaliert einsetzen
local function decorFit(id: string, maxWidth: number, maxHeight: number, minScale: number?): Model
	local holder = newModel(id)
	local item = DecorBuilder.item(id)
	if item then
		for _, part in ipairs(item:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
		local _, size = item:GetBoundingBox()
		local scale = math.min(1.8, maxWidth / math.max(size.X, size.Z, 0.1), maxHeight / math.max(size.Y, 0.1))
		scale = math.max(minScale or 0.5, scale)
		item:PivotTo(CFrame.identity)
		item:ScaleTo(scale)
		item:PivotTo(CFrame.identity)
		item.Parent = holder
	end
	return finish(holder)
end

function Builders.candy.planter(index: number): (Model, {any})
	local ids = {"cupcake", "gummybear", "lollipop", "candycane"}
	return decorFit(ids[((index - 1) % #ids) + 1], 5, 6.5), {}
end

Builders.candy.landmarks = {
	function(): (Model, {any})
		return decorFit("gingerhouse", 10, 12), {}
	end,
	function(): (Model, {any})
		return decorFit("candytree", 9, 13), {}
	end,
	function(): (Model, {any})
		return decorFit("rainbowarch", 11, 12), {}
	end,
}

function Builders.candy.scatter(rng: Random): Model
	local m = newModel("Scatter")
	for _ = 1, rng:NextInteger(2, 3) do
		local size = rng:NextNumber(0.8, 1.3)
		ball(m, V(size, size * 0.85, size), CF(rng:NextNumber(-0.8, 0.8), size * 0.4, rng:NextNumber(-0.8, 0.8)), SPRINKLES[rng:NextInteger(1, #SPRINKLES)])
	end
	return finish(m)
end

function Builders.candy.pickup(variant: number): Model
	local m = DecorBuilder.candyPickup(((variant - 1) % 4) + 1)
	for _, part in ipairs(m:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	m:PivotTo(CFrame.identity)
	return m
end

-- =================================================================================================
-- Event-Stand: Pavillon mit dem Event-Ei in der Mitte
-- =================================================================================================
function EventWorldBuilder.stand(themeId: string, eggModel: Model?): (Model, {any})
	local pal = PALETTES[themeId] or PALETTES.starfall
	local m = newModel("EventStand")
	local anims = {}
	round(m, 0.6, 9.4, CF(0, 0.3, 0), pal.base, {collide = true})
	round(m, 0.9, 8, CF(0, 1.05, 0), pal.stone, {collide = true})
	-- Leuchtringe liegen in den Scheiben: sichtbar ist nur ein schmaler Rand, keine leuchtende Flaeche
	local edge = round(m, 0.2, 8.3, CF(0, 1.38, 0), pal.glow, {material = "Neon"})
	edge.CastShadow = false
	-- Podest mit Samtkissen: das Kissen setzt das Ei in jeder Event-Welt farblich ab
	round(m, 1.6, 3.4, CF(0, 2.3, 0), pal.base)
	round(m, 0.3, 3.8, CF(0, 3.2, 0), pal.glow, {material = "Neon"})
	round(m, 0.4, 3, CF(0, 3.5, 0), pal.cushion)
	-- vier Pfosten, hohes Dach: das Ei (gut 5 Studs) passt samt Wippen ganz darunter
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		local p = V(math.cos(a) * 3.3, 0, math.sin(a) * 3.3)
		brick(m, V(0.8, 8.2, 0.8), CF(p + V(0, 5.6, 0)), pal.post, {collide = true})
		-- Schmuck aussen auf dem Dachrand (ausserhalb der Kuppel, damit man ihn sieht)
		local rim = V(math.cos(a) * 4.2, 0, math.sin(a) * 4.2)
		ornament(themeId, m, CF(rim + V(0, 11, 0)) * CFrame.Angles(0, -a + math.pi / 2, 0), 1.3)
	end
	round(m, 0.6, 9, CF(0, 10, 0), pal.roof)
	ball(m, V(8, 3.6, 8), CF(0, 11.1, 0), Theme.lighten(pal.roof, 0.12))
	round(m, 0.2, 9.2, CF(0, 10, 0), pal.glow, {material = "Neon"})
	local topper = ornament(themeId, m, CF(0, 14.2, 0), 2.6)
	table.insert(anims, {target = topper, rel = CF(0, 14.2, 0), spin = V(0, 1.1, 0)})
	-- Licht: fast neutral, damit das Ei seine eigenen Farben zeigt, dazu ein Spot von oben aufs Ei
	local lamp = carrier(m, V(1, 1, 1), CF(0, 9, 0), "Lamp")
	light(lamp, pal.glow:Lerp(WHITE, 0.7), 14, 0.8)
	local spotCarrier = carrier(m, V(1, 0.2, 1), CF(0, 9.5, 0), "EggSpot")
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 70
	spot.Range = 9
	spot.Brightness = 2.4
	spot.Color = rgb(255, 248, 236)
	spot.Shadows = false
	spot.Parent = spotCarrier
	-- feines Funkeln rund ums Ei
	local sparkle = carrier(m, V(3.6, 4.6, 3.6), CF(0, 6.3, 0), "EggSparkle")
	emitter(sparkle, {
		Texture = SPARKLE, Color = ColorSequence.new(WHITE, pal.accent), LightEmission = 1, Rate = 5,
		Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.2, 0.6), SpreadAngle = Vector2.new(180, 180),
		Size = seq(0, 0.45, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
	})
	if eggModel then
		-- sehr hohe Eier (z. B. mit Schleife obendrauf) passend verkleinern, damit sie nicht ins Dach ragen
		local _, eggSize = eggModel:GetBoundingBox()
		local room = 5.2
		if eggSize.Y > room then
			eggModel:ScaleTo(eggModel:GetScale() * room / eggSize.Y)
		end
		eggModel:PivotTo(CF(0, 3.95, 0))
		eggModel.Parent = m
		-- Umriss, damit das Ei auch nachts und vor gleichfarbigem Hintergrund klar zu sehen ist
		local outline = Instance.new("Highlight")
		outline.Name = "EggOutline"
		outline.Adornee = eggModel
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.FillColor = WHITE
		outline.FillTransparency = 0.88
		outline.OutlineColor = pal.accent
		outline.OutlineTransparency = 0.15
		outline.Parent = eggModel
		table.insert(anims, {target = eggModel, rel = CF(0, 3.95, 0), spin = V(0, 0.8, 0), bob = {0.22, 1.6, 0}})
	end
	local info = carrier(m, V(1, 1, 1), CF(0, 17.6, 0), "InfoAnchor")
	info.Transparency = 1
	local prompt = carrier(m, V(3, 3, 3), CF(0, 3.4, 0), "PromptAnchor")
	prompt.Transparency = 1
	return finish(m), anims
end

-- Oeffentliche Bau-Funktionen ------------------------------------------------------------------
function EventWorldBuilder.has(themeId: string): boolean
	return Builders[themeId] ~= nil
end

function EventWorldBuilder.centerpiece(themeId: string): (Model, {any})
	local model, anims = Builders[themeId].centerpiece()
	local palette = PALETTES[themeId]
	for _, entry in anims do
		if entry.orbit and entry.orbit[1] > 5 then entry.flight = true end
	end
	-- A larger silhouette on the outer flight path reads from the farm roads.
	local high = CF(0, 61, 0)
	local emblem = ornament(themeId, model, high, 7)
	for side = -1, 1, 2 do
		local fin = tile(emblem, V(2.9, 0.65, 1.25), high * CF(side*3.7, -0.45, 0.5) * CFrame.Angles(0,side*0.38,side*0.18), palette.post)
		trail(fin, palette.glow, palette.accent, 0.8, 0.55)
	end
	table.insert(anims, {target=emblem, rel=high, orbit={20,0.34,0.8}, flight=true, bob={0.6,1.1,0}})
	return model, anims
end

function EventWorldBuilder.planter(themeId: string, index: number): (Model, {any})
	return Builders[themeId].planter(index)
end

function EventWorldBuilder.landmark(themeId: string, index: number): (Model, {any})
	local list = Builders[themeId].landmarks
	return list[((index - 1) % #list) + 1]()
end

function EventWorldBuilder.scatter(themeId: string, rng: Random): Model
	return Builders[themeId].scatter(rng)
end

function EventWorldBuilder.pickup(themeId: string, variant: number): Model
	local m = Builders[themeId].pickup(variant)
	for _, part in ipairs(m:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CastShadow = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	return m
end

return EventWorldBuilder
