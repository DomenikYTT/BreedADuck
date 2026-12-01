-- 3D-Icons aus echten Kloetzchen-Modellen (statt Emojis): einheitlicher Stil mit der Spielwelt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PartKit = require(Root.Build.PartKit)
local EggBuilder = require(Root.Build.EggBuilder)
local DecorBuilder = require(Root.Build.DecorBuilder)
local DuckBuilder = require(Root.Build.DuckBuilder)
local EggData = require(Root.Shared.EggData)
local Theme = require(Root.Shared.Theme)
local IconImages = require(Root.Shared:WaitForChild("IconImages"))

local Icons = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad
local rgb = Color3.fromRGB
local brick, plate, tile, glow, round = PartKit.brick, PartKit.plate, PartKit.tile, PartKit.glow, PartKit.round
local W = Theme.World

local function m(): Model
	return Instance.new("Model")
end

local BUILDERS = {}

function BUILDERS.egg()
	return EggBuilder.build(EggData.hatch("basic"), {icon = true}).model
end

function BUILDERS.duck()
	local rig = DuckBuilder.build("puddle", {icon = true})
	DuckBuilder.place(rig, CF(0, 0, 0) * CFrame.Angles(0, rad(-30), 0))
	return rig.model
end

function BUILDERS.basket()
	local model = m()
	brick(model, V(3, 1.4, 2.4), CF(0, 0.7, 0), W.Wood[2])
	tile(model, V(3.2, 0.3, 2.6), CF(0, 1.45, 0), W.Wood[3])
	tile(model, V(0.3, 1.8, 0.3), CF(-1.4, 2.3, 0), W.Wood[3])
	tile(model, V(0.3, 1.8, 0.3), CF(1.4, 2.3, 0), W.Wood[3])
	tile(model, V(3.1, 0.3, 0.3), CF(0, 3.2, 0), W.Wood[3])
	for i, id in ipairs({"white", "mint", "rose"}) do
		local egg = EggBuilder.build(EggData.laid(id), {scale = 0.45, icon = true})
		egg.model:PivotTo(CF(-1 + (i - 1), 1.3, 0) * CFrame.Angles(0, rad(i * 30), 0))
		egg.model.Parent = model
	end
	return model
end

function BUILDERS.house()
	local model = m()
	brick(model, V(3, 2, 3), CF(0, 1, 0), W.Cream)
	for side = -1, 1, 2 do
		PartKit.slope(model, V(3.6, 1.4, 1.8), CF(0, 2.7, side * 0.9) * CFrame.Angles(0, side > 0 and math.pi or 0, 0), W.RoofRed[1])
	end
	tile(model, V(0.8, 1.2, 0.1), CF(0, 0.6, -1.52), W.Wood[3])
	tile(model, V(0.6, 0.6, 0.1), CF(0.9, 1.3, -1.52), rgb(120, 190, 240))
	return model
end

function BUILDERS.museum()
	local model = m()
	brick(model, V(4, 0.5, 3), CF(0, 0.25, 0), rgb(230, 224, 244))
	for _, x in ipairs({-1.4, -0.45, 0.45, 1.4}) do
		tile(model, V(0.45, 2, 0.45), CF(x, 1.5, -0.9), rgb(250, 248, 255))
	end
	brick(model, V(4, 0.5, 3), CF(0, 2.75, 0), rgb(250, 248, 255))
	for side = -1, 1, 2 do
		PartKit.slope(model, V(4, 1, 1.5), CF(0, 3.5, side * 0.75) * CFrame.Angles(0, side > 0 and math.pi or 0, 0), rgb(150, 110, 230))
	end
	return model
end

function BUILDERS.trophy()
	local model = m()
	local gold = W.Gold
	brick(model, V(2, 0.6, 2), CF(0, 0.3, 0), rgb(70, 60, 90))
	brick(model, V(0.6, 1, 0.6), CF(0, 1.1, 0), gold, {material = "Metal"})
	brick(model, V(2.2, 1.6, 2.2), CF(0, 2.4, 0), gold, {material = "Metal"})
	for side = -1, 1, 2 do
		tile(model, V(0.5, 1, 0.4), CF(side * 1.35, 2.5, 0), gold, {material = "Metal"})
	end
	glow(model, V(0.7, 0.7, 0.3), CF(0, 3.6, 0) * CFrame.Angles(0, 0, rad(45)), rgb(255, 240, 170))
	return model
end

function BUILDERS.gift()
	local model = m()
	local coral = rgb(244, 98, 112)
	brick(model, V(3, 2.2, 3), CF(0, 1.1, 0), coral)
	brick(model, V(3.3, 0.6, 3.3), CF(0, 2.5, 0), Theme.lighten(coral, 0.15))
	tile(model, V(0.6, 2.9, 3.4), CF(0, 1.45, 0), W.Gold)
	tile(model, V(3.4, 2.9, 0.6), CF(0, 1.45, 0), W.Gold)
	for side = -1, 1, 2 do
		tile(model, V(1.2, 0.8, 0.5), CF(side * 0.7, 3.2, 0) * CFrame.Angles(0, 0, rad(-side * 25)), W.Gold)
	end
	return model
end

function BUILDERS.gear()
	local model = m()
	local c = CF(0, 1.6, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	round(model, 0.8, 2.4, c, rgb(150, 160, 180))
	round(model, 0.9, 0.9, c, rgb(90, 100, 120))
	for i = 0, 7 do
		tile(model, V(0.6, 0.7, 0.8), CF(0, 1.6, 0) * CFrame.Angles(0, 0, i * math.pi / 4) * CF(0, 1.35, 0), rgb(150, 160, 180))
	end
	return model
end


function BUILDERS.staff()
	local model = m()

	local outer = rgb(60, 80, 140)
	local inner = rgb(90, 120, 200)
	local gold  = rgb(255, 205, 70)

	-- Schild-Rand (dunkel): Rechteck oben + um 45° gedrehtes Quadrat als Spitze unten
	tile(model, V(2.4, 1.4, 0.6), CF(0, 2.3, 0), outer)
	tile(model, V(1.697, 1.697, 0.6), CF(0, 1.6, 0) * CFrame.Angles(0, 0, math.pi / 4), outer)

	-- Schild-Fläche (heller, etwas dicker = sichtbarer Rand)
	tile(model, V(2.0, 1.2, 0.8), CF(0, 2.2, 0), inner)
	tile(model, V(1.414, 1.414, 0.8), CF(0, 1.62, 0) * CFrame.Angles(0, 0, math.pi / 4), inner)

	-- Stern (4 Hauptspitzen + 4 kleine diagonale Spitzen)
	local sc = CF(0, 1.95, 0)
	tile(model, V(0.24, 1.3, 1.0), sc, gold)
	tile(model, V(1.3, 0.24, 1.0), sc, gold)
	tile(model, V(0.2, 0.85, 1.0), sc * CFrame.Angles(0, 0, math.pi / 4), gold)
	tile(model, V(0.2, 0.85, 1.0), sc * CFrame.Angles(0, 0, -math.pi / 4), gold)

	return model
end


function BUILDERS.upgrade()
	local model = m()
	local teal = W.RoofTeal[1]
	brick(model, V(1.2, 1.8, 1.2), CF(0, 0.9, 0), teal)
	brick(model, V(3, 1, 1.2), CF(0, 2.2, 0), teal, {studs = "none"})
	brick(model, V(1.8, 0.8, 1.2), CF(0, 3.0, 0), teal, {studs = "none"})
	brick(model, V(0.8, 0.6, 1.2), CF(0, 3.6, 0), teal, {studs = "none"})
	return model
end

function BUILDERS.coin()
	local model = m()
	round(model, 0.5, 3, CF(0, 1.5, 0) * CFrame.Angles(math.pi / 2, 0, 0), Theme.UI.Coin, {material = "Metal"})
	glow(model, V(0.9, 0.9, 0.3), CF(0, 1.5, -0.3) * CFrame.Angles(0, 0, rad(45)), rgb(255, 250, 210))
	return model
end

function BUILDERS.star()
	local model = m()
	local c = CF(0, 1.6, 0)
	glow(model, V(1, 1, 0.5), c * CFrame.Angles(0, 0, rad(45)), W.Gold)
	for i = 0, 3 do
		glow(model, V(0.5, 0.5, 0.4), c * CFrame.Angles(0, 0, i * math.pi / 2) * CF(0, 0.85, 0) * CFrame.Angles(0, 0, rad(45)), rgb(255, 230, 140))
	end
	return model
end

function BUILDERS.market()
	local model = m()
	local green = rgb(80, 176, 96)
	brick(model, V(3.4, 1.4, 1.6), CF(0, 0.7, 0), W.Wood[1])
	for x = -1.5, 1.5, 3 do
		tile(model, V(0.25, 2.2, 0.25), CF(x, 2.4, 0.5), W.Wood[3])
	end
	for i = 0, 3 do
		plate(model, V(0.9, 0.3, 2), CF(-1.35 + i * 0.9, 3.5, -0.1) * CFrame.Angles(rad(15), 0, 0), i % 2 == 0 and green or W.Cream)
	end
	return model
end

function BUILDERS.clock()
	local model = m()
	local c = CF(0, 1.7, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	round(model, 0.8, 3.2, c, rgb(250, 248, 240))
	round(model, 0.9, 3.5, CF(0, 1.7, 0.1) * CFrame.Angles(math.pi / 2, 0, 0), W.RoofTeal[1])
	tile(model, V(0.25, 1.1, 0.2), CF(0, 2.2, -0.5), Theme.UI.Ink)
	tile(model, V(0.8, 0.25, 0.2), CF(0.35, 1.7, -0.5), Theme.UI.Ink)
	brick(model, V(0.8, 0.6, 0.8), CF(0, 3.6, 0), W.RoofTeal[3])
	return model
end

function BUILDERS.coins()
	local model = m()
	for i = 0, 3 do
		round(model, 0.4, 2.4, CF(0.15 * (i % 2), 0.2 + i * 0.42, 0), Theme.UI.Coin, {material = "Metal"})
	end
	round(model, 0.4, 2.4, CF(1.9, 0.2, 0.4), Theme.UI.Coin, {material = "Metal"})
	round(model, 0.4, 2.4, CF(1.8, 0.62, 0.3), Theme.UI.Coin, {material = "Metal"})
	return model
end

function BUILDERS.nest()
	local model = m()
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		brick(model, V(1.6, 0.8, 0.8), CFrame.Angles(0, a, 0) * CF(0, 0.4, 1.4), i % 2 == 0 and rgb(232, 196, 110) or rgb(206, 160, 84), {studs = "top"})
	end
	local egg = EggBuilder.build(EggData.hatch("basic"), {scale = 0.55, icon = true})
	egg.model:PivotTo(CF(0, 0.2, 0))
	egg.model.Parent = model
	return model
end

function BUILDERS.magnet()
	local model = m()
	local red = rgb(226, 72, 80)
	brick(model, V(1, 2.4, 1), CF(-1.1, 1.6, 0), red, {studs = "none"})
	brick(model, V(1, 2.4, 1), CF(1.1, 1.6, 0), red, {studs = "none"})
	brick(model, V(3.2, 1, 1), CF(0, 3.1, 0), red, {studs = "none"})
	tile(model, V(1.04, 0.7, 1.04), CF(-1.1, 0.35, 0), rgb(220, 224, 236))
	tile(model, V(1.04, 0.7, 1.04), CF(1.1, 0.35, 0), rgb(220, 224, 236))
	return model
end

function BUILDERS.robot()
	local model = m()
	local body = rgb(170, 180, 200)
	brick(model, V(2.2, 1.8, 1.6), CF(0, 0.9, 0), body)
	brick(model, V(1.8, 1.4, 1.4), CF(0, 2.6, 0), body)
	for side = -1, 1, 2 do
		glow(model, V(0.4, 0.4, 0.1), CF(side * 0.4, 2.7, -0.72), rgb(80, 220, 240))
	end
	tile(model, V(0.15, 0.7, 0.15), CF(0, 3.6, 0), rgb(80, 90, 110))
	glow(model, V(0.35, 0.35, 0.35), CF(0, 4.05, 0), rgb(255, 90, 90))
	return model
end

function BUILDERS.tree()
	local model = m()
	brick(model, V(1, 2, 1), CF(0, 1, 0), W.Wood[3])
	brick(model, V(3, 1.6, 3), CF(0, 2.8, 0), W.Leaf[1])
	brick(model, V(2, 1, 2), CF(0, 4.1, 0), W.Leaf[2])
	return model
end

function BUILDERS.crown()
	local model = m()
	local gold = W.Gold
	local metal = {material = "Metal"}
	-- Reif aus vier Steinen
	brick(model, V(3.6, 1, 0.7), CF(0, 0.5, -1.45), gold, metal)
	brick(model, V(3.6, 1, 0.7), CF(0, 0.5, 1.45), gold, metal)
	brick(model, V(0.7, 1, 2.2), CF(-1.45, 0.5, 0), gold, metal)
	brick(model, V(0.7, 1, 2.2), CF(1.45, 0.5, 0), gold, metal)
	-- Zacken: hohe an den Ecken mit Leuchtperlen, kleine in der Mitte jeder Seite
	for _, x in ipairs({-1.45, 1.45}) do
		for _, z in ipairs({-1.45, 1.45}) do
			brick(model, V(0.7, 1.2, 0.7), CF(x, 1.6, z), gold, metal)
			glow(model, V(0.42, 0.42, 0.42), CF(x, 2.45, z) * CFrame.Angles(0, rad(45), rad(45)), rgb(255, 244, 190))
		end
	end
	brick(model, V(0.6, 0.8, 0.6), CF(0, 1.4, -1.45), gold, metal)
	brick(model, V(0.6, 0.8, 0.6), CF(0, 1.4, 1.45), gold, metal)
	brick(model, V(0.6, 0.8, 0.6), CF(-1.45, 1.4, 0), gold, metal)
	brick(model, V(0.6, 0.8, 0.6), CF(1.45, 1.4, 0), gold, metal)
	-- Edelsteine
	glow(model, V(0.62, 0.62, 0.2), CF(0, 0.55, -1.85) * CFrame.Angles(0, 0, rad(45)), rgb(240, 70, 110))
	glow(model, V(0.5, 0.5, 0.2), CF(-1.85, 0.55, 0) * CFrame.Angles(0, rad(90), rad(45)), rgb(80, 200, 255))
	glow(model, V(0.5, 0.5, 0.2), CF(1.85, 0.55, 0) * CFrame.Angles(0, rad(90), rad(45)), rgb(90, 220, 120))
	return model
end

-- Shop-Update: Waehrungen, Gamepasses, Events ----------------------------------------------
local GOLD = rgb(255, 196, 40)

-- Goldbarren-Stapel (Waehrung Gold)
function BUILDERS.gold()
	local model = m()
	local metal = {material = "Metal"}
	local function bar(cf: CFrame)
		brick(model, V(2.4, 0.7, 1.2), cf, GOLD, {material = "Metal", studs = "none"})
		tile(model, V(1.9, 0.12, 0.8), cf * CF(0, 0.4, 0), rgb(255, 230, 130), metal)
	end
	bar(CF(-0.65, 0.35, 0))
	bar(CF(0.65, 0.35, 0.2) * CFrame.Angles(0, rad(8), 0))
	bar(CF(0, 1.1, 0.1) * CFrame.Angles(0, rad(-6), 0))
	glow(model, V(0.5, 0.5, 0.2), CF(0.9, 1.7, -0.5) * CFrame.Angles(0, 0, rad(45)), rgb(255, 250, 210))
	return model
end

-- Ducklings: blauer Smaragd im Treppenschliff (abgeschraegte Ecken, gestufte Facetten)
-- mit einfacher weisser Ente auf der Tafel
local function emeraldShape(model: Model, width: number, height: number, depth: number, z: number, color: Color3, material: any?)
	local cut = math.min(width, height) * 0.2
	local opts = {material = material or "SmoothPlastic"}
	tile(model, V(width - cut * 2, height, depth), CF(0, height / 2, z), color, opts)
	tile(model, V(width, height - cut * 2, depth), CF(0, height / 2, z), color, opts)
	local half = cut * math.sqrt(2)
	for _, sx in ipairs({-1, 1}) do
		for _, sy in ipairs({-1, 1}) do
			local corner = V(sx * (width / 2 - cut), height / 2 + sy * (height / 2 - cut), z)
			tile(model, V(half, half, depth), CF(corner) * CFrame.Angles(0, 0, rad(45)), color, opts)
		end
	end
end

function BUILDERS.ducklings()
	local model = m()
	local deep, mid, light = rgb(22, 84, 214), rgb(52, 146, 255), rgb(120, 200, 255)
	emeraldShape(model, 2.4, 3.2, 1.1, 0, deep)
	emeraldShape(model, 2.0, 2.8, 0.2, -0.6, mid)
	emeraldShape(model, 1.5, 2.2, 0.2, -0.72, light)
	local function lift(part: Part, y: number)
		part.CFrame += Vector3.new(0, y, 0)
	end
	-- Treppenstufen zentrieren (Formen liegen auf y = 0 .. h)
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") and math.abs(part.Position.Z + 0.6) < 0.01 then
			lift(part, 0.2)
		end
		if part:IsA("BasePart") and math.abs(part.Position.Z + 0.72) < 0.01 then
			lift(part, 0.5)
		end
	end
	-- Ente
	local white = rgb(255, 255, 255)
	local emblem = CF(0.05, 1.5, -0.86)
	tile(model, V(0.9, 0.52, 0.08), emblem, white)
	tile(model, V(0.5, 0.5, 0.08), emblem * CF(-0.28, 0.46, 0), white)
	tile(model, V(0.28, 0.16, 0.08), emblem * CF(-0.62, 0.42, 0), rgb(255, 160, 40))
	tile(model, V(0.3, 0.26, 0.08), emblem * CF(0.5, 0.2, 0) * CFrame.Angles(0, 0, rad(32)), white)
	tile(model, V(0.11, 0.11, 0.06), emblem * CF(-0.36, 0.53, -0.04), rgb(30, 30, 40))
	-- Glanzpunkte
	glow(model, V(0.34, 0.12, 0.06), CF(-0.62, 2.62, -0.86) * CFrame.Angles(0, 0, rad(-45)), white)
	glow(model, V(0.14, 0.14, 0.06), CF(-0.42, 2.78, -0.86), white)
	return model
end

function BUILDERS.candy()
	return DecorBuilder.candyPickup(1)
end

function BUILDERS.lollipop()
	return DecorBuilder.item("lollipop") or m()
end

-- Gluecksrad
function BUILDERS.wheel()
	local model = m()
	local colors = {rgb(255, 96, 150), rgb(255, 170, 60), rgb(255, 222, 70), rgb(110, 220, 120), rgb(80, 200, 255), rgb(110, 130, 255), rgb(180, 110, 255), rgb(255, 255, 255)}
	local center = CF(0, 2, 0)
	for i, color in ipairs(colors) do
		tile(model, V(0.95, 1.5, 0.2), center * CFrame.Angles(0, 0, i * math.pi / 4) * CF(0, 0.85, 0), color)
	end
	for i = 0, 15 do
		tile(model, V(0.5, 0.22, 0.3), center * CFrame.Angles(0, 0, i * math.pi / 8) * CF(0, 1.7, 0), GOLD, {material = "Metal"})
	end
	round(model, 0.4, 0.7, center * CFrame.Angles(math.pi / 2, 0, 0) * CF(0, -0.15, 0), rgb(255, 255, 255))
	tile(model, V(0.4, 0.6, 0.3), CF(0, 3.95, -0.1), rgb(240, 60, 80))
	tile(model, V(1.4, 0.4, 0.8), CF(0, 0.2, 0.2), rgb(150, 110, 230))
	return model
end

-- Quest-Tafel mit Haken
function BUILDERS.quest()
	local model = m()
	brick(model, V(3, 3.4, 0.4), CF(0, 1.7, 0), rgb(88, 190, 100), {studs = "none"})
	for row = 0, 2 do
		local y = 2.6 - row * 0.85
		tile(model, V(0.5, 0.5, 0.1), CF(-0.9, y, -0.25), rgb(255, 255, 255))
		tile(model, V(1.4, 0.24, 0.1), CF(0.35, y, -0.25), rgb(220, 246, 220))
		tile(model, V(0.14, 0.24, 0.12), CF(-1.0, y - 0.04, -0.32) * CFrame.Angles(0, 0, rad(40)), rgb(40, 150, 60))
		tile(model, V(0.14, 0.42, 0.12), CF(-0.82, y + 0.04, -0.32) * CFrame.Angles(0, 0, rad(-35)), rgb(40, 150, 60))
	end
	glow(model, V(0.5, 0.5, 0.3), CF(0, 3.5, -0.1), rgb(255, 214, 60))
	return model
end

-- Sprechblase mit goldenem Streifen
function BUILDERS.chat()
	local model = m()
	brick(model, V(3.4, 2.2, 0.8), CF(0, 2, 0), rgb(250, 250, 255), {studs = "none"})
	tile(model, V(0.8, 0.8, 0.7), CF(-0.9, 0.8, 0) * CFrame.Angles(0, 0, rad(45)), rgb(250, 250, 255))
	tile(model, V(2.4, 0.5, 0.1), CF(0, 2, -0.42), GOLD, {material = "Metal"})
	return model
end

-- Muenze mit Blitz (QuickSell)
function BUILDERS.quicksell()
	local model = m()
	round(model, 0.5, 3, CF(0, 1.6, 0) * CFrame.Angles(math.pi / 2, 0, 0), Theme.UI.Coin, {material = "Metal"})
	local base = CF(0, 1.6, -0.35)
	glow(model, V(0.4, 1, 0.2), base * CF(0.15, 0.5, 0) * CFrame.Angles(0, 0, rad(-24)), rgb(255, 120, 40))
	glow(model, V(0.8, 0.3, 0.2), base * CF(0.02, 0.02, 0), rgb(255, 120, 40))
	glow(model, V(0.4, 1, 0.2), base * CF(-0.1, -0.48, 0) * CFrame.Angles(0, 0, rad(-24)), rgb(255, 120, 40))
	return model
end

-- Roboter mit Magnet (AutoCollect)
function BUILDERS.autocollect()
	local model = BUILDERS.robot()
	local red = rgb(226, 72, 80)
	brick(model, V(0.6, 1.4, 0.6), CF(-1.5, 2.2, 0), red, {studs = "none"})
	brick(model, V(0.6, 1.4, 0.6), CF(1.5, 2.2, 0), red, {studs = "none"})
	tile(model, V(0.64, 0.4, 0.64), CF(-1.5, 3.05, 0), rgb(220, 224, 236))
	tile(model, V(0.64, 0.4, 0.64), CF(1.5, 3.05, 0), rgb(220, 224, 236))
	return model
end

-- Vierblaettriges Kleeblatt (Lucky Breeding, Gluecks-Boost)
function BUILDERS.clover()
	local model = m()
	local center = CF(0, 2, 0)
	for i = 0, 3 do
		local leaf = center * CFrame.Angles(0, 0, i * math.pi / 2 + rad(45)) * CF(0, 0.75, 0)
		round(model, 0.3, 1.3, leaf * CFrame.Angles(math.pi / 2, 0, 0), rgb(70, 190, 90))
		round(model, 0.34, 0.5, leaf * CFrame.Angles(math.pi / 2, 0, 0), rgb(130, 230, 140))
	end
	tile(model, V(0.24, 1.6, 0.24), CF(0.2, 0.7, 0) * CFrame.Angles(0, 0, rad(-14)), rgb(50, 140, 60))
	return model
end

-- Nest mit Plus (Extra Duck Slots)
function BUILDERS.slots()
	local model = BUILDERS.nest()
	glow(model, V(1.6, 0.45, 0.45), CF(1.6, 3.2, -0.6), rgb(90, 230, 120))
	glow(model, V(0.45, 1.6, 0.45), CF(1.6, 3.2, -0.6), rgb(90, 230, 120))
	return model
end

function BUILDERS.vipduck()
	local rig = DuckBuilder.build("vipduck", {icon = true})
	DuckBuilder.place(rig, CF(0, 0, 0) * CFrame.Angles(0, rad(-30), 0))
	return rig.model
end

function BUILDERS.vipegg()
	return EggBuilder.build(EggData.hatch("pet_vip"), {icon = true}).model
end

-- Trank (Boosts)
function BUILDERS.potion()
	local model = m()
	local flask = PartKit.ball(model, V(2.6, 2.6, 2.6), CF(0, 1.4, 0), rgb(220, 240, 255), "Glass")
	flask.Transparency = 0.45
	PartKit.ball(model, V(2.1, 2.1, 2.1), CF(0, 1.25, 0), rgb(255, 110, 200), "Neon")
	tile(model, V(0.9, 0.9, 0.9), CF(0, 3, 0), rgb(220, 240, 255), {material = "Glass"})
	tile(model, V(0.7, 0.5, 0.7), CF(0, 3.6, 0), W.Wood[2])
	return model
end

-- Sanduhr (Limitiert)
function BUILDERS.hourglass()
	local model = m()
	local wood = W.Wood[2]
	brick(model, V(2.6, 0.4, 2.6), CF(0, 0.2, 0), wood)
	brick(model, V(2.6, 0.4, 2.6), CF(0, 3.8, 0), wood)
	for x = -1, 1, 2 do
		tile(model, V(0.3, 3.2, 0.3), CF(x * 1.1, 2, -1.1), wood)
	end
	for i, width in ipairs({1.8, 1.2, 0.5, 0.5, 1.2, 1.8}) do
		local glass = tile(model, V(width, 0.55, width), CF(0, 0.45 + i * 0.52, 0), rgb(220, 240, 255), {material = "Glass"})
		glass.Transparency = 0.4
	end
	tile(model, V(1.4, 0.6, 1.4), CF(0, 0.8, 0), rgb(255, 196, 80))
	tile(model, V(0.5, 0.4, 0.5), CF(0, 2.9, 0), rgb(255, 196, 80))
	return model
end

-- Einkaufstasche mit Ente (Haupt-Shop)
function BUILDERS.shop()
	local model = m()
	local yellow, orange = rgb(255, 199, 44), rgb(255, 146, 60)
	brick(model, V(3.2, 3, 1.6), CF(0, 1.5, 0), yellow, {studs = "none"})
	tile(model, V(3.24, 0.5, 1.64), CF(0, 2.8, 0), orange)
	for x = -1, 1, 2 do
		tile(model, V(0.25, 1.4, 0.25), CF(x * 0.8, 3.6, 0) * CFrame.Angles(0, 0, rad(-x * 18)), orange)
	end
	tile(model, V(1.2, 0.25, 0.25), CF(0, 4.2, 0), orange)
	local rig = DuckBuilder.build("puddle", {icon = true})
	DuckBuilder.setScale(rig, 0.32)
	DuckBuilder.place(rig, CF(0.2, 0.9, -1.2) * CFrame.Angles(0, rad(-20), 0))
	rig.model.Parent = model
	return model
end

Icons.Builders = BUILDERS

-- Rahmt ein Modell in einem ViewportFrame. props: Size, Position, AnchorPoint, Parent, ZIndex, yaw
-- Pfotenabdruck (Pets)
function BUILDERS.paw()
	local model = m()
	local pink = rgb(255, 120, 170)
	local light = rgb(255, 196, 220)
	round(model, 0.6, 2.2, CF(0, 1.3, 0) * CFrame.Angles(math.pi / 2, 0, 0), pink)
	round(model, 0.66, 1.3, CF(0, 1.3, -0.02) * CFrame.Angles(math.pi / 2, 0, 0), light)
	for _, toe in ipairs({{-1.15, 2.45, 0.9}, {-0.42, 2.95, 0.95}, {0.42, 2.95, 0.95}, {1.15, 2.45, 0.9}}) do
		round(model, 0.6, toe[3], CF(toe[1], toe[2], 0) * CFrame.Angles(math.pi / 2, 0, 0), pink)
	end
	return model
end

-- Welpe als Pet-Icon
function BUILDERS.pet()
	local PetBuilder = require(Root.Build.PetBuilder)
	local rig = PetBuilder.build("puppy", {icon = true})
	PetBuilder.place(rig, CF(0, 0, 0))
	return rig.model
end

-- Vorhaengeschloss (gesperrte Plaetze)
function BUILDERS.lock()
	local model = m()
	local gold = W.Gold
	local steel = rgb(186, 194, 212)
	local dark = rgb(70, 46, 22)
	for side = -1, 1, 2 do
		tile(model, V(0.55, 1.5, 0.55), CF(side * 0.92, 2.95, 0), steel, {material = "Metal"})
	end
	tile(model, V(2.4, 0.55, 0.55), CF(0, 3.7, 0), steel, {material = "Metal"})
	brick(model, V(3, 2.5, 1.5), CF(0, 1.25, 0), gold, {material = "Metal"})
	round(model, 0.14, 0.62, CF(0, 1.5, -0.76) * CFrame.Angles(math.pi / 2, 0, 0), dark)
	tile(model, V(0.26, 0.7, 0.12), CF(0, 1.02, -0.76), dark)
	return model
end

-- Brutplatz (Steinsockel mit Ei) als Icon fuer das Brutplatz-Design
function BUILDERS.incubator()
	local IncubatorBuilder = require(Root.Build.IncubatorBuilder)
	local model = IncubatorBuilder.skinPreview("stone", rgb(255, 196, 60))
	local egg = EggBuilder.build(EggData.hatch("forest"), {icon = true, scale = 1.85})
	egg.model:PivotTo(CF(0, 1.15, 0))
	egg.model.Parent = model
	return model
end

-- Pet Egg (Common) als Icon
function BUILDERS.petegg()
	return EggBuilder.build(EggData.hatch("pet_basic"), {icon = true}).model
end

-- Shop-Icons (Kategorien cat_*, Gamepaesse pass_*, Boosts boost_*) kommen aus UI.IconsShop
for name, builder in pairs(require(script.Parent.IconsShop)) do
	BUILDERS[name] = builder
end

function Icons.view(kind: string, props: any): ViewportFrame
	-- In Blender gerenderte Icons (Shared.IconImages) haben Vorrang vor den 3D-Modellen
	local image = IconImages[kind]
	if image and not props.model then
		local label = Instance.new("ImageLabel")
		label.Name = "Icon_" .. kind
		label.BackgroundTransparency = 1
		label.Image = image
		label.ScaleType = Enum.ScaleType.Fit
		label.Size = props.Size or UDim2.fromScale(1, 1)
		label.Position = props.Position or UDim2.new()
		label.AnchorPoint = props.AnchorPoint or Vector2.zero
		label.ZIndex = props.ZIndex or 1
		label.Parent = props.Parent
		return label :: any
	end
	local frame = Instance.new("ViewportFrame")
	frame.BackgroundTransparency = 1
	frame.Ambient = rgb(200, 200, 210)
	frame.LightColor = rgb(255, 250, 236)
	frame.LightDirection = V(-0.5, -1, 0.7)
	frame.Size = props.Size or UDim2.fromScale(1, 1)
	frame.Position = props.Position or UDim2.new()
	frame.AnchorPoint = props.AnchorPoint or Vector2.zero
	frame.ZIndex = props.ZIndex or 1
	local camera = Instance.new("Camera")
	camera.FieldOfView = 22
	camera.Parent = frame
	frame.CurrentCamera = camera
	local builder = BUILDERS[kind] or BUILDERS.star
	local model = builder()
	model.Parent = frame
	local cf, size = model:GetBoundingBox()
	local radius = size.Magnitude / 2
	local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.02
	local yaw = rad(props.yaw or -28)
	local dir = Vector3.new(math.sin(yaw), 0.42, -math.cos(yaw)).Unit
	camera.CFrame = CFrame.lookAt(cf.Position + dir * distance, cf.Position)
	-- Einheitlicher Icon-Stil (Kontur, Licht, Material): siehe UI.IconStyle / Shared.StyleGuide
	require(script.Parent.IconStyle).apply(frame, {outline = kind ~= "pet"})
	if kind == "pet" then
		frame.Ambient = rgb(235, 237, 241)
		frame.LightColor = rgb(90, 86, 80)
		frame.LightDirection = V(-0.4, -0.7, -1)
	end
	frame.Parent = props.Parent
	return frame
end

return Icons
