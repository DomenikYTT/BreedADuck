-- Buehne und Effekte des Intros: schwebende Kampfarena unter Blutmond und Gewitter, Glut und
-- Bodennebel, dazu ein Effekt-Baukasten (Energiekugeln, Strahlen, Schilde, Schockwellen, Blitze,
-- Magiekreise, Portal und Tunnel). Alles laeuft mit der Szenen-Uhr, also auch in Zeitlupe.
-- Texturen sind ausschliesslich eingebaute Roblox-Partikeltexturen (rbxasset://), keine Uploads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PartKit = require(Root.Build.PartKit)

local Stage = {}
Stage.__index = Stage

local CF = CFrame.new
local V3 = Vector3.new
local Angles = CFrame.Angles
local rad = math.rad
local sin, cos = math.sin, math.cos
local TAU = math.pi * 2
local ONE = Vector3.one

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local ARENA = CFrame.new(0, 300, 6000)
Stage.ARENA = ARENA

local TEX = {
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	spark = "rbxasset://textures/particles/fire_sparks_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	vortex = "rbxasset://textures/particles/forcefield_vortex_main.dds",
	core = "rbxasset://textures/particles/explosion01_core_main.dds",
	implode = "rbxasset://textures/particles/explosion01_implosion_main.dds",
	shock = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	blast = "rbxasset://textures/particles/explosion01_smoke_main.dds",
}
Stage.TEX = TEX

Stage.PURPLE = rgb(176, 70, 255)
Stage.VOID = rgb(120, 30, 200)
Stage.RED = rgb(255, 40, 60)
Stage.GOLD = rgb(255, 206, 84)
Stage.CYAN = rgb(90, 230, 255)
Stage.WHITE = Color3.new(1, 1, 1)

Stage.BATTLE_LIGHT = {
	lighting = {
		ClockTime = 0.3, Brightness = 1.8, Ambient = rgb(72, 54, 98), OutdoorAmbient = rgb(104, 80, 134),
		ExposureCompensation = 0.45, GeographicLatitude = 30,
	},
	atmosphere = {Density = 0.33, Offset = 0.12, Color = rgb(126, 48, 84), Decay = rgb(58, 14, 52), Glare = 0.5, Haze = 2.1},
	bloom = {Intensity = 1.1, Size = 30, Threshold = 1.1},
}

local function ns(points: {{number}}): NumberSequence
	local keys = {}
	for _, p in ipairs(points) do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(keys)
end
Stage.ns = ns

local function colorSeq(color: any): ColorSequence
	if typeof(color) == "ColorSequence" then
		return color
	end
	return ColorSequence.new(color)
end

function Stage.new(scene: any, quality: number?): any
	local self = setmetatable({}, Stage)
	self.scene = scene
	self.folder = scene.folder
	self.rng = Random.new()
	self.quality = quality or 1
	self.emitters = {}
	self.debrisList = {}
	self.holders = {}
	self.onThunder = nil
	-- Partikel folgen der Zeitlupe
	scene:every(function()
		local scale = math.clamp(scene.timeScale, 0.03, 1)
		for i = #self.emitters, 1, -1 do
			local e = self.emitters[i]
			if e.Parent then
				e.TimeScale = scale
			else
				table.remove(self.emitters, i)
			end
		end
		return true
	end, true)
	-- Truemmer mit Schwerkraft und Abprallen
	scene:every(function(dt: number)
		local list = self.debrisList
		for i = #list, 1, -1 do
			local d = list[i]
			d.age += dt
			if d.age >= d.life or not d.part.Parent then
				d.part:Destroy()
				table.remove(list, i)
			else
				d.v += V3(0, -d.gravity * dt, 0)
				local s = d.spin * dt
				local cf = (d.part.CFrame + d.v * dt) * Angles(s.X, s.Y, s.Z)
				if d.floor and cf.Y < d.floor and d.v.Y < 0 then
					d.v = V3(d.v.X * 0.55, -d.v.Y * 0.32, d.v.Z * 0.55)
					d.spin *= 0.5
					cf = cf + V3(0, d.floor - cf.Y, 0)
				end
				d.part.CFrame = cf
				local fade = d.age / d.life
				if fade > 0.7 then
					d.part.Transparency = (fade - 0.7) / 0.3
				end
			end
		end
		return true
	end)
	return self
end

-- Grundbausteine -------------------------------------------------------------------------------
function Stage:part(props: any, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	local target: any = part
	if props.Shape then
		target.Shape = props.Shape
	end
	for key, value in pairs(props) do
		if key ~= "Shape" then
			target[key] = value
		end
	end
	part.Parent = parent or self.folder
	return part
end

function Stage:emitter(parent: Instance, spec: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = spec.texture or TEX.sparkle
	e.Color = colorSeq(spec.color or Color3.new(1, 1, 1))
	e.LightEmission = spec.light or 1
	e.LightInfluence = spec.influence or 0
	e.Size = spec.size or NumberSequence.new(1)
	e.Transparency = spec.alpha or NumberSequence.new(0)
	e.Lifetime = spec.life or NumberRange.new(1)
	e.Speed = spec.speed or NumberRange.new(5)
	e.SpreadAngle = spec.spread or Vector2.new(180, 180)
	e.Rate = (spec.rate or 0) * self.quality
	e.Rotation = spec.rotation or NumberRange.new(0, 360)
	e.RotSpeed = spec.rotSpeed or NumberRange.new(-60, 60)
	e.Acceleration = spec.accel or Vector3.zero
	e.Drag = spec.drag or 0
	e.ZOffset = spec.zoffset or 0
	e.Brightness = spec.brightness or 1
	if spec.shape then
		e.Shape = spec.shape
	end
	if spec.inOut then
		e.ShapeInOut = spec.inOut
	end
	if spec.style then
		e.ShapeStyle = spec.style
	end
	if spec.direction then
		e.EmissionDirection = spec.direction
	end
	if spec.lock then
		e.LockedToPart = true
	end
	if spec.squash then
		e.Squash = spec.squash
	end
	if spec.orientation then
		e.Orientation = spec.orientation
	end
	e.Enabled = spec.enabled ~= false
	e.Parent = parent
	table.insert(self.emitters, e)
	return e
end

local STREAK = Enum.ParticleOrientation.VelocityParallel
local BURSTS = {
	spark = {texture = TEX.spark, speed = NumberRange.new(30, 75), life = NumberRange.new(0.25, 0.6), size = ns({{0, 0.7}, {1, 0}}), drag = 4, accel = V3(0, -30, 0), orientation = STREAK, squash = ns({{0, 2}, {1, 0.5}}), brightness = 3},
	star = {texture = TEX.sparkle, speed = NumberRange.new(15, 45), life = NumberRange.new(0.4, 0.9), size = ns({{0, 2.2}, {1, 0}}), drag = 2, brightness = 2},
	smoke = {texture = TEX.smoke, speed = NumberRange.new(6, 18), life = NumberRange.new(1, 2), size = ns({{0, 3}, {1, 12}}), alpha = ns({{0, 0.3}, {1, 1}}), drag = 2, light = 0, influence = 1, rotSpeed = NumberRange.new(-30, 30)},
	blast = {texture = TEX.blast, speed = NumberRange.new(12, 35), life = NumberRange.new(0.6, 1.2), size = ns({{0, 6}, {1, 18}}), alpha = ns({{0, 0.1}, {1, 1}}), drag = 3, light = 0.6},
	core = {texture = TEX.core, speed = NumberRange.new(0, 4), life = NumberRange.new(0.25, 0.45), size = ns({{0, 10}, {1, 26}}), alpha = ns({{0, 0}, {1, 1}}), brightness = 4},
	ring = {texture = TEX.shock, speed = NumberRange.new(0, 0), life = NumberRange.new(0.35, 0.5), size = ns({{0, 1}, {1, 30}}), alpha = ns({{0, 0.2}, {1, 1}}), brightness = 3},
	dust = {texture = TEX.smoke, speed = NumberRange.new(8, 16), life = NumberRange.new(0.8, 1.4), size = ns({{0, 2}, {1, 7}}), alpha = ns({{0, 0.4}, {1, 1}}), drag = 3, accel = V3(0, 2, 0), light = 0, influence = 1},
	motes = {texture = TEX.sparkle, speed = NumberRange.new(2, 8), life = NumberRange.new(0.8, 1.6), size = ns({{0, 0}, {0.2, 0.6}, {1, 0}}), drag = 1, accel = V3(0, 4, 0), brightness = 2},
}

-- Einmaliger Partikel-Ausstoss (ein Halter je Sorte)
function Stage:burst(position: Vector3, color: any, count: number, kind: string?)
	local name = kind or "spark"
	local holder = self.holders[name]
	if not holder then
		local part = self:part({Size = ONE, Transparency = 1})
		local spec = table.clone(BURSTS[name])
		spec.rate = 0
		spec.enabled = false
		holder = {part = part, emitter = self:emitter(part, spec)}
		self.holders[name] = holder
	end
	holder.part.CFrame = CFrame.new(position)
	holder.emitter.Color = colorSeq(color)
	holder.emitter:Emit(math.max(1, math.floor(count * self.quality + 0.5)))
end

-- Einzelner Effekt-Ausstoss mit eigener Form (wird danach entfernt)
function Stage:emitOnce(position: Vector3, spec: any, count: number, life: number)
	local part = self:part({Size = spec.box or ONE, Transparency = 1, CFrame = CFrame.new(position)})
	local s = table.clone(spec)
	s.rate = 0
	s.enabled = false
	local e = self:emitter(part, s)
	e:Emit(math.max(1, math.floor(count * self.quality + 0.5)))
	task.delay(life, function()
		part:Destroy()
	end)
	return part
end

-- Truemmer (Noppen-Bruchstuecke) mit Schwerkraft
function Stage:debris(origin: Vector3, count: number, opts: any?)
	local o = opts or {}
	local rng = self.rng
	local colors = o.colors or {rgb(46, 40, 58), rgb(58, 50, 70), rgb(36, 31, 45)}
	for _ = 1, math.max(1, math.floor(count * self.quality + 0.5)) do
		local s = rng:NextNumber(o.min or 0.8, o.max or 2.6)
		local part = self:part({
			Size = V3(s, s * rng:NextNumber(0.6, 1.1), s * rng:NextNumber(0.7, 1.3)),
			Color = colors[rng:NextInteger(1, #colors)], Material = if o.glow then Enum.Material.Neon else Enum.Material.Plastic,
		})
		PartKit.studs(part, if o.glow then "none" else "top")
		part.CFrame = CFrame.new(origin + V3(rng:NextNumber(-1, 1), rng:NextNumber(0, 1), rng:NextNumber(-1, 1)) * (o.spread or 2))
			* Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), 0)
		local angle = rng:NextNumber(0, TAU)
		local up = rng:NextNumber(o.upMin or 0.45, o.upMax or 1)
		local dir = V3(cos(angle) * (1 - up), up, sin(angle) * (1 - up)).Unit
		if o.direction then
			dir = (dir * 0.6 + o.direction.Unit).Unit
		end
		table.insert(self.debrisList, {
			part = part, v = dir * rng:NextNumber(o.speedMin or 25, o.speedMax or 60), age = 0,
			life = rng:NextNumber(o.lifeMin or 1.6, o.lifeMax or 2.6), gravity = o.gravity or 90,
			spin = V3(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8)), floor = o.floor,
		})
	end
end

function Stage:light(position: Vector3, color: Color3, range: number, brightness: number, duration: number)
	local holder = self:part({Size = V3(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(position)})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(range, 60)
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = holder
	self.scene:animate(duration, function(_, t)
		light.Brightness = brightness * (1 - t)
		if t >= 1 then
			holder:Destroy()
		end
	end, Enum.EasingStyle.Linear)
	return holder
end

-- Schockwelle als Ring (Normale = UpVector von center)
function Stage:shockwave(center: CFrame, color: Color3, radius: number, duration: number, opts: any?)
	local o = opts or {}
	local count = o.segments or 40
	local thick = o.thickness or 1.6
	local height = o.height or 1.2
	local segs = table.create(count)
	for i = 1, count do
		segs[i] = self:part({Material = Enum.Material.Neon, Color = color, Size = V3(1, height, thick)})
	end
	local disc = if o.disc == false then nil else self:part({Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = color, Size = V3(0.2, 1, 1)})
	local cfs = table.create(count)
	self.scene:animate(duration, function(a, t)
		local r = math.max(0.5, radius * a)
		local len = TAU * r / count * 1.1
		for i = 1, count do
			cfs[i] = center * Angles(0, i / count * TAU, 0) * CF(0, 0, -r)
			local seg = segs[i]
			seg.Size = V3(len, height * (1 - t * 0.6), thick * (1 - t * 0.5))
			seg.Transparency = t ^ 1.5
		end
		workspace:BulkMoveTo(segs, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if disc then
			disc.Size = V3(0.2, r * 2, r * 2)
			disc.CFrame = center * Angles(0, 0, rad(90))
			disc.Transparency = 0.15 + 0.85 * t
		end
		if t >= 1 then
			for _, seg in ipairs(segs) do
				seg:Destroy()
			end
			if disc then
				disc:Destroy()
			end
		end
	end, o.style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
end

-- Explosionskugel (Neon-Kern + Kraftfeld-Huelle + Licht)
function Stage:blast(position: Vector3, color: Color3, radius: number, duration: number)
	local core = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1):Lerp(color, 0.2), Size = ONE})
	local shell = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = color, Size = ONE})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(60, radius * 3)
	light.Brightness = 10
	light.Shadows = false
	light.Parent = core
	local cf = CFrame.new(position)
	self.scene:animate(duration, function(a, t)
		local r = math.max(0.1, radius * a)
		core.Size = ONE * (r * 1.4)
		shell.Size = ONE * (r * 2.1)
		core.CFrame = cf
		shell.CFrame = cf * Angles(t * 2, t * 3, 0)
		core.Transparency = math.min(1, t ^ 0.7 * 1.05)
		shell.Transparency = t
		light.Brightness = 10 * (1 - t)
		if t >= 1 then
			core:Destroy()
			shell:Destroy()
		end
	end, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
end

-- Grosse Explosion: Blitzlicht, Kugel, Ringe, Funken, Rauch, Truemmer
function Stage:explosion(position: Vector3, color: Color3, scale: number, opts: any?)
	local o = opts or {}
	self:blast(position, color, 7 * scale, 0.55 + 0.1 * scale)
	self:light(position, color, 20 * scale, 9, 0.6)
	self:burst(position, color, 22 * scale, "spark")
	self:burst(position, Color3.new(1, 1, 1):Lerp(color, 0.4), 4 + 2 * scale, "core")
	self:burst(position, color, 2, "ring")
	self:burst(position, rgb(40, 30, 50), 8 * scale, "smoke")
	if o.ground then
		self:shockwave(CFrame.new(o.ground), color, 14 * scale, 0.7, {thickness = 0.8 * scale, height = 0.6 * scale})
		self:debris(position, 6 * scale, {floor = o.ground.Y + 0.4, speedMin = 18 * scale, speedMax = 36 * scale})
	end
end

-- Energiekugel mit einstroemenden Partikeln
function Stage:orb(color: Color3, radius: number, opts: any?): any
	local o = opts or {}
	local core = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1):Lerp(color, o.coreTint or 0.3), Size = ONE})
	local shell = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = color, Size = ONE})
	local glow = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = color, Transparency = 0.78, Size = ONE})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 4
	light.Shadows = false
	light.Parent = core
	local suck = self:emitter(glow, {
		texture = TEX.sparkle, color = ColorSequence.new(Color3.new(1, 1, 1), color), rate = o.rate or 70,
		life = NumberRange.new(0.45, 0.45), speed = NumberRange.new(10), shape = Enum.ParticleEmitterShape.Sphere,
		inOut = Enum.ParticleEmitterShapeInOut.Inward, style = Enum.ParticleEmitterShapeStyle.Surface,
		size = ns({{0, 0.6}, {1, 0}}), brightness = 2, rotSpeed = NumberRange.new(-200, 200),
	})
	local orb: any = {core = core, shell = shell, glow = glow, light = light, emitter = suck, position = Vector3.zero, radius = radius, time = 0, alive = true, pulse = o.pulse or 1}
	local function apply()
		local r = math.max(0.02, orb.radius)
		local wob = 1 + (sin(orb.time * 23) * 0.05 + sin(orb.time * 37) * 0.03) * orb.pulse
		local cf = CFrame.new(orb.position)
		core.Size = ONE * (r * 1.1 * wob)
		shell.Size = ONE * (r * 2 * wob)
		glow.Size = ONE * (r * 3)
		core.CFrame = cf
		shell.CFrame = cf * Angles(orb.time * 2, orb.time * 3, 0)
		glow.CFrame = cf
		light.Range = math.clamp(r * 6, 4, 60)
		suck.Speed = NumberRange.new(r * 1.45 / 0.45)
		suck.Size = ns({{0, math.max(0.2, r * 0.32)}, {1, 0}})
	end
	orb.updater = self.scene:every(function(dt: number)
		if not orb.alive then
			return false
		end
		orb.time += dt
		apply()
		return true
	end)
	function orb:set(position: Vector3, r: number?)
		self.position = position
		if r then
			self.radius = r
		end
		apply()
	end
	function orb:destroy()
		self.alive = false
		core:Destroy()
		shell:Destroy()
		glow:Destroy()
	end
	apply()
	return orb
end

-- Energiestrahl (Zylinder entlang from -> to)
function Stage:beam(color: Color3, width: number): any
	local core = self:part({Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1):Lerp(color, 0.25), Size = ONE})
	local shell = self:part({Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = color, Size = ONE})
	local glow = self:part({Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.74, Size = ONE})
	local tip = self:part({Size = ONE, Transparency = 1})
	local sparks = self:emitter(tip, {
		texture = TEX.spark, color = ColorSequence.new(Color3.new(1, 1, 1), color), rate = 110,
		speed = NumberRange.new(25, 55), life = NumberRange.new(0.2, 0.4), size = ns({{0, 0.9}, {1, 0}}),
		drag = 4, orientation = STREAK, squash = ns({{0, 2}, {1, 0.5}}), brightness = 3,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 30
	light.Brightness = 6
	light.Shadows = false
	light.Parent = tip
	local beam: any = {from = Vector3.zero, to = Vector3.zero, width = width, power = 1, time = 0, alive = true, sparks = sparks}
	local function apply()
		local dir = beam.to - beam.from
		local len = dir.Magnitude
		local visible = len > 0.05 and beam.power > 0.01
		core.Transparency = if visible then 0 else 1
		shell.Transparency = if visible then 0 else 1
		glow.Transparency = if visible then 0.74 else 1
		if not visible then
			return
		end
		local cf = CFrame.lookAt(beam.from + dir / 2, beam.to) * Angles(0, rad(90), 0)
		local t = beam.time
		local w = beam.width * beam.power * (1 + sin(t * 41) * 0.08 + sin(t * 67) * 0.05)
		core.Size = V3(len, w * 0.45, w * 0.45)
		core.CFrame = cf
		shell.Size = V3(len, w, w)
		shell.CFrame = cf * Angles(t * 8, 0, 0)
		glow.Size = V3(len, w * 1.7, w * 1.7)
		glow.CFrame = cf
		tip.CFrame = CFrame.new(beam.to)
	end
	beam.updater = self.scene:every(function(dt: number)
		if not beam.alive then
			return false
		end
		beam.time += dt
		apply()
		return true
	end)
	function beam:set(from: Vector3, to: Vector3)
		self.from, self.to = from, to
		apply()
	end
	function beam:destroy()
		self.alive = false
		for _, item in ipairs({core, shell, glow, tip}) do
			item:Destroy()
		end
	end
	return beam
end

-- Schutzschild als Kraftfeld-Kugel
function Stage:shield(center: Vector3, radius: number, color: Color3): any
	local shell = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = color, Size = ONE * 0.2, CFrame = CFrame.new(center)})
	local glass = self:part({Shape = Enum.PartType.Ball, Material = Enum.Material.Glass, Color = color, Transparency = 0.92, Size = ONE * 0.2, CFrame = CFrame.new(center)})
	local shield: any = {alive = true, center = center, radius = radius}
	self.scene:animate(0.3, function(a)
		shell.Size = ONE * math.max(0.2, radius * 2 * a)
		glass.Size = ONE * math.max(0.2, radius * 1.98 * a)
	end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	function shield.hit(_, point: Vector3, hitColor: Color3?)
		local normal = (point - center).Unit
		local surface = center + normal * radius
		local ripple = self:part({Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = hitColor or Color3.new(1, 1, 1), Size = V3(0.3, 2, 2)})
		local cf = CFrame.lookAt(surface, surface + normal) * Angles(0, rad(90), 0)
		self.scene:animate(0.4, function(a, t)
			ripple.Size = V3(0.3, 2 + radius * 1.1 * a, 2 + radius * 1.1 * a)
			ripple.CFrame = cf
			ripple.Transparency = 0.1 + 0.9 * t
			if t >= 1 then
				ripple:Destroy()
			end
		end, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		shell.Color = Color3.new(1, 1, 1)
		task.delay(0.08, function()
			shell.Color = color
		end)
		self:burst(surface, hitColor or color, 26, "spark")
	end
	function shield.destroy(_, fade: number?)
		shield.alive = false
		self.scene:animate(fade or 0.3, function(a, t)
			shell.Size = ONE * math.max(0.2, radius * 2 * (1 + 0.15 * a))
			shell.Transparency = t
			glass.Transparency = 0.92 + 0.08 * t
			if t >= 1 then
				shell:Destroy()
				glass:Destroy()
			end
		end)
	end
	return shield
end

-- Zickzack-Blitz, flackert mehrmals neu
function Stage:lightning(from: Vector3, to: Vector3, color: Color3, thickness: number, duration: number, opts: any?)
	local o = opts or {}
	local count = o.segments or 10
	local rng = self.rng
	local parts = table.create(count)
	for i = 1, count do
		parts[i] = self:part({Material = Enum.Material.Neon, Color = color})
	end
	local function regen()
		local dir = to - from
		local len = dir.Magnitude
		local frame = CFrame.lookAt(from, to)
		local last = from
		for i = 1, count do
			local f = i / count
			local nextPoint = to
			if i < count then
				local jitter = len * 0.085 * (1 - math.abs(f - 0.5) * 1.1)
				nextPoint = from + dir * f + frame.RightVector * rng:NextNumber(-jitter, jitter) + frame.UpVector * rng:NextNumber(-jitter, jitter)
			end
			local d = (nextPoint - last).Magnitude
			parts[i].Size = V3(thickness, thickness, d + thickness * 0.6)
			parts[i].CFrame = CFrame.lookAt((last + nextPoint) / 2, nextPoint)
			last = nextPoint
		end
	end
	regen()
	local elapsed, nextRegen = 0, 0.05
	self.scene:every(function(dt: number)
		elapsed += dt
		if elapsed >= duration then
			for _, p in ipairs(parts) do
				p:Destroy()
			end
			return false
		end
		if elapsed >= nextRegen then
			nextRegen += 0.05
			regen()
		end
		local fade = (elapsed / duration) ^ 2
		for _, p in ipairs(parts) do
			p.Transparency = fade
		end
		return true
	end)
end

-- Blitz am Horizont und kurzes Aufhellen des Bildes
function Stage:skyBolt(center: Vector3?, color: Color3?)
	local rng = self.rng
	local c = center or ARENA.Position
	local angle = rng:NextNumber(0, TAU)
	local distance = rng:NextNumber(170, 380)
	local top = c + V3(cos(angle) * distance, rng:NextNumber(150, 250), sin(angle) * distance)
	local bottom = top + V3(rng:NextNumber(-40, 40), -rng:NextNumber(150, 230), rng:NextNumber(-40, 40))
	self:lightning(top, bottom, color or rgb(226, 180, 255), rng:NextNumber(1.4, 2.8), 0.35, {segments = 14})
	local grade = self.scene.grade
	grade.Brightness = 0.22
	TweenService:Create(grade, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {Brightness = 0}):Play()
	if self.onThunder then
		self.onThunder(distance)
	end
end

-- Sichelfoermige Druckwelle, die nach vorn fliegt
function Stage:slash(origin: CFrame, color: Color3, radius: number, travel: number, duration: number)
	local count = 16
	local parts = table.create(count)
	for i = 1, count do
		parts[i] = self:part({Material = Enum.Material.Neon, Color = color})
	end
	local cfs = table.create(count)
	self.scene:animate(duration, function(a, t)
		local center = origin * CF(0, 0, -travel * a)
		local r = radius * (0.7 + 0.5 * a)
		for i = 1, count do
			local f = (i - 0.5) / count
			local theta = rad(-75 + 150 * f)
			local taper = cos(theta * 1.1)
			local point = center * CF(r * sin(theta), 0, -r * cos(theta) + r)
			cfs[i] = point * Angles(0, -theta, 0)
			parts[i].Size = V3(TAU * r / count * 1.15, 0.5 + 2.6 * taper * (1 - t * 0.5), 0.7 * taper + 0.2)
			parts[i].Transparency = t ^ 1.4
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if t >= 1 then
			for _, p in ipairs(parts) do
				p:Destroy()
			end
		end
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-- Leuchtende Scheiben mit Runen (SurfaceGui) ----------------------------------------------------
local function uiRing(parent: Instance, scale: number, thickness: number, color: Color3, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale, scale)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.Transparency = transparency or 0
	stroke.Parent = frame
	frame.Parent = parent
	return frame
end

local function uiBar(parent: Instance, x: number, y: number, w: UDim, h: UDim, rotation: number, color: Color3, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.new(w, h)
	frame.Rotation = rotation
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function drawDesign(root: Frame, design: string, color: Color3, rng: Random)
	local white = Color3.new(1, 1, 1):Lerp(color, 0.35)
	if design == "outer" then
		uiRing(root, 0.985, 5, white)
		uiRing(root, 0.9, 2, color, 0.1)
		for i = 0, 59 do
			local a = i / 60 * TAU
			local long = i % 5 == 0
			local r = if long then 0.455 else 0.465
			uiBar(root, 0.5 + cos(a) * r, 0.5 + sin(a) * r, UDim.new(if long then 0.05 else 0.025, 0), UDim.new(0, if long then 3 else 2), math.deg(a), color)
		end
		for i = 0, 7 do
			local a = i / 8 * TAU + 0.2
			local d = uiBar(root, 0.5 + cos(a) * 0.47, 0.5 + sin(a) * 0.47, UDim.new(0.028, 0), UDim.new(0.028, 0), 45, white)
			d.SizeConstraint = Enum.SizeConstraint.RelativeXX
		end
	elseif design == "runes" then
		uiRing(root, 0.97, 2, color, 0.1)
		uiRing(root, 0.74, 2, color, 0.1)
		local count = 22
		for i = 0, count - 1 do
			local a = i / count * TAU
			local holder = Instance.new("Frame")
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = UDim2.fromScale(0.5 + cos(a) * 0.43, 0.5 + sin(a) * 0.43)
			holder.Size = UDim2.fromScale(0.07, 0.07)
			holder.Rotation = math.deg(a) + 90
			holder.BackgroundTransparency = 1
			holder.Parent = root
			uiBar(holder, 0.5, 0.5, UDim.new(0, 3), UDim.new(1, 0), 0, white)
			for _ = 1, rng:NextInteger(1, 3) do
				local y = rng:NextNumber(0.15, 0.85)
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				uiBar(holder, 0.5 + side * 0.18, y, UDim.new(0.45, 0), UDim.new(0, 3), side * 45 * (if rng:NextNumber() < 0.5 then 1 else -1), white)
			end
		end
	elseif design == "hex" then
		uiRing(root, 0.98, 3, white)
		uiRing(root, 0.36, 4, color)
		uiRing(root, 0.12, 6, white)
		for tri = 0, 1 do
			for k = 0, 2 do
				local a1 = rad(-90 + tri * 180 + k * 120)
				local a2 = rad(-90 + tri * 180 + (k + 1) * 120)
				local x1, y1 = 0.5 + cos(a1) * 0.48, 0.5 + sin(a1) * 0.48
				local x2, y2 = 0.5 + cos(a2) * 0.48, 0.5 + sin(a2) * 0.48
				local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
				uiBar(root, (x1 + x2) / 2, (y1 + y2) / 2, UDim.new(len, 0), UDim.new(0, 3), math.deg(math.atan2(y2 - y1, x2 - x1)), color)
			end
		end
	elseif design == "ring" then
		uiRing(root, 0.96, 7, white)
		uiRing(root, 0.86, 3, color, 0.2)
	elseif design == "ticks" then
		uiRing(root, 0.99, 2, color, 0.2)
		for i = 0, 89 do
			local a = i / 90 * TAU
			uiBar(root, 0.5 + cos(a) * 0.478, 0.5 + sin(a) * 0.478, UDim.new(if i % 3 == 0 then 0.035 else 0.018, 0), UDim.new(0, 2), math.deg(a), color, 0.1)
		end
	end
end

-- Flache Leuchtscheibe; faces: "top" (Boden) oder "both" (senkrecht, von beiden Seiten sichtbar)
function Stage:glyphDisc(cf: CFrame, diameter: number, color: Color3, design: string, faces: string?, brightness: number?): any
	local thickness = 0.05
	local isTop = faces == nil or faces == "top"
	local part = self:part({Size = if isTop then V3(diameter, thickness, diameter) else V3(diameter, diameter, thickness), Transparency = 1, CFrame = cf})
	local scales = {}
	for _, face in ipairs(if isTop then {Enum.NormalId.Top} else {Enum.NormalId.Front, Enum.NormalId.Back}) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = math.clamp(900 / diameter, 2, 60)
		gui.LightInfluence = 0
		gui.Brightness = brightness or 4
		gui.AlwaysOnTop = false
		gui.ClipsDescendants = false
		gui.Parent = part
		local root = Instance.new("Frame")
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.Parent = gui
		local scale = Instance.new("UIScale")
		scale.Scale = 0
		scale.Parent = root
		table.insert(scales, scale)
		drawDesign(root, design, color, self.rng)
	end
	local disc: any = {part = part, scales = scales, diameter = diameter}
	function disc.setScale(_, value: number)
		for _, scale in ipairs(scales) do
			scale.Scale = value
		end
	end
	return disc
end

-- Magiekreis am Boden mit drei gegenlaeufigen Scheiben
function Stage:magicCircle(cf: CFrame, radius: number, color: Color3): any
	local d = radius * 2
	local layers = {
		{disc = self:glyphDisc(cf, d, color, "outer", "top", 5), speed = 0.35, lift = 0.05},
		{disc = self:glyphDisc(cf, d * 0.76, color, "runes", "top", 5), speed = -0.6, lift = 0.1},
		{disc = self:glyphDisc(cf, d * 0.5, color, "hex", "top", 6), speed = 0.9, lift = 0.15},
	}
	local circle: any = {alive = true, angle = 0, open = 0, spin = 1}
	self.scene:animate(0.9, function(a)
		circle.open = a
	end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	circle.updater = self.scene:every(function(dt: number)
		if not circle.alive then
			return false
		end
		circle.angle += dt * circle.spin
		for _, layer in ipairs(layers) do
			layer.disc.part.CFrame = cf * CF(0, layer.lift, 0) * Angles(0, circle.angle * layer.speed, 0)
			layer.disc:setScale(circle.open)
		end
		return true
	end)
	function circle.destroy(_, fade: number?)
		self.scene:animate(fade or 0.4, function(a, t)
			circle.open = 1 - a
			if t >= 1 then
				circle.alive = false
				for _, layer in ipairs(layers) do
					layer.disc.part:Destroy()
				end
			end
		end, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
	return circle
end

-- Portal: Wirbelscheiben, drei Runenringe, umkreisende Kristalle, einstroemende Lichtpartikel
function Stage:portal(cf: CFrame, radius: number, palette: {Color3}): any
	local d = radius * 2
	local portal: any = {cf = cf, radius = radius, open = 0, spin = 1, pull = 0, time = 0, alive = true}
	local discs = {}
	for i, spec in ipairs({
		{1.0, palette[1], Enum.Material.ForceField, 0},
		{0.84, palette[2], Enum.Material.ForceField, 0},
		{0.64, palette[3], Enum.Material.ForceField, 0},
		{0.3, Color3.new(1, 1, 1), Enum.Material.Neon, 0.35},
		{1.12, palette[1], Enum.Material.Neon, 0.86},
	}) do
		discs[i] = {
			part = self:part({Shape = Enum.PartType.Cylinder, Material = spec[3], Color = spec[2], Transparency = spec[4], Size = ONE}),
			scale = spec[1], speed = (if i % 2 == 0 then -1 else 1) * (1.4 + i * 0.5), depth = 0.15 + i * 0.05,
		}
	end
	local rings = {
		{disc = self:glyphDisc(cf, d * 1.28, palette[1], "outer", "both", 5), speed = 0.32, tilt = 0, wobble = 0},
		{disc = self:glyphDisc(cf, d * 1.06, palette[2], "runes", "both", 5), speed = -0.55, tilt = rad(18), wobble = 0.8},
		{disc = self:glyphDisc(cf, d * 1.5, palette[3], "ticks", "both", 4), speed = 0.16, tilt = rad(-12), wobble = -0.5},
	}
	local crystals = {}
	for i = 1, 8 do
		local s = radius * 0.09
		crystals[i] = self:part({Material = if i % 2 == 0 then Enum.Material.Glass else Enum.Material.Neon, Color = palette[(i % 3) + 1], Size = V3(s, s * 2.6, s), Transparency = if i % 2 == 0 then 0.25 else 0})
	end
	local emitPart = self:part({Size = V3(d * 1.15, d * 1.15, 1), Transparency = 1})
	local inward = self:emitter(emitPart, {
		texture = TEX.sparkle, color = ColorSequence.new(palette[3], palette[1]), rate = 110,
		life = NumberRange.new(0.85, 0.85), speed = NumberRange.new(radius * 1.15 / 0.85),
		shape = Enum.ParticleEmitterShape.Sphere, inOut = Enum.ParticleEmitterShapeInOut.Inward, style = Enum.ParticleEmitterShapeStyle.Surface,
		size = ns({{0, 0.3}, {0.4, math.max(0.6, radius * 0.07)}, {1, 0}}), brightness = 2.5, rotSpeed = NumberRange.new(-180, 180),
	})
	local motes = self:emitter(emitPart, {
		texture = TEX.glow, color = palette[2], rate = 16, life = NumberRange.new(0.8, 1.4), speed = NumberRange.new(2, 6),
		shape = Enum.ParticleEmitterShape.Sphere, style = Enum.ParticleEmitterShapeStyle.Surface,
		size = ns({{0, 0}, {0.3, radius * 0.18}, {1, 0}}), alpha = ns({{0, 0.4}, {1, 1}}), brightness = 2,
	})
	local light = Instance.new("PointLight")
	light.Color = palette[2]
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = emitPart
	portal.inward, portal.motes = inward, motes

	local discParts = table.create(#discs)
	local discCFs = table.create(#discs)
	for i, disc in ipairs(discs) do
		discParts[i] = disc.part
	end
	local function apply()
		local o = portal.open
		local t = portal.time
		local base = portal.cf
		local axis = base * Angles(0, rad(90), 0)
		for i, disc in ipairs(discs) do
			local size = math.max(0.05, d * disc.scale * o)
			disc.part.Size = V3(disc.depth, size, size)
			discCFs[i] = axis * CF(-i * 0.04, 0, 0) * Angles(t * disc.speed * portal.spin, 0, 0)
		end
		workspace:BulkMoveTo(discParts, discCFs, Enum.BulkMoveMode.FireCFrameChanged)
		for _, ring in ipairs(rings) do
			local precess = t * ring.wobble
			ring.disc.part.CFrame = base * Angles(0, 0, precess) * Angles(ring.tilt, 0, 0) * Angles(0, 0, t * ring.speed * portal.spin - precess)
			ring.disc.part.Size = V3(ring.disc.diameter * o, ring.disc.diameter * o, 0.05)
			ring.disc:setScale(math.min(1, o * 1.1))
		end
		for i, crystal in ipairs(crystals) do
			local a = i / #crystals * TAU + t * 0.6 * portal.spin
			local r = radius * (1.2 + 0.06 * sin(t * 3 + i)) * o
			crystal.CFrame = base * Angles(0, 0, a) * CF(0, r, 0) * Angles(0, t * 2 + i, 0)
			crystal.Transparency = if o < 0.05 then 1 elseif i % 2 == 0 then 0.25 else 0
		end
		emitPart.CFrame = base
		emitPart.Size = V3(d * 1.15 * math.max(o, 0.05), d * 1.15 * math.max(o, 0.05), 1)
		inward.Rate = (110 + 260 * portal.pull) * o * self.quality
		motes.Rate = 16 * o * self.quality
		light.Brightness = (5 + 6 * portal.pull) * o
	end
	portal.updater = self.scene:every(function(dt: number)
		if not portal.alive then
			return false
		end
		portal.time += dt * (1 + portal.pull * 2.5)
		apply()
		return true
	end)
	function portal.openUp(_, duration: number)
		self.scene:animate(duration, function(a)
			portal.open = a
		end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	function portal.close(_, duration: number)
		local from = portal.open
		self.scene:animate(duration, function(a, t)
			portal.open = from * (1 - a)
			if t >= 1 then
				portal:destroy()
			end
		end, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
	function portal.destroy(_)
		if not portal.alive then
			return
		end
		portal.alive = false
		for _, disc in ipairs(discs) do
			disc.part:Destroy()
		end
		for _, ring in ipairs(rings) do
			ring.disc.part:Destroy()
		end
		for _, crystal in ipairs(crystals) do
			crystal:Destroy()
		end
		emitPart:Destroy()
	end
	apply()
	return portal
end

-- Lichttunnel: Ringe entlang start.LookVector, Farbe wandert durch die Palette
function Stage:tunnel(start: CFrame, length: number, radius: number, palette: {Color3}): any
	local tunnel: any = {alive = true, time = 0, rings = {}, streaks = {}}
	local spacing = 16
	local count = math.floor(length / spacing)
	local function paletteAt(f: number): Color3
		local n = #palette
		local x = math.clamp(f, 0, 1) * (n - 1)
		local i = math.min(n - 1, math.floor(x) + 1)
		return palette[i]:Lerp(palette[i + 1], x - (i - 1))
	end
	tunnel.colorAt = paletteAt
	for i = 1, count do
		local f = i / count
		local disc = self:glyphDisc(start * CF(0, 0, -i * spacing), radius * 2, paletteAt(f), if i % 3 == 0 then "runes" else "ring", "both", 5)
		disc:setScale(1)
		table.insert(tunnel.rings, {disc = disc, base = start * CF(0, 0, -i * spacing), speed = (if i % 2 == 0 then 1 else -1) * (0.4 + (i % 5) * 0.15)})
	end
	for i = 1, 40 do
		local a = i / 40 * TAU
		local z = self.rng:NextNumber(0, length)
		local part = self:part({Material = Enum.Material.Neon, Color = paletteAt(z / length), Size = V3(0.3, 0.3, self.rng:NextNumber(40, 90)), Transparency = if i % 3 == 0 then 0.4 else 0})
		table.insert(tunnel.streaks, {part = part, angle = a, z = z, r = radius * self.rng:NextNumber(0.9, 1.15)})
	end
	tunnel.updater = self.scene:every(function(dt: number)
		if not tunnel.alive then
			return false
		end
		tunnel.time += dt
		for _, ring in ipairs(tunnel.rings) do
			ring.disc.part.CFrame = ring.base * Angles(0, 0, tunnel.time * ring.speed)
		end
		for _, streak in ipairs(tunnel.streaks) do
			local a = streak.angle + tunnel.time * 0.5
			streak.part.CFrame = start * CF(cos(a) * streak.r, sin(a) * streak.r, -streak.z)
		end
		return true
	end)
	function tunnel.destroy(_)
		tunnel.alive = false
		for _, ring in ipairs(tunnel.rings) do
			ring.disc.part:Destroy()
		end
		for _, streak in ipairs(tunnel.streaks) do
			streak.part:Destroy()
		end
	end
	return tunnel
end

-- Schallringe (Quak-Attacke)
function Stage:sonic(origin: CFrame, color: Color3, count: number, distance: number, duration: number)
	for i = 1, count do
		local disc = self:glyphDisc(origin, 2, color, "ring", "both", 5)
		local delay = (i - 1) * 0.07
		self.scene:animate(duration + delay, function(_, t)
			local local_t = math.clamp((t * (duration + delay) - delay) / duration, 0, 1)
			local e = 1 - (1 - local_t) ^ 2
			local size = 2 + 12 * e
			disc.part.Size = V3(size, size, 0.05)
			disc.part.CFrame = origin * CF(0, 0, -distance * e)
			disc:setScale(if local_t <= 0 then 0 else 1 - local_t ^ 3)
			if t >= 1 then
				disc.part:Destroy()
			end
		end, Enum.EasingStyle.Linear)
	end
end

-- Kreisende Sterne ueber dem Kopf
function Stage:dizzy(getCenter: () -> Vector3, radius: number, color: Color3?): any
	local stars = {}
	for i = 1, 4 do
		stars[i] = self:part({Material = Enum.Material.Neon, Color = color or Stage.GOLD, Size = ONE * math.max(0.25, radius * 0.32)})
	end
	local handle: any = {alive = true, time = 0}
	self.scene:every(function(dt: number)
		if not handle.alive then
			for _, star in ipairs(stars) do
				star:Destroy()
			end
			return false
		end
		handle.time += dt
		local c = getCenter()
		for i, star in ipairs(stars) do
			local a = handle.time * 4 + i / #stars * TAU
			star.CFrame = CFrame.new(c + V3(cos(a) * radius, sin(handle.time * 6 + i) * radius * 0.15, sin(a) * radius)) * Angles(handle.time * 3, rad(45), rad(45))
		end
		return true
	end)
	function handle.destroy(_)
		handle.alive = false
	end
	return handle
end

-- Sprechblase mit Zeichen (z. B. "?") ueber einem Teil
function Stage:bubble(adornee: BasePart, offset: Vector3, text: string, color: Color3?, size: number?): any
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size or 3, size or 3)
	gui.StudsOffset = offset
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = adornee
	gui.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = rgb(30, 26, 40)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = label
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	local handle: any = {alive = true, time = 0}
	self.scene:every(function(dt: number)
		if not handle.alive then
			return false
		end
		handle.time += dt
		gui.StudsOffset = offset + V3(0, sin(handle.time * 3) * 0.2, 0)
		label.Rotation = sin(handle.time * 2.2) * 8
		return true
	end)
	function handle.destroy(_)
		handle.alive = false
		local tween = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Scale = 0})
		tween.Completed:Once(function()
			gui:Destroy()
		end)
		tween:Play()
	end
	return handle
end

-- Arena -------------------------------------------------------------------------------------------
function Stage:clouds(on: boolean)
	local terrain = workspace.Terrain
	if on then
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			self.savedClouds = {inst = clouds, Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color, Enabled = clouds.Enabled}
		else
			clouds = Instance.new("Clouds")
			clouds.Parent = terrain
			self.createdClouds = clouds
		end
		clouds.Enabled = true
		clouds.Cover = 0.74
		clouds.Density = 0.62
		clouds.Color = rgb(96, 42, 74)
	else
		if self.createdClouds then
			self.createdClouds:Destroy()
			self.createdClouds = nil
		end
		local saved = self.savedClouds
		if saved and saved.inst.Parent then
			saved.inst.Cover = saved.Cover
			saved.inst.Density = saved.Density
			saved.inst.Color = saved.Color
			saved.inst.Enabled = saved.Enabled
		end
		self.savedClouds = nil
	end
end

function Stage:buildArena(boss: Vector3): any
	local O = ARENA
	local rng = self.rng
	local arena: any = {alive = true, cracks = {}, floaters = {}, crackColor = rgb(196, 64, 255), crackBoost = 0}
	local model = Instance.new("Model")
	model.Name = "Arena"
	arena.model = model
	local STONE = {rgb(46, 40, 58), rgb(54, 46, 66), rgb(40, 35, 50), rgb(60, 51, 72), rgb(36, 31, 45)}
	local function stone(): Color3
		return STONE[rng:NextInteger(1, #STONE)]
	end
	local function brick(size: Vector3, cf: CFrame, color: Color3?, studs: string?, material: Enum.Material?): Part
		local p = self:part({Size = size, CFrame = cf, Color = color or stone(), Material = material or Enum.Material.Plastic}, model)
		PartKit.studs(p, studs or "top")
		return p
	end
	arena.brick = brick

	-- Boden: Noppen-Fliesen auf einer schwebenden Insel
	local TILE, R = 12, 118
	for gx = -R, R, TILE do
		for gz = -R, R, TILE do
			local d = math.sqrt(gx * gx + gz * gz)
			if d <= R + rng:NextNumber(-12, 2) then
				local outer = d > R - 24
				local drop = if outer then rng:NextNumber(-2.2, 0) else rng:NextNumber(-0.16, 0.16)
				local tilt = if outer then Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06)) else CFrame.identity
				brick(V3(TILE - 0.2, 4, TILE - 0.2), O * CF(gx, -2 + drop, gz) * tilt)
			end
		end
	end
	-- Felsiger Unterbau
	for layer = 1, 4 do
		local r = R * (0.95 - layer * 0.2)
		local n = math.max(6, math.floor(r / 10))
		for i = 1, n do
			local a = i / n * TAU + rng:NextNumber(-0.1, 0.1)
			local s = rng:NextNumber(24, 36)
			brick(V3(s, 18, s), O * CF(cos(a) * r * 0.8, -6 - layer * 15, sin(a) * r * 0.8) * Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, TAU), rng:NextNumber(-0.2, 0.2)), rgb(30, 26, 38), "none", Enum.Material.Slate)
		end
	end

	-- Leuchtende Risse, die vom Thron des Bosses ausgehen
	local bx, bz = boss.X, boss.Z
	for i = 1, 12 do
		local a = i / 12 * TAU + rng:NextNumber(-0.18, 0.18)
		local r = rng:NextNumber(16, 22)
		local last = V3(bx + cos(a) * r, 0, bz + sin(a) * r)
		for k = 1, rng:NextInteger(6, 10) do
			a += rng:NextNumber(-0.16, 0.16)
			r += rng:NextNumber(5, 10)
			local nextPoint = V3(bx + cos(a) * r, 0, bz + sin(a) * r)
			if nextPoint.Magnitude > R - 8 then
				break
			end
			local len = (nextPoint - last).Magnitude
			local width = math.max(0.25, 0.9 - k * 0.08)
			local seg = self:part({Size = V3(width, 0.14, len + width), Material = Enum.Material.Neon, Color = arena.crackColor}, model)
			seg.CFrame = O * CFrame.lookAt((last + nextPoint) / 2 + V3(0, 0.22, 0), nextPoint + V3(0, 0.22, 0))
			table.insert(arena.cracks, seg)
			last = nextPoint
		end
	end

	-- Ruinen-Saeulen, manche mit Feuerschalen
	for i = 1, 12 do
		local a = i / 12 * TAU + 0.13
		local r = 104
		local base = O * CF(cos(a) * r, 0, sin(a) * r) * Angles(0, -a, 0)
		local broken = i % 3 == 0
		local h = if broken then rng:NextInteger(2, 3) else rng:NextInteger(5, 7)
		for k = 1, h do
			local shrink = k * 0.15
			brick(V3(7 - shrink, 6, 7 - shrink), base * CF(rng:NextNumber(-0.3, 0.3), 3 + (k - 1) * 6, rng:NextNumber(-0.3, 0.3)) * Angles(0, rng:NextNumber(-0.15, 0.15), 0))
		end
		if broken then
			for _ = 1, 2 do
				brick(V3(6.5, 6, 6.5), base * CF(rng:NextNumber(5, 10), 3, rng:NextNumber(-6, 6)) * Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, TAU), rng:NextNumber(0.2, 0.9)))
			end
		else
			local top = base * CF(0, h * 6, 0)
			brick(V3(9, 1.2, 9), top * CF(0, 0.6, 0), rgb(30, 26, 38), "none", Enum.Material.Metal)
			local coal = self:part({Size = V3(6, 0.6, 6), CFrame = top * CF(0, 1.4, 0), Color = rgb(255, 90, 210), Material = Enum.Material.Neon}, model)
			self:emitter(coal, {
				texture = TEX.fire, color = ColorSequence.new(rgb(220, 120, 255), rgb(255, 40, 120)), rate = 26,
				life = NumberRange.new(0.7, 1.1), speed = NumberRange.new(5, 9), spread = Vector2.new(12, 12),
				size = ns({{0, 3.5}, {1, 0.6}}), alpha = ns({{0, 0.2}, {1, 1}}), accel = V3(0, 6, 0), brightness = 2,
				direction = Enum.NormalId.Top, rotSpeed = NumberRange.new(-90, 90),
			})
			local light = Instance.new("PointLight")
			light.Color = rgb(200, 80, 255)
			light.Range = 34
			light.Brightness = 2.2
			light.Shadows = false
			light.Parent = coal
		end
	end

	-- Thron hinter dem Boss
	local T = O * CFrame.lookAt(V3(bx, 0, bz - 52), V3(bx, 0, bz + 100))
	local dark, velvet, metal = rgb(32, 28, 42), rgb(128, 20, 42), rgb(48, 42, 62)
	brick(V3(46, 6, 30), T * CF(0, 3, 0), dark)
	brick(V3(38, 3, 22), T * CF(0, 7.5, -2), velvet, "top", Enum.Material.Fabric)
	brick(V3(38, 48, 6), T * CF(0, 30, 10), dark, "none")
	brick(V3(30, 36, 1), T * CF(0, 30, 6.6), velvet, "none", Enum.Material.Fabric)
	for side = -1, 1, 2 do
		brick(V3(6, 10, 22), T * CF(side * 19, 11, -1), dark)
		brick(V3(7, 3, 7), T * CF(side * 19, 17, -10), metal, "none", Enum.Material.Metal)
	end
	for k = -2, 2 do
		local tall = 12 - math.abs(k) * 2.5
		brick(V3(3.6, tall, 3.6), T * CF(k * 7.5, 54 + tall / 2 - math.abs(k) * 2, 10) * Angles(0, rad(45), 0), metal, "none", Enum.Material.Metal)
		self:part({Shape = Enum.PartType.Ball, Size = ONE * 1.6, CFrame = T * CF(k * 7.5, 54 + tall - math.abs(k) * 2 + 0.6, 10), Color = Stage.PURPLE, Material = Enum.Material.Neon}, model)
	end
	self:part({Shape = Enum.PartType.Ball, Size = ONE * 5, CFrame = T * CF(0, 44, 6), Color = Stage.PURPLE, Material = Enum.Material.Neon}, model)

	-- Ferne Felsnadeln mit gluehenden Spitzen
	for _ = 1, 14 do
		local a = rng:NextNumber(0, TAU)
		local r = rng:NextNumber(240, 430)
		local h = rng:NextNumber(110, 240)
		local w = rng:NextNumber(18, 34)
		local base = O * CF(cos(a) * r, -130, sin(a) * r)
		for k = 0, 3 do
			local f = 1 - k * 0.22
			brick(V3(w * f, h / 4, w * f), base * CF(0, h / 8 + k * h / 4, 0) * Angles(0, k * 0.4, 0), rgb(50, 42, 64), "none", Enum.Material.Slate)
		end
		self:part({Size = V3(w * 0.08, h * 0.05, w * 0.08), CFrame = base * CF(0, h + h * 0.02, 0), Color = rgb(200, 40, 80), Material = Enum.Material.Neon}, model)
	end

	-- Schwebende Felsbrocken
	for i = 1, 10 do
		local s = rng:NextNumber(6, 15)
		local rock = brick(V3(s, s * 0.7, s * 0.9), CFrame.identity, rgb(42, 36, 52))
		table.insert(arena.floaters, {
			part = rock, r = rng:NextNumber(135, 190), a = i / 10 * TAU + rng:NextNumber(-0.2, 0.2), y = rng:NextNumber(14, 70),
			speed = rng:NextNumber(0.012, 0.03), bob = rng:NextNumber(0, TAU), tilt = Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, TAU), rng:NextNumber(-0.4, 0.4)),
		})
	end

	-- Blutmond
	local moonPos = O * V3(-130, 250, -820)
	self:part({Shape = Enum.PartType.Ball, Size = ONE * 170, CFrame = CFrame.new(moonPos), Color = rgb(255, 72, 52), Material = Enum.Material.Neon}, model)
	self:part({Shape = Enum.PartType.Ball, Size = ONE * 250, CFrame = CFrame.new(moonPos), Color = rgb(255, 40, 70), Material = Enum.Material.Neon, Transparency = 0.86}, model)

	-- Glut und Bodennebel
	local embers = self:part({Size = V3(240, 1, 240), CFrame = O * CF(0, 1, 0), Transparency = 1}, model)
	self:emitter(embers, {
		texture = TEX.spark, color = ColorSequence.new(rgb(255, 150, 70), rgb(255, 40, 90)), rate = 40,
		life = NumberRange.new(4, 7), speed = NumberRange.new(2, 6), spread = Vector2.new(40, 40), direction = Enum.NormalId.Top,
		accel = V3(0, 3, 0), size = ns({{0, 0}, {0.1, 0.35}, {0.8, 0.25}, {1, 0}}), brightness = 3, drag = 0.4,
	})
	local fog = self:part({Size = V3(230, 1, 230), CFrame = O * CF(0, 2.5, 0), Transparency = 1}, model)
	self:emitter(fog, {
		texture = TEX.smoke, color = rgb(84, 42, 112), rate = 12, life = NumberRange.new(6, 9), speed = NumberRange.new(0.5, 1.5),
		size = ns({{0, 10}, {1, 22}}), alpha = ns({{0, 1}, {0.3, 0.84}, {0.7, 0.88}, {1, 1}}), light = 0.15, influence = 0.3,
		rotSpeed = NumberRange.new(-10, 10),
	})
	model.Parent = self.folder

	-- Lebendige Arena: pulsierende Risse, kreisende Felsen, Blitze
	local nextBolt = 2.5
	local floaterParts, floaterCFs = {}, {}
	for i, f in ipairs(arena.floaters) do
		floaterParts[i] = f.part
	end
	self.scene:every(function(dt: number)
		if not arena.alive then
			return false
		end
		local t = self.scene.clock
		local pulse = 0.55 + 0.45 * sin(t * 2.2)
		local color = arena.crackColor:Lerp(Color3.new(0, 0, 0), 0.5 * (1 - pulse)):Lerp(Color3.new(1, 1, 1), arena.crackBoost * 0.6)
		for _, crack in ipairs(arena.cracks) do
			crack.Color = color
		end
		for i, f in ipairs(arena.floaters) do
			f.a += dt * f.speed
			floaterCFs[i] = O * CF(cos(f.a) * f.r, f.y + sin(t * 0.8 + f.bob) * 2.5, sin(f.a) * f.r) * f.tilt * Angles(0, t * 0.1, 0)
		end
		workspace:BulkMoveTo(floaterParts, floaterCFs, Enum.BulkMoveMode.FireCFrameChanged)
		if arena.storm ~= false then
			nextBolt -= dt
			if nextBolt <= 0 then
				nextBolt = rng:NextNumber(2.2, 4.5)
				self:skyBolt()
			end
		end
		return true
	end)
	function arena.destroy(_)
		arena.alive = false
		model:Destroy()
	end
	return arena
end

return Stage
