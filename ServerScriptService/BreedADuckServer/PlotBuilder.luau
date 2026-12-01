local AvatarPortrait = require(game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("AvatarPortrait"))
-- Baut das sichtbare Grundstueck als Kloetzchen-Diorama: Noppen-Boden im Biom-Look,
-- Teich-Grube, Noppen-Zaun, Tor mit Besitzer-Schild (Avatar + Name), Verkaufsstand und
-- Hof-Menue draussen vor dem Tor, Nest, Natur und Partikel.
-- Jedes Grundstueck fuellt sein Reservat (+-64 Studs) komplett selbst.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Config = require(Root.Shared.Config)
local BiomeData = require(Root.Shared.BiomeData)
local Theme = require(Root.Shared.Theme)
local PartKit = require(Root.Build.PartKit)
local DecorBuilder = require(Root.Build.DecorBuilder)
local EggBuilder = require(Root.Build.EggBuilder)
local EggData = require(Root.Shared.EggData)

local PlotBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad
local brick, plate, tile, glow = PartKit.brick, PartKit.plate, PartKit.tile, PartKit.glow
local W = Theme.World
local rgb = Color3.fromRGB

local RESERVE = 64
local DEPTH = 6 -- Boden reicht von lokal -6 bis 0
local WATER_LOCAL = Config.WATER_Y - Config.GROUND_Y

-- Boden-Paletten je Biom (Ton-in-Ton)
local FLOORS = {
	meadow = {rgb(108, 190, 80), rgb(100, 180, 74), rgb(116, 198, 86)},
	forest = {rgb(70, 142, 72), rgb(62, 130, 66), rgb(78, 152, 78)},
	beach = {rgb(244, 222, 162), rgb(236, 212, 150), rgb(250, 230, 176)},
	snow = {rgb(236, 244, 252), rgb(224, 236, 248), rgb(246, 250, 255)},
	volcano = {rgb(66, 58, 62), rgb(56, 50, 56), rgb(76, 66, 70)},
	galaxy = {rgb(56, 40, 104), rgb(48, 34, 92), rgb(66, 48, 118)},
}
local BANKS = {
	meadow = W.Sand[1], forest = rgb(120, 90, 62), beach = W.Sand[2], snow = rgb(200, 226, 246),
	volcano = rgb(40, 34, 38), galaxy = rgb(90, 70, 160),
}
local OUTER = {rgb(104, 182, 76), rgb(98, 174, 72), rgb(110, 188, 80)}

local AMBIENT = {
	pollen = {color = rgb(255, 244, 170), rate = 3, speed = 0.8, life = 5, size = 0.22, gravity = 0.1},
	fireflies = {color = rgb(210, 255, 130), rate = 6, speed = 1, life = 4, size = 0.32, gravity = 0},
	snow = {color = rgb(255, 255, 255), rate = 36, speed = 1, life = 7, size = 0.32, gravity = -3},
	embers = {color = rgb(255, 130, 40), rate = 14, speed = 1.2, life = 4, size = 0.3, gravity = 2.5},
	stars = {color = rgb(190, 170, 255), rate = 14, speed = 0.5, life = 5, size = 0.36, gravity = 0.3},
}

local function pick(list: {Color3}, rng: Random): Color3
	return list[rng:NextInteger(1, #list)]
end

function PlotBuilder.pondCenter(plot: Instance): Vector3
	local cf: CFrame = plot:GetAttribute("PlotCFrame")
	local world = cf * V(Config.POND_CENTER.X, 0, Config.POND_CENTER.Y)
	return V(world.X, 0, world.Z)
end

-- Rechteck im lokalen Raum als dicker Boden-Block mit Noppen oben
local function slab(parent: Instance, cf: CFrame, x0: number, x1: number, z0: number, z1: number, palette: {Color3}, rng: Random, chunk: number?)
	if x1 - x0 < 0.05 or z1 - z0 < 0.05 then
		return
	end
	local size = chunk or 30
	local nx = math.max(1, math.floor((x1 - x0) / size + 0.5))
	local nz = math.max(1, math.floor((z1 - z0) / size + 0.5))
	local sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local cx, cz = x0 + (i + 0.5) * sx, z0 + (j + 0.5) * sz
			brick(parent, V(sx, DEPTH, sz), cf * CF(cx, -DEPTH / 2, cz), pick(palette, rng), {studs = "top", collide = true, shadow = false}).Name = "Ground"
		end
	end
end

-- Flaeche [-a,a]^2 ohne ein Loch [hx0,hx1]x[hz0,hz1]
local function slabWithHole(parent: Instance, cf: CFrame, a: number, hx0: number, hx1: number, hz0: number, hz1: number, palette: {Color3}, rng: Random)
	slab(parent, cf, -a, a, -a, hz0, palette, rng)
	slab(parent, cf, -a, a, hz1, a, palette, rng)
	slab(parent, cf, -a, hx0, hz0, hz1, palette, rng)
	slab(parent, cf, hx1, a, hz0, hz1, palette, rng)
end

-- Ring zwischen innerer Kante a und Reservatsgrenze RESERVE
local function outerRing(parent: Instance, cf: CFrame, a: number, rng: Random)
	if a >= RESERVE - 0.05 then
		return
	end
	slab(parent, cf, -RESERVE, RESERVE, -RESERVE, -a, OUTER, rng, 40)
	slab(parent, cf, -RESERVE, RESERVE, a, RESERVE, OUTER, rng, 40)
	slab(parent, cf, -RESERVE, -a, -a, a, OUTER, rng, 40)
	slab(parent, cf, a, RESERVE, -a, a, OUTER, rng, 40)
end

local function signBoard(parent: Instance, size: Vector3, cf: CFrame, text: string, background: Color3, sub: string?, textColor: Color3?)
	local board = tile(parent, V(size.X, size.Y, 0.4), cf, background)
	board.Name = "SignBoard"
	local frame = Theme.darken(background, 0.25)
	brick(parent, V(size.X + 1.2, 0.6, 0.8), cf * CF(0, size.Y / 2 + 0.3, 0.1), frame, {studs = "top"})
	brick(parent, V(size.X + 1.2, 0.6, 0.8), cf * CF(0, -size.Y / 2 - 0.3, 0.1), frame, {studs = "none"})
	for side = -1, 1, 2 do
		brick(parent, V(0.6, size.Y, 0.8), cf * CF(side * (size.X / 2 + 0.3), 0, 0.1), frame, {studs = "none"})
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.15
	gui.Brightness = 1.2
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = sub and UDim2.new(1, -30, 0.6, 0) or UDim2.new(1, -30, 1, -12)
	label.Position = sub and UDim2.new(0, 15, 0.06, 0) or UDim2.new(0, 15, 0, 6)
	label.FontFace = Theme.Font.Display
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = textColor or Theme.UI.White
	label.Parent = gui
	if sub then
		local s = Instance.new("TextLabel")
		s.Name = "Sub"
		s.BackgroundTransparency = 1
		s.Size = UDim2.new(1, -30, 0.3, 0)
		s.Position = UDim2.new(0, 15, 0.64, 0)
		s.FontFace = Theme.Font.Bold
		s.TextScaled = true
		s.Text = sub
		s.TextColor3 = (textColor or Theme.UI.White):Lerp(background, 0.3)
		s.Parent = gui
	end
	return board
end

local function addPrompt(part: BasePart, action: string, text: string, objectText: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = text
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("Action", action)
	prompt:SetAttribute("OwnerOnly", true)
	prompt.Parent = part
end

-- Zaun ------------------------------------------------------------------------------
local GATE_X = 8 -- Torpfosten stehen bei x = +-8

local function buildFence(parent: Instance, cf: CFrame, half: number, color: Color3)
	local light = Theme.lighten(color, 0.18)
	local function rail(x1: number, z1: number, x2: number, z2: number)
		local length = math.abs(x2 - x1) + math.abs(z2 - z1)
		if length < 0.5 then
			return
		end
		local horizontal = z1 == z2
		for _, y in ipairs({1.3, 2.5}) do
			local size = horizontal and V(length, 0.6, 0.6) or V(0.6, 0.6, length)
			local part = brick(parent, size, cf * CF((x1 + x2) / 2, y, (z1 + z2) / 2), color, {studs = "none", collide = true})
			part.CastShadow = true
		end
	end
	rail(-half, -half, half, -half)
	rail(-half, -half, -half, half)
	rail(half, -half, half, half)
	-- Vorne enden die Latten mitten in den Torpfosten
	rail(-half, half, -GATE_X, half)
	rail(GATE_X, half, half, half)
	local count = math.max(2, math.floor(2 * half / 6))
	local done = {}
	for i = 0, count do
		local offset = -half + i * (2 * half / count)
		for _, spot in ipairs({{offset, -half}, {-half, offset}, {half, offset}, {offset, half}}) do
			-- Eckpfosten kommen in zwei Reihen vor: nur einmal bauen
			local key = math.floor(spot[1] * 10 + 0.5) .. ":" .. math.floor(spot[2] * 10 + 0.5)
			local isGate = spot[2] == half and math.abs(spot[1]) < GATE_X + 2
			if not isGate and not done[key] then
				done[key] = true
				brick(parent, V(1, 3.4, 1), cf * CF(spot[1], 1.7, spot[2]), color, {studs = "top", collide = true})
				plate(parent, V(1.2, 0.4, 1.2), cf * CF(spot[1], 3.6, spot[2]), light)
			end
		end
	end
end

-- "Thukunas Hof", aber "Max' Hof"
local function hofTitle(name: string): string
	local last = string.lower(string.sub(name, -1))
	if last == "s" or last == "x" or last == "z" or string.sub(name, -2) == "ß" then
		return name .. "' Hof"
	end
	return name .. "s Hof"
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
end

-- Torschild: Avatar-Kopf des Besitzers, Name und Hof-Sterne. Eine dicke Tafel mit
-- je einer Beschriftung vorne (zum Hof) und hinten (zum Weg).
local function ownerSign(parent: Instance, cf: CFrame, title: string, stars: string, ownerId: number?, background: Color3)
	local size = V(15, 4.4, 0.6)
	local board = tile(parent, size, cf, background)
	board.Name = "OwnerSign"
	local frame = Theme.darken(background, 0.25)
	brick(parent, V(size.X + 1.2, 0.6, 1), cf * CF(0, size.Y / 2 + 0.3, 0), frame, {studs = "top"})
	brick(parent, V(size.X + 1.2, 0.6, 1), cf * CF(0, -size.Y / 2 - 0.3, 0), frame, {studs = "none"})
	for side = -1, 1, 2 do
		brick(parent, V(0.6, size.Y, 1), cf * CF(side * (size.X / 2 + 0.3), 0, 0), frame, {studs = "none"})
	end
	local deep = Theme.darken(background, 0.5)
	local image = AvatarPortrait.image(ownerId)
	for _, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back}) do
		-- 40 Pixel je Stud: 600 x 176
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Sign" .. face.Name
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.15
		gui.Brightness = 1.2
		gui.Parent = board

		local ring = Instance.new("Frame")
		ring.Name = "Avatar"
		ring.AnchorPoint = Vector2.new(0, 0.5)
		ring.Position = UDim2.new(0, 16, 0.5, 0)
		ring.Size = UDim2.fromOffset(150, 150)
		ring.BackgroundColor3 = Theme.UI.White
		ring.Parent = gui
		corner(ring, UDim.new(0.5, 0))
		stroke(ring, deep, 4)
		local photo = Instance.new("ImageLabel")
		photo.Name = "Headshot"
		photo.AnchorPoint = Vector2.new(0.5, 0.5)
		photo.Position = UDim2.fromScale(0.5, 0.5)
		photo.Size = UDim2.new(1, -14, 1, -14)
		photo.BackgroundColor3 = background:Lerp(Theme.UI.White, 0.6)
		photo.Image = image
		photo.ScaleType = Enum.ScaleType.Fit
		photo.Parent = ring
		AvatarPortrait.style(photo, 3)

		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(186, 16)
		label.Size = UDim2.fromOffset(396, 92)
		label.FontFace = Theme.Font.Display
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = title
		label.TextColor3 = Theme.UI.White
		label.Parent = gui
		stroke(label, deep, 3)
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromOffset(188, 112)
		sub.Size = UDim2.fromOffset(394, 48)
		sub.FontFace = Theme.Font.Bold
		sub.TextScaled = true
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.Text = stars
		sub.TextColor3 = Theme.UI.Primary
		sub.Parent = gui
		stroke(sub, deep, 2)
	end
	return board
end

local function buildGate(parent: Instance, cf: CFrame, half: number, color: Color3, ownerName: string?, ownerId: number?, level: number)
	local front = cf * CF(0, 0, half)
	for side = -1, 1, 2 do
		for i = 0, 3 do
			brick(parent, V(2, 2.5, 2), front * CF(side * GATE_X, 1.25 + i * 2.5, 0), i % 2 == 0 and color or Theme.lighten(color, 0.2), {collide = true})
		end
		plate(parent, V(2.6, 0.6, 2.6), front * CF(side * GATE_X, 10.3, 0), Theme.UI.Primary)
	end
	brick(parent, V(18, 1, 1.6), front * CF(0, 10.5, 0), Theme.darken(color, 0.15))
	local stars = string.rep("★", level) .. string.rep("☆", #Config.PlotLevels - level)
	-- Das Schild sitzt auf dem Torbalken und ist von aussen und innen lesbar
	ownerSign(parent, front * CF(0, 13.75, 0), hofTitle(ownerName or "Spieler"), stars, ownerId, rgb(70, 150, 90))
	-- Weg vom Tor zur Reservatsgrenze
	if half < RESERVE then
		local length = RESERVE - half
		plate(parent, V(10, 0.4, length + 2), cf * CF(0, 0.2, half + length / 2 - 1), W.Path[1], {collide = true, shadow = false})
	end
	plate(parent, V(12, 0.4, 8), cf * CF(0, 0.2, half - 5), W.Path[2], {collide = true, shadow = false})
end

-- Verkaufsstand und Hof-Menue stehen draussen vor dem Zaun, rechts und links vom Weg.
-- "out" liegt im Tor und schaut nach aussen (-Z zeigt zum Boulevard), die Schilder lesen
-- sich also vom Weg aus. Auch auf Stufe 6 bleibt alles innerhalb des Reservats.
local function buildProps(parent: Instance, cf: CFrame, half: number)
	local out = cf * CF(0, 0, half) * CFrame.Angles(0, math.pi, 0)

	-- Verkaufsstand (vom Weg aus rechts vom Tor)
	local sell = out * CF(-14, 0, -2.6)
	local stand = Instance.new("Model")
	stand.Name = "SellStand"
	local crate = brick(stand, V(6, 3, 3), sell * CF(0, 1.5, 0), W.Wood[1], {collide = true})
	crate.Name = "Crate"
	plate(stand, V(6.4, 0.4, 3.4), sell * CF(0, 3.2, 0), W.Wood[3])
	for i, id in ipairs({"white", "brown", "speckled"}) do
		local egg = EggBuilder.build(EggData.laid(id), {scale = 0.5, icon = true})
		egg.model:PivotTo(sell * CF(-3 + i * 1.5, 3.4, -0.3))
		egg.model.Parent = stand
	end
	for side = -1, 1, 2 do
		brick(stand, V(0.6, 3.6, 0.6), sell * CF(side * 3, 5.2, 1.2), W.Wood[4])
	end
	signBoard(stand, V(6, 1.8, 0), sell * CF(0, 8, 1.2), "VERKAUFEN", Theme.UI.Primary, nil, Theme.UI.Ink)
	addPrompt(crate, "sell", "Alle Eier verkaufen", "Verkaufsstand")
	stand.Parent = parent

	-- Hof-Menue (vom Weg aus links): Tafel auf zwei Pfosten, davor ein Pult mit Buch
	local spot = out * CF(14.5, 0, -2.4)
	local menu = Instance.new("Model")
	menu.Name = "MenuBoard"
	for side = -1, 1, 2 do
		brick(menu, V(0.8, 7, 0.8), spot * CF(side * 4.5, 3.5, 0.6), W.Wood[3], {collide = true})
		plate(menu, V(1.2, 0.4, 1.2), spot * CF(side * 4.5, 7.2, 0.6), Theme.UI.Accent)
	end
	signBoard(menu, V(7, 2.6, 0), spot * CF(0, 5.2, 0.6), "HOF-MENÜ", Theme.UI.Accent, "Upgrades · Biome · Deko")
	local post = brick(menu, V(1.6, 2.4, 1.2), spot * CF(0, 1.2, -1.2), W.Wood[2], {collide = true})
	post.Name = "MenuPost"
	tile(menu, V(2, 0.25, 1.5), spot * CF(0, 2.5, -1.25) * CFrame.Angles(rad(-14), 0, 0), Theme.UI.Accent)
	addPrompt(post, "open:Plot", "Hof verwalten", "Dein Hof")
	menu.Parent = parent
end

-- Teich ---------------------------------------------------------------------------------
local function buildPond(parent: Instance, cf: CFrame, biome: any, radius: number, rng: Random)
	local px, pz = Config.POND_CENTER.X, Config.POND_CENTER.Y
	local a = radius + 1
	local center = cf * CF(px, 0, pz)
	local bank = BANKS[biome.id] or W.Sand[1]
	-- Grubenboden und Wandverkleidung
	brick(parent, V(a * 2 + 0.4, DEPTH - 3, a * 2 + 0.4), center * CF(0, -3 - (DEPTH - 3) / 2, 0), Theme.darken(bank, 0.1), {studs = "top", shadow = false, collide = true})
	for side = -1, 1, 2 do
		tile(parent, V(a * 2, 3, 0.4), center * CF(0, -1.5, side * (a - 0.2)), W.Stone[3], {collide = true})
		tile(parent, V(0.4, 3, a * 2), center * CF(side * (a - 0.2), -1.5, 0), W.Stone[3], {collide = true})
	end
	-- Ecken fuellen: Achteck-Form
	local floorPalette = FLOORS[biome.id] or FLOORS.meadow
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			local s = a * 0.8
			brick(parent, V(s, DEPTH, s), center * CF(sx * a, -DEPTH / 2, sz * a) * CFrame.Angles(0, rad(45), 0), floorPalette[1], {studs = "top", collide = true, shadow = false})
		end
	end
	-- Fluessigkeit
	local liquidTop = WATER_LOCAL
	if biome.liquid == "water" then
		local water = tile(parent, V(a * 2 + 0.2, 0.4, a * 2 + 0.2), center * CF(0, liquidTop - 0.2, 0), W.Water)
		water.Name = "Water"
		water.Transparency = 0.22
		water.Reflectance = 0.12
		water.Material = Enum.Material.SmoothPlastic
	else
		local liquid = BiomeData.Liquids[biome.liquid]
		local disc = tile(parent, V(a * 2 + 0.2, 0.4, a * 2 + 0.2), center * CF(0, liquidTop - 0.2 + (biome.liquid == "ice" and 0.05 or 0), 0), liquid.color, {material = liquid.material})
		disc.Name = "Liquid"
		disc.Transparency = liquid.transparency
		if biome.liquid == "ice" then
			disc.CanCollide = true
			disc.CanQuery = true
		end
	end
	-- Uferkante: flache Platten rund um den Teich
	for i = 0, 15 do
		local ang = i / 16 * math.pi * 2
		local r = radius + 0.9
		plate(parent, V(4.6, 0.3, 1.4), center * CFrame.Angles(0, ang, 0) * CF(0, 0.15, r), i % 2 == 0 and bank or Theme.lighten(bank, 0.12), {shadow = false})
	end
	-- Seerosen nur auf Wasser
	if biome.liquid == "water" then
		for i = 1, math.floor(radius / 2.5) do
			local ang, d = rng:NextNumber(0, 6.28), rng:NextNumber(0.35, 0.75) * radius
			local pad = plate(parent, V(2, 0.2, 2), center * CF(math.cos(ang) * d, liquidTop + 0.1, math.sin(ang) * d) * CFrame.Angles(0, ang, 0), rgb(76, 170, 90), {shadow = false})
			if i % 2 == 0 then
				tile(parent, V(0.7, 0.5, 0.7), pad.CFrame * CF(0.2, 0.35, 0) * CFrame.Angles(0, rad(45), 0), rgb(255, 170, 200))
			end
		end
	end
	-- Steine am Ufer
	for i = 1, math.floor(radius * 0.7) do
		local ang = i / math.floor(radius * 0.7) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local stone = DecorBuilder.scenery("rock", rng)
		stone:PivotTo(center * CF(math.cos(ang) * (radius + 2.6), 0, math.sin(ang) * (radius + 2.6)))
		stone.Parent = parent
	end
end

-- Biom-Akzente auf dem Boden (Lava-Risse, Sternpunkte, Schneehaufen ...)
local function floorAccents(parent: Instance, cf: CFrame, biome: any, half: number, rng: Random, free: (number, number, number) -> boolean)
	local count = math.floor(half / 3)
	for _ = 1, count do
		local x, z = rng:NextNumber(-half + 3, half - 3), rng:NextNumber(-half + 3, half - 3)
		if free(x, z, 1) then
			if biome.id == "volcano" then
				glow(parent, V(rng:NextNumber(2, 5), 0.1, 0.5), cf * CF(x, 0.05, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), rgb(255, 110, 30))
			elseif biome.id == "galaxy" then
				glow(parent, V(0.4, 0.1, 0.4), cf * CF(x, 0.05, z) * CFrame.Angles(0, rad(45), 0), rgb(255, 240, 200))
			elseif biome.id == "snow" then
				plate(parent, V(rng:NextInteger(2, 4), 0.4, rng:NextInteger(2, 4)), cf * CF(x, 0.2, z), rgb(255, 255, 255), {shadow = false})
			elseif biome.id == "beach" then
				tile(parent, V(0.6, 0.2, 0.6), cf * CF(x, 0.1, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), rgb(255, 200, 180))
			else
				plate(parent, V(rng:NextInteger(2, 3), 0.2, rng:NextInteger(2, 4)), cf * CF(x, 0.1, z), pick((FLOORS[biome.id] or FLOORS.meadow), rng), {shadow = false})
			end
		end
	end
end

local function buildNature(parent: Instance, cf: CFrame, biome: any, half: number, pondRadius: number, level: number, seed: number)
	local rng = Random.new(seed * 97 + biome.order * 13)
	local pond = Config.POND_CENTER
	local nest = Config.NEST_POS

	local function free(x: number, z: number, margin: number): boolean
		if (Vector2.new(x, z) - pond).Magnitude < pondRadius + margin + 3 then
			return false
		end
		if (Vector2.new(x, z) - nest).Magnitude < 6 + margin then
			return false
		end
		if z > half - 14 and math.abs(x) < 18 then
			return false
		end
		return true
	end

	for _ = 1, level * 2 + 1 do
		for _ = 1, 12 do
			local side = rng:NextInteger(1, 4)
			local along = rng:NextNumber(-half + 4, half - 4)
			local inset = half - rng:NextNumber(3.5, 8)
			local x, z = along, inset
			if side == 2 then
				z = -inset
			elseif side == 3 then
				x, z = inset, along
			elseif side == 4 then
				x, z = -inset, along
			end
			if free(x, z, 3) then
				local tree = DecorBuilder.scenery(biome.tree, rng)
				tree:PivotTo(cf * CF(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
				tree.Parent = parent
				break
			end
		end
	end

	for _ = 1, 4 + level * 5 do
		local x, z = rng:NextNumber(-half + 2.5, half - 2.5), rng:NextNumber(-half + 2.5, half - 2.5)
		if free(x, z, 1) then
			local plant = DecorBuilder.scenery(biome.plant, rng)
			plant:PivotTo(cf * CF(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
			plant.Parent = parent
		end
	end
	floorAccents(parent, cf, biome, half, rng, free)
end

-- Aussenring: Baeume, Blumen und verstreute Platten zwischen Zaun und Reservatsgrenze
local function decorateRing(parent: Instance, cf: CFrame, half: number, seed: number)
	local gap = RESERVE - half
	if gap < 6 then
		return
	end
	local rng = Random.new(seed * 31 + half)
	local count = math.floor(gap / 4) + 4
	for _ = 1, count do
		local side = rng:NextInteger(1, 3) -- vorne bleibt frei (Weg)
		local along = rng:NextNumber(-RESERVE + 4, RESERVE - 4)
		local depth = rng:NextNumber(half + 4, RESERVE - 3)
		local x, z = along, -depth
		if side == 2 then
			x, z = depth, along
		elseif side == 3 then
			x, z = -depth, along
		end
		local roll = rng:NextNumber()
		local item = DecorBuilder.scenery(roll < 0.5 and "round" or roll < 0.75 and "pine" or roll < 0.9 and "tulip" or "rock", rng)
		item:PivotTo(cf * CF(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		item.Parent = parent
	end
	DecorBuilder.scatter(parent, cf * CF(0, 0, -(half + gap / 2)), math.min(10, gap / 2), 5, {W.Grass[2], W.Grass[3], W.Path[1]}, rng)
end

local function buildAmbient(parent: Instance, cf: CFrame, biome: any, half: number)
	local spec = AMBIENT[biome.ambient]
	if not spec then
		return
	end
	local area = PartKit.base(V(half * 2, 1, half * 2), Color3.new(1, 1, 1))
	area.Name = "Ambient"
	area.Transparency = 1
	area.CFrame = CF(cf.Position + V(0, spec.gravity < 0 and 24 or 5, 0))
	area.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Ambient"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(spec.color)
	emitter.LightEmission = 0.5
	emitter.Rate = spec.rate * (half / 24)
	emitter.Speed = NumberRange.new(spec.speed * 0.4, spec.speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(spec.life * 0.6, spec.life)
	emitter.Acceleration = V(0, spec.gravity, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.15, spec.size),
		NumberSequenceKeypoint.new(0.85, spec.size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = area
end

-- Legt die leere Grundstueck-Struktur an.
function PlotBuilder.createPlot(index: number, parent: Instance): Instance
	local center = Config.PLOT_CENTERS[index]
	-- Drehung aus der Konfiguration (Ring-Anordnung); ohne Eintrag gilt die alte Regel Nord/Sued
	local yaws = (Config :: any).PLOT_YAW
	local rotation = (yaws and yaws[index]) or (center.Z > 0 and math.pi or 0)
	local plot = Instance.new("Folder")
	plot.Name = "Plot" .. index
	plot:SetAttribute("Index", index)
	plot:SetAttribute("OwnerId", 0)
	plot:SetAttribute("PlotCFrame", CF(center.X, Config.GROUND_Y, center.Z) * CFrame.Angles(0, rotation, 0))
	for _, name in ipairs({"Base", "Ducks", "Eggs", "Incubators", "Decor"}) do
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = plot
	end
	plot.Parent = parent
	PlotBuilder.buildEmpty(plot)
	return plot
end

-- Freies Grundstueck: Wiese, ein paar Baeume und ein Schild.
function PlotBuilder.buildEmpty(plot: Instance)
	local base = plot:FindFirstChild("Base")
	base:ClearAllChildren()
	local cf: CFrame = plot:GetAttribute("PlotCFrame")
	local rng = Random.new(plot:GetAttribute("Index") * 7)
	slab(base, cf, -RESERVE, RESERVE, -RESERVE, RESERVE, OUTER, rng, 42)
	local front = cf * CF(0, 0, 30)
	for side = -1, 1, 2 do
		brick(base, V(1, 5, 1), front * CF(side * 5, 2.5, 0), W.Wood[3], {collide = true})
	end
	signBoard(base, V(11, 3, 0), front * CF(0, 5.8, -0.6) * CFrame.Angles(0, math.pi, 0), "FREIES GRUNDSTÜCK", rgb(110, 176, 96), "Wartet auf neue Züchter")
	plate(base, V(10, 0.4, 34), cf * CF(0, 0.2, 47), W.Path[1], {collide = true, shadow = false})
	for _ = 1, 10 do
		local x, z = rng:NextNumber(-56, 56), rng:NextNumber(-56, 20)
		local tree = DecorBuilder.scenery(rng:NextNumber() < 0.6 and "round" or "pine", rng)
		tree:PivotTo(cf * CF(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		tree.Parent = base
	end
	DecorBuilder.scatter(base, cf, 30, 10, {W.Grass[2], W.Grass[3], W.Path[1]}, rng)
	PartKit.separate(base)
end

-- Baut das Grundstueck passend zu Stufe, Biom, Zaunfarbe und Besitzer neu.
function PlotBuilder.build(plot: Instance, state: any)
	local base = plot:FindFirstChild("Base")
	base:ClearAllChildren()
	local cf: CFrame = plot:GetAttribute("PlotCFrame")
	local levelInfo = Config.PlotLevels[state.level]
	local biome = BiomeData.get(state.biome)
	local fenceColor = Config.FenceColors[state.fence].color
	local half = levelInfo.half
	local index = plot:GetAttribute("Index")
	local rng = Random.new(index * 1000 + state.level * 17 + biome.order)

	-- Boden: Aussenring (Wiese), Hofflaeche im Biom-Look mit Teich-Grube
	outerRing(base, cf, half, rng)
	local a = levelInfo.pond + 1
	local px, pz = Config.POND_CENTER.X, Config.POND_CENTER.Y
	slabWithHole(base, cf, half, px - a, px + a, pz - a, pz + a, FLOORS[biome.id] or FLOORS.meadow, rng)
	buildPond(base, cf, biome, levelInfo.pond, rng)
	task.wait()

	buildFence(base, cf, half, fenceColor)
	buildGate(base, cf, half, fenceColor, state.ownerName, state.ownerId, state.level)
	buildProps(base, cf, half)
	buildNature(base, cf, biome, half, levelInfo.pond, state.level, index)
	decorateRing(base, cf, half, index)
	buildAmbient(base, cf, biome, half)

	local nest = DecorBuilder.nest(1.1)
	nest:PivotTo(cf * CF(Config.NEST_POS.X, 0, Config.NEST_POS.Y))
	nest.Parent = base

	-- Flackernde Ueberlappungen glaetten (Baeume, Teichufer, Zaun, Schilder ...)
	PartKit.separate(base)

	plot:SetAttribute("Level", state.level)
	plot:SetAttribute("Half", half)
	plot:SetAttribute("PondRadius", levelInfo.pond)
	plot:SetAttribute("Biome", biome.id)
	plot:SetAttribute("Liquid", biome.liquid)
end

return PlotBuilder
