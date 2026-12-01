--!nonstrict
-- Mond-Duell: Effekte. Nutzt die Blender-Modelle aus ReplicatedStorage.BreedADuck.CinematicAssets.DuelMeshes
-- (Sichelhiebe, Schockwellen, Windringe, Treffer-Sterne, Krater, Risse, Kuppeln, Speed-Kegel, Spiral-Aura)
-- und eigene Partikel-Texturen. Fehlt ein Modell, baut jede Funktion den Effekt aus einfachen Teilen
-- nach, damit die Szene auch ohne hochgeladene Assets gut aussieht.
-- Alle Bewegungen laufen ueber die Szenenuhr (Cine), damit Zeitlupe, Freeze-Frames und Hit-Stop
-- die Effekte mitnehmen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VFX = {}

local V3 = Vector3.new
local CF = CFrame.new
local Angles = CFrame.Angles
local rad = math.rad
local sin, cos = math.sin, math.cos
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

-- Texturen: eigene (in Blender erzeugt) mit Rueckfall auf Roblox-Standardtexturen
local FALLBACK = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	glow = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/sparkles_main.dds",
	streak = "rbxasset://textures/particles/sparkles_main.dds",
	crackle = "rbxasset://textures/particles/sparkles_main.dds",
	rock = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
}

local library: Instance? = nil
local function lib(): Instance?
	if library and library.Parent then
		return library
	end
	local root = ReplicatedStorage:FindFirstChild("BreedADuck")
	local assets = root and root:FindFirstChild("CinematicAssets")
	library = assets and assets:FindFirstChild("DuelMeshes")
	return library
end

function VFX.texture(name: string): string
	local folder = lib()
	local id = folder and folder:GetAttribute("tex_" .. name)
	if type(id) == "string" and id ~= "" then
		return id
	end
	return FALLBACK[name] or FALLBACK.spark
end

local function hasTexture(name: string): boolean
	local folder = lib()
	local id = folder and folder:GetAttribute("tex_" .. name)
	return type(id) == "string" and id ~= ""
end

-- Vorlage eines Meshes. BaseSize = Groesse bei Massstab 1, Offset = Lage des Mesh-Mittelpunkts
-- relativ zum Modell-Ursprung (beides in Studs, wie in Blender modelliert).
function VFX.template(name: string): MeshPart?
	local folder = lib()
	local part = folder and folder:FindFirstChild(name)
	if part and part:IsA("MeshPart") then
		return part
	end
	return nil
end

function VFX.has(name: string): boolean
	return VFX.template(name) ~= nil
end

local function prep(part: BasePart, parent: Instance?)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	if parent then
		part.Parent = parent
	end
	return part
end

-- Kopie eines Meshes; gibt Teil, Grundgroesse und Versatz zurueck
function VFX.mesh(name: string, color: Color3?, material: Enum.Material?, parent: Instance?): (MeshPart?, Vector3, Vector3)
	local template = VFX.template(name)
	if not template then
		return nil, V3(1, 1, 1), V3()
	end
	local part = template:Clone() :: MeshPart
	prep(part)
	if color then
		part.Color = color
	end
	if material then
		part.Material = material
	end
	local base = template:GetAttribute("BaseSize")
	local offset = template:GetAttribute("Offset")
	if parent then
		part.Parent = parent
	end
	return part, (if typeof(base) == "Vector3" then base else template.Size), (if typeof(offset) == "Vector3" then offset else V3())
end

-- Setzt ein Mesh so, dass sein Modell-Ursprung bei origin liegt (Massstab k je Achse)
local function placeMesh(part: BasePart, base: Vector3, offset: Vector3, origin: CFrame, k: Vector3)
	part.Size = V3(math.max(0.01, base.X * k.X), math.max(0.01, base.Y * k.Y), math.max(0.01, base.Z * k.Z))
	part.CFrame = origin * CF(offset.X * k.X, offset.Y * k.Y, offset.Z * k.Z)
end
VFX.placeMesh = placeMesh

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
VFX.seq = seq

-- Lebensdauer ueber die Szenenuhr; fn(t) pro Bild, done am Ende
local function lifetime(ctx: any, life: number, fn: (number) -> (), done: (() -> ())?)
	local age = 0
	ctx.scene:every(function(dt: number)
		age += dt
		local t = math.clamp(age / life, 0, 1)
		local ok = pcall(fn, t)
		if t >= 1 or not ok then
			if done then
				pcall(done)
			end
			return false
		end
		return true
	end)
end
VFX.lifetime = lifetime

local function easeOut(t: number, p: number?): number
	return 1 - (1 - t) ^ (p or 3)
end

local function neonPart(ctx: any, color: Color3, parent: Instance?): Part
	local p = Instance.new("Part")
	prep(p)
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = V3(1, 1, 1)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or ctx.fx
	return p
end

-- Ring aus n Leuchtsegmenten in der XZ-Ebene von frame (Rueckfall fuer Schockwellen und Windringe)
local function segmentRing(ctx: any, n: number, color: Color3)
	local parts, cframes = {}, {}
	for i = 1, n do
		parts[i] = neonPart(ctx, color)
		cframes[i] = CFrame.identity
	end
	local ring = {}
	function ring.set(frame: CFrame, r: number, thick: number, height: number, transparency: number)
		local seg = TAU * r / n * 1.08
		for i, part in ipairs(parts) do
			local a = (i - 0.5) / n * TAU
			local p = frame * V3(cos(a) * r, 0, sin(a) * r)
			local tangent = frame:VectorToWorldSpace(V3(-sin(a), 0, cos(a)))
			cframes[i] = CFrame.lookAt(p, p + tangent, frame.UpVector)
			part.Size = V3(math.max(0.05, thick), math.max(0.05, height), math.max(0.05, seg))
			part.Transparency = transparency
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	function ring.destroy()
		for _, p in ipairs(parts) do
			p:Destroy()
		end
	end
	return ring
end

-- Partikel ---------------------------------------------------------------------------------------
-- Einmaliger Partikelstoss an einer Weltposition (Attachment am FxAnker)
function VFX.emit(ctx: any, position: Vector3, o: any)
	local att = Instance.new("Attachment")
	if o.up then
		att.CFrame = CFrame.lookAt(position, position + o.up) * Angles(-math.pi / 2, 0, 0)
	else
		att.Position = position
	end
	att.Parent = ctx.anchor
	local e = Instance.new("ParticleEmitter")
	e.Texture = VFX.texture(o.texture or "spark")
	e.Color = o.colorSeq or ColorSequence.new(o.hot or WHITE, o.color or WHITE)
	e.LightEmission = o.light or 1
	e.LightInfluence = o.influence or 0
	e.Size = o.size or seq(1, 0)
	e.Transparency = o.transparency or seq(0, 1)
	e.Speed = NumberRange.new(o.speed and o.speed[1] or 10, o.speed and o.speed[2] or 30)
	e.SpreadAngle = o.spread or Vector2.new(180, 180)
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(o.life and o.life[1] or 0.3, o.life and o.life[2] or 0.6)
	e.Drag = o.drag or 2
	e.Acceleration = o.accel or V3()
	e.Rotation = o.rotation or NumberRange.new(0, 360)
	e.RotSpeed = o.rotSpeed or NumberRange.new(-120, 120)
	e.Orientation = o.orientation or Enum.ParticleOrientation.FacingCamera
	e.Squash = o.squash or NumberSequence.new(0)
	e.ZOffset = o.zOffset or 0
	e.Brightness = o.brightness or 1
	e.Rate = 0
	e.Parent = att
	local count = math.max(1, math.floor((o.count or 10) * (ctx.fxScale or 1)))
	e:Emit(count)
	task.delay((o.life and o.life[2] or 0.6) + 0.3, function()
		att:Destroy()
	end)
	return e
end

-- Funken: lange, gestreckte Lichtstriche (Orientierung entlang der Flugrichtung)
function VFX.sparks(ctx: any, position: Vector3, color: Color3, count: number, power: number?)
	local p = power or 1
	VFX.emit(ctx, position, {
		texture = "streak", color = color, hot = WHITE, count = count,
		size = seq(0.7 * p, 0.35 * p, 0), squash = seq(-2.2, -1.2), orientation = Enum.ParticleOrientation.VelocityParallel,
		speed = {30 * p, 80 * p}, life = {0.18, 0.45}, drag = 6, accel = V3(0, -18, 0), rotSpeed = NumberRange.new(0),
		rotation = NumberRange.new(0), transparency = seq(0, 0.1, 1), brightness = 2,
	})
	VFX.emit(ctx, position, {
		texture = "spark", color = color, hot = WHITE, count = math.ceil(count * 0.4),
		size = seq(1.6 * p, 0.6 * p, 0), speed = {6 * p, 18 * p}, life = {0.12, 0.3}, drag = 8, brightness = 2.5,
	})
end

-- Kern-Blitz: ein greller Stern, der kurz aufpoppt
function VFX.flare(ctx: any, position: Vector3, color: Color3, size: number)
	VFX.emit(ctx, position, {
		texture = "spark", color = color, hot = WHITE, count = 1, size = seq(size * 0.4, size, size * 1.15),
		speed = {0, 0}, life = {0.16, 0.16}, transparency = seq(0, 0.05, 1), rotation = NumberRange.new(0, 90),
		rotSpeed = NumberRange.new(0), brightness = 3, zOffset = 2,
	})
	VFX.emit(ctx, position, {
		texture = "glow", color = color, hot = color, count = 1, size = seq(size * 1.2, size * 2.2),
		speed = {0, 0}, life = {0.28, 0.28}, transparency = seq(0.15, 1), brightness = 1.5, zOffset = 1,
	})
end

-- Mondstaub (weich, vom Licht beleuchtet, langsam)
function VFX.smoke(ctx: any, position: Vector3, count: number, power: number?, color: Color3?)
	local p = power or 1
	VFX.emit(ctx, position, {
		texture = "smoke", color = color or Color3.fromRGB(196, 200, 218), hot = Color3.fromRGB(232, 236, 248),
		count = count, light = 0.05, influence = 0.8, size = seq(2.2 * p, 5 * p, 7 * p), transparency = seq(0.3, 0.6, 1),
		speed = {6 * p, 20 * p}, spread = Vector2.new(85, 85), life = {1.2, 2.4}, drag = 2.6, accel = V3(0, 0.5, 0),
		rotSpeed = NumberRange.new(-30, 30),
	})
end

-- Gesteinssplitter als Partikel (billig, viele, Mond-Schwerkraft)
function VFX.grit(ctx: any, position: Vector3, count: number, power: number?)
	local p = power or 1
	VFX.emit(ctx, position, {
		texture = "rock", colorSeq = ColorSequence.new(Color3.fromRGB(200, 202, 214)), count = count, light = 0, influence = 1,
		size = seq(0.5 * p, 0.45 * p, 0.3 * p), transparency = seq(0, 0, 1), speed = {14 * p, 40 * p}, spread = Vector2.new(60, 60),
		life = {0.9, 1.8}, drag = 0.6, accel = V3(0, -22, 0), rotSpeed = NumberRange.new(-360, 360),
	})
end

-- Mesh-Effekte (mit Rueckfall auf Teile) --------------------------------------------------------
-- Schockwellen-Kegel: flacher, steigender Ring, der sich ausbreitet. normal = Ausrichtung.
function VFX.shock(ctx: any, position: Vector3, normal: Vector3?, r0: number, r1: number, color: Color3, life: number?, height: number?)
	local up = (normal or V3(0, 1, 0))
	up = if up.Magnitude > 0.01 then up.Unit else V3(0, 1, 0)
	local frame = CFrame.lookAt(position, position + up) * Angles(-math.pi / 2, 0, 0)
	local h = height or 1
	local part, base, off = VFX.mesh("ShockCone", color, Enum.Material.Neon, ctx.fx)
	if part then
		lifetime(ctx, life or 0.5, function(t)
			local a = easeOut(t, 3)
			local r = r0 + (r1 - r0) * a
			placeMesh(part, base, off, frame * Angles(0, t * 0.6, 0), V3(r, r * 0.35 * h * (1 - t * 0.5), r))
			part.Transparency = math.clamp(t ^ 1.3, 0, 1)
		end, function()
			part:Destroy()
		end)
		return
	end
	local n = math.clamp(math.floor(r1 * 0.9), 20, 44)
	local ring = segmentRing(ctx, n, color)
	lifetime(ctx, life or 0.5, function(t)
		local a = easeOut(t, 3)
		local r = r0 + (r1 - r0) * a
		local thick = math.max(0.2, r * 0.05) * (1 - t * 0.7)
		ring.set(frame, r, thick, math.max(0.12, r * 0.07 * h) * (1 - t * 0.6), math.clamp(0.05 + t ^ 1.2, 0, 1))
	end, function()
		ring.destroy()
	end)
end

-- Flacher Ring am Boden (Partikel mit Ring-Textur, sonst Leuchtsegmente)
function VFX.groundRing(ctx: any, position: Vector3, color: Color3, size: number, life: number?)
	if not hasTexture("ring") then
		VFX.shock(ctx, position + V3(0, 0.15, 0), nil, size * 0.08, size * 0.5, color, life or 0.5, 0.25)
		return
	end
	VFX.emit(ctx, position + V3(0, 0.2, 0), {
		texture = "ring", color = color, hot = WHITE, count = 1, up = V3(0, 1, 0),
		orientation = Enum.ParticleOrientation.VelocityPerpendicular, speed = {0.01, 0.01}, spread = Vector2.new(0, 0),
		size = seq(size * 0.15, size * 0.8, size), transparency = seq(0, 0.3, 1), life = {life or 0.5, life or 0.5},
		rotSpeed = NumberRange.new(0), drag = 0, brightness = 2,
	})
end

-- Sichelhieb: arcCF = Mittelpunkt des Kreises, UpVector = Normale der Hiebebene, RightVector zeigt
-- zur Mitte des Bogens. Nur mit Mesh (sonst zeichnet MoonDuel den Bogen aus Strahlen).
function VFX.slash(ctx: any, arcCF: CFrame, radius: number, color: Color3, hot: Color3?, life: number?, o: any?)
	local opts = o or {}
	local total = life or 0.32
	local sweep = rad(opts.sweep or 70)
	local core, cBase, cOff = VFX.mesh("SlashCrescent", hot or WHITE, Enum.Material.Neon, ctx.fx)
	if not core then
		return false
	end
	local outer, oBase, oOff = VFX.mesh("SlashWide", color, Enum.Material.Neon, ctx.fx)
	local thick = opts.thickness or 1
	lifetime(ctx, total, function(t)
		local a = easeOut(t, 4)
		local spin = -sweep * 0.6 + sweep * a
		local grow = radius * (0.82 + 0.3 * a)
		local origin = arcCF * Angles(0, spin, 0)
		placeMesh(core, cBase, cOff, origin, V3(grow, grow * 0.6 * thick, grow))
		core.Transparency = math.clamp(t * 1.6 - 0.35, 0, 1)
		if outer then
			local g2 = grow * 1.06
			placeMesh(outer, oBase, oOff, origin * Angles(0, -0.08 * math.sign(sweep), 0), V3(g2, g2 * 0.5 * thick, g2))
			outer.Transparency = math.clamp(0.25 + t * 1.1, 0, 1)
		end
	end, function()
		core:Destroy()
		if outer then
			outer:Destroy()
		end
	end)
	return true
end

-- Windring um eine Bewegungsrichtung (Sprung, Sprint, Teleport)
function VFX.windRing(ctx: any, position: Vector3, direction: Vector3, size: number, color: Color3?, life: number?)
	if direction.Magnitude < 0.01 then
		return
	end
	local frame = CFrame.lookAt(position, position + direction.Unit) * Angles(-math.pi / 2, 0, 0)
	local part, base, off = VFX.mesh("WindRing", color or WHITE, Enum.Material.Neon, ctx.fx)
	if part then
		lifetime(ctx, life or 0.35, function(t)
			local a = easeOut(t, 3)
			local r = size * (0.35 + 0.9 * a)
			placeMesh(part, base, off, frame * Angles(0, t * 2.4, 0), V3(r, r * 2.2, r))
			part.Transparency = math.clamp(0.1 + t * 0.95, 0, 1)
		end, function()
			part:Destroy()
		end)
		return
	end
	local ring = segmentRing(ctx, 18, color or WHITE)
	lifetime(ctx, life or 0.35, function(t)
		local a = easeOut(t, 3)
		local r = size * (0.35 + 0.9 * a)
		ring.set(frame * Angles(0, t * 2.4, 0), r, 0.12 * (1 - t * 0.5), 0.35 * (1 - t * 0.5), math.clamp(0.15 + t, 0, 1))
	end, function()
		ring.destroy()
	end)
end

-- Treffer-Stern: duenne Lichtspitzen, die aus dem Treffpunkt schiessen
function VFX.impactStar(ctx: any, position: Vector3, color: Color3, size: number, life: number?)
	local spin = Angles(ctx.rng:NextNumber(0, TAU), ctx.rng:NextNumber(0, TAU), ctx.rng:NextNumber(0, TAU))
	local part, base, off = VFX.mesh("ImpactSpikes", color, Enum.Material.Neon, ctx.fx)
	if part then
		lifetime(ctx, life or 0.18, function(t)
			local a = easeOut(t, 2)
			local s = size * (0.45 + 0.75 * a)
			placeMesh(part, base, off, CF(position) * spin, V3(s, s, s))
			part.Transparency = math.clamp(t * t, 0, 1)
		end, function()
			part:Destroy()
		end)
		return
	end
	local spikes = {}
	for i = 1, 9 do
		local dir = V3(ctx.rng:NextNumber(-1, 1), ctx.rng:NextNumber(-0.6, 1), ctx.rng:NextNumber(-1, 1))
		dir = if dir.Magnitude > 0.05 then dir.Unit else V3(0, 1, 0)
		table.insert(spikes, {part = neonPart(ctx, if i % 3 == 0 then WHITE else color), dir = dir, len = ctx.rng:NextNumber(0.6, 1)})
	end
	lifetime(ctx, life or 0.18, function(t)
		local a = easeOut(t, 2)
		for _, s in ipairs(spikes) do
			local length = size * s.len * (0.4 + 0.8 * a)
			local tip = position + s.dir * length
			local w = math.max(0.06, size * 0.035 * (1 - t))
			s.part.Size = V3(w, w, length)
			s.part.CFrame = CFrame.lookAt(position + s.dir * (length * 0.5), tip)
			s.part.Transparency = math.clamp(t * t, 0, 1)
		end
	end, function()
		for _, s in ipairs(spikes) do
			s.part:Destroy()
		end
	end)
end

-- Explosions-Kuppel (Energieblase am Boden)
function VFX.dome(ctx: any, position: Vector3, radius: number, color: Color3, life: number?)
	local meshMode = VFX.has("BlastDome")
	local part, base, off = VFX.mesh("BlastDome", color, Enum.Material.Neon, ctx.fx)
	local shell, sBase, sOff
	if part then
		shell, sBase, sOff = VFX.mesh("BlastDome", WHITE, Enum.Material.ForceField, ctx.fx)
	else
		part = neonPart(ctx, color)
		part.Shape = Enum.PartType.Ball
		shell = neonPart(ctx, WHITE)
		shell.Shape = Enum.PartType.Ball
		shell.Material = Enum.Material.ForceField
	end
	lifetime(ctx, life or 0.7, function(t)
		local a = easeOut(t, 4)
		local r = radius * (0.25 + 0.75 * a)
		if meshMode then
			placeMesh(part, base, off, CF(position), V3(r, r * (1 - t * 0.35), r))
			if shell then
				local r2 = r * 1.04
				placeMesh(shell, sBase, sOff, CF(position) * Angles(0, t * 1.5, 0), V3(r2, r2 * (1 - t * 0.3), r2))
			end
		else
			part.Size = V3(r * 2, r * 2, r * 2)
			part.CFrame = CF(position)
			shell.Size = V3(r * 2.08, r * 2.08, r * 2.08)
			shell.CFrame = CF(position) * Angles(0, t * 1.5, 0)
		end
		part.Transparency = math.clamp(0.4 + t * 0.65, 0, 1)
		if shell then
			shell.Transparency = math.clamp(t * 1.1, 0, 1)
		end
	end, function()
		part:Destroy()
		if shell then
			shell:Destroy()
		end
	end)
end

-- Speed-Kegel: Lichtstreifen, die sich nach hinten oeffnen (Sprint, Teleport, Abschuss)
function VFX.speedCone(ctx: any, position: Vector3, direction: Vector3, length: number, color: Color3?, life: number?)
	if direction.Magnitude < 0.01 then
		return
	end
	local frame = CFrame.lookAt(position, position - direction.Unit) * Angles(-math.pi / 2, 0, 0)
	local part, base, off = VFX.mesh("SpeedCone", color or WHITE, Enum.Material.Neon, ctx.fx)
	if part then
		lifetime(ctx, life or 0.3, function(t)
			local a = easeOut(t, 2)
			local w = length * 0.45 * (0.6 + a * 0.6)
			placeMesh(part, base, off, frame * Angles(0, t * 1.2, 0), V3(w, length * (0.5 + a * 0.6), w))
			part.Transparency = math.clamp(0.15 + t * 0.9, 0, 1)
		end, function()
			part:Destroy()
		end)
		return
	end
	local streaks = {}
	for i = 1, 8 do
		table.insert(streaks, {part = neonPart(ctx, color or WHITE), a = i / 8 * TAU + ctx.rng:NextNumber(-0.2, 0.2), len = ctx.rng:NextNumber(0.6, 1)})
	end
	lifetime(ctx, life or 0.3, function(t)
		local a = easeOut(t, 2)
		for _, s in ipairs(streaks) do
			local L = length * s.len * (0.5 + a * 0.6)
			local spread = length * 0.25 * (0.6 + a * 0.6)
			local tail = frame * V3(cos(s.a) * spread, L, sin(s.a) * spread)
			local head = frame * V3(cos(s.a) * spread * 0.15, L * 0.1, sin(s.a) * spread * 0.15)
			local w = math.max(0.05, 0.12 * (1 - t))
			s.part.Size = V3(w, w, math.max(0.05, (tail - head).Magnitude))
			s.part.CFrame = CFrame.lookAt((head + tail) / 2, tail)
			s.part.Transparency = math.clamp(0.2 + t * 0.85, 0, 1)
		end
	end, function()
		for _, s in ipairs(streaks) do
			s.part:Destroy()
		end
	end)
end

-- Spiral-Aura (Aufladen): dreht sich und pulsiert, solange life laeuft
function VFX.spiral(ctx: any, position: Vector3, height: number, radius: number, color: Color3, life: number)
	local parts = {}
	for i = 1, 2 do
		local part, base, off = VFX.mesh("SpiralAura", if i == 1 then color else WHITE, Enum.Material.Neon, ctx.fx)
		if part then
			table.insert(parts, {part = part, base = base, off = off, dir = if i == 1 then 1 else -1, scale = if i == 1 then 1 else 0.78})
		end
	end
	if #parts == 0 then
		-- Rueckfall: aufsteigende Lichtfunken im Kreis
		local att = Instance.new("Attachment")
		att.Position = position
		att.Parent = ctx.anchor
		local e = Instance.new("ParticleEmitter")
		e.Texture = VFX.texture("spark")
		e.Color = ColorSequence.new(WHITE, color)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = seq(0.9, 0.4, 0)
		e.Transparency = seq(0, 1)
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Speed = NumberRange.new(height * 1.2, height * 2)
		e.SpreadAngle = Vector2.new(12, 12)
		e.Shape = Enum.ParticleEmitterShape.Cylinder
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.Rate = 60 * (ctx.fxScale or 1)
		e.Parent = att
		task.delay(life, function()
			e.Enabled = false
			task.delay(1, function()
				att:Destroy()
			end)
		end)
		return
	end
	lifetime(ctx, life, function(t)
		local age = t * life
		local fade = math.min(1, t * 6) * math.min(1, (1 - t) * 4)
		for _, p in ipairs(parts) do
			local r = radius * p.scale * (0.85 + 0.15 * sin(age * 9))
			placeMesh(p.part, p.base, p.off, CF(position) * Angles(0, age * 7 * p.dir, 0), V3(r * 2, height * (0.6 + 0.4 * fade), r * 2))
			p.part.Transparency = 1 - fade * 0.75
		end
	end, function()
		for _, p in ipairs(parts) do
			p.part:Destroy()
		end
	end)
end

-- Risse im Mondboden: gluehen auf, breiten sich aus und kuehlen zu dunklem Gestein ab.
-- Bleiben bis zum Ende der Szene liegen. spread = Sekunden, bis sie ganz ausgebreitet sind.
function VFX.cracks(ctx: any, position: Vector3, radius: number, glow: Color3, spread: number?)
	local holder = ctx.set or ctx.fx
	-- abgekuehlt: dunkles Blaugrau statt Schwarz, damit die Risse im Boden liegen und nicht wie Stoecke wirken
	local cool = Color3.fromRGB(72, 76, 102)
	local yaw = Angles(0, ctx.rng:NextNumber(0, TAU), 0)
	local mesh, cBase, cOff = VFX.mesh("GroundCracks", glow, Enum.Material.Neon, holder)
	if mesh then
		local grow = spread or 0.25
		lifetime(ctx, grow, function(t)
			local r = radius * (0.3 + 0.7 * easeOut(t, 2))
			placeMesh(mesh, cBase, cOff, CF(position + V3(0, 0.05, 0)) * yaw, V3(r, 1, r))
		end)
		lifetime(ctx, 2.8, function(t)
			local heat = 1 - math.clamp((t - 0.2) / 0.8, 0, 1)
			mesh.Color = cool:Lerp(glow, heat)
			mesh.Material = if heat > 0.2 then Enum.Material.Neon else Enum.Material.Slate
		end)
		return
	end
	-- Rueckfall: gezackte Leuchtlinien, die vom Zentrum nach aussen wachsen
	local segments = {}
	local branches = math.clamp(math.floor(radius * 0.9), 6, 11)
	for b = 1, branches do
		local angle = b / branches * TAU + ctx.rng:NextNumber(-0.25, 0.25)
		local dir = V3(cos(angle), 0, sin(angle))
		local p = V3()
		local steps = 5
		for s = 1, steps do
			local turn = ctx.rng:NextNumber(-0.55, 0.55)
			dir = (dir + V3(-dir.Z, 0, dir.X) * turn).Unit
			local length = radius / steps * ctx.rng:NextNumber(0.7, 1.25)
			local q = p + dir * length
			table.insert(segments, {a = p, b = q, w = 0.32 * (1 - (s - 1) / steps) + 0.06, at = (s - 1) / steps})
			if s >= 2 and ctx.rng:NextNumber() < 0.4 then
				local side = (dir + V3(-dir.Z, 0, dir.X) * (if ctx.rng:NextNumber() < 0.5 then -1 else 1) * 1.2).Unit
				table.insert(segments, {a = q, b = q + side * length * 0.7, w = 0.08, at = s / steps})
			end
			p = q
		end
	end
	local origin = CF(position + V3(0, 0.02, 0)) * yaw
	for _, seg in ipairs(segments) do
		local part = neonPart(ctx, glow, holder)
		seg.part = part
		seg.wa, seg.wb = origin * seg.a, origin * seg.b
		part.Transparency = 1
	end
	local grow = spread or 0.3
	lifetime(ctx, 2.8 + grow, function(t)
		local age = t * (2.8 + grow)
		local reach = math.clamp(age / grow, 0, 1)
		local heat = 1 - math.clamp((age - grow - 0.4) / 2.2, 0, 1)
		local color = cool:Lerp(glow, heat)
		for _, seg in ipairs(segments) do
			local amount = math.clamp((reach - seg.at) * 5, 0, 1)
			if amount > 0 then
				local b = seg.wa:Lerp(seg.wb, amount)
				local length = math.max(0.05, (b - seg.wa).Magnitude)
				-- gluehend etwas dicker, abgekuehlt flach und leicht durchscheinend (liegt im Boden)
				seg.part.Size = V3(seg.w * (0.75 + 0.25 * heat), 0.03 + 0.04 * heat, length)
				seg.part.CFrame = CFrame.lookAt((seg.wa + b) / 2, b)
				seg.part.Transparency = 0.25 * (1 - heat)
				seg.part.Color = color
				seg.part.Material = if heat > 0.15 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end)
end

-- Krater: aufgeworfene Gesteinsplatten am Rand, dunkle Mulde, gluehende Risse
function VFX.crater(ctx: any, position: Vector3, radius: number, glow: Color3, rockColor: Color3?)
	local holder = ctx.set or ctx.fx
	local rock = rockColor or Color3.fromRGB(150, 152, 166)
	local yaw = Angles(0, ctx.rng:NextNumber(0, TAU), 0)
	local rim, base, off = VFX.mesh("Crater", rock, Enum.Material.Slate, holder)
	if rim then
		rim.CastShadow = true
		lifetime(ctx, 0.22, function(t)
			local a = easeOut(t, 3)
			local r = radius * (0.55 + 0.45 * a)
			placeMesh(rim, base, off, CF(position + V3(0, -0.6 * (1 - a), 0)) * yaw, V3(r, r * 1.1, r))
		end)
	else
		local bowl = Instance.new("Part")
		prep(bowl, holder)
		bowl.Shape = Enum.PartType.Cylinder
		bowl.Material = Enum.Material.Slate
		bowl.Color = rock:Lerp(BLACK, 0.55)
		bowl.Size = V3(0.12, radius * 1.7, radius * 1.7)
		bowl.CFrame = CF(position + V3(0, 0.03, 0)) * Angles(0, 0, math.pi / 2)
		local slabs = {}
		local n = math.clamp(math.floor(radius * 1.6), 10, 20)
		for i = 1, n do
			local slab = Instance.new("Part")
			prep(slab, holder)
			slab.Material = Enum.Material.Slate
			slab.Color = rock:Lerp(BLACK, ctx.rng:NextNumber(0, 0.3))
			slab.CastShadow = true
			local a = i / n * TAU + ctx.rng:NextNumber(-0.1, 0.1)
			slab.Size = V3(radius * ctx.rng:NextNumber(0.28, 0.42), radius * ctx.rng:NextNumber(0.07, 0.12), radius * ctx.rng:NextNumber(0.22, 0.34))
			table.insert(slabs, {part = slab, a = a, tilt = ctx.rng:NextNumber(0.35, 0.8), r = radius * ctx.rng:NextNumber(0.85, 1.02)})
		end
		lifetime(ctx, 0.22, function(t)
			local a = easeOut(t, 3)
			for _, s in ipairs(slabs) do
				local p = position + V3(cos(s.a) * s.r, -0.5 * (1 - a) + 0.1, sin(s.a) * s.r)
				s.part.CFrame = CF(p) * Angles(0, -s.a, 0) * Angles(0, 0, -s.tilt * a)
			end
		end)
	end
	VFX.cracks(ctx, position, radius * 1.9, glow, 0.22)
end

-- Rollende Staubwelle: Staubwolken entlang eines wachsenden Rings ueber den Boden
function VFX.dustWave(ctx: any, center: Vector3, radius: number, life: number, color: Color3?)
	local nextAt = 0
	local rng = ctx.rng
	lifetime(ctx, life, function(t)
		local age = t * life
		if age < nextAt then
			return
		end
		nextAt = age + 0.07
		local r = radius * easeOut(t, 2.5)
		local count = math.clamp(math.floor(r * 0.35), 6, 16)
		for i = 1, count do
			local a = i / count * TAU + rng:NextNumber(-0.2, 0.2)
			local p = center + V3(cos(a) * r, 0.6, sin(a) * r)
			VFX.emit(ctx, p, {
				texture = "smoke", color = color or Color3.fromRGB(198, 202, 220), hot = Color3.fromRGB(232, 236, 250),
				count = 1, light = 0.05, influence = 0.85, size = seq(2.5, 5.5, 7.5), transparency = seq(0.35, 0.6, 1),
				speed = {2, 6}, spread = Vector2.new(30, 30), life = {1.0, 1.8}, drag = 2, accel = V3(cos(a) * 2, 0.8, sin(a) * 2),
				rotSpeed = NumberRange.new(-25, 25), up = V3(cos(a), 1.2, sin(a)),
			})
		end
	end)
end

-- Aura: flammenartige Lichtpartikel, die einem Darsteller folgen (getPos liefert die Mitte)
function VFX.aura(ctx: any, getPos: () -> Vector3, color: Color3, life: number, size: number?)
	local att = Instance.new("Attachment")
	att.Position = getPos()
	att.Parent = ctx.anchor
	local s = size or 1
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = VFX.texture("smoke")
	flames.Color = ColorSequence.new(WHITE, color)
	flames.LightEmission = 1
	flames.LightInfluence = 0
	flames.Size = seq(1.6 * s, 2.6 * s, 0.4 * s)
	flames.Transparency = seq(0.35, 0.55, 1)
	flames.Lifetime = NumberRange.new(0.35, 0.6)
	flames.Speed = NumberRange.new(4 * s, 9 * s)
	flames.SpreadAngle = Vector2.new(25, 25)
	flames.Shape = Enum.ParticleEmitterShape.Sphere
	flames.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	flames.Acceleration = V3(0, 10 * s, 0)
	flames.Rotation = NumberRange.new(0, 360)
	flames.RotSpeed = NumberRange.new(-90, 90)
	flames.Rate = 45 * (ctx.fxScale or 1)
	flames.Parent = att
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = VFX.texture("spark")
	motes.Color = ColorSequence.new(WHITE, color)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Size = seq(0.5 * s, 0.25 * s, 0)
	motes.Lifetime = NumberRange.new(0.4, 0.8)
	motes.Speed = NumberRange.new(6 * s, 12 * s)
	motes.SpreadAngle = Vector2.new(20, 20)
	motes.Rate = 30 * (ctx.fxScale or 1)
	motes.Parent = att
	local alive = true
	lifetime(ctx, life, function()
		att.WorldPosition = getPos()
	end, function()
		alive = false
		flames.Enabled = false
		motes.Enabled = false
		task.delay(1, function()
			att:Destroy()
		end)
	end)
	return function()
		if alive then
			flames.Enabled = false
			motes.Enabled = false
		end
	end
end

-- Kontur-Licht: definiert die Silhouette (wie ein Randlicht vom Planeten)
function VFX.rim(model: Instance, color: Color3, transparency: number?): Highlight
	local h = Instance.new("Highlight")
	h.Name = "RimLight"
	h.FillTransparency = 1
	h.OutlineColor = color
	h.OutlineTransparency = transparency or 0.3
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = model
	h.Parent = model
	return h
end

-- Felsbrocken aus dem Blender-Satz (fuer Truemmer); nil, wenn die Modelle fehlen
function VFX.boulder(ctx: any, size: number, color: Color3?): MeshPart?
	local index = ctx.rng:NextInteger(1, 6)
	local part, base = VFX.mesh("Boulder" .. index, color, Enum.Material.Slate, nil)
	if not part then
		return nil
	end
	local longest = math.max(base.X, base.Y, base.Z)
	part.Size = base * (size / longest)
	part.CastShadow = true
	return part
end

-- Bildschirm-Effekte -----------------------------------------------------------------------------
-- Hit-Stop: friert die Szene fuer einen Augenblick fast ein (Echtzeit), dann geht es weiter
function VFX.hitstop(ctx: any, duration: number?, scale: number?)
	local scene = ctx.scene
	local token = {}
	local frozen = scale or 0.04
	local previous = if ctx.hitstopToken then ctx.hitstopPrevious else scene.targetScale
	ctx.hitstopToken = token
	ctx.hitstopPrevious = previous
	scene.timeScale = frozen
	scene.targetScale = frozen
	task.delay(duration or 0.07, function()
		if ctx.hitstopToken ~= token then
			return
		end
		ctx.hitstopToken = nil
		-- nur zuruecksetzen, wenn in der Zwischenzeit niemand eine Zeitlupe gesetzt hat
		if scene.targetScale == frozen then
			scene.timeScale = previous
			scene.targetScale = previous
		end
	end)
end

-- Anime-Treffer-Frames: 3 Bilder schwarz-weiss/negativ, dann zurueck (wie in Kampfspielen)
function VFX.impactFrames(ctx: any, at: Vector2?, style: string?)
	local scene = ctx.scene
	local grade = scene.grade
	if not grade or ctx.impactFramesBusy then
		return
	end
	ctx.impactFramesBusy = true
	local saved = ctx.baseGrade or {TintColor = grade.TintColor, Saturation = grade.Saturation, Contrast = grade.Contrast, Brightness = grade.Brightness}
	local view = workspace.CurrentCamera.ViewportSize
	local center = at or Vector2.new(view.X / 2, view.Y / 2)
	local holder = Instance.new("Frame")
	holder.Name = "ImpactFrames"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 71
	holder.Parent = scene.gui
	local length = math.max(view.X, view.Y) * 1.2
	local spikes = {}
	for i = 1, 22 do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0, 0.5)
		f.Position = UDim2.fromOffset(center.X, center.Y)
		f.Rotation = i / 22 * 360 + math.random(-7, 7)
		f.Size = UDim2.fromOffset(length, math.random(6, 26))
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 1
		f.ZIndex = 71
		f.Parent = holder
		table.insert(spikes, f)
	end
	local frames = {
		-- 1: Negativ mit weissen Strahlen
		function()
			grade.TintColor = WHITE
			grade.Saturation = -1
			grade.Contrast = 3.5
			grade.Brightness = -0.35
			for _, f in ipairs(spikes) do
				f.BackgroundColor3 = WHITE
				f.BackgroundTransparency = 0.05
			end
		end,
		-- 2: Weiss mit schwarzen Strahlen (Silhouetten)
		function()
			grade.Saturation = -1
			grade.Contrast = 4
			grade.Brightness = 0.45
			for _, f in ipairs(spikes) do
				f.BackgroundColor3 = BLACK
				f.Size = UDim2.fromOffset(length, math.random(4, 18))
			end
		end,
		-- 3: Farbe kehrt kraeftig zurueck
		function()
			grade.TintColor = if style == "violet" then Color3.fromRGB(230, 200, 255) else Color3.fromRGB(255, 236, 200)
			grade.Saturation = 0.4
			grade.Contrast = 0.6
			grade.Brightness = 0.12
			holder.Visible = false
		end,
	}
	task.spawn(function()
		for _, step in ipairs(frames) do
			step()
			task.wait(1 / 30)
		end
		task.wait(1 / 30)
		holder:Destroy()
		for key, value in pairs(saved) do
			(grade :: any)[key] = value
		end
		ctx.impactFramesBusy = false
	end)
end

return VFX
