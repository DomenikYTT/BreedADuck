--!nonstrict
-- Welt-Effekte waehrend Mutation Events (nur lokal beim Spieler, rund um seine Position):
--   Glitched -> UFOs schweben ueber der Map, leuchten mit Suchlichtkegeln und schiessen Laser
--   Charged  -> Gewitterhimmel, Blitze schlagen zufaellig ein (mit Aufblitzen und Funken)
--   Frozen   -> eisiger Himmel und dichter Schneesturm
--   Taco     -> warmer Himmel, es regnet Tacos
-- Der Himmel (Farbton, Dunst, Wolken) wird sanft ueberblendet und bei mehreren Events gemischt.
-- Laufen mehrere Events gleichzeitig, laufen auch ihre Effekte gleichzeitig.
-- Die Effekte sind rein optisch (keine Kollision) und begrenzt, damit das Spiel fluessig bleibt.
--
-- Start: MutationWorld.init() einmal im Client-Hauptscript aufrufen (nach MutationFx.init()).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local MutationData = require(Root.Shared:WaitForChild("MutationData"))
local MutationBuilder = require(Root.Build:WaitForChild("MutationBuilder"))

local MutationWorld = {}

local LocalPlayer = Players.LocalPlayer
local V, CF = Vector3.new, CFrame.new
local rng = Random.new()
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local RADIUS = 95            -- Umkreis um den Spieler, in dem Effekte passieren
local MAX_UFOS = 4
local MAX_TACOS = 34

local folder: Folder? = nil
local ufos: {any} = {}
local tacoCount = 0
local snow: any = nil
local flashFrame: Frame? = nil

local function particlesOn(): boolean
	local ok, Store = pcall(function()
		return require(script.Parent.Store)
	end)
	if ok and Store and Store.data and Store.data.settings and Store.data.settings.particles == false then
		return false
	end
	return true
end

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	folder = Instance.new("Folder")
	folder.Name = "MutationWorldFx"
	folder.Parent = workspace
	return folder
end

local function focus(): Vector3?
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return camera and camera.CFrame.Position or nil
end

-- Boden unter einem Punkt (ignoriert Enten, Eier und den eigenen Charakter)
local function groundAt(x: number, z: number, fallbackY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {getFolder()}
	local visuals = workspace:FindFirstChild("BreedADuckVisuals")
	if visuals then
		table.insert(exclude, visuals)
	end
	if LocalPlayer.Character then
		table.insert(exclude, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(V(x, fallbackY + 300, z), V(0, -700, 0), params)
	if hit then
		return hit.Position
	end
	return V(x, fallbackY - 3, z)
end

local function randomPoint(center: Vector3, radius: number): (number, number)
	local angle, distance = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * radius
	return center.X + math.cos(angle) * distance, center.Z + math.sin(angle) * distance
end

local function newPart(size: Vector3, color: Color3, material: Enum.Material?, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function fade(part: BasePart, duration: number, destroyAfter: boolean?)
	TweenService:Create(part, TweenInfo.new(duration), {Transparency = 1}):Play()
	if destroyAfter then
		task.delay(duration + 0.05, function()
			part:Destroy()
		end)
	end
end

-- Bildschirm kurz aufblitzen lassen
local function screenFlash(strength: number, color: Color3?)
	if not flashFrame then
		return
	end
	flashFrame.BackgroundColor3 = color or c(225, 230, 255)
	flashFrame.BackgroundTransparency = 1 - math.clamp(strength, 0, 0.7)
	TweenService:Create(flashFrame, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {BackgroundTransparency = 1}):Play()
end

local function spark(position: Vector3, color: Color3, count: number)
	if not particlesOn() then
		return
	end
	local holder = newPart(V(0.5, 0.5, 0.5), color, Enum.Material.Neon, getFolder())
	holder.Transparency = 1
	holder.CFrame = CF(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(16, 34)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 0)})
	emitter.Rate = 0
	emitter.Parent = holder
	emitter:Emit(count)
	task.delay(1.2, function()
		holder:Destroy()
	end)
end

-- Himmel -----------------------------------------------------------------------------------------------
-- Je Mutation: Farbton/Helligkeit/Kontrast/Saettigung (ColorCorrection), Dunst (Atmosphere) und Wolken.
-- Mehrere laufende Events werden gemittelt. Die Werte werden sanft ueberblendet und zum Schluss
-- auf die Originalwerte zurueckgesetzt.
local SKY = {
	charged = {
		tint = c(150, 150, 215), brightness = -0.1, contrast = 0.14, saturation = -0.25,
		atmoColor = c(70, 74, 120), atmoDecay = c(40, 40, 80), density = 0.5, haze = 2.4,
		cloudCover = 0.95, cloudDensity = 0.9, cloudColor = c(55, 58, 82),
	},
	glitched = {
		tint = c(150, 255, 225), brightness = -0.05, contrast = 0.12, saturation = 0.2,
		atmoColor = c(30, 140, 130), atmoDecay = c(10, 70, 80), density = 0.42, haze = 1.8,
		cloudCover = 0.55, cloudDensity = 0.7, cloudColor = c(60, 200, 170),
	},
	frozen = {
		tint = c(195, 225, 255), brightness = 0.05, contrast = 0.04, saturation = -0.2,
		atmoColor = c(205, 228, 248), atmoDecay = c(160, 200, 235), density = 0.55, haze = 2.2,
		cloudCover = 0.85, cloudDensity = 0.8, cloudColor = c(225, 235, 248),
	},
	taco = {
		tint = c(255, 210, 150), brightness = 0.02, contrast = 0.06, saturation = 0.25,
		atmoColor = c(255, 185, 110), atmoDecay = c(220, 130, 70), density = 0.36, haze = 1.2,
		cloudCover = 0.6, cloudDensity = 0.7, cloudColor = c(255, 200, 150),
	},
}

local sky: any = {blend = 0, flickerAt = 0, flickerUntil = 0}

local function ensureSky()
	if sky.cc and sky.cc.Parent then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "MutationSky"
	cc.Enabled = false
	cc.Parent = Lighting
	sky.cc = cc

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		sky.atmo = atmosphere
		sky.atmoOwn = false
	else
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "MutationAtmosphere"
		atmosphere.Density = 0
		atmosphere.Haze = 0
		atmosphere.Offset = 0
		atmosphere.Parent = Lighting
		sky.atmo = atmosphere
		sky.atmoOwn = true
	end
	sky.atmoBase = {
		Color = atmosphere.Color, Decay = atmosphere.Decay, Density = atmosphere.Density, Haze = atmosphere.Haze,
	}

	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			sky.clouds = clouds
			sky.cloudsOwn = false
		else
			clouds = Instance.new("Clouds")
			clouds.Name = "MutationClouds"
			clouds.Cover = 0
			clouds.Density = 0
			clouds.Parent = terrain
			sky.clouds = clouds
			sky.cloudsOwn = true
		end
		sky.cloudBase = {Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color}
	end
end

local function updateSky(dt: number, active: {[string]: number})
	local list = {}
	for id in pairs(active) do
		if SKY[id] then
			table.insert(list, SKY[id])
		end
	end
	local want = #list > 0 and 1 or 0
	if want == 0 and sky.blend <= 0.001 then
		if sky.cc and sky.cc.Enabled then
			sky.cc.Enabled = false
			sky.blend = 0
			-- Originalwerte exakt wiederherstellen
			local atmo, base = sky.atmo, sky.atmoBase
			if atmo and atmo.Parent and base then
				atmo.Color, atmo.Decay, atmo.Density, atmo.Haze = base.Color, base.Decay, base.Density, base.Haze
			end
			local clouds, cloudBase = sky.clouds, sky.cloudBase
			if clouds and clouds.Parent and cloudBase then
				clouds.Cover, clouds.Density, clouds.Color = cloudBase.Cover, cloudBase.Density, cloudBase.Color
			end
		end
		return
	end
	ensureSky()
	-- Mittelwert aller laufenden Events (letzte Werte merken, damit es beim Ausblenden nicht springt)
	if #list > 0 then
		local avg: any = {brightness = 0, contrast = 0, saturation = 0, density = 0, haze = 0, cloudCover = 0, cloudDensity = 0}
		local tintR, tintG, tintB, atmoR, atmoG, atmoB, decayR, decayG, decayB, cloudR, cloudG, cloudB = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		for _, item in ipairs(list) do
			avg.brightness += item.brightness
			avg.contrast += item.contrast
			avg.saturation += item.saturation
			avg.density += item.density
			avg.haze += item.haze
			avg.cloudCover += item.cloudCover
			avg.cloudDensity += item.cloudDensity
			tintR += item.tint.R; tintG += item.tint.G; tintB += item.tint.B
			atmoR += item.atmoColor.R; atmoG += item.atmoColor.G; atmoB += item.atmoColor.B
			decayR += item.atmoDecay.R; decayG += item.atmoDecay.G; decayB += item.atmoDecay.B
			cloudR += item.cloudColor.R; cloudG += item.cloudColor.G; cloudB += item.cloudColor.B
		end
		local n = #list
		for key, value in pairs(avg) do
			avg[key] = value / n
		end
		avg.tint = Color3.new(tintR / n, tintG / n, tintB / n)
		avg.atmoColor = Color3.new(atmoR / n, atmoG / n, atmoB / n)
		avg.atmoDecay = Color3.new(decayR / n, decayG / n, decayB / n)
		avg.cloudColor = Color3.new(cloudR / n, cloudG / n, cloudB / n)
		sky.target = avg
	end
	local target = sky.target
	if not target then
		return
	end
	sky.blend += (want - sky.blend) * math.min(1, dt * 0.8)
	local b = sky.blend

	local cc = sky.cc
	cc.Enabled = true
	local flicker = active.glitched ~= nil and os.clock() < sky.flickerUntil
	if active.glitched and os.clock() >= sky.flickerAt then
		sky.flickerAt = os.clock() + rng:NextNumber(2, 5)
		sky.flickerUntil = os.clock() + rng:NextNumber(0.06, 0.18)
	end
	if flicker then
		cc.TintColor = c(255, 120, 230)
		cc.Brightness = 0.12
		cc.Saturation = 0.6
		cc.Contrast = 0.3
	else
		cc.TintColor = Color3.new(1, 1, 1):Lerp(target.tint, b)
		cc.Brightness = target.brightness * b
		cc.Contrast = target.contrast * b
		cc.Saturation = target.saturation * b
	end

	local atmo, base = sky.atmo, sky.atmoBase
	if atmo and atmo.Parent and base then
		atmo.Color = base.Color:Lerp(target.atmoColor, b)
		atmo.Decay = base.Decay:Lerp(target.atmoDecay, b)
		atmo.Density = base.Density + (math.max(target.density, base.Density) - base.Density) * b
		atmo.Haze = base.Haze + (math.max(target.haze, base.Haze) - base.Haze) * b
	end
	local clouds, cloudBase = sky.clouds, sky.cloudBase
	if clouds and clouds.Parent and cloudBase then
		clouds.Cover = cloudBase.Cover + (target.cloudCover - cloudBase.Cover) * b
		clouds.Density = cloudBase.Density + (target.cloudDensity - cloudBase.Density) * b
		clouds.Color = cloudBase.Color:Lerp(target.cloudColor, b)
	end
end

-- Charged: Blitz ---------------------------------------------------------------------------------
local function lightning(center: Vector3)
	local x, z = randomPoint(center, RADIUS)
	local ground = groundAt(x, z, center.Y)
	local top = V(x + rng:NextNumber(-25, 25), ground.Y + rng:NextNumber(150, 200), z + rng:NextNumber(-25, 25))
	local color = c(170, 190, 255)
	local container = getFolder()

	local function segmentPath(from: Vector3, to: Vector3, count: number, jitter: number): {Vector3}
		local points = {from}
		for index = 1, count - 1 do
			local t = index / count
			local base = from:Lerp(to, t)
			table.insert(points, base + V(rng:NextNumber(-jitter, jitter), 0, rng:NextNumber(-jitter, jitter)))
		end
		table.insert(points, to)
		return points
	end

	local function draw(points: {Vector3}, thickness: number)
		for index = 1, #points - 1 do
			local a, b = points[index], points[index + 1]
			local length = (b - a).Magnitude
			local core = newPart(V(thickness, thickness, length), Color3.new(1, 1, 1), Enum.Material.Neon, container)
			core.CFrame = CF(a, b) * CF(0, 0, -length / 2)
			local glow = newPart(V(thickness * 5, thickness * 5, length), color, Enum.Material.Neon, container)
			glow.Transparency = 0.55
			glow.CFrame = core.CFrame
			fade(core, 0.35, true)
			fade(glow, 0.5, true)
		end
	end

	local main = segmentPath(top, ground, 12, 11)
	draw(main, 1.2)
	for _ = 1, rng:NextInteger(1, 3) do
		local index = rng:NextInteger(3, 9)
		local start = main[index]
		local branchEnd = start + V(rng:NextNumber(-40, 40), -rng:NextNumber(30, 70), rng:NextNumber(-40, 40))
		draw(segmentPath(start, branchEnd, 5, 7), 0.65)
	end

	-- Einschlag: Licht, Funken, Aufblitzen
	local light = newPart(V(1, 1, 1), color, Enum.Material.SmoothPlastic, container)
	light.Transparency = 1
	light.CFrame = CF(ground + V(0, 3, 0))
	local point = Instance.new("PointLight")
	point.Color = color
	point.Range = 70
	point.Brightness = 8
	point.Parent = light
	TweenService:Create(point, TweenInfo.new(0.5), {Brightness = 0}):Play()
	task.delay(0.7, function()
		light:Destroy()
	end)
	spark(ground + V(0, 0.5, 0), color, 40)

	local distance = (ground - center).Magnitude
	screenFlash(0.14 + 0.4 * math.max(0, 1 - distance / 90))
	if distance < 80 then
		pcall(function()
			require(script.Parent.Sfx).play("crack", 0.7 + rng:NextNumber() * 0.2, 0.7)
		end)
	end
end

-- Glitched: UFOs ---------------------------------------------------------------------------------
local UFO_SCALE = 1.9

local function buildUfo(): any
	local model = Instance.new("Model")
	model.Name = "Ufo"
	local s = UFO_SCALE
	local disc = newPart(V(2.2 * s, 12 * s, 12 * s), c(165, 175, 185), Enum.Material.Metal, model)
	disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = CFrame.Angles(0, 0, math.rad(90))
	local dome = newPart(V(6.5 * s, 6.5 * s, 6.5 * s), c(120, 255, 220), Enum.Material.Neon, model)
	dome.Shape = Enum.PartType.Ball
	dome.Transparency = 0.3
	dome.CFrame = CF(0, 1.5 * s, 0)
	local belly = newPart(V(1.2 * s, 7 * s, 7 * s), c(60, 70, 80), Enum.Material.Metal, model)
	belly.Shape = Enum.PartType.Cylinder
	belly.CFrame = CF(0, -1.4 * s, 0) * CFrame.Angles(0, 0, math.rad(90))
	local bulbs = {}
	for index = 1, 10 do
		local angle = index / 10 * math.pi * 2
		local bulb = newPart(V(0.9 * s, 0.9 * s, 0.9 * s), index % 2 == 0 and c(255, 80, 190) or c(0, 255, 160), Enum.Material.Neon, model)
		bulb.Shape = Enum.PartType.Ball
		bulb.CFrame = CF(math.cos(angle) * 5.7 * s, 0, math.sin(angle) * 5.7 * s)
		table.insert(bulbs, bulb)
	end
	local glow = Instance.new("PointLight")
	glow.Color = c(120, 255, 220)
	glow.Range = 55
	glow.Brightness = 2.5
	glow.Parent = dome
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Left -- der Zylinder liegt gedreht: lokal "Left" zeigt nach unten
	spot.Color = c(150, 255, 230)
	spot.Range = 90
	spot.Angle = 55
	spot.Brightness = 4
	spot.Parent = belly
	model.PrimaryPart = disc

	-- Suchlichtkegel nach unten (laenge wird jeden Frame an den Boden angepasst)
	local beam = newPart(V(10, 14, 14), c(120, 255, 220), Enum.Material.Neon, model)
	beam.Shape = Enum.PartType.Cylinder
	beam.Transparency = 0.84
	return {model = model, beam = beam, belly = belly}
end

local function spawnUfo(center: Vector3)
	if #ufos >= MAX_UFOS then
		return
	end
	local angle = rng:NextNumber(0, math.pi * 2)
	local startX, startZ = center.X + math.cos(angle) * RADIUS * 1.7, center.Z + math.sin(angle) * RADIUS * 1.7
	local parts = buildUfo()
	parts.model.Parent = getFolder()
	local clearance = rng:NextNumber(34, 60)
	local ground = groundAt(startX, startZ, center.Y)
	local ufo = {
		model = parts.model, beam = parts.beam,
		position = V(startX, ground.Y + clearance + 30, startZ),
		velocity = V(0, 0, 0),
		clearance = clearance,
		target = nil,
		retarget = 0,
		age = 0,
		life = rng:NextNumber(32, 50),
		spin = rng:NextNumber(0, 6.28),
		nextLaser = rng:NextNumber(1.5, 3.5),
		groundY = ground.Y,
		nextGround = 0,
		offset = rng:NextNumber(0, 6.28),
		leaving = false,
		maxSpeed = rng:NextNumber(11, 17),
	}
	table.insert(ufos, ufo)
end

local function ufoLaser(origin: Vector3, center: Vector3)
	local x, z = randomPoint(origin, 38)
	local target = groundAt(x, z, center.Y)
	local length = (target - origin).Magnitude
	local color = rng:NextNumber() < 0.5 and c(255, 70, 190) or c(0, 255, 170)
	local beam = newPart(V(1.1, 1.1, length), color, Enum.Material.Neon, getFolder())
	beam.CFrame = CF(origin, target) * CF(0, 0, -length / 2)
	local glow = newPart(V(3.6, 3.6, length), color, Enum.Material.Neon, getFolder())
	glow.Transparency = 0.6
	glow.CFrame = beam.CFrame
	fade(beam, 0.55, true)
	fade(glow, 0.7, true)
	spark(target + V(0, 0.5, 0), color, 30)
	if (target - center).Magnitude < 60 then
		screenFlash(0.14, color)
	end
end

local function updateUfos(dt: number, center: Vector3, glitchedActive: boolean)
	for index = #ufos, 1, -1 do
		local ufo = ufos[index]
		ufo.age += dt
		if not ufo.model.Parent or ufo.age > ufo.life + 12 then
			ufo.model:Destroy()
			table.remove(ufos, index)
		else
			-- Event vorbei oder Lebenszeit um: UFO schwebt davon
			if not ufo.leaving and (ufo.age >= ufo.life or not glitchedActive) then
				ufo.leaving = true
				ufo.life = ufo.age
				local away = (ufo.position - center)
				away = V(away.X, 0, away.Z)
				local direction = away.Magnitude > 1 and away.Unit or V(1, 0, 0)
				ufo.target = ufo.position + direction * 400 + V(0, 80, 0)
				ufo.maxSpeed = 32
			end
			-- neuer Schwebepunkt: ein Stueck weiter weg, immer ueber dem Boden
			if not ufo.leaving then
				ufo.retarget -= dt
				if ufo.retarget <= 0 or not ufo.target then
					ufo.retarget = rng:NextNumber(5, 9)
					local x, z = randomPoint(center, RADIUS * 0.85)
					local ground = groundAt(x, z, center.Y)
					ufo.target = V(x, ground.Y + ufo.clearance, z)
				end
			end
			-- weiche Bewegung: Geschwindigkeit nimmt sanft Kurs auf den Zielpunkt
			local toTarget = ufo.target - ufo.position
			local distance = toTarget.Magnitude
			local desired = distance > 1 and toTarget.Unit * math.min(ufo.maxSpeed, distance * 0.7) or V(0, 0, 0)
			ufo.velocity = ufo.velocity:Lerp(desired, math.min(1, dt * 1.1))
			ufo.position += ufo.velocity * dt

			local hoverBob = math.sin(ufo.age * 1.6 + ufo.offset) * 1.6
			ufo.spin += dt * 1.4
			local tiltX = math.clamp(ufo.velocity.Z * 0.012, -0.25, 0.25) + math.sin(ufo.age * 1.3) * 0.05
			local tiltZ = math.clamp(-ufo.velocity.X * 0.012, -0.25, 0.25) + math.cos(ufo.age * 1.1) * 0.05
			local base = CF(ufo.position + V(0, hoverBob, 0))
			ufo.model:PivotTo(base * CFrame.Angles(tiltX, ufo.spin, tiltZ))

			-- Lichtkegel bis zum Boden
			ufo.nextGround -= dt
			if ufo.nextGround <= 0 then
				ufo.nextGround = 0.5
				ufo.groundY = groundAt(ufo.position.X, ufo.position.Z, center.Y).Y
			end
			local top = ufo.position.Y + hoverBob - 3
			local length = math.max(4, top - ufo.groundY)
			local radius = 7 + length * 0.1
			ufo.beam.Size = V(length, radius * 2, radius * 2)
			ufo.beam.CFrame = CF(ufo.position.X, ufo.groundY + length / 2, ufo.position.Z) * CFrame.Angles(0, 0, math.rad(90))
			ufo.beam.Transparency = ufo.leaving and 1 or 0.84 + math.sin(ufo.age * 6) * 0.03

			ufo.nextLaser -= dt
			if ufo.nextLaser <= 0 and not ufo.leaving and (ufo.position - center).Magnitude < RADIUS * 1.5 then
				ufo.nextLaser = rng:NextNumber(1.6, 3.6)
				ufoLaser(ufo.position - V(0, 4, 0), center)
			end
		end
	end
end

-- Frozen: Schneesturm -------------------------------------------------------------------------------
local function ensureSnow(on: boolean)
	if on and not snow then
		local holder = newPart(V(170, 1, 170), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, getFolder())
		holder.Transparency = 1
		local function layer(rate: number, sizeMin: number, sizeMax: number, speed: NumberRange, texture: string, transparency: number)
			local emitter = Instance.new("ParticleEmitter")
			emitter.Texture = texture
			emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
			emitter.LightEmission = 0.55
			emitter.LightInfluence = 0
			emitter.Rate = particlesOn() and rate or 0
			emitter.Lifetime = NumberRange.new(5, 7)
			emitter.Speed = speed
			emitter.EmissionDirection = Enum.NormalId.Bottom
			emitter.SpreadAngle = Vector2.new(16, 16)
			emitter.Acceleration = V(28, 0, 8) -- Wind
			emitter.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, sizeMax), NumberSequenceKeypoint.new(1, sizeMin)})
			emitter.Rotation = NumberRange.new(0, 360)
			emitter.RotSpeed = NumberRange.new(-140, 140)
			emitter.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, transparency), NumberSequenceKeypoint.new(0.9, transparency), NumberSequenceKeypoint.new(1, 1)})
			emitter.Parent = holder
			return emitter
		end
		-- weiche Flocken (viele), grosse Flocken (nah an der Kamera) und glitzernde Eiskristalle
		local soft = layer(520, 0.9, 1.5, NumberRange.new(14, 22), "rbxasset://textures/particles/smoke_main.dds", 0.05)
		local big = layer(90, 1.8, 3, NumberRange.new(20, 30), "rbxasset://textures/particles/smoke_main.dds", 0.1)
		local ice = layer(60, 0.6, 1.2, NumberRange.new(14, 24), "rbxasset://textures/particles/sparkles_main.dds", 0.15)
		snow = {holder = holder, emitters = {soft, big, ice}}
	elseif not on and snow then
		for _, emitter in ipairs(snow.emitters) do
			emitter.Enabled = false
		end
		local holder = snow.holder
		snow = nil
		task.delay(8, function()
			holder:Destroy()
		end)
	end
end

-- Taco: Tacoregen ----------------------------------------------------------------------------------------
local function dropTaco(center: Vector3)
	if tacoCount >= MAX_TACOS then
		return
	end
	local x, z = randomPoint(center, RADIUS * 0.8)
	local ground = groundAt(x, z, center.Y)
	local startY = ground.Y + rng:NextNumber(70, 110)
	local part = newPart(V(1, 1, 1), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, getFolder())
	part.Transparency = 1
	part.CFrame = CF(x, startY, z)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(78, 78)
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.Adornee = part
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "🌮"
	label.TextScaled = true
	label.Rotation = rng:NextNumber(-25, 25)
	label.Parent = gui
	tacoCount += 1
	local duration = (startY - ground.Y) / rng:NextNumber(26, 38)
	local tween = TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Linear), {CFrame = CF(x + rng:NextNumber(-6, 6), ground.Y + 1.5, z)})
	TweenService:Create(label, TweenInfo.new(duration, Enum.EasingStyle.Linear), {Rotation = label.Rotation + rng:NextNumber(-360, 360)}):Play()
	tween.Completed:Once(function()
		spark(ground + V(0, 0.5, 0), c(255, 214, 120), 10)
		TweenService:Create(label, TweenInfo.new(0.5), {TextTransparency = 1}):Play()
		task.delay(0.55, function()
			part:Destroy()
			tacoCount -= 1
		end)
	end)
	tween:Play()
end

-- Laufende Events lesen ----------------------------------------------------------------------------------
local function readEvents(): {[string]: number}
	local result = {}
	local raw = Root:GetAttribute("MutationEvents")
	if type(raw) == "string" and raw ~= "" then
		local now = workspace:GetServerTimeNow()
		for entry in string.gmatch(raw, "[^;]+") do
			local id, ends = string.match(entry, "^([%w_]+)=([%d%.]+)$")
			local number = tonumber(ends)
			if id and number and MutationData.get(id) and number > now then
				result[id] = number
			end
		end
	end
	return result
end

local nextAt = {charged = 0, glitched = 0, taco = 0}

local function step(dt: number)
	local active = readEvents()
	-- Waehrend einer Cutscene (Kamera auf der Buehne) ruht die Welt: kein Himmel, keine neuen Effekte
	if MutationBuilder.isPlaying() then
		updateSky(dt, {})
		return
	end
	local center = focus()
	if not center then
		return
	end
	local now = os.clock()

	updateSky(dt, active)

	ensureSnow(active.frozen ~= nil)
	if snow then
		local camera = workspace.CurrentCamera
		local anchor = camera and camera.CFrame.Position or center
		snow.holder.CFrame = CF(anchor + V(0, 38, 0))
	end

	if active.charged and now >= nextAt.charged then
		nextAt.charged = now + rng:NextNumber(1, 3.2)
		lightning(center)
		-- manchmal schlagen kurz hintereinander mehrere ein
		if rng:NextNumber() < 0.35 then
			task.delay(rng:NextNumber(0.15, 0.45), function()
				lightning(center)
			end)
		end
	end

	if active.glitched then
		-- Mindestens zwei UFOs sofort, danach nachfuellen
		if now >= nextAt.glitched and #ufos < MAX_UFOS then
			nextAt.glitched = now + (#ufos < 2 and 1.2 or rng:NextNumber(5, 9))
			spawnUfo(center)
		end
	end
	updateUfos(dt, center, active.glitched ~= nil)

	if active.taco and now >= nextAt.taco and particlesOn() then
		nextAt.taco = now + rng:NextNumber(0.1, 0.25)
		dropTaco(center)
	end
end

function MutationWorld.init()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "MutationWorldFlash"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 15
	gui.Parent = playerGui
	flashFrame = Instance.new("Frame")
	flashFrame.BackgroundColor3 = c(225, 230, 255)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.Active = false
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.Parent = gui

	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[MutationWorld] " .. tostring(err))
		end
	end)
end

return MutationWorld