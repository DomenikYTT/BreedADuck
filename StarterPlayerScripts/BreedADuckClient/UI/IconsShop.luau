-- Eigene 3D-Icons fuer alles im Shop: Kategorien (cat_*), Gamepaesse (pass_*), Boosts (boost_*).
-- Jedes Ding hat sein eigenes Icon. Stil (Kontur, Licht, Glanz) kommt automatisch aus
-- UI.IconStyle / Shared.StyleGuide. Welches Icon wo erscheint, steht in den Daten:
--   MonetizationData.Passes[i].icon, ShopData.Boosts[i].icon, ShopPanel.CATEGORIES.
-- Vorderseite = Richtung -Z (dort steht die Kamera), oben = +Y.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PartKit = require(ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Build"):WaitForChild("PartKit"))

local B = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad
local rgb = Color3.fromRGB
local ANG = CFrame.Angles

-- Palette -------------------------------------------------------------------------------------
local GOLD, GOLD_LIGHT, GOLD_DARK = rgb(255, 196, 40), rgb(255, 230, 120), rgb(214, 140, 20)
local WHITE, INK = rgb(255, 255, 255), rgb(40, 32, 60)
local RED, PINK, ROSE = rgb(240, 64, 84), rgb(255, 120, 186), rgb(255, 186, 214)
local GREEN, MINT, LEAF = rgb(72, 204, 92), rgb(150, 236, 170), rgb(50, 170, 80)
local BLUE, SKY, NAVY = rgb(52, 140, 250), rgb(140, 210, 255), rgb(36, 80, 190)
local PURPLE, LILAC = rgb(140, 72, 230), rgb(200, 160, 255)
local ORANGE, YELLOW = rgb(255, 146, 36), rgb(255, 224, 60)
local WOOD, WOOD_DARK = rgb(196, 130, 70), rgb(140, 86, 44)
local SILVER = rgb(214, 222, 236)

-- Grundformen ---------------------------------------------------------------------------------
local function m(): Model
	return Instance.new("Model")
end

local function part(model: Model, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: string?): Part
	local p = PartKit.base(size, color, material)
	p.Shape = shape
	p.CFrame = cf
	p.Parent = model
	return p
end

local function block(model: Model, size: Vector3, cf: CFrame, color: Color3, material: string?): Part
	return part(model, Enum.PartType.Block, size, cf, color, material)
end

local function ball(model: Model, d: number, pos: Vector3, color: Color3, material: string?): Part
	return part(model, Enum.PartType.Ball, V(d, d, d), CF(pos), color, material)
end

local function egg(model: Model, size: Vector3, cf: CFrame, color: Color3, material: string?): Part
	return PartKit.ball(model, size, cf, color, material)
end

-- Zylinder senkrecht (Achse Y) bzw. zur Kamera (Achse Z)
local function cylY(model: Model, h: number, d: number, cf: CFrame, color: Color3, material: string?): Part
	return part(model, Enum.PartType.Cylinder, V(h, d, d), cf * ANG(0, 0, math.pi / 2), color, material)
end

local function cylZ(model: Model, h: number, d: number, cf: CFrame, color: Color3, material: string?): Part
	return part(model, Enum.PartType.Cylinder, V(h, d, d), cf * ANG(0, math.pi / 2, 0), color, material)
end

-- Gleichschenkliges Dreieck in der XY-Ebene: Basis-Mitte im Ursprung von cf, Spitze nach +Y
local function tri(model: Model, base: number, height: number, thick: number, cf: CFrame, color: Color3, material: string?)
	local w = base / 2
	PartKit.wedge(model, V(thick, height, w), cf * CF(-w / 2, height / 2, 0) * ANG(0, rad(90), 0), color, material)
	PartKit.wedge(model, V(thick, height, w), cf * CF(w / 2, height / 2, 0) * ANG(0, rad(-90), 0), color, material)
end

local function star(model: Model, cf: CFrame, rOut: number, rIn: number, thick: number, color: Color3, material: string?)
	cylZ(model, thick, rIn * 2.05, cf, color, material)
	local base = 2 * rIn * math.sin(rad(36)) * 1.2
	for i = 0, 4 do
		tri(model, base, rOut - rIn * 0.72, thick, cf * ANG(0, 0, rad(72 * i)) * CF(0, rIn * 0.72, 0), color, material)
	end
end

local function sparkle(model: Model, pos: Vector3, s: number, color: Color3?)
	local c = color or WHITE
	block(model, V(0.16 * s, 0.9 * s, 0.12), CF(pos), c, "Neon")
	block(model, V(0.9 * s, 0.16 * s, 0.12), CF(pos), c, "Neon")
	ball(model, 0.34 * s, pos, c, "Neon")
end

local function arrowUp(model: Model, cf: CFrame, s: number, color: Color3)
	block(model, V(0.62 * s, 1.2 * s, 0.45 * s), cf * CF(0, 0.6 * s, 0), color)
	tri(model, 1.6 * s, 1.0 * s, 0.45 * s, cf * CF(0, 1.15 * s, 0), color)
end

local function duckling(model: Model, cf: CFrame, s: number, color: Color3?)
	local body = color or YELLOW
	egg(model, V(1.5, 1.15, 1.25) * s, cf * CF(0, 0.58 * s, 0), body)
	egg(model, V(0.5, 0.42, 0.9) * s, cf * CF(0.62 * s, 0.68 * s, 0.05 * s) * ANG(0, 0, rad(-20)), body)
	ball(model, 0.95 * s, (cf * CF(-0.1 * s, 1.35 * s, -0.25 * s)).Position, body)
	egg(model, V(0.5, 0.2, 0.42) * s, cf * CF(-0.1 * s, 1.28 * s, -0.78 * s), ORANGE)
	for x = -1, 1, 2 do
		ball(model, 0.16 * s, (cf * CF(-0.1 * s + x * 0.22 * s, 1.47 * s, -0.68 * s)).Position, INK)
	end
end

local function coin(model: Model, cf: CFrame, d: number, color: Color3?, rim: Color3?)
	cylZ(model, 0.32, d, cf, rim or GOLD_DARK, "Metal")
	cylZ(model, 0.36, d * 0.78, cf, color or GOLD, "Metal")
	star(model, cf * CF(0, 0, -0.2), d * 0.22, d * 0.1, 0.06, GOLD_LIGHT)
end

local function crown(model: Model, cf: CFrame, s: number)
	block(model, V(3, 0.95, 1) * s, cf * CF(0, 0.48 * s, 0), GOLD, "Metal")
	block(model, V(3.12, 0.24, 1.08) * s, cf * CF(0, 0.14 * s, 0), GOLD_DARK, "Metal")
	for i, x in ipairs({-1.05, 0, 1.05}) do
		local h = (i == 2 and 1.75 or 1.35) * s
		tri(model, 1.15 * s, h, 0.9 * s, cf * CF(x * s, 0.92 * s, 0), GOLD, "Metal")
		ball(model, 0.5 * s, (cf * CF(x * s, 0.92 * s + h, 0)).Position, GOLD_LIGHT, "Metal")
	end
	ball(model, 0.62 * s, (cf * CF(0, 0.5 * s, -0.5 * s)).Position, RED, "Neon")
	for x = -1, 1, 2 do
		ball(model, 0.4 * s, (cf * CF(x * 1.05 * s, 0.5 * s, -0.5 * s)).Position, SKY, "Neon")
	end
end

local function paw(model: Model, cf: CFrame, s: number, color: Color3)
	egg(model, V(1.1, 0.9, 0.3) * s, cf * CF(0, -0.25 * s, 0), color)
	for i, a in ipairs({-55, -18, 18, 55}) do
		local r = (i == 2 or i == 3) and 0.95 or 0.85
		local p = cf * CF(math.sin(rad(a)) * r * s, 0.25 * s + math.cos(rad(a)) * r * s * 0.55, 0)
		egg(model, V(0.42, 0.5, 0.3) * s, p, color)
	end
end

-- Kategorien ---------------------------------------------------------------------------------
-- Featured: goldener Stern mit roter Schleife
function B.cat_featured()
	local model = m()
	local c = CF(0, 2.4, 0)
	for x = -1, 1, 2 do
		block(model, V(0.7, 1.9, 0.2), c * CF(x * 0.55, -1.6, 0.3) * ANG(0, 0, rad(x * 18)), RED)
	end
	star(model, c, 2, 0.95, 0.6, GOLD, "Metal")
	star(model, c * CF(0, 0, -0.33), 1.35, 0.62, 0.08, GOLD_LIGHT)
	sparkle(model, V(1.9, 3.9, -0.4), 0.8)
	sparkle(model, V(-2, 1.4, -0.4), 0.6)
	return model
end

-- Gamepasses: goldenes Ticket
function B.cat_passes()
	local model = m()
	local c = CF(0, 1.8, 0) * ANG(0, 0, rad(10))
	block(model, V(3.8, 2.3, 0.3), c, ORANGE)
	block(model, V(3.8, 0.45, 0.32), c * CF(0, 0.55, 0), YELLOW)
	for i = -2, 2 do
		ball(model, 0.18, (c * CF(-0.95, i * 0.42, -0.18)).Position, WHITE)
	end
	star(model, c * CF(0.6, -0.2, -0.2), 0.75, 0.35, 0.18, WHITE)
	return model
end

-- VIP: Krone mit Edelsteinen
function B.cat_vip()
	local model = m()
	crown(model, CF(0, 0, 0), 1)
	sparkle(model, V(1.9, 3.3, -0.6), 0.6)
	return model
end

-- Ducklings: Stapel blauer Muenzen mit Kueken obendrauf
function B.cat_ducklings()
	local model = m()
	for i = 0, 2 do
		cylY(model, 0.42, 2.6, CF(i * 0.08, 0.22 + i * 0.44, 0), i % 2 == 0 and BLUE or SKY)
	end
	cylY(model, 0.08, 2.1, CF(0.16, 1.32, 0), WHITE)
	duckling(model, CF(0.1, 1.36, 0) * ANG(0, rad(15), 0), 0.95)
	return model
end

-- Pet Eggs: Nest mit zwei Eiern
function B.cat_eggs()
	local model = m()
	cylY(model, 0.9, 3.6, CF(0, 0.45, 0), WOOD)
	cylY(model, 0.92, 2.9, CF(0, 0.47, 0), WOOD_DARK)
	for i = 0, 7 do
		local a = rad(i * 45)
		block(model, V(1, 0.22, 0.3), CF(math.cos(a) * 1.7, 0.85, math.sin(a) * 1.7) * ANG(0, -a, rad(12)), WOOD)
	end
	egg(model, V(1.5, 2, 1.5), CF(-0.55, 1.6, 0.2) * ANG(0, 0, rad(12)), MINT)
	egg(model, V(1.6, 2.1, 1.6), CF(0.6, 1.65, -0.1) * ANG(0, 0, rad(-10)), LILAC)
	paw(model, CF(0.62, 1.7, -0.86) * ANG(0, 0, rad(-10)), 0.55, PURPLE)
	for _, p in ipairs({V(-0.85, 2, -0.55), V(-0.35, 1.3, -0.68)}) do
		ball(model, 0.3, p, GREEN)
	end
	return model
end

-- Boosts: runde Zauberflasche
function B.cat_boosts()
	local model = m()
	ball(model, 2.7, V(0, 1.35, 0), PURPLE)
	egg(model, V(2.5, 1.2, 2.5), CF(0, 1, 0), PINK)
	ball(model, 0.55, V(-0.6, 1.95, -1.05), WHITE, "Neon")
	cylY(model, 0.9, 0.95, CF(0, 2.9, 0), LILAC)
	cylY(model, 0.5, 1.15, CF(0, 3.5, 0), WOOD)
	for i, p in ipairs({V(0.5, 4.2, -0.2), V(-0.3, 4.6, -0.2), V(0.25, 5.05, -0.2)}) do
		ball(model, 0.42 - i * 0.08, p, ROSE, "Neon")
	end
	return model
end

-- Limitiert: Sanduhr
function B.cat_limited()
	local model = m()
	for y = 0.22, 3.98, 3.76 do
		cylY(model, 0.44, 2.9, CF(0, y, 0), WOOD)
	end
	for x = -1, 1, 2 do
		cylY(model, 3.4, 0.28, CF(x * 1.15, 2.1, -0.6), WOOD_DARK)
	end
	egg(model, V(2, 1.75, 2), CF(0, 3, 0), SKY)
	egg(model, V(2, 1.75, 2), CF(0, 1.25, 0), GOLD)
	egg(model, V(0.5, 0.5, 0.5), CF(0, 2.15, 0), GOLD)
	ball(model, 0.5, V(-0.45, 3.3, -0.85), WHITE, "Neon")
	return model
end

-- Event-Shop: eingewickeltes Bonbon
function B.cat_event()
	local model = m()
	local c = CF(0, 1.6, 0) * ANG(0, 0, rad(-12))
	egg(model, V(2.4, 1.7, 1.7), c, PINK)
	for x = -1, 1, 2 do
		tri(model, 1.6, 1.2, 0.4, c * CF(x * 1.05, 0, 0) * ANG(0, 0, rad(-x * 90)), ROSE)
	end
	for _, p in ipairs({V(-0.5, 0.25, -0.8), V(0.25, -0.2, -0.82), V(0.45, 0.45, -0.75)}) do
		ball(model, 0.34, (c * CF(p)).Position, WHITE)
	end
	return model
end

-- Gamepaesse ---------------------------------------------------------------------------------
-- VIP: Krone auf Samtkissen
function B.pass_vip()
	local model = m()
	block(model, V(3.6, 0.9, 2.4), CF(0, 0.45, 0), PURPLE)
	block(model, V(3.7, 0.2, 2.5), CF(0, 0.92, 0), LILAC)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			ball(model, 0.42, V(x * 1.8, 0.45, z * 1.2), GOLD, "Metal")
		end
	end
	crown(model, CF(0, 1, 0.1), 0.95)
	sparkle(model, V(1.8, 3.4, -0.6), 0.6)
	return model
end

-- QuickSell: Blitz vor einer Muenze
function B.pass_quicksell()
	local model = m()
	coin(model, CF(-0.7, 1.6, 0.6), 2.6)
	local c = CF(0.4, 1.8, -0.1) * ANG(0, 0, rad(-14))
	block(model, V(0.95, 1.9, 0.5), c * CF(0.15, 0.85, 0) * ANG(0, 0, rad(-18)), YELLOW, "Neon")
	block(model, V(1.7, 0.55, 0.5), c * CF(0, 0, 0), YELLOW, "Neon")
	tri(model, 1.1, 1.8, 0.5, c * CF(-0.2, -0.05, 0) * ANG(0, 0, math.pi), YELLOW, "Neon")
	return model
end

-- Pocket Egg Market: Einkaufstasche mit Ei
function B.pass_pocketmarket()
	local model = m()
	egg(model, V(1.6, 2, 1.4), CF(0.2, 2.9, 0.1) * ANG(0, 0, rad(-12)), rgb(255, 244, 220))
	ball(model, 0.3, V(0.05, 3.2, -0.6), ORANGE)
	ball(model, 0.22, V(0.55, 2.8, -0.6), ORANGE)
	block(model, V(2.8, 2.7, 1.5), CF(0, 1.35, 0), GREEN)
	block(model, V(2.85, 0.4, 1.55), CF(0, 2.55, 0), MINT)
	for x = -1, 1, 2 do
		block(model, V(0.18, 1, 0.18), CF(x * 0.55, 3.1, -0.65), WOOD_DARK)
	end
	block(model, V(1.28, 0.18, 0.18), CF(0, 3.55, -0.65), WOOD_DARK)
	star(model, CF(0, 1.3, -0.78), 0.65, 0.3, 0.1, YELLOW)
	return model
end

-- AutoCollect: Hufeisen-Magnet mit Muenzen
function B.pass_autocollect()
	local model = m()
	local c = CF(0, 0.2, 0) * ANG(0, 0, rad(-20))
	for x = -1, 1, 2 do
		block(model, V(0.95, 2, 0.95), c * CF(x * 0.95, 2.1, 0), RED)
		block(model, V(0.97, 0.7, 0.97), c * CF(x * 0.95, 3.35, 0), SILVER, "Metal")
		ball(model, 0.95, (c * CF(x * 0.62, 0.95, 0)).Position, RED)
	end
	block(model, V(1.4, 0.95, 0.95), c * CF(0, 0.75, 0), RED)
	block(model, V(0.95, 0.5, 0.95), c * CF(0, 1.25, 0), RED)
	coin(model, CF(1.7, 4.2, -0.2) * ANG(0, 0, rad(20)), 1.1)
	coin(model, CF(0.4, 4.9, -0.2) * ANG(0, 0, rad(-15)), 0.9)
	return model
end

-- 2x Gold: zwei gekreuzte Goldbarren
function B.pass_gold2x()
	local model = m()
	local function bar(cf: CFrame)
		block(model, V(2.8, 0.8, 1.3), cf, GOLD_DARK, "Metal")
		block(model, V(2.4, 0.25, 0.95), cf * CF(0, 0.5, 0), GOLD, "Metal")
		block(model, V(2.4, 0.06, 0.06), cf * CF(0, 0.64, -0.3), GOLD_LIGHT, "Neon")
	end
	bar(CF(0, 0.4, 0) * ANG(0, rad(20), 0))
	bar(CF(0.1, 1.2, -0.1) * ANG(0, rad(-25), 0))
	sparkle(model, V(1.3, 2.4, -0.6), 0.75)
	return model
end

-- Lucky Breeding: goldenes Hufeisen mit Kleeblatt
function B.pass_lucky()
	local model = m()
	for i = 0, 10 do
		local a = rad(-30 + i * 24)
		ball(model, 0.85, V(math.cos(a) * 1.5, 1.8 + math.sin(a) * -1.5, 0), GOLD, "Metal")
		if i % 2 == 1 then
			ball(model, 0.2, V(math.cos(a) * 1.5, 1.8 + math.sin(a) * -1.5, -0.42), GOLD_DARK)
		end
	end
	local c = V(0, 2.3, -0.3)
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		egg(model, V(0.75, 0.75, 0.2), CF(c + V(math.cos(a) * 0.38, math.sin(a) * 0.38, 0)), GREEN)
	end
	block(model, V(0.12, 0.7, 0.12), CF(c + V(0.12, -0.6, 0)) * ANG(0, 0, rad(-15)), LEAF)
	return model
end

-- Extra Duck Slots: kleiner Teich mit Ente und Plus
function B.pass_slots()
	local model = m()
	cylY(model, 0.9, 3.8, CF(0, 0.45, 0), rgb(170, 176, 196))
	cylY(model, 0.94, 3.1, CF(0, 0.48, 0), rgb(80, 180, 250))
	duckling(model, CF(-0.4, 0.9, 0.1) * ANG(0, rad(25), 0), 1)
	local p = CF(1.35, 2.7, -0.4)
	block(model, V(1.4, 0.45, 0.4), p, GREEN)
	block(model, V(0.45, 1.4, 0.4), p, GREEN)
	return model
end

-- Pet-Slot 3: rosa Haustier-Marke mit Pfote
function B.pass_petslot3()
	local model = m()
	local c = CF(0, 1.8, 0)
	cylY(model, 0.3, 0.9, CF(0, 3.5, 0) * ANG(rad(90), 0, 0), GOLD, "Metal")
	cylZ(model, 0.4, 3.3, c, WHITE)
	cylZ(model, 0.45, 2.8, c, PINK)
	paw(model, c * CF(0, -0.05, -0.28), 0.95, rgb(200, 50, 120))
	return model
end

-- Pet-Slot 4: violettes Halsband mit Marke
function B.pass_petslot4()
	local model = m()
	for i = 0, 13 do
		local a = rad(i * (360 / 14))
		egg(model, V(0.8, 0.55, 0.8), CF(math.cos(a) * 1.6, 2.6 + math.sin(a) * 0.35, math.sin(a) * 1.6) * ANG(0, -a, 0), PURPLE)
	end
	for i = 0, 6 do
		local a = rad(i * (360 / 7) + 10)
		ball(model, 0.22, V(math.cos(a) * 1.62, 2.75 + math.sin(a) * 0.35, math.sin(a) * 1.62 - 0.35), GOLD, "Metal")
	end
	cylZ(model, 0.18, 0.5, CF(0, 2.05, -1.65), GOLD, "Metal")
	local tag = CF(0, 1.1, -1.75)
	star(model, tag, 1.05, 0.5, 0.35, GOLD, "Metal")
	paw(model, tag * CF(0, 0.02, -0.22), 0.35, PURPLE)
	return model
end

-- Boosts ---------------------------------------------------------------------------------------
-- 2x Coins: zwei Muenzstapel mit Pfeil
function B.boost_coins2x()
	local model = m()
	for i = 0, 3 do
		cylY(model, 0.36, 1.6, CF(-0.9, 0.18 + i * 0.38, 0), i % 2 == 0 and GOLD or GOLD_DARK, "Metal")
	end
	for i = 0, 5 do
		cylY(model, 0.36, 1.6, CF(0.8, 0.18 + i * 0.38, 0.2), i % 2 == 0 and GOLD or GOLD_DARK, "Metal")
	end
	coin(model, CF(0.75, 2.85, -0.1) * ANG(0, 0, rad(15)), 1.5)
	arrowUp(model, CF(-0.9, 1.7, -0.4), 0.8, GREEN)
	return model
end

-- 2x Gold: Goldnuggets mit Pfeil
function B.boost_gold2x()
	local model = m()
	for _, n in ipairs({{V(-0.7, 0.6, 0), 1.3}, {V(0.6, 0.55, 0.1), 1.2}, {V(0, 0.75, -0.6), 1.1}, {V(-0.1, 1.45, 0.1), 1.15}, {V(0.9, 1.2, -0.3), 0.7}}) do
		egg(model, V(n[2] * 1.2, n[2], n[2]), CF(n[1]) * ANG(0, rad(n[2] * 70), rad(n[2] * 25)), GOLD, "Metal")
	end
	arrowUp(model, CF(1.4, 1.5, -0.5), 0.75, GREEN)
	sparkle(model, V(-1.1, 2.3, -0.7), 0.6)
	return model
end

-- Gluecks-Boost: Regenbogen mit Wolken
function B.boost_luck()
	local model = m()
	local colors = {RED, ORANGE, YELLOW, GREEN, BLUE}
	for band, color in ipairs(colors) do
		local r = 2.3 - (band - 1) * 0.36
		for i = 0, 12 do
			local a = rad(i * 15)
			ball(model, 0.42, V(math.cos(a) * r, 0.6 + math.sin(a) * r, band * 0.02), color)
		end
	end
	for x = -1, 1, 2 do
		for _, o in ipairs({{-0.4, 0.95}, {0.35, 1.1}, {0, 1.3}}) do
			ball(model, o[2], V(x * 1.95 + o[1], 0.55 + (o[2] - 0.95) * 0.5, -0.4), WHITE)
		end
	end
	return model
end

-- Turbo-Brueten: Rakete
function B.boost_turbo()
	local model = m()
	local c = CF(0, 0, 0) * ANG(0, 0, rad(-25))
	egg(model, V(1.5, 3.2, 1.5), c * CF(0, 2.3, 0), WHITE)
	egg(model, V(1.1, 1.1, 1.1), c * CF(0, 3.55, 0), RED)
	cylZ(model, 0.2, 0.75, c * CF(0, 2.6, -0.68), SKY, "Neon")
	cylZ(model, 0.22, 0.95, c * CF(0, 2.6, -0.62), INK)
	for x = -1, 1, 2 do
		PartKit.wedge(model, V(0.25, 1.1, 0.8), c * CF(x * 0.75, 1.25, 0) * ANG(0, rad(x * 90), 0), RED)
	end
	egg(model, V(0.9, 1.3, 0.9), c * CF(0, 0.45, 0), ORANGE, "Neon")
	egg(model, V(0.55, 0.9, 0.55), c * CF(0, 0.2, 0), YELLOW, "Neon")
	return model
end

-- Candy-Boost: Bonbonglas
function B.boost_candy()
	local model = m()
	cylY(model, 2.8, 2.7, CF(0, 1.4, 0), rgb(200, 236, 255))
	cylY(model, 0.5, 2.9, CF(0, 2.95, 0), PINK)
	cylY(model, 0.3, 1.2, CF(0, 3.3, 0), ROSE)
	local candy = {RED, YELLOW, GREEN, PURPLE, ORANGE, PINK, BLUE}
	for i = 0, 6 do
		ball(model, 0.55, V(-0.8 + (i % 4) * 0.55, 0.65 + math.floor(i / 4) * 0.7 + (i % 2) * 0.2, -1.12), candy[i + 1])
	end
	ball(model, 0.35, V(-0.95, 2.2, -1.2), WHITE, "Neon")
	return model
end

return B
