

-- TitleScreen.lua


--!nonstrict
-- Titelbildschirm von Breed a Duck! (beim Betreten des Spiels, vor Intro bzw. Ankunft).
-- Hintergrund ist eine eigene 3D-Farm hoch ueber der Karte: Teich mit schwimmenden Enten und
-- Kueken, Wellenringe, ziehende Wolken, Windmuehle, Scheune, Baeume und Schmetterlinge.
-- Davor: Logo mit watschelnder Ente, leuchtender Spielen-Knopf, Einstellungen, Gruppe,
-- Neuigkeiten, Credits und Verlassen. Passt sich an PC, Tablet und Handy an.
-- TitleScreen.run() wartet, bis "Spielen" gedrueckt wurde, und endet unter einem schwarzen
-- Deckel. TitleScreen.reveal() blendet den Deckel aus, sobald das Spiel bereit ist.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local GroupService = game:GetService("GroupService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local Build = Root:WaitForChild("Build")
local Theme = require(Shared.Theme)
local EventData = require(Shared.EventData)
local TitleData = require(Shared:WaitForChild("TitleScreenData"))
local DuckBuilder = require(Build.DuckBuilder)
local DecorBuilder = require(Build.DecorBuilder)
local PartKit = require(Build.PartKit)


local Localization = require(Shared:WaitForChild("DisplayText"))
local News = require(Root:WaitForChild("News"))

local function T(key: string, ...): string
	return Localization.t(key, ...)
end



local UI = script.Parent
local Systems = UI.Parent:WaitForChild("Systems")
local Kit = require(UI.Kit)
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local LightMood = require(Systems.LightMood)
local GraphicsQuality = require(Systems:WaitForChild("GraphicsQuality"))

local TitleScreen = {}


local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local C = Theme.UI
local rgb = Color3.fromRGB
local V = Vector3.new
local CF = CFrame.new
local TAU = math.pi * 2
local sin, cos, abs = math.sin, math.cos, math.abs

local MUSIC_ID = "rbxassetid://1839578771" -- APM: Charming View Ukulele (wie im Spiel)
local ORIGIN = CF(0, 420, -900) -- die Titel-Farm liegt weit ausserhalb der Karte
local WATER_Y = 0.3
local POND_R = 28
local DESIGN_W = 920 -- Breite der Mittelspalte (Design-Pixel)
local NEWS_W, NEWS_H = 380, 470

local state: any = nil
local opened = false

local function tween(inst: Instance, time: number, props: any, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function settings(): any
	local data = Store.data
	return data and data.settings or {}
end

-- 3D-Farm =======================================================================================
local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = ORIGIN * cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- flache Scheibe (Zylinder liegend), Oberkante auf top
local function disc(parent: Instance, diameter: number, top: number, height: number, color: Color3, material: Enum.Material?, x: number?, z: number?): Part
	return part(parent, V(height, diameter, diameter), CF(x or 0, top - height / 2, z or 0) * CFrame.Angles(0, 0, math.pi / 2), color, material, Enum.PartType.Cylinder)
end

local function place(model: Model, parent: Instance, cf: CFrame, scale: number?)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	model:PivotTo(ORIGIN * cf)
	model.Parent = parent
	return model
end

local function buildBarn(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Barn"
	local red, dark, white = rgb(206, 64, 52), rgb(150, 40, 36), rgb(250, 246, 236)
	local w, h, d = 16, 10, 13
	PartKit.brick(m, V(w, h, d), CF(0, h / 2, 0), red, {studs = "none"})
	-- Dach aus zwei schraegen Platten
	local slope = math.rad(34)
	local half = w / 2 + 1.2
	local len = half / math.cos(slope)
	for side = -1, 1, 2 do
		local roof = PartKit.brick(m, V(len, 0.9, d + 1.6), CF(side * half / 2, h + half * math.tan(slope) / 2, 0) * CFrame.Angles(0, 0, -side * slope), rgb(96, 70, 60), {studs = "top"})
		roof.CastShadow = true
	end
	-- Giebel als Stufen
	for i = 1, 4 do
		local k = i / 5
		PartKit.brick(m, V(w * (1 - k), 1.4, d - 0.2), CF(0, h + i * 1.4 - 0.7, 0), red, {studs = "none"})
	end
	-- Tor mit weissem X
	local front = -d / 2 - 0.15
	PartKit.brick(m, V(6, 7, 0.3), CF(0, 3.5, front), dark, {studs = "none"})
	for _, a in ipairs({1, -1}) do
		PartKit.brick(m, V(0.5, 8.6, 0.2), CF(0, 3.5, front - 0.2) * CFrame.Angles(0, 0, a * 0.7), white, {studs = "none"})
	end
	PartKit.brick(m, V(6.6, 0.5, 0.3), CF(0, 7.2, front - 0.1), white, {studs = "none"})
	PartKit.brick(m, V(0.5, 7.2, 0.3), CF(-3.2, 3.6, front - 0.1), white, {studs = "none"})
	PartKit.brick(m, V(0.5, 7.2, 0.3), CF(3.2, 3.6, front - 0.1), white, {studs = "none"})
	-- Heuboden-Fenster
	PartKit.brick(m, V(3, 2.6, 0.3), CF(0, h + 1.6, front + 0.05), dark, {studs = "none"})
	PartKit.brick(m, V(3.6, 0.4, 0.3), CF(0, h + 3, front - 0.05), white, {studs = "none"})
	-- Ecken weiss
	for _, x in ipairs({-w / 2, w / 2}) do
		PartKit.brick(m, V(0.6, h, 0.6), CF(x, h / 2, front + 0.2), white, {studs = "none"})
	end
	m.WorldPivot = CFrame.identity
	return place(m, parent, cf)
end

local function buildFence(parent: Instance, from: Vector3, to: Vector3)
	local m = Instance.new("Model")
	m.Name = "Fence"
	local wood, light = rgb(170, 116, 70), rgb(200, 146, 92)
	local dir = to - from
	local count = math.max(1, math.floor(dir.Magnitude / 4))
	for i = 0, count do
		local p = from + dir * (i / count)
		PartKit.brick(m, V(0.7, 2.8, 0.7), CF(p + V(0, 1.4, 0)), wood, {studs = "top"})
	end
	local mid = (from + to) / 2
	local look = CFrame.lookAt(mid, to)
	for _, y in ipairs({1.2, 2.2}) do
		PartKit.brick(m, V(0.35, 0.4, dir.Magnitude), look + V(0, y, 0), light, {studs = "none"})
	end
	m.WorldPivot = CFrame.identity
	return place(m, parent, CFrame.identity)
end

local function buildCloud(parent: Instance, rng: Random): Model
	local m = Instance.new("Model")
	m.Name = "Cloud"
	local white = rgb(255, 255, 255)
	local puffs = rng:NextInteger(4, 7)
	local length = rng:NextNumber(14, 26)
	for i = 1, puffs do
		local u = (i - 1) / (puffs - 1) - 0.5
		local size = rng:NextNumber(6, 10) * (1 - abs(u) * 0.7)
		local b = PartKit.ellipsoid(V(size * 1.3, size, size), white, "SmoothPlastic")
		b.CFrame = CF(u * length, rng:NextNumber(-0.5, 1.5) + (0.5 - abs(u)) * 2, rng:NextNumber(-2, 2))
		b.CastShadow = false
		b.Anchored = true
		b.Parent = m
	end
	PartKit.block(m, V(length * 0.9, 2, 7), CF(0, -1.8, 0), rgb(240, 246, 255), "SmoothPlastic").CastShadow = false
	m.WorldPivot = CFrame.identity
	m.Parent = parent
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end

local POND_DUCKS = {
	-- {Ente, Bahnradius x, Bahnradius z, Tempo, Phase, Groesse}
	{"mallard", 22, 15, 0.075, 0.2, 1},
	{"peach", 22, 15, 0.075, 3.4, 1},
	{"sky", 15, 10, -0.1, 1.2, 1},
	{"clover", 15, 10, -0.1, 4.3, 1},
	{"lavender", 8, 6, 0.13, 2.4, 0.9},
}

local function buildFarm(st: any)
	local folder = Instance.new("Folder")
	folder.Name = "BreedADuckTitle"
	st.folder = folder
	local rng = Random.new(2026)
	-- Wiese, Huegel am Horizont
	disc(folder, 560, 0, 4, rgb(122, 204, 92), Enum.Material.Grass)
	for i = 1, 26 do
		local a = math.rad(15 + (i - 1) / 25 * 150)
		local r = rng:NextNumber(230, 270)
		local size = V(rng:NextNumber(70, 120), rng:NextNumber(26, 60), rng:NextNumber(50, 80))
		local hill = PartKit.ellipsoid(size, (if i % 3 == 0 then rgb(98, 178, 82) elseif i % 3 == 1 then rgb(112, 192, 88) else rgb(132, 204, 98)), "Grass")
		hill.Anchored = true
		hill.CanCollide = false
		hill.CastShadow = false
		hill.CFrame = ORIGIN * CF(cos(a) * r, size.Y * 0.1, sin(a) * r) * CFrame.Angles(0, -a, 0)
		hill.Parent = folder
	end
	-- Teich: Sandufer, Steine, Wasser mit Tiefe
	disc(folder, POND_R * 2 + 9, 0.08, 0.5, rgb(240, 222, 168), Enum.Material.Sand)
	disc(folder, POND_R * 2, -0.2, 0.6, rgb(40, 120, 168))
	local water = disc(folder, POND_R * 2, WATER_Y, 0.5, rgb(92, 200, 238))
	water.Transparency = 0.22
	water.Reflectance = 0.08
	water.CastShadow = false
	st.water = water
	for i = 1, 44 do
		local a = i / 44 * TAU + rng:NextNumber(-0.04, 0.04)
		local r = POND_R + 3.2 + rng:NextNumber(-0.6, 0.8)
		local s = rng:NextNumber(1, 2.1)
		PartKit.brick(folder, V(s * 1.3, s * 0.6, s), ORIGIN * CF(cos(a) * r, 0.2, sin(a) * r) * CFrame.Angles(0, -a + rng:NextNumber(-0.3, 0.3), 0), rgb(176, 178, 186):Lerp(rgb(214, 214, 220), rng:NextNumber()), {studs = "top"}).Anchored = true
	end
	-- Seerosen und Schilf
	st.pads = {}
	for i = 1, 9 do
		local a = rng:NextNumber(0, TAU)
		local r = rng:NextNumber(10, POND_R - 3)
		local pad = disc(folder, rng:NextNumber(2.2, 3.4), WATER_Y + 0.12, 0.12, rgb(70, 170, 80), nil, cos(a) * r, sin(a) * r)
		local flower: Part? = nil
		if i % 3 == 0 then
			flower = part(folder, V(0.7, 0.7, 0.7), CF(cos(a) * r, WATER_Y + 0.5, sin(a) * r) * CFrame.Angles(0, a, math.rad(45)), rgb(255, 160, 200))
		end
		table.insert(st.pads, {pad = pad, flower = flower, base = pad.CFrame, fbase = flower and flower.CFrame, phase = rng:NextNumber(0, TAU)})
	end
	for i = 1, 14 do
		local a = math.rad(200 + rng:NextNumber(-40, 40) + (i % 2) * 140)
		local r = POND_R + rng:NextNumber(-1, 1.5)
		for j = 1, 3 do
			local h = rng:NextNumber(2.5, 4.5)
			local p = part(folder, V(0.3, h, 0.3), CF(cos(a) * r + j * 0.5 - 1, h / 2, sin(a) * r + rng:NextNumber(-0.5, 0.5)) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)), rgb(88, 160, 70))
			if j == 2 then
				part(folder, V(0.55, 1.1, 0.55), CF(p.CFrame.Position - ORIGIN.Position + V(0, h / 2, 0)), rgb(130, 86, 50))
			end
		end
	end
	-- Wasserglitzern
	st.glints = {}
	for i = 1, 16 do
		local g = part(folder, V(0.9, 0.06, 0.25), CF(0, 0, 0), rgb(255, 255, 255), Enum.Material.Neon)
		g.CastShadow = false
		g.Transparency = 1
		table.insert(st.glints, {part = g, t = rng:NextNumber(0, 3), life = rng:NextNumber(1.1, 2.2)})
	end
	-- Hof im Hintergrund
	buildBarn(folder, CF(30, 0, 52) * CFrame.Angles(0, math.rad(-18), 0))
	local mill = DecorBuilder.item("windmill")
	if mill then
		place(mill, folder, CF(-34, 0, 50) * CFrame.Angles(0, math.rad(20), 0), 2.2)
		st.mill = mill
		st.millBlades = mill:FindFirstChild("Blades") or mill:FindFirstChild("Rotor")
	end
	for _, spot in ipairs({{17, 40}, {20, 37}, {45, 40}}) do
		local hay = DecorBuilder.item("haybale")
		if hay then
			place(hay, folder, CF(spot[1], 0, spot[2]) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), 1.6)
		end
	end
	buildFence(folder, V(-52, 0, 34), V(-12, 0, 34))
	buildFence(folder, V(12, 0, 34), V(54, 0, 30))
	-- Baeume und Blumen
	local trees = {{-62, 30, "round", 2.4}, {-48, 62, "round", 2.8}, {58, 26, "round", 2.2}, {66, 58, "round", 2.6}, {-80, 78, "pine", 3}, {86, 84, "pine", 3.2},
		{-26, 82, "pine", 2.6}, {8, 96, "round", 3}, {44, 90, "pine", 2.8}, {-96, 40, "round", 2.6}, {100, 34, "round", 2.4}}
	for _, t in ipairs(trees) do
		local tree = DecorBuilder.scenery(t[3], rng)
		place(tree, folder, CF(t[1], 0, t[2]) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), t[4])
	end
	for i = 1, 22 do
		local a = rng:NextNumber(0, TAU)
		local r = rng:NextNumber(POND_R + 7, POND_R + 22)
		local x, z = cos(a) * r, sin(a) * r
		if z > -30 then
			local flower = DecorBuilder.scenery(if i % 4 == 0 then "mushroom" else "tulip", rng)
			place(flower, folder, CF(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), 1.3)
		end
	end
	-- Enten im Teich
	st.ducks = {}
	for _, spec in ipairs(POND_DUCKS) do
		local rig = DuckBuilder.build(spec[1])
		if spec[6] ~= 1 then
			DuckBuilder.setScale(rig, spec[6])
		end
		rig.model.Parent = folder
		table.insert(st.ducks, {rig = rig, rx = spec[2], rz = spec[3], speed = spec[4], phase = spec[5], pose = DuckBuilder.newPose(), t = rng:NextNumber(0, 10), ripple = 0, quack = 0, hop = 0})
	end
	-- Mama-Ente mit drei Kueken in einer Reihe
	local mama = DuckBuilder.build("pekin")
	mama.model.Parent = folder
	table.insert(st.ducks, {rig = mama, rx = 18.5, rz = 12.5, speed = 0.055, phase = 5.5, pose = DuckBuilder.newPose(), t = 0, ripple = 0, quack = 0, hop = 0, mama = true})
	for i = 1, 3 do
		local chick = DuckBuilder.build("puddle")
		DuckBuilder.setScale(chick, 0.45)
		chick.model.Parent = folder
		table.insert(st.ducks, {rig = chick, rx = 18.5, rz = 12.5, speed = 0.055, phase = 5.5 - i * 0.2, pose = DuckBuilder.newPose(), t = i, ripple = 0, quack = 0, hop = 0, chick = true})
	end
	-- Wolken
	st.clouds = {}
	for i = 1, 11 do
		local cloud = buildCloud(folder, rng)
		local scale = rng:NextNumber(0.9, 1.7)
		cloud:ScaleTo(scale)
		table.insert(st.clouds, {model = cloud, x = rng:NextNumber(-220, 220), y = rng:NextNumber(48, 95), z = rng:NextNumber(110, 260), speed = rng:NextNumber(1.6, 3.6)})
	end
	-- Schmetterlinge
	st.butterflies = {}
	for i = 1, 4 do
		local m = Instance.new("Model")
		m.Name = "Butterfly"
		local color = if i % 2 == 0 then rgb(255, 170, 60) else rgb(255, 140, 210)
		local left = part(m, V(0.9, 0.06, 0.8), CF(), color)
		local right = part(m, V(0.9, 0.06, 0.8), CF(), color)
		local body = part(m, V(0.18, 0.18, 0.7), CF(), rgb(60, 50, 50))
		m.Parent = folder
		table.insert(st.butterflies, {left = left, right = right, body = body, phase = i * 1.7, cx = (i - 2.5) * 14, cz = -18 + i * 6})
	end
	st.ripples = {}
	folder.Parent = workspace
end

-- Wellenring aus kleinen Kacheln (passt zum Kloetzchen-Stil)
local function ripple(st: any, x: number, z: number, size: number)
	local ring = {parts = {}, x = x, z = z, age = 0, size = size}
	for i = 1, 8 do
		local p = part(st.folder, V(0.8 * size, 0.05, 0.22 * size), CF(), rgb(235, 250, 255), Enum.Material.SmoothPlastic)
		p.CastShadow = false
		p.Transparency = 1
		ring.parts[i] = p
	end
	table.insert(st.ripples, ring)
end

local function updateFarm(st: any, dt: number, now: number)
	-- Enten
	local partsList, cframes = {}, {}
	for _, duck in ipairs(st.ducks) do
		duck.t += dt
		local rig = duck.rig
		local unit = rig.size * rig.scale
		local a = duck.phase + now * duck.speed * TAU
		local x, z = cos(a) * duck.rx, sin(a) * duck.rz
		local dx, dz = -sin(a) * duck.rx * duck.speed, cos(a) * duck.rz * duck.speed
		local dir = V(dx, 0, dz)
		if dir.Magnitude < 1e-4 then
			dir = V(0, 0, 1)
		end
		local hop = 0
		if duck.hop > 0 then
			duck.hop = math.max(0, duck.hop - dt)
			local k = 1 - duck.hop / 0.55
			hop = sin(k * math.pi) * 1.6 * unit
		end
		local pos = V(x, WATER_Y - 1.0 * unit + hop, z)
		local ground = ORIGIN * CFrame.lookAt(pos, pos + dir.Unit)
		local pose = duck.pose
		local t = duck.t
		pose.bob = sin(t * 2.2) * 0.05 * unit
		pose.roll = sin(t * 1.3) * 0.05
		pose.pitch = sin(t * 1.7) * 0.03
		pose.headYaw = sin(t * 0.7) * 0.35
		pose.headPitch = sin(t * 1.1) * 0.06
		pose.tail = sin(t * 5) * 0.25
		pose.wing = 0.05
		pose.beak = 0
		if duck.quack > 0 then
			duck.quack = math.max(0, duck.quack - dt)
			pose.beak = abs(sin(duck.quack * 16)) * 0.6
			pose.headPitch = 0.25
			pose.wing = -0.9 + sin(t * 30) * 0.5
		end
		DuckBuilder.solve(rig, ground, pose)
		for i, p in ipairs(rig.parts) do
			table.insert(partsList, p)
			table.insert(cframes, rig.cframes[i])
		end
		duck.ripple -= dt
		if duck.ripple <= 0 and hop == 0 and not duck.chick then
			duck.ripple = 0.9
			ripple(st, x - dir.Unit.X * 1.2 * unit, z - dir.Unit.Z * 1.2 * unit, if duck.chick then 0.6 else 1)
		end
	end
	if #partsList > 0 then
		workspace:BulkMoveTo(partsList, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- Wellenringe
	for index = #st.ripples, 1, -1 do
		local ring = st.ripples[index]
		ring.age += dt
		local k = ring.age / 1.6
		if k >= 1 then
			for _, p in ipairs(ring.parts) do
				p:Destroy()
			end
			table.remove(st.ripples, index)
		else
			local r = (0.8 + k * 3.6) * ring.size
			for i, p in ipairs(ring.parts) do
				local a = i / #ring.parts * TAU
				p.CFrame = ORIGIN * CF(ring.x + cos(a) * r, WATER_Y + 0.03, ring.z + sin(a) * r) * CFrame.Angles(0, -a, 0)
				p.Transparency = 0.25 + k * 0.75
			end
		end
	end
	-- Seerosen schaukeln
	for _, pad in ipairs(st.pads) do
		local bob = sin(now * 1.2 + pad.phase) * 0.04
		pad.pad.CFrame = pad.base + V(0, bob, 0)
		if pad.flower then
			pad.flower.CFrame = pad.fbase + V(0, bob, 0)
		end
	end
	-- Glitzern auf dem Wasser
	for _, g in ipairs(st.glints) do
		g.t += dt
		if g.t >= g.life then
			g.t = 0
			local a = math.random() * TAU
			local r = math.sqrt(math.random()) * (POND_R - 2)
			g.part.CFrame = ORIGIN * CF(cos(a) * r, WATER_Y + 0.04, sin(a) * r) * CFrame.Angles(0, math.random() * TAU, 0)
		end
		g.part.Transparency = 1 - sin(g.t / g.life * math.pi) * 0.7
	end
	-- Wolken ziehen
	for _, cloud in ipairs(st.clouds) do
		cloud.x += cloud.speed * dt
		if cloud.x > 240 then
			cloud.x = -240
		end
		cloud.model:PivotTo(ORIGIN * CF(cloud.x, cloud.y, cloud.z))
	end
	-- Windmuehle
	if st.millBlades and st.millBlades:IsA("Model") then
		local pivot = st.millPivot or st.millBlades:GetPivot()
		st.millPivot = pivot
		st.millBlades:PivotTo(pivot * CFrame.Angles(0, 0, now * 0.6))
	end
	-- Schmetterlinge
	for _, b in ipairs(st.butterflies) do
		local t = now * 0.35 + b.phase
		local pos = V(b.cx + sin(t * 1.3) * 7, 3 + sin(t * 2.1) * 1.2, b.cz + cos(t) * 5 + 34)
		local ahead = V(b.cx + sin((t + 0.05) * 1.3) * 7, pos.Y, b.cz + cos(t + 0.05) * 5 + 34)
		local base = ORIGIN * CFrame.lookAt(pos, ahead)
		local flap = sin(now * 22 + b.phase) * 0.9
		b.body.CFrame = base
		b.left.CFrame = base * CFrame.Angles(0, 0, flap) * CF(-0.45, 0, 0)
		b.right.CFrame = base * CFrame.Angles(0, 0, -flap) * CF(0.45, 0, 0)
	end
end

-- Licht: sonniger Nachmittag (die gerade gueltige Stimmung kommt danach zurueck) ----------------
local function sunnyLight()
	LightMood.hold()
	Lighting.ClockTime = 14.6
	Lighting.Brightness = 2.5
	Lighting.Ambient = rgb(118, 118, 128)
	Lighting.OutdoorAmbient = rgb(160, 160, 170)
	Lighting.ColorShift_Top = rgb(255, 240, 214)
	Lighting.ExposureCompensation = 0.05
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = 0.26
		atmosphere.Haze = 0.9
		atmosphere.Glare = 0.1
		atmosphere.Color = rgb(214, 232, 255)
		atmosphere.Decay = rgb(150, 190, 230)
	end
	local grade = Lighting:FindFirstChild("ColorCorrection") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.TintColor = rgb(255, 252, 244)
		grade.Saturation = 0.16
		grade.Contrast = 0.08
		grade.Brightness = 0.02
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = 0.4
		bloom.Threshold = 1.5
		bloom.Size = 22
	end
end

-- Oberflaeche ==================================================================================
local function newGui(): ScreenGui
	return Kit.new("ScreenGui", {
		-- Wird (wie alle GUIs) von DisplayLanguage automatisch in die gewaehlte Sprache uebersetzt
		Name = "DuckTitleScreen", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 95,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
end

local function toast(st: any, text: string)
	if st.toast then
		st.toast:Destroy()
	end
	local holder = Kit.frame({AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(620, 60), ZIndex = 80, Parent = st.gui})
	Kit.scaled(holder)
	local box = Kit.glass({Size = UDim2.fromScale(1, 1), ZIndex = 80, Parent = holder}, 18)
	Kit.title({Text = text, TextSize = 19, TextColor3 = C.White, TextWrapped = true, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 81, Parent = box})
	local pop = Kit.new("UIScale", {Scale = 0.7, Parent = box})
	tween(pop, 0.3, {Scale = 1}, Enum.EasingStyle.Back)
	st.toast = holder
	task.delay(3.2, function()
		if holder.Parent then
			tween(pop, 0.2, {Scale = 0.7})
			tween(box, 0.2, {BackgroundTransparency = 1})
			task.delay(0.22, function()
				holder:Destroy()
			end)
		end
	end)
end

-- Fenster (Einstellungen, Credits, Verlassen, News auf dem Handy)
local function modal(st: any, title: string, width: number, height: number, accent: Color3): (Frame, () -> ())
	if st.modalClose then
		st.modalClose(true)
	end
	local dim = Kit.new("Frame", {
		Name = "Modal", Active = true, BackgroundColor3 = rgb(16, 18, 32), BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), ZIndex = 60, Parent = st.gui,
	})
	-- Klick neben das Fenster schliesst es
	local closer = Kit.new("TextButton", {Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60, Parent = dim})
	local holder = Kit.frame({AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, height), ZIndex = 61, Parent = dim})
	Kit.scaled(holder)
	local card = Kit.card({Size = UDim2.fromScale(1, 1), ZIndex = 61, Parent = holder}, 26)
	card.Active = true
	local pop = Kit.new("UIScale", {Scale = 0.82, Parent = card})
	local header = Kit.new("Frame", {BackgroundColor3 = accent, Size = UDim2.new(1, 0, 0, 70), ZIndex = 62, Parent = card})
	Kit.corner(header, 26)
	Kit.new("Frame", {BackgroundColor3 = accent, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 26), ZIndex = 62, Parent = header})
	local heading = Kit.outlined({Text = title, TextSize = 30, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -110, 1, 0), ZIndex = 63, Parent = header}, 3)
	heading.TextColor3 = C.White
	heading.TextXAlignment = Enum.TextXAlignment.Left
	local body = Kit.frame({Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 1, -70), ZIndex = 62, Parent = card})
	local closed = false
	local function close(instant: boolean?)
		if closed then
			return
		end
		closed = true
		if st.modalClose == close then
			st.modalClose = nil
		end
		if instant then
			dim:Destroy()
			return
		end
		tween(pop, 0.16, {Scale = 0.86}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(dim, 0.18, {BackgroundTransparency = 1})
		for _, d in ipairs(dim:GetDescendants()) do
			if d:IsA("Frame") and d.BackgroundTransparency < 1 then
				tween(d, 0.16, {BackgroundTransparency = 1})
			end
		end
		task.delay(0.2, function()
			dim:Destroy()
		end)
	end
	local x = Kit.button({Name = "Close", Text = "X", Color = C.Danger, TextSize = 28, Size = UDim2.fromOffset(52, 52), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0, 35), ZIndex = 64, Parent = card,
		OnClick = function()
			Sfx.ui("close")
			close()
		end})
	x.Instance.ZIndex = 64
	closer.Activated:Connect(function()
		close()
	end)
	st.modalClose = close
	tween(dim, 0.2, {BackgroundTransparency = 0.45})
	tween(pop, 0.32, {Scale = 1}, Enum.EasingStyle.Back)
	Sfx.ui("open", 4)
	return body, close
end

local Panels = require(script.Parent:WaitForChild("Panels"))

local function openSettings(st: any)
	if st.settingsOpen then
		return
	end
	local Panels = require(UI:WaitForChild("Panels"))
	local okRequire, ProgressPanels = pcall(require, UI:WaitForChild("ProgressPanels"))
	if not okRequire or not Store.data then
		toast(st, "Settings nicht verfügbar")
		return
	end

	ProgressPanels.setSettingChangedHandler(function(key: string, value: any)
		if key == "music" and type(value) == "number" then
			st.musicLevel = value
			if st.music then
				tween(st.music, 0.3, {Volume = value * 0.5})
			end
		end
	end)

	if not ProgressPanels.openSettings() then
		ProgressPanels.setSettingChangedHandler(nil)
		warn("[TitleScreen] Settings öffnen fehlgeschlagen. Panels.gui =", Panels.gui)
		toast(st, "Settings konnten nicht geöffnet werden")
		return
	end

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local panelRoot = playerGui:FindFirstChild("Panel_Settings", true)
	if not panelRoot then
		warn("[TitleScreen] Panel_Settings nicht gefunden. Panels.gui =", Panels.gui and Panels.gui:GetFullName())
		for _, child in ipairs(Panels.gui and Panels.gui:GetChildren() or {}) do
			warn("   Kind von Panels.gui:", child.Name)
		end
		ProgressPanels.closeSettings()
		ProgressPanels.setSettingChangedHandler(nil)
		return
	end
	local originalParent = panelRoot.Parent
	print("[TitleScreen] Panel_Settings gefunden in:", originalParent and originalParent:GetFullName())

	st.settingsOpen = true

	local overlay = Kit.new("ScreenGui", {
		Name = "DuckTitleSettings", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 120,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	panelRoot.Parent = overlay
	
	
	local introCard = panelRoot:FindFirstChild("IntroReplay", true)
	if introCard and introCard:IsA("GuiObject") then
		introCard.Visible = false
	end
	
	

	local hiddenGuis = {}
	for _, other in ipairs(playerGui:GetChildren()) do
		if other:IsA("ScreenGui") and other.Enabled and other ~= st.gui and other ~= overlay then
			other.Enabled = false
			table.insert(hiddenGuis, other)
		end
	end

	task.spawn(function()
		while ProgressPanels.isSettingsOpen() and not st.leaving do
			task.wait(0.2)
		end
		ProgressPanels.closeSettings()
		ProgressPanels.setSettingChangedHandler(nil)
		task.wait(0.2)
		if panelRoot.Parent and originalParent and originalParent.Parent then
			panelRoot.Parent = originalParent
		end
		overlay:Destroy()
		if introCard and introCard.Parent then
			introCard.Visible = true
		end
		for _, other in ipairs(hiddenGuis) do
			if other.Parent then
				other.Enabled = true
			end
		end
		st.settingsOpen = false
	end)
end

local function openCredits(st: any)
	local body = modal(st, "Credits", 600, 560, rgb(255, 140, 190))
	local scroll = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 1, -32),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = C.InkFaint, ZIndex = 63, Parent = body,
	})
	Kit.list(scroll, false, 14, Enum.HorizontalAlignment.Center)
	Kit.pad(scroll, 14, 8, 14, 8)
	local logo = Kit.outlined({Text = "Breed a Duck!", TextSize = 44, FontFace = Theme.Font.Display, Size = UDim2.new(1, 0, 0, 56), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 0, ZIndex = 64, Parent = scroll}, 4)
	logo.TextColor3 = C.Primary
	local duck = Kit.duckView("puddle", {Size = UDim2.fromOffset(110, 110), LayoutOrder = 1, ZIndex = 64, Parent = scroll, yaw = -30})
	duck.ZIndex = 64
	for i, entry in ipairs(TitleData.Credits) do
		local block = Kit.frame({Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 + i, ZIndex = 63, Parent = scroll})
		Kit.list(block, false, 2, Enum.HorizontalAlignment.Center)
		Kit.title({Text = string.upper(entry.role), TextSize = 16, TextColor3 = rgb(222, 96, 150), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 0, ZIndex = 64, Parent = block})
		for j, name in ipairs(entry.names) do
			Kit.title({Text = name, TextSize = 22, TextWrapped = true, Size = UDim2.new(1, -20, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = j, ZIndex = 64, Parent = block})
		end
	end
end

local function openExit(st: any)
	local body, close = modal(st, T("title.exit.title"), 560, 320, C.Danger)
	Kit.title({Text = T("title.exit.message"), TextSize = 21, TextWrapped = true, TextColor3 = C.InkSoft,
		Position = UDim2.fromOffset(30, 22), Size = UDim2.new(1, -60, 0, 64), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 63, Parent = body})
	local row = Kit.frame({AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -26), Size = UDim2.new(1, -60, 0, 70), ZIndex = 63, Parent = body})
	Kit.list(row, true, 14, Enum.HorizontalAlignment.Center)
	Kit.button({Text = T("title.exit.stay"), Color = C.Success, TextSize = 24, Size = UDim2.new(0.5, -7, 1, 0), LayoutOrder = 1, ZIndex = 64, Parent = row,
		OnClick = function()
			close()
		end})
	Kit.button({Text = T("title.exit.leave"), Color = C.Danger, TextSize = 24, Size = UDim2.new(0.5, -7, 1, 0), LayoutOrder = 2, ZIndex = 64, Parent = row,
		OnClick = function()
			-- Spiele duerfen Roblox nicht selbst schliessen: Kick zeigt den Roblox-Dialog mit
			-- "Verlassen", der zum Startbildschirm von Roblox fuehrt.
			LocalPlayer:Kick(T("title.exit.goodbye"))
		end})
end

local function joinGroup(st: any)
	task.spawn(function()
		local ok, status = pcall(function()
			return GroupService:PromptJoinAsync(TitleData.GROUP_ID)
		end)
		if not ok then
			toast(st, T("title.group.search", TitleData.GROUP_NAME))
		elseif status == Enum.GroupMembershipStatus.Joined then
			Sfx.ui("claim")
			toast(st, T("title.group.welcome", TitleData.GROUP_NAME))
		elseif status == Enum.GroupMembershipStatus.AlreadyMember then
			toast(st, T("title.group.alreadyMember"))
		elseif status == Enum.GroupMembershipStatus.JoinRequestPending then
			toast(st, T("title.group.requestPending"))
		end
	end)
end

-- Neuigkeiten
local function fillNews(st: any, scroll: ScrollingFrame)
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local entries = {}
	local live = EventData.get(EventData.active())
	if live then
		table.insert(entries, {kind = "live", title = live.name, text = live.desc, date = T("title.news.now"), color = live.color})
	end
	for _, n in ipairs(News.get()) do
		table.insert(entries, n)
	end
	for i, n in ipairs(entries) do
		local kind = TitleData.Kinds[n.kind] or TitleData.Kinds.update
		local kindColor = if n.kind == "live" then (n.color or kind.color) else kind.color
		local titleKey, textKey
		if n.kind ~= "live" and n.version then
			titleKey, textKey = News.getKey(n.kind, n.version)
		else
			titleKey, textKey = "title.news.live.title", "title.news.live.text"
		end
		local card = Kit.new("Frame", {BackgroundColor3 = if n.kind == "live" then rgb(255, 244, 244) else C.White, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i, ZIndex = 33, Parent = scroll})
		Kit.corner(card, 16)
		Kit.stroke(card, if n.kind == "live" then kindColor else C.Line, 2, 0)
		Kit.pad(card, 12, 14, 14, 14)
		Kit.list(card, false, 6)
		local top = Kit.frame({Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 1, ZIndex = 34, Parent = card})
		Kit.chip({Text = T("title.news.kind." .. n.kind), Color = kindColor, TextSize = 13, Height = 22, ZIndex = 35, Parent = top})
		Kit.text({Text = n.date or "", TextSize = 14, TextColor3 = C.InkFaint, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 35, Parent = top})
		local newsTitle = if n.kind == "live" then n.title else T(titleKey)
		local newsText = if n.kind == "live" then n.text else T(textKey)
		Kit.title({Text = newsTitle, TextSize = 20, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, ZIndex = 34, Parent = card})
		Kit.text({Text = newsText, TextSize = 16, TextWrapped = true, TextColor3 = C.InkSoft, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, ZIndex = 34, Parent = card})
	end
end

local function newsPanel(st: any, parent: Instance, compact: boolean): Frame
	local card = Kit.card({Size = UDim2.fromScale(1, 1), ZIndex = 31, Parent = parent}, 24)
	local header = Kit.frame({Size = UDim2.new(1, 0, 0, 58), ZIndex = 32, Parent = card})
	if not compact then
		local h = Kit.outlined({
			Text = T("title.news.header"), 
			TextSize = 26, 
			FontFace = Theme.Font.Display, 
			Position = UDim2.fromOffset(20, 6), 
			Size = UDim2.new(1, -40, 1, -6), 
			ZIndex = 33, 
			Parent = header
		}, 3)
		h.TextColor3 = C.Primary
		h.TextXAlignment = Enum.TextXAlignment.Left
	end
	local scroll = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(14, if compact then 14 else 62), Size = UDim2.new(1, -20, 1, if compact then -28 else -76),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = C.InkFaint,
		ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Always, ZIndex = 32, Parent = card,
	})
	Kit.list(scroll, false, 10)
	Kit.pad(scroll, 2, 6, 6, 2)
	fillNews(st, scroll)
	return card
end

local function openNews(st: any)
	local body = modal(st, T("title.news.title"), 620, 600, C.Primary)
	newsPanel(st, Kit.frame({Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 1, -16), ZIndex = 62, Parent = body}), true)
end

-- Logo mit watschelnder Ente -----------------------------------------------------------------------
local YELLOW, ORANGE = rgb(255, 204, 44), rgb(255, 146, 46)
-- Breiten fuer Schriftgroesse 100 (Roblox erlaubt hoechstens 100); die Zeile wird dann skaliert
local LOGO = {
	{"B", YELLOW, 60}, {"r", YELLOW, 41}, {"e", YELLOW, 52}, {"e", YELLOW, 52}, {"d", YELLOW, 55},
	{" ", nil, 22}, {"a", rgb(255, 255, 255), 52}, {" ", nil, 22},
	{"D", ORANGE, 62}, {"u", ORANGE, 54}, {"c", ORANGE, 47}, {"k", ORANGE, 52}, {"!", ORANGE, 30},
}
local LOGO_SCALE = 1.32

local function buildLogo(st: any, parent: Instance)
	local holder = Kit.frame({Name = "Logo", Size = UDim2.fromOffset(DESIGN_W, 250), LayoutOrder = 1, ZIndex = 20, Parent = parent})
	local row = Kit.frame({AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(DESIGN_W / LOGO_SCALE, 120), ZIndex = 21, Parent = holder})
	Kit.new("UIScale", {Scale = LOGO_SCALE, Parent = row})
	local layout = Kit.list(row, true, 0, Enum.HorizontalAlignment.Center)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	st.letters = {}
	for i, spec in ipairs(LOGO) do
		local char = spec[1]
		local cell = Kit.frame({Size = UDim2.fromOffset(spec[3], 120), LayoutOrder = i, ZIndex = 21, Parent = row})
		if char ~= " " then
			local shadow = Kit.new("TextLabel", {
				BackgroundTransparency = 1, Text = char, FontFace = Theme.Font.Display, TextSize = 100, TextColor3 = rgb(92, 52, 20), TextTransparency = 0.35,
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 5), Size = UDim2.fromOffset(100, 120), ZIndex = 21, Parent = cell,
			})
			local label = Kit.new("TextLabel", {
				BackgroundTransparency = 1, Text = char, FontFace = Theme.Font.Display, TextSize = 100, TextColor3 = spec[2],
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(100, 120), ZIndex = 22, Parent = cell,
			})
			Kit.new("UIStroke", {Color = rgb(110, 58, 18), Thickness = 5, LineJoinMode = Enum.LineJoinMode.Round, Parent = label})
			Kit.new("UIGradient", {Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(232, 222, 210)), Rotation = 90, Parent = label})
			local scale = Kit.new("UIScale", {Scale = 0, Parent = cell})
			table.insert(st.letters, {cell = cell, label = label, shadow = shadow, scale = scale, index = i, press = 0, bump = 0})
		end
	end
	-- Untertitel als Band
	local ribbon = Kit.new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(470, 46), BackgroundColor3 = C.Accent, ZIndex = 20, Parent = holder})
	Kit.corner(ribbon, 23)
	Kit.stroke(ribbon, C.White, 3, 0)
	local sub = Kit.outlined({Text = T("title.subtitle"), TextSize = 24, FontFace = Theme.Font.Display, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 21, Parent = ribbon}, 2)
	sub.TextColor3 = C.White
	local ribbonScale = Kit.new("UIScale", {Scale = 0, Parent = ribbon})
	st.ribbonScale = ribbonScale
	-- Ente, die ueber die Buchstaben watschelt (3D in einem ViewportFrame)
	local view = Kit.new("ViewportFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = rgb(210, 210, 220), LightColor = rgb(255, 250, 236),
		LightDirection = V(-0.4, -1, 0.6), ZIndex = 24, Parent = holder,
	})
	local cam = Instance.new("Camera")
	cam.FieldOfView = 6
	cam.Parent = view
	view.CurrentCamera = cam
	-- 250 px Hoehe = 25 Studs; Kamera so weit weg, dass die Perspektive kaum auffaellt
	local distance = 25 / (2 * math.tan(math.rad(3)))
	cam.CFrame = CFrame.lookAt(V(0, 0, distance), V(0, 0, 0))
	local rig = DuckBuilder.build("puddle", {icon = true})
	DuckBuilder.setScale(rig, 1.75)
	rig.model.Parent = view
	st.logoDuck = {rig = rig, view = view, pose = DuckBuilder.newPose(), x = -60, dir = 1, phase = 0, pause = 0, quack = 0, wait = 1.6}
	st.logoHolder = holder
	return holder
end

-- 1 Design-Pixel = 0.1 Studs im Logo-Viewport; Buchstaben-Oberkante liegt bei etwa y = -0.6
local function updateLogo(st: any, dt: number, now: number)
	local duck = st.logoDuck
	if not duck then
		return
	end
	local rig = duck.rig
	local unit = rig.size * rig.scale
	local pose = duck.pose
	for _, key in ipairs({"bob", "roll", "pitch", "headYaw", "headPitch", "beak", "wing", "tail", "liftL", "liftR", "strideL", "strideR", "spin"}) do
		pose[key] = 0
	end
	-- leicht zur Kamera gedreht (Kamera steht bei +Z)
	local yaw = if duck.dir > 0 then math.rad(-112) else math.rad(112)
	if duck.wait > 0 then
		duck.wait -= dt
	elseif duck.quack > 0 then
		-- in der Mitte: zur Kamera schauen und quaken
		duck.quack -= dt
		local k = 1 - duck.quack / 1.3
		yaw = yaw + (math.rad(if duck.dir > 0 then -68 else 68)) * math.sin(math.min(1, k * 2.2) * math.pi * 0.5) * (1 - math.max(0, (k - 0.75) / 0.25))
		pose.beak = abs(sin(k * 30)) * 0.7 * (if k > 0.15 and k < 0.6 then 1 else 0)
		pose.wing = -0.8 + sin(now * 26) * 0.4
		pose.bob = abs(sin(k * math.pi * 2)) * 0.5 * unit * (if k < 0.5 then 1 else 0)
		pose.headPitch = 0.2
	else
		duck.phase += dt * 9
		local s, c = sin(duck.phase), cos(duck.phase)
		pose.bob = abs(s) * 0.2 * unit
		pose.roll = s * 0.18
		pose.liftL = math.max(0, s) * 0.42 * unit
		pose.liftR = math.max(0, -s) * 0.42 * unit
		pose.strideL = c * 0.4 * unit
		pose.strideR = -c * 0.4 * unit
		pose.tail = s * 0.35
		pose.wing = 0.1 + abs(s) * 0.1
		pose.headPitch = sin(duck.phase * 2) * 0.06
		local before = duck.x
		duck.x += duck.dir * dt * 8.5
		if (before < 0) ~= (duck.x < 0) and not duck.quacked then
			duck.quacked = true
			duck.quack = 1.3
			duck.x = 0
		end
		-- am Rand (nur in Laufrichtung) umdrehen und kurz warten
		if duck.x * duck.dir > 58 then
			duck.dir = -duck.dir
			duck.quacked = false
			duck.wait = 2.2
		end
	end
	local ground = CF(duck.x, -0.6, 0) * CFrame.Angles(0, yaw, 0)
	DuckBuilder.solve(rig, ground, pose)
	DuckBuilder.apply(rig)
	-- Buchstaben unter der Ente geben nach, alle wippen sanft
	local holderWidth = DESIGN_W
	for _, letter in ipairs(st.letters) do
		local cell = letter.cell
		local center = (cell.AbsolutePosition.X + cell.AbsoluteSize.X / 2 - st.logoHolder.AbsolutePosition.X) / math.max(1, st.logoHolder.AbsoluteSize.X) * holderWidth
		local duckPx = holderWidth / 2 + duck.x * 10
		local over = abs(center - duckPx) < 34 and duck.wait <= 0
		letter.press += ((if over then 1 else 0) - letter.press) * math.min(1, dt * 14)
		local wave = sin(now * 2.6 - letter.index * 0.45) * 5
		local y = (wave + letter.press * 9) / LOGO_SCALE
		letter.label.Position = UDim2.new(0.5, 0, 1, y)
		letter.shadow.Position = UDim2.new(0.5, 0, 1, y + 5)
		letter.label.Rotation = sin(now * 2.6 - letter.index * 0.45 + 1) * 3
	end
end

-- Spielen-Knopf mit Leuchten -----------------------------------------------------------------------
local function buildPlay(st: any, parent: Instance, onPlay: () -> ())
	local holder = Kit.frame({Name = "PlayHolder", Size = UDim2.fromOffset(DESIGN_W, 150), LayoutOrder = 3, ZIndex = 20, Parent = parent})
	local glow = Kit.new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(440, 146), BackgroundColor3 = rgb(255, 236, 140), BackgroundTransparency = 0.7, ZIndex = 20, Parent = holder})
	Kit.corner(glow, 60)
	local glowStroke = Kit.stroke(glow, rgb(255, 226, 90), 10, 0.55)
	local button = Kit.button({Name = "Play", Text = T("title.play"), Color = C.Primary, TextSize = 52, Radius = 30, Size = UDim2.fromOffset(400, 116), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 21, Parent = holder, Sound = "buy",
		OnClick = function()
			onPlay()
		end})
	button.Label.FontFace = Theme.Font.Display
	local outline = Kit.stroke(button.Label, rgb(150, 82, 10), 3, 0)
	outline.Enabled = true
	button.Label.TextColor3 = C.White
	local scale = Kit.new("UIScale", {Scale = 0, Parent = holder})
	st.playScale = scale
	st.playGlow = {frame = glow, stroke = glowStroke, hover = false}
	button.Instance.MouseEnter:Connect(function()
		st.playGlow.hover = true
	end)
	button.Instance.MouseLeave:Connect(function()
		st.playGlow.hover = false
	end)
	st.playButton = button
	return holder
end

local function updatePlayGlow(st: any, dt: number, now: number)
	local g = st.playGlow
	if not g then
		return
	end
	local pulse = (sin(now * 3) + 1) / 2
	local target = if g.hover then 1 else 0
	g.level = (g.level or 0) + (target - (g.level or 0)) * math.min(1, dt * 10)
	local k = g.level
	g.stroke.Thickness = 8 + pulse * 6 + k * 10
	g.stroke.Transparency = 0.6 - pulse * 0.2 - k * 0.3
	g.frame.BackgroundTransparency = 0.78 - pulse * 0.1 - k * 0.25
	g.frame.Size = UDim2.fromOffset(430 + pulse * 14 + k * 30, 140 + pulse * 8 + k * 16)
end

-- Kleine Knoepfe ------------------------------------------------------------------------------------
local function buildMenu(st: any, parent: Instance)
	local holder = Kit.frame({Name = "Menu", Size = UDim2.fromOffset(DESIGN_W, 150), LayoutOrder = 4, ZIndex = 20, Parent = parent})
	local grid = Kit.frame({AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(436, 150), ZIndex = 20, Parent = holder})
	local layout = Kit.grid(grid, Vector2.new(212, 64), 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	st.menuGrid, st.menuLayout = grid, layout
	local items = {
		{key = "news", text = T("title.menu.news"), color = C.Primary, click = function() openNews(st) end},
		{key = "settings", text = T("title.menu.settings"), color = C.Accent, click = function() openSettings(st) end},
		{key = "group", text = T("title.menu.group"), color = rgb(150, 110, 240), click = function() joinGroup(st) end},
		{key = "credits", text = T("title.menu.credits"), color = rgb(255, 140, 190), click = function() openCredits(st) end},
		{key = "exit", text = T("title.menu.exit"), color = C.Danger, click = function() openExit(st) end},
	}
	st.menuButtons = {}
	for order, item in ipairs(items) do
		local b = Kit.button({Name = item.key, Text = item.text, Color = item.color, TextSize = 22, Size = UDim2.fromOffset(212, 64), LayoutOrder = order, ZIndex = 21, Parent = grid,
			OnClick = function()
				if not st.leaving then
					item.click()
				end
			end})
		if item.key == "group" then
			-- Enten-Symbol fuer die Gruppe
			local icon = Kit.duckView("puddle", {Size = UDim2.fromOffset(46, 46), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), ZIndex = 22, Parent = b.Face, yaw = -35})
			icon.ZIndex = 22
			b.Label.Text = "      " .. T("title.menu.group")
		end
		-- eigener Rahmen fuer das Auf- und Abtauchen (der Knopf hat schon eine UIScale fuers Hover)
		local pop = Kit.frame({Name = "Pop", Size = UDim2.fromScale(1, 1), ZIndex = 21})
		local s = Kit.new("UIScale", {Scale = 0, Parent = pop})
		for _, child in ipairs(b.Instance:GetChildren()) do
			if child:IsA("GuiObject") then
				child.Parent = pop
			end
		end
		pop.Parent = b.Instance
		st.menuButtons[item.key] = {button = b, scale = s, order = order}
	end
	return holder
end

-- Layout fuer breite Bildschirme (News rechts) und schmale (News als Knopf)
local function layout(st: any)
	local view = Camera.ViewportSize
	local s = Kit.currentScale()
	local newsPx = (NEWS_W + 28) * s
	local wide = view.X - newsPx >= (DESIGN_W + 30) * s and view.Y >= 520
	st.wide = wide
	if wide then
		st.column.Position = UDim2.new(0, (view.X - newsPx) / 2, 0.5, 0)
	else
		st.column.Position = UDim2.fromScale(0.5, 0.5)
	end
	st.newsHolder.Visible = wide and not st.leaving
	local news = st.menuButtons.news
	news.button.Instance.Visible = not wide
	local cell = if wide then Vector2.new(212, 64) else Vector2.new(260, 76)
	st.menuLayout.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	st.menuGrid.Size = UDim2.fromOffset(if wide then 436 else cell.X * 3 + 24, if wide then 140 else cell.Y * 2 + 12)
	for _, entry in pairs(st.menuButtons) do
		entry.button.Instance.Size = UDim2.fromOffset(cell.X, cell.Y)
	end
	st.menuHolder.Size = UDim2.fromOffset(DESIGN_W, if wide then 140 else cell.Y * 2 + 12)
	-- Kamera: auf schmalen Bildschirmen etwas weiter
	st.fov = if view.X / math.max(1, view.Y) < 1.5 then 62 else 50
end

-- Kino-Umgebung --------------------------------------------------------------------------------
local CORE = {Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health}

local function hideWorldUi(st: any, hide: {Instance}?)
	st.core = {}
	for _, kind in ipairs(CORE) do
		local ok, on = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, kind)
		if ok then
			st.core[kind] = on
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
		end
	end
	st.hidden = {}
	for _, gui in ipairs(hide or {}) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(st.hidden, gui)
		end
	end
	-- Spielfigur festhalten, solange der Titel offen ist (sie steht unsichtbar im Spawn)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and not root.Anchored then
		root.Anchored = true
		st.anchoredRoot = root
	end
	local module = LocalPlayer:FindFirstChild("PlayerScripts") and LocalPlayer.PlayerScripts:FindFirstChild("PlayerModule")
	if module then
		local ok, controls = pcall(function()
			return require(module):GetControls()
		end)
		if ok and controls then
			st.controls = controls
			pcall(function()
				controls:Disable()
			end)
		end
	end
end

local function restoreWorldUi(st: any)
	for kind, on in pairs(st.core or {}) do
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, on)
	end
	for _, gui in ipairs(st.hidden or {}) do
		if gui.Parent then
			gui.Enabled = true
		end
	end
	if st.controls then
		pcall(function()
			st.controls:Enable()
		end)
	end
	if st.anchoredRoot and st.anchoredRoot.Parent then
		st.anchoredRoot.Anchored = false
	end
end

-- Ablauf ==========================================================================================
-- Zeigt den Titelbildschirm nur beim normalen Betreten (nicht bei der Rueckkehr vom Intro-Server)
function TitleScreen.shouldShow(introMode: string?): boolean
	return introMode == nil or introMode == "full"
end

function TitleScreen.isOpen(): boolean
	return opened
end

-- opts.hide: ScreenGuis, die waehrend des Titels aus sind. Wartet, bis "Spielen" gedrueckt wurde.
function TitleScreen.run(opts: any?)
	if state then
		return
	end
	local o = opts or {}
	opened = true
	local st: any = {start = os.clock(), fov = 50}
	state = st
	st.gui = newGui()
	-- Deckel: blendet den Titel weich ein und spaeter wieder aus
	st.cover = Kit.new("Frame", {Name = "Cover", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 100, Parent = st.gui})
	hideWorldUi(st, o.hide)
	buildFarm(st)
	sunnyLight()
	Camera.CameraType = Enum.CameraType.Scriptable

	-- Mittelspalte: Logo, Spielen, Menue
	st.column = Kit.frame({Name = "Column", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN_W, 600), ZIndex = 20, Parent = st.gui})
	Kit.scaled(st.column)
	local list = Kit.list(st.column, false, 14, Enum.HorizontalAlignment.Center)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	buildLogo(st, st.column)
	local done = false
	local function play()
		if done then
			return
		end
		done = true
		st.leaving = true
		if st.modalClose then
			st.modalClose(true)
		end
		Sfx.play("quack", 1, 1.2)
		task.delay(0.12, Sfx.play, "quack", 1.25, 0.7)
		task.delay(0.24, Sfx.play, "quack", 1.5, 0.5)
		for _, duck in ipairs(st.ducks) do
			duck.quack = 0.9
			duck.hop = 0.55
		end
		st.logoDuck.quack = 1.3
	end
	st.playHolder = buildPlay(st, st.column, play)
	st.menuHolder = buildMenu(st, st.column)

	-- News rechts
	st.newsHolder = Kit.frame({Name = "News", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.54, 0), Size = UDim2.fromOffset(NEWS_W, NEWS_H), ZIndex = 30, Parent = st.gui})
	Kit.scaled(st.newsHolder)
	local newsCard = newsPanel(st, st.newsHolder, false)
	local newsSlide = Kit.new("UIScale", {Scale = 0, Parent = newsCard})
	-- Version unten links
	local version = Kit.outlined({Text = TitleData.VERSION, TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -10), Size = UDim2.fromOffset(320, 22), ZIndex = 20, Parent = st.gui}, 2)
	version.TextColor3 = C.White
	version.TextXAlignment = Enum.TextXAlignment.Left
	version.TextTransparency = 1

	layout(st)
	local viewConn = Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		layout(st)
	end)

	-- Musik
	local music = Instance.new("Sound")
	music.Name = "TitleMusic"
	music.SoundId = MUSIC_ID
	music.Looped = true
	st.musicLevel = math.clamp(settings().music or 0.5, 0, 1)
	music.Volume = 0
	music.Parent = SoundService
	music:Play()
	st.music = music
	tween(music, 2.5, {Volume = st.musicLevel * 0.5}, Enum.EasingStyle.Sine)

	-- Laufende Animationen
	local camTime = 0
	st.conn = RunService.RenderStepped:Connect(function(dt)
		local now = os.clock() - st.start
		camTime += dt
		updateFarm(st, dt, now)
		updateLogo(st, dt, now)
		updatePlayGlow(st, dt, now)
		if not st.flyOut then
			local sway = sin(camTime * 0.11)
			local eye = V(sway * 9, 11 + sin(camTime * 0.17) * 1, -37 + cos(camTime * 0.09) * 2)
			local look = V(sway * 3, 2.6, 10)
			Camera.CFrame = ORIGIN * CFrame.lookAt(eye, look)
			Camera.FieldOfView = st.fov
		end
		Camera.CameraType = Enum.CameraType.Scriptable
	end)

	-- Ladebildschirm darf jetzt gehen
	LocalPlayer:SetAttribute("BreedADuckReady", true)
	tween(st.cover, 1.1, {BackgroundTransparency = 1}, Enum.EasingStyle.Sine)
	-- Auftritt: Buchstaben fallen hinein, dann Band, Knopf, Menue, News
	for i, letter in ipairs(st.letters) do
		task.delay(0.35 + i * 0.06, function()
			tween(letter.scale, 0.55, {Scale = 1}, Enum.EasingStyle.Back)
			if i % 3 == 1 then
				Sfx.ui("tick", i / #st.letters)
			end
		end)
	end
	task.delay(1.05, function()
		tween(st.ribbonScale, 0.45, {Scale = 1}, Enum.EasingStyle.Back)
	end)
	task.delay(1.25, function()
		tween(st.playScale, 0.6, {Scale = 1}, Enum.EasingStyle.Elastic)
		Sfx.ui("open", 6)
	end)
	local order = 0
	for _, key in ipairs({"news", "settings", "group", "credits", "exit"}) do
		order += 1
		local entry = st.menuButtons[key]
		task.delay(1.45 + order * 0.07, function()
			tween(entry.scale, 0.4, {Scale = 1}, Enum.EasingStyle.Back)
		end)
	end
	task.delay(1.6, function()
		tween(newsSlide, 0.5, {Scale = 1}, Enum.EasingStyle.Back)
		tween(version, 0.6, {TextTransparency = 0.15})
	end)

	-- auf "Spielen" warten (Gamepad: A/Start startet ebenfalls)
	local padConn = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonStart) then
			play()
		end
	end)
	while not done do
		task.wait()
	end
	padConn:Disconnect()

	-- Abgang: Oberflaeche weg, Kamera steigt zu den Wolken, Bild wird schwarz
	tween(st.playScale, 0.3, {Scale = 1.15}, Enum.EasingStyle.Back)
	task.wait(0.35)
	for _, letter in ipairs(st.letters) do
		task.delay(letter.index * 0.02, function()
			tween(letter.scale, 0.3, {Scale = 0}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end)
	end
	tween(st.ribbonScale, 0.25, {Scale = 0}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(st.playScale, 0.3, {Scale = 0}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	for _, entry in pairs(st.menuButtons) do
		tween(entry.scale, 0.25, {Scale = 0}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
	tween(newsSlide, 0.3, {Scale = 0}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	version.Visible = false
	task.delay(0.3, function()
		if st.logoDuck and st.logoDuck.view.Parent then
			st.logoDuck.view.Visible = false
		end
	end)
	tween(music, 1.4, {Volume = 0}, Enum.EasingStyle.Sine)
	st.flyOut = true
	local from = Camera.CFrame
	local goal = ORIGIN * CFrame.lookAt(V(0, 70, 30), V(0, 90, 160))
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(a)
		Camera.CFrame = from:Lerp(goal, a)
	end)
	tween(value, 1.5, {Value = 1}, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
	task.wait(0.9)
	tween(st.cover, 0.55, {BackgroundTransparency = 0}, Enum.EasingStyle.Sine)
	task.wait(0.6)
	value:Destroy()

	-- Aufraeumen unter dem schwarzen Deckel
	viewConn:Disconnect()
	st.conn:Disconnect()
	music:Destroy()
	for _, child in ipairs(st.gui:GetChildren()) do
		if child ~= st.cover then
			child:Destroy()
		end
	end
	st.folder:Destroy()
	LightMood.release(0)
	Camera.CameraType = Enum.CameraType.Custom
	Camera.FieldOfView = 70
	restoreWorldUi(st)
	opened = false
end

-- Blendet den schwarzen Deckel aus (das Spiel ist bereit)
function TitleScreen.reveal(duration: number?)
	local st = state
	if not st or not st.gui then
		return
	end
	local fade = tween(st.cover, duration or 0.8, {BackgroundTransparency = 1}, Enum.EasingStyle.Sine)
	fade.Completed:Once(function()
		st.gui:Destroy()

		-- Hinweis erst anzeigen, nachdem der Titelbildschirm vollständig beendet ist.
		if LocalPlayer:GetAttribute("BuggedDuckReplaced") then
			LocalPlayer:SetAttribute("BuggedDuckReplaced", nil)

			local Hud = require(script.Parent:WaitForChild("Hud"))
			Hud.banner(
				require(Shared.DisplayText).t("main.info.bugged"),
				"",
				rgb(255, 170, 60),
				4
			)
		end

		if state == st then
			state = nil
		end
	end)
end

return TitleScreen
