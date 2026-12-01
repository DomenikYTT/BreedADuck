-- Brutplatz-Modelle im Noppen-Stil: Sockel (Skin) + Fortschrittsring aus 16 Segmenten, die mit
-- dem Brueten nacheinander aufleuchten + kreisender Lichtring + Deko + Partikel-Effekt.
-- Lokale Koordinaten: Ursprung = Boden in der Mitte, das Ei sitzt auf Hoehe built.eggY.
--   IncubatorBuilder.build(style, opts)      -> built
--   IncubatorBuilder.setProgress(built, p)   -> Segmente 0..1 aufleuchten lassen
--   IncubatorBuilder.setColor(built, color)  -> Leuchtfarbe wechseln (Regenbogen)
--   IncubatorBuilder.setRate(built, factor)  -> Effekt-Staerke (steigt mit dem Fortschritt)
local Root = script.Parent.Parent
local PartKit = require(script.Parent.PartKit)
local Theme = require(Root.Shared.Theme)
local IncubatorData = require(Root.Shared.IncubatorData)

local IncubatorBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad
local rgb = Color3.fromRGB
local brick, plate, tile, glow, round = PartKit.brick, PartKit.plate, PartKit.tile, PartKit.glow, PartKit.round
local WHITE = Color3.new(1, 1, 1)
local SEGMENTS = 16
local UNLIT = rgb(70, 66, 84)

local function around(angle: number, radius: number, y: number): CFrame
	return CFrame.Angles(0, angle, 0) * CF(0, y, radius)
end

-- Sockel ---------------------------------------------------------------------------------------
-- Jeder Skin baut in m und liefert: Ei-Hoehe, Ring-Radius, Ring-Hoehe, Liste getoenter Teile
local Skins = {}

function Skins.stone(m: Model, accent: Color3): (number, number, number, {BasePart})
	local stone = Theme.World.Stone
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		brick(m, V(2.1, 0.8, 0.95), around(a, 2.25, 0.4), i % 2 == 0 and stone[1] or stone[2], {studs = "top"})
	end
	plate(m, V(3.8, 0.45, 3.8), CF(0, 0.62, 0) * CFrame.Angles(0, rad(45), 0), stone[2])
	local inner = plate(m, V(2.9, 0.3, 2.9), CF(0, 0.95, 0), accent:Lerp(WHITE, 0.45))
	return 1.15, 2.25, 0.85, {inner}
end

function Skins.nest(m: Model, accent: Color3): (number, number, number, {BasePart})
	local wood = Theme.World.Wood
	for i = 0, 3 do
		brick(m, V(1.28, 0.5, 5.4), CF((i - 1.5) * 1.3, 0.25, 0), i % 2 == 0 and wood[1] or wood[2], {studs = "top"})
	end
	local rng = Random.new(7)
	local straw = {rgb(236, 196, 96), rgb(214, 168, 72), rgb(246, 214, 120)}
	for layer = 0, 1 do
		local count = layer == 0 and 14 or 12
		for i = 1, count do
			local a = (i + layer * 0.5) / count * math.pi * 2
			local r = layer == 0 and 1.9 or 1.65
			tile(m, V(1.5, 0.32, 0.42), around(a, r, 0.68 + layer * 0.26) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rad(90) + rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.2, 0.2)), straw[rng:NextInteger(1, 3)])
		end
	end
	round(m, 0.3, 2.6, CF(0, 0.62, 0), rgb(214, 168, 72))
	local ribbon = tile(m, V(5.5, 0.12, 0.3), CF(0, 0.51, 2.55), accent:Lerp(WHITE, 0.2))
	return 0.95, 2.62, 0.56, {ribbon}
end

function Skins.flower(m: Model, accent: Color3): (number, number, number, {BasePart})
	round(m, 0.32, 5.9, CF(0, 0.16, 0), rgb(140, 96, 60))
	round(m, 0.5, 5.3, CF(0, 0.55, 0), rgb(110, 200, 90), {material = "Grass"})
	local rng = Random.new(11)
	local petals = {rgb(255, 120, 170), rgb(255, 214, 80), WHITE, rgb(180, 130, 255), rgb(255, 150, 90)}
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local r = 2.15 + rng:NextNumber(-0.15, 0.15)
		local h = rng:NextNumber(0.5, 0.85)
		tile(m, V(0.14, h, 0.14), around(a, r, 0.8 + h / 2), rgb(70, 160, 70))
		brick(m, V(0.55, 0.28, 0.55), around(a, r, 0.8 + h + 0.12) * CFrame.Angles(0, rad(45), 0), petals[rng:NextInteger(1, #petals)], {studs = "none"})
		tile(m, V(0.22, 0.1, 0.22), around(a, r, 0.8 + h + 0.3), rgb(255, 220, 90))
	end
	local heart = round(m, 0.12, 2.2, CF(0, 0.85, 0), accent:Lerp(WHITE, 0.55))
	return 0.95, 2.75, 0.38, {heart}
end

function Skins.ice(m: Model, accent: Color3): (number, number, number, {BasePart})
	round(m, 0.7, 5.3, CF(0, 0.35, 0), rgb(170, 222, 255), {material = "Ice"})
	round(m, 0.25, 4.3, CF(0, 0.82, 0), rgb(245, 250, 255), {material = "Snow"})
	local rng = Random.new(5)
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + 0.2
		local h = rng:NextNumber(1.3, 2.3)
		local crystal = brick(m, V(0.55, h, 0.55), around(a, 2.15, 0.6 + h / 2) * CFrame.Angles(rad(-14), rad(45), 0), rgb(150, 214, 255), {studs = "none", material = "Glass", transparency = 0.25})
		crystal.Reflectance = 0.15
	end
	local glowRing = round(m, 0.08, 3.4, CF(0, 0.97, 0), accent:Lerp(WHITE, 0.4), {material = "Neon"})
	return 1.05, 2.68, 0.72, {glowRing}
end

function Skins.lava(m: Model, accent: Color3): (number, number, number, {BasePart})
	local rock = {rgb(62, 52, 58), rgb(84, 70, 74), rgb(48, 40, 46)}
	round(m, 0.5, 4.8, CF(0, 0.25, 0), rock[3])
	round(m, 0.16, 3.9, CF(0, 0.56, 0), rgb(255, 120, 30), {material = "Neon"})
	local rng = Random.new(3)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local s = rng:NextNumber(0.8, 1.2)
		brick(m, V(1.4 * s, 0.9 * s, 1.0 * s), around(a, 2.25, 0.45 * s) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 1), 0), rock[rng:NextInteger(1, 3)], {studs = "top"})
		if i % 3 == 0 then
			glow(m, V(0.12, 0.5, 0.12), around(a, 2.55, 0.7), rgb(255, 150, 40))
		end
	end
	local core = round(m, 0.2, 2.2, CF(0, 0.66, 0), accent:Lerp(rgb(255, 130, 40), 0.5), {material = "Neon"})
	return 0.95, 2.95, 0.3, {core}
end

function Skins.candy(m: Model, accent: Color3): (number, number, number, {BasePart})
	round(m, 0.7, 5.2, CF(0, 0.35, 0), rgb(255, 172, 210))
	round(m, 0.22, 5.45, CF(0, 0.76, 0), WHITE)
	local rng = Random.new(9)
	local sprinkle = {rgb(255, 90, 120), rgb(90, 200, 255), rgb(255, 220, 80), rgb(140, 220, 110)}
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		tile(m, V(0.32, 0.08, 0.1), around(a, rng:NextNumber(1.6, 2.4), 0.9) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), sprinkle[rng:NextInteger(1, 4)])
	end
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + rad(45)
		for s = 0, 5 do
			round(m, 0.4, 0.42, around(a, 2.6, 0.2 + s * 0.4), s % 2 == 0 and rgb(230, 40, 60) or WHITE)
		end
		brick(m, V(0.42, 0.42, 0.7), around(a, 2.45, 2.55), rgb(230, 40, 60), {studs = "none"})
	end
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		PartKit.ball(m, V(0.55, 0.45, 0.55), around(a, 1.85, 1.05), sprinkle[(i % 4) + 1], "SmoothPlastic")
	end
	local icing = round(m, 0.1, 2.4, CF(0, 0.9, 0), accent:Lerp(WHITE, 0.5))
	return 0.95, 2.3, 0.9, {icing}
end

function Skins.gold(m: Model, accent: Color3): (number, number, number, {BasePart})
	local gold, deep = rgb(255, 200, 60), rgb(232, 160, 30)
	plate(m, V(5.2, 0.5, 5.2), CF(0, 0.25, 0), deep)
	plate(m, V(4.2, 0.5, 4.2), CF(0, 0.75, 0), gold)
	plate(m, V(3.0, 0.4, 3.0), CF(0, 1.2, 0), gold:Lerp(WHITE, 0.2))
	for i = 0, 3 do
		local corner = CFrame.Angles(0, i * math.pi / 2 + rad(45), 0) * CF(0, 0, 3.05)
		brick(m, V(1.1, 0.45, 0.55), corner * CF(0, 0.72, 0), gold, {studs = "top", material = "Foil"})
		brick(m, V(1.1, 0.45, 0.55), corner * CF(0, 0.72, 0.6), gold, {studs = "top", material = "Foil"})
		brick(m, V(1.1, 0.45, 0.55), corner * CF(0, 1.17, 0.3), deep, {studs = "top", material = "Foil"})
	end
	local gems = {}
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2
		table.insert(gems, glow(m, V(0.4, 0.4, 0.4), around(a, 2.12, 0.78) * CFrame.Angles(rad(45), 0, rad(45)), accent))
	end
	return 1.4, 1.83, 1.02, gems
end

function Skins.royal(m: Model, accent: Color3): (number, number, number, {BasePart})
	local gold = rgb(255, 200, 60)
	round(m, 0.5, 5.3, CF(0, 0.25, 0), gold)
	round(m, 0.5, 4.7, CF(0, 0.75, 0), rgb(120, 50, 170), {material = "Fabric"})
	PartKit.ball(m, V(3.3, 0.9, 3.3), CF(0, 1.1, 0), rgb(200, 40, 70), "Fabric")
	local jewels = {}
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + rad(45)
		brick(m, V(0.5, 2.1, 0.5), around(a, 2.45, 1.05), gold, {studs = "top"})
		table.insert(jewels, glow(m, V(0.5, 0.5, 0.5), around(a, 2.45, 2.4) * CFrame.Angles(rad(45), 0, rad(45)), accent))
	end
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		tile(m, V(0.9, 0.18, 0.2), around(a, 2.62, 0.55), rgb(255, 230, 150))
	end
	return 1.5, 2.45, 1.02, jewels
end

function Skins.cosmic(m: Model, accent: Color3): (number, number, number, {BasePart})
	round(m, 0.45, 4.9, CF(0, 0.65, 0), rgb(42, 30, 86))
	-- Leuchtrand: liegt tiefer als die Scheibe, so bleibt nur ein schmaler Ring sichtbar
	local rim = round(m, 0.14, 5.2, CF(0, 0.58, 0), accent, {material = "Neon"})
	round(m, 0.3, 2.2, CF(0, 0.25, 0), rgb(30, 20, 60))
	local rng = Random.new(13)
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		glow(m, V(0.18, 0.12, 0.18), around(a, rng:NextNumber(0.6, 2.1), 0.9), rng:NextNumber() < 0.5 and WHITE or rgb(255, 230, 140))
	end
	return 1.15, 2.2, 0.9, {rim}
end

function Skins.shadow(m: Model, accent: Color3): (number, number, number, {BasePart})
	local obsidian = {rgb(24, 18, 34), rgb(40, 30, 56)}
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		brick(m, V(2.1, 0.9, 0.95), around(a, 2.2, 0.45), obsidian[i % 2 + 1], {studs = "top"})
	end
	plate(m, V(3.6, 0.45, 3.6), CF(0, 0.68, 0) * CFrame.Angles(0, rad(45), 0), obsidian[2])
	local runes = {}
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + rad(45)
		PartKit.wedge(m, V(0.7, 2.2, 0.9), around(a, 2.7, 1.1) * CFrame.Angles(0, math.pi, 0), obsidian[1], "SmoothPlastic")
		table.insert(runes, glow(m, V(0.5, 0.08, 0.5), around(a, 1.3, 0.92) * CFrame.Angles(0, rad(45), 0), accent:Lerp(rgb(255, 80, 200), 0.5)))
	end
	return 1.2, 2.2, 0.92, runes
end

-- Deko -----------------------------------------------------------------------------------------
local Decor = {}

function Decor.flowers(m: Model, _accent: Color3, r: number)
	local colors = {rgb(255, 120, 170), rgb(255, 220, 80), rgb(190, 140, 255)}
	for i, a in ipairs({rad(150), rad(200), rad(250)}) do
		tile(m, V(0.14, 0.8, 0.14), around(a, r, 0.4), rgb(70, 160, 70))
		brick(m, V(0.6, 0.3, 0.6), around(a, r, 0.92) * CFrame.Angles(0, rad(45), 0), colors[i], {studs = "none"})
		tile(m, V(0.24, 0.1, 0.24), around(a, r, 1.1), rgb(255, 230, 120))
	end
end

function Decor.mushrooms(m: Model, _accent: Color3, r: number)
	for i, a in ipairs({rad(140), rad(185), rad(225)}) do
		local s = i == 2 and 1.25 or 0.9
		round(m, 0.6 * s, 0.35 * s, around(a, r, 0.3 * s), rgb(250, 244, 230))
		PartKit.ball(m, V(1.0 * s, 0.55 * s, 1.0 * s), around(a, r, 0.68 * s), rgb(230, 50, 60), "SmoothPlastic")
		tile(m, V(0.18 * s, 0.06, 0.18 * s), around(a, r, 0.93 * s) * CF(0.18 * s, 0, 0.1 * s), WHITE)
		tile(m, V(0.14 * s, 0.06, 0.14 * s), around(a, r, 0.9 * s) * CF(-0.22 * s, 0, -0.12 * s), WHITE)
	end
end

function Decor.candles(m: Model, _accent: Color3, r: number)
	for i, a in ipairs({rad(135), rad(180), rad(225)}) do
		local h = 0.7 + i % 2 * 0.45
		round(m, h, 0.45, around(a, r, h / 2), rgb(255, 244, 224))
		glow(m, V(0.18, 0.32, 0.18), around(a, r, h + 0.2), rgb(255, 170, 60))
	end
end

function Decor.crystals(m: Model, accent: Color3, r: number): {BasePart}
	local tinted = {}
	for i, a in ipairs({rad(140), rad(185), rad(230)}) do
		local h = 0.9 + (i % 2) * 0.6
		table.insert(tinted, glow(m, V(0.42, h, 0.42), around(a, r, h / 2) * CFrame.Angles(rad(-10), rad(45), rad(8)), accent))
		table.insert(tinted, glow(m, V(0.3, h * 0.6, 0.3), around(a + 0.18, r + 0.25, h * 0.3) * CFrame.Angles(rad(18), rad(45), 0), accent:Lerp(WHITE, 0.3)))
	end
	return tinted
end

function Decor.ducklings(m: Model, _accent: Color3, r: number)
	for _, a in ipairs({rad(150), rad(210)}) do
		local base = around(a, r, 0) * CFrame.Angles(0, math.pi, 0)
		brick(m, V(0.8, 0.55, 1.0), base * CF(0, 0.3, 0), rgb(255, 214, 60), {studs = "top"})
		brick(m, V(0.6, 0.5, 0.55), base * CF(0, 0.8, -0.3), rgb(255, 224, 90), {studs = "top"})
		tile(m, V(0.4, 0.14, 0.3), base * CF(0, 0.74, -0.68), rgb(255, 140, 40))
		tile(m, V(0.1, 0.1, 0.05), base * CF(0.16, 0.92, -0.58), rgb(30, 28, 40))
		tile(m, V(0.1, 0.1, 0.05), base * CF(-0.16, 0.92, -0.58), rgb(30, 28, 40))
	end
end

-- Schwebende Krone (der Client laesst sie kreisen und wippen)
local function crown(eggY: number, accent: Color3): Model
	local c = Instance.new("Model")
	c.Name = "Crown"
	local gold = rgb(255, 204, 60)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		brick(c, V(0.7, 0.32, 0.22), around(a, 0.62, 0), gold, {studs = "none"})
		brick(c, V(0.22, 0.4, 0.22), around(a, 0.62, 0.36) * CFrame.Angles(0, rad(45), 0), gold, {studs = "none"})
	end
	glow(c, V(0.3, 0.3, 0.3), CF(0, 0, -0.68) * CFrame.Angles(rad(45), 0, rad(45)), accent)
	c.WorldPivot = CFrame.identity
	c:PivotTo(CF(0, eggY + 3.5, 0))
	return c
end

-- Effekte --------------------------------------------------------------------------------------
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local VORTEX = "rbxasset://textures/particles/forcefield_vortex_main.dds"

local function seq(...: number): NumberSequence
	local values = {...}
	local points = {}
	for i, value in ipairs(values) do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / math.max(1, #values - 1), value))
	end
	return NumberSequence.new(points)
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 80, 80)), ColorSequenceKeypoint.new(0.2, rgb(255, 180, 60)),
	ColorSequenceKeypoint.new(0.4, rgb(255, 240, 80)), ColorSequenceKeypoint.new(0.6, rgb(80, 220, 120)),
	ColorSequenceKeypoint.new(0.8, rgb(80, 170, 255)), ColorSequenceKeypoint.new(1, rgb(190, 110, 255)),
})

-- base = Grundrate (wird mit dem Fortschritt hochgedreht)
local Effects = {
	sparkle = {base = 3, make = function(e: ParticleEmitter, accent: Color3)
		e.Texture = Theme.Star.Texture
		e.Color = ColorSequence.new(accent, WHITE)
		e.LightEmission = 1
		e.Speed = NumberRange.new(0.8, 1.8)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Lifetime = NumberRange.new(0.9, 1.5)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-120, 120)
		e.Size = seq(0, 0.55, 0)
	end},
	fireflies = {base = 3, make = function(e: ParticleEmitter, _accent: Color3)
		e.Texture = GLOW
		e.Color = ColorSequence.new(rgb(220, 255, 120), rgb(255, 240, 120))
		e.LightEmission = 1
		e.Speed = NumberRange.new(0.4, 1.1)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Lifetime = NumberRange.new(2.2, 3.4)
		e.Drag = 1
		e.Size = seq(0, 0.32, 0.3, 0)
	end},
	bubbles = {base = 2.5, make = function(e: ParticleEmitter, accent: Color3)
		e.Texture = GLOW
		e.Color = ColorSequence.new(rgb(200, 245, 255), accent:Lerp(WHITE, 0.6))
		e.LightEmission = 0.4
		e.Transparency = seq(0.15, 0.3, 1)
		e.Speed = NumberRange.new(1, 2.2)
		e.SpreadAngle = Vector2.new(25, 25)
		e.Lifetime = NumberRange.new(2, 3)
		e.Size = seq(0.25, 0.6, 0.75)
	end},
	frost = {base = 4, make = function(e: ParticleEmitter, _accent: Color3)
		e.Texture = SPARKLES
		e.Color = ColorSequence.new(WHITE, rgb(170, 220, 255))
		e.LightEmission = 0.8
		e.Speed = NumberRange.new(2, 3)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Acceleration = V(0, -3.2, 0)
		e.Lifetime = NumberRange.new(1.4, 2)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Size = seq(0.2, 0.4, 0)
	end},
	flames = {base = 6, make = function(e: ParticleEmitter, _accent: Color3)
		e.Texture = FIRE
		e.Color = ColorSequence.new(rgb(255, 210, 90), rgb(255, 80, 30))
		e.LightEmission = 0.9
		e.Transparency = seq(0.2, 0.4, 1)
		e.Speed = NumberRange.new(1.5, 2.6)
		e.SpreadAngle = Vector2.new(10, 10)
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Rotation = NumberRange.new(0, 360)
		e.Size = seq(0.6, 0.35, 0)
	end},
	shadow = {base = 2.5, make = function(e: ParticleEmitter, accent: Color3)
		e.Texture = SMOKE
		e.Color = ColorSequence.new(rgb(70, 40, 110), accent:Lerp(rgb(40, 20, 60), 0.6))
		e.LightEmission = 0.1
		e.Transparency = seq(0.5, 0.65, 1)
		e.Speed = NumberRange.new(0.3, 0.8)
		e.SpreadAngle = Vector2.new(80, 80)
		e.Lifetime = NumberRange.new(1.8, 2.6)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-30, 30)
		e.Size = seq(0.8, 1.8, 2.4)
	end},
	vortex = {base = 1.2, point = true, make = function(e: ParticleEmitter, accent: Color3)
		e.Texture = VORTEX
		e.Color = ColorSequence.new(accent:Lerp(WHITE, 0.3), rgb(190, 120, 255))
		e.LightEmission = 1
		e.Transparency = seq(0.6, 0.25, 1)
		e.Speed = NumberRange.new(0, 0)
		e.Lifetime = NumberRange.new(1.6, 2)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(160, 220)
		e.LockedToPart = true
		e.Size = seq(2.6, 3.4, 3.8)
	end},
	rainbow = {base = 5, make = function(e: ParticleEmitter, _accent: Color3)
		e.Texture = SPARKLES
		e.Color = RAINBOW
		e.LightEmission = 1
		e.Speed = NumberRange.new(1.2, 2.6)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Lifetime = NumberRange.new(1, 1.6)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-180, 180)
		e.Size = seq(0, 0.65, 0)
	end},
}

-- Bau ------------------------------------------------------------------------------------------
function IncubatorBuilder.build(style: any, opts: any?): any
	local o = opts or {}
	local s = IncubatorData.style({incubatorStyle = style})
	local accent, rainbow = IncubatorData.colorOf(s)
	local model = Instance.new("Model")
	model.Name = "Incubator"
	local skin = Skins[s.skin] or Skins.stone
	local eggY, ringRadius, ringY, tinted = skin(model, accent)

	-- Fortschrittsring: 16 Segmente, leuchten nacheinander auf
	local segments = {}
	for i = 1, SEGMENTS do
		local a = -(i - 0.5) / SEGMENTS * math.pi * 2
		local length = 2 * math.pi * ringRadius / SEGMENTS * 0.72
		local segment = tile(model, V(length, 0.16, 0.34), around(a, ringRadius, ringY), UNLIT)
		segment.Name = "Seg" .. i
		table.insert(segments, segment)
	end

	-- kreisender Lichtring (Sternenportal: senkrecht wie ein Portal)
	local orbit = Instance.new("Model")
	orbit.Name = "Orbit"
	local orbitParts = {}
	if s.skin == "cosmic" then
		for i = 1, 14 do
			local a = i / 14 * math.pi * 2
			table.insert(orbitParts, glow(orbit, V(0.32, 0.32, 0.32), CFrame.Angles(0, 0, a) * CF(0, 2.35, 0) * CFrame.Angles(rad(45), rad(45), 0), i % 2 == 0 and accent or WHITE))
		end
	else
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			table.insert(orbitParts, glow(orbit, V(0.3, 0.3, 0.3), CFrame.Angles(0, a, 0) * CF(2.55, 0, 0) * CFrame.Angles(rad(45), rad(45), 0), i % 2 == 0 and accent or WHITE))
		end
	end
	for index, part in ipairs(orbitParts) do
		if index % 2 == 0 then
			table.insert(tinted, part)
		end
	end
	orbit.WorldPivot = CFrame.identity
	orbit.Parent = model

	-- Deko am Rand (vom Betrachter aus vorne links und rechts)
	local decorFn = (Decor :: any)[s.decor]
	local crownModel: Model? = nil
	if decorFn then
		local extra = decorFn(model, accent, ringRadius + 0.55)
		if type(extra) == "table" then
			for _, part in ipairs(extra) do
				table.insert(tinted, part)
			end
		end
	elseif s.decor == "crown" then
		crownModel = crown(eggY, accent)
		crownModel.Parent = model
	end

	-- Unsichtbare Deckplatte: Halter fuer Effekt und Anzeige
	local top = PartKit.base(V(3.4, 0.2, 3.4), WHITE)
	top.Name = "Top"
	top.Transparency = 1
	top.CFrame = CF(0, eggY - 0.05, 0)
	top.Parent = model
	local effect = Effects[s.effect] or Effects.sparkle
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Effect"
	emitter.EmissionDirection = Enum.NormalId.Top
	effect.make(emitter, accent)
	emitter.Rate = effect.base
	emitter.Enabled = o.effects ~= false
	if effect.point then
		-- Strudel: aus einem Punkt in der Mitte statt aus der ganzen Flaeche
		local point = Instance.new("Attachment")
		point.Name = "EffectPoint"
		point.Position = V(0, 0.15, 0)
		point.Parent = top
		emitter.Parent = point
	else
		emitter.Parent = top
	end

	if not o.shadows then
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part.Size.Magnitude < 2 then
				part.CastShadow = false
			end
		end
	end
	model.WorldPivot = CFrame.identity
	return {
		model = model, top = top, orbit = orbit, segments = segments, tinted = tinted, emitter = emitter,
		effectBase = effect.base, crown = crownModel, eggY = eggY, ringRadius = ringRadius,
		style = s, accent = accent, rainbow = rainbow, lit = -1,
	}
end

-- Fortschritt 0..1: Segmente leuchten in der Akzentfarbe auf (nur bei Aenderung)
function IncubatorBuilder.setProgress(built: any, progress: number)
	local lit = math.clamp(math.floor(progress * SEGMENTS + 0.0001), 0, SEGMENTS)
	if lit == built.lit then
		return
	end
	built.lit = lit
	for i, segment in ipairs(built.segments) do
		local on = i <= lit
		segment.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		segment.Color = on and built.accent or UNLIT
	end
end

function IncubatorBuilder.setColor(built: any, color: Color3)
	built.accent = color
	for _, part in ipairs(built.tinted) do
		part.Color = color
	end
	for i, segment in ipairs(built.segments) do
		if i <= built.lit then
			segment.Color = color
		end
	end
end

function IncubatorBuilder.setRate(built: any, factor: number)
	built.emitter.Rate = built.effectBase * factor
end

-- Fuer Menue-Symbole: nur der Sockel eines Skins (ohne Ring, Effekt und Deko)
function IncubatorBuilder.skinPreview(skinId: string, accent: Color3): Model
	local model = Instance.new("Model")
	model.Name = "SkinPreview"
	local skin = Skins[skinId] or Skins.stone
	skin(model, accent)
	model.WorldPivot = CFrame.identity
	return model
end

-- Fuer Menue-Symbole: nur die Deko (nil = ohne Deko)
function IncubatorBuilder.decorPreview(decorId: string, accent: Color3): Model?
	local model = Instance.new("Model")
	model.Name = "DecorPreview"
	local fn = (Decor :: any)[decorId]
	if fn then
		-- Deko sitzt sonst am Rand: hier um die Mitte (Radius 0.9)
		fn(model, accent, 0.9)
	elseif decorId == "crown" then
		crown(-3.1, accent).Parent = model
	else
		return nil
	end
	model.WorldPivot = CFrame.identity
	return model
end

-- Fuer Menue-Symbole: Textur und Farbe des Effekts
function IncubatorBuilder.effectIcon(effectId: string, accent: Color3): (string, Color3, boolean)
	local icons = {
		sparkle = {Theme.Star.Texture, accent}, fireflies = {GLOW, rgb(220, 255, 120)}, bubbles = {GLOW, rgb(170, 230, 255)},
		frost = {SPARKLES, rgb(190, 230, 255)}, flames = {FIRE, rgb(255, 140, 50)}, shadow = {SMOKE, rgb(120, 70, 170)},
		vortex = {VORTEX, rgb(190, 120, 255)}, rainbow = {SPARKLES, WHITE},
	}
	local icon = icons[effectId] or icons.sparkle
	return icon[1], icon[2], effectId == "rainbow"
end

return IncubatorBuilder
