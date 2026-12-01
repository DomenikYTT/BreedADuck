--!strict
-- Baut eine animierbare Noppen-Ente im Kloetzchen-Stil.
-- Die Teile haengen an "Knoten" (Koerper, Kopf, Fluegel ...). solve() rechnet aus einer
-- Pose alle Teil-CFrames aus, damit viele Enten per BulkMoveTo guenstig animiert werden.
local DuckData = require(script.Parent.Parent.Shared.DuckData)
local PartKit = require(script.Parent.PartKit)
local MutationData = require(script.Parent.Parent.Shared.MutationData)
local MutationBuilder = require(script.Parent.MutationBuilder)

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local DuckBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad

-- Knoten-Indizes
local ROOT, BODY, HEAD, BEAK, WING_L, WING_R, TAIL, FOOT_L, FOOT_R, SPIN = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
local NODE_COUNT = 10

-- Z-Fighting-Korrekturen je Bauplan (Teil-Index -> Groesse/Versatz), einmal berechnet
local SEPARATION_FIXES: {[string]: {any}} = {}

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local AURA_TEXTURE = {
	fire = "rbxasset://textures/particles/fire_main.dds",
	void = "rbxasset://textures/particles/smoke_main.dds",
}

local INK = Color3.fromRGB(26, 24, 34)
local WHITE = Color3.fromRGB(255, 255, 255)
local CHEEK = Color3.fromRGB(255, 140, 150)

local function addAura(part: BasePart, kind: string, color: Color3, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Texture = AURA_TEXTURE[kind] or SPARKLES
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.7
	emitter.Speed = NumberRange.new(0.6, 1.8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Rate = 6
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.5 * size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0.05)
	if kind == "fire" then
		emitter.Acceleration = V(0, 5, 0)
		emitter.Rate = 10
	elseif kind == "snow" then
		emitter.Acceleration = V(0, -2, 0)
	elseif kind == "bubble" then
		emitter.Acceleration = V(0, 3, 0)
		emitter.Rate = 4
	elseif kind == "spark" then
		emitter.Speed = NumberRange.new(3, 6)
		emitter.Lifetime = NumberRange.new(0.2, 0.4)
		emitter.Rate = 7
	elseif kind == "void" then
		emitter.LightEmission = 0.2
		emitter.Acceleration = V(0, 1.5, 0)
	elseif kind == "stars" then
		emitter.Speed = NumberRange.new(0.2, 0.8)
		emitter.Lifetime = NumberRange.new(1.2, 2.2)
		emitter.Rate = 9
	elseif kind == "sugar" then
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 170, 206)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 236, 255)),
		})
		emitter.Speed = NumberRange.new(0.2, 0.7)
		emitter.Lifetime = NumberRange.new(1.5, 2.6)
		emitter.Acceleration = V(0, -1.2, 0)
		emitter.Rate = 12
		emitter.LightEmission = 0.5
	end
	emitter.Parent = part
end

type Rig = any

-- Teil-Fabriken (ohne Position, die setzt add) -------------------------------------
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

local function neon(size: Vector3, color: Color3): Part
	return piece(size, color, "none", "Neon")
end


-- Hilfen fuer Demon-Teile: Balken zwischen zwei Punkten und Bezier-Kurven
local UP_Z, UP_X = V(0, 0, 1), V(1, 0, 0)

local function seg(add, node: number, a: Vector3, b: Vector3, w: number, depth: number, color: Color3, material: any?, up: Vector3?)
	local len = (b - a).Magnitude
	if len < 0.001 then
		return
	end
	add(node, piece(V(w, depth, len), color, "none", material or "SmoothPlastic"), CFrame.lookAt((a + b) / 2, b, up or UP_Z))
end

local function bez(p: {Vector3}, t: number): Vector3
	local u = 1 - t
	return p[1] * (u * u * u) + p[2] * (3 * u * u * t) + p[3] * (3 * u * t * t) + p[4] * (t * t * t)
end

-- Gebogenes Teil aus n Balken, Breite laeuft von w0 nach w1
local function curve(add, node: number, p: {Vector3}, o: any)
	local n: number = o.n
	local prev = bez(p, 0)
	for i = 1, n do
		local nxt = bez(p, i / n)
		local d = nxt - prev
		local w = o.w0 + (o.w1 - o.w0) * ((i - 0.5) / n)
		local hot = o.glowFrom ~= nil and i >= o.glowFrom
		seg(add, node, prev - d * 0.07, nxt + d * 0.07, w, w * 0.9, hot and o.glow or o.color, hot and "Neon" or o.material, o.up)
		if o.ringEvery and i % o.ringEvery == 0 and i < n then
			seg(add, node, prev + d * 0.5, prev + d * 0.7, w * 1.18, w * 1.1, o.glow, "Neon", o.up)
		end
		prev = nxt
	end
end

local UP_Y = V(0, 1, 0)

-- Linienzug aus Neon-Balken (Ecken werden ueberlappt, damit keine Luecken entstehen)
local function trace(add, node: number, pts: {Vector3}, w: number, color: Color3, up: Vector3)
	for i = 1, #pts - 1 do
		local d = (pts[i + 1] - pts[i]).Unit * (w * 0.5)
		seg(add, node, pts[i] - d, pts[i + 1] + d, w, w * 0.7, color, "Neon", up)
	end
end

-- Wandelt {a, b}-Paare in Punkte um, z. B. fuer Linien auf einer Seitenflaeche
local function mapPts(list: {{number}}, fn: (number, number) -> Vector3): {Vector3}
	local result = {}
	for _, p in ipairs(list) do
		table.insert(result, fn(p[1], p[2]))
	end
	return result
end



-- Geisterfeuer: Stapel aus Neon-Bloecken, wird nach oben schmaler und neigt sich (lean)
local SP_MINT = Color3.fromRGB(96, 236, 200)
local SP_LIGHT = Color3.fromRGB(206, 252, 178)
local SP_BLUE = Color3.fromRGB(70, 190, 236)

local function flame(add, node: number, base: CFrame, h: number, w: number, c1: Color3, c2: Color3, lean: number?)
	local n = 4
	local drift = lean or 0
	for i = 0, n - 1 do
		local t = i / n
		local bw = w * (1 - t * 0.78)
		local bh = h / n * 1.2
		add(node, neon(V(bw, bh, bw * 0.75), c1:Lerp(c2, t)), base * CF(drift * t * t * h, h * t + bh / 2, 0))
	end
	-- kleine Spitze, die zur Seite kippt
	local sign = drift >= 0 and 1 or -1
	add(node, neon(V(w * 0.28, w * 0.34, w * 0.2), c2), base * CF(drift * h * 1.05 + sign * w * 0.2, h * 1.02, 0))
end


-- Kristallfeuer: Farben, Flamme, Edelstein, Kristall-Splitter
local AZ_CYAN = Color3.fromRGB(70, 225, 255)
local AZ_LIGHT = Color3.fromRGB(190, 248, 255)
local AZ_DEEP = Color3.fromRGB(22, 58, 168)
local AZ_MID = Color3.fromRGB(40, 118, 230)
local AZ_GOLD = Color3.fromRGB(255, 184, 36)

-- Flamme: Stapel aus Neon-Bloecken, wird nach oben schmaler, Spitze kippt (lean) zur Seite
local function flame(add, node: number, base: CFrame, h: number, w: number, c1: Color3, c2: Color3, lean: number?)
	local n = 3
	local drift = lean or 0
	for i = 0, n - 1 do
		local t = i / n
		local bw = w * (1 - t * 0.78)
		local bh = h / n * 1.2
		add(node, neon(V(bw, bh, bw * 0.75), c1:Lerp(c2, t)), base * CF(drift * t * t * h, h * t + bh / 2, 0))
	end
	-- geschwungene Spitze: zwei kleine Bloecke, die nach aussen kippen
	local sign = drift >= 0 and 1 or -1
	local tx = drift * h
	add(node, neon(V(w * 0.3, w * 0.36, w * 0.2), c2), base * CF(tx + sign * w * 0.18, h * 1.0, 0))
	add(node, neon(V(w * 0.2, w * 0.24, w * 0.16), c2), base * CF(tx + sign * w * 0.5, h * 1.08, 0))
end

-- Goldener Edelstein (flache Raute, duenn in Z)
local function gem(add, node: number, cf: CFrame, k: number)
	add(node, neon(V(k * 0.7, k * 1.3, k * 0.5), AZ_GOLD), cf * CFrame.Angles(0, 0, rad(20)))
end

-- Kristall-Splitter: Glas-Block mit leuchtender Spitze
local function shard(add, node: number, cf: CFrame, h: number, w: number, color: Color3)
	add(node, piece(V(w, h * 0.7, w), color, "none", "Glass"), cf * CF(0, h * 0.35, 0) * CFrame.Angles(0, rad(45), 0))
	add(node, neon(V(w * 0.5, h * 0.4, w * 0.5), AZ_CYAN), cf * CF(0, h * 0.88, 0) * CFrame.Angles(0, rad(45), 0))
end


local HATS = {}



-- Kristallkamm: blaue Kappe, Splitter-Kamm mit Gold, goldene Augen-Glanzlichter, Feuer
function HATS.azurecrest(add, color: Color3)
	local gold = AZ_GOLD

	-- Kappe, Stirnband, Hinterkopf
	add(HEAD, piece(V(2.1, 0.5, 2.1), color, "none", "Glass"), CF(0, 1.2, 0))
	add(HEAD, piece(V(2.06, 0.45, 0.1), color, "none", "Glass"), CF(0, 0.85, -1.04))
	add(HEAD, piece(V(2.06, 1.6, 0.1), color, "none", "Glass"), CF(0, 0.3, 1.04))

	-- Stirn-Winkel (zeigt nach unten zur Schnabelmitte)
	for side = -1, 1, 2 do
		add(HEAD, neon(V(0.9, 0.14, 0.06), AZ_MID:Lerp(AZ_CYAN, 0.4)), CF(side * 0.42, 0.74, -1.07) * CFrame.Angles(0, 0, rad(side * 22)))
	end

	-- helles Gesichtsfeld unter den Augen
	add(HEAD, piece(V(1.8, 0.75, 0.06), AZ_CYAN:Lerp(AZ_LIGHT, 0.35), "none", "SmoothPlastic"), CF(0, -0.55, -1.03))

	-- goldene Pixel-Glanzlichter in den Augen (X-Muster)
	for side = -1, 1, 2 do
		for _, p in ipairs({{0, 0.28}, {-0.14, 0.42}, {0.14, 0.42}, {-0.14, 0.14}, {0.14, 0.14}}) do
			add(HEAD, neon(V(0.1, 0.1, 0.05), p[1] == 0 and AZ_LIGHT or gold), CF(side * 0.5 + p[1], p[2], -1.17))
		end
	end

	-- Kristallkamm: {x, z, Neigung zur Seite, Neigung nach hinten, Hoehe, Breite, Farbe}
	local specs = {
		{0, 0.0, 0, 0, 1.6, 0.6, AZ_MID},
		{-0.6, 0.0, 26, 0, 1.2, 0.5, AZ_DEEP},
		{0.6, 0.0, -26, 0, 1.2, 0.5, AZ_DEEP},
		{-0.3, 0.6, 12, 22, 1.3, 0.45, AZ_DEEP},
		{0.3, 0.6, -12, 22, 1.3, 0.45, AZ_MID},
		{0, -0.55, 0, -22, 0.9, 0.4, AZ_MID},
	}
	for _, s in ipairs(specs) do
		shard(add, HEAD, CF(s[1], 1.4, s[2]) * CFrame.Angles(rad(s[4]), 0, rad(s[3])), s[5], s[6], s[7])
	end

	-- Edelsteine im Kamm und an den Wangen
	gem(add, HEAD, CF(0, 1.62, -0.78), 0.4)
	gem(add, HEAD, CF(-0.72, 1.55, -0.3), 0.32)
	gem(add, HEAD, CF(0.72, 1.55, -0.3), 0.32)
	for side = -1, 1, 2 do
		gem(add, HEAD, CF(side * 1.06, 0.7, -0.3) * CFrame.Angles(0, rad(90), 0), 0.34)
	end

	-- Feuer hinter dem Kamm
	flame(add, HEAD, CF(-0.6, 1.5, 0.5), 1.8, 0.7, AZ_CYAN, AZ_LIGHT, -0.25)
	flame(add, HEAD, CF(0.6, 1.5, 0.5), 1.9, 0.7, AZ_CYAN, AZ_LIGHT, 0.25)
	flame(add, HEAD, CF(0, 1.5, 0.95), 2.2, 0.8, AZ_CYAN, AZ_MID, 0.1)

	-- Feuer seitlich am Kopf
	for side = -1, 1, 2 do
		flame(add, HEAD, CF(side * 1.05, 0.7, 0.1) * CFrame.Angles(0, 0, rad(-side * 35)), 1.6, 0.5, AZ_CYAN, AZ_LIGHT, side * 0.15)
		flame(add, HEAD, CF(side * 1.05, -0.2, 0.5) * CFrame.Angles(0, 0, rad(-side * 70)), 1.2, 0.4, AZ_CYAN, AZ_MID, side * 0.15)
	end
end




function HATS.flower(add, color: Color3)
	local center = CF(0.5, 1.28, -0.25) * CFrame.Angles(0, 0, rad(-14))
	for i = 0, 3 do
		local a = i * math.pi / 2
		add(HEAD, piece(V(0.36, 0.22, 0.36), color), center * CF(math.cos(a) * 0.34, 0, math.sin(a) * 0.34))
	end
	add(HEAD, piece(V(0.36, 0.3, 0.36), Color3.fromRGB(255, 226, 90)), center * CF(0, 0.05, 0))
end

function HATS.clover(add, color: Color3)
	add(HEAD, piece(V(0.16, 0.7, 0.16), color:Lerp(INK, 0.2)), CF(0, 1.45, 0))
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		add(HEAD, piece(V(0.5, 0.16, 0.5), color), CF(math.cos(a) * 0.3, 1.82, math.sin(a) * 0.3) * CFrame.Angles(0, a + rad(45), 0))
	end
end


-- Schoko-Kopf: erhabene Tafel-Quadrate, weisse Zickzack-Glasur, Zuckerherz, Streusel
function HATS.chocotop(add, color: Color3)
	local light = color:Lerp(WHITE, 0.14)
	local cream = Color3.fromRGB(255, 240, 214)
	local pink = Color3.fromRGB(255, 120, 170)
	local sprinkle = {pink, Color3.fromRGB(150, 230, 200), Color3.fromRGB(255, 226, 110), WHITE}

	-- Quadrate oben
	for ix = -1, 1, 2 do
		for iz = -1, 1, 2 do
			add(HEAD, piece(V(0.9, 0.16, 0.9), color, "none", "SmoothPlastic"), CF(ix * 0.5, 1.17, iz * 0.5))
			add(HEAD, piece(V(0.6, 0.1, 0.6), light, "none", "SmoothPlastic"), CF(ix * 0.5, 1.3, iz * 0.5))
		end
	end

	-- Quadrate an den Seiten und hinten
	for side = -1, 1, 2 do
		for _, z in ipairs({-0.4, 0.5}) do
			for _, y in ipairs({0.45, -0.45}) do
				add(HEAD, piece(V(0.14, 0.8, 0.8), color, "none", "SmoothPlastic"), CF(side * 1.03, y, z))
				add(HEAD, piece(V(0.1, 0.5, 0.5), light, "none", "SmoothPlastic"), CF(side * 1.09, y, z))
			end
		end
		for _, y in ipairs({0.4, -0.4}) do
			add(HEAD, piece(V(0.8, 0.8, 0.14), color, "none", "SmoothPlastic"), CF(side * 0.5, y, 1.03))
			add(HEAD, piece(V(0.5, 0.5, 0.1), light, "none", "SmoothPlastic"), CF(side * 0.5, y, 1.09))
		end
	end

	-- weisse Schoko-Glasur im Zickzack
	for i = 0, 3 do
		add(HEAD, piece(V(0.14, 0.06, 0.6), cream, "none", "SmoothPlastic"), CF(-0.74 + i * 0.49, 1.37, 0) * CFrame.Angles(0, rad(i % 2 == 0 and 55 or -55), 0))
	end

	-- Zuckerherz, schraeg in der Tafel steckend
	local heart = CF(0, 1.66, 0.1) * CFrame.Angles(0, 0, rad(-12))
	add(HEAD, piece(V(0.34, 0.34, 0.14), pink, "none", "SmoothPlastic"), heart * CF(-0.17, 0.12, 0))
	add(HEAD, piece(V(0.34, 0.34, 0.14), pink, "none", "SmoothPlastic"), heart * CF(0.17, 0.12, 0))
	add(HEAD, piece(V(0.34, 0.34, 0.14), pink, "none", "SmoothPlastic"), heart * CF(0, -0.1, 0) * CFrame.Angles(0, 0, rad(45)))

	-- Streusel
	for i, p in ipairs({{-0.6, 0.7}, {0.7, 0.5}, {-0.3, -0.6}, {0.4, -0.7}, {0.9, -0.1}, {-0.9, 0.0}}) do
		add(HEAD, piece(V(0.22, 0.07, 0.09), sprinkle[(i - 1) % 4 + 1], "none", "SmoothPlastic"), CF(p[1], 1.4, p[2]) * CFrame.Angles(0, rad(i * 37), 0))
	end
end


function HATS.sailor(add, color: Color3)
	add(HEAD, piece(V(2.4, 0.2, 2.4), color), CF(0, 1.2, 0))
	add(HEAD, piece(V(1.6, 0.7, 1.6), color, "top"), CF(0, 1.62, 0))
	add(HEAD, piece(V(1.66, 0.22, 1.66), Color3.fromRGB(56, 104, 196)), CF(0, 1.42, 0))
end

function HATS.fedora(add, color: Color3)
	-- breite Krempe, hohe Krone mit Delle oben, helleres Hutband
	add(HEAD, piece(V(2.7, 0.14, 2.7), color), CF(0, 1.18, 0))
	add(HEAD, piece(V(1.8, 0.85, 1.8), color, "none", "SmoothPlastic"), CF(0, 1.65, 0))
	add(HEAD, piece(V(1.86, 0.2, 1.86), color:Lerp(WHITE, 0.14), "none", "SmoothPlastic"), CF(0, 1.36, 0))
	add(HEAD, piece(V(1.3, 0.12, 0.7), color:Lerp(INK, 0.4), "none", "SmoothPlastic"), CF(0, 2.04, 0))
end

function HATS.ketchup(add, color: Color3)
	-- Deckel einer Ketchup-Quetschflasche: Ring, Kappe, Spitze mit rotem Tropfen, kleines Tomatenblatt
	local red = Color3.fromRGB(206, 30, 26)
	add(HEAD, piece(V(1.9, 0.3, 1.9), color, "none", "SmoothPlastic"), CF(0, 1.25, 0))
	add(HEAD, piece(V(1.4, 0.45, 1.4), color, "none", "SmoothPlastic"), CF(0, 1.6, 0))
	add(HEAD, piece(V(0.7, 0.4, 0.7), color:Lerp(INK, 0.06), "none", "SmoothPlastic"), CF(0, 2.0, 0))
	add(HEAD, piece(V(0.34, 0.4, 0.34), color, "none", "SmoothPlastic"), CF(0, 2.36, 0))
	add(HEAD, piece(V(0.24, 0.24, 0.24), red, "none", "Glass"), CF(0, 2.62, 0))
	add(HEAD, piece(V(0.5, 0.1, 0.24), Color3.fromRGB(70, 160, 60)), CF(0.5, 1.88, 0.2) * CFrame.Angles(0, rad(30), rad(-20)))
end

function HATS.hood(add, color: Color3)
	-- Gemuetliche Kapuze: gepolsterte Oberseite, Naht, heller Gesichtsrand rundherum, Kordeln mit Enden
	local rim = color:Lerp(WHITE, 0.4)
	local seam = color:Lerp(INK, 0.2)
	add(HEAD, piece(V(2.36, 0.36, 2.3), color, "none", "Fabric"), CF(0, 1.25, 0.08))
	add(HEAD, piece(V(1.9, 0.3, 1.8), color, "none", "Fabric"), CF(0, 1.55, 0.2))
	add(HEAD, piece(V(0.12, 0.34, 2.0), seam, "none", "Fabric"), CF(0, 1.58, 0.2))
	add(HEAD, piece(V(2.36, 2.1, 0.32), color, "none", "Fabric"), CF(0, 0.15, 1.18))
	add(HEAD, piece(V(1.2, 0.5, 0.3), seam, "none", "Fabric"), CF(0, -0.75, 1.2))
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.22, 2.0, 2.0), color, "none", "Fabric"), CF(side * 1.12, 0.2, 0.18))
		add(HEAD, piece(V(0.26, 2.0, 0.14), rim, "none", "Fabric"), CF(side * 1.12, 0.2, -0.86))
		add(HEAD, piece(V(0.08, 0.6, 0.08), WHITE, "none", "SmoothPlastic"), CF(side * 0.42, -1.15, -0.98))
		add(HEAD, piece(V(0.16, 0.16, 0.16), rim, "none", "SmoothPlastic"), CF(side * 0.42, -1.48, -0.98))
	end
	add(HEAD, piece(V(2.5, 0.16, 0.16), rim, "none", "Fabric"), CF(0, 1.36, -0.86))
end

-- Snorlax-Kapuze: dunkle Kapuze mit zwei Ohren, cremefarbene Stirn mit Schlaf-Strichen
function HATS.snorhood(add, color: Color3)
	local cream = Color3.fromRGB(247, 226, 170)
	local dark = color:Lerp(INK, 0.25)
	-- Oberseite, Ruecken, Seiten
	add(HEAD, piece(V(2.36, 0.5, 2.4), color, "none", "Fabric"), CF(0, 1.3, 0.05))
	add(HEAD, piece(V(2.36, 2.1, 0.32), color, "none", "Fabric"), CF(0, 0.15, 1.18))
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.3, 2.0, 2.2), color, "none", "Fabric"), CF(side * 1.15, 0.2, 0.1))
		-- cremefarbener Rand vorne an den Seiten
		add(HEAD, piece(V(0.3, 1.5, 0.16), cream, "none", "Fabric"), CF(side * 1.15, 0.2, -1.08))
		-- Ohren: Block mit Stufe
		add(HEAD, piece(V(0.8, 0.9, 0.8), color, "none", "Fabric"), CF(side * 0.95, 1.8, 0.05))
		add(HEAD, piece(V(0.6, 0.45, 0.6), dark, "none", "Fabric"), CF(side * 0.98, 2.4, 0.05))
		-- Schlaf-Striche auf der Stirn
		add(HEAD, piece(V(0.7, 0.1, 0.06), INK, "none", "SmoothPlastic"), CF(side * 0.5, 0.88, -1.27) * CFrame.Angles(0, 0, rad(side * 3)))
	end
	-- cremefarbene Stirn
	add(HEAD, piece(V(2.0, 0.5, 0.16), cream, "none", "Fabric"), CF(0, 0.88, -1.16))
end

function HATS.dino(add, color: Color3)
	-- Dino-Kapuze: Oberkiefer ueber dem Gesicht mit weissen Zaehnen, Nasenloecher, Augen-Wuelste
	local dark = color:Lerp(INK, 0.25)
	local tooth = Color3.fromRGB(248, 246, 240)
	add(HEAD, piece(V(2.4, 0.55, 2.5), color, "none", "SmoothPlastic"), CF(0, 1.32, 0.05))
	add(HEAD, piece(V(2.3, 0.5, 1.0), color, "none", "SmoothPlastic"), CF(0, 1.2, -1.45))
	add(HEAD, piece(V(2.36, 2.1, 0.3), color, "none", "SmoothPlastic"), CF(0, 0.15, 1.18))
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.22, 1.9, 2.1), color, "none", "SmoothPlastic"), CF(side * 1.12, 0.25, 0.12))
		add(HEAD, piece(V(0.2, 0.12, 0.16), dark, "none", "SmoothPlastic"), CF(side * 0.5, 1.46, -1.82))
		add(HEAD, piece(V(0.5, 0.3, 0.5), color:Lerp(Color3.fromRGB(140, 255, 90), 0.35), "none", "SmoothPlastic"), CF(side * 0.75, 1.68, -0.55))
	end
	for i = -1.5, 1.5 do
		local t = piece(V(0.3, 0.3, 0.3), tooth, "none", "SmoothPlastic")
		add(HEAD, t, CF(i * 0.5, 0.92, -1.72) * CFrame.Angles(0, 0, rad(45)))
	end
end


-- Demon-Kapuze: dunkle Kapuze, erhoehte Platte mit Flammen-Emblem, zwei gebogene Lava-Hoerner
function HATS.demonhood(add, color: Color3)
	local lava = Color3.fromRGB(255, 96, 32)
	local dark = color:Lerp(INK, 0.35)
	local horn = Color3.fromRGB(72, 36, 40)

	-- Oberseite und Ruecken
	add(HEAD, piece(V(2.36, 0.5, 2.4), color, "none", "SmoothPlastic"), CF(0, 1.3, 0.05))
	add(HEAD, piece(V(2.36, 2.1, 0.32), color, "none", "SmoothPlastic"), CF(0, 0.15, 1.18))

	-- erhoehte Platte mit hellerem Rand
	add(HEAD, piece(V(1.7, 0.5, 1.5), dark, "none", "SmoothPlastic"), CF(0, 1.8, 0.2))
	add(HEAD, piece(V(1.9, 0.14, 1.7), color, "none", "SmoothPlastic"), CF(0, 2.1, 0.2))

	-- Flammen-Emblem vorne auf der Platte
	local fz = -0.58
	add(HEAD, neon(V(0.5, 0.14, 0.06), lava), CF(0, 1.64, fz))
	add(HEAD, neon(V(0.4, 0.14, 0.06), lava), CF(0, 1.76, fz))
	add(HEAD, neon(V(0.26, 0.14, 0.06), lava), CF(0, 1.88, fz))
	add(HEAD, neon(V(0.12, 0.12, 0.06), lava), CF(0, 1.99, fz))
	for side = -1, 1, 2 do
		add(HEAD, neon(V(0.12, 0.2, 0.06), lava), CF(side * 0.24, 1.72, fz))
	end

	for side = -1, 1, 2 do
		-- Kapuzenseite
		add(HEAD, piece(V(0.3, 2.0, 2.2), color, "none", "SmoothPlastic"), CF(side * 1.15, 0.2, 0.1))

		-- Lava-Riss an der Seite (Ebene Y/Z)
		local side_pts = {{1.0, -0.6}, {0.55, -0.35}, {0.7, 0.1}, {0.2, 0.4}, {0.3, 0.9}}
		for i = 1, #side_pts - 1 do
			local a, b = side_pts[i], side_pts[i + 1]
			seg(add, HEAD, V(side * 1.32, a[1], a[2]), V(side * 1.32, b[1], b[2]), 0.07, 0.07, lava, "Neon", UP_X)
		end

		-- Lava-Riss auf der Oberseite (Ebene X/Z)
		local top_pts = {{0.55, -0.95}, {1.0, -0.45}, {0.95, 0.2}, {1.05, 0.8}}
		for i = 1, #top_pts - 1 do
			local a, b = top_pts[i], top_pts[i + 1]
			seg(add, HEAD, V(side * a[1], 1.575, a[2]), V(side * b[1], 1.575, b[2]), 0.08, 0.05, lava, "Neon")
		end

		-- gebogenes Horn: erst nach aussen, dann nach innen
		local pts = {V(side * 0.95, 1.45, 0.1), V(side * 1.95, 2.35, 0.1), V(side * 1.35, 3.15, 0.1), V(side * 0.6, 3.75, 0.1)}
		curve(add, HEAD, pts, {n = 10, w0 = 0.9, w1 = 0.2, color = horn, material = "SmoothPlastic", up = UP_Z, glow = lava, glowFrom = 9, ringEvery = 3})
	end
end

-- Hacker-Kapuze: schwarze Kuppel, </> Symbol, Neon-Rand ums Gesicht, Headset mit Mikrofon
function HATS.hackerhood(add, color: Color3)
	local green = Color3.fromRGB(40, 255, 110)
	local dark = color:Lerp(INK, 0.3)
	local gray = Color3.fromRGB(44, 46, 56)

	-- Kuppel in vier Stufen, Ruecken
	add(HEAD, piece(V(2.36, 0.5, 2.4), color, "none", "SmoothPlastic"), CF(0, 1.3, 0.05))
	add(HEAD, piece(V(1.9, 0.4, 2.0), color, "none", "SmoothPlastic"), CF(0, 1.75, 0.1))
	add(HEAD, piece(V(1.3, 0.35, 1.5), dark, "none", "SmoothPlastic"), CF(0, 2.1, 0.15))
	add(HEAD, piece(V(0.7, 0.3, 0.9), color, "none", "SmoothPlastic"), CF(0, 2.4, 0.2))
	add(HEAD, neon(V(0.4, 0.06, 0.5), green), CF(0, 2.57, 0.2))
	add(HEAD, piece(V(2.36, 2.1, 0.32), color, "none", "SmoothPlastic"), CF(0, 0.15, 1.18))

	-- Neon-Rand um das Gesicht: oben, unten und an beiden Seiten
	add(HEAD, neon(V(2.5, 0.14, 0.08), green), CF(0, 1.1, -1.19))
	add(HEAD, neon(V(2.1, 0.12, 0.08), green), CF(0, -0.86, -1.04))

	-- </> Symbol vorne auf der Kuppel
	local sz = -0.95
	for s = -1, 1, 2 do
		add(HEAD, neon(V(0.34, 0.09, 0.06), green), CF(s * 0.6, 1.87, sz) * CFrame.Angles(0, 0, rad(-s * 45)))
		add(HEAD, neon(V(0.34, 0.09, 0.06), green), CF(s * 0.6, 1.63, sz) * CFrame.Angles(0, 0, rad(s * 45)))
	end
	add(HEAD, neon(V(0.09, 0.5, 0.06), green), CF(0, 1.75, sz))

	-- kleine Neon-Balken an der dritten Stufe
	for s = -1, 1, 2 do
		add(HEAD, neon(V(0.5, 0.08, 0.06), green), CF(s * 0.35, 2.05, -0.63))
	end

	for side = -1, 1, 2 do
		-- Kapuzenseite und Neon-Rand vorne
		add(HEAD, piece(V(0.3, 2.0, 2.2), color, "none", "SmoothPlastic"), CF(side * 1.15, 0.2, 0.1))
		add(HEAD, neon(V(0.16, 2.0, 0.08), green), CF(side * 1.12, 0.2, -1.04))

		-- Schaltkreis-Linie ueber dem Kopfhoerer (Ebene Y/Z)
		trace(add, HEAD, mapPts({{0.9, -0.85}, {0.9, -0.2}, {1.1, -0.2}, {1.1, 0.5}, {0.9, 0.5}, {0.9, 1.0}}, function(y, z)
			return V(side * 1.33, y, z)
		end), 0.08, green, UP_X)

		-- Linie an der zweiten Stufe
		trace(add, HEAD, mapPts({{1.62, -0.55}, {1.62, 0.15}, {1.9, 0.15}, {1.9, 0.75}}, function(y, z)
			return V(side * 0.98, y, z)
		end), 0.07, green, UP_X)

		-- Linie auf dem Kapuzenruecken (Ebene X/Y)
		trace(add, HEAD, mapPts({{0.8, -0.6}, {0.8, 0.0}, {0.3, 0.0}, {0.3, 0.7}}, function(x, y)
			return V(side * x, y, 1.37)
		end), 0.08, green, UP_Z)

		-- Headset: Muschel, Platte, leuchtendes Polster
		add(HEAD, piece(V(0.5, 1.2, 1.2), gray, "none", "SmoothPlastic"), CF(side * 1.55, 0.1, 0.35))
		add(HEAD, piece(V(0.14, 1.0, 0.9), dark, "none", "SmoothPlastic"), CF(side * 1.84, 0.1, 0.35))
		add(HEAD, neon(V(0.1, 0.62, 0.5), green), CF(side * 1.9, 0.1, 0.35))
	end

	-- Mikrofon-Buegel an der rechten Seite
	local mic = {V(1.7, -0.5, -0.2), V(1.5, -0.95, -0.8), V(0.75, -0.95, -1.25)}
	seg(add, HEAD, mic[1], mic[2], 0.09, 0.09, dark, "SmoothPlastic", UP_Y)
	seg(add, HEAD, mic[2], mic[3], 0.09, 0.09, dark, "SmoothPlastic", UP_Y)
	add(HEAD, neon(V(0.2, 0.2, 0.2), green), CF(mic[3]))
end



-- Myabi-Chan: dunkelgruene Haare mit Pony und langen Straehnen, Fuchsohren, graue Spange, rote Zierde
function HATS.foxhair(add, color: Color3)
	local light = color:Lerp(Color3.fromRGB(70, 130, 130), 0.3)
	local strand = color:Lerp(INK, 0.3)
	local white = Color3.fromRGB(244, 240, 240)
	local grey = Color3.fromRGB(110, 114, 122)
	local red = Color3.fromRGB(210, 36, 40)

	-- Haare: Oberseite (gestuft), Hinterkopf, Seiten
	add(HEAD, piece(V(2.36, 0.55, 2.4), color, "none", "SmoothPlastic"), CF(0, 1.28, 0.05))
	add(HEAD, piece(V(1.9, 0.4, 2.0), light, "none", "SmoothPlastic"), CF(0, 1.7, 0.1))
	add(HEAD, piece(V(2.5, 2.4, 0.4), color, "none", "SmoothPlastic"), CF(0, -0.05, 1.2))
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.35, 2.0, 2.2), color, "none", "SmoothPlastic"), CF(side * 1.17, 0.2, 0.1))
		-- lange Seitstraehnen, die vorne am Gesicht entlang nach unten fallen
		add(HEAD, piece(V(0.3, 2.4, 0.5), strand, "none", "SmoothPlastic"), CF(side * 1.2, -0.5, -0.95))
		add(HEAD, piece(V(0.26, 1.2, 0.4), color, "none", "SmoothPlastic"), CF(side * 1.25, -2.0, -0.7))
	end

	-- Pony mit Mittelstraehne
	add(HEAD, piece(V(2.2, 0.55, 0.16), color, "none", "SmoothPlastic"), CF(0, 0.92, -1.1))
	add(HEAD, piece(V(0.6, 0.45, 0.16), color, "none", "SmoothPlastic"), CF(-0.7, 0.55, -1.12))
	add(HEAD, piece(V(0.6, 0.45, 0.16), color, "none", "SmoothPlastic"), CF(0.7, 0.55, -1.12))
	add(HEAD, piece(V(0.35, 0.8, 0.17), light, "none", "SmoothPlastic"), CF(0, 0.75, -1.13))

	-- graue Spange zwischen den Ohren
	add(HEAD, piece(V(0.6, 0.22, 0.45), grey, "none", "SmoothPlastic"), CF(0, 2.0, -0.2))

	-- Fuchsohren: gestuft, weisses Innenohr
	for side = -1, 1, 2 do
		local tilt = CFrame.Angles(0, 0, rad(-side * 10))
		add(HEAD, piece(V(1.0, 0.9, 0.6), color, "none", "SmoothPlastic"), CF(side * 0.8, 2.0, 0.25) * tilt)
		add(HEAD, piece(V(0.75, 0.8, 0.5), color, "none", "SmoothPlastic"), CF(side * 0.95, 2.7, 0.25) * tilt)
		add(HEAD, piece(V(0.45, 0.7, 0.4), color:Lerp(INK, 0.2), "none", "SmoothPlastic"), CF(side * 1.1, 3.3, 0.25) * tilt)
		add(HEAD, piece(V(0.6, 0.8, 0.1), white, "none", "SmoothPlastic"), CF(side * 0.8, 2.1, -0.06) * tilt)
		add(HEAD, piece(V(0.4, 0.7, 0.1), white, "none", "SmoothPlastic"), CF(side * 0.95, 2.75, -0.02) * tilt)
	end

	-- rote Haarzierde links (kleine Wuerfel-Traube) und graue Spange rechts
	for i, p in ipairs({{-1.42, 0.3}, {-1.42, 0.0}, {-1.5, -0.25}, {-1.4, -0.5}}) do
		add(HEAD, piece(V(0.22, 0.22, 0.22), red, "none", "SmoothPlastic"), CF(p[1], p[2], -0.55 + i * 0.05))
	end
	add(HEAD, piece(V(0.5, 0.16, 0.16), Color3.fromRGB(110, 140, 140), "none", "SmoothPlastic"), CF(1.55, 0.3, -0.2))
end



-- Geisterfeuer-Kappe: dunkle Kappe mit Stirn-Streifen, Flammenkamm oben, Feuerbueschel an den Seiten
function HATS.spirit(add, color: Color3)
	-- Kappe: Oberseite, Stirnband, Streifen zwischen den Augen, Hinterkopf
	add(HEAD, piece(V(2.1, 0.5, 2.1), color, "none", "SmoothPlastic"), CF(0, 1.2, 0))
	add(HEAD, piece(V(2.06, 0.45, 0.1), color, "none", "SmoothPlastic"), CF(0, 0.85, -1.04))
	add(HEAD, piece(V(0.3, 0.8, 0.1), color, "none", "SmoothPlastic"), CF(0, 0.45, -1.06))
	add(HEAD, piece(V(2.06, 1.6, 0.1), color, "none", "SmoothPlastic"), CF(0, 0.3, 1.04))

	-- Flammenkamm: heller Kern, drei Zacken
	add(HEAD, neon(V(1.0, 0.5, 0.9), SP_LIGHT), CF(0, 1.7, 0.1))
	flame(add, HEAD, CF(0, 1.9, 0.1), 1.2, 0.7, SP_LIGHT, SP_MINT, 0.05)
	flame(add, HEAD, CF(-0.45, 1.85, 0.1), 0.9, 0.4, SP_MINT, SP_BLUE, -0.35)
	flame(add, HEAD, CF(0.5, 1.85, 0.1), 1.0, 0.4, SP_MINT, SP_BLUE, 0.4)

	for side = -1, 1, 2 do
		-- Kappenseite
		add(HEAD, piece(V(0.1, 1.5, 1.7), color, "none", "SmoothPlastic"), CF(side * 1.04, 0.35, 0.2))

		-- Mint-Wirbel an der Seite (Ebene Y/Z)
		trace(add, HEAD, mapPts({{0.9, -0.4}, {0.9, 0.2}, {0.45, 0.2}, {0.45, 0.8}, {0.05, 0.8}}, function(y, z)
			return V(side * 1.12, y, z)
		end), 0.14, SP_MINT, UP_X)

		-- Mint-Streifen oben auf der Kappe (Ebene X/Z)
		trace(add, HEAD, mapPts({{0.7, -0.7}, {0.7, -0.15}, {0.3, -0.15}, {0.3, 0.6}, {0.75, 0.6}}, function(x, z)
			return V(side * x, 1.47, z)
		end), 0.14, SP_MINT, UP_Y)

		-- Feuerbueschel seitlich am Kopf (zeigen nach aussen)
		flame(add, HEAD, CF(side * 1.1, 0.9, 0.2) * CFrame.Angles(0, 0, rad(-side * 60)), 1.1, 0.4, SP_MINT, SP_LIGHT, 0.25)
		flame(add, HEAD, CF(side * 1.1, 0.2, 0.6) * CFrame.Angles(0, 0, rad(-side * 80)), 0.9, 0.34, SP_MINT, SP_BLUE, 0.2)
		flame(add, HEAD, CF(side * 1.05, 0.8, -0.6) * CFrame.Angles(0, 0, rad(-side * 40)), 0.8, 0.3, SP_MINT, SP_BLUE, 0.2)
	end
end



function HATS.acorn(add, color: Color3)
	add(HEAD, piece(V(2.3, 0.7, 2.3), color), CF(0, 1.38, 0))
	add(HEAD, piece(V(1.6, 0.3, 1.6), color:Lerp(INK, 0.15)), CF(0, 1.85, 0))
	add(HEAD, piece(V(0.26, 0.5, 0.26), color:Lerp(INK, 0.3)), CF(0, 2.2, 0))
end

function HATS.bow(add, color: Color3)
	local base = CF(0.5, 1.28, 0.2) * CFrame.Angles(0, 0, rad(-16))
	add(HEAD, piece(V(0.7, 0.5, 0.26), color), base * CF(-0.4, 0, 0) * CFrame.Angles(0, 0, rad(12)))
	add(HEAD, piece(V(0.7, 0.5, 0.26), color), base * CF(0.4, 0, 0) * CFrame.Angles(0, 0, rad(-12)))
	add(HEAD, piece(V(0.3, 0.32, 0.3), color:Lerp(WHITE, 0.35)), base)
end

function HATS.mushroom(add, color: Color3)
	add(HEAD, piece(V(0.6, 0.6, 0.6), Color3.fromRGB(250, 240, 220)), CF(0.1, 1.4, 0))
	add(HEAD, piece(V(2, 0.7, 2), color, "top"), CF(0.1, 1.95, 0))
	for _, o in ipairs({V(0.55, 0, 0.5), V(-0.45, 0, -0.5), V(0.5, 0, -0.55), V(-0.5, 0, 0.45)}) do
		add(HEAD, piece(V(0.34, 0.12, 0.34), WHITE), CF(0.1 + o.X, 2.33, o.Z))
	end
end

function HATS.crest(add, color: Color3)
	for i = 0, 2 do
		local h = 0.85 - i * 0.18
		add(HEAD, piece(V(0.3, h, 0.5), color), CF(0, 1.1 + h / 2, -0.45 + i * 0.5) * CFrame.Angles(rad(14 + i * 8), 0, 0))
	end
end

function HATS.flame(add, color: Color3)
	local inner = color:Lerp(Color3.fromRGB(255, 250, 190), 0.6)
	add(HEAD, neon(V(1.1, 0.8, 1.1), color), CF(0, 1.5, 0.1))
	add(HEAD, neon(V(0.75, 0.7, 0.75), inner), CF(0.12, 2.1, 0.1) * CFrame.Angles(0, rad(45), 0))
	add(HEAD, neon(V(0.4, 0.6, 0.4), color), CF(-0.1, 2.6, 0.12))
	add(HEAD, neon(V(0.5, 0.6, 0.5), color), CF(0.5, 1.75, 0.3))
	add(HEAD, neon(V(0.45, 0.55, 0.45), color), CF(-0.5, 1.7, 0.2))
end


function HATS.fin(add, color: Color3)
	local blue = Color3.fromRGB(70, 180, 255)
	add(HEAD, piece(V(0.3, 0.8, 0.9), color, "none", "SmoothPlastic"), CF(0, 1.4, 0.45) * CFrame.Angles(rad(20), 0, 0))
	add(HEAD, neon(V(0.34, 0.35, 0.5), blue), CF(0, 1.35, 0.1))
	add(HEAD, piece(V(0.26, 0.8, 0.7), color, "none", "SmoothPlastic"), CF(0, 2.0, 0.95) * CFrame.Angles(rad(40), 0, 0))
	add(HEAD, piece(V(0.2, 0.7, 0.5), color, "none", "SmoothPlastic"), CF(0, 2.5, 1.55) * CFrame.Angles(rad(60), 0, 0))
	add(HEAD, neon(V(0.24, 0.2, 0.3), blue), CF(0, 2.1, 0.75))
end


function HATS.crystals(add, color: Color3)
	local specs = {{0, 1.75, 0, 0, 0, 1.4}, {0.48, 1.55, 0.1, -22, 0, 1}, {-0.48, 1.55, 0.1, 22, 0, 1}, {0, 1.5, 0.5, 0, 18, 0.8}}
	for _, s in ipairs(specs) do
		add(HEAD, neon(V(0.42, s[6], 0.42), color), CF(s[1], s[2], s[3]) * CFrame.Angles(rad(s[5]), rad(45), rad(s[4])))
	end
end

function HATS.bolt(add, color: Color3)
	add(HEAD, neon(V(0.26, 0.75, 0.26), color), CF(0.1, 1.5, 0) * CFrame.Angles(0, 0, rad(-25)))
	add(HEAD, neon(V(0.6, 0.22, 0.26), color), CF(0.02, 1.86, 0))
	add(HEAD, neon(V(0.26, 0.75, 0.26), color), CF(-0.06, 2.22, 0) * CFrame.Angles(0, 0, rad(-25)))
end

function HATS.antennae(add, color: Color3)
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.16, 0.9, 0.16), color:Lerp(INK, 0.25)), CF(side * 0.5, 1.55, 0) * CFrame.Angles(0, 0, rad(-side * 15)))
		add(HEAD, neon(V(0.36, 0.36, 0.36), color), CF(side * 0.63, 2.05, 0))
	end
end

function HATS.crown(add, color: Color3, s: number?)
	local k = s or 1
	local y = 1.3 + 0.12 * (k - 1)
	local gem = Color3.fromRGB(255, 70, 100)
	local r = 0.78 * k
	add(HEAD, piece(V(1.8 * k, 0.4 * k, 0.24 * k), color, "none", "Metal"), CF(0, y, -r))
	add(HEAD, piece(V(1.8 * k, 0.4 * k, 0.24 * k), color, "none", "Metal"), CF(0, y, r))
	add(HEAD, piece(V(0.24 * k, 0.4 * k, 1.8 * k), color, "none", "Metal"), CF(-r, y, 0))
	add(HEAD, piece(V(0.24 * k, 0.4 * k, 1.8 * k), color, "none", "Metal"), CF(r, y, 0))
	for _, o in ipairs({V(-r, 0, -r), V(r, 0, -r), V(-r, 0, r), V(r, 0, r), V(0, 0, -r), V(0, 0, r)}) do
		add(HEAD, piece(V(0.3 * k, 0.5 * k, 0.3 * k), color, "none", "Metal"), CF(o.X, y + 0.42 * k, o.Z))
		add(HEAD, neon(V(0.2 * k, 0.2 * k, 0.2 * k), gem), CF(o.X, y + 0.76 * k, o.Z))
	end
end

function HATS.bigcrown(add, color: Color3)
	HATS.crown(add, color, 1.35)
end

function HATS.lure(add, color: Color3)
	local stem = Color3.fromRGB(30, 60, 110)
	add(HEAD, piece(V(0.16, 1, 0.16), stem), CF(0, 1.6, 0))
	add(HEAD, piece(V(0.16, 0.85, 0.16), stem), CF(0, 2.25, -0.3) * CFrame.Angles(rad(-50), 0, 0))
	add(HEAD, neon(V(0.5, 0.5, 0.5), color), CF(0, 2.4, -0.78) * CFrame.Angles(rad(45), rad(45), 0))
end

function HATS.horns(add, color: Color3)
	local dark = Color3.fromRGB(44, 34, 64)
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.45, 0.6, 0.45), dark), CF(side * 0.62, 1.38, 0.1))
		add(HEAD, piece(V(0.36, 0.5, 0.36), dark), CF(side * 0.84, 1.86, 0.1) * CFrame.Angles(0, 0, rad(-side * 14)))
		add(HEAD, neon(V(0.24, 0.4, 0.24), color), CF(side * 1.0, 2.25, 0.1) * CFrame.Angles(0, 0, rad(-side * 22)))
	end
end


-- Xatolex-Kapuze: rosa Kapuze mit runden Ohren, Glubschaugen oben und cremefarbener Schnauze
function HATS.slowhood(add, color: Color3)
	local cream = Color3.fromRGB(240, 214, 168)
	local dark = color:Lerp(INK, 0.2)
	local white = Color3.fromRGB(252, 250, 245)
	-- Oberseite, Ruecken
	add(HEAD, piece(V(2.36, 0.5, 2.4), color, "none", "SmoothPlastic"), CF(0, 1.3, 0.05))
	add(HEAD, piece(V(2.36, 2.1, 0.32), color, "none", "SmoothPlastic"), CF(0, 0.15, 1.18))
	for side = -1, 1, 2 do
		-- Seiten der Kapuze
		add(HEAD, piece(V(0.3, 2.0, 2.2), color, "none", "SmoothPlastic"), CF(side * 1.15, 0.2, 0.1))
		-- runde Ohren: aeusserer Block, dunkle Innenflaeche
		add(HEAD, piece(V(0.9, 0.9, 0.7), color, "none", "SmoothPlastic"), CF(side * 0.95, 1.85, 0.1))
		add(HEAD, piece(V(0.6, 0.6, 0.12), dark, "none", "SmoothPlastic"), CF(side * 0.95, 1.85, -0.28))
		-- grosse weisse Augen oben auf der Kapuze mit Pupille
		add(HEAD, piece(V(0.8, 0.7, 0.12), white, "none", "SmoothPlastic"), CF(side * 0.6, 1.4, -1.17))
		add(HEAD, piece(V(0.16, 0.22, 0.06), INK, "none", "SmoothPlastic"), CF(side * 0.52, 1.38, -1.25))
		-- Nasenloecher auf der Schnauze
		add(HEAD, piece(V(0.1, 0.1, 0.06), dark:Lerp(cream, 0.4), "none", "SmoothPlastic"), CF(side * 0.3, 1.0, -1.72))
	end
	-- cremefarbene Schnauze, ragt ueber das Gesicht
	add(HEAD, piece(V(2.2, 0.5, 0.9), cream, "none", "SmoothPlastic"), CF(0, 0.88, -1.3))
	add(HEAD, piece(V(2.3, 0.2, 0.5), cream:Lerp(WHITE, 0.2), "none", "SmoothPlastic"), CF(0, 1.08, -1.2))
end

-- Vibe-Coded-Cap: schwarze Cap mit Cyan-Rand, leuchtendem Logo und Headset
function HATS.devcap(add, color: Color3)
	local cyan = Color3.fromRGB(40, 220, 255)
	local dark = color:Lerp(INK, 0.2)
	-- Krone (hinten hoeher) und Schirm
	add(HEAD, piece(V(2.2, 0.8, 2.2), color, "none", "SmoothPlastic"), CF(0, 1.5, 0.05))
	add(HEAD, piece(V(1.8, 0.7, 1.8), color, "none", "SmoothPlastic"), CF(0, 2.15, 0.2))
	add(HEAD, piece(V(2.1, 0.14, 1.3), color, "none", "SmoothPlastic"), CF(0, 1.2, -1.45))
	add(HEAD, neon(V(2.2, 0.12, 0.14), cyan), CF(0, 1.2, -2.12))
	-- Logo oben: leuchtender Rahmen mit dunklem Loch
	add(HEAD, neon(V(0.85, 0.08, 0.85), cyan), CF(0, 2.53, 0.2) * CFrame.Angles(0, rad(45), 0))
	add(HEAD, piece(V(0.3, 0.1, 0.3), dark, "none", "SmoothPlastic"), CF(0, 2.56, 0.2) * CFrame.Angles(0, rad(45), 0))
	-- Headset
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.2, 0.9, 0.3), dark, "none", "SmoothPlastic"), CF(side * 1.25, 1.0, 0.4))
		add(HEAD, piece(V(0.55, 1.4, 1.3), dark, "none", "SmoothPlastic"), CF(side * 1.4, 0.2, 0.4))
		add(HEAD, neon(V(0.1, 1.1, 0.2), cyan), CF(side * 1.7, 0.2, -0.1))
		add(HEAD, neon(V(0.1, 0.4, 0.4), cyan), CF(side * 1.7, 0.2, 0.55))
		add(HEAD, piece(V(0.12, 0.16, 0.16), dark, "none", "SmoothPlastic"), CF(side * 1.7, 0.2, 0.55))
	end
end



function HATS.halo(add, color: Color3)
	local center = CF(0, 2.05, 0) * CFrame.Angles(rad(-8), 0, 0)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		add(HEAD, neon(V(0.18, 0.16, 0.75), color), center * CFrame.Angles(0, a, 0) * CF(0.9, 0, 0))
	end
end

function HATS.orbit(add, color: Color3)
	local tilt = CF(0, 0.3, 0) * CFrame.Angles(rad(16), 0, rad(14))
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		add(SPIN, neon(V(0.32, 0.32, 0.32), color), tilt * CFrame.Angles(0, a, 0) * CF(3.1, 0, 0) * CFrame.Angles(rad(45), rad(45), 0))
	end
	add(SPIN, piece(V(0.8, 0.8, 0.8), Color3.fromRGB(110, 190, 255), "all"), tilt * CF(3.1, 0.15, 0))
	add(SPIN, piece(V(0.6, 0.6, 0.6), Color3.fromRGB(255, 130, 200)), tilt * CF(-3.1, 0.15, 0))
end

-- Endgegner: Teufelshoerner, dunkle Zackenkrone und ein schwebender Omega-Juwel
function HATS.omega(add, color: Color3)
	local horn, tip = Color3.fromRGB(150, 18, 32), Color3.fromRGB(235, 40, 46)
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.55, 0.62, 0.55), horn, "top"), CF(side * 0.74, 1.32, 0.18) * CFrame.Angles(0, 0, rad(-side * 14)))
		add(HEAD, piece(V(0.46, 0.56, 0.46), horn), CF(side * 1.05, 1.8, 0.18) * CFrame.Angles(0, 0, rad(-side * 34)))
		add(HEAD, piece(V(0.36, 0.48, 0.36), tip), CF(side * 1.4, 2.12, 0.18) * CFrame.Angles(0, 0, rad(-side * 56)))
		add(HEAD, neon(V(0.22, 0.34, 0.22), Color3.fromRGB(255, 90, 70)), CF(side * 1.68, 2.28, 0.18) * CFrame.Angles(0, 0, rad(-side * 74)))
	end
	local metal = Color3.fromRGB(46, 40, 62)
	local r, y = 0.74, 1.3
	add(HEAD, piece(V(1.72, 0.36, 0.22), metal, "none", "Metal"), CF(0, y, -r))
	add(HEAD, piece(V(1.72, 0.36, 0.22), metal, "none", "Metal"), CF(0, y, r))
	add(HEAD, piece(V(0.22, 0.36, 1.72), metal, "none", "Metal"), CF(-r, y, 0))
	add(HEAD, piece(V(0.22, 0.36, 1.72), metal, "none", "Metal"), CF(r, y, 0))
	for i, o in ipairs({V(0, 0, -r), V(-0.48, 0, -r), V(0.48, 0, -r), V(0, 0, r), V(-r, 0, 0), V(r, 0, 0)}) do
		local tall = if i == 1 then 0.9 else 0.55
		add(HEAD, piece(V(0.26, tall, 0.26), metal, "none", "Metal"), CF(o.X, y + 0.18 + tall / 2, o.Z) * CFrame.Angles(0, rad(45), 0))
		add(HEAD, neon(V(0.18, 0.18, 0.18), color), CF(o.X, y + 0.26 + tall, o.Z) * CFrame.Angles(rad(45), rad(45), 0))
	end
	add(HEAD, neon(V(0.42, 0.42, 0.42), color), CF(0, 2.75, -0.1) * CFrame.Angles(rad(45), 0, rad(45)))
end

-- Kleine Teufelshoerner
function HATS.imp(add, color: Color3)
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.36, 0.45, 0.36), color:Lerp(INK, 0.35)), CF(side * 0.6, 1.3, 0.1) * CFrame.Angles(0, 0, rad(-side * 18)))
		add(HEAD, neon(V(0.22, 0.36, 0.22), color), CF(side * 0.8, 1.66, 0.1) * CFrame.Angles(0, 0, rad(-side * 40)))
	end
end


-- Ellen-Chan: schwarze Haare mit Pony, weisse Ruesch-Haube, Kristall-Spikes, Schleifen, X-Spange
function HATS.maidhair(add, color: Color3)
	local frill = Color3.fromRGB(232, 222, 255)
	local frillDark = Color3.fromRGB(200, 188, 236)
	local grey = Color3.fromRGB(150, 150, 172)
	local pink = Color3.fromRGB(228, 40, 100)
	local strand = color:Lerp(WHITE, 0.08)

	-- Haare: Oberseite, Hinterkopf, Seiten
	add(HEAD, piece(V(2.36, 0.55, 2.4), color, "none", "SmoothPlastic"), CF(0, 1.28, 0.05))
	add(HEAD, piece(V(2.36, 2.1, 0.32), color, "none", "SmoothPlastic"), CF(0, 0.15, 1.18))
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.3, 2.0, 2.2), color, "none", "SmoothPlastic"), CF(side * 1.15, 0.2, 0.1))
		-- laengere Seitgetraehnen vorne
		add(HEAD, piece(V(0.3, 1.1, 0.5), color, "none", "SmoothPlastic"), CF(side * 1.15, 0.0, -1.0))
	end

	-- Pony
	add(HEAD, piece(V(2.2, 0.5, 0.16), color, "none", "SmoothPlastic"), CF(0, 0.92, -1.1))
	add(HEAD, piece(V(0.7, 0.4, 0.16), color, "none", "SmoothPlastic"), CF(-0.7, 0.6, -1.12))
	add(HEAD, piece(V(0.7, 0.4, 0.16), color, "none", "SmoothPlastic"), CF(0.7, 0.6, -1.12))
	add(HEAD, piece(V(0.2, 0.9, 0.17), strand, "none", "SmoothPlastic"), CF(0, 0.7, -1.13))

	-- weisse Ruesch-Haube
	add(HEAD, piece(V(2.5, 0.3, 2.6), frill, "none", "Fabric"), CF(0, 1.68, 0.05))
	add(HEAD, piece(V(1.3, 0.5, 0.9), frill, "none", "Fabric"), CF(0, 2.0, -0.5))
	add(HEAD, piece(V(1.0, 0.4, 0.8), frillDark, "none", "Fabric"), CF(0, 2.0, 0.55))
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.5, 0.45, 0.7), frill, "none", "Fabric"), CF(side * 1.05, 1.95, -0.2))
		add(HEAD, piece(V(0.45, 0.4, 0.6), frillDark, "none", "Fabric"), CF(side * 1.15, 1.75, 0.6))
		add(HEAD, piece(V(0.4, 0.3, 0.4), frill, "none", "Fabric"), CF(side * 0.55, 2.2, 0.2))
	end

	-- Kristall-Spikes auf dem Haubenrand
	for i, x in ipairs({-1.0, -0.5, 0.5, 1.0}) do
		local h = (i == 1 or i == 4) and 1.3 or 0.95
		add(HEAD, piece(V(0.32, h, 0.32), grey, "none", "Metal"), CF(x, 1.85 + h / 2, -0.55) * CFrame.Angles(0, rad(45), rad(x * 10)))
	end

	-- Schleifen an den Seiten mit herunterhaengenden Baendern
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.3, 0.55, 0.45), pink, "none", "SmoothPlastic"), CF(side * 1.4, 0.95, -0.3) * CFrame.Angles(0, 0, rad(-side * 25)))
		add(HEAD, piece(V(0.3, 0.55, 0.45), pink, "none", "SmoothPlastic"), CF(side * 1.4, 0.45, -0.3) * CFrame.Angles(0, 0, rad(side * 25)))
		add(HEAD, piece(V(0.32, 0.3, 0.3), pink:Lerp(WHITE, 0.15), "none", "SmoothPlastic"), CF(side * 1.4, 0.7, -0.3))
		add(HEAD, piece(V(0.16, 0.9, 0.2), pink, "none", "SmoothPlastic"), CF(side * 1.5, -0.1, -0.3) * CFrame.Angles(0, 0, rad(side * 8)))
	end

	-- X-Haarspange (rechts im Pony)
	add(HEAD, piece(V(0.62, 0.1, 0.07), grey, "none", "Metal"), CF(0.8, 0.8, -1.22) * CFrame.Angles(0, 0, rad(45)))
	add(HEAD, piece(V(0.62, 0.1, 0.07), grey, "none", "Metal"), CF(0.8, 0.8, -1.22) * CFrame.Angles(0, 0, rad(-45)))
end



-- Exklusive Enten (Candy-Event, Ducklings-Shop, Login) -------------------------------------
local function disc(thickness: number, diameter: number, color: Color3, material: any?): Part
	local part = piece(V(thickness, diameter, diameter), color, "none", material or "SmoothPlastic")
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function ball(diameter: number, color: Color3, material: any?): Part
	local part = piece(V(diameter, diameter, diameter), color, "none", material or "SmoothPlastic")
	part.Shape = Enum.PartType.Ball
	return part
end

-- Lutscher: Stiel und Scheibe mit Kringel (Ringe in Farbe und Weiss im Wechsel)
function HATS.saucer(add, color: Color3)
	local silver = Color3.fromRGB(78, 88, 123)
	local flat = CFrame.Angles(0, 0, rad(90))
	add(HEAD, disc(0.23, 2.75, silver, "Metal"), CF(0,1.55,0) * flat)
	add(HEAD, disc(0.09, 2.82, color, "Neon"), CF(0,1.55,0) * flat)
	add(HEAD, disc(0.25, 1.85, silver, "Metal"), CF(0,1.74,0) * flat)
	add(HEAD, ball(0.92, color, "Glass"), CF(0,1.91,0))
	for i = 1, 3 do
		local angle = i * math.pi * 2 / 3
		add(SPIN, ball(0.23,color,"Neon"), CF(2.65*math.cos(angle),0.4,2.65*math.sin(angle)))
	end
end

function HATS.reeds(add, color: Color3)
	for i = 1, 2 do
		local stem = CF(0.48,1.08,0.3) * CFrame.Angles(rad(12*i),0,rad(-8*i))
		local height = 0.55 + i*0.18
		add(HEAD,piece(V(0.08,height,0.08),color,"none"),stem * CF(0,height/2,0))
		add(HEAD,piece(V(0.21,0.42,0.21),Color3.fromRGB(125,75,45),"none"),stem * CF(0,height+0.14,0))
	end
end

function HATS.lollipop(add, color: Color3)
	local tilt = CFrame.Angles(0, 0, rad(-14))
	add(HEAD, piece(V(0.16, 1.2, 0.16), WHITE), CF(0.45, 1.75, 0.15) * tilt)
	local center = CF(0.62, 2.6, 0.15) * tilt * CFrame.Angles(0, rad(90), 0)
	for index, ring in ipairs({{1.35, color}, {1.04, WHITE}, {0.76, color}, {0.46, WHITE}, {0.2, color}}) do
		add(HEAD, disc(0.2 + index * 0.04, ring[1], ring[2]), center)
	end
end

-- Gummi-Drops mit Zuckerkruemeln
function HATS.gumdrop(add, color: Color3)
	add(HEAD, piece(V(1.4, 0.4, 1.4), color, "none", "SmoothPlastic"), CF(0, 1.3, 0.1))
	add(HEAD, piece(V(1.08, 0.36, 1.08), color, "none", "SmoothPlastic"), CF(0, 1.66, 0.1))
	add(HEAD, piece(V(0.68, 0.3, 0.68), color, "none", "SmoothPlastic"), CF(0, 1.98, 0.1))
	for _, o in ipairs({V(0.45, 1.52, -0.45), V(-0.5, 1.5, 0.3), V(0.3, 1.86, 0.4), V(-0.25, 1.86, -0.3), V(0.05, 2.15, 0.05)}) do
		add(HEAD, piece(V(0.14, 0.08, 0.14), WHITE), CF(o))
	end
end

-- Zuckerwatte-Wolke
function HATS.cloud(add, color: Color3)
	local tint = color:Lerp(Color3.fromRGB(210, 230, 255), 0.35)
	for _, spec in ipairs({{0, 1.45, 0.1, 1.2}, {0.6, 1.4, 0.15, 0.9}, {-0.6, 1.4, 0.1, 0.95}, {0.25, 1.95, 0.2, 0.9}, {-0.3, 1.9, -0.1, 0.8}, {0, 1.55, 0.7, 0.85}}) do
		add(HEAD, ball(spec[4], spec[2] > 1.8 and tint or color), CF(spec[1], spec[2], spec[3]))
	end
end

-- Schwebender Smaragd mit kleinen Splittern
function HATS.gem(add, color: Color3)
	local gem = CF(0, 2.15, 0.05) * CFrame.Angles(rad(45), rad(20), rad(45))
	add(HEAD, neon(V(0.5, 0.5, 0.5), color), gem)
	local shell = piece(V(0.82, 0.82, 0.82), color:Lerp(WHITE, 0.25), "none", "Glass")
	shell.Transparency = 0.35
	add(HEAD, shell, gem)
	for i = 0, 3 do
		local a = i * math.pi / 2 + rad(45)
		add(HEAD, neon(V(0.16, 0.34, 0.16), color:Lerp(WHITE, 0.4)), CF(math.cos(a) * 0.62, 1.3, math.sin(a) * 0.62) * CFrame.Angles(0, -a, rad(18)))
	end
end

-- Sonnen-Kranz hinter dem Kopf
function HATS.sun(add, color: Color3)
	local center = CF(0, 1.75, 0.75)
	add(HEAD, disc(0.3, 1.1, color:Lerp(Color3.fromRGB(255, 150, 40), 0.35)) , center * CFrame.Angles(0, rad(90), 0))
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		add(HEAD, neon(V(0.24, 0.62, 0.16), color), center * CFrame.Angles(0, 0, a) * CF(0, 0.92, 0))
	end
end


-- Kronen-Logo (flach, zeigt nach -Z). Wird auf Cap, Jacke und Wange benutzt.
local function crownMark(add, node: number, cf: CFrame, k: number, color: Color3)
	add(node, piece(V(0.6 * k, 0.09 * k, 0.05), color, "none", "SmoothPlastic"), cf * CF(0, -0.2 * k, 0))
	for i = -1, 1 do
		local h = (i == 0 and 0.44 or 0.3) * k
		add(node, piece(V(0.11 * k, h, 0.05), color, "none", "SmoothPlastic"), cf * CF(i * 0.23 * k, -0.15 * k + h / 2, 0))
	end
end

-- Cap verkehrt herum: Schirm hinten, Verschlussband vorne, Kronen-Logo an den Seiten
function HATS.backcap(add, color: Color3)
	local strap = color:Lerp(WHITE, 0.15)
	local logo = Color3.fromRGB(235, 235, 240)
	add(HEAD, piece(V(2.2, 0.9, 2.2), color, "none", "SmoothPlastic"), CF(0, 1.5, 0.05))
	add(HEAD, piece(V(1.8, 0.6, 1.8), color, "none", "SmoothPlastic"), CF(0, 2.05, 0.1))
	-- Schirm hinten
	add(HEAD, piece(V(2.3, 0.14, 1.4), color, "none", "SmoothPlastic"), CF(0, 1.2, 1.7))
	-- Verschlussband vorne
	add(HEAD, piece(V(1.3, 0.45, 0.2), strap, "none", "SmoothPlastic"), CF(0, 1.45, -1.12))
	for i = -2, 2 do
		add(HEAD, piece(V(0.1, 0.1, 0.06), INK, "none", "SmoothPlastic"), CF(i * 0.22, 1.45, -1.25))
	end
	-- Logo an beiden Seiten
	for side = -1, 1, 2 do
		crownMark(add, HEAD, CF(side * 1.12, 1.55, 0.2) * CFrame.Angles(0, rad(-side * 90), 0), 0.9, logo)
	end
end



-- Banned-Cap: schwarze Cap mit rotem Rand und leuchtendem Verbotsschild
function HATS.bancap(add, color: Color3)
	local red = Color3.fromRGB(255, 40, 40)
	local dark = color:Lerp(INK, 0.2)
	local flat = CFrame.Angles(0, 0, rad(90))
	-- Krone und Schirm
	add(HEAD, piece(V(2.2, 0.8, 2.2), color, "none", "SmoothPlastic"), CF(0, 1.5, 0.05))
	add(HEAD, piece(V(1.8, 0.7, 1.8), color, "none", "SmoothPlastic"), CF(0, 2.15, 0.2))
	add(HEAD, piece(V(2.1, 0.14, 1.3), color, "none", "SmoothPlastic"), CF(0, 1.2, -1.45))
	add(HEAD, neon(V(2.2, 0.12, 0.14), red), CF(0, 1.2, -2.12))
	add(HEAD, neon(V(0.14, 0.12, 1.3), red), CF(-1.08, 1.2, -1.45))
	add(HEAD, neon(V(0.14, 0.12, 1.3), red), CF(1.08, 1.2, -1.45))
	-- Verbotsschild oben: roter Ring, dunkle Mitte, diagonaler Balken
	add(HEAD, disc(0.08, 1.0, red, "Neon"), CF(0, 2.53, 0.2) * flat)
	add(HEAD, disc(0.1, 0.68, dark), CF(0, 2.56, 0.2) * flat)
	add(HEAD, neon(V(0.16, 0.08, 0.95), red), CF(0, 2.6, 0.2) * CFrame.Angles(0, rad(45), 0))
end


-- Burger: Sesam-Brötchen als Haube
function HATS.burgerbun(add, color: Color3)
	local seed = Color3.fromRGB(255, 236, 170)
	add(HEAD, piece(V(2.5, 0.55, 2.5), color, "none", "SmoothPlastic"), CF(0, 1.3, 0.05))
	add(HEAD, piece(V(2.1, 0.5, 2.1), color, "none", "SmoothPlastic"), CF(0, 1.8, 0.05))
	for _, p in ipairs({{-0.5, -0.4}, {0.4, -0.1}, {-0.2, 0.5}, {0.6, 0.6}, {-0.6, 0.3}, {0.1, -0.7}}) do
		add(HEAD, piece(V(0.3, 0.1, 0.2), seed, "none", "SmoothPlastic"), CF(p[1], 2.08, p[2]))
	end
	for side = -1, 1, 2 do
		add(HEAD, piece(V(0.3, 0.2, 0.1), seed, "none", "SmoothPlastic"), CF(side * 0.5, 1.8, -1.07))
	end
end

-- Kaktus: grosse rosa Blume
function HATS.cactusflower(add, color: Color3)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		add(HEAD, piece(V(0.6, 0.16, 0.4), color, "none", "SmoothPlastic"), CF(0.2, 1.25, 0) * CFrame.Angles(0, a, 0) * CF(0.5, 0.05, 0) * CFrame.Angles(0, 0, rad(15)))
	end
	add(HEAD, piece(V(0.4, 0.3, 0.4), Color3.fromRGB(255, 205, 50), "none", "SmoothPlastic"), CF(0.2, 1.3, 0))
end

-- Kuchen: Schoko-Glasur mit Tropfen, Sahnehaube und Kirsche
function HATS.cakecream(add, color: Color3)
	local cream = Color3.fromRGB(255, 250, 244)
	add(HEAD, piece(V(2.2, 0.4, 2.2), color, "none", "SmoothPlastic"), CF(0, 1.3, 0))
	for _, x in ipairs({-1, 0, 1}) do
		add(HEAD, piece(V(0.4, 0.5, 0.12), color, "none", "SmoothPlastic"), CF(x, 0.95, -1.06))
	end
	for side = -1, 1, 2 do
		for _, z in ipairs({-0.3, 0.5}) do
			add(HEAD, piece(V(0.12, 0.5, 0.4), color, "none", "SmoothPlastic"), CF(side * 1.06, 0.95, z))
		end
	end
	add(HEAD, piece(V(1.2, 0.35, 1.2), cream, "none", "SmoothPlastic"), CF(0, 1.65, 0))
	add(HEAD, piece(V(0.9, 0.3, 0.9), cream, "none", "SmoothPlastic"), CF(0.05, 1.95, 0))
	add(HEAD, piece(V(0.5, 0.25, 0.5), cream, "none", "SmoothPlastic"), CF(0, 2.2, 0))
	add(HEAD, piece(V(0.4, 0.4, 0.4), Color3.fromRGB(215, 25, 35), "none", "Glass"), CF(0, 2.5, 0))
	add(HEAD, piece(V(0.08, 0.3, 0.08), Color3.fromRGB(100, 60, 30), "none", "SmoothPlastic"), CF(0.1, 2.8, 0))
end







local SPOTS_TOP = {V(0.8, 0, 0.9), V(-0.7, 0, -0.4), V(0.4, 0, -1.1), V(-0.6, 0, 1.3)}
local SPOTS_SIDE = {V(0, 0.2, 0.9), V(0, -0.4, -0.6), V(0, 0.4, -0.2)}

-- Baut die Ente. opts: icon (keine Partikel/Lichter), shiny, mutations (Liste von Mutations-Ids)
function DuckBuilder.build(duckId: any, opts: any?): Rig
	local options = opts or {}
	-- Statt einer Id darf auch ein eigener Bauplan kommen (z. B. der Endgegner im Intro)
	local def = if type(duckId) == "table" then duckId else (DuckData.get(duckId) or DuckData.List[1])
	local look = def.look
	local s: number = def.size or 1

	-- Mutationen (opts.mutations = {"charged", "frozen"}): andere Farben/Material plus Zusatzteile weiter unten
	local mutations = MutationData.normalize(options.mutations)
	local mutationKey = MutationData.key(mutations)
	if #mutations > 0 then
		look = MutationBuilder.duckLook(look, mutations)
	end

	local model = Instance.new("Model")
	model.Name = def.id

	local entries = {}
	local parts = {}
	local colorable = {}

	local function add(node: number, part: Part, offset: CFrame)
		part.Size *= s
		local scaled = offset.Rotation + offset.Position * s
		local entry = {node = node, part = part, offset = scaled, base = scaled, size0 = part.Size}
		table.insert(entries, entry)
		table.insert(parts, part)
		part.Parent = model
		return entry
	end

	local skinMaterial: any = look.material
	local function skin(size: Vector3, color: Color3, studs: string?): Part
		local part = piece(size, color, skinMaterial and "none" or (studs or "all"), skinMaterial)
		if skinMaterial == "Metal" then
			part.Reflectance = 0.22
		elseif skinMaterial == "Glass" then
			part.Transparency = 0.2
			part.Reflectance = 0.18
		elseif skinMaterial == "Ice" then
			part.Reflectance = 0.1
		end
		table.insert(colorable, part)
		return part
	end

	local bodyColor, bellyColor, headColor, wingColor = look.body, look.belly, look.head, look.wing
	if options.shiny then
		local pearl = Color3.fromRGB(255, 255, 255)
		bodyColor = bodyColor:Lerp(pearl, 0.25)
		bellyColor = bellyColor:Lerp(pearl, 0.25)
		headColor = headColor:Lerp(pearl, 0.25)
	end
	local shade = function(color: Color3, amount: number): Color3
		return color:Lerp(INK, amount)
	end

	-- Rumpf: Kernklotz, Brust, Bauch, gestufter Ruecken, Hals
	local body = skin(V(3, 2, 4), bodyColor)
	body.Name = "Body"
	body.CastShadow = not options.icon
	add(BODY, body, CF(0, 0, 0.2))

	if not look.noChest and look.smallerChest then
		add(BODY, skin(V(1.5, 1, 1), bellyColor), CF(0, -0.25, -1.75))
	end
	if not look.noChest and not look.smallerChest then
		add(BODY, skin(V(2, 1, 1), bellyColor), CF(0, -0.25, -2.25))
	end

	add(BODY, skin(V(2.2, 0.4, 3.2), bellyColor, "none"), CF(0, -1.15, -0.1))
	add(BODY, skin(V(2, 0.4, 3), shade(bodyColor, 0.07), "top"), CF(0, 1.2, 0.45))
	add(BODY, skin(V(1.3, 1.1, 1.3), headColor, "none"), CF(0, 1.1, -1.35))
	if look.ring then
		add(BODY, piece(V(1.5, 0.3, 1.5), look.ring), CF(0, 0.95, -1.35))
	end

	-- Kopf: Wuerfel mit grossen eckigen Augen, Wangen, Schnabel
	local head = skin(V(2, 2, 2), headColor)
	head.Name = "Head"
	head.CastShadow = not options.icon
	add(HEAD, head, CF(0, 0.1, 0))
	if not look.hat then
		add(HEAD, skin(V(1, 0.4, 1), shade(headColor, 0.06), "top"), CF(0, 1.3, 0.2))
	end
	if look.shades then
		-- Sonnenbrille: zwei dunkle Glaeser mit Steg und Buegeln
		local frame = Color3.fromRGB(20, 20, 24)
		for side = -1, 1, 2 do
			local lens = piece(V(0.78, 0.5, 0.1), look.shades, "none", "SmoothPlastic")
			lens.Reflectance = 0.04
			add(HEAD, lens, CF(side * 0.5, 0.3, -1.08))
			add(HEAD, piece(V(0.86, 0.08, 0.12), frame, "none", "SmoothPlastic"), CF(side * 0.5, 0.57, -1.08))
			add(HEAD, piece(V(0.08, 0.08, 1.2), frame, "none", "SmoothPlastic"), CF(side * 1.02, 0.5, -0.5))
		end
		add(HEAD, piece(V(0.26, 0.08, 0.1), frame, "none", "SmoothPlastic"), CF(0, 0.45, -1.09))
		if look.pixelShades then
			-- Pixel-Brille: kleine Quadrate auf den Glaesern
			local pixelColor = look.pixelShadesColor or WHITE
			for side = -1, 1, 2 do
				for _, p in ipairs({{-0.16, 0.08}, {0, -0.06}, {0.16, 0.08}, {0.16, -0.2}}) do
					add(HEAD, piece(V(0.13, 0.13, 0.04), pixelColor, "none", "SmoothPlastic"), CF(side * 0.5 + p[1], 0.3 + p[2], -1.14))
				end
			end
		end
	end
	for side = -1, 1, 2 do
		if look.shades then
			-- Augen sind hinter der Sonnenbrille

		elseif look.goggles then
			-- Eckige Block-Augen: grüner Rahmen, weisser Innenblock, schwarze Pupille mit Glanzpunkt
			local ex = side * 0.62
			local ring = look.goggles
			local w, h = 1.1, 1.1
			local t = 0.2
			-- Rahmen aus vier Balken
			add(HEAD, piece(V(w, t, 0.14), ring, "none", "SmoothPlastic"), CF(ex, 0.25 + h / 2 - t / 2, -1.1))
			add(HEAD, piece(V(w, t, 0.14), ring, "none", "SmoothPlastic"), CF(ex, 0.25 - h / 2 + t / 2, -1.1))
			add(HEAD, piece(V(t, h - t * 2, 0.14), ring, "none", "SmoothPlastic"), CF(ex - w / 2 + t / 2, 0.25, -1.1))
			add(HEAD, piece(V(t, h - t * 2, 0.14), ring, "none", "SmoothPlastic"), CF(ex + w / 2 - t / 2, 0.25, -1.1))
			-- weisser Innenblock
			add(HEAD, piece(V(w - t * 2, h - t * 2, 0.12), Color3.fromRGB(235, 245, 240), "none", "SmoothPlastic"), CF(ex, 0.25, -1.13))
			-- schwarze Pupille
			add(HEAD, piece(V(0.42, 0.5, 0.1), INK, "none", "SmoothPlastic"), CF(ex, 0.22, -1.2))
			-- Glanzpunkt
			add(HEAD, piece(V(0.12, 0.12, 0.06), WHITE, "none", "SmoothPlastic"), CF(ex - 0.08, 0.34, -1.27))

		elseif look.eyes then
			-- Leuchtende Augen (Boesewichte)
			add(HEAD, neon(V(0.52, 0.62, 0.1), look.eyes), CF(side * 0.5, 0.28, -1.05))
		else
			add(HEAD, piece(V(0.52, 0.62, 0.1), INK, "none", "SmoothPlastic"), CF(side * 0.5, 0.28, -1.05))
		end
		if not look.eyes and not look.shades and not look.goggles then
			if look.plusEyes then
				-- Glanzpunkt als kleines Plus, dazu ein Pixel unten
				add(HEAD, piece(V(0.24, 0.08, 0.06), WHITE, "none", "SmoothPlastic"), CF(side * 0.5 - 0.1, 0.4, -1.11))
				add(HEAD, piece(V(0.08, 0.24, 0.06), WHITE, "none", "SmoothPlastic"), CF(side * 0.5 - 0.1, 0.4, -1.11))
				add(HEAD, piece(V(0.09, 0.09, 0.06), WHITE, "none", "SmoothPlastic"), CF(side * 0.5 + 0.1, 0.12, -1.11))
			else
				add(HEAD, piece(V(0.18, 0.18, 0.06), WHITE, "none", "SmoothPlastic"), CF(side * 0.5 - 0.1, 0.42, -1.11))
				add(HEAD, piece(V(0.09, 0.09, 0.06), WHITE, "none", "SmoothPlastic"), CF(side * 0.5 + 0.1, 0.16, -1.11))
			end
		end
		if look.brows then
			-- Grimmige Augenbrauen: innen tiefer als aussen
			add(HEAD, piece(V(0.78, 0.2, 0.14), look.browColor or INK, "none", "SmoothPlastic"), CF(side * 0.5, 0.76, -1.07) * CFrame.Angles(0, 0, rad(side * 24)))
		end
		if not look.noCheeks then
			if look.cheekColor then
				add(HEAD, neon(V(0.24, 0.24, 0.06), look.cheekColor), CF(side * 0.78, -0.2, -1.03))
			else
				add(HEAD, piece(V(0.42, 0.2, 0.06), CHEEK, "none", "SmoothPlastic"), CF(side * 0.74, -0.24, -1.03))
			end
		end
	end
	add(HEAD, piece(V(1.4, 0.36, 0.95), look.beak, "none", "SmoothPlastic"), CF(0, -0.3, -1.38))
	add(BEAK, piece(V(1.2, 0.26, 0.8), shade(look.beak, 0.14), "none", "SmoothPlastic"), CF(0, -0.15, -0.38))

	-- Fluegel: Hauptplatte, gestufte Federn, Spitze
	local wingMaterial: any = look.neonWings and "Neon" or skinMaterial
	for side = -1, 1, 2 do
		local node = side < 0 and WING_L or WING_R
		local wing = skin(V(0.5, 1.2, 2.4), wingColor, "none")
		wing.Material = PartKit.material(wingMaterial or "Plastic")
		add(node, wing, CF(side * 0.25, -0.35, 0.25))
		add(node, skin(V(0.5, 0.5, 1.4), shade(wingColor, 0.1), "none"), CF(side * 0.25, -1.05, 0.7))
		add(node, skin(V(0.5, 0.4, 0.7), shade(wingColor, 0.18), "none"), CF(side * 0.25, -0.15, 1.65))
		if look.finWings then
			local blue = Color3.fromRGB(70, 180, 255)
			-- große, nach aussen und hinten geschwungene Flosse
			add(node, piece(V(0.16, 2.2, 1.3), wingColor, "none", "SmoothPlastic"),
				CF(side * 0.85, 0.5, 0.9) * CFrame.Angles(rad(25), 0, rad(-side * 50)))
			add(node, piece(V(0.16, 1.4, 0.9), wingColor, "none", "SmoothPlastic"),
				CF(side * 1.25, 1.2, 1.4) * CFrame.Angles(rad(40), 0, rad(-side * 62)))
			add(node, neon(V(0.2, 0.5, 0.4), blue), CF(side * 0.5, 0.1, 0.5) * CFrame.Angles(rad(25), 0, rad(-side * 50)))
		end

		if look.paws then
			-- kleine Krallen-Pfoten am Fluegelende
			for k = 0, 2 do
				add(node, piece(V(0.56, 0.26, 0.3), look.paws, "none", "SmoothPlastic"), CF(side * 0.25, -1.4, 0.2 + k * 0.4))
			end
		end
		if look.cuffs then
			-- helle Hoodie-Buendchen
			add(node, piece(V(0.6, 0.22, 1.5), look.cuffs, "none", "Fabric"), CF(side * 0.25, -1.34, 0.7))
		end
		if look.armor then
			add(node, piece(V(0.73,0.59,1.72),look.armor,"none","Metal"), CF(side*0.32,0.16,0.15))
			for i=1,2 do
				add(node, neon(V(0.07,0.13,0.62),look.glow), CF(side*0.71,0.22-i*0.18,0.15))
			end
		end
		if look.extraWings then
			for feather = 1, 4 do
				local fan = 8 + feather * 15
				local length = 3.4 - feather * 0.3
				local tint = wingColor:Lerp(Color3.fromRGB(150, 205, 255), feather * 0.18)
				add(node, piece(V(0.3, length, 0.8), tint, "none", skinMaterial),
					CF(side * 0.35, 0.3, 0.75) * CFrame.Angles(rad(fan), 0, rad(-side * 42)) * CF(0, length * 0.46, 0))
			end
		end
	end

	if look.slowTail then
		local cream = Color3.fromRGB(240, 214, 168)
		add(TAIL, skin(V(1.1, 1.1, 1.8), wingColor), CF(0, 0, 0.9))
		add(TAIL, skin(V(0.9, 0.9, 1.4), shade(wingColor, 0.06), "none"), CF(0, 0.2, 1.9))
		add(TAIL, skin(V(0.8, 1.2, 0.8), shade(wingColor, 0.1), "none"), CF(0, 0.9, 2.6))
		add(TAIL, piece(V(1.0, 0.9, 1.0), cream, "none", "SmoothPlastic"), CF(0, 1.8, 2.6))
	elseif look.bigTail then
		for i = -1, 1 do
			add(TAIL, neon(V(0.55, 0.45, 2.4), i == 0 and look.hatColor or look.wing), CF(i * 0.42, 0.55, 0.85) * CFrame.Angles(rad(38), rad(-i * 18), 0))
		end

	elseif look.foxTail then
		local tc = look.tailColor or wingColor
		local mint = Color3.fromRGB(40, 120, 130)
		local white = Color3.fromRGB(244, 240, 240)
		-- buschiger Fuchsschwanz, schwingt nach oben und hinten
		add(TAIL, skin(V(1.2, 1.2, 1.4), tc), CF(0, 0.2, 0.7))
		add(TAIL, skin(V(1.6, 0.8, 1.8), mint, "none"), CF(0, -0.2, 2.0))
		add(TAIL, skin(V(1.9, 1.8, 1.6), shade(tc, 0.05), "none"), CF(0, 0.7, 1.9))
		add(TAIL, skin(V(2.1, 1.9, 1.5), shade(tc, 0.1), "none"), CF(0, 1.3, 3.0) * CFrame.Angles(rad(-15), 0, 0))
		-- weisse Spitze
		add(TAIL, piece(V(1.6, 1.5, 1.2), white, "none", "SmoothPlastic"), CF(0, 2.2, 4.0) * CFrame.Angles(rad(-25), 0, 0))
		add(TAIL, piece(V(0.7, 0.7, 0.7), white, "none", "SmoothPlastic"), CF(0.5, 3.0, 4.2))
		add(TAIL, piece(V(0.5, 0.5, 0.5), white, "none", "SmoothPlastic"), CF(-0.6, 1.7, 4.7))


	elseif look.sharkTail then
		local tc = look.tailColor or wingColor
		local lav = Color3.fromRGB(232, 222, 255)
		add(TAIL, skin(V(1.1, 0.9, 1.6), tc), CF(0, 0, 0.8))
		add(TAIL, skin(V(0.8, 0.8, 1.0), shade(tc, 0.08), "none"), CF(0, 0.3, 1.8))
		-- Hai-Flosse: grosser oberer Lappen, kleinerer unterer
		add(TAIL, skin(V(0.3, 2.0, 0.9), shade(tc, 0.05), "none"), CF(0, 1.3, 2.3) * CFrame.Angles(rad(-25), 0, 0))
		add(TAIL, skin(V(0.24, 1.3, 0.7), shade(tc, 0.15), "none"), CF(0, -0.2, 2.5) * CFrame.Angles(rad(25), 0, 0))
		-- helle Kristall-Spikes auf dem Schwanzansatz
		add(TAIL, piece(V(0.3, 0.3, 0.3), lav, "none", "Glass"), CF(0, 0.75, 0.9) * CFrame.Angles(rad(45), 0, 0))
		add(TAIL, piece(V(0.22, 0.22, 0.22), lav, "none", "Glass"), CF(0, 0.7, 1.5) * CFrame.Angles(rad(45), 0, 0))


	else
		local tailColor = look.tailColor or wingColor
		add(TAIL, skin(V(2, 1, 1), tailColor), CF(0, 0, 0.3))
		add(TAIL, skin(V(1, 1, 1), shade(tailColor, 0.06)), CF(0, 0.8, 0.62))
		add(TAIL, skin(V(0.6, 0.5, 0.5), shade(tailColor, 0.12), "none"), CF(0, 1.45, 0.9))
	end

	-- Beine und Paddelfuesse
	for side = -1, 1, 2 do
		local node = side < 0 and FOOT_L or FOOT_R
		add(node, piece(V(0.4, 0.75, 0.4), look.feet, "none", "SmoothPlastic"), CF(0, 0.5, 0))
		add(node, piece(V(0.95, 0.25, 1.15), look.feet, "none", "SmoothPlastic"), CF(0, 0.13, -0.3))
	end


	if look.finWings then
		for side = -1, 1, 2 do
			add(TAIL, piece(V(0.16, 1.8, 1.2), wingColor, "none", "SmoothPlastic"),
				CF(side * 0.5, 0.9, 1.0) * CFrame.Angles(rad(35), 0, rad(-side * 40)))
		end
	end

	-- Muster
	if look.spots then
		for _, o in ipairs(SPOTS_TOP) do
			add(BODY, piece(V(0.7, 0.12, 0.7), look.spots), CF(o.X, 1.06, o.Z))
		end
		for _, o in ipairs(SPOTS_SIDE) do
			for side = -1, 1, 2 do
				add(BODY, piece(V(0.12, 0.6, 0.7), look.spots), CF(side * 1.56, o.Y, o.Z))
			end
		end
	end
	if look.neonSpots then
		for _, o in ipairs(SPOTS_TOP) do
			add(BODY, neon(V(0.36, 0.1, 0.36), look.neonSpots), CF(o.X, 1.05, o.Z))
		end
		for _, o in ipairs(SPOTS_SIDE) do
			for side = -1, 1, 2 do
				add(BODY, neon(V(0.1, 0.36, 0.36), look.neonSpots), CF(side * 1.55, o.Y, o.Z))
			end
		end
	end
	if look.pocket then
		-- Kaenguru-Tasche am Bauch
		add(BODY, piece(V(1.7, 0.6, 0.14), look.pocket, "none", "Fabric"), CF(0, -0.45, -2.82))
		add(BODY, piece(V(1.76, 0.08, 0.16), look.pocket:Lerp(INK, 0.25), "none", "Fabric"), CF(0, -0.12, -2.83))
	end
	if look.cape then
		add(BODY, piece(V(3.2, 2.6, 0.3), look.cape, "none", "Fabric"), CF(0, 0.1, 2.5) * CFrame.Angles(rad(-12), 0, 0))
		add(BODY, piece(V(2.4, 0.5, 1.6), look.collar or WHITE, "top"), CF(0, 1.35, 0.4))
	end

	-- Kristall-Stacheln entlang Kopf, Ruecken und Schwanz (Dino)
	if look.spikes then
		local function spike(node: number, size: number, offset: CFrame)
			add(node, neon(V(size, size, size), look.spikes), offset * CFrame.Angles(rad(45), 0, 0))
		end
		spike(HEAD, 0.5, CF(0, 1.75, 0.55))
		spike(HEAD, 0.42, CF(0, 1.3, 1.3))
		spike(BODY, 0.6, CF(0, 1.55, -0.4))
		spike(BODY, 0.7, CF(0, 1.6, 0.5))
		spike(BODY, 0.6, CF(0, 1.5, 1.4))
		spike(TAIL, 0.45, CF(0, 1.75, 0.95))
	end

	-- Tropfen (z. B. Ketchup), die vom Kopf herunterlaufen
	if look.drips then
		local drips = {
			{x = -1.03, z = -0.5, len = 0.9}, {x = -1.03, z = 0.4, len = 0.55}, {x = 1.03, z = -0.2, len = 1.1}, {x = 1.03, z = 0.6, len = 0.6},
		}
		for _, d in ipairs(drips) do
			add(HEAD, piece(V(0.14, d.len, 0.36), look.drips, "none", "Glass"), CF(d.x, 1.1 - d.len / 2, d.z))
			add(HEAD, piece(V(0.18, 0.26, 0.46), look.drips, "none", "Glass"), CF(d.x, 1.1 - d.len, d.z))
		end
		add(HEAD, piece(V(2.04, 0.12, 2.04), look.drips, "none", "SmoothPlastic"), CF(0, 1.06, 0))
	end

	-- Schal um den Hals (mit heller Kante), ein Ende haengt vorne herunter
	if look.scarf then
		local edge = Color3.fromRGB(235, 238, 245)
		add(BODY, piece(V(2.1, 0.6, 2.0), look.scarf, "none", "Fabric"), CF(0, 0.82, -1.5))
		add(BODY, piece(V(2.14, 0.08, 2.04), edge, "none", "SmoothPlastic"), CF(0, 0.5, -1.5))
		add(BODY, piece(V(2.14, 0.08, 2.04), edge, "none", "SmoothPlastic"), CF(0, 1.14, -1.5))
		add(BODY, piece(V(0.6, 1.1, 0.2), look.scarf, "none", "Fabric"), CF(0.45, 0.2, -2.86) * CFrame.Angles(0, 0, rad(-6)))
		add(BODY, piece(V(0.66, 0.08, 0.22), edge, "none", "SmoothPlastic"), CF(0.5, -0.36, -2.86) * CFrame.Angles(0, 0, rad(-6)))
	end

	-- Mutations-Zusatzteile (Blitze, Eis, Taco ...). "Glitched" laeuft ueber look.glitchBits direkt darunter.
	if #mutations > 0 then
		MutationBuilder.addDuckParts({
			add = add, piece = piece, neon = neon,
			BODY = BODY, HEAD = HEAD, TAIL = TAIL, WING_L = WING_L, WING_R = WING_R,
		}, mutations)
	end

	-- Glitch-Effekt: Doppelbild-Kanten plus viele kleine Splitter, die zucken und blinken
	if look.glitchBits then
		local MAGENTA, CYAN, GREEN = Color3.fromRGB(255, 0, 230), Color3.fromRGB(0, 230, 255), Color3.fromRGB(0, 255, 100)
		local BLACK = Color3.fromRGB(10, 10, 14)
		local palette = {BLACK, BLACK, MAGENTA, CYAN, GREEN}
		local rng = Random.new(1337)
		-- amp = Zuckweite, rate = Schritte pro Sekunde, duty = Anteil der Zeit, in der das Teil sichtbar ist
		local function glitchPart(node: number, part: Part, offset: CFrame, amp: number, rate: number, duty: number)
			local entry = add(node, part, offset)
			entry.glitch = {phase = rng:NextNumber(0, 100), amp = amp, rate = rate, duty = duty}
		end
		-- Doppelbild-Kanten (zucken leicht, bleiben fast immer sichtbar)
		glitchPart(HEAD, neon(V(0.1, 2.0, 2.2), MAGENTA), CF(-1.5, 0.3, 0.15), 0.3, 5, 0.9)
		glitchPart(HEAD, neon(V(0.1, 1.7, 2.0), CYAN), CF(1.5, 0.1, 0.1), 0.3, 5, 0.9)
		glitchPart(BODY, neon(V(0.1, 1.8, 3.4), MAGENTA), CF(-1.62, -0.1, 0.3), 0.3, 4, 0.9)
		glitchPart(BODY, neon(V(0.1, 1.5, 3.0), CYAN), CF(1.62, -0.2, 0.4), 0.3, 4, 0.9)
		-- Viele kleine Splitter rund um Kopf, Koerper und Schwanz
		for i = 1, 40 do
			local color = palette[rng:NextInteger(1, #palette)]
			local size
			if rng:NextNumber() < 0.6 then
				size = V(rng:NextNumber(0.25, 0.6), 0.08, 0.14)
			else
				size = V(0.08, rng:NextNumber(0.2, 0.4), 0.14)
			end
			local side = rng:NextInteger(0, 1) == 0 and -1 or 1
			local node, pos
			local kind = i % 3
			if kind == 0 then
				node = HEAD
				pos = CF(side * rng:NextNumber(1.35, 1.9), rng:NextNumber(-0.8, 1.8), rng:NextNumber(-1, 1))
			elseif kind == 1 then
				node = BODY
				pos = CF(side * rng:NextNumber(1.7, 2.2), rng:NextNumber(-1, 1), rng:NextNumber(-1.5, 1.8))
			else
				node = TAIL
				pos = CF(rng:NextNumber(-0.9, 0.9), rng:NextNumber(0.2, 1.2), rng:NextNumber(0.5, 1.2))
			end
			local part = color == BLACK and piece(size, color, "none", "SmoothPlastic") or neon(size, color)
			glitchPart(node, part, pos, rng:NextNumber(0.3, 0.9), rng:NextNumber(4, 12), rng:NextNumber(0.35, 0.7))
		end
	end


	-- Entwickler-Hoodie: Kragen, Kordeln, Code auf dem Bauch, Code-Fenster am Fluegel
	if look.devHoodie then
		local cyan = Color3.fromRGB(40, 220, 255)
		local hood = look.body:Lerp(INK, 0.1)
		local codeColors = {
			Color3.fromRGB(190, 90, 240), Color3.fromRGB(60, 160, 255),
			Color3.fromRGB(255, 200, 60), Color3.fromRGB(80, 220, 110),
		}
		-- Kapuzenkragen um den Hals
		add(BODY, piece(V(2.5, 0.5, 1.7), hood, "none", "Fabric"), CF(0, 0.78, -1.3))
		-- Kordeln
		for side = -1, 1, 2 do
			add(BODY, piece(V(0.1, 0.7, 0.1), Color3.fromRGB(215, 215, 220), "none", "SmoothPlastic"), CF(side * 0.4, 0.45, -2.2))
		end
		-- Code-Zeilen auf dem Bauch: "if duck then / print(Quack!) / end"
		local lines = {{-0.15, 0.7, 1}, {-0.33, 1.1, 2}, {-0.5, 0.4, 3}, {-0.68, 1.3, 4}}
		for _, l in ipairs(lines) do
			add(BODY, neon(V(l[2] * 0.75, 0.08, 0.04), codeColors[l[3]]), CF((l[2] * 0.75 - 1.5) * 0.5 + 0.2, l[1], -2.78))
		end
		-- Code-Fenster an beiden Fluegeln
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.4, 1.3, 1.9), Color3.fromRGB(30, 30, 40), "none", "SmoothPlastic"), CF(side * 0.65, -0.3, 0.45))
			local x = side * 0.88
			add(node, neon(V(0.06, 0.14, 0.14), Color3.fromRGB(255, 70, 70)), CF(x, 0.15, -0.2))
			add(node, neon(V(0.06, 0.14, 0.14), Color3.fromRGB(255, 170, 50)), CF(x, 0.15, 0.1))
			add(node, neon(V(0.06, 0.14, 0.14), Color3.fromRGB(80, 220, 110)), CF(x, 0.15, 0.4))
			-- </> Symbol
			add(node, neon(V(0.06, 0.4, 0.1), cyan), CF(x, -0.5, 0.45) * CFrame.Angles(rad(20), 0, 0))
			add(node, neon(V(0.06, 0.1, 0.4), cyan), CF(x, -0.4, 0.05) * CFrame.Angles(rad(-35), 0, 0))
			add(node, neon(V(0.06, 0.1, 0.4), cyan), CF(x, -0.62, 0.05) * CFrame.Angles(rad(35), 0, 0))
			add(node, neon(V(0.06, 0.1, 0.4), cyan), CF(x, -0.4, 0.9) * CFrame.Angles(rad(35), 0, 0))
			add(node, neon(V(0.06, 0.1, 0.4), cyan), CF(x, -0.62, 0.9) * CFrame.Angles(rad(-35), 0, 0))
		end
		-- Code-Zeilen am Schwanz
		for i, c2 in ipairs({codeColors[2], codeColors[1], codeColors[4]}) do
			add(TAIL, neon(V(0.04, 0.1, 0.5 + i * 0.1), c2), CF(1.03, 0.1 + i * 0.2, 0.3))
		end
	end


	-- Banned-Ente: Schild am Bauch mit Text, Warnstreifen, Ketten, X am Fluegel, Pixel-X auf dem Ruecken
	if look.banned then
		local red = Color3.fromRGB(255, 40, 40)
		local darkRed = Color3.fromRGB(120, 10, 16)
		local panelColor = Color3.fromRGB(16, 16, 20)
		local chain = Color3.fromRGB(70, 68, 82)

		-- Schild mit Text (SurfaceGui), flach direkt auf dem Bauch
		local panel = piece(V(1.9, 0.98, 0.1), panelColor, "none", "SmoothPlastic")
		add(BODY, panel, CF(0, -0.25, -2.3))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(388, 200)
		gui.LightInfluence = 0
		gui.Parent = panel
		local function label(text: string, y: number, h: number, color: Color3)
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0.05, y)
			l.Size = UDim2.fromScale(0.9, h)
			l.Text = text
			l.TextColor3 = color
			l.Font = Enum.Font.Arcade
			l.TextScaled = true
			l.Parent = gui
		end
		label("You were", 0.14, 0.2, WHITE)
		label("Banned.", 0.32, 0.36, red)
		label("from Breed A Druck", 0.74, 0.14, WHITE)
		local line = Instance.new("Frame")
		line.BackgroundColor3 = red
		line.BorderSizePixel = 0
		line.Position = UDim2.fromScale(0.05, 0.7)
		line.Size = UDim2.fromScale(0.9, 0.02)
		line.Parent = gui

		-- Warnstreifen oben und unten am Schildrand
		for i = -2, 2 do
			add(BODY, neon(V(0.18, 0.07, 0.04), red), CF(i * 0.36, 0.17, -2.37) * CFrame.Angles(0, 0, rad(35)))
			add(BODY, neon(V(0.18, 0.07, 0.04), red), CF(i * 0.36, -0.67, -2.37) * CFrame.Angles(0, 0, rad(35)))
		end

		-- Ketten links und rechts am Schildrand
		for side = -1, 1, 2 do
			for i = 0, 2 do
				local link = piece(V(i % 2 == 0 and 0.24 or 0.1, 0.32, i % 2 == 0 and 0.1 or 0.24), chain, "none", "Metal")
				add(BODY, link, CF(side * 1.02, 0.05 - i * 0.3, -2.32))
			end
		end

		-- Kasten mit rotem X an beiden Fluegeln
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.45, 1.6, 1.9), panelColor, "none", "SmoothPlastic"), CF(side * 0.65, -0.3, 0.45))
			local x = side * 0.92
			add(node, neon(V(0.06, 1.1, 0.16), red), CF(x, -0.3, 0.45) * CFrame.Angles(rad(45), 0, 0))
			add(node, neon(V(0.06, 1.1, 0.16), red), CF(x, -0.3, 0.45) * CFrame.Angles(rad(-45), 0, 0))
		end
	end
	-- Rapper-Outfit: Pufferjacke, Shirt mit Schriftzug, Kette, Hose mit Streifen, Sneaker, Wangen-Tattoo
	if look.rapper then
		local puff = Color3.fromRGB(40, 40, 46)
		local silver = Color3.fromRGB(215, 220, 232)
		local logo = Color3.fromRGB(235, 235, 240)
		local black = Color3.fromRGB(20, 20, 24)

		-- Dicker Pufferkragen um den Hals
		add(BODY, piece(V(2.6, 0.8, 2.3), puff, "none", "Fabric"), CF(0, 0.8, -1.15))

		-- Jacke offen: Puffer-Haelften links und rechts der Brust, graue Reissverschlusskanten
		for side = -1, 1, 2 do
			add(BODY, piece(V(0.7, 1.15, 1.15), puff, "none", "Fabric"), CF(side * 1.3, -0.25, -2.2))
			add(BODY, piece(V(0.08, 1.1, 0.1), Color3.fromRGB(120, 120, 130), "none", "SmoothPlastic"), CF(side * 0.93, -0.25, -2.8))
			-- Puffer-Aermel
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.8, 1.4, 2.5), puff, "none", "Fabric"), CF(side * 0.4, -0.35, 0.25))
		end
		-- Kronen-Logo auf der rechten Jackenhaelfte
		crownMark(add, BODY, CF(1.3, -0.1, -2.82), 0.8, logo)

		-- Shirt-Schild mit Schriftzug
		local panel = piece(V(1.7, 0.6, 0.06), black, "none", "SmoothPlastic")
		add(BODY, panel, CF(0, -0.4, -2.79))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(340, 120)
		gui.LightInfluence = 0
		gui.Parent = panel
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Text = "DUCKRA"
		text.TextColor3 = silver
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.Parent = gui

		-- Silberkette (V-Form) mit Kronen-Anhaenger
		for side = -1, 1, 2 do
			for i = 0, 6 do
				local t = i / 6
				add(BODY, piece(V(0.2, 0.2, 0.2), silver, "none", "Metal"), CF(side * 0.8 * (1 - t), 0.75 - 0.85 * t, -1.9 - 0.9 * t))
			end
		end
		crownMark(add, BODY, CF(0, 0.2, -2.84), 0.7, silver)

		-- Hose, Streifen und Sneaker
		for side = -1, 1, 2 do
			local node = side < 0 and FOOT_L or FOOT_R
			add(node, piece(V(0.8, 0.7, 0.8), black, "none", "Fabric"), CF(0, 0.62, 0))
			for k = -1, 1 do
				add(node, piece(V(0.04, 0.7, 0.07), WHITE, "none", "SmoothPlastic"), CF(side * 0.42, 0.62, k * 0.25))
			end
			add(node, piece(V(0.04, 0.12, 0.5), INK, "none", "SmoothPlastic"), CF(side * 0.49, 0.15, -0.3))
		end

		-- Kronen-Tattoo mit Traenen auf der Wange
		crownMark(add, HEAD, CF(1.03, -0.1, -0.1) * CFrame.Angles(0, rad(-90), 0), 0.55, INK)
		for _, dz in ipairs({-0.1, 0.1}) do
			add(HEAD, piece(V(0.04, 0.22, 0.07), INK, "none", "SmoothPlastic"), CF(1.03, -0.45, dz))
		end
	end


	-- Burger-Ente: Brötchen, Patty, Käse, Tomate, Salat, Brötchen-Oberteil mit Sesam
	if look.burger then
		local bun = Color3.fromRGB(236, 152, 52)
		local patty = Color3.fromRGB(96, 50, 28)
		local cheese = Color3.fromRGB(255, 205, 40)
		local tomato = Color3.fromRGB(220, 48, 38)
		local lettuce = Color3.fromRGB(126, 200, 40)
		local seed = Color3.fromRGB(255, 236, 170)
		local function slab(w: number, h: number, l: number, y: number, z: number, color: Color3)
			add(BODY, piece(V(w, h, l), color, "none", "SmoothPlastic"), CF(0, y, z))
		end
		slab(3.2, 0.5, 4.2, -0.75, 0.2, bun)
		slab(3.3, 0.4, 4.3, -0.32, 0.2, patty)
		slab(3.4, 0.16, 4.4, -0.04, 0.2, cheese)
		for side = -1, 1, 2 do
			for _, z in ipairs({-0.6, 0.9}) do
				add(BODY, piece(V(0.12, 0.4, 0.5), cheese, "none", "SmoothPlastic"), CF(side * 1.7, -0.25, z))
			end
		end
		for _, x in ipairs({-0.8, 0.7}) do
			add(BODY, piece(V(0.5, 0.4, 0.12), cheese, "none", "SmoothPlastic"), CF(x, -0.25, -2.0))
		end
		slab(3.3, 0.22, 4.3, 0.18, 0.2, tomato)
		slab(3.5, 0.3, 4.5, 0.44, 0.2, lettuce)
		for i = -3, 3 do
			for side = -1, 1, 2 do
				add(BODY, piece(V(0.35, 0.35, 0.35), i % 2 == 0 and lettuce or lettuce:Lerp(WHITE, 0.2), "none", "SmoothPlastic"), CF(side * 1.8, 0.4, i * 0.6 + 0.2))
			end
		end
		-- Brötchen-Oberteil auf dem Rücken
		slab(3.2, 0.7, 3.4, 0.95, 0.5, bun)
		slab(2.6, 0.45, 3.2, 1.525, 0.5, bun)
		for _, p in ipairs({{-0.6, -0.3}, {0.5, 0.1}, {-0.2, 1.0}, {0.7, 1.2}, {-0.7, 0.8}, {0.2, -0.6}, {0, 0.4}}) do
			add(BODY, piece(V(0.3, 0.1, 0.2), seed, "none", "SmoothPlastic"), CF(p[1], 1.78, p[2]))
		end
		for _, p in ipairs({{-1.45, 0}, {1.45, 0.8}, {-1.45, 1.6}, {1.45, -0.2}}) do
			add(BODY, piece(V(0.3, 0.1, 0.2), seed, "none", "SmoothPlastic"), CF(p[1], 1.32, p[2]))
		end
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.1, 0.18, 0.3), seed, "none", "SmoothPlastic"), CF(side * 0.52, -0.1, 0))
			add(node, piece(V(0.1, 0.18, 0.3), seed, "none", "SmoothPlastic"), CF(side * 0.52, -0.5, 0.7))
		end
	end

	-- Kaktus-Ente: dunkle Rippen, helle Gesichtsfläche, Stacheln
	if look.cactus then
		local stripe = Color3.fromRGB(60, 120, 30)
		local spine = Color3.fromRGB(240, 220, 160)
		add(HEAD, piece(V(1.8, 1.0, 0.03), Color3.fromRGB(200, 232, 100), "none", "SmoothPlastic"), CF(0, 0.3, -1.015))
		for side = -1, 1, 2 do
			for _, z in ipairs({-1.2, -0.2, 0.8, 1.8}) do
				add(BODY, piece(V(0.1, 2.02, 0.22), stripe, "none", "SmoothPlastic"), CF(side * 1.5, 0, z))
			end
			for _, z in ipairs({-0.4, 0.5}) do
				add(HEAD, piece(V(0.1, 2.02, 0.22), stripe, "none", "SmoothPlastic"), CF(side * 1.0, 0.1, z))
			end
			for _, p in ipairs({{0.4, -0.8}, {-0.4, 0.4}, {0.5, 1.4}, {-0.5, 1.8}}) do
				add(BODY, piece(V(0.3, 0.14, 0.14), spine, "none", "SmoothPlastic"), CF(side * 1.6, p[1], p[2]))
			end
			for _, p in ipairs({{0.7, -0.3}, {-0.3, 0.5}}) do
				add(HEAD, piece(V(0.3, 0.14, 0.14), spine, "none", "SmoothPlastic"), CF(side * 1.1, p[1], p[2]))
			end
		end
		for _, p in ipairs({{-0.5, 0}, {0.6, 0.8}, {-0.3, 1.6}}) do
			add(BODY, piece(V(0.14, 0.3, 0.14), spine, "none", "SmoothPlastic"), CF(p[1], 1.55, p[2]))
		end
	end

	-- Schoko-Ente: Tafel-Quadrate, goldene Folie unten, Streusel
	if look.chocolate then
		local tileC = look.body:Lerp(WHITE, 0.14)
		local tileHi = look.body:Lerp(WHITE, 0.28)
		local foil = Color3.fromRGB(226, 182, 82)
		local foilDark = Color3.fromRGB(190, 146, 56)
		local pink = Color3.fromRGB(255, 130, 176)
		local sprinkle = {pink, Color3.fromRGB(150, 230, 200), Color3.fromRGB(255, 226, 110), WHITE}

		local function plate(node: number, size: Vector3, inner: Vector3, cf: CFrame, lift: CFrame)
			add(node, piece(size, tileC, "none", "SmoothPlastic"), cf)
			add(node, piece(inner, tileHi, "none", "SmoothPlastic"), cf * lift)
		end

		-- Rueckentafel: 2 x 3 Quadrate
		for ix = -1, 1, 2 do
			for iz = 0, 2 do
				plate(BODY, V(0.82, 0.14, 0.82), V(0.54, 0.1, 0.54), CF(ix * 0.5, 1.46, -0.5 + iz * 0.9), CF(0, 0.1, 0))
			end
		end

		-- Brust: zwei Quadrate
		for ix = -1, 1, 2 do
			plate(BODY, V(0.82, 0.82, 0.1), V(0.54, 0.54, 0.1), CF(ix * 0.5, -0.25, -2.78), CF(0, 0, -0.08))
		end

		-- Streusel auf dem Ruecken
		for i, p in ipairs({{-0.7, -0.6}, {0.6, -0.2}, {-0.3, 0.8}, {0.8, 1.0}, {-0.8, 1.5}, {0.3, 1.6}, {0.1, 0.1}}) do
			add(BODY, piece(V(0.24, 0.07, 0.09), sprinkle[(i - 1) % 4 + 1], "none", "SmoothPlastic"), CF(p[1], 1.58, p[2]) * CFrame.Angles(0, rad(i * 41), 0))
		end

		-- Folie unten: Metallband, rosa Streifen, zerknitterter Rand
		local wrap = piece(V(3.1, 0.92, 4.1), foil, "none", "Metal")
		wrap.Reflectance = 0.25
		add(BODY, wrap, CF(0, -0.56, 0.2))
		add(BODY, piece(V(3.14, 0.18, 4.14), pink, "none", "SmoothPlastic"), CF(0, -0.56, 0.2))
		for i, z in ipairs({-1.5, -0.9, -0.3, 0.3, 0.9, 1.5, 2.1}) do
			for side = -1, 1, 2 do
				add(BODY, piece(V(0.16, 0.22, 0.36), i % 2 == 0 and foil or foilDark, "none", "Metal"), CF(side * 1.56, -0.08 + (i % 2) * 0.1, z))
			end
		end
		for i, x in ipairs({-1.2, -0.6, 0, 0.6, 1.2}) do
			add(BODY, piece(V(0.36, 0.22, 0.16), i % 2 == 0 and foil or foilDark, "none", "Metal"), CF(x, -0.08 + (i % 2) * 0.1, 2.26))
		end

		-- Seitenquadrate vorne und hinten, ausserhalb der Fluegel
		for side = -1, 1, 2 do
			for _, z in ipairs({-1.35, 1.85}) do
				plate(BODY, V(0.12, 0.7, 0.7), V(0.1, 0.44, 0.44), CF(side * 1.53, 0.45, z), CF(side * 0.06, 0, 0))
			end

			-- Fluegel: 2 x 3 Quadrate
			local node = side < 0 and WING_L or WING_R
			for iy = 0, 1 do
				for iz = 0, 2 do
					plate(node, V(0.12, 0.46, 0.64), V(0.1, 0.28, 0.4), CF(side * 0.53, -0.2 - iy * 0.5, -0.5 + iz * 0.75), CF(side * 0.06, 0, 0))
				end
			end
		end
	end

	-- Schokokuchen-Ente: Schoko-Boden, Glasur mit Tropfen, Streusel
	if look.cake then
		local sponge = Color3.fromRGB(92, 46, 24)
		local icing = Color3.fromRGB(110, 58, 30)
		local chip = Color3.fromRGB(70, 34, 18)
		add(BODY, piece(V(3.1, 0.7, 4.1), sponge, "none", "SmoothPlastic"), CF(0, -0.65, 0.2))
		for _, p in ipairs({{-1.56, -0.7, -0.8}, {1.56, -0.5, 0.6}, {-1.56, -0.8, 1.6}, {1.56, -0.8, -0.9}}) do
			add(BODY, piece(V(0.06, 0.18, 0.3), chip, "none", "SmoothPlastic"), CF(p[1], p[2], p[3]))
		end
		add(BODY, piece(V(3.2, 0.5, 4.2), icing, "none", "SmoothPlastic"), CF(0, 0.9, 0.2))
		add(BODY, piece(V(2.2, 0.4, 3.2), icing, "none", "SmoothPlastic"), CF(0, 1.25, 0.45))
		for side = -1, 1, 2 do
			for _, z in ipairs({-1.0, 0.0, 1.0, 1.9}) do
				add(BODY, piece(V(0.1, 0.6, 0.5), icing, "none", "SmoothPlastic"), CF(side * 1.62, 0.45, z))
			end
		end
		for _, x in ipairs({-1.0, 0, 1.0}) do
			add(BODY, piece(V(0.5, 0.6, 0.1), icing, "none", "SmoothPlastic"), CF(x, 0.45, -1.92))
		end
		for _, p in ipairs({{-0.5, -0.3}, {0.6, 0.4}, {-0.2, 1.3}, {0.5, 1.6}}) do
			add(BODY, piece(V(0.4, 0.1, 0.25), chip, "none", "SmoothPlastic"), CF(p[1], 1.5, p[2]))
		end
	end


	-- Hebel-Ente: grauer Sockel auf dem Ruecken, schraege Stange, roter Griff mit Schriftzug
	if look.lever then
		local grey = Color3.fromRGB(160, 156, 148)
		local darkGrey = Color3.fromRGB(96, 96, 100)
		local rodColor = Color3.fromRGB(176, 174, 168)
		local red = Color3.fromRGB(226, 40, 24)
		local darkRed = Color3.fromRGB(176, 24, 14)

		-- Sockel mit Knoepfen an den Seiten und Gelenk oben
		add(BODY, piece(V(1.0, 0.7, 1.0), grey, "none", "SmoothPlastic"), CF(0, 1.65, 0.3))
		add(BODY, piece(V(0.5, 0.4, 0.5), darkGrey, "none", "SmoothPlastic"), CF(0, 2.1, 0.3))
		for side = -1, 1, 2 do
			add(BODY, piece(V(0.1, 0.3, 0.3), darkGrey, "none", "SmoothPlastic"), CF(side * 0.55, 1.65, 0.45))
		end

		-- Stange: 45 Grad nach hinten oben
		local tilt = CFrame.Angles(rad(45), 0, 0)
		add(BODY, piece(V(0.25, 2.4, 0.25), rodColor, "none", "SmoothPlastic"), CF(0, 2.85, 1.15) * tilt)

		-- Griff am Ende der Stange, leicht nach oben geneigt
		local grip = CF(0, 4.0, 3.0) * CFrame.Angles(rad(-12), 0, 0)
		local handle = piece(V(0.8, 0.8, 2.6), red, "none", "SmoothPlastic")
		add(BODY, handle, grip)
		add(BODY, piece(V(0.9, 0.9, 0.2), darkRed, "none", "SmoothPlastic"), grip * CF(0, 0, -1.3))
		add(BODY, piece(V(0.9, 0.9, 0.2), darkRed, "none", "SmoothPlastic"), grip * CF(0, 0, 1.3))

		-- Schriftzug auf beiden Seiten des Griffs
		for _, face in ipairs({Enum.NormalId.Right, Enum.NormalId.Left}) do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(312, 96)
			gui.LightInfluence = 0
			gui.Parent = handle
			local text = Instance.new("TextLabel")
			text.BackgroundTransparency = 1
			text.Size = UDim2.fromScale(1, 1)
			text.Text = "Hebelnik"
			text.TextColor3 = WHITE
			text.Font = Enum.Font.GothamBlack
			text.TextScaled = true
			text.Parent = gui
		end
	end


	-- Demon-Ente: Fledermausfluegel, Schulterplatten, Stacheln, Kette mit Totenkopf, Teufelsschwanz
	if look.demon then
		local lava = look.glow or Color3.fromRGB(255, 90, 30)
		local metal = Color3.fromRGB(150, 128, 134)
		local boneC = Color3.fromRGB(70, 44, 48)
		local darkBody = look.body:Lerp(INK, 0.2)
		local skull = Color3.fromRGB(245, 225, 170)
		local chainColor = Color3.fromRGB(96, 80, 86)
		local tailC = look.tailColor or wingColor
		local wBase, wEdge = Color3.fromRGB(150, 24, 20), Color3.fromRGB(255, 130, 40)

		local function spike(node: number, cf: CFrame)
			add(node, piece(V(0.5, 0.3, 0.5), metal, "none", "Metal"), cf * CF(0, 0.15, 0))
			add(node, piece(V(0.36, 0.3, 0.36), metal, "none", "Metal"), cf * CF(0, 0.4, 0))
			add(node, piece(V(0.2, 0.3, 0.2), metal:Lerp(WHITE, 0.3), "none", "Metal"), cf * CF(0, 0.65, 0))
		end

		-- Membran-Dreieck aus duennen Neon-Streifen, Farbverlauf von dunkel (Handgelenk) nach hell (Rand)
		local function membrane(node: number, a: Vector3, b: Vector3, c2: Vector3)
			local N = 5
			local step = ((b - a):Cross(c2 - a).Magnitude / (c2 - b).Magnitude) / N
			for k = 1, N do
				local tm = (k - 0.5) / N
				local p = a + (b - a) * tm
				local q = a + (c2 - a) * tm
				local depth = k % 2 == 0 and 0.14 or 0.1
				add(node, neon(V(step * 1.06, depth, (q - p).Magnitude + 0.06), wBase:Lerp(wEdge, tm)), CFrame.lookAt((p + q) / 2, q, UP_Z))
			end
		end

		local WZ = 0.9
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			local function P(x: number, y: number): Vector3
				return V(x * side, y, WZ)
			end

			-- Fledermausfluegel: Schulter, Handgelenk, vier Finger, Membran dazwischen
			local S, W, B = P(0.25, 0.55), P(2.1, 3.1), P(0.3, -0.4)
			local tips = {P(4.6, 3.5), P(5.0, 1.7), P(4.0, -0.2), P(2.5, -1.0)}
			membrane(node, W, tips[1], tips[2])
			membrane(node, W, tips[2], tips[3])
			membrane(node, W, tips[3], tips[4])
			membrane(node, W, tips[4], B)
			membrane(node, W, B, S)
			seg(add, node, S, W, 0.36, 0.36, boneC, "SmoothPlastic", UP_Z)
			for _, tip in ipairs(tips) do
				seg(add, node, W, tip, 0.24, 0.28, boneC, "SmoothPlastic", UP_Z)
				seg(add, node, tip, tip + (tip - W).Unit * 0.6, 0.14, 0.14, metal, "Metal", UP_Z)
			end
			add(node, piece(V(0.55, 0.55, 0.55), boneC, "none", "SmoothPlastic"), CF(W))
			seg(add, node, W, W + V(0.35 * side, 0.7, 0), 0.16, 0.16, metal, "Metal", UP_Z)

			-- Schulterplatte (zweistufig) mit drei Stacheln und Lava-Emblem
			add(node, piece(V(0.9, 0.4, 1.7), darkBody, "none", "Metal"), CF(side * 0.4, 0.45, 0.2))
			add(node, piece(V(0.7, 0.3, 1.3), darkBody:Lerp(WHITE, 0.08), "none", "Metal"), CF(side * 0.3, 0.8, 0.2))
			for _, z in ipairs({-0.3, 0.2, 0.7}) do
				spike(node, CF(side * 0.3, 0.95, z) * CFrame.Angles(0, 0, rad(-side * 20)))
			end
			add(node, neon(V(0.06, 0.34, 0.12), lava), CF(side * 0.88, 0.45, 0.2))
			add(node, neon(V(0.06, 0.18, 0.1), lava), CF(side * 0.88, 0.6, -0.05) * CFrame.Angles(rad(30), 0, 0))
			add(node, neon(V(0.06, 0.18, 0.1), lava), CF(side * 0.88, 0.6, 0.45) * CFrame.Angles(rad(-30), 0, 0))

			-- Lava-Riss auf dem Fluegelansatz (Ebene Y/Z)
			local wing_pts = {{0.1, -0.6}, {-0.1, -0.2}, {0.0, 0.3}, {-0.4, 0.7}, {-0.6, 1.1}}
			for i = 1, #wing_pts - 1 do
				local a, b = wing_pts[i], wing_pts[i + 1]
				seg(add, node, V(side * 0.52, a[1], a[2]), V(side * 0.52, b[1], b[2]), 0.07, 0.07, lava, "Neon", UP_X)
			end

			-- Lava-Riss auf dem Ruecken (Ebene X/Z)
			local back_pts = {{0.5, -0.3}, {0.7, 0.3}, {0.4, 0.8}, {0.65, 1.4}, {0.4, 1.9}}
			for i = 1, #back_pts - 1 do
				local a, b = back_pts[i], back_pts[i + 1]
				seg(add, BODY, V(side * a[1], 1.42, a[2]), V(side * b[1], 1.42, b[2]), 0.08, 0.05, lava, "Neon")
			end

			-- Lava-Riss auf der Brust (Ebene X/Y)
			local chest_pts = {{0.7, 0.2}, {0.5, 0.0}, {0.75, -0.25}, {0.55, -0.5}, {0.8, -0.7}}
			for i = 1, #chest_pts - 1 do
				local a, b = chest_pts[i], chest_pts[i + 1]
				seg(add, BODY, V(side * a[1], a[2], -2.77), V(side * b[1], b[2], -2.77), 0.07, 0.05, lava, "Neon", UP_Z)
			end

			-- Stacheln: Ruecken und Brust (nach vorne)
			spike(BODY, CF(side * 0.6, 1.4, 0.5))
			spike(BODY, CF(side * 0.72, -0.5, -2.76) * CFrame.Angles(rad(-90), 0, 0))

			-- Kette (halbe U-Form, das mittlere Glied kommt einmal unten)
			for i = 0, 4 do
				local t = i / 5
				local x = side * 1.0 * (1 - t)
				local y = 0.18 - 0.48 * math.sin(t * math.pi / 2)
				local link = i % 2 == 0 and V(0.3, 0.26, 0.1) or V(0.1, 0.26, 0.3)
				add(BODY, piece(link, chainColor, "none", "Metal"), CF(x, y, -2.82))
			end
		end
		add(BODY, piece(V(0.1, 0.26, 0.3), chainColor, "none", "Metal"), CF(0, -0.3, -2.82))

		-- Totenkopf-Anhaenger
		add(BODY, piece(V(0.5, 0.44, 0.14), skull, "none", "SmoothPlastic"), CF(0, -0.52, -2.86))
		add(BODY, piece(V(0.34, 0.16, 0.14), skull, "none", "SmoothPlastic"), CF(0, -0.82, -2.86))
		for side = -1, 1, 2 do
			add(BODY, neon(V(0.12, 0.12, 0.06), lava), CF(side * 0.12, -0.46, -2.95))
			add(BODY, piece(V(0.05, 0.12, 0.06), INK, "none", "SmoothPlastic"), CF(side * 0.08, -0.83, -2.94))
		end
		add(BODY, piece(V(0.08, 0.1, 0.06), INK, "none", "SmoothPlastic"), CF(0, -0.62, -2.94))

		-- Leuchtender Lava-Sockel unter dem Koerper
		add(BODY, neon(V(3.2, 0.16, 4.2), lava), CF(0, -1.42, 0.2))

		-- Teufelsschwanz: geschwungen, Lava-Ringe, Pfeilspitze aus zwei gekreuzten Rauten
		local tp = {V(0, 0.2, 0.3), V(0, -0.2, 2.4), V(0, 0.6, 3.5), V(0, 2.5, 2.9)}
		curve(add, TAIL, tp, {n = 9, w0 = 0.5, w1 = 0.28, color = tailC, material = "SmoothPlastic", up = UP_X, glow = lava, ringEvery = 3})
		local tdir = (tp[4] - tp[3]).Unit
		local tc = tp[4] + tdir * 0.45
		local base = CFrame.lookAt(tc, tc + tdir, UP_X)
		add(TAIL, piece(V(0.56, 0.2, 0.56), metal, "none", "Metal"), base * CFrame.Angles(0, rad(45), 0))
		add(TAIL, piece(V(0.2, 0.56, 0.56), metal, "none", "Metal"), base * CFrame.Angles(rad(45), 0, 0))
		add(TAIL, neon(V(0.3, 0.24, 0.3), lava), base * CFrame.Angles(0, rad(45), 0))
	end

	-- Hacker-Ente: Hoodie-Kragen, Aermel mit Haenden, Laptop, Totenkopf-Fluegel, Schaltkreis-Linien
	if look.hacker then
		local green = look.glow or Color3.fromRGB(40, 255, 110)
		local greenDim = Color3.fromRGB(30, 180, 80)
		local gray = Color3.fromRGB(44, 46, 56)
		local darkGray = Color3.fromRGB(30, 32, 40)
		local hoodC = look.body:Lerp(INK, 0.1)
		local handC = look.head
		local metalGrey = Color3.fromRGB(150, 156, 170)

		-- Kragen mit Neon-Kante
		add(BODY, piece(V(2.5, 0.5, 1.7), hoodC, "none", "Fabric"), CF(0, 0.78, -1.3))
		add(BODY, neon(V(2.3, 0.1, 0.06), green), CF(0, 0.78, -2.18))

		-- Neon-Saum an den Rumpfseiten
		for side = -1, 1, 2 do
			add(BODY, neon(V(0.06, 0.1, 3.4), green), CF(side * 1.52, -0.75, 0.2))
		end

		-- Laptop: Tastatur zur Ente hin, Deckel vorne mit Pixel-Enten-Logo
		add(BODY, piece(V(2.4, 0.14, 1.5), gray, "none", "Metal"), CF(0, -0.45, -3.7))
		add(BODY, neon(V(2.4, 0.04, 0.05), green), CF(0, -0.45, -2.96))
		for ix = -2, 2 do
			for iz = 0, 2 do
				add(BODY, neon(V(0.3, 0.05, 0.2), (ix + iz) % 2 == 0 and green or greenDim), CF(ix * 0.42, -0.34, -3.35 - iz * 0.3))
			end
		end
		-- Deckel am vorderen Rand, leicht nach hinten geneigt
		local lid = CF(0, 0.17, -4.45) * CFrame.Angles(rad(-15), 0, 0)
		add(BODY, piece(V(2.4, 1.1, 0.12), darkGray, "none", "Metal"), lid)
		add(BODY, neon(V(2.4, 0.06, 0.14), green), lid * CF(0, 0.55, 0))
		local logo = {"..XX.", "..XXX", "XXXX.", "XXXX.", ".XX.."}
		for r, row in ipairs(logo) do
			for col = 1, 5 do
				if row:sub(col, col) == "X" then
					add(BODY, neon(V(0.17, 0.17, 0.04), green), lid * CF(-(col - 3) * 0.17, (3 - r) * 0.17, -0.07))
				end
			end
		end

		-- Schaltkreis-Linie auf dem Ruecken (Ebene X/Z)
		for side = -1, 1, 2 do
			trace(add, BODY, mapPts({{0.35, 0.2}, {0.35, 0.7}, {0.8, 0.7}, {0.8, 1.4}, {0.4, 1.4}, {0.4, 1.9}}, function(x, z)
				return V(side * x, 1.43, z)
			end), 0.08, green, UP_Y)
		end


		-- Quergurt im Nacken schliesst die Schlaufe
		add(BODY, piece(V(2.24, 0.12, 0.3), Color3.fromRGB(34, 36, 44), "none", "Fabric"), CF(0, 1.08, -0.6))
		add(BODY, neon(V(2.24, 0.04, 0.06), green), CF(0, 1.15, -0.6))
		local skullRows = {".XXX.", "XXXXX", "X.X.X", ".XXX.", ".X.X."}
		local cell = 0.18
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R

			-- Laptop-Gurt: ueber den Kragen, vorne herunter zum Laptop
			local strapC = Color3.fromRGB(34, 36, 44)
			local gx = side * 1.12
			local a = V(gx, 1.08, -0.6)
			local b = V(gx, 1.08, -2.0)
			local c3 = V(gx, -0.38, -3.1)
			seg(add, BODY, a, b, 0.3, 0.12, strapC, "Fabric", UP_Y)
			seg(add, BODY, b, c3, 0.3, 0.12, strapC, "Fabric", UP_Y)
			-- Neon-Kante in der Mitte der Gurte
			seg(add, BODY, a + V(0, 0.07, 0), b + V(0, 0.07, 0), 0.06, 0.04, green, "Neon", UP_Y)
			seg(add, BODY, b + V(0, 0, -0.04), c3 + V(0, 0, -0.04), 0.06, 0.04, green, "Neon", UP_Y)

			-- Schnalle mitten am Gurt: Metallrahmen, dunkle Mitte, Dorn
			local mid = (b + c3) / 2
			local buckle = CFrame.lookAt(mid, c3, UP_Y)
			add(BODY, piece(V(0.46, 0.14, 0.5), metalGrey, "none", "Metal"), buckle)
			add(BODY, piece(V(0.3, 0.16, 0.3), strapC, "none", "SmoothPlastic"), buckle)
			add(BODY, piece(V(0.06, 0.2, 0.34), metalGrey, "none", "Metal"), buckle)

			-- Clip am Laptop
			add(BODY, piece(V(0.36, 0.3, 0.36), metalGrey, "none", "Metal"), CF(c3))

			-- Panel am Fluegel mit Totenkopf aus Neon-Pixeln
			add(node, piece(V(0.4, 1.3, 1.9), gray, "none", "SmoothPlastic"), CF(side * 0.65, -0.3, 0.45))
			add(node, neon(V(0.08, 0.1, 1.7), green), CF(side * 0.86, 0.3, 0.45))
			for r, row in ipairs(skullRows) do
				for col = 1, 5 do
					if row:sub(col, col) == "X" then
						add(node, neon(V(0.06, cell, cell), green), CF(side * 0.9, -0.3 + (3 - r) * cell, 0.45 + (col - 3) * cell))
					end
				end
			end
		end
	end


	-- Geisterfeuer-Ente: dunkler Koerper mit leuchtenden Flammenmustern, Wirbel-Fluegel, Feuerbueschel
	if look.spirit then
		local mint, light, blue = SP_MINT, SP_LIGHT, SP_BLUE
		local panelC = look.wing:Lerp(mint, 0.1)

		-- Muster auf Brust, Ruecken und Koerperseiten
		for side = -1, 1, 2 do
			-- Brust (Ebene X/Y)
			trace(add, BODY, mapPts({{0.55, 0.05}, {0.15, 0.05}, {0.15, -0.3}, {0.6, -0.3}, {0.6, -0.65}, {0.1, -0.65}}, function(x, y)
				return V(side * x, y, -2.8)
			end), 0.14, mint, UP_Z)

			-- Ruecken (Ebene X/Z)
			trace(add, BODY, mapPts({{0.35, -0.6}, {0.35, 0.2}, {0.75, 0.2}, {0.75, 0.9}, {0.35, 0.9}, {0.35, 1.6}}, function(x, z)
				return V(side * x, 1.43, z)
			end), 0.14, mint, UP_Y)

			-- Koerperseite hinten und vorne, ausserhalb des Fluegels (Ebene Y/Z)
			trace(add, BODY, mapPts({{0.8, 1.6}, {0.2, 1.6}, {0.2, 2.0}, {-0.5, 2.0}}, function(y, z)
				return V(side * 1.53, y, z)
			end), 0.14, mint, UP_X)
			trace(add, BODY, mapPts({{0.6, -1.7}, {0.6, -1.1}, {0.1, -1.1}, {0.1, -1.7}}, function(y, z)
				return V(side * 1.53, y, z)
			end), 0.14, mint, UP_X)
		end

		-- Funken-Punkte
		for _, d in ipairs({
			{1.55, -0.7, -1.2}, {-1.55, -0.4, 1.9}, {1.55, 0.5, 1.85}, {-1.55, -0.8, -1.0},
			{0.2, 1.45, -0.2}, {-0.7, 1.45, 1.2}, {0.5, 1.45, 1.6}, {-0.35, -0.45, -2.82}, {0.7, 0.1, -2.82},
			}) do
			add(BODY, neon(V(0.2, 0.2, 0.2), light), CF(d[1], d[2], d[3]))
		end

		-- Feuerzungen am Boden: seitlich und vorne
		for side = -1, 1, 2 do
			for _, z in ipairs({-1.2, 0.4, 1.7}) do
				flame(add, BODY, CF(side * 1.5, -0.95, z) * CFrame.Angles(0, 0, rad(-side * 100)), 0.9, 0.4, mint, blue, 0.1)
			end
			flame(add, BODY, CF(side * 0.6, -0.8, -2.7) * CFrame.Angles(rad(-100), 0, 0), 0.7, 0.35, mint, blue, 0.1)
		end

		-- Feuerbueschel auf dem Ruecken
		flame(add, BODY, CF(-0.6, 1.4, 0.2), 0.9, 0.4, mint, light, -0.3)
		flame(add, BODY, CF(0.6, 1.4, 0.2), 0.9, 0.4, mint, light, 0.3)
		flame(add, BODY, CF(0, 1.4, 1.4), 1.0, 0.45, mint, blue, 0.15)

		-- Fluegel: dunkles Panel mit Spiral-Wirbel und Flammen an den Kanten
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.4, 1.4, 2.0), panelC, "none", "SmoothPlastic"), CF(side * 0.62, -0.3, 0.45))

			local spiral = {}
			for i = 0, 14 do
				local t = i / 14
				local a = t * math.pi * 2.6
				local r = 0.1 + t * 0.45
				table.insert(spiral, V(side * 0.86, -0.3 + math.sin(a) * r, 0.45 + math.cos(a) * r * 1.1))
			end
			trace(add, node, spiral, 0.12, mint, UP_X)
			add(node, neon(V(0.1, 0.2, 0.2), light), CF(side * 0.88, -0.3, 0.45))
			add(node, neon(V(0.1, 0.16, 0.16), light), CF(side * 0.88, -0.75, 1.1))

			flame(add, node, CF(side * 0.55, 0.3, -0.2) * CFrame.Angles(0, 0, rad(-side * 35)), 1.0, 0.4, mint, light, 0.2)
			flame(add, node, CF(side * 0.55, 0.3, 0.9) * CFrame.Angles(0, 0, rad(-side * 50)), 1.2, 0.45, mint, blue, 0.2)
			flame(add, node, CF(side * 0.55, -0.1, 1.5) * CFrame.Angles(rad(70), 0, rad(-side * 20)), 0.9, 0.4, mint, blue, 0.1)
			flame(add, node, CF(side * 0.55, -0.9, 0.4) * CFrame.Angles(0, 0, rad(-side * 120)), 0.8, 0.35, mint, light, 0.1)
		end

		-- Schwanz: grosses dreiteiliges Feuer
		flame(add, TAIL, CF(0, 1.6, 0.9), 1.6, 0.7, mint, blue, 0.1)
		flame(add, TAIL, CF(-0.5, 1.2, 0.7), 1.2, 0.45, mint, light, -0.3)
		flame(add, TAIL, CF(0.5, 1.2, 0.7), 1.2, 0.45, mint, light, 0.3)
	end


	-- Kristallfeuer-Ente: Kristallschild, Splitter, gefaecherte Kristall-Fluegel, Flammen, Gold
	if look.azure then
		local cyan, light, deep, mid, gold = AZ_CYAN, AZ_LIGHT, AZ_DEEP, AZ_MID, AZ_GOLD

		-- Brust: heller Kristallschild mit Bloecken und Edelsteinen
		add(BODY, piece(V(1.6, 1.0, 0.1), cyan:Lerp(light, 0.25), "none", "Glass"), CF(0, -0.2, -2.8))
		for _, p in ipairs({{-0.55, 0.15}, {0.5, 0.0}, {-0.3, -0.45}, {0.4, -0.5}}) do
			add(BODY, piece(V(0.4, 0.4, 0.16), mid, "none", "Glass"), CF(p[1], p[2], -2.9))
		end
		gem(add, BODY, CF(0.45, -0.3, -3.0), 0.34)
		gem(add, BODY, CF(-0.5, 0.1, -3.0), 0.28)

		for side = -1, 1, 2 do
			-- Splitter auf dem Ruecken und leuchtende Linie
			for i, z in ipairs({-0.4, 0.6, 1.5}) do
				shard(add, BODY, CF(side * 0.65, 1.4, z) * CFrame.Angles(0, 0, rad(-side * 12)), 0.8 + (i % 2) * 0.3, 0.42, i % 2 == 0 and mid or deep)
			end
			trace(add, BODY, mapPts({{0.3, -0.6}, {0.3, 0.1}, {1.0, 0.1}, {1.0, 0.9}, {0.35, 0.9}, {0.35, 1.8}}, function(x, z)
				return V(side * x, 1.43, z)
			end), 0.12, cyan, UP_Y)

			-- Kristalle an den Koerperseiten (vorne und hinten, ausserhalb der Fluegel)
			for _, p in ipairs({{0.4, -1.5}, {-0.4, -1.2}, {0.3, 1.9}, {-0.4, 1.7}}) do
				add(BODY, piece(V(0.22, 0.6, 0.6), mid, "none", "Glass"), CF(side * 1.56, p[1], p[2]))
			end
			gem(add, BODY, CF(side * 1.66, -0.1, -1.4) * CFrame.Angles(0, rad(90), 0), 0.3)
			gem(add, BODY, CF(side * 1.66, 0.2, 1.85) * CFrame.Angles(0, rad(90), 0), 0.3)

			-- Flammen am Boden
			for _, z in ipairs({-1.2, 1.2}) do
				flame(add, BODY, CF(side * 1.5, -0.9, z) * CFrame.Angles(0, 0, rad(-side * 100)), 1.0, 0.45, cyan, mid, 0.1)
			end

			-- Fluegel: zwei gefaecherte Lagen aus Kristall-Federn
			local node = side < 0 and WING_L or WING_R
			for layer = 0, 1 do
				for i = 0, 5 do
					local up = -15 + i * 14 + layer * 7
					local len = (3.4 - math.abs(i - 3) * 0.3) * (1 - layer * 0.22)
					local base = CF(side * (0.55 + layer * 0.4), 0.2 - layer * 0.12, 0.45) * CFrame.Angles(-rad(up), 0, 0)
					add(node, piece(V(0.32, 0.7, len), (i + layer) % 2 == 0 and deep or mid, "none", "Glass"), base * CF(0, 0, len / 2))
					add(node, neon(V(0.12, 0.14, len * 0.85), cyan), base * CF(0, 0.36, len / 2))
					-- Edelsteine auf der ersten Lage
					if layer == 0 and (i == 1 or i == 3) then
						gem(add, node, base * CF(side * 0.2, 0.15, len * 0.6) * CFrame.Angles(0, rad(90), 0), 0.34)
					end
				end
			end

			-- Flammen, die ueber die Fluegel nach hinten streichen
			for k, angle in ipairs({40, 65, 90, 112}) do
				flame(add, node, CF(side * 0.7, 0.5 - k * 0.1, 0.4) * CFrame.Angles(rad(angle), 0, 0), 2.2 - k * 0.2, 0.65, cyan, light, side * 0.12)
			end
		end

		-- Schwanz: dreiteiliges Feuer mit Kristall-Splittern
		flame(add, TAIL, CF(0, 0.8, 0.9), 1.8, 0.8, cyan, mid, 0.1)
		flame(add, TAIL, CF(-0.5, 0.6, 0.7), 1.3, 0.5, cyan, light, -0.3)
		flame(add, TAIL, CF(0.5, 0.6, 0.7), 1.3, 0.5, cyan, light, 0.3)
		shard(add, TAIL, CF(-0.4, 0.9, 0.5) * CFrame.Angles(rad(35), 0, rad(15)), 1.0, 0.4, deep)
		shard(add, TAIL, CF(0.4, 0.9, 0.5) * CFrame.Angles(rad(35), 0, rad(-15)), 1.0, 0.4, mid)

		-- schwebende Funken
		for _, p in ipairs({
			{-3.5, 2.5, -0.5}, {3.4, 2.8, 1.0}, {-3.2, -0.5, 2.6}, {3.6, 0.4, -1.4},
			{2.2, 3.4, 2.5}, {-2.4, 3.3, -1.8}, {-4.0, 1.2, 3.5}, {4.0, 1.8, 2.8},
			}) do
			add(BODY, neon(V(0.14, 0.14, 0.14), cyan), CF(p[1], p[2], p[3]))
		end
	end


	-- Ellen-Chan: Maid-Outfit mit Schuerze, Ruesch-Saum, Stachel-Choker und Lutscher
	if look.maid then
		local frill = Color3.fromRGB(232, 222, 255)
		local frillDark = Color3.fromRGB(200, 188, 236)
		local red = Color3.fromRGB(190, 20, 70)
		local grey = Color3.fromRGB(150, 150, 172)
		local dark = look.body:Lerp(INK, 0.2)

		-- Schuerze auf der Brust, roter Streifen
		add(BODY, piece(V(1.8, 1.0, 0.1), frill, "none", "Fabric"), CF(0, -0.25, -2.82))
		add(BODY, piece(V(1.5, 0.14, 0.12), red, "none", "SmoothPlastic"), CF(0, 0.0, -2.86))
		add(BODY, piece(V(0.14, 0.7, 0.12), red, "none", "SmoothPlastic"), CF(0, -0.45, -2.86))

		-- Ruesch-Saum rundherum
		add(BODY, piece(V(2.8, 0.35, 0.3), frill, "none", "Fabric"), CF(0, -1.0, -1.95))
		add(BODY, piece(V(3.1, 0.35, 0.3), frillDark, "none", "Fabric"), CF(0, -1.0, 2.3))
		for side = -1, 1, 2 do
			add(BODY, piece(V(0.3, 0.35, 3.8), frill, "none", "Fabric"), CF(side * 1.62, -1.0, 0.2))
			for _, z in ipairs({-1.4, -0.2, 1.0, 2.0}) do
				add(BODY, piece(V(0.36, 0.3, 0.36), frillDark, "none", "Fabric"), CF(side * 1.7, -1.3, z))
			end
		end

		-- Stachel-Choker
		add(BODY, piece(V(2.15, 0.3, 2.15), dark, "none", "Fabric"), CF(0, 0.62, -1.5))
		for _, x in ipairs({-0.8, -0.4, 0, 0.4, 0.8}) do
			local h = x == 0 and 0.55 or 0.4
			add(BODY, piece(V(0.22, h, 0.22), grey, "none", "Metal"), CF(x, 0.6 - h / 2, -2.58) * CFrame.Angles(0, rad(45), 0))
		end

		-- Fluegel: weisse Maenschette mit rotem Streifen
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.62, 0.3, 1.6), frill, "none", "Fabric"), CF(side * 0.25, -1.1, 0.7))
			add(node, piece(V(0.12, 1.1, 0.22), red, "none", "SmoothPlastic"), CF(side * 0.56, -0.35, 0.1))
		end
	end

	-- Lutscher im Schnabel
	if look.lollipop then
		local candy = Color3.fromRGB(226, 40, 90)
		add(HEAD, piece(V(0.1, 0.9, 0.1), WHITE, "none", "SmoothPlastic"), CF(0.2, -0.95, -1.7) * CFrame.Angles(rad(-10), 0, rad(-20)))
		add(HEAD, ball(0.7, candy, "SmoothPlastic"), CF(0.05, -0.72, -1.95))
		add(HEAD, piece(V(0.4, 0.1, 0.1), WHITE, "none", "SmoothPlastic"), CF(0.05, -0.72, -2.3))
	end

	-- Myabi-Chan: Kimono mit Goldkante, Wellenmuster, Obi mit Schnalle, Quaste, Kitsune-Striche
	if look.myabi then
		local gold = Color3.fromRGB(236, 190, 70)
		local wave = Color3.fromRGB(150, 226, 236)
		local obi = Color3.fromRGB(24, 26, 32)
		local grey = Color3.fromRGB(136, 138, 146)
		local hem = look.body:Lerp(INK, 0.3)
		local white = look.belly
		local red = Color3.fromRGB(210, 36, 40)

		-- Kimono-Brust mit Goldkanten und weissem Kragen mit dunklen Baendern
		add(BODY, piece(V(1.9, 1.0, 0.1), look.body, "none", "Fabric"), CF(0, -0.25, -2.82))
		for side = -1, 1, 2 do
			add(BODY, piece(V(0.12, 1.0, 0.12), gold, "none", "Metal"), CF(side * 0.95, -0.25, -2.85))
		end
		add(BODY, piece(V(2.1, 0.3, 2.1), white, "none", "Fabric"), CF(0, 0.64, -1.5))
		add(BODY, piece(V(2.14, 0.08, 2.14), obi, "none", "Fabric"), CF(0, 0.5, -1.5))
		add(BODY, piece(V(1.2, 0.1, 0.1), obi, "none", "Fabric"), CF(0, 0.7, -2.58))

		-- Obi: schwarzer Guertel um den Koerper, graue Schnalle, Quaste
		add(BODY, piece(V(3.18, 0.4, 4.18), obi, "none", "Fabric"), CF(0, -0.55, 0.2))
		add(BODY, piece(V(2.0, 0.4, 0.1), obi, "none", "Fabric"), CF(0, -0.6, -2.87))
		add(BODY, piece(V(0.55, 0.42, 0.12), grey, "none", "Metal"), CF(0, -0.6, -2.94))
		for side = -1, 1, 2 do
			add(BODY, piece(V(0.4, 0.3, 0.12), grey, "none", "Metal"), CF(side * 0.95, -0.6, -2.92))
		end
		add(BODY, piece(V(0.08, 0.5, 0.08), gold, "none", "Metal"), CF(0.85, -1.0, -2.92))
		add(BODY, piece(V(0.22, 0.32, 0.22), gold, "none", "Metal"), CF(0.85, -1.35, -2.92) * CFrame.Angles(0, rad(45), 0))

		-- Kimono-Saum unten
		add(BODY, piece(V(3.15, 0.4, 4.15), hem, "none", "Fabric"), CF(0, -0.95, 0.2))
		add(BODY, piece(V(2.4, 0.4, 0.1), gold, "none", "Metal"), CF(0, -1.0, -2.0))

		-- weite Aermel mit Goldkante, Wellenmuster und weisser Manschette
		for side = -1, 1, 2 do
			local node = side < 0 and WING_L or WING_R
			add(node, piece(V(0.85, 1.6, 2.7), look.wing, "none", "Fabric"), CF(side * 0.42, -0.55, 0.3))
			add(node, piece(V(0.9, 1.6, 0.12), gold, "none", "Metal"), CF(side * 0.42, -0.55, -1.0))
			add(node, piece(V(0.9, 0.14, 2.7), gold, "none", "Metal"), CF(side * 0.42, 0.28, 0.3))
			for i, z in ipairs({-0.4, 0.3, 1.0}) do
				add(node, piece(V(0.88, 0.2, 0.8), wave, "none", "SmoothPlastic"), CF(side * 0.43, -0.2 - i * 0.2, z) * CFrame.Angles(rad(35), 0, 0))
			end
			add(node, piece(V(0.92, 0.35, 1.3), white, "none", "Fabric"), CF(side * 0.42, -1.5, 0.5))
		end

		-- rote Kitsune-Striche im Gesicht (statt Wangen)
		for side = -1, 1, 2 do
			add(HEAD, piece(V(0.4, 0.2, 0.06), red, "none", "SmoothPlastic"), CF(side * 0.74, -0.24, -1.03))
			add(HEAD, piece(V(0.1, 0.4, 0.06), red, "none", "SmoothPlastic"), CF(side * 0.93, 0.5, -1.03))
		end
	end



	-- Hut / Besonderheit
	if look.hat and HATS[look.hat] then
		HATS[look.hat](add, look.hatColor or look.wing)
	end

	-- Schlafende Augen: Lider in Kopffarbe mit dunklem Strich, erst sichtbar wenn die Ente schläft
	local lids = {}
	if look.sleepy then
		for side = -1, 1, 2 do
			local lid = piece(V(0.64, 0.74, 0.1), headColor, "none", "SmoothPlastic")
			lid.Transparency = 1
			add(HEAD, lid, CF(side * 0.5, 0.28, -1.14))
			table.insert(lids, lid)
			local line = piece(V(0.5, 0.08, 0.08), INK, "none", "SmoothPlastic")
			line.Transparency = 1
			add(HEAD, line, CF(side * 0.5, 0.2, -1.2))
			table.insert(lids, line)
		end
	end

	-- Partikel und Licht
	if not options.icon then
		if look.aura then
			addAura(body, look.aura, look.glow or look.hatColor or WHITE, s)
		elseif look.sparkle then
			addAura(body, "sparkle", look.sparkle, s * 0.8)
		end
		if options.shiny then
			addAura(head, "sparkle", Color3.fromRGB(255, 240, 150), s)
		end
		if look.glow then
			local light = Instance.new("PointLight")
			light.Color = look.glow
			light.Brightness = 1.2
			light.Range = 11 * s
			light.Shadows = false
			light.Parent = body
		end
	end

	model.PrimaryPart = body

	local rig: Rig = {
		model = model,
		def = def,
		size = s,
		entries = entries,
		parts = parts,
		cframes = table.create(#parts, CFrame.identity),
		colorable = colorable,
		nodes = table.create(NODE_COUNT, CFrame.identity),
		scale = 1,
		hover = (look.hover or 0) * s,
		layout = {
			body = V(0, 1.6, 0) * s,
			head = V(0, 1.4, -1.5) * s,
			beak = V(0, -0.34, -0.96) * s,
			wing = V(1.5, 0.3, 0.05) * s,
			tail = V(0, 0.42, 1.72) * s,
			foot = V(0.62, 0, 0.15) * s,
			swim = -1.0 * s,
		},
		base = {},
		lids = lids,
		sleep = look.sleepy and {
			state = "awake",
			weight = 0,
			nextAt = os.clock() + 6 + math.random() * 10,
			endAt = 0,
			nextZ = 0,
		} or nil,
	}
	for key, value in pairs(rig.layout) do
		rig.base[key] = value
	end

	-- Flaechen, die exakt aufeinanderliegen, flackern. Die Animation setzt die Teile jedes
	-- Frame aus den Eintraegen neu, deshalb wandert die Korrektur in Groesse und Versatz.
	local key = def.id .. (options.shiny and ":s:" or "::") .. mutationKey .. ":" .. #entries
	local fixes = SEPARATION_FIXES[key]
	if not fixes then
		fixes = {}
		DuckBuilder.place(rig, CFrame.identity)
		local before = table.create(#entries)
		for index, entry in ipairs(entries) do
			before[index] = entry.part.CFrame
		end
		local _, growth = PartKit.separate(model)
		for index, entry in ipairs(entries) do
			if growth[entry.part] then
				local shift = before[index]:PointToObjectSpace(entry.part.Position)
				table.insert(fixes, {index, entry.part.Size - entry.size0, shift})
			end
		end
		SEPARATION_FIXES[key] = fixes
	end
	for _, fix in ipairs(fixes) do
		local entry = entries[fix[1]]
		entry.size0 += fix[2]
		entry.part.Size = entry.size0
		entry.base = entry.base * CF(fix[3])
		entry.offset = entry.base
	end
	return rig
end

function DuckBuilder.newPose(): any
	return {
		bob = 0, roll = 0, pitch = 0, headYaw = 0, headPitch = 0, beak = 0,
		wing = 0, tail = 0, liftL = 0, liftR = 0, strideL = 0, strideR = 0, spin = 0,
	}
end

-- Berechnet rig.cframes aus Wurzel-CFrame und Pose (ohne Teile zu bewegen).
function DuckBuilder.solve(rig: Rig, ground: CFrame, pose: any)
	local layout = rig.layout
	local nodes = rig.nodes
	local root = rig.hover ~= 0 and ground * CF(0, rig.hover, 0) or ground

	local bodyPos: Vector3 = layout.body
	local bodyCF = root * CF(bodyPos.X, bodyPos.Y + pose.bob, bodyPos.Z) * CFrame.Angles(pose.pitch, 0, pose.roll)
	local headPos: Vector3 = layout.head
	local headCF = bodyCF * CF(headPos) * CFrame.Angles(pose.headPitch, pose.headYaw, 0)
	local beakPos: Vector3 = layout.beak
	local wingPos: Vector3 = layout.wing
	local tailPos: Vector3 = layout.tail
	local footPos: Vector3 = layout.foot

	nodes[ROOT] = root
	nodes[BODY] = bodyCF
	nodes[HEAD] = headCF
	nodes[BEAK] = headCF * CF(beakPos) * CFrame.Angles(-pose.beak, 0, 0)
	nodes[WING_L] = bodyCF * CF(-wingPos.X, wingPos.Y, wingPos.Z) * CFrame.Angles(0, 0, pose.wing)
	nodes[WING_R] = bodyCF * CF(wingPos.X, wingPos.Y, wingPos.Z) * CFrame.Angles(0, 0, -pose.wing)
	nodes[TAIL] = bodyCF * CF(tailPos) * CFrame.Angles(0, pose.tail, 0)
	nodes[FOOT_L] = root * CF(-footPos.X, footPos.Y + pose.liftL, footPos.Z + pose.strideL)
	nodes[FOOT_R] = root * CF(footPos.X, footPos.Y + pose.liftR, footPos.Z + pose.strideR)
	nodes[SPIN] = bodyCF * CFrame.Angles(0, pose.spin, 0)

	local cframes = rig.cframes
	local entries = rig.entries
	local glitchTime = os.clock()
	for i = 1, #entries do
		local entry = entries[i]
		local cf = nodes[entry.node] * entry.offset
		local g = entry.glitch
		if g then
			-- pseudo-zufaellig pro Zeitschritt: manchmal verschoben, manchmal ausgeblendet
			local step = math.floor(glitchTime * g.rate + g.phase)
			local r = math.sin(step * 12.9898 + g.phase * 78.233) * 43758.5453
			r -= math.floor(r)
			if r > g.duty then
				cf += Vector3.new(0, -500, 0)
			else
				cf *= CF((r / g.duty - 0.5) * g.amp * rig.size * 2, 0, 0)
			end
		end
		cframes[i] = cf
	end
end

-- Setzt die Teile direkt (fuer Viewports und statische Modelle).
function DuckBuilder.apply(rig: Rig)
	for i, part in ipairs(rig.parts) do
		part.CFrame = rig.cframes[i]
	end
end

function DuckBuilder.place(rig: Rig, root: CFrame, pose: any?)
	DuckBuilder.solve(rig, root, pose or DuckBuilder.newPose())
	DuckBuilder.apply(rig)
end

-- Gleichmaessige Skalierung fuer Schlupf- und Auftauch-Animationen.
function DuckBuilder.setScale(rig: Rig, scale: number)
	if rig.scale == scale then
		return
	end
	rig.scale = scale
	for key, value in pairs(rig.base) do
		rig.layout[key] = value * scale
	end
	for _, entry in ipairs(rig.entries) do
		entry.offset = entry.base.Rotation + entry.base.Position * scale
		entry.part.Size = entry.size0 * scale
	end
end

-- Schwarze Silhouette fuer unentdeckte Enten in der Sammlung.
function DuckBuilder.silhouette(rig: Rig)
	for _, part in ipairs(rig.parts) do
		part.Color = Color3.fromRGB(30, 34, 48)
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0
		part.Transparency = 0
	end
end

-- Faerbt die Ente einheitlich um (Statuen).
function DuckBuilder.recolor(rig: Rig, color: Color3, material: any?)
	for _, part in ipairs(rig.parts) do
		part.Color = color
		part.Material = PartKit.material(material or "Plastic")
		part.Transparency = 0
	end
end


-- Schlafen ----------------------------------------------------------------------------
local function setLids(rig: Rig, closed: boolean)
	for _, part in ipairs(rig.lids) do
		part.Transparency = closed and 0 or 1
	end
end

-- Laesst ein kleines "Z" ueber dem Kopf aufsteigen
local function spawnZ(rig: Rig)
	local head: BasePart? = nil
	for _, part in ipairs(rig.parts) do
		if part.Name == "Head" then
			head = part
			break
		end
	end
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(40, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.2 * rig.size, 0)
	gui.AlwaysOnTop = false
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "Z"
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(200, 220, 255)
	label.TextStrokeTransparency = 0.4
	label.TextStrokeColor3 = Color3.fromRGB(40, 50, 90)
	label.Parent = gui
	gui.Parent = head
	local info = TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, {
		StudsOffsetWorldSpace = Vector3.new(0.6 * (math.random() - 0.3), 4.5 * rig.size, 0),
		Size = UDim2.fromOffset(70, 70),
	}):Play()
	TweenService:Create(label, info, {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
	Debris:AddItem(gui, 2)
end

-- Pro Frame aufrufen, NACH dem Setzen der Lauf-Pose und VOR solve.
-- Veraendert die Pose (Kopf, Atmung, Schnabel) und gibt einen Tempo-Faktor zurueck:
-- 1 = normal, ~0.55 = Schlafwandeln, 0 = schlaeft im Stehen.
function DuckBuilder.updateSleep(rig: Rig, pose: any, dt: number): number
	local sl = rig.sleep
	if not sl then
		return 1
	end
	local now = os.clock()
	local state = sl.state

	if state == "awake" then
		if now >= sl.nextAt then
			sl.state = "drowsy"
			sl.endAt = now + 1.6
		end
	elseif state == "drowsy" then
		if now >= sl.endAt then
			sl.state = math.random() < 0.55 and "sleepwalk" or "sleepstand"
			sl.endAt = now + 6 + math.random() * 6
			sl.nextZ = now
			setLids(rig, true)
		end
	elseif now >= sl.endAt then
		-- aufwachen
		sl.state = "awake"
		sl.nextAt = now + 10 + math.random() * 15
		setLids(rig, false)
	end

	state = sl.state
	local target = if state == "drowsy" then 0.4 elseif state == "awake" then 0 else 1
	sl.weight += (target - sl.weight) * math.min(1, dt * 3)
	local w: number = sl.weight

	if w > 0.01 then
		local breath = math.sin(now * 2.2)
		-- Kopf haengt nach vorne und hebt sich mit jedem Atemzug leicht
		pose.headPitch += -0.5 * w + breath * 0.06 * w
		pose.bob += breath * 0.07 * w
		-- Schnarchen: Schnabel oeffnet sich beim Einatmen
		pose.beak += math.max(0, breath) * 0.3 * w
		-- Schlafwandel-Schwanken
		if state == "sleepwalk" then
			pose.roll += math.sin(now * 1.6) * 0.07 * w
			pose.headYaw += math.sin(now * 0.9) * 0.12 * w
		end
		-- Zzz im Rhythmus der Atmung
		if (state == "sleepwalk" or state == "sleepstand") and now >= sl.nextZ then
			sl.nextZ = now + 2.4
			spawnZ(rig)
		end
	end

	if state == "sleepstand" then
		return 1 - w
	elseif state == "sleepwalk" then
		return 1 - 0.45 * w
	elseif state == "drowsy" then
		return 1 - 0.3 * w
	end
	return 1
end



return DuckBuilder
