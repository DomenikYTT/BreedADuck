--!strict
-- Baut animierbare Noppen-Pets im Kloetzchen-Stil (gleicher Look wie die Enten im DuckBuilder).
-- Jedes Teil haengt an einem Knoten (Koerper, Kopf, Ohren, Beine ...). PetBuilder.pose() rechnet
-- aus Zeit und Bewegung eine Pose, place() setzt alle Teile per BulkMoveTo - guenstig genug,
-- damit viele Pets gleichzeitig laufen, huepfen, fliegen oder schweben.
local PetData = require(script.Parent.Parent.Shared.PetData)
local PartKit = require(script.Parent.PartKit)

local PetBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local sin, cos, abs = math.sin, math.cos, math.abs

-- Knoten
local ROOT, BODY, HEAD, EAR_L, EAR_R, TAIL, LEG_FL, LEG_FR, LEG_BL, LEG_BR, WING_L, WING_R = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12
local NODE_COUNT = 12

local WING_SIGN = 1
local function flapWings(pose: {CFrame}, angle: number)
	pose[WING_L] = ANG(0, 0, WING_SIGN * angle)
	pose[WING_R] = ANG(0, 0, -WING_SIGN * angle)
end



local PARENT = {0, ROOT, BODY, HEAD, HEAD, BODY, BODY, BODY, BODY, BODY, BODY, BODY}
PetBuilder.Nodes = {ROOT = ROOT, BODY = BODY, HEAD = HEAD, EAR_L = EAR_L, EAR_R = EAR_R, TAIL = TAIL,
	LEG_FL = LEG_FL, LEG_FR = LEG_FR, LEG_BL = LEG_BL, LEG_BR = LEG_BR, WING_L = WING_L, WING_R = WING_R}

local INK = Color3.fromRGB(26, 24, 34)
local WHITE = Color3.fromRGB(255, 255, 255)
local CHEEK = Color3.fromRGB(255, 140, 150)
local RAINBOW = {
	Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 80),
	Color3.fromRGB(110, 220, 120), Color3.fromRGB(90, 170, 255), Color3.fromRGB(180, 110, 255),
}
local AURA_TEXTURE = {
	fire = "rbxasset://textures/particles/fire_main.dds",
	void = "rbxasset://textures/particles/smoke_main.dds",
}
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"

local function piece(size: Vector3, color: Color3, studs: string?, material: any?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material and PartKit.material(material) or Enum.Material.Plastic
	PartKit.studs(part, studs or "none")
	return part
end

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(INK, amount)
end

local function light(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

local function addAura(part: BasePart, kind: string, color: Color3, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Texture = AURA_TEXTURE[kind] or SPARKLES
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.7
	emitter.Speed = NumberRange.new(0.5, 1.4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.7, 1.4)
	emitter.Rate = 5
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.4 * size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0.1)
	if kind == "fire" then
		emitter.Acceleration = V(0, 4, 0)
		emitter.Rate = 8
	elseif kind == "snow" then
		emitter.Acceleration = V(0, -2, 0)
	elseif kind == "bubble" or kind == "hearts" then
		emitter.Acceleration = V(0, 2.5, 0)
		emitter.Rate = 3
	elseif kind == "void" then
		emitter.LightEmission = 0.2
		emitter.Acceleration = V(0, 1.2, 0)
	elseif kind == "stars" then
		emitter.Speed = NumberRange.new(0.2, 0.6)
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Rate = 7
	end
	emitter.Parent = part
end

export type Rig = any

-- Bauplaene ----------------------------------------------------------------------------------
-- add(node, part, offset) haengt ein Teil an einen Knoten. base[node] = Drehpunkt relativ zum
-- Elternknoten (siehe PARENT).
local function build(def: any, opts: any): Rig
	local look = def.look
	local plan = look.plan
	local s: number = (opts.scale or 1) * (look.small and 0.8 or 1)
	local icon = opts.icon == true

	local model = Instance.new("Model")
	model.Name = def.id

	local entries = {}
	local parts = {}
	local base: {CFrame} = table.create(NODE_COUNT, CFrame.identity)

	local function add(node: number, part: Part, offset: CFrame): Part
		part.Size *= s
		table.insert(entries, {node = node, part = part, offset = offset.Rotation + offset.Position * s})
		table.insert(parts, part)
		part.Parent = model
		return part
	end
	local function setBase(node: number, cf: CFrame)
		base[node] = cf.Rotation + cf.Position * s
	end

	local material: any = look.material
	local skinMaterial: any = (material == "Neon") and "SmoothPlastic" or material
	local function skin(size: Vector3, color: Color3, studs: string?): Part
		local part = piece(size, color, skinMaterial and "none" or (studs or "all"), skinMaterial)
		if skinMaterial == "Metal" then
			part.Reflectance = 0.25
		elseif skinMaterial == "Glass" then
			part.Transparency = 0.12
			part.Reflectance = 0.15
		elseif skinMaterial == "Ice" then
			part.Reflectance = 0.12
		end
		return part
	end
	local function flat(size: Vector3, color: Color3, mat: any?): Part
		return piece(size, color, "none", mat or "SmoothPlastic")
	end
	local function neon(size: Vector3, color: Color3): Part
		return piece(size, color, "none", "Neon")
	end

	local body: Color3 = look.body
	local belly: Color3 = look.belly or light(body, 0.35)
	local headColor: Color3 = look.head or body
	local accent: Color3 = look.accent or shade(body, 0.2)

	-- Gesicht: Augen, Lichtpunkte, Wangen (auf einer Kopf-Vorderseite bei z = face)
	local function face(node: number, faceZ: number, eyeY: number, spread: number, eyeSize: Vector3?)
		local size = eyeSize or V(0.3, 0.38, 0.08)
		for side = -1, 1, 2 do
			if look.eyes then
				add(node, neon(size, look.eyes), CF(side * spread, eyeY, faceZ - 0.02))
			else
				add(node, flat(size, INK), CF(side * spread, eyeY, faceZ - 0.02))
				add(node, flat(V(0.11, 0.11, 0.06), WHITE), CF(side * spread - 0.07, eyeY + 0.1, faceZ - 0.06))
				add(node, flat(V(0.06, 0.06, 0.06), WHITE), CF(side * spread + 0.07, eyeY - 0.09, faceZ - 0.06))
			end
			if not look.noCheeks then
				add(node, flat(V(0.26, 0.14, 0.06), CHEEK), CF(side * (spread + 0.22), eyeY - 0.34, faceZ - 0.02))
			end
		end
	end

	-- Schnauzen (am Kopf, Vorderseite bei faceZ)
	local function snout(kind: string?, faceZ: number, y: number)
		local nose: Color3 = look.nose or INK
		if kind == "dog" then
			add(HEAD, skin(V(0.8, 0.5, 0.5), belly, "none"), CF(0, y - 0.15, faceZ - 0.22))
			add(HEAD, flat(V(0.34, 0.22, 0.14), nose), CF(0, y + 0.02, faceZ - 0.48))
			add(HEAD, flat(V(0.3, 0.06, 0.04), INK), CF(0, y - 0.3, faceZ - 0.48))
		elseif kind == "cat" then
			add(HEAD, skin(V(0.62, 0.34, 0.2), belly, "none"), CF(0, y - 0.18, faceZ - 0.08))
			add(HEAD, flat(V(0.18, 0.14, 0.08), nose), CF(0, y - 0.04, faceZ - 0.2))
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.5, 0.04, 0.04), INK), CF(side * 0.48, y - 0.16, faceZ - 0.14) * ANG(0, 0, rad(side * 8)))
			end
		elseif kind == "fox" then
			add(HEAD, skin(V(0.6, 0.42, 0.66), belly, "none"), CF(0, y - 0.2, faceZ - 0.3))
			add(HEAD, flat(V(0.24, 0.18, 0.12), nose), CF(0, y - 0.04, faceZ - 0.64))
		elseif kind == "pig" then
			add(HEAD, flat(V(0.62, 0.46, 0.22), nose), CF(0, y - 0.16, faceZ - 0.12))
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.1, 0.16, 0.06), shade(nose, 0.45)), CF(side * 0.13, y - 0.16, faceZ - 0.24))
			end
		elseif kind == "capybara" then
			add(HEAD, skin(V(1.16, 0.67, 0.88), belly, "none"), CF(0, y - 0.34, faceZ - 0.34))
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.15, 0.09, 0.05), INK), CF(side * 0.37, y - 0.16, faceZ - 0.79))
			end
			add(HEAD, flat(V(0.04, 0.18, 0.04), shade(belly, 0.38)), CF(0, y - 0.53, faceZ - 0.79))
		elseif kind == "bear" then
			add(HEAD, skin(V(0.74, 0.5, 0.34), belly, "none"), CF(0, y - 0.2, faceZ - 0.15))
			add(HEAD, flat(V(0.3, 0.2, 0.12), nose), CF(0, y - 0.03, faceZ - 0.33))
		elseif kind == "bunny" then
			add(HEAD, flat(V(0.5, 0.3, 0.1), WHITE), CF(0, y - 0.2, faceZ - 0.05))
			add(HEAD, flat(V(0.2, 0.14, 0.08), nose), CF(0, y - 0.04, faceZ - 0.1))
		elseif kind == "mole" then
			add(HEAD, skin(V(0.4, 0.34, 0.6), belly, "none"), CF(0, y - 0.18, faceZ - 0.28))
			add(HEAD, flat(V(0.26, 0.22, 0.12), nose), CF(0, y - 0.15, faceZ - 0.62))
		elseif kind == "horse" then
			add(HEAD, skin(V(0.84, 0.66, 0.78), belly, "none"), CF(0, y - 0.32, faceZ - 0.36))
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.1, 0.12, 0.06), nose), CF(side * 0.18, y - 0.26, faceZ - 0.76))
			end
		elseif kind == "dragon" then
			add(HEAD, skin(V(0.92, 0.58, 0.9), headColor, "top"), CF(0, y - 0.22, faceZ - 0.42))
			add(HEAD, skin(V(0.86, 0.2, 0.84), belly, "none"), CF(0, y - 0.55, faceZ - 0.42))
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.12, 0.1, 0.06), nose), CF(side * 0.22, y - 0.06, faceZ - 0.88))
				add(HEAD, flat(V(0.1, 0.14, 0.1), WHITE), CF(side * 0.3, y - 0.45, faceZ - 0.78))
			end
		elseif kind == "monkey" then
			add(HEAD, skin(V(1.02, 0.86, 0.14), belly, "none"), CF(0, y - 0.1, faceZ - 0.04))
			add(HEAD, flat(V(0.22, 0.14, 0.08), nose), CF(0, y - 0.18, faceZ - 0.14))
		elseif kind == "beak" then
			local beak: Color3 = look.beak or Color3.fromRGB(255, 196, 40)
			add(HEAD, flat(V(0.46, 0.34, 0.5), beak), CF(0, y - 0.1, faceZ - 0.22))
			add(HEAD, flat(V(0.3, 0.26, 0.2), shade(beak, 0.12)), CF(0, y - 0.32, faceZ - 0.44))
		elseif kind == "seal" then
			add(HEAD, skin(V(0.7, 0.42, 0.3), belly, "none"), CF(0, y - 0.18, faceZ - 0.12))
			add(HEAD, flat(V(0.24, 0.18, 0.1), nose), CF(0, y - 0.02, faceZ - 0.27))
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.5, 0.04, 0.04), INK), CF(side * 0.44, y - 0.18, faceZ - 0.25) * ANG(0, 0, rad(side * 10)))
			end
		end
	end

	-- Ohren (Knoten EAR_L/EAR_R am Kopf)
	local function ears(kind: string?, top: number, spread: number)
		local color: Color3 = look.earColor or headColor
		local inner: Color3 = look.earInner or CHEEK
		for side = -1, 1, 2 do
			local node = side < 0 and EAR_L or EAR_R
			if kind == "pointy" then
				setBase(node, CF(side * spread, top, -0.05) * ANG(0, 0, rad(-side * 12)))
				add(node, skin(V(0.44, 0.56, 0.24), color, "none"), CF(0, 0.26, 0))
				add(node, skin(V(0.26, 0.26, 0.24), color, "none"), CF(0, 0.62, 0))
				add(node, flat(V(0.24, 0.34, 0.06), inner), CF(0, 0.24, -0.13))
			elseif kind == "floppy" then
				setBase(node, CF(side * (spread + 0.32), top - 0.25, 0) * ANG(0, 0, rad(side * 14)))
				add(node, skin(V(0.3, 0.86, 0.56), color, "none"), CF(0, -0.36, 0))
			elseif kind == "round" then
				setBase(node, CF(side * spread, top, 0))
				add(node, skin(V(0.52, 0.5, 0.24), color, "none"), CF(0, 0.2, 0))
				add(node, flat(V(0.3, 0.28, 0.06), look.earInner or shade(color, 0.25)), CF(0, 0.2, -0.13))
			elseif kind == "long" then
				setBase(node, CF(side * (spread - 0.15), top, 0.05) * ANG(rad(-8), 0, rad(-side * 8)))
				add(node, skin(V(0.38, 1.3, 0.24), color, "none"), CF(0, 0.6, 0))
				add(node, flat(V(0.2, 0.98, 0.06), inner), CF(0, 0.58, -0.13))
			elseif kind == "tiny" then
				setBase(node, CF(side * spread, top, -0.05))
				add(node, skin(V(0.3, 0.3, 0.2), color, "none"), CF(0, 0.12, 0))
			elseif kind == "monkey" then
				setBase(node, CF(side * (spread + 0.32), top - 0.6, 0))
				add(node, skin(V(0.22, 0.54, 0.5), color, "none"), CF(side * 0.08, 0, 0))
				add(node, flat(V(0.06, 0.34, 0.3), look.belly or inner), CF(side * 0.2, 0, 0))
			elseif kind == "horns" then
				local horn: Color3 = look.hornColor or WHITE
				setBase(node, CF(side * (spread - 0.05), top, 0.15) * ANG(rad(-22), 0, rad(-side * 10)))
				add(node, flat(V(0.24, 0.5, 0.24), horn), CF(0, 0.24, 0))
				add(node, flat(V(0.16, 0.32, 0.16), horn), CF(0, 0.6, 0.08) * ANG(rad(-18), 0, 0))
			elseif kind == "tufts" then
				setBase(node, CF(side * (spread + 0.05), top, 0) * ANG(0, 0, rad(-side * 22)))
				add(node, skin(V(0.26, 0.46, 0.16), color, "none"), CF(0, 0.2, 0))
			end
		end
	end

	-- Schwaenze (Knoten TAIL, Drehpunkt hinten am Koerper)
	local function tail(kind: string?)
		local tip: Color3 = look.tailTip or shade(body, 0.1)
		if kind == "wag" then
			add(TAIL, skin(V(0.28, 0.28, 0.85), body, "none"), CF(0, 0.22, 0.32) * ANG(rad(38), 0, 0))
			add(TAIL, skin(V(0.24, 0.24, 0.3), tip, "none"), CF(0, 0.5, 0.66) * ANG(rad(38), 0, 0))
		elseif kind == "thin" then
			add(TAIL, skin(V(0.22, 0.22, 0.8), body, "none"), CF(0, 0.2, 0.34) * ANG(rad(32), 0, 0))
			add(TAIL, skin(V(0.2, 0.62, 0.2), look.tailTip or body, "none"), CF(0, 0.66, 0.62))
		elseif kind == "bushy" then
			add(TAIL, skin(V(0.66, 0.66, 1.3), body, "all"), CF(0, 0.3, 0.6) * ANG(rad(24), 0, 0))
			add(TAIL, skin(V(0.5, 0.5, 0.45), tip, "none"), CF(0, 0.62, 1.25) * ANG(rad(24), 0, 0))
		elseif kind == "puff" then
			add(TAIL, skin(V(0.58, 0.58, 0.5), look.tailTip or WHITE, "all"), CF(0, 0.05, 0.2))
		elseif kind == "curly" then
			add(TAIL, skin(V(0.2, 0.2, 0.36), body, "none"), CF(0, 0.08, 0.16))
			add(TAIL, skin(V(0.2, 0.36, 0.2), body, "none"), CF(0, 0.22, 0.34))
			add(TAIL, skin(V(0.2, 0.2, 0.3), body, "none"), CF(0, 0.38, 0.22))
		elseif kind == "ringed" then
			for i = 0, 3 do
				local color = i % 2 == 0 and body or INK
				add(TAIL, skin(V(0.42, 0.42, 0.34), color, "none"), CF(0, 0.12 + i * 0.12, 0.2 + i * 0.32) * ANG(rad(20), 0, 0))
			end
		elseif kind == "stub" then
			add(TAIL, skin(V(0.34, 0.3, 0.3), body, "none"), CF(0, 0.05, 0.14))
		elseif kind == "mane" then
			for i = 1, 4 do
				local color = look.mane == "rainbow" and RAINBOW[(i % #RAINBOW) + 1] or (look.maneColor or accent)
				add(TAIL, skin(V(0.42, 0.42, 0.42), color, "none"), CF(0, -0.05 - (i - 1) * 0.3, 0.3 + (i - 1) * 0.12))
			end
		elseif kind == "lion" then
			add(TAIL, skin(V(0.2, 0.2, 0.9), body, "none"), CF(0, 0.1, 0.4) * ANG(rad(-20), 0, 0))
			add(TAIL, skin(V(0.4, 0.4, 0.4), look.maneColor or accent, "none"), CF(0, -0.08, 0.86))
		elseif kind == "spiked" or kind == "lolli" then
			add(TAIL, skin(V(0.56, 0.5, 0.8), body, "top"), CF(0, 0.05, 0.38) * ANG(rad(-10), 0, 0))
			add(TAIL, skin(V(0.42, 0.38, 0.7), body, "top"), CF(0, -0.08, 1.05) * ANG(rad(-14), 0, 0))
			add(TAIL, skin(V(0.28, 0.26, 0.6), body, "none"), CF(0, -0.22, 1.62) * ANG(rad(-18), 0, 0))
			if kind == "lolli" then
				add(TAIL, flat(V(0.1, 0.9, 0.1), WHITE), CF(0, 0.12, 1.98))
				add(TAIL, neon(V(0.18, 0.62, 0.62), look.wingColor or RAINBOW[5]), CF(0, 0.66, 1.98))
				add(TAIL, flat(V(0.2, 0.36, 0.36), WHITE), CF(0, 0.66, 1.98))
			else
				add(TAIL, flat(V(0.14, 0.5, 0.5), look.spines or accent), CF(0, -0.3, 1.98) * ANG(rad(45), 0, 0))
			end
		elseif kind == "nine" then
			for i = 1, 9 do
				local spread = (i - 5) * 13
				add(TAIL, skin(V(0.34, 0.34, 1.2), body, "none"), CF(0, 0.2, 0.2) * ANG(rad(30 + abs(i - 5) * 2), rad(spread), 0) * CF(0, 0, 0.55))
				add(TAIL, neon(V(0.26, 0.26, 0.3), tip), CF(0, 0.2, 0.2) * ANG(rad(30 + abs(i - 5) * 2), rad(spread), 0) * CF(0, 0, 1.2))
			end
		elseif kind == "flame" then
			add(TAIL, neon(V(0.36, 0.36, 0.7), tip), CF(0, 0.22, 0.34) * ANG(rad(30), 0, 0))
			add(TAIL, neon(V(0.28, 0.28, 0.6), Color3.fromRGB(255, 170, 60)), CF(0, 0.5, 0.82) * ANG(rad(36), 0, 0))
			add(TAIL, neon(V(0.18, 0.18, 0.5), Color3.fromRGB(255, 110, 40)), CF(0, 0.76, 1.22) * ANG(rad(40), 0, 0))
		elseif kind == "fin" then
			add(TAIL, skin(V(0.4, 0.36, 0.9), body, "none"), CF(0, 0, 0.4))
			add(TAIL, flat(V(0.08, 0.7, 1.1), look.gills or accent), CF(0, 0.1, 0.62))
		elseif kind == "long" then
			add(TAIL, skin(V(0.5, 0.4, 0.8), body, "none"), CF(0, -0.02, 0.38))
			add(TAIL, skin(V(0.36, 0.3, 0.7), body, "none"), CF(0, -0.06, 1.04))
			add(TAIL, skin(V(0.24, 0.2, 0.6), look.patternColor or body, "none"), CF(0, -0.1, 1.6))
		end
	end

	-- Muster auf dem Koerper (Koerper-Masse bx, by, bz)
	local function pattern(kind: string?, bx: number, by: number, bz: number)
		local color: Color3 = look.patternColor or shade(body, 0.3)
		if kind == "stripes" then
			for i = -1, 1 do
				add(BODY, flat(V(bx + 0.04, 0.16, 0.22), color), CF(0, by / 2 - 0.06, i * bz * 0.26))
				for side = -1, 1, 2 do
					add(BODY, flat(V(0.06, by * 0.6, 0.22), color), CF(side * (bx / 2 + 0.01), 0.1, i * bz * 0.26))
				end
			end
		elseif kind == "spots" then
			for _, o in ipairs({{-0.3, -0.4}, {0.35, 0.2}, {-0.15, 0.55}, {0.25, -0.7}}) do
				add(BODY, flat(V(0.36, 0.08, 0.36), color), CF(o[1] * bx, by / 2 + 0.01, o[2] * bz * 0.5))
			end
		elseif kind == "galaxy" then
			for i, o in ipairs({{-0.3, -0.35}, {0.32, 0.15}, {-0.1, 0.5}, {0.2, -0.65}, {-0.36, 0.2}, {0.05, -0.1}}) do
				add(BODY, neon(V(i % 2 == 0 and 0.16 or 0.1, 0.06, i % 2 == 0 and 0.16 or 0.1), color), CF(o[1] * bx, by / 2 + 0.02, o[2] * bz * 0.5))
			end
			for side = -1, 1, 2 do
				add(BODY, neon(V(0.06, 0.12, 0.12), color), CF(side * (bx / 2 + 0.02), 0.2, -0.3))
				add(BODY, neon(V(0.06, 0.08, 0.08), color), CF(side * (bx / 2 + 0.02), -0.15, 0.4))
			end
		elseif kind == "cracks" then
			for i, o in ipairs({{-0.25, -0.4, 30}, {0.2, 0.1, -40}, {-0.1, 0.55, 10}, {0.3, -0.7, 70}}) do
				add(BODY, neon(V(0.08, 0.06, 0.55), color), CF(o[1] * bx, by / 2 + 0.02, o[2] * bz * 0.5) * ANG(0, rad(o[3]), 0))
			end
			for side = -1, 1, 2 do
				add(BODY, neon(V(0.06, 0.5, 0.08), color), CF(side * (bx / 2 + 0.02), 0, 0.2) * ANG(rad(25), 0, 0))
			end
		elseif kind == "patches" then
			add(BODY, flat(V(0.7, 0.08, 0.6), color), CF(-0.2, by / 2 + 0.01, 0.1))
			add(BODY, flat(V(0.06, 0.5, 0.6), color), CF(bx / 2 + 0.01, 0.1, -0.1))
		end
	end

	-- Aufsaetze am Kopf (top = Oberkante des Kopfes)
	local function headExtras(top: number, faceZ: number)
		if look.horn then
			add(HEAD, neon(V(0.3, 0.32, 0.3), look.horn), CF(0, top + 0.12, faceZ + 0.45) * ANG(rad(-14), 0, 0))
			add(HEAD, neon(V(0.22, 0.32, 0.22), light(look.horn, 0.25)), CF(0, top + 0.42, faceZ + 0.38) * ANG(rad(-14), 0, 0))
			add(HEAD, neon(V(0.13, 0.3, 0.13), light(look.horn, 0.5)), CF(0, top + 0.7, faceZ + 0.31) * ANG(rad(-14), 0, 0))
		end
		if look.antlers then
			for side = -1, 1, 2 do
				local root = CF(side * 0.38, top, 0.1) * ANG(rad(-10), 0, rad(-side * 26))
				add(HEAD, neon(V(0.14, 0.9, 0.14), look.antlers), root * CF(0, 0.45, 0))
				add(HEAD, neon(V(0.12, 0.46, 0.12), look.antlers), root * CF(0, 0.5, 0) * ANG(0, 0, rad(side * 50)) * CF(0, 0.22, 0))
				add(HEAD, neon(V(0.1, 0.36, 0.1), look.antlers), root * CF(0, 0.85, 0) * ANG(rad(-35), 0, 0) * CF(0, 0.16, 0))
			end
		end
		if look.crown then
			add(HEAD, flat(V(0.9, 0.22, 0.9), look.crown, "Metal"), CF(0, top + 0.1, 0.05))
			for _, o in ipairs({{-0.32, -0.32}, {0.32, -0.32}, {-0.32, 0.32}, {0.32, 0.32}}) do
				add(HEAD, flat(V(0.18, 0.28, 0.18), look.crown, "Metal"), CF(o[1], top + 0.34, 0.05 + o[2]))
			end
			add(HEAD, neon(V(0.16, 0.16, 0.06), Color3.fromRGB(255, 70, 110)), CF(0, top + 0.12, -0.42))
		end
		if look.helmet then
			add(HEAD, flat(V(1.3, 0.34, 1.2), look.helmet), CF(0, top + 0.12, 0))
			add(HEAD, flat(V(1.5, 0.08, 1.4), look.helmet), CF(0, top - 0.02, -0.05))
			add(HEAD, neon(V(0.3, 0.26, 0.12), Color3.fromRGB(255, 250, 200)), CF(0, top + 0.16, faceZ - 0.05))
		end
		if look.clover then
			for i = 0, 3 do
				add(HEAD, flat(V(0.3, 0.06, 0.3), look.clover), CF(0, top + 0.05, 0) * ANG(0, rad(i * 90 + 45), 0) * CF(0, 0, 0.2))
			end
			add(HEAD, flat(V(0.06, 0.3, 0.06), Color3.fromRGB(40, 120, 56)), CF(0.05, top + 0.18, 0.1))
		end
		if look.moon then
			add(HEAD, neon(V(0.36, 0.36, 0.06), look.moon), CF(0, top - 0.25, faceZ - 0.03))
			add(HEAD, flat(V(0.26, 0.3, 0.07), headColor), CF(0.1, top - 0.22, faceZ - 0.05))
		end
		if look.crest then
			for i = -1, 1 do
				add(HEAD, neon(V(0.12, 0.6 - abs(i) * 0.12, 0.3), look.crest), CF(i * 0.18, top + 0.25, 0.1) * ANG(rad(-25), 0, rad(-i * 15)))
			end
		end
		if look.mane == "rainbow" then
			for i = 1, 5 do
				add(HEAD, skin(V(0.3, 0.42, 0.4), RAINBOW[i], "none"), CF(0, top - 0.05 - (i - 1) * 0.22, 0.6 + (i - 1) * 0.05))
			end
		elseif look.mane == "lion" then
			local maneColor: Color3 = look.maneColor or accent
			add(HEAD, skin(V(2.1, 1.9, 0.5), maneColor, "all"), CF(0, -0.1, 0.45))
			add(HEAD, skin(V(1.7, 0.4, 1.2), maneColor, "top"), CF(0, top - 0.02, 0.1))
		end
	end

	local function wings(kind: string?, bx: number, by: number, bz: number)
		if not kind then
			return
		end
		local color: Color3 = look.wingColor or accent
		local wingMat: any = (material == "Neon") and "Neon" or nil
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			if kind == "flipper" then
				setBase(node, CF(side * (bx / 2 + 0.05), by * 0.25, 0) * ANG(0, 0, rad(-side * 8)))
				add(node, skin(V(0.2, 1.0, 0.55), body, "none"), CF(side * 0.08, -0.45, 0))
			else
				-- Ruhelage: Fluegelspitzen 30 Grad nach OBEN
				setBase(node, CF(side * (bx / 2 - 0.3), by / 2 + 0.15, -bz * 0.12) * ANG(0, 0, rad(side * 30)))
				if kind == "feather" then
					for i = 1, 3 do
						local length = 1.5 - i * 0.25
						add(node, piece(V(0.14, 0.32, length), i == 1 and color or shade(color, i * 0.08), "none", wingMat),
							CF(side * (0.5 + i * 0.12), 0.1 - i * 0.22, 0.25 + i * 0.1))
					end
					add(node, piece(V(0.18, 0.3, 1.0), light(color, 0.1), "none", wingMat), CF(side * 0.35, 0.18, 0.1))
				else
					-- Drachen/Fledermaus: alles ueberlappt, damit keine Luecken entstehen
					-- Ansatzblock: sitzt halb im Koerper und fuellt den Spalt zur Koerperseite
					add(node, flat(V(0.6, 0.3, 1.4), shade(color, 0.2)), CF(side * 0.2, 0, 0.6))
					-- Arm
					add(node, flat(V(1.9, 0.16, 0.16), look.spines or shade(color, 0.3)), CF(side * 0.95, 0.05, 0))
					-- Haut innen: X 0 bis 1.6
					add(node, piece(V(1.6, 0.1, 1.3), color, "none", wingMat), CF(side * 0.8, 0, 0.6))
					-- Haut aussen: X 1.4 bis 2.4 (0.2 Ueberlappung, Y leicht versetzt gegen Z-Fighting)
					add(node, piece(V(1.0, 0.1, 0.8), shade(color, 0.12), "none", wingMat), CF(side * 1.9, -0.02, 0.45))
					if kind == "bat" then
						add(node, piece(V(0.7, 0.1, 0.5), shade(color, 0.12), "none", wingMat), CF(side * 0.6, 0, -0.35))
					end
				end
			end
		end
	end

	local function legsQuad(bx: number, by: number, bz: number, legH: number)
		local paws: Color3 = look.paws or light(body, 0.25)
		for i, spec in ipairs({{LEG_FL, -1, -1}, {LEG_FR, 1, -1}, {LEG_BL, -1, 1}, {LEG_BR, 1, 1}}) do
			local node, side, fb = spec[1], spec[2], spec[3]
			setBase(node, CF(side * (bx / 2 - 0.32), -by / 2 + 0.1, fb * (bz / 2 - 0.42)))
			local legColor = (look.pattern == "panda") and (look.patternColor or INK) or body
			add(node, skin(V(0.5, legH + 0.1, 0.5), legColor, "none"), CF(0, -(legH + 0.1) / 2, 0))
			add(node, skin(V(0.56, 0.2, 0.62), (look.pattern == "panda") and legColor or paws, "none"), CF(0, -legH - 0.02, -0.04))
		end
	end

	-- Bauplaene -------------------------------------------------------------------------------
	local spec: any = {plan = plan, height = 2.6, lift = 0}
	if plan == "quad" then
		local legH = look.short and 0.42 or (look.tall and 1.1 or 0.78)
		local bx, by, bz = 1.8, 1.32, 2.4
		if look.chunky then
			bx, by, bz = 2.1, 1.6, 2.5
		end
		if look.short then
			bz = 2.6
		end
		local bodyY = legH + by / 2
		setBase(BODY, CF(0, bodyY, 0))
		add(BODY, skin(V(bx, by, bz), body), CF(0, 0, 0))
		add(BODY, skin(V(bx - 0.4, 0.24, bz - 0.5), belly, "none"), CF(0, -by / 2 - 0.02, 0))
		add(BODY, skin(V(bx - 0.6, by - 0.45, 0.2), belly, "none"), CF(0, -0.08, -bz / 2 - 0.05))
		pattern(look.pattern, bx, by, bz)
		if look.pattern == "panda" then
			add(BODY, skin(V(bx + 0.06, by * 0.5, 0.7), look.patternColor or INK, "none"), CF(0, 0.1, -bz / 2 + 0.55))
		end
		if look.wool then
			for _, o in ipairs({{-0.45, -0.6}, {0.45, -0.6}, {-0.45, 0.2}, {0.45, 0.2}, {0, -0.2}, {0, 0.6}, {-0.4, 0.85}, {0.4, 0.85}}) do
				add(BODY, skin(V(0.85, 0.5, 0.85), look.wool, "all"), CF(o[1] * bx * 0.6, by / 2 + 0.1, o[2] * bz * 0.4))
			end
			for side = -1, 1, 2 do
				add(BODY, skin(V(0.4, by * 0.8, bz * 0.8), look.wool, "all"), CF(side * (bx / 2 + 0.1), 0.05, 0))
			end
		end
		if look.spikes then
			for row = 0, 2 do
				for col = -1, 1 do
					add(BODY, flat(V(0.22, 0.5, 0.22), look.spikes), CF(col * 0.5, by / 2 + 0.1, -0.5 + row * 0.55) * ANG(rad(-35), 0, rad(col * 20)))
				end
			end
		end
		if look.spines then
			for i = 0, 3 do
				add(BODY, flat(V(0.16, 0.36, 0.3), look.spines), CF(0, by / 2 + 0.16, -bz / 2 + 0.5 + i * 0.55) * ANG(rad(-20), 0, 0))
			end
		end
		if look.cape then
			add(BODY, flat(V(bx + 0.1, 0.1, bz * 0.7), look.cape, "Fabric"), CF(0, by / 2 + 0.05, 0.25))
			for side = -1, 1, 2 do
				add(BODY, flat(V(0.08, by * 0.7, bz * 0.7), look.cape, "Fabric"), CF(side * (bx / 2 + 0.05), 0.05, 0.25))
			end
		end
		if look.tall then
			add(BODY, skin(V(0.82, 0.95, 0.8), body, "none"), CF(0, by / 2 + 0.3, -bz / 2 + 0.38))
		end
		local headUp = look.tall and 1.05 or 0.42
		setBase(HEAD, CF(0, by / 2 + headUp, -bz / 2 - 0.1))
		local hx, hy, hz = 1.62, 1.42, 1.48
		if look.chunky then
			hx, hy, hz = 1.75, 1.5, 1.55
		end
		add(HEAD, skin(V(hx, hy, hz), headColor), CF(0, 0, 0))
		local faceZ = -hz / 2
		if look.pattern == "mask" then
			add(HEAD, flat(V(hx + 0.02, 0.36, 0.08), look.patternColor or INK), CF(0, 0.16, faceZ - 0.01))
		elseif look.pattern == "panda" then
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.46, 0.5, 0.06), look.patternColor or INK), CF(side * 0.38, 0.14, faceZ - 0.01))
			end
		elseif look.pattern == "marks" then
			add(HEAD, neon(V(0.16, 0.36, 0.06), look.patternColor or INK), CF(0, 0.5, faceZ - 0.02))
		end
		face(HEAD, faceZ, 0.18, 0.38)
		snout(look.snout, faceZ, 0.1)
		ears(look.ears, hy / 2 - 0.05, 0.5)
		headExtras(hy / 2, faceZ)
		if look.headset then
			local bandY = hy / 2 + 0.12
			local cupX = hx / 2 + 0.12
			add(HEAD, flat(V(hx, 0.16, 0.32), INK), CF(0, bandY, 0.18)).Name = "Headband"
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.16, 0.75, 0.32), INK), CF(side * hx / 2, bandY - 0.32, 0.18))
				add(HEAD, flat(V(0.31, 0.68, 0.66), INK), CF(side * cupX, 0.1, 0.18)).Name = "EarCup"
				add(HEAD, neon(V(0.05, 0.40, 0.40), look.headset), CF(side * (cupX + 0.17), 0.1, 0.18))
				add(HEAD, flat(V(0.06, 0.24, 0.24), INK), CF(side * (cupX + 0.20), 0.1, 0.18))
			end
			local start = V(cupX, -0.06, -0.05)
			local tip = V(0.67, -0.32, faceZ - 0.55)
			add(HEAD, flat(V(0.09, 0.09, (tip-start).Magnitude), INK), CFrame.lookAt((start+tip)/2, tip))
			add(HEAD, flat(V(0.28, 0.21, 0.27), INK), CF(tip)).Name = "Mic"
		end
		setBase(TAIL, CF(0, by * 0.2, bz / 2))
		tail(look.tail)
		legsQuad(bx, by, bz, legH)
		wings(look.wings, bx, by, bz)
		spec.height = bodyY + by / 2 + headUp + hy
		spec.length = bz + 1.2
	elseif plan == "hop" then
		local bx, by, bz = 1.55, 1.45, 1.75
		setBase(BODY, CF(0, 0.92, 0))
		add(BODY, skin(V(bx, by, bz), body), CF(0, 0, 0))
		add(BODY, skin(V(bx - 0.5, by - 0.5, 0.2), belly, "none"), CF(0, -0.1, -bz / 2 - 0.05))
		pattern(look.pattern, bx, by, bz)
		if look.bow then
			add(BODY, flat(V(bx + 0.06, 0.18, 0.4), look.bow), CF(0, by / 2 - 0.25, -bz / 2 + 0.3))
			add(BODY, flat(V(0.5, 0.3, 0.12), look.bow), CF(0, by / 2 - 0.2, -bz / 2 - 0.08))
		end
		if look.frog then
			setBase(HEAD, CF(0, by / 2 - 0.15, -0.25))
			add(HEAD, skin(V(1.75, 0.9, 1.55), body), CF(0, 0, 0))
			for side = -1, 1, 2 do
				add(HEAD, skin(V(0.55, 0.5, 0.55), body, "none"), CF(side * 0.52, 0.55, -0.35))
				add(HEAD, flat(V(0.4, 0.4, 0.06), WHITE), CF(side * 0.52, 0.6, -0.64))
				add(HEAD, flat(V(0.22, 0.26, 0.06), INK), CF(side * 0.52, 0.58, -0.68))
				add(HEAD, flat(V(0.24, 0.12, 0.06), CHEEK), CF(side * 0.6, -0.1, -0.79))
			end
			add(HEAD, flat(V(1.1, 0.06, 0.06), INK), CF(0, -0.22, -0.79))
			add(HEAD, skin(V(1.6, 0.2, 1.4), belly, "none"), CF(0, -0.5, 0))
			spec.height = 2.2
		else
			setBase(HEAD, CF(0, by / 2 + 0.38, -bz / 2 + 0.1))
			local hx, hy, hz = 1.5, 1.32, 1.36
			add(HEAD, skin(V(hx, hy, hz), headColor), CF(0, 0, 0))
			local faceZ = -hz / 2
			face(HEAD, faceZ, 0.12, 0.36)
			snout(look.snout, faceZ, 0.05)
			ears(look.ears, hy / 2 - 0.05, 0.45)
			headExtras(hy / 2, faceZ)
			spec.height = 0.92 + by / 2 + 0.38 + hy + 1.2
		end
		setBase(TAIL, CF(0, -0.1, bz / 2))
		tail(look.tail)
		for side = -1, 1, 2 do
			local back = side < 0 and LEG_BL or LEG_BR
			local front = side < 0 and LEG_FL or LEG_FR
			setBase(back, CF(side * (bx / 2 - 0.1), -by / 2 + 0.35, bz / 2 - 0.45))
			add(back, skin(V(0.55, 0.62, 1.05), body, "none"), CF(0, -0.15, 0))
			add(back, skin(V(0.5, 0.18, 0.85), look.paws or belly, "none"), CF(0, -0.55, -0.25))
			setBase(front, CF(side * (bx / 2 - 0.38), -by / 2 + 0.25, -bz / 2 + 0.35))
			add(front, skin(V(0.32, 0.52, 0.32), body, "none"), CF(0, -0.22, 0))
		end
	elseif plan == "biped" then
		local chunky = look.chunky
		local legH = chunky and 0.55 or 0.5
		local bx, by, bz = 1.4, 1.45, 1.1
		if chunky then
			bx, by, bz = 2.0, 1.75, 1.45
		end
		setBase(BODY, CF(0, legH + by / 2, 0))
		add(BODY, skin(V(bx, by, bz), body), CF(0, 0, 0))
		add(BODY, skin(V(bx - 0.5, by - 0.5, 0.18), belly, chunky and "none" or "none"), CF(0, -0.05, -bz / 2 - 0.04))
		pattern(look.pattern, bx, by, bz)
		if look.collar then
			add(BODY, flat(V(bx + 0.06, 0.18, bz + 0.06), look.collar), CF(0, by / 2 - 0.08, 0))
			add(BODY, flat(V(0.3, 0.3, 0.3), look.bell or Color3.fromRGB(255, 210, 60), "Metal"), CF(0, by / 2 - 0.3, -bz / 2 - 0.12))
		end
		setBase(HEAD, CF(0, by / 2 + (chunky and 0.55 or 0.68), 0))
		local hx, hy, hz = 1.55, 1.36, 1.3
		if chunky then
			hx, hy, hz = 1.45, 1.2, 1.25
		end
		add(HEAD, skin(V(hx, hy, hz), headColor), CF(0, 0, 0))
		local faceZ = -hz / 2
		face(HEAD, faceZ, 0.15, 0.36)
		snout(look.snout, faceZ, 0.05)
		ears(look.ears, hy / 2 - 0.05, 0.48)
		headExtras(hy / 2, faceZ)
		setBase(TAIL, CF(0, -by / 2 + 0.3, bz / 2))
		tail(look.tail)
		for side = -1, 1, 2 do
			local leg = side < 0 and LEG_BL or LEG_BR
			local arm = side < 0 and LEG_FL or LEG_FR
			setBase(leg, CF(side * (bx / 2 - 0.35), -by / 2 + 0.05, 0))
			add(leg, skin(V(0.5, legH + 0.05, 0.55), body, "none"), CF(0, -(legH + 0.05) / 2, 0))
			add(leg, skin(V(0.56, 0.18, 0.66), look.paws or belly, "none"), CF(0, -legH, -0.06))
			setBase(arm, CF(side * (bx / 2 + 0.18), by / 2 - 0.3, 0))
			add(arm, skin(V(chunky and 0.55 or 0.36, chunky and 1.1 or 0.85, chunky and 0.55 or 0.36), body, "none"), CF(0, -0.38, 0))
			add(arm, skin(V(chunky and 0.6 or 0.4, 0.26, chunky and 0.6 or 0.4), look.paws or belly, "none"), CF(0, chunky and -0.95 or -0.82, 0))
		end
		spec.height = legH + by + (chunky and 0.55 or 0.68) + hy
		spec.waves = look.paw == true
	elseif plan == "bird" then
		local bx, by, bz = 1.5, 1.75, 1.4
		setBase(BODY, CF(0, 0.38 + by / 2, 0))
		add(BODY, skin(V(bx, by, bz), body), CF(0, 0, 0))
		add(BODY, skin(V(bx - 0.4, by - 0.45, 0.18), belly, "none"), CF(0, -0.12, -bz / 2 - 0.04))
		pattern(look.pattern, bx, by, bz)
		setBase(HEAD, CF(0, by / 2 + 0.42, -0.05))
		local hx, hy, hz = look.tufts and 1.6 or 1.4, 1.05, 1.3
		add(HEAD, skin(V(hx, hy, hz), look.head or body), CF(0, 0, 0))
		local faceZ = -hz / 2
		if look.tufts then
			for side = -1, 1, 2 do
				add(HEAD, flat(V(0.56, 0.56, 0.06), light(body, 0.5)), CF(side * 0.36, 0.06, faceZ - 0.01))
			end
		else
			add(HEAD, flat(V(1.0, 0.7, 0.06), belly), CF(0, -0.05, faceZ - 0.01))
		end
		face(HEAD, faceZ - 0.02, 0.1, 0.36, V(0.26, 0.32, 0.08))
		local beak: Color3 = look.beak or Color3.fromRGB(255, 170, 40)
		add(HEAD, flat(V(0.34, 0.24, 0.34), beak), CF(0, -0.18, faceZ - 0.16))
		add(HEAD, flat(V(0.22, 0.14, 0.18), shade(beak, 0.12)), CF(0, -0.32, faceZ - 0.24))
		if look.tufts then
			ears("tufts", hy / 2 - 0.05, 0.55)
		end
		headExtras(hy / 2, faceZ)
		setBase(TAIL, CF(0, -by / 2 + 0.35, bz / 2))
		if look.crest then
			for i = -1, 1 do
				add(TAIL, neon(V(0.18, 0.12, 1.4 - abs(i) * 0.3), i == 0 and (look.crest :: Color3) or (look.wingColor or accent)), CF(i * 0.22, 0.05, 0.6) * ANG(rad(-25), rad(i * 18), 0))
			end
		else
			add(TAIL, skin(V(0.9, 0.2, 0.6), shade(body, 0.08), "none"), CF(0, 0.05, 0.25) * ANG(rad(-20), 0, 0))
		end
		for side = -1, 1, 2 do
			local foot = side < 0 and LEG_BL or LEG_BR
			setBase(foot, CF(side * 0.38, -by / 2, -0.05))
			add(foot, flat(V(0.18, 0.4, 0.18), look.feet or beak), CF(0, -0.2, 0))
			add(foot, flat(V(0.42, 0.14, 0.56), look.feet or beak), CF(0, -0.36, -0.12))
		end
		wings(look.wings, bx, by, bz)
		spec.height = 0.38 + by + 0.42 + hy
	elseif plan == "lizard" then
		local bx, by, bz = 1.2, 0.72, 2.3
		setBase(BODY, CF(0, 0.62, 0))
		add(BODY, skin(V(bx, by, bz), body), CF(0, 0, 0))
		add(BODY, skin(V(bx - 0.3, 0.2, bz - 0.4), belly, "none"), CF(0, -by / 2 - 0.02, 0))
		pattern(look.pattern, bx, by, bz)
		setBase(HEAD, CF(0, 0.1, -bz / 2 - 0.45))
		local hx, hy, hz = 1.5, 0.82, 1.05
		add(HEAD, skin(V(hx, hy, hz), body), CF(0, 0, 0))
		local faceZ = -hz / 2
		for side = -1, 1, 2 do
			if look.eyes then
				add(HEAD, neon(V(0.24, 0.26, 0.08), look.eyes), CF(side * 0.42, 0.12, faceZ - 0.02))
			else
				add(HEAD, flat(V(0.24, 0.28, 0.08), INK), CF(side * 0.42, 0.12, faceZ - 0.02))
				add(HEAD, flat(V(0.08, 0.08, 0.06), WHITE), CF(side * 0.42 - 0.05, 0.2, faceZ - 0.06))
			end
			add(HEAD, flat(V(0.22, 0.1, 0.06), CHEEK), CF(side * 0.58, -0.16, faceZ - 0.02))
			if look.gills then
				for i = -1, 1 do
					add(HEAD, neon(V(0.1, 0.5, 0.12), look.gills), CF(side * (hx / 2 + 0.05), 0.05 + i * 0.22, 0.15) * ANG(rad(i * 20), 0, rad(-side * (50 + i * 10))) * CF(0, 0.25, 0))
				end
			end
		end
		add(HEAD, flat(V(0.7, 0.06, 0.05), INK), CF(0, -0.2, faceZ - 0.02))
		setBase(TAIL, CF(0, 0, bz / 2))
		tail(look.tail)
		for i, legSpec in ipairs({{LEG_FL, -1, -1}, {LEG_FR, 1, -1}, {LEG_BL, -1, 1}, {LEG_BR, 1, 1}}) do
			local node, side, fb = legSpec[1], legSpec[2], legSpec[3]
			setBase(node, CF(side * (bx / 2), -0.1, fb * (bz / 2 - 0.35)))
			add(node, skin(V(0.42, 0.26, 0.3), body, "none"), CF(side * 0.2, 0, 0))
			add(node, skin(V(0.26, 0.42, 0.28), body, "none"), CF(side * 0.38, -0.25, 0))
		end
		spec.height = 1.5
	elseif plan == "whale" then
		local small = look.small
		local bx, by, bz = 2.2, 1.7, 3.0
		if small then
			bx, by, bz = 1.5, 1.2, 2.3
		end
		setBase(BODY, CF(0, by / 2 + 0.2, 0))
		add(BODY, skin(V(bx, by, bz), body), CF(0, 0, 0))
		add(BODY, skin(V(bx - 0.3, 0.3, bz - 0.3), belly, "none"), CF(0, -by / 2 + 0.05, -0.05))
		add(BODY, skin(V(bx - 0.4, by - 0.35, 0.4), body), CF(0, 0, bz / 2 + 0.15))
		pattern(look.pattern, bx, by, bz)
		setBase(HEAD, CF(0, 0, -bz / 2))
		local faceZ = -0.12
		add(HEAD, skin(V(bx - 0.2, by - 0.15, 0.3), body, "none"), CF(0, 0, 0))
		face(HEAD, faceZ, 0.15, small and 0.4 or 0.55)
		snout(look.snout, faceZ, 0)
		setBase(TAIL, CF(0, 0.05, bz / 2 + 0.3))
		add(TAIL, skin(V(0.6, 0.5, 0.8), body, "none"), CF(0, 0, 0.35))
		add(TAIL, skin(V(small and 1.3 or 1.9, 0.18, 0.6), look.fins or shade(body, 0.12), "none"), CF(0, 0.05, 0.85))
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			setBase(node, CF(side * (bx / 2), -by / 4, -bz / 6) * ANG(0, 0, rad(-side * 25)))
			add(node, skin(V(0.9, 0.16, 0.5), look.fins or shade(body, 0.12), "none"), CF(side * 0.42, 0, 0))
		end
		spec.height = by + 0.4
	elseif plan == "chest" then
		local trim: Color3 = look.trim or Color3.fromRGB(255, 200, 40)
		setBase(BODY, CF(0, 0.75, 0))
		add(BODY, skin(V(1.9, 1.0, 1.35), body, "none"), CF(0, 0, 0))
		for _, x in ipairs({-0.7, 0.7}) do
			add(BODY, flat(V(0.16, 1.04, 1.39), trim, "Metal"), CF(x, 0, 0))
		end
		add(BODY, flat(V(1.6, 0.14, 1.1), Color3.fromRGB(40, 16, 24)), CF(0, 0.5, 0))
		for i = -2, 2 do
			add(BODY, flat(V(0.16, 0.18, 0.12), WHITE), CF(i * 0.32, 0.45, -0.58))
		end
		add(BODY, flat(V(0.5, 0.08, 0.8), look.tongue or CHEEK), CF(0, 0.52, -0.55) * ANG(rad(18), 0, 0))
		setBase(HEAD, CF(0, 0.5, 0.68))
		add(HEAD, skin(V(1.95, 0.5, 1.4), body, "top"), CF(0, 0.25, -0.68))
		for _, x in ipairs({-0.7, 0.7}) do
			add(HEAD, flat(V(0.16, 0.54, 1.44), trim, "Metal"), CF(x, 0.25, -0.68))
		end
		add(HEAD, flat(V(0.36, 0.34, 0.12), trim, "Metal"), CF(0, 0.05, -1.42))
		for side = -1, 1, 2 do
			add(HEAD, flat(V(0.3, 0.3, 0.08), WHITE), CF(side * 0.42, 0.28, -1.41))
			add(HEAD, flat(V(0.16, 0.2, 0.06), INK), CF(side * 0.42, 0.26, -1.45))
			local foot = side < 0 and LEG_BL or LEG_BR
			setBase(foot, CF(side * 0.6, -0.5, 0))
			add(foot, flat(V(0.4, 0.3, 0.5), trim, "Metal"), CF(0, -0.12, 0))
		end
		spec.height = 2.0
	end

	-- Leuchten und Partikel (nicht in Icons)
	local bodyPart = nil
	for _, entry in ipairs(entries) do
		if entry.node == BODY then
			bodyPart = entry.part
			break
		end
	end
	if bodyPart then
		bodyPart.Name = "Body"
		if not icon and look.glow and not opts.noLight then
			local glow = Instance.new("PointLight")
			glow.Color = look.glow
			glow.Brightness = 0.9
			glow.Range = 7 * s
			glow.Shadows = false
			glow.Parent = bodyPart
		end
		if not icon and look.aura and opts.effects ~= false then
			addAura(bodyPart, look.aura, look.auraColor or look.glow or WHITE, s)
		end
	end
	model.PrimaryPart = bodyPart

	local rig: Rig = {
		id = def.id, def = def, model = model, parts = parts, entries = entries, base = base,
		scale = s, height = spec.height * s, plan = plan, move = def.move, waves = spec.waves,
		cframes = table.create(#parts, CFrame.identity), nodes = table.create(NODE_COUNT, CFrame.identity),
	}
	return rig
end

-- Oeffentliche API ----------------------------------------------------------------------------
-- opts: scale, icon (keine Lichter/Partikel), effects = false (keine Partikel)
function PetBuilder.build(petId: any, opts: any?): Rig
	local def = if type(petId) == "table" then petId else (PetData.get(petId) or PetData.List[1])
	return build(def, opts or {})
end

function PetBuilder.newPose(): {CFrame}
	return table.create(NODE_COUNT, CFrame.identity)
end

-- Rechnet die Welt-CFrames aller Teile aus (root = Boden unter dem Pet, Blick nach -Z)
function PetBuilder.solve(rig: Rig, root: CFrame, pose: {CFrame}?)
	local nodes = rig.nodes
	local base = rig.base
	nodes[ROOT] = root * (pose and pose[ROOT] or CFrame.identity)
	for node = 2, NODE_COUNT do
		local parentCF = nodes[PARENT[node]]
		nodes[node] = parentCF * base[node] * (pose and pose[node] or CFrame.identity)
	end
	local cframes = rig.cframes
	for index, entry in ipairs(rig.entries) do
		cframes[index] = nodes[entry.node] * entry.offset
	end
end

function PetBuilder.apply(rig: Rig)
	workspace:BulkMoveTo(rig.parts, rig.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Fuer Viewports und statische Modelle: Teile direkt setzen (auch ausserhalb von workspace)
function PetBuilder.place(rig: Rig, root: CFrame, pose: {CFrame}?)
	PetBuilder.solve(rig, root, pose)
	if rig.model:IsDescendantOf(workspace) then
		PetBuilder.apply(rig)
	else
		for index, part in ipairs(rig.parts) do
			part.CFrame = rig.cframes[index]
		end
	end
end

-- Pose aus Zeit t, Tempo (0..1) und Zustand. Rueckgabe: Pose + Hoehe ueber dem Boden.
-- Gemeinsam fuer folgende Pets, Fenster-Vorschauen und die Enthuellung beim Knacken.
function PetBuilder.pose(rig: Rig, pose: {CFrame}, t: number, speed: number, seed: number?): number
	local move = rig.move
	local s = rig.scale
	local phase = t + (seed or 0)
	local moving = speed > 0.05
	local lift = 0
	for i = 1, NODE_COUNT do
		pose[i] = CFrame.identity
	end
	local wag = sin(phase * (moving and 13 or 4)) * (moving and 0.5 or 0.3)
	pose[TAIL] = ANG(0, wag, 0)
	local look = sin(phase * 0.6) * 0.25 + sin(phase * 1.7) * 0.06
	pose[HEAD] = ANG(sin(phase * 2.2) * 0.04, moving and 0 or look, moving and 0 or sin(phase * 0.9) * 0.08)
	local twitch = math.max(0, sin(phase * 3.1)) ^ 12 * 0.5
	pose[EAR_L] = ANG(0, 0, twitch)
	pose[EAR_R] = ANG(0, 0, -twitch * 0.6)

	if move == "walk" or move == "waddle" then
		local cycle = phase * (move == "waddle" and 9 or 11)
		local swing = moving and sin(cycle) * 0.65 * speed or 0
		pose[LEG_FL] = ANG(swing, 0, 0)
		pose[LEG_BR] = ANG(swing, 0, 0)
		pose[LEG_FR] = ANG(-swing, 0, 0)
		pose[LEG_BL] = ANG(-swing, 0, 0)
		if rig.plan == "biped" or rig.plan == "bird" then
			-- Arme schwingen gegenlaeufig, Koerper wackelt seitlich
			pose[LEG_FL] = ANG(-swing * 0.7, 0, 0)
			pose[LEG_FR] = ANG(swing * 0.7, 0, 0)
			pose[BODY] = ANG(0, 0, moving and sin(cycle) * 0.12 or 0) * CF(0, abs(sin(cycle)) * 0.08 * s, 0)
		else
			pose[BODY] = CF(0, moving and abs(sin(cycle)) * 0.1 * s or sin(phase * 2) * 0.03 * s, 0)
		end
		if rig.waves then
			pose[LEG_FR] = ANG(rad(-160) + sin(phase * 6) * 0.35, 0, 0)
		end
		if rig.plan == "bird" then
			flapWings(pose, sin(phase * (moving and 10 or 2)) * (moving and 0.35 or 0.08))
		end
		if rig.plan == "quad" and (rig.def.look.wings) then
	flapWings(pose, moving and sin(phase * 8) * 0.2 or sin(phase * 1.5) * 0.05)
end
	elseif move == "hop" then
		local cycle = (phase * (moving and 2.6 or 0.6)) % 1
		local airborne = moving or (cycle < 0.35)
		local arc = airborne and sin(math.min(1, cycle / (moving and 1 or 0.35)) * math.pi) or 0
		lift = arc * (moving and 1.0 or 0.35) * s
		local stretch = arc * 0.7
		pose[LEG_BL] = ANG(stretch, 0, 0)
		pose[LEG_BR] = ANG(stretch, 0, 0)
		pose[LEG_FL] = ANG(-stretch * 0.6, 0, 0)
		pose[LEG_FR] = ANG(-stretch * 0.6, 0, 0)
		pose[BODY] = ANG(-arc * 0.18, 0, 0)
		if rig.plan == "chest" then
			pose[HEAD] = ANG(-arc * 0.6 - math.max(0, sin(phase * 1.3)) ^ 8 * 0.4, 0, 0)
		end
	elseif move == "fly" then
		local flap = sin(phase * (moving and 11 or 7))
		lift = (2.3 + sin(phase * 2) * 0.25) * s
		-- Abschlag kraeftiger als Aufschlag, wirkt natuerlicher
		local stroke = flap * 0.7 + 0.25
		flapWings(pose, stroke)
		pose[BODY] = ANG(moving and -0.18 or sin(phase * 2) * 0.05, 0, 0)
		local dangle = rad(35)
		pose[LEG_FL] = ANG(dangle + sin(phase * 3) * 0.1, 0, 0)
		pose[LEG_FR] = ANG(dangle - sin(phase * 3) * 0.1, 0, 0)
		pose[LEG_BL] = ANG(dangle, 0, 0)
		pose[LEG_BR] = ANG(dangle, 0, 0)
		pose[TAIL] = ANG(sin(phase * 3) * 0.15, wag * 0.4, 0)
	elseif move == "float" then
		lift = (1.5 + sin(phase * 1.6) * 0.28) * s
		pose[BODY] = ANG(moving and -0.1 or 0, 0, sin(phase * 1.1) * 0.07)
		local tuck = rad(40)
		pose[LEG_FL] = ANG(tuck, 0, 0)
		pose[LEG_FR] = ANG(tuck, 0, 0)
		pose[LEG_BL] = ANG(-tuck, 0, 0)
		pose[LEG_BR] = ANG(-tuck, 0, 0)
		pose[TAIL] = ANG(sin(phase * 1.4) * 0.2, sin(phase * 1.1) * 0.35, 0)
		flapWings(pose, sin(phase * 2) * 0.3)
	elseif move == "slither" then
		local cycle = phase * (moving and 9 or 2)
		pose[TAIL] = ANG(0, sin(cycle) * (moving and 0.6 or 0.25), 0)
		pose[BODY] = ANG(0, sin(cycle + 1) * (moving and 0.12 or 0.04), 0)
		pose[HEAD] = ANG(0, -sin(cycle + 1) * 0.15, 0)
		local paddle = moving and sin(cycle) * 0.7 or 0
		pose[LEG_FL] = ANG(0, paddle, 0)
		pose[LEG_BR] = ANG(0, paddle, 0)
		pose[LEG_FR] = ANG(0, -paddle, 0)
		pose[LEG_BL] = ANG(0, -paddle, 0)
	end
	return lift
end

-- Einfarbige Silhouette (Pet-Index: noch nicht gefunden)
function PetBuilder.silhouette(rig: Rig, color: Color3?)
	for _, part in ipairs(rig.parts) do
		part.Color = color or Color3.fromRGB(40, 42, 56)
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0
		part.Reflectance = 0
	end
	for _, d in ipairs(rig.model:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
end

return PetBuilder
