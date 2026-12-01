--!nonstrict
-- Mond-Duell (Event "Sternschnuppen-Regen"): Kinosequenz beim Start des Events.
-- Auf dem Mond kaempft die Sternen-Ente gegen die Schatten-Ente: Augen-Nahaufnahmen, Klingen-Clash
-- mit Anime-Treffer-Frames, Slash-Gewitter, Titelkarte, eine Sternensaeule schlaegt ein und die
-- Schatten-Ente fliegt ins All. Danach regnen Sternschnuppen auf den Enten-Planeten, ein weisser
-- Bildschirm gibt den Startschuss: das Event beginnt, und die Kamera schwebt ueber den verwandelten
-- Marktplatz zurueck zur Spielfigur. Laeuft nur auf diesem Client und ist jederzeit ueberspringbar.
-- Baut auf dem Kino-Baukasten des Intros auf (Intro.Cine, Intro.Actors, Intro.Audio).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local EventWorldData = require(Root:WaitForChild("Shared"):WaitForChild("EventWorldData"))
local PartKit = require(Root:WaitForChild("Build"):WaitForChild("PartKit"))

local IntroFolder = script.Parent:WaitForChild("Intro")
local Cine = require(IntroFolder:WaitForChild("Cine"))
local Actors = require(IntroFolder:WaitForChild("Actors"))
local Audio = require(IntroFolder:WaitForChild("Audio"))
local Cutscene = require(IntroFolder:WaitForChild("Cutscene"))

local DuelFX = require(script.Parent:WaitForChild("MoonDuelFX"))
-- Blender-Modelle und Effekte (Sichelhiebe, Schockwellen, Krater, Treffer-Frames)
local VFX = require(script.Parent:WaitForChild("MoonDuelVFX"))
-- Regie Version 3 (eigenes Modul, damit dieses Skript klein bleibt)
local DirectV3 = require(script.Parent:WaitForChild("MoonDuelV3"))
local MoonDuel = {}

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local V3 = Vector3.new
local CF = CFrame.new
local Angles = CFrame.Angles
local rad = math.rad
local sin, cos = math.sin, math.cos
local TAU = math.pi * 2
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local Ease = Enum.EasingStyle
local Dir = Enum.EasingDirection

-- Farben ------------------------------------------------------------------------------------
local GOLD = rgb(255, 206, 92)
local GOLD_HOT = rgb(255, 242, 196)
local STAR_BLUE = rgb(150, 188, 255)
local VIOLET = rgb(168, 84, 255)
local VIOLET_HOT = rgb(234, 204, 255)
-- Heller Mondboden fuer harten Kontrast (Licht vom Planeten, tiefe Schatten)
local MOON_GREY = rgb(206, 208, 220)
local MOON_DARK = rgb(132, 134, 152)
local ROCK = rgb(168, 170, 186)

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- Buehne: weit ueber der Insel. Der Mond ist eine grosse Kugel, oben flach genug zum Kaempfen.
local MOON_RADIUS = 1000
local STAGE = CF(0, 2600, 0)
local PLANET_DIR = V3(0.62, 0.33, -0.71).Unit
local PLANET_DISTANCE = 1700
local PLANET_SIZE = 720
local MOON_G = 24 -- Schwerkraft fuer Truemmer (schwach, der Mond eben)

-- Die beiden Kaempfer (gleicher Bauplan wie alle Enten im Spiel)
local STAR_DUCK = {
	id = "duel_star", name = "Sternen-Ente", rarity = "Legendary", size = 1.35,
	look = {
		body = rgb(250, 248, 255), belly = rgb(234, 236, 255), head = rgb(250, 248, 255), wing = rgb(255, 210, 104),
		beak = rgb(255, 166, 46), feet = rgb(255, 166, 46),
		hat = "crest", hatColor = rgb(255, 204, 70),
		cape = rgb(46, 64, 168), collar = rgb(255, 212, 96),
		sparkle = rgb(255, 236, 160), glow = rgb(255, 214, 140),
	},
}
local SHADOW_DUCK = {
	id = "duel_shadow", name = "Schatten-Ente", rarity = "Secret", size = 1.35,
	look = {
		body = rgb(76, 64, 104), belly = rgb(100, 82, 140), head = rgb(76, 64, 104), wing = rgb(62, 50, 88),
		beak = rgb(140, 92, 255), feet = rgb(140, 92, 255),
		hat = "horns", hatColor = rgb(176, 96, 255),
		eyes = rgb(206, 120, 255), brows = true, browColor = rgb(96, 44, 160), noCheeks = true,
		cape = rgb(80, 24, 128), collar = rgb(54, 46, 80),
		aura = "void", glow = rgb(160, 84, 255),
	},
}

-- Krater {x, z, Radius, Wallhoehe} und dunkle Ebenen {x, z, Radius} in Buehnen-Koordinaten
local CRATERS = {
	{-36, 30, 13, 2.4}, {42, 22, 10, 2.0}, {-14, -40, 7, 1.4}, {22, -34, 6, 1.2}, {60, -8, 12, 2.2},
	{-62, -14, 11, 2.0}, {6, 66, 15, 2.6}, {-30, -70, 14, 2.4},
}
local MARIA = {} -- Keep the cut crater bowls unobstructed.

local active: any = nil -- laufende Szene

-- Hilfen: Mondboden -------------------------------------------------------------------------
-- A moon-sized surface is locally planar over this 150-stud fight area.
local function groundY(_x: number, _z: number): number
	return 0
end

local function S(x: number, y: number, z: number): Vector3
	return (STAGE * CF(x, y, z)).Position
end

local function G(x: number, z: number, lift: number?): Vector3
	return S(x, lift or 0, z)
end

local function groundCF(x: number, z: number, yaw: number?): CFrame
	return STAGE * CF(x, 0, z) * Angles(0, yaw or 0, 0)
end

local function seq(...: number): NumberSequence
	local values = {...}
	local points = {}
	for i, value in ipairs(values) do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / math.max(1, #values - 1), value))
	end
	if #points == 1 then
		return NumberSequence.new(values[1])
	end
	return NumberSequence.new(points)
end

local function anchored(part: BasePart, parent: Instance?): BasePart
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	if parent then
		part.Parent = parent
	end
	return part
end

-- Licht ---------------------------------------------------------------------------------------
-- Sucht Uhrzeit und Breitengrad, bei denen das Mondlicht der Roblox-Nacht aus direction kommt.
-- So scheint das harte Licht vom Enten-Planeten her (Randlicht in der weiten Einstellung).
local function aimLight(direction: Vector3): (number, number)
	local bestClock, bestLat, best = 0, 0, -2
	local target = direction.Unit
	for lat = -66, 66, 6 do
		Lighting.GeographicLatitude = lat
		for i = 0, 95 do
			local clock = i * 0.25
			Lighting.ClockTime = clock
			if Lighting:GetSunDirection().Y < -0.2 then
				local score = Lighting:GetMoonDirection():Dot(target)
				if score > best then
					best, bestClock, bestLat = score, clock, lat
				end
			end
		end
	end
	return bestClock, bestLat
end

local EXTRA_LIGHTING = {"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness"}
local function restoreExtraLighting(ctx: any)
	if ctx.extraLighting then
		for key, value in pairs(ctx.extraLighting) do
			pcall(function()
				(Lighting :: any)[key] = value
			end)
		end
		ctx.extraLighting = nil
	end
end

-- Kulisse -----------------------------------------------------------------------------------
-- Fester Krater (ohne Blender-Boden): dunkle Mulde mit aufgeworfenen Gesteinsplatten am Rand
local function crater(parent: Instance, x: number, z: number, radius: number, _rim: number)
	local base = groundCF(x, z)
	local rng = Random.new(math.floor(x * 31 + z * 17))
	local bowl = anchored(Instance.new("Part"), nil) :: Part
	bowl.Shape = Enum.PartType.Cylinder
	bowl.Material = Enum.Material.Concrete
	bowl.Color = MOON_DARK
	bowl.Size = V3(0.1, radius * 1.8, radius * 1.8)
	bowl.CFrame = base * CF(0, 0.02, 0) * Angles(0, 0, math.pi / 2)
	bowl.Parent = parent
	local n = math.clamp(math.floor(radius * 1.4), 10, 22)
	for i = 1, n do
		local a = i / n * TAU + rng:NextNumber(-0.08, 0.08)
		local r = radius * rng:NextNumber(0.88, 1.02)
		local size = V3(radius * rng:NextNumber(0.22, 0.34), radius * rng:NextNumber(0.05, 0.1), radius * rng:NextNumber(0.18, 0.28))
		local slab = PartKit.block(parent, size, base * CF(cos(a) * r, size.Y * 0.2, sin(a) * r) * Angles(0, -a, 0) * Angles(0, 0, -rng:NextNumber(0.25, 0.6)), MOON_GREY:Lerp(MOON_DARK, rng:NextNumber(0.1, 0.5)), "Concrete")
		slab.CanCollide = false
		slab.CastShadow = true
	end
end

local function buildPlanet(parent: Instance)
	local center = STAGE.Position + PLANET_DIR * PLANET_DISTANCE
	local facing = CFrame.lookAt(center, STAGE.Position)
	local radius = PLANET_SIZE / 2
	local rng = Random.new(42)
	local ocean = anchored(Instance.new("Part"), nil) :: Part
	ocean.Name = "Planet"
	ocean.Shape = Enum.PartType.Ball
	ocean.Size = V3(PLANET_SIZE, PLANET_SIZE, PLANET_SIZE)
	ocean.Color = rgb(34, 104, 214)
	ocean.Material = Enum.Material.SmoothPlastic
	ocean.CFrame = facing
	ocean.Parent = parent
	local function onSurface(lat: number, lon: number): (Vector3, Vector3)
		local d = (facing.LookVector * (cos(lat) * cos(lon)) + facing.RightVector * (cos(lat) * sin(lon)) + facing.UpVector * sin(lat)).Unit
		return center + d * radius, d
	end
	-- Kontinente (Ellipsoide, die sich an die Kugel schmiegen), Inselsaum, Eiskappe, Wolken
	local lands = {{0.12, -0.18, 250, 170}, {-0.38, 0.32, 210, 140}, {0.5, 0.42, 160, 120}, {-0.08, 0.72, 120, 190}, {0.42, -0.72, 180, 110}, {-0.62, -0.46, 140, 100}}
	for _, l in ipairs(lands) do
		local p, d = onSurface(l[1], l[2])
		local spin = rng:NextNumber(0, TAU)
		local frame = CFrame.lookAt(p, p + d) * Angles(0, 0, spin)
		local sand = PartKit.ellipsoid(V3(l[3] * 1.08, l[4] * 1.08, 40), rgb(236, 214, 150), "SmoothPlastic")
		sand.CFrame = frame
		sand.Parent = parent
		local land = PartKit.ellipsoid(V3(l[3], l[4], 52), rgb(84, 180, 92), "SmoothPlastic")
		land.CFrame = frame
		land.Parent = parent
		local hills = PartKit.ellipsoid(V3(l[3] * 0.45, l[4] * 0.4, 62), rgb(60, 150, 76), "SmoothPlastic")
		hills.CFrame = frame * CF(l[3] * 0.08, 0, 0)
		hills.Parent = parent
	end
	local capP, capD = onSurface(1.25, 0)
	local cap = PartKit.ellipsoid(V3(240, 200, 50), rgb(240, 248, 255), "SmoothPlastic")
	cap.CFrame = CFrame.lookAt(capP, capP + capD)
	cap.Parent = parent
	for i = 1, 9 do
		local p, d = onSurface(rng:NextNumber(-0.9, 0.9), rng:NextNumber(-0.95, 0.95))
		local cloud = PartKit.ellipsoid(V3(rng:NextNumber(90, 190), rng:NextNumber(26, 44), 34), WHITE, "SmoothPlastic")
		cloud.Transparency = 0.12
		cloud.CFrame = CFrame.lookAt(p + d * 14, p + d * 15) * Angles(0, 0, rng:NextNumber(-0.5, 0.5))
		cloud.Parent = parent
	end
	-- Atmosphaere: Kraftfeld-Material leuchtet am Rand
	local air = anchored(Instance.new("Part"), nil) :: Part
	air.Shape = Enum.PartType.Ball
	air.Size = V3(PLANET_SIZE * 1.06, PLANET_SIZE * 1.06, PLANET_SIZE * 1.06)
	air.Color = rgb(120, 196, 255)
	air.Material = Enum.Material.ForceField
	air.CFrame = facing
	air.Parent = parent
end

local function buildSet(ctx: any)
	local folder = Instance.new("Folder")
	folder.Name = "MoonSet"
	folder.Parent = ctx.scene.folder
	ctx.set = folder
	local rng = Random.new(1709)
	-- Mondboden aus Blender (Krater, Huegel, Kruemmung bis zum Horizont); sonst die alte Union
	local terrain, tBase, tOff = VFX.mesh("MoonTerrain", MOON_GREY, Enum.Material.Concrete, nil)
	local meshRocks, rBase, rOff = VFX.mesh("MoonRocks", ROCK, Enum.Material.Slate, nil)
	if terrain then
		terrain.Name = "Moon"
		terrain.CastShadow = true
		VFX.placeMesh(terrain, tBase, tOff, STAGE, V3(1, 1, 1))
		terrain.Parent = folder
		if meshRocks then
			meshRocks.Name = "MoonRocks"
			meshRocks.CastShadow = true
			VFX.placeMesh(meshRocks, rBase, rOff, STAGE, V3(1, 1, 1))
			meshRocks.Parent = folder
		end
	else
		local surface = Root:WaitForChild("CinematicAssets"):WaitForChild("MoonSurface")
		local moon = anchored(surface:Clone(), nil)
		moon.Name = "Moon"
		moon.Color = MOON_GREY
		moon.Material = Enum.Material.Concrete
		moon.CFrame = STAGE * surface.CFrame
		moon.CastShadow = true
		moon.Parent = folder
		for _, m in ipairs(MARIA) do
			PartKit.round(folder, 0.2, m[3] * 2, groundCF(m[1], m[2]) * CF(0, 0.03, 0), MOON_DARK:Lerp(MOON_GREY, 0.9), {material = "Concrete"})
		end
		for _, c in ipairs(CRATERS) do
			crater(folder, c[1], c[2], c[3], c[4])
		end
	end
	-- Felsen (nicht im Kampffeld und nicht in den Kamerawegen); beim Blender-Boden liegen sie schon drauf
	for _ = 1, (if meshRocks then 0 else 46) do
		local a = rng:NextNumber(0, TAU)
		local d = rng:NextNumber(20, 120)
		local x, z = cos(a) * d, sin(a) * d
		local inLane = (x < -4 and x > -48 and z > -4 and z < 56) or (math.abs(x) < 22 and math.abs(z) < 14)
		if not inLane then
			local size = rng:NextNumber(0.7, 3.2) * (if d > 60 then 1.7 else 1)
			local cf = groundCF(x, z, rng:NextNumber(0, TAU)) * CF(0, size * 0.22, 0) * Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4))
			local rock = PartKit.block(folder, V3(size * rng:NextNumber(0.9, 1.5), size * rng:NextNumber(0.55, 1), size), cf, ROCK:Lerp(MOON_DARK, rng:NextNumber(0, 0.7)), "Slate")
			rock.CanCollide = false
		end
	end
	-- kleine Kiesel rund ums Kampffeld
	for _ = 1, 40 do
		local x, z = rng:NextNumber(-24, 24), rng:NextNumber(-14, 14)
		local size = rng:NextNumber(0.12, 0.35)
		local cf = groundCF(x, z, rng:NextNumber(0, TAU)) * CF(0, size * 0.3, 0)
		PartKit.block(folder, V3(size, size * 0.6, size * 1.2), cf, ROCK:Lerp(MOON_DARK, rng:NextNumber(0, 0.5)), "Slate").CastShadow = false
	end
	buildPlanet(folder)
	-- Mondstaub, der langsam in der Luft treibt
	local dustHolder = anchored(Instance.new("Part"), folder) :: Part
	dustHolder.Transparency = 1
	dustHolder.Size = V3(70, 6, 40)
	dustHolder.CFrame = STAGE * CF(0, 3, 0)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = SPARK
	motes.Color = ColorSequence.new(rgb(220, 230, 255))
	motes.LightEmission = 0.35
	motes.LightInfluence = 0.6
	motes.Size = seq(0, 0.2, 0)
	motes.Transparency = seq(0.15)
	motes.Lifetime = NumberRange.new(4, 7)
	motes.Speed = NumberRange.new(0.2, 0.7)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Rate = 34
	motes.Acceleration = V3(0.12, 0.08, 0)
	motes.Parent = dustHolder
	-- Treibender Bodenstaub in Mond-Schwerkraft (vom Licht beleuchtet)
	local haze = Instance.new("ParticleEmitter")
	haze.Texture = SMOKE
	haze.Color = ColorSequence.new(rgb(200, 206, 226))
	haze.LightEmission = 0
	haze.LightInfluence = 1
	haze.Size = seq(5, 9, 12)
	haze.Transparency = seq(1, 0.86, 1)
	haze.Lifetime = NumberRange.new(6, 10)
	haze.Speed = NumberRange.new(0.4, 1.2)
	haze.SpreadAngle = Vector2.new(70, 10)
	haze.Rotation = NumberRange.new(0, 360)
	haze.RotSpeed = NumberRange.new(-6, 6)
	haze.Rate = 5
	haze.Acceleration = V3(0.25, 0.02, 0.1)
	haze.Parent = dustHolder
	dustHolder.Size = V3(90, 2, 60)
	dustHolder.CFrame = STAGE * CF(0, 1.5, 0)
	-- kuehles Fuelllicht von oben
	local fill = anchored(Instance.new("Part"), folder) :: Part
	fill.Transparency = 1
	fill.Size = V3(1, 1, 1)
	fill.CFrame = STAGE * CF(-6, 34, -18)
	local light = Instance.new("PointLight")
	light.Color = rgb(170, 186, 255)
	light.Range = 60
	light.Brightness = 0.7
	light.Shadows = false
	light.Parent = fill
	-- unsichtbarer Anker fuer Strahlen und Funken (im Ursprung, damit Attachment-Lage = Weltlage)
	local anchor = anchored(Instance.new("Part"), folder) :: Part
	anchor.Name = "FxAnchor"
	anchor.Transparency = 1
	anchor.Size = V3(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.identity
	ctx.anchor = anchor
	local fx = Instance.new("Folder")
	fx.Name = "Fx"
	fx.Parent = folder
	ctx.fx = fx
end

-- Schwerter ---------------------------------------------------------------------------------
local function buildSword(ctx: any, kind: string, duck: any): any
	local s = duck.rig.size
	local star = kind == "star"
	local model = Instance.new("Model")
	model.Name = if star then "StarBlade" else "ShadowBlade"
	model.Parent = ctx.set
	local list, offsets = {}, {}
	local function add(size: Vector3, offset: CFrame, color: Color3, material: string): BasePart
		local part = PartKit.base(size * s, color, material)
		part.Parent = model
		table.insert(list, part)
		table.insert(offsets, offset.Rotation + offset.Position * s)
		return part
	end
	local length = 4.4
	local bladeColor = if star then GOLD_HOT else rgb(36, 24, 60)
	local edgeColor = if star then GOLD else VIOLET
	local guardColor = if star then rgb(255, 196, 64) else rgb(72, 52, 112)
	local gripColor = if star then rgb(46, 64, 168) else rgb(26, 22, 40)
	add(V3(0.24, 1.0, 0.24), CF(0, -0.2, 0), gripColor, "SmoothPlastic")
	add(V3(0.38, 0.38, 0.38), CF(0, -0.78, 0) * Angles(rad(45), 0, rad(45)), guardColor, "Metal")
	add(V3(1.36, 0.22, 0.36), CF(0, 0.38, 0), guardColor, "Metal")
	add(V3(0.3, 0.3, 0.3), CF(0, 0.38, -0.2) * Angles(0, 0, rad(45)), edgeColor, "Neon")
	local blade = add(V3(0.16, length, 0.42), CF(0, 0.5 + length / 2, 0), bladeColor, if star then "Neon" else "SmoothPlastic")
	if not star then
		add(V3(0.1, length, 0.1), CF(0, 0.5 + length / 2, -0.24), edgeColor, "Neon")
		add(V3(0.1, length, 0.1), CF(0, 0.5 + length / 2, 0.24), edgeColor, "Neon")
	end
	add(V3(0.16, 0.42, 0.42), CF(0, 0.5 + length, 0) * Angles(rad(45), 0, 0), bladeColor, if star then "Neon" else "SmoothPlastic")
	-- Leuchtspur der Klinge (beim Schlagen ein Bogen aus Licht)
	local a0 = Instance.new("Attachment")
	a0.Position = V3(0, (-length / 2 + 0.4) * s, 0)
	a0.Parent = blade
	local a1 = Instance.new("Attachment")
	a1.Position = V3(0, (length / 2 + 0.3) * s, 0)
	a1.Parent = blade
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.16
	trail.MinLength = 0.02
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(if star then GOLD_HOT else VIOLET_HOT, edgeColor)
	trail.Transparency = seq(0.05, 1)
	trail.Parent = blade
	local light = Instance.new("PointLight")
	light.Color = edgeColor
	light.Range = 9
	light.Brightness = 0.3
	light.Shadows = false
	light.Parent = blade
	return {
		kind = kind, duck = duck, model = model, parts = list, offsets = offsets, cframes = table.create(#list, CFrame.identity),
		blade = blade, light = light, trail = trail, color = edgeColor, hot = if star then GOLD_HOT else VIOLET_HOT,
		pose = {pitch = rad(-55), yaw = rad(-15), roll = 0}, length = (0.5 + length + 0.3) * s, anim = nil,
	}
end

-- Lage des Schwerts: Griff am rechten Fluegel, Ausrichtung aus Koerper + eigener Pose.
-- pitch 0 = Klinge senkrecht nach oben, -90 Grad = nach vorn, positiv = nach hinten.
local function swordFrame(sword: any): CFrame
	local rig = sword.duck.rig
	local s = rig.size * rig.scale
	local body = rig.nodes[2]
	local wing = rig.nodes[6]
	local grip = (wing * CF(0.35 * s, -0.95 * s, -0.55 * s)).Position
	local p = sword.pose
	local frame = CF(grip) * body.Rotation * Angles(0, p.yaw, 0) * Angles(p.pitch, 0, p.roll)
	if sword.contact and (sword.contactWeight or 0) > 0 then
		local delta = sword.contact - grip
		if delta.Magnitude > 0.01 then
			local up = delta.Unit
			local right = V3(0, 1, 0):Cross(up)
			if right.Magnitude < 0.01 then right = V3(0, 0, 1):Cross(up) end
			frame = frame:Lerp(CFrame.fromMatrix(grip, right.Unit, up), sword.contactWeight)
		end
	end
	return frame
end

local function swordTip(sword: any): Vector3
	return (swordFrame(sword) * CF(0, sword.length, 0)).Position
end

local function swordMid(sword: any): Vector3
	return (swordFrame(sword) * CF(0, sword.length * 0.6, 0)).Position
end

local function placeSwords(ctx: any)
	for _, sword in ipairs(ctx.swords) do
		if sword.model.Parent and not sword.duck.dead then
			local frame = swordFrame(sword)
			for i, offset in ipairs(sword.offsets) do
				sword.cframes[i] = frame * offset
			end
			workspace:BulkMoveTo(sword.parts, sword.cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

local function swordTo(ctx: any, sword: any, pitch: number, yaw: number, roll: number, duration: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	if sword.anim then
		ctx.scene:remove(sword.anim)
	end
	local p0, y0, r0 = sword.pose.pitch, sword.pose.yaw, sword.pose.roll
	local p1, y1, r1 = rad(pitch), rad(yaw), rad(roll)
	if duration <= 0 then
		sword.pose.pitch, sword.pose.yaw, sword.pose.roll = p1, y1, r1
		sword.anim = nil
		return
	end
	sword.anim = ctx.scene:animate(duration, function(a)
		sword.pose.pitch = p0 + (p1 - p0) * a
		sword.pose.yaw = y0 + (y1 - y0) * a
		sword.pose.roll = r0 + (r1 - r0) * a
	end, style or Ease.Quad, direction or Dir.Out)
end

-- Effekte -----------------------------------------------------------------------------------
-- Leuchtender Sichelhieb: Kreisbogen aus zwei Bezier-Strahlen (dick in der Mitte, spitz an den
-- Enden), in der XY-Ebene von cf. Der Bogen schiesst von from nach to, das Ende zieht nach.
local function newArc(ctx: any, color: Color3, hot: Color3): any
	local atts = {}
	for i = 1, 3 do
		local att = Instance.new("Attachment")
		att.Parent = ctx.anchor
		atts[i] = att
	end
	local beams = {}
	local function beam(a0: Attachment, a1: Attachment, col: Color3, transparency: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(col)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 2.5
		b.FaceCamera = true
		b.Segments = 16
		b.Transparency = NumberSequence.new(transparency)
		b.Parent = ctx.anchor
		table.insert(beams, b)
		return b
	end
	return {
		atts = atts,
		glow = {beam(atts[1], atts[2], color, 0.2), beam(atts[2], atts[3], color, 0.2)},
		core = {beam(atts[1], atts[2], hot, 0), beam(atts[2], atts[3], hot, 0)},
		beams = beams,
	}
end

local function setArc(arc: any, cf: CFrame, radius: number, from: number, to: number, width: number)
	local mid = (from + to) / 2
	local half = (to - from) / 2
	local k = 4 / 3 * math.tan(half / 4) * radius
	local normal = cf.LookVector
	local function place(att: Attachment, theta: number)
		local p = cf * V3(cos(theta) * radius, sin(theta) * radius, 0)
		local t = cf:VectorToWorldSpace(V3(-sin(theta), cos(theta), 0))
		att.CFrame = CFrame.fromMatrix(p, t, normal)
	end
	place(arc.atts[1], from)
	place(arc.atts[2], mid)
	place(arc.atts[3], to)
	for i = 1, 2 do
		for _, list in ipairs({arc.glow, arc.core}) do
			local b = list[i]
			b.CurveSize0 = k
			b.CurveSize1 = k
		end
	end
	local thin = width * 0.05
	arc.glow[1].Width0, arc.glow[1].Width1 = thin, width
	arc.glow[2].Width0, arc.glow[2].Width1 = width, thin
	arc.core[1].Width0, arc.core[1].Width1 = thin * 0.5, width * 0.34
	arc.core[2].Width0, arc.core[2].Width1 = width * 0.34, thin * 0.5
end

local function slash(ctx: any, cf: CFrame, radius: number, from: number, to: number, color: Color3, hot: Color3?, width: number?, life: number?)
	-- Blender-Sichel: liegt in der XY-Ebene von cf, Mitte des Bogens bei (from + to) / 2
	local mid = (from + to) / 2
	local arcCF = cf * Angles(0, 0, mid) * Angles(math.pi / 2, 0, 0)
	local sweep = math.clamp(math.deg(to - from) * 0.55, -110, 110)
	if VFX.slash(ctx, arcCF, radius, color, hot or WHITE, (life or 0.34) * 1.05, {sweep = sweep, thickness = (width or 1.6) / 1.6}) then
		return
	end
	local arc = newArc(ctx, color, hot or WHITE)
	local total = life or 0.34
	local w = width or 1.6
	local elapsed = 0
	ctx.scene:every(function(dt: number)
		elapsed += dt
		local u = math.clamp(elapsed / total, 0, 1)
		local head = from + (to - from) * math.min(1, u / 0.26)
		local tail = from + (to - from) * (math.clamp((u - 0.18) / 0.82, 0, 1) ^ 1.3)
		if u >= 1 or math.abs(head - tail) < 0.01 then
			for _, att in ipairs(arc.atts) do
				att:Destroy()
			end
			for _, b in ipairs(arc.beams) do
				b:Destroy()
			end
			return false
		end
		setArc(arc, cf, radius, tail, head, w * (1 - u * 0.55))
		return true
	end)
end

-- Funken, Staub und andere Partikel-Stoesse
local function burst(ctx: any, position: Vector3, color: Color3, count: number, o: any?)
	local opts = o or {}
	local att = Instance.new("Attachment")
	att.Position = position
	if opts.up then
		att.CFrame = CFrame.lookAt(position, position + opts.up) * Angles(-math.pi / 2, 0, 0)
	end
	att.Parent = ctx.anchor
	local e = Instance.new("ParticleEmitter")
	e.Texture = opts.texture or SPARK
	e.Color = ColorSequence.new(opts.hot or WHITE, color)
	e.LightEmission = opts.light or 1
	e.LightInfluence = 0
	local size = opts.size or 0.7
	e.Size = if opts.grow then seq(size * 0.4, size, size * 1.2) else seq(size, size * 0.5, 0)
	e.Transparency = opts.transparency or seq(0, 0.1, 1)
	local speed = opts.speed or {12, 36}
	e.Speed = NumberRange.new(speed[1], speed[2])
	e.SpreadAngle = opts.spread or Vector2.new(180, 180)
	e.EmissionDirection = Enum.NormalId.Top
	local life = opts.life or {0.3, 0.7}
	e.Lifetime = NumberRange.new(life[1], life[2])
	e.Drag = opts.drag or 3
	e.Acceleration = opts.accel or V3(0, -6, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Rate = 0
	e.Parent = att
	e:Emit(math.max(1, math.floor(count * ctx.fxScale)))
	task.delay(life[2] + 0.2, function()
		att:Destroy()
	end)
end

local function dust(ctx: any, position: Vector3, count: number, power: number?)
	local p = power or 1
	VFX.smoke(ctx, position + V3(0, 0.6, 0), math.ceil(count * 0.6), p)
	VFX.groundRing(ctx, position, rgb(220, 224, 240), 8 * p, 0.45)
	burst(ctx, position, rgb(196, 198, 212), count, {
		texture = SMOKE, hot = rgb(228, 230, 240), light = 0.05, size = 3.2 * p, grow = true,
		transparency = seq(0.35, 0.55, 1), speed = {4 * p, 14 * p}, spread = Vector2.new(82, 82), life = {1.3, 2.6},
		drag = 2.2, accel = V3(0, 0.4, 0),
	})
end

-- Flacher Ring aus Leuchtsteinen, der sich ausbreitet (Schockwelle). normal = Ausrichtung der Flaeche.
local function ring(ctx: any, center: Vector3, color: Color3, r0: number, r1: number, thickness: number, duration: number, normal: Vector3?)
	local n = 28
	local up = normal or V3(0, 1, 0)
	local basis = CFrame.lookAt(center, center + up)
	local parts, cframes = {}, {}
	for i = 1, n do
		local part = PartKit.base(V3(1, 1, 1), color, "Neon")
		part.Parent = ctx.fx
		parts[i] = part
		cframes[i] = CFrame.identity
	end
	ctx.scene:animate(duration, function(a, t)
		local r = r0 + (r1 - r0) * a
		local thick = thickness * (1 - t * 0.85)
		local seg = TAU * r / n * 1.1
		for i, part in ipairs(parts) do
			local theta = i / n * TAU
			local p = basis * V3(cos(theta) * r, sin(theta) * r, 0)
			local tangent = basis:VectorToWorldSpace(V3(-sin(theta), cos(theta), 0))
			cframes[i] = CFrame.lookAt(p, p + tangent, up)
			part.Size = V3(thick, thick * 0.35, seg)
			part.Transparency = t ^ 1.4
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		if t >= 1 then
			for _, part in ipairs(parts) do
				part:Destroy()
			end
		end
	end, Ease.Quart, Dir.Out)
end

-- Gesteinsbrocken fliegen in hohen, langsamen Boegen (Mond-Schwerkraft) und huepfen auf
local function debris(ctx: any, origin: Vector3, count: number, power: number)
	local rng = ctx.rng
	VFX.grit(ctx, origin + V3(0, 0.5, 0), math.floor(count * 2), math.clamp(power / 24, 0.6, 1.6))
	for _ = 1, math.floor(count * ctx.fxScale) do
		local size = rng:NextNumber(0.5, 2.1)
		local rock = VFX.boulder(ctx, size * 1.3, ROCK:Lerp(MOON_DARK, rng:NextNumber(0, 1)))
			or PartKit.base(V3(size, size * rng:NextNumber(0.55, 1.05), size * rng:NextNumber(0.7, 1.25)), ROCK:Lerp(MOON_DARK, rng:NextNumber(0, 1)), "Slate")
		rock.CastShadow = true
		local offset = V3(rng:NextNumber(-2, 2), rng:NextNumber(0, 1.5), rng:NextNumber(-2, 2))
		rock.CFrame = CF(origin + offset) * Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0)
		rock.Parent = ctx.fx
		local dir = V3(rng:NextNumber(-1, 1), rng:NextNumber(0.7, 1.8), rng:NextNumber(-1, 1)).Unit
		local velocity = dir * power * rng:NextNumber(0.5, 1.1)
		local spin = V3(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
		local age = 0
		local life = rng:NextNumber(2.6, 3.6)
		ctx.scene:every(function(dt: number)
			if not rock.Parent then
				return false
			end
			age += dt
			velocity += V3(0, -MOON_G * dt, 0)
			local p = rock.Position + velocity * dt
			local stageP = STAGE:PointToObjectSpace(p)
			local floor = groundY(stageP.X, stageP.Z) + size * 0.3
			if stageP.Y < floor and velocity.Y < 0 then
				p = S(stageP.X, floor, stageP.Z)
				velocity = V3(velocity.X * 0.55, -velocity.Y * 0.32, velocity.Z * 0.55)
				spin *= 0.5
			end
			rock.CFrame = CF(p) * rock.CFrame.Rotation * Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
			if age > life then
				rock.Transparency = math.min(1, (age - life) / 0.5)
				if age > life + 0.5 then
					rock:Destroy()
					return false
				end
			end
			return true
		end)
	end
end

-- Sternschnuppe: leuchtender Kopf mit langem Schweif
local function shootingStar(ctx: any, from: Vector3, to: Vector3, speed: number, color: Color3, size: number?)
	local s = size or 1.2
	local head = PartKit.ellipsoid(V3(s, s, s), WHITE, "Neon")
	head.CFrame = CF(from)
	head.Parent = ctx.fx
	local a0 = Instance.new("Attachment")
	a0.Position = V3(0, s * 0.45, 0)
	a0.Parent = head
	local a1 = Instance.new("Attachment")
	a1.Position = V3(0, -s * 0.45, 0)
	a1.Parent = head
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.FaceCamera = true
	trail.Lifetime = 0.55
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(WHITE, color)
	trail.Transparency = seq(0, 1)
	trail.WidthScale = seq(1, 0.1)
	trail.Parent = head
	local direction = (to - from).Unit
	local total = (to - from).Magnitude
	local traveled = 0
	ctx.scene:every(function(dt: number)
		if not head.Parent then
			return false
		end
		traveled += speed * dt
		if traveled >= total then
			head.Transparency = 1
			trail.Enabled = false
			task.delay(0.6, function()
				head:Destroy()
			end)
			return false
		end
		head.CFrame = CF(from + direction * traveled)
		return true
	end)
end

-- Lichtregen: senkrechte Lichtstreifen fallen rund um die Kaempfer (wie im Vorbild-Video)
local function lightRain(ctx: any, duration: number, rate: number)
	local rng = ctx.rng
	local elapsed, acc = 0, 0
	ctx.scene:every(function(dt: number)
		elapsed += dt
		acc += dt * rate * ctx.fxScale
		while acc >= 1 do
			acc -= 1
			local x, z = rng:NextNumber(-34, 34), rng:NextNumber(-22, 26)
			local length = rng:NextNumber(10, 22)
			local color = if rng:NextNumber() < 0.7 then STAR_BLUE else GOLD_HOT
			local streak = PartKit.base(V3(0.12, length, 0.12), color, "Neon")
			streak.Transparency = 0.15
			streak.Parent = ctx.fx
			local floor = groundY(x, z)
			local y = rng:NextNumber(50, 90)
			local speed = rng:NextNumber(150, 230)
			ctx.scene:every(function(step: number)
				if not streak.Parent then
					return false
				end
				y -= speed * step
				local bottom = y - length / 2
				if bottom <= floor then
					streak:Destroy()
					burst(ctx, G(x, z, 0.2), color, 3, {size = 0.35, speed = {4, 10}, life = {0.2, 0.4}, spread = Vector2.new(70, 70)})
					return false
				end
				streak.CFrame = STAGE * CF(x, y, z)
				return true
			end)
		end
		return elapsed < duration
	end)
end

-- Magischer Kreis auf dem Boden: Ringe, Sternzeichen, Runen. Dreht sich, blendet ein und aus.
local function magicCircle(ctx: any, x: number, z: number, radius: number, color: Color3, life: number): Model
	local model = Instance.new("Model")
	model.Name = "Sigil"
	local base = groundCF(x, z) * CF(0, 0.18, 0)
	local parts = {}
	local function bar(a: Vector3, b: Vector3, width: number)
		local mid = (a + b) / 2
		local length = (b - a).Magnitude
		local part = PartKit.base(V3(width, 0.08, length + width), color, "Neon")
		part.CFrame = base * CFrame.lookAt(mid, b)
		part.Transparency = 1
		part.Parent = model
		table.insert(parts, part)
	end
	local function circle(r: number, width: number, n: number)
		for i = 1, n do
			local a0, a1 = (i - 1) / n * TAU, i / n * TAU
			bar(V3(cos(a0) * r, 0, sin(a0) * r), V3(cos(a1) * r, 0, sin(a1) * r), width)
		end
	end
	circle(radius, 0.32, 40)
	circle(radius * 0.86, 0.18, 36)
	circle(radius * 0.36, 0.22, 20)
	for tri = 0, 1 do
		for i = 0, 2 do
			local a = rad(90 + tri * 60 + i * 120)
			local b = rad(90 + tri * 60 + (i + 1) * 120)
			local r = radius * 0.86
			bar(V3(cos(a) * r, 0, sin(a) * r), V3(cos(b) * r, 0, sin(b) * r), 0.22)
		end
	end
	for i = 1, 16 do
		local a = i / 16 * TAU
		local r = radius * 0.93
		local rune = PartKit.base(V3(0.5, 0.08, 0.5), color, "Neon")
		rune.CFrame = base * CF(cos(a) * r, 0, sin(a) * r) * Angles(0, -a + math.pi / 4, 0)
		rune.Transparency = 1
		rune.Parent = model
		table.insert(parts, rune)
	end
	model.WorldPivot = base
	model.Parent = ctx.fx
	local spin = 0
	local age = 0
	ctx.scene:every(function(dt: number)
		if not model.Parent then
			return false
		end
		age += dt
		spin += dt * 0.6
		model:PivotTo(base * Angles(0, spin, 0))
		local fadeIn = math.clamp(age / 0.18, 0, 1)
		local fadeOut = math.clamp((life - age) / 0.5, 0, 1)
		local alpha = 1 - fadeIn * fadeOut
		for _, part in ipairs(parts) do
			part.Transparency = 0.05 + alpha * 0.95
		end
		if age >= life then
			model:Destroy()
			return false
		end
		return true
	end)
	return model
end

-- Gigantische Sternensaeule, die vom Himmel einschlaegt
local function starPillar(ctx: any, x: number, z: number, onImpact: () -> ())
	local ground = G(x, z)
	local height = 760
	local layers = {
		{d = 5.5, color = rgb(255, 252, 236), t = 0},
		{d = 11, color = rgb(255, 224, 140), t = 0.45},
		{d = 20, color = rgb(255, 188, 86), t = 0.78},
	}
	local parts = {}
	for i, layer in ipairs(layers) do
		local part = PartKit.base(V3(1, layer.d, layer.d), layer.color, "Neon")
		part.Shape = Enum.PartType.Cylinder
		part.Transparency = layer.t
		part.Parent = ctx.fx
		parts[i] = part
	end
	local top = ground.Y + height
	local function place(bottom: number, widthScale: number)
		local length = math.max(0.1, top - bottom)
		for i, part in ipairs(parts) do
			local d = layers[i].d * widthScale
			part.Size = V3(length, math.max(0.05, d), math.max(0.05, d))
			part.CFrame = CF(ground.X, bottom + length / 2, ground.Z) * Angles(0, 0, math.pi / 2)
		end
	end
	place(top - 1, 0.6)
	local fired = false
	ctx.scene:animate(0.12, function(a)
		place(top - (top - ground.Y) * a, 0.6 + a * 0.4)
		if a >= 1 and not fired then
			fired = true
			task.spawn(onImpact)
		end
	end, Ease.Quad, Dir.In)
	-- danach pulsieren, spaeter zusammenfallen
	local age = 0
	ctx.scene:every(function(dt: number)
		if not parts[1].Parent then
			return false
		end
		age += dt
		if age < 0.12 then
			return true
		end
		local t = age - 0.12
		local pulse = 1 + sin(t * 26) * 0.08 + math.max(0, 0.6 - t) * 0.9
		local collapse = math.clamp((t - 1.0) / 0.55, 0, 1)
		place(ground.Y, pulse * (1 - collapse))
		if collapse >= 1 then
			for _, part in ipairs(parts) do
				part:Destroy()
			end
			return false
		end
		return true
	end)
	-- Sternenfunken steigen in der Saeule auf
	local att = Instance.new("Attachment")
	att.Position = ground + V3(0, 1, 0)
	att.Parent = ctx.anchor
	local rise = Instance.new("ParticleEmitter")
	rise.Texture = SPARK
	rise.Color = ColorSequence.new(WHITE, GOLD)
	rise.LightEmission = 1
	rise.LightInfluence = 0
	rise.Size = seq(1.4, 0.8, 0)
	rise.Transparency = seq(0, 1)
	rise.Speed = NumberRange.new(60, 120)
	rise.SpreadAngle = Vector2.new(9, 9)
	rise.EmissionDirection = Enum.NormalId.Top
	rise.Lifetime = NumberRange.new(0.8, 1.6)
	rise.Rate = 90 * ctx.fxScale
	rise.Enabled = false
	rise.Parent = att
	task.delay(0.12, function()
		rise.Enabled = true
	end)
	task.delay(1.5, function()
		rise.Enabled = false
	end)
	task.delay(3.4, function()
		att:Destroy()
	end)
end

-- Kamera-Helfer ------------------------------------------------------------------------------
local function headOf(duck: any): CFrame
	return duck.rig.nodes[3]
end

local function unitOf(duck: any): number
	return duck.rig.size * duck.rig.scale
end

local function eyeAt(duck: any, side: number): Vector3
	local s = unitOf(duck)
	return (headOf(duck) * CF(side * 0.5 * s, 0.28 * s, -1.1 * s)).Position
end

-- Kamera vor dem Gesicht (Nahaufnahme der Augen)
local function faceShot(duck: any, distance: number, sideways: number): CFrame
	local s = unitOf(duck)
	local head = headOf(duck)
	local eyes = (head * CF(0, 0.28 * s, -1.05 * s)).Position
	local eye = (head * CF(sideways * s, 0.36 * s, -distance * s)).Position
	return CFrame.lookAt(eye, eyes)
end

local function screenOf(point: Vector3): (UDim2, boolean)
	local v, onScreen = Camera:WorldToViewportPoint(point)
	return UDim2.fromOffset(v.X, v.Y), onScreen and v.Z > 0
end

-- Orbit um einen Punkt in Echtzeit (laeuft auch in Zeitlupe fluessig)
local function orbit(scene: any, center: Vector3, radius: number, height: number, a0: number, a1: number, duration: number, fov: number)
	local elapsed = 0
	scene:shot(function(_dt: number, _clock: number, realDt: number?)
		elapsed += realDt or _dt
		local a = Cine.ease(elapsed / duration, Ease.Sine, Dir.InOut)
		local angle = a0 + (a1 - a0) * a
		local eye = center + V3(cos(angle) * radius, height, sin(angle) * radius)
		return CFrame.lookAt(eye, center), fov
	end)
end

-- Kino-Umgebung: HUD, Steuerung, CoreGui, Prompts, Musik ------------------------------------
local function setControls(enabled: boolean)
	pcall(function()
		local playerModule = require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5) :: ModuleScript) :: any
		local controls = playerModule:GetControls()
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

local function enterCinema(ctx: any)
	local env = {core = {}, hud = {}, blur = {}}
	for _, root in ipairs({Lighting, Camera}) do
		for _, effect in ipairs(root:GetChildren()) do
			if (effect:IsA("BlurEffect") or effect:IsA("DepthOfFieldEffect")) and effect ~= ctx.scene.blur and effect ~= ctx.scene.dof then
				env.blur[effect] = effect.Enabled
				effect.Enabled = false
			end
		end
	end
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if pg then
		for _, gui in ipairs(pg:GetChildren()) do
			if gui:IsA("ScreenGui") and (gui.Name == "BreedADuckUI" or gui.Name == "BreedADuckFxUI") then
				env.hud[gui] = gui.Enabled
				gui.Enabled = false
			end
		end
	end
	ctx.env = env
	for _, kind in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if kind ~= Enum.CoreGuiType.All then
			local ok, on = pcall(function()
				return StarterGui:GetCoreGuiEnabled(kind)
			end)
			if ok then
				env.core[kind] = on
			end
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	env.prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	setControls(false)
	local hooks = Cutscene.hooks or {}
	if hooks.setHudVisible then
		pcall(hooks.setHudVisible, false)
	end
	if hooks.plotView then
		hooks.plotView.clickEnabled = false
	end
	if hooks.companion then
		hooks.companion.suppressLocal = true
	end
	if hooks.sfx and hooks.sfx.setMusicPaused then
		pcall(hooks.sfx.setMusicPaused, true)
	end
end

local function leaveCinema(ctx: any)
	local env = ctx.env
	if not env or env.left then
		return
	end
	env.left = true
	for kind, on in pairs(env.core) do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(kind, on)
		end)
	end
	ProximityPromptService.Enabled = env.prompts ~= false
	setControls(true)
	local hooks = Cutscene.hooks or {}
	if hooks.setHudVisible then
		pcall(hooks.setHudVisible, true)
	end
	if hooks.plotView then
		hooks.plotView.clickEnabled = true
	end
	if hooks.companion then
		hooks.companion.suppressLocal = false
	end
	if hooks.sfx and hooks.sfx.setMusicPaused then
		pcall(hooks.sfx.setMusicPaused, false)
	end
	for effect, wasEnabled in pairs(env.blur) do
		if effect.Parent then effect.Enabled = wasEnabled end
	end
	for gui, wasEnabled in pairs(env.hud) do
		if gui.Parent then gui.Enabled = wasEnabled end
	end
end

local function currentSettings(): any
	local hooks = Cutscene.hooks or {}
	local data = hooks.store and hooks.store.data
	if data and type(data.settings) == "table" then
		return data.settings
	end
	return {}
end

-- Regie -------------------------------------------------------------------------------------
-- Schlag: Ausholen, Hieb mit Lichtbogen, Treffer auf die Klinge des Gegners (Parade)
local function strike(ctx: any, attacker: any, defender: any, kind: string)
	local scene = ctx.scene
	local duck, sword = attacker.duck, attacker.sword
	local s = unitOf(duck)
	local shoulder = (duck.rig.nodes[2] * CF(0.9 * s, 0.7 * s, -0.3 * s)).Position
	local forward = (defender.duck.cf.Position - duck.cf.Position) * V3(1, 0, 1)
	forward = if forward.Magnitude > 0.01 then forward.Unit else duck.cf.LookVector
	local up = V3(0, 1, 0)
	local right = forward:Cross(up)
	-- Ausholen
	if kind == "side" then
		swordTo(ctx, sword, -85, 80, 0, 0.07, Ease.Quad, Dir.Out)
	elseif kind == "up" then
		swordTo(ctx, sword, -150, -10, 0, 0.07, Ease.Quad, Dir.Out)
	else
		swordTo(ctx, sword, 30, 0, 0, 0.07, Ease.Quad, Dir.Out)
	end
	duck.over.wing = -1.5
	scene:after(0.07, function()
		local plane: CFrame
		local from, to
		if kind == "side" then
			swordTo(ctx, sword, -88, -80, 0, 0.1, Ease.Quint, Dir.Out)
			plane = CFrame.fromMatrix(shoulder, forward, right)
			from, to = rad(-80), rad(85)
		elseif kind == "up" then
			swordTo(ctx, sword, 10, 10, 0, 0.1, Ease.Quint, Dir.Out)
			plane = CFrame.fromMatrix(shoulder, forward, up)
			from, to = rad(-60), rad(100)
		else
			swordTo(ctx, sword, -125, 10, 0, 0.1, Ease.Quint, Dir.Out)
			plane = CFrame.fromMatrix(shoulder, forward, up)
			from, to = rad(105), rad(-50)
		end
		slash(ctx, plane, sword.length * 0.95, from, to, sword.color, sword.hot, 1.9, 0.3)
		duck:wobble(forward.X * 2, forward.Z * 2)
		Audio.play("swing", 1.05 + ctx.rng:NextNumber(0, 0.25), 0.8)
	end)
	scene:after(0.15, function()
		local contact = (swordMid(attacker.sword) + swordMid(defender.sword)) / 2
		burst(ctx, contact, sword.color, 22, {hot = WHITE, size = 0.8, speed = {16, 42}, life = {0.25, 0.6}})
		burst(ctx, contact, defender.sword.color, 10, {hot = WHITE, size = 0.5, speed = {10, 30}, life = {0.2, 0.45}})
		defender.duck:squash(0.12)
		defender.duck:wobble(-forward.X * 3, -forward.Z * 3)
		swordTo(ctx, defender.sword, -62, if kind == "side" then 40 else -25, 0, 0.08, Ease.Back, Dir.Out)
		duck.over.wing = nil
		scene:shake(0.22)
		scene:kick(3)
		Audio.play("crack", 1.6 + ctx.rng:NextNumber(0, 0.3), 0.32)
		Audio.play("glass", 1.5 + ctx.rng:NextNumber(0, 0.3), 0.18)
	end)
end

-- Schwebende Sichelhiebe rund um die Kaempfer (Slash-Gewitter)
local function slashStorm(ctx: any, center: Vector3, duration: number, rate: number)
	local rng = ctx.rng
	local elapsed, acc, flip = 0, 0, false
	ctx.scene:every(function(dt: number)
		elapsed += dt
		acc += dt * rate * ctx.fxScale
		while acc >= 1 do
			acc -= 1
			flip = not flip
			local offset = V3(rng:NextNumber(-4, 4), rng:NextNumber(-1.5, 3.5), rng:NextNumber(-3, 3))
			local cf = CF(center + offset) * Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), rng:NextNumber(0, TAU))
			local span = rad(rng:NextNumber(90, 160))
			local start = rng:NextNumber(0, TAU)
			local color = if flip then GOLD else VIOLET
			slash(ctx, cf, rng:NextNumber(5, 12), start, start + span, color, if flip then GOLD_HOT else VIOLET_HOT, rng:NextNumber(1.2, 2.4), rng:NextNumber(0.28, 0.42))
		end
		return elapsed < duration
	end)
end

-- Regie Version 3 (Kampfstil wie "The Strongest Battlegrounds"): steckt im Modul MoonDuelV3.
-- Hier nur die Bruecke: die Bausteine dieses Skripts gehen als Tabelle mit.
local function directV3(ctx: any): boolean
	return DirectV3(ctx, {
		G = G, S = S, STAGE = STAGE, PLANET_DIR = PLANET_DIR, PLANET_DISTANCE = PLANET_DISTANCE,
		GOLD = GOLD, GOLD_HOT = GOLD_HOT, STAR_BLUE = STAR_BLUE, VIOLET = VIOLET, VIOLET_HOT = VIOLET_HOT,
		anchored = anchored, burst = burst, debris = debris, dust = dust, eyeAt = eyeAt, faceShot = faceShot,
		magicCircle = magicCircle, orbit = orbit, ring = ring, screenOf = screenOf, seq = seq,
		shootingStar = shootingStar, slash = slash, starPillar = starPillar, swordTip = swordTip, swordTo = swordTo,
	})
end

-- Weisser Bildschirm -> Event-Start -> Rueckflug ueber den Marktplatz zur Spielfigur
local function finale(ctx: any, mode: string)
	local scene = ctx.scene
	scene.skip = false
	if mode ~= "full" then
		scene:fade(true, 0.3, WHITE)
		task.wait(0.32)
	end
	-- Mond abbauen, Licht zurueck. Erst das Event starten, dann das Licht freigeben: so gilt sofort
	-- die Lichtstimmung des Events.
	if mode ~= "aborted" and ctx.onFlash and not ctx.flashed then
		ctx.flashed = true
		local ok, err = pcall(ctx.onFlash)
		if not ok then
			warn("[BreedADuck] Mond-Duell: " .. tostring(err))
		end
	end
	RunService:UnbindFromRenderStep("BreedADuckDuelProps")
	for _, sword in ipairs(ctx.swords) do
		sword.model:Destroy()
	end
	ctx.hero.duck:destroy()
	ctx.shadow.duck:destroy()
	if ctx.set then
		ctx.set:Destroy()
		ctx.set = nil
	end
	if ctx.sky then
		ctx.sky:Destroy()
		ctx.sky = nil
	end
	scene:speedLines(0)
	scene:restoreLighting()
	restoreExtraLighting(ctx)
	if ctx.clouds then
		ctx.clouds.Enabled = true
		ctx.clouds = nil
	end
	-- ab jetzt gilt das aktuelle Licht als "Original" (sonst setzt das Aufraeumen den Tag zurueck)
	scene.savedLighting = scene:captureLighting()
	Audio.destroy(1.2)

	local center = EventWorldData.CENTER
	local returnCF, returnFov = ctx.returnCF, ctx.returnFov
	local quick = mode ~= "full" or ctx.skipRequested
	if mode == "aborted" or not workspace:FindFirstChild("World") then
		scene:cut(returnCF, returnFov)
		scene:fade(false, 0.35, WHITE)
		task.wait(0.35)
		return
	end
	-- Ueber dem Marktplatz: der Hub verwandelt sich gerade
	local high = CFrame.lookAt(center + V3(14, 66, -96), center + V3(0, 12, 0))
	scene:cut(high, 58)
	local title = scene:title("STERNENNACHT", {size = 60, position = UDim2.fromScale(0.5, 0.36), color = rgb(255, 240, 190), glow = GOLD, stagger = 0.03, fadeIn = 0.5})
	scene:line("Sammle Sternschnuppen auf dem Marktplatz!", if quick then 1.8 else 3.2, {position = UDim2.fromScale(0.5, 0.47), size = 28, glow = Color3.new(0, 0, 0), glowSize = 2})
	scene:fade(false, if quick then 0.5 else 1.0, WHITE)
	local glide = if quick then 1.5 else 3.1
	scene:glide(returnCF, glide, returnFov, Ease.Sine, Dir.InOut)
	local deadline = os.clock() + glide
	while os.clock() < deadline do
		if ctx.skipRequested and not quick then
			-- zweites Ueberspringen im Rueckflug: direkt zur Spielfigur
			scene:cut(returnCF, returnFov)
			break
		end
		RunService.RenderStepped:Wait()
	end
	scene:fadeOut(title, 0.35)
	scene:letterbox(false, 0.45)
	task.wait(0.45)
end

local function cleanup(ctx: any)
	pcall(function()
		RunService:UnbindFromRenderStep("BreedADuckDuelProps")
	end)
	if ctx.sky then
		ctx.sky:Destroy()
		ctx.sky = nil
	end
	pcall(function()
		ctx.scene:destroy()
	end)
	pcall(Audio.destroy, 0)
	restoreExtraLighting(ctx)
	if ctx.clouds then
		pcall(function()
			ctx.clouds.Enabled = true
		end)
		ctx.clouds = nil
	end
	Camera.CameraType = Enum.CameraType.Custom
	Camera.FieldOfView = ctx.returnFov or 70
	leaveCinema(ctx)
	LocalPlayer:SetAttribute("MoonDuel", nil)
	if RunService:IsStudio() then
		LocalPlayer:SetAttribute("IntroFreeze", nil)
		LocalPlayer:SetAttribute("DuelSceneTime", nil)
	end
end

-- Oeffentlich ---------------------------------------------------------------------------------
function MoonDuel.isPlaying(): boolean
	return active ~= nil
end

function MoonDuel.canPlay(isBusy: (() -> boolean)?): boolean
	if active or Cutscene.running then
		return false
	end
	local character = LocalPlayer.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return false
	end
	if Camera.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	if workspace:FindFirstChild("HatchScene") then
		return false
	end
	if isBusy and isBusy() then
		return false
	end
	return true
end

-- Bricht die Sequenz ab (z. B. wenn das Event vorzeitig endet). onFlash wird dann nicht gerufen.
function MoonDuel.abort()
	local ctx = active
	if ctx then
		ctx.aborted = true
		ctx.scene.skip = true
	end
end

-- Spielt die Sequenz und wartet bis zum Ende. onFlash laeuft genau einmal, wenn das Bild weiss ist.
function MoonDuel.play(onFlash: (() -> ())?)
	if active then
		return
	end
	local scene = Cine.create()
	-- 2.39:1 presentation, scoped to this cinematic rather than changing every intro.
	scene.letterbox = function(self, on, duration)
		local h = if on then 0.128 else 0
		local info = TweenInfo.new(duration or 0.35, Ease.Sine, Dir.InOut)
		TweenService:Create(self.barTop, info, {Size = UDim2.fromScale(1, h)}):Play()
		TweenService:Create(self.barBottom, info, {Size = UDim2.fromScale(1, h)}):Play()
	end
	if RunService:IsStudio() then
		local normalStep = scene.step
		scene.step = function(self, dt)
			local speed = LocalPlayer:GetAttribute("DuelPreviewSpeed")
			normalStep(self, dt * (if type(speed) == "number" then math.clamp(speed, 0.15, 1) else 1))
		end
	end
	local settings = currentSettings()
	local ctx: any = {
		scene = scene, onFlash = onFlash, swords = {}, rng = Random.new(),
		fxScale = if settings.particles == false then 0.5 else 1,
		returnCF = Camera.CFrame, returnFov = Camera.FieldOfView,
	}
	active = ctx
	LocalPlayer:SetAttribute("MoonDuel", true)
	local ok, err = pcall(function()
		-- sanft schwarz werden (die Szene beginnt sonst mit einem harten Schnitt)
		scene.cover.BackgroundTransparency = 1
		scene:start()
		scene:fade(true, 0.45)
		task.wait(0.47)
		enterCinema(ctx)
		scene:camera(true)
		scene:cut(Camera.CFrame, Camera.FieldOfView)
		scene:skipButton(function()
			ctx.skipRequested = true
			scene.skip = true
		end)
		-- Klang (Event-Musik-Regler gilt auch fuer die Musik der Sequenz)
		local musicLevel = if type(settings.event_music) == "number" then settings.event_music else (if type(settings.music) == "number" then settings.music else 0.5)
		Audio.init({music = musicLevel, sfx = if type(settings.sfx) == "number" then settings.sfx else 0.8, profile = "moon"})
		task.spawn(Audio.preload, {"battle", "wings", "swing", "metalClash", "impact", "rockBreak", "crack", "whoosh", "zip", "zap", "riser", "rumble", "bigBoom", "blast", "boom", "sonic", "thunder", "thud", "quack", "chime"})
		-- Weltraum: Nacht, keine Sonne und kein Mond am Himmel, viele Sterne, kein Dunst
		-- Licht im All: hartes Licht vom Enten-Planeten (Randlicht), tiefe blaue Schatten, kuehle Lichter.
		-- Keine flache graue Beleuchtung mehr: wenig Umgebungslicht, scharfe Schatten, starker Kontrast.
		local extra = {}
		for _, key in ipairs(EXTRA_LIGHTING) do
			extra[key] = (Lighting :: any)[key]
		end
		ctx.extraLighting = extra
		local clock, latitude = aimLight(PLANET_DIR)
		scene:applyLighting({
			ClockTime = clock, GeographicLatitude = latitude, Brightness = 4.6,
			Ambient = rgb(30, 32, 50), OutdoorAmbient = rgb(56, 66, 104),
			ExposureCompensation = 0.3, FogEnd = 100000, FogColor = rgb(8, 10, 22),
		}, {Density = 0, Haze = 0, Glare = 0, Offset = 0}, {Intensity = 0.6, Threshold = 1.45, Size = 26}, false)
		pcall(function()
			Lighting.ColorShift_Top = rgb(150, 186, 255)
			Lighting.ColorShift_Bottom = rgb(14, 18, 40)
			Lighting.EnvironmentDiffuseScale = 0.25
			Lighting.EnvironmentSpecularScale = 0.7
			Lighting.ShadowSoftness = 0.04
		end)
		-- Farbkorrektur der Welt (Event-Stimmung) neutral: das Duell hat seine eigene Farbgebung.
		-- captureLighting hat sie gesichert, restoreLighting stellt sie am Ende wieder her.
		for child in pairs(scene.savedLighting.effects) do
			if child:IsA("ColorCorrectionEffect") and child.Parent then
				child.TintColor = WHITE
				child.Saturation = 0
				child.Contrast = 0
				child.Brightness = 0
			end
		end
		-- Keine Wolken im All (Terrain-Wolken der Insel ausblenden, am Ende zurueck)
		local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
		if clouds and clouds.Enabled then
			clouds.Enabled = false
			ctx.clouds = clouds
		end
		local sky = Instance.new("Sky")
		sky.Name = "MoonDuelSky"
		sky.CelestialBodiesShown = false
		sky.StarCount = 6000
		sky.Parent = Lighting
		ctx.sky = sky
		ctx.baseGrade = {TintColor = rgb(226, 234, 255), Saturation = 0.06, Contrast = 0.3, Brightness = 0.02}
		scene:tint(ctx.baseGrade, 0)
		-- Kulisse und Darsteller
		buildSet(ctx)
		local H = Actors.duck(scene, STAR_DUCK, {mode = "idle", stiff = 170, damp = 8, name = "DuelStar", parent = ctx.set, cf = CFrame.lookAt(G(-10, 0), G(10, 0))})
		local D = Actors.duck(scene, SHADOW_DUCK, {mode = "idle", stiff = 170, damp = 8, name = "DuelShadow", parent = ctx.set, cf = CFrame.lookAt(G(10, 0), G(-10, 0))})
		ctx.hero = {duck = H}
		ctx.shadow = {duck = D}
		ctx.signature = DuelFX.new(ctx)
		ctx.signature.levitate(G(0, 10), 27, 36, 0.8)
		-- Keep the feather shapes readable beside emissive weapons.
		for _, duck in ipairs({H, D}) do
			for _, item in ipairs(duck.model:GetDescendants()) do
				if item:IsA("PointLight") then item.Brightness *= 0.18 end
			end
		end
		ctx.hero.sword = buildSword(ctx, "star", H)
		ctx.shadow.sword = buildSword(ctx, "shadow", D)
		table.insert(ctx.swords, ctx.hero.sword)
		table.insert(ctx.swords, ctx.shadow.sword)
		-- Konturlicht: kuehle Kante vom Planeten definiert die Silhouetten
		VFX.rim(H.model, rgb(178, 208, 255), 0.25)
		VFX.rim(D.model, rgb(206, 170, 255), 0.25)
		D:setEyes(0.35)
		RunService:BindToRenderStep("BreedADuckDuelProps", Enum.RenderPriority.Camera.Value + 3, function()
			placeSwords(ctx)
		end)
		-- Studio: Standbilder fuer die Kontrolle (Attribut DuelFreezeAt = Szenenzeit)
		if RunService:IsStudio() then
			local start = scene.clock
			local lastTime = 0
			scene:every(function()
				if scene.clock - lastTime > 0.1 then
					lastTime = scene.clock
					LocalPlayer:SetAttribute("DuelSceneTime", math.floor((scene.clock - start) * 10) / 10)
				end
				local freezeAt = LocalPlayer:GetAttribute("DuelFreezeAt")
				if type(freezeAt) == "number" and scene.clock - start >= freezeAt then
					LocalPlayer:SetAttribute("DuelFreezeAt", nil)
					LocalPlayer:SetAttribute("IntroFreeze", true)
				end
				return true
			end, true)
		end
		-- Regie Version 3 (Modul MoonDuelV3)
		local completed = directV3(ctx)
		local mode = if ctx.aborted then "aborted" elseif completed then "full" else "skipped"
		finale(ctx, mode)
	end)
	if not ok then
		warn("[BreedADuck] Mond-Duell abgebrochen: " .. tostring(err))
		-- das Event soll trotzdem starten
		if not ctx.aborted and ctx.onFlash and not ctx.flashed then
			ctx.flashed = true
			pcall(ctx.onFlash)
		end
	end
	cleanup(ctx)
	active = nil
end

-- Studio preview controls share this module's actual state.
if RunService:IsStudio() then
	local queuedPreview = false
	local function requestPreview()
		if not LocalPlayer:GetAttribute("DuelPlay") then return end
		LocalPlayer:SetAttribute("DuelPlay", nil)
		if queuedPreview or active then return end
		queuedPreview = true
		task.spawn(function()
			local deadline = os.clock() + 30
			while not MoonDuel.canPlay() and os.clock() < deadline do task.wait(0.15) end
			queuedPreview = false
			if MoonDuel.canPlay() then MoonDuel.play(nil) end
		end)
	end
	LocalPlayer:GetAttributeChangedSignal("DuelSkip"):Connect(function()
		if LocalPlayer:GetAttribute("DuelSkip") then
			LocalPlayer:SetAttribute("DuelSkip", nil)
			if active then active.skipRequested = true; active.scene.skip = true end
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("DuelPlay"):Connect(requestPreview)
	LocalPlayer:SetAttribute("MoonDuelReady", true)
	local Director = require(script.Parent:WaitForChild("MoonDuelDirector"))
	Director.attach()
	requestPreview()
end

return MoonDuel
