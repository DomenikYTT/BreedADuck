--!strict
-- Baut Eier im Kloetzchen-Stil: gestufte Schichten mit Noppen-Ringen, dazu Muster und
-- Verzierungen (def.decor). Ernte-Eier sind leichte Varianten aus 4 Teilen.
-- Boden des Eis liegt bei Y = 0 des Pivots, die Vorderseite zeigt nach -Z.
local PartKit = require(script.Parent.PartKit)
local MutationBuilder = require(script.Parent.MutationBuilder)

local EggBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local WHITE = c(255, 255, 255)
local INK = c(30, 26, 34)
local RAINBOW = {c(255, 70, 100), c(255, 160, 50), c(255, 226, 70), c(80, 220, 120), c(70, 160, 255), c(170, 90, 255)}

-- Profil: {Unterkante, Hoehe, Breite}. Gesamthoehe 2.3
local DETAILED = {
	{0.00, 0.30, 1.00},
	{0.30, 0.50, 1.60},
	{0.80, 0.60, 1.80},
	{1.40, 0.45, 1.60},
	{1.85, 0.30, 1.20},
	{2.15, 0.15, 0.60},
}
local LITE = {
	{0.00, 0.35, 1.15},
	{0.35, 0.85, 1.70},
	{1.20, 0.60, 1.40},
	{1.80, 0.50, 0.90},
}
local NARROW = 0.72 -- Kreuz-Schichten: zweiter Klotz mit 72 % Tiefe ergibt eine Achteck-Silhouette

local CRACK_AZIMUTHS = {205, 320, 95}

local function layerAt(profile: {any}, y: number): any
	for _, layer in ipairs(profile) do
		if y <= layer[1] + layer[2] then
			return layer
		end
	end
	return profile[#profile]
end

-- Punkt auf der Schale (Kreuz-Silhouette) in Richtung azimuth; -Z der CFrame zeigt nach aussen.
local function surface(azimuth: number, height: number, lift: number?): CFrame
	local layer = layerAt(DETAILED, height)
	local hw = layer[3] / 2
	local a = rad(azimuth)
	local dx, dz = math.sin(a), math.cos(a)
	local ax, az = math.max(math.abs(dx), 1e-4), math.max(math.abs(dz), 1e-4)
	-- Haupt-Klotz (hw x NARROW*hw) und Kreuz-Klotz (NARROW*hw x hw)
	local t1x, t1z = hw / ax, NARROW * hw / az
	local t2x, t2z = NARROW * hw / ax, hw / az
	local t1, n1 = math.min(t1x, t1z), (t1x < t1z) and "x" or "z"
	local t2, n2 = math.min(t2x, t2z), (t2x < t2z) and "x" or "z"
	local t, axis = t1, n1
	if t2 > t1 then
		t, axis = t2, n2
	end
	local normal = axis == "x" and V(dx > 0 and 1 or -1, 0, 0) or V(0, 0, dz > 0 and 1 or -1)
	local position = V(dx * t, height, dz * t) + normal * (lift or 0)
	return CFrame.lookAt(position, position + normal)
end

local function sparkles(part: BasePart, color: Color3)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Sparkle"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.8
	emitter.Speed = NumberRange.new(0.3, 1)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Rate = 5
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = part
end

-- Verzierungen ------------------------------------------------------------------
type Add = (Vector3, Color3, any, CFrame, string?) -> Part
local Decor: {[string]: (Add, any) -> ()} = {}

local function face(add: Add, list: {any}, color: Color3, material: any, size: Vector3)
	for _, spot in ipairs(list) do
		add(size * (spot[3] or 1), color, material, surface(spot[1], spot[2], 0.02))
	end
end

local function eyes(add: Add)
	for side = -1, 1, 2 do
		add(V(0.24, 0.3, 0.08), INK, "SmoothPlastic", surface(180 + side * 16, 1.6, 0.02))
		add(V(0.09, 0.09, 0.06), WHITE, "SmoothPlastic", surface(180 + side * 14, 1.68, 0.05))
		add(V(0.24, 0.12, 0.06), c(255, 140, 150), "SmoothPlastic", surface(180 + side * 34, 1.3, 0.02))
	end
end

function Decor.chick(add: Add, def: any)
	eyes(add)
	add(V(0.46, 0.2, 0.3), c(255, 150, 40), "SmoothPlastic", surface(180, 1.42, 0.1))
	for i = -1, 1 do
		add(V(0.16, 0.5, 0.16), def.accent, nil, CF(i * 0.14, 2.45, 0) * CFrame.Angles(0, 0, rad(-i * 22)))
	end
end

function Decor.vines(add: Add, _def: any)
	local green = c(70, 176, 74)
	for strand = 0, 1 do
		for step = 1, 7 do
			local azimuth = strand * 180 + step * 38
			add(V(0.42, 0.18, 0.08), step % 2 == 0 and green or c(96, 196, 90), nil, surface(azimuth, 0.35 + step * 0.24, 0.02) * CFrame.Angles(0, 0, rad(-30)))
		end
	end
	add(V(0.2, 0.6, 0.2), c(112, 76, 48), nil, CF(0, 2.55, 0))
	for i = 1, 4 do
		local angle = i / 4 * math.pi * 2 + 0.5
		add(V(0.5, 0.12, 0.8), i % 2 == 0 and c(86, 196, 88) or c(58, 160, 78), nil, CF(0, 2.78, 0) * CFrame.Angles(0, angle, 0) * CF(0, 0.05, 0.36) * CFrame.Angles(rad(-18), 0, 0))
	end
end

function Decor.starfish(add: Add, _def: any)
	local pink = c(255, 96, 170)
	local center = surface(200, 1.15, 0.03)
	add(V(0.34, 0.34, 0.1), pink, nil, center)
	for i = 1, 5 do
		add(V(0.18, 0.42, 0.08), pink, nil, center * CFrame.Angles(0, 0, i / 5 * math.pi * 2) * CF(0, 0.26, 0))
	end
	face(add, {{120, 1.5}, {60, 0.9}, {300, 1.55}, {335, 0.75}}, WHITE, nil, V(0.26, 0.26, 0.08))
end

local function crown(add: Add, height: number, k: number)
	local gold = c(255, 210, 70)
	local r = 0.5 * k
	add(V(1.15 * k, 0.28, 0.18), gold, "Metal", CF(0, height, -r))
	add(V(1.15 * k, 0.28, 0.18), gold, "Metal", CF(0, height, r))
	add(V(0.18, 0.28, 1.15 * k), gold, "Metal", CF(-r, height, 0))
	add(V(0.18, 0.28, 1.15 * k), gold, "Metal", CF(r, height, 0))
	for _, o in ipairs({V(-r, 0, -r), V(r, 0, -r), V(-r, 0, r), V(r, 0, r)}) do
		add(V(0.22, 0.34, 0.22), gold, "Metal", CF(o.X, height + 0.3, o.Z))
		add(V(0.14, 0.14, 0.14), c(255, 70, 100), "Neon", CF(o.X, height + 0.54, o.Z))
	end
end

function Decor.crown(add: Add, _def: any)
	crown(add, 2.18, 1.05)
	face(add, {{170, 1.1}, {235, 0.8}, {60, 1.2}, {300, 1.35}}, c(255, 238, 160), nil, V(0.34, 0.34, 0.08))
end

local function lavaCracks(add: Add, color: Color3, count: number, seed: number)
	local rng = Random.new(seed)
	for _ = 1, count do
		local azimuth = rng:NextNumber(0, 360)
		local height = rng:NextNumber(0.4, 1.9)
		for step = 1, 4 do
			local tilt = step % 2 == 0 and 35 or -35
			add(V(0.14, 0.42, 0.06), color, "Neon", surface(azimuth, height, 0.01) * CFrame.Angles(0, 0, rad(tilt)))
			azimuth += rng:NextNumber(-14, 14)
			height = math.clamp(height + 0.28, 0.3, 2.1)
		end
	end
end

function Decor.lava(add: Add, def: any)
	lavaCracks(add, def.accent, 7, 17)
end

function Decor.lavaSmall(add: Add, def: any)
	lavaCracks(add, def.accent, 2, 5)
end

local function dots(add: Add, count: number, color: Color3, seed: number)
	local rng = Random.new(seed)
	for _ = 1, count do
		add(V(0.16, 0.16, 0.06), color, "Neon", surface(rng:NextNumber(0, 360), rng:NextNumber(0.4, 2), 0.02))
	end
end

function Decor.planet(add: Add, _def: any)
	dots(add, 12, c(255, 244, 210), 3)
	local tilt = CF(0, 1.1, 0) * CFrame.Angles(rad(16), 0, rad(-12))
	for i = 1, 16 do
		local angle = i / 16 * math.pi * 2
		local tint = c(255, 96, 180):Lerp(c(255, 200, 90), math.abs(math.sin(angle)))
		add(V(0.5, 0.1, 0.36), tint, "Neon", tilt * CFrame.Angles(0, angle, 0) * CF(1.45, 0, 0))
	end
end

function Decor.hearts(add: Add, def: any)
	for _, spec in ipairs({{165, 1.3, 1.2}, {250, 0.95, 0.9}, {60, 1.45, 1}, {320, 0.8, 0.8}}) do
		local base = surface(spec[1], spec[2], 0.02)
		local k = spec[3]
		for side = -1, 1, 2 do
			add(V(0.2, 0.2, 0.06) * k, def.accent, "SmoothPlastic", base * CF(side * 0.09 * k, 0.07 * k, 0))
		end
		add(V(0.2, 0.2, 0.06) * k, def.accent, "SmoothPlastic", base * CF(0, -0.06 * k, 0) * CFrame.Angles(0, 0, rad(45)))
	end
end

function Decor.frost(add: Add, _def: any)
	for i, spec in ipairs({{0, 2.5, 0, 0}, {0.24, 2.32, 0, -22}, {-0.22, 2.32, 0.08, 22}}) do
		add(V(0.22, i == 1 and 0.8 or 0.55, 0.22), c(214, 246, 255), "Ice", CF(spec[1], spec[2], spec[3]) * CFrame.Angles(0, rad(45), rad(spec[4])))
	end
	face(add, {{170, 1.3}, {250, 0.85}, {70, 1.1}}, WHITE, nil, V(0.26, 0.26, 0.06))
end

function Decor.bolt(add: Add, def: any)
	local base = surface(180, 1.2, 0.02)
	add(V(0.2, 0.5, 0.06), def.accent, "Neon", base * CF(0.08, 0.3, 0) * CFrame.Angles(0, 0, rad(-22)))
	add(V(0.36, 0.16, 0.06), def.accent, "Neon", base * CF(0.02, 0.04, 0))
	add(V(0.2, 0.5, 0.06), def.accent, "Neon", base * CF(-0.04, -0.24, 0) * CFrame.Angles(0, 0, rad(-22)))
end

function Decor.drips(add: Add, def: any)
	add(V(1.28, 0.24, 1.28), def.accent, nil, CF(0, 2.0, 0))
	for _, spec in ipairs({{180, 0.55}, {250, 0.4}, {90, 0.5}, {320, 0.65}}) do
		add(V(0.2, spec[2], 0.06), def.accent, nil, surface(spec[1], 1.95 - spec[2] * 0.5, 0.02))
	end
end

function Decor.flame(add: Add, def: any)
	add(V(0.42, 0.8, 0.42), def.accent, "Neon", CF(0, 2.6, 0) * CFrame.Angles(0, rad(45), 0))
	add(V(0.3, 0.55, 0.3), def.accent, "Neon", CF(0.24, 2.45, 0.08) * CFrame.Angles(0, 0, rad(-18)))
	add(V(0.3, 0.55, 0.3), def.accent, "Neon", CF(-0.24, 2.45, 0.08) * CFrame.Angles(0, 0, rad(18)))
end

function Decor.halo(add: Add, def: any)
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		add(V(0.16, 0.12, 0.5), def.accent, "Neon", CFrame.Angles(0, angle, 0) * CF(0.62, 2.78, 0))
	end
end

function Decor.stars(add: Add, def: any)
	dots(add, 9, def.accent, 7)
end

function Decor.glitch(add: Add, def: any)
	local rng = Random.new(11)
	for _ = 1, 8 do
		local tint = rng:NextInteger(1, 2) == 1 and def.accent or c(255, 0, 170)
		add(V(0.34, 0.16, 0.08), tint, "Neon", surface(rng:NextNumber(0, 360), rng:NextNumber(0.4, 2), rng:NextNumber(0.02, 0.12)))
	end
end

function Decor.miniCrown(add: Add, _def: any)
	crown(add, 2.18, 0.9)
end

-- Duckra-Ei: goldene Krone oben, Kronen-Emblem vorne und Glitzer-Steine wie bei teurem Schmuck
function Decor.duckra(add: Add, def: any)
	crown(add, 2.18, 1.05)
	local light = def.accent
	local base = surface(180, 1.2, 0.03)
	add(V(0.62, 0.1, 0.05), light, "Metal", base * CF(0, -0.2, 0))
	for i = -1, 1 do
		local h = i == 0 and 0.46 or 0.3
		add(V(0.12, h, 0.05), light, "Metal", base * CF(i * 0.24, -0.15 + h / 2, 0))
	end
	face(add, {{120, 1.5}, {240, 1.0}, {60, 0.8}, {300, 1.45}, {10, 1.7}, {210, 1.7}, {150, 0.7}}, WHITE, "Neon", V(0.14, 0.14, 0.06))
end

-- Pet Eggs -------------------------------------------------------------------------
local function roundDisc(part: Part): Part
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Kleine Ente als Emblem auf der Vorderseite (Kopf, Koerper, Schnabel)
local function duckEmblem(add: Add, height: number, color: Color3)
	local base = surface(180, height, 0.03)
	add(V(0.46, 0.26, 0.05), color, "SmoothPlastic", base)
	add(V(0.24, 0.24, 0.05), color, "SmoothPlastic", base * CF(-0.15, 0.24, 0))
	add(V(0.12, 0.07, 0.05), c(255, 160, 50), "SmoothPlastic", base * CF(-0.31, 0.22, 0))
	add(V(0.14, 0.12, 0.05), color, "SmoothPlastic", base * CF(0.25, 0.1, 0) * CFrame.Angles(0, 0, rad(30)))
end

function Decor.gems(add: Add, def: any)
	for _, spec in ipairs({{0, 2.45, 0, 0, 0.9}, {0.32, 2.25, 0.1, -24, 0.6}, {-0.3, 2.25, -0.1, 24, 0.65}, {0.05, 2.2, 0.36, 10, 0.5}}) do
		add(V(0.3, spec[5], 0.3), def.accent, "Neon", CF(spec[1], spec[2], spec[3]) * CFrame.Angles(0, rad(45), rad(spec[4])))
	end
	face(add, {{170, 1.2}, {250, 0.8}, {60, 1.4}, {320, 1.0}}, WHITE, nil, V(0.22, 0.22, 0.06))
end

function Decor.wings(add: Add, def: any)
	local gold = c(255, 206, 80)
	for side = -1, 1, 2 do
		for i = 0, 2 do
			add(V(0.62 - i * 0.12, 0.2, 0.5 - i * 0.08), i == 2 and gold or def.accent, "SmoothPlastic",
				CF(side * (0.98 + i * 0.1), 1.1 + i * 0.26, 0.1) * CFrame.Angles(0, 0, rad(side * (24 + i * 14))))
		end
	end
	face(add, {{170, 1.35}, {200, 0.85}, {140, 0.9}}, gold, "Neon", V(0.2, 0.2, 0.06))
end

function Decor.candy(add: Add, def: any)
	local pink = c(255, 86, 160)
	face(add, {{170, 1.3}, {240, 0.9}, {80, 1.15}, {310, 1.5}, {20, 0.7}, {130, 1.7}}, pink, "SmoothPlastic", V(0.3, 0.3, 0.06))
	face(add, {{205, 1.6}, {280, 1.1}, {45, 1.6}, {350, 1.25}}, c(120, 206, 255), "SmoothPlastic", V(0.22, 0.22, 0.06))
	add(V(0.1, 0.55, 0.1), WHITE, nil, CF(0, 2.45, 0))
	for index, ring in ipairs({{0.7, pink}, {0.46, WHITE}, {0.22, pink}}) do
		roundDisc(add(V(0.1 + index * 0.03, ring[1], ring[1]), ring[2], "SmoothPlastic", CF(0, 2.95, 0) * CFrame.Angles(0, rad(90), 0)))
	end
end

function Decor.clover(add: Add, def: any)
	local green = c(60, 170, 80)
	local center = surface(180, 1.2, 0.03)
	for i = 0, 3 do
		add(V(0.3, 0.3, 0.06), green, "SmoothPlastic", center * CFrame.Angles(0, 0, i * math.pi / 2 + rad(45)) * CF(0, 0.21, 0))
	end
	add(V(0.06, 0.34, 0.05), c(40, 120, 56), "SmoothPlastic", center * CF(0.05, -0.3, 0) * CFrame.Angles(0, 0, rad(12)))
	dots(add, 7, def.accent, 21)
end

function Decor.vip(add: Add, def: any)
	crown(add, 2.18, 1.0)
	face(add, {{125, 1.2}, {235, 0.85}, {60, 1.35}, {300, 0.9}}, c(255, 70, 110), "Neon", V(0.2, 0.2, 0.06))
	local base = surface(180, 1.15, 0.03)
	add(V(0.12, 0.5, 0.05), def.accent, "Neon", base * CF(-0.1, 0, 0) * CFrame.Angles(0, 0, rad(18)))
	add(V(0.12, 0.5, 0.05), def.accent, "Neon", base * CF(0.1, 0, 0) * CFrame.Angles(0, 0, rad(-18)))
end

function Decor.sapphire(add: Add, def: any)
	add(V(0.45, 0.45, 0.45), def.accent, "Neon", CF(0, 2.5, 0) * CFrame.Angles(rad(45), 0, rad(45)))
	face(add, {{120, 1.5}, {240, 1.45}, {60, 0.8}, {300, 0.75}, {10, 1.3}}, def.accent, "Neon", V(0.16, 0.36, 0.05))
	duckEmblem(add, 1.05, WHITE)
end

-- Demon-Ei: gebogene Lava-Hoerner, Stacheln, Lava-Risse, Flamme vorne
function Decor.demon(add: Add, def: any)
	local horn = c(72, 36, 40)
	local metal = c(150, 128, 134)
	local up = V(0, 0, 1)
	local function bez(p: {Vector3}, t: number): Vector3
		local u = 1 - t
		return p[1] * (u * u * u) + p[2] * (3 * u * u * t) + p[3] * (3 * u * t * t) + p[4] * (t * t * t)
	end

	for side = -1, 1, 2 do
		local p = {V(side * 0.4, 1.95, 0), V(side * 1.05, 2.5, 0), V(side * 0.85, 3.1, 0), V(side * 0.3, 3.55, 0)}
		local n = 7
		local prev = bez(p, 0)
		for i = 1, n do
			local nxt = bez(p, i / n)
			local w = 0.44 - 0.34 * ((i - 0.5) / n)
			local hot = i >= 6
			add(V(w, w * 0.9, (nxt - prev).Magnitude * 1.14), hot and def.accent or horn, hot and "Neon" or "SmoothPlastic", CFrame.lookAt((prev + nxt) / 2, nxt, up))
			prev = nxt
		end
	end

	-- Stacheln hinten und seitlich
	for _, azimuth in ipairs({50, 110, 250, 310}) do
		local base = surface(azimuth, 1.65, 0)
		add(V(0.28, 0.28, 0.25), metal, "Metal", base * CF(0, 0, -0.12))
		add(V(0.15, 0.15, 0.25), metal, "Metal", base * CF(0, 0, -0.36))
	end

	lavaCracks(add, def.accent, 5, 29)

	-- Flamme vorne
	local center = surface(180, 1.2, 0.03)
	add(V(0.5, 0.16, 0.05), def.accent, "Neon", center * CF(0, -0.2, 0))
	add(V(0.38, 0.16, 0.05), def.accent, "Neon", center * CF(0, -0.05, 0))
	add(V(0.24, 0.16, 0.05), def.accent, "Neon", center * CF(0, 0.1, 0))
	add(V(0.12, 0.14, 0.05), def.accent, "Neon", center * CF(0, 0.25, 0))
	for side = -1, 1, 2 do
		add(V(0.1, 0.2, 0.05), def.accent, "Neon", center * CF(side * 0.24, -0.02, 0))
	end
end




-- Hacker-Ei: Kapuzen-Kappe, </> Symbol, Headset, Schaltkreis-Linien
function Decor.hacker(add: Add, def: any)
	local green = def.accent
	local gray = c(44, 46, 56)
	local darkCap = c(26, 28, 34)

	-- Kappe oben auf dem Ei
	add(V(1.0, 0.3, 1.0), darkCap, "SmoothPlastic", CF(0, 2.35, 0))
	add(V(0.5, 0.06, 0.5), green, "Neon", CF(0, 2.52, 0))

	-- Schaltkreis-Linien
	lavaCracks(add, green, 4, 41)

	-- Headset links und rechts
	for _, azimuth in ipairs({90, 270}) do
		local base = surface(azimuth, 1.0, 0.1)
		add(V(0.6, 0.7, 0.3), gray, "SmoothPlastic", base)
		add(V(0.36, 0.4, 0.06), green, "Neon", base * CF(0, 0, -0.17))
	end

	-- </> vorne
	local front = surface(180, 1.35, 0.03)
	for s = -1, 1, 2 do
		add(V(0.24, 0.07, 0.05), green, "Neon", front * CF(s * 0.36, 0.08, 0) * CFrame.Angles(0, 0, rad(-s * 45)))
		add(V(0.24, 0.07, 0.05), green, "Neon", front * CF(s * 0.36, -0.08, 0) * CFrame.Angles(0, 0, rad(s * 45)))
	end
	add(V(0.07, 0.4, 0.05), green, "Neon", front)
end



-- Geisterfeuer-Ei: Flammenkamm, Feuerbueschel an den Seiten, Mint-Adern, Funken, Flamme vorne
local function eggFlame(add: Add, base: CFrame, h: number, w: number, c1: Color3, c2: Color3, lean: number)
	local n = 4
	for i = 0, n - 1 do
		local t = i / n
		local bw = w * (1 - t * 0.78)
		local bh = h / n * 1.2
		add(V(bw, bh, bw * 0.75), c1:Lerp(c2, t), "Neon", base * CF(lean * t * t * h, h * t + bh / 2, 0))
	end
end

-- Kristallfeuer-Ei: Kristallkamm mit Gold, Feuer, Adern, Funken
function Decor.azure(add: Add, def: any)
	local cyan, light, gold, mid = def.accent, c(190, 248, 255), c(255, 184, 36), c(40, 118, 230)

	-- Kristallkamm
	for i, spec in ipairs({{0, 2.3, 0, 0, 0.9}, {0.3, 2.2, 0.05, -24, 0.65}, {-0.3, 2.2, 0.05, 24, 0.65}, {0, 2.2, 0.3, 0, 0.55}}) do
		add(V(0.3, spec[5], 0.3), i == 1 and cyan or mid, i == 1 and "Neon" or "Glass", CF(spec[1], spec[2], spec[3]) * CFrame.Angles(0, rad(45), rad(spec[4])))
	end
	add(V(0.2, 0.3, 0.1), gold, "Neon", CF(0, 2.0, -0.3))

	-- Feuer oben und seitlich
	eggFlame(add, CF(0, 2.45, 0), 0.9, 0.5, cyan, light, 0.05)
	eggFlame(add, CF(-0.3, 2.4, 0), 0.65, 0.3, cyan, mid, -0.3)
	eggFlame(add, CF(0.32, 2.4, 0), 0.75, 0.3, cyan, mid, 0.35)
	for _, spec in ipairs({{90, 1.2, 0.8}, {270, 1.0, 0.7}, {60, 0.6, 0.6}, {300, 0.5, 0.55}}) do
		eggFlame(add, surface(spec[1], spec[2], 0.03) * CFrame.Angles(rad(-60), 0, 0), spec[3], 0.3, cyan, mid, 0.2)
	end

	-- Adern, Edelsteine und Funken
	lavaCracks(add, cyan, 3, 13)
	face(add, {{150, 0.8}, {215, 1.2}, {20, 1.5}, {300, 0.6}}, gold, "Neon", V(0.26, 0.34, 0.06))
	dots(add, 8, light, 19)

	-- Flamme vorne
	local front = surface(180, 1.2, 0.03)
	for i, row in ipairs({{-0.22, 0.5}, {-0.07, 0.42}, {0.08, 0.32}, {0.22, 0.2}, {0.34, 0.1}}) do
		add(V(row[2], 0.15, 0.05), i < 4 and cyan or light, "Neon", front * CF((i - 1) * 0.03, row[1], 0))
	end
end






-- Schoko-Ei: Folienband, Tafel-Quadrate, Zuckerherz, Streusel
function Decor.choco(add: Add, def: any)
	local tile, foil, pink = c(150, 86, 50), def.accent, c(255, 120, 170)
	local sprinkle = {pink, c(150, 230, 200), c(255, 226, 110), WHITE}

	-- Folienband unten
	local w = layerAt(DETAILED, 0.55)[3] + 0.04
	add(V(w, 0.4, w * NARROW), foil, "Metal", CF(0, 0.55, 0))
	add(V(w * NARROW, 0.4, w), foil, "Metal", CF(0, 0.55, 0))

	-- Tafel-Quadrate rundherum
	local ring = {}
	for az = 0, 315, 45 do
		table.insert(ring, {az, 1.25})
	end
	face(add, ring, tile, "SmoothPlastic", V(0.42, 0.42, 0.06))
	face(add, {{180, 1.75}, {90, 1.75}, {270, 1.75}, {0, 1.75}}, tile, "SmoothPlastic", V(0.4, 0.4, 0.06))

	-- Zuckerherz oben
	add(V(0.24, 0.24, 0.1), pink, "SmoothPlastic", CF(-0.12, 2.5, 0))
	add(V(0.24, 0.24, 0.1), pink, "SmoothPlastic", CF(0.12, 2.5, 0))
	add(V(0.24, 0.24, 0.1), pink, "SmoothPlastic", CF(0, 2.36, 0) * CFrame.Angles(0, 0, rad(45)))

	-- Streusel
	local rng = Random.new(23)
	for i = 1, 8 do
		add(V(0.2, 0.06, 0.07), sprinkle[(i - 1) % 4 + 1], "SmoothPlastic",
			surface(rng:NextNumber(0, 360), rng:NextNumber(1.0, 2.0), 0.02) * CFrame.Angles(0, 0, rad(rng:NextNumber(-60, 60))))
	end
end





-- def: Laid- oder Hatch-Definition. opts: scale, cracks, icon, noLight
-- Pfotenabdruck vorne auf Pet Eggs (Ballen + vier Zehen)
local function paw(add: Add, color: Color3)
	local center = surface(180, 0.95, 0.03)
	add(V(0.5, 0.42, 0.06), color, "SmoothPlastic", center)
	for _, offset in ipairs({{-0.34, 0.32}, {-0.12, 0.47}, {0.12, 0.47}, {0.34, 0.32}}) do
		add(V(0.18, 0.2, 0.06), color, "SmoothPlastic", center * CF(offset[1], offset[2], 0))
	end
end

-- Ellen-Chan-Ei: Ruesch-Haube, Kristall-Spikes, Schleifen, Schuerze, X-Spange
function Decor.maid(add: Add, def: any)
	local frill = def.accent
	local red = c(228, 40, 100)
	local grey = c(150, 150, 172)

	-- Haube mit Ruesche
	add(V(1.0, 0.3, 1.0), frill, "SmoothPlastic", CF(0, 2.22, 0))
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		add(V(0.32, 0.26, 0.32), frill, "SmoothPlastic", CFrame.Angles(0, a, 0) * CF(0.55, 2.05, 0))
	end

	-- Kristall-Spikes
	for side = -1, 1, 2 do
		add(V(0.16, 0.55, 0.16), grey, "Metal", CF(side * 0.42, 2.55, 0) * CFrame.Angles(0, rad(45), rad(-side * 15)))
	end

	-- Schleifen links und rechts
	for _, azimuth in ipairs({115, 245}) do
		local base = surface(azimuth, 1.45, 0.03)
		add(V(0.3, 0.26, 0.08), red, "SmoothPlastic", base * CF(-0.18, 0, 0) * CFrame.Angles(0, 0, rad(15)))
		add(V(0.3, 0.26, 0.08), red, "SmoothPlastic", base * CF(0.18, 0, 0) * CFrame.Angles(0, 0, rad(-15)))
		add(V(0.14, 0.14, 0.1), red:Lerp(WHITE, 0.2), "SmoothPlastic", base)
	end

	-- Schuerze vorne mit rotem Streifen
	local front = surface(180, 0.8, 0.03)
	add(V(0.95, 0.55, 0.06), frill, "SmoothPlastic", front)
	add(V(0.95, 0.1, 0.07), red, "SmoothPlastic", front * CF(0, 0.05, 0))

	-- X-Haarspange
	local x = surface(215, 1.7, 0.03)
	add(V(0.34, 0.07, 0.05), grey, "Metal", x * CFrame.Angles(0, 0, rad(45)))
	add(V(0.34, 0.07, 0.05), grey, "Metal", x * CFrame.Angles(0, 0, rad(-45)))
end


-- Myabi-Chan-Ei: Fuchsohren, Goldband, Wellenmuster, rote Kitsune-Striche, Quaste, Fuchsschwanz
function Decor.fox(add: Add, def: any)
	local gold = def.accent
	local dark = c(22, 42, 50)
	local white = c(242, 238, 238)
	local wave = c(150, 226, 236)
	local red = c(210, 36, 40)

	-- Fuchsohren oben
	for side = -1, 1, 2 do
		local tilt = CFrame.Angles(0, 0, rad(-side * 12))
		add(V(0.42, 0.6, 0.26), dark, "SmoothPlastic", CF(side * 0.4, 2.5, 0) * tilt)
		add(V(0.26, 0.45, 0.2), dark, "SmoothPlastic", CF(side * 0.5, 2.9, 0) * tilt)
		add(V(0.2, 0.42, 0.06), white, "SmoothPlastic", CF(side * 0.4, 2.52, -0.14) * tilt)
	end

	-- Goldband wie die Kimono-Kante
	local w = layerAt(DETAILED, 1.0)[3] + 0.04
	add(V(w, 0.14, w * NARROW), gold, "Metal", CF(0, 0.98, 0))
	add(V(w * NARROW, 0.14, w), gold, "Metal", CF(0, 0.98, 0))

	-- Wellenmuster
	face(add, {{150, 1.5}, {195, 1.25}, {235, 1.6}, {120, 0.9}, {75, 1.5}, {300, 1.3}}, wave, "SmoothPlastic", V(0.34, 0.14, 0.06))

	-- rote Kitsune-Striche vorne
	face(add, {{160, 1.55}, {200, 1.55}}, red, "SmoothPlastic", V(0.18, 0.3, 0.06))

	-- Quaste vorne
	local front = surface(180, 0.75, 0.03)
	add(V(0.08, 0.45, 0.05), gold, "Metal", front * CF(0.3, 0, 0))
	add(V(0.2, 0.26, 0.06), gold, "Metal", front * CF(0.3, -0.34, 0) * CFrame.Angles(0, 0, rad(45)))

	-- kleiner Fuchsschwanz hinten mit weisser Spitze
	local back = surface(0, 0.8, 0.05)
	add(V(0.55, 0.7, 0.5), dark, "SmoothPlastic", back * CF(0, 0, -0.25))
	add(V(0.42, 0.45, 0.4), white, "SmoothPlastic", back * CF(0, 0.22, -0.6))
end




function EggBuilder.build(def: any, opts: any?): any
	local options = opts or {}
	local scale: number = options.scale or 1
	local lite = def.hatchTime == nil and not options.cracks and not def.detail
	-- Mutierte Ernte-Eier (def.mutations, siehe EggData.laid): andere Farben/Material
	local mutated = type(def.mutations) == "table" and #def.mutations > 0
	if mutated then
		def = MutationBuilder.eggLook(def, lite)
	end

	local model = Instance.new("Model")
	model.Name = def.id or "Egg"

	local function add(size: Vector3, color: Color3, material: any, cf: CFrame, studs: string?): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Size = size * scale
		part.Color = color
		part.Material = material and PartKit.material(material) or Enum.Material.Plastic
		PartKit.studs(part, studs or "none")
		part.CFrame = cf.Rotation + cf.Position * scale
		part.Parent = model
		return part
	end

	local material: any = def.material
	local accent: Color3 = def.accent or def.base
	local pattern = def.pattern
	local shells = {}
	local function shellPart(size: Vector3, cf: CFrame, color: Color3): Part
		local part = add(size, color, material, cf, material and "none" or "top")
		part.Name = "Shell"
		if material == "Metal" then
			part.Reflectance = 0.25
		elseif material == "Glass" then
			part.Transparency = 0.15
			part.Reflectance = 0.2
		end
		table.insert(shells, part)
		return part
	end

	local profile = lite and LITE or DETAILED
	for index, layer in ipairs(profile) do
		local y0, h, w = layer[1], layer[2], layer[3]
		local color = def.base
		if pattern == "rainbow" then
			color = RAINBOW[(index - 1) % #RAINBOW + 1]
		end
		local center = CF(0, y0 + h / 2, 0)
		if lite then
			shellPart(V(w, h, w), center, color)
		else
			shellPart(V(w, h, w * NARROW), center, color)
			shellPart(V(w * NARROW, h, w), center, color)
		end
	end
	local upper = shells[math.min(#shells, lite and 3 or 6)]
	if shells[1] then
		shells[1].CastShadow = not options.icon
	end

	-- Muster
	if pattern == "spots" or pattern == "neonspots" then
		local spotMaterial: any = pattern == "neonspots" and "Neon" or "SmoothPlastic"
		if lite then
			local hw = LITE[2][3] / 2 + 0.01
			for _, o in ipairs({V(0.35, 0.95, -hw), V(-hw, 0.7, 0.3), V(hw, 1.0, -0.2), V(-0.3, 0.6, hw)}) do
				local size = math.abs(o.Z) > 0.8 and V(0.32, 0.32, 0.04) or V(0.04, 0.32, 0.32)
				add(size, accent, spotMaterial, CF(o))
			end
		else
			face(add, {{170, 1.45, 1.1}, {232, 0.9, 0.9}, {118, 0.85}, {62, 1.5, 0.9}, {320, 1.25, 1.1}, {10, 0.6, 0.8}}, accent, spotMaterial, V(0.3, 0.3, 0.06))
		end
	elseif pattern == "band" or pattern == "neonband" then
		local bandMaterial: any = pattern == "neonband" and "Neon" or "SmoothPlastic"
		if lite then
			add(V(1.74, 0.2, 1.74), accent, bandMaterial, CF(0, 0.8, 0)).Name = "Pattern"
		else
			for _, height in ipairs({1.05, 1.62}) do
				local w = layerAt(DETAILED, height)[3] + 0.04
				add(V(w, 0.2, w * NARROW), accent, bandMaterial, CF(0, height, 0)).Name = "Pattern"
				add(V(w * NARROW, 0.2, w), accent, bandMaterial, CF(0, height, 0)).Name = "Pattern"
			end
		end
	end
	if not lite and def.decor and Decor[def.decor] then
		Decor[def.decor](function(size, color, mat, cf, studs)
			return add(size, color, mat or "SmoothPlastic", cf, studs)
		end, def)
	elseif lite and def.decor == "lavaSmall" then
		add(V(0.12, 0.5, 0.04), accent, "Neon", CF(0.2, 0.9, -0.86) * CFrame.Angles(0, 0, rad(25)))
	end	if not lite and def.paw then
		paw(function(size, color, mat, cf, studs)
			return add(size, color, mat or "SmoothPlastic", cf, studs)
		end, def.paw)
	end

	if mutated then
		MutationBuilder.addEggParts(function(size, color, mat, cf, studs)
			return add(size, color, mat or "SmoothPlastic", cf, studs)
		end, def, lite)
	end

	local cracks = {}
	if options.cracks then
		for setIndex, azimuth in ipairs(CRACK_AZIMUTHS) do
			local group = {}
			for step = 0, 3 do
				local height = 1.95 - step * 0.36
				local tilt = step % 2 == 0 and -35 or 35
				local crack = add(V(0.08, 0.42, 0.06), c(40, 28, 26), "SmoothPlastic",
					surface(azimuth + (step % 2 == 0 and -7 or 7), height, 0.02) * CFrame.Angles(0, 0, rad(tilt)))
				crack.Name = "Crack" .. setIndex
				crack.Transparency = 1
				table.insert(group, crack)
			end
			cracks[setIndex] = group
		end
	end

	if not options.icon and def.glow and upper then
		sparkles(upper, def.glow)
		if not options.noLight then
			local light = Instance.new("PointLight")
			light.Color = def.glow
			light.Brightness = 1
			light.Range = 7 * scale
			light.Parent = upper
		end
	end

	-- Kreuz-Schichten und Muster liegen sonst exakt aufeinander (flackernde Flaechen)
	PartKit.separate(model)
	model.WorldPivot = CFrame.identity
	return {model = model, cracks = cracks, height = 2.3 * scale, scale = scale}
end

-- Blendet die Riss-Stufen 1-3 ein.
function EggBuilder.setCracks(egg: any, stage: number)
	for setIndex, group in ipairs(egg.cracks) do
		local visible = setIndex <= stage
		for _, crack in ipairs(group) do
			crack.Transparency = visible and 0 or 1
		end
	end
end

return EggBuilder
