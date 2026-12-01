-- Der Schlupf-Moment: Egg Roll, danach je nach Seltenheit ein kurzer Riss-Effekt
-- oder ein ganzer Kinofilm mit aufsteigendem Mond, Ritualkreis, Obelisken und Lichtstrahl.
-- Exclusive hat einen eigenen Film: Amethyst-Riss (Portal, Kristalle, Lichtstrahl).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Config = require(Root.Shared.Config)
local Rarities = require(Root.Shared.Rarities)
local DuckData = require(Root.Shared.DuckData)
local EggData = require(Root.Shared.EggData)
local Format = require(Root.Shared.Format)
local DuckBuilder = require(Root.Build.DuckBuilder)
local EggBuilder = require(Root.Build.EggBuilder)
local PartKit = require(Root.Build.PartKit)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.Fx)
local PlotView = require(script.Parent.PlotView)
local Placement = require(script.Parent.Placement)
local LightMood = require(script.Parent.LightMood)
local UI = script.Parent.Parent.UI
local Kit = require(UI.Kit)
local Panels = require(UI.Panels)

local HatchScene = {}
HatchScene.hud = nil :: ScreenGui?

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local V = Vector3.new
local CF = CFrame.new
local UP = V(0, 1, 0)
local TITLE_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
local CAPTION_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Ab Epic gibt es einen eigenen Film. moon = Mond-Sequenz, line = Zeile auf der Ergebniskarte.
-- exclusive = Amethyst-Riss-Film, bright = helle Variante der Farbe fuer Text und Rahmen.
local THEMES = {
	Legendary = {
		accent = rgb(255, 170, 30), deep = rgb(96, 44, 0), tint = rgb(255, 214, 160), line = "GOLDENE STUNDE", moon = true,
		moonStart = rgb(255, 248, 224), caption1 = "DIE GOLDENE SONNE STEIGT AUF", caption2 = "ES ERWACHT",
	},
	Mythic = {
		accent = rgb(255, 60, 100), deep = rgb(120, 20, 40), tint = rgb(255, 230, 230), line = "BLUTIGE STUNDE", 
		moon = true, moonStart = rgb(255,248, 224), caption1 = "DIE BLUTIGE SONNE STEIGT AUF", caption2 = "ES ERWACHT"
	},
	Divine = {
		accent = rgb(255, 255, 142), deep = rgb(0, 40, 120), tint = rgb(180, 255, 255), line = "HEILIGE STUNDE", moon = true,
		moonStart = rgb(255, 248, 224), caption1 = "DIE GÖTTLICHE SONNE STEIGT AUF", caption2 = "ES ERWACHT",
	},
	Secret = {
		accent = rgb(100, 200, 255), deep = rgb(0, 40, 120), tint = rgb(180, 255, 255), line = "GEHEIME STUNDE", moon = true,
		moonStart = rgb(255, 248, 224), caption1 = "DIE GEHEIME SONNE STEIGT AUF", caption2 = "ES ERWACHT",
	},
	Exclusive = {
		accent = rgb(140, 0, 170), bright = rgb(205, 110, 240), deep = rgb(46, 0, 64), tint = rgb(236, 205, 255),
		line = "??? ERSCHEINUNG", moon = false, exclusive = true,
		caption1 = "DIE WELT REISST AUF", caption2 = "??? ERWACHT",
	},
}

local queue: {any} = {}
local running = false
local scene: any = nil
local screen: ScreenGui

-- Helfer ----------------------------------------------------------------------------------
local function spaced(text: string): string
	local letters = {}
	local translated = require(Root.Shared.DisplayText).render(text)
	for first, last in utf8.graphemes(translated) do
		table.insert(letters, translated:sub(first,last))
	end
	return table.concat(letters," ")
end

local function animate(duration: number, callback: (number) -> (), style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local elapsed = 0
	table.insert(scene.updaters, function(deltaTime: number)
		elapsed += deltaTime
		local t = math.clamp(elapsed / duration, 0, 1)
		callback(TweenService:GetValue(t, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out))
		return t < 1
	end)
end

local function pause(seconds: number): boolean
	local elapsed = 0
	while elapsed < seconds do
		if scene.skip then
			return false
		end
		elapsed += RunService.RenderStepped:Wait()
	end
	return not scene.skip
end

local function moveCamera(target: CFrame, duration: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local cam = scene.cam
	local from = cam.cf
	scene.camMove = (scene.camMove or 0) + 1
	local token = scene.camMove
	animate(duration, function(alpha: number)
		if scene.camMove == token then
			cam.cf = from:Lerp(target, alpha)
		end
	end, style, direction)
end

local function setFov(target: number, duration: number)
	local cam = scene.cam
	local from = cam.fov
	animate(duration, function(alpha: number)
		cam.fov = from + (target - from) * alpha
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

local function tween(instance: Instance, duration: number, goal: any, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(instance, TweenInfo.new(duration, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function layer(zIndex: number?): Frame
	return Kit.frame({Size = UDim2.fromScale(1, 1), ZIndex = zIndex, Parent = scene.ui})
end

local function flash(color: Color3, hold: number, fade: number)
	local cover = Kit.new("Frame", {BackgroundColor3 = color, BackgroundTransparency = 0, Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = scene.ui})
	task.delay(hold, function()
		tween(cover, fade, {BackgroundTransparency = 1}).Completed:Once(function()
			cover:Destroy()
		end)
	end)
end

local function shockRing(color: Color3, duration: number, thickness: number, fromSize: number?)
	local viewport = Camera.ViewportSize
	local target = math.max(viewport.X, viewport.Y) * 1.5
	local start = fromSize or 30
	local ring = Kit.new("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = scene.ringAt or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(start, start), ZIndex = 25, Parent = scene.ui,
	})
	Kit.round(ring)
	local stroke = Kit.stroke(ring, color, thickness)
	tween(ring, duration, {Size = UDim2.fromOffset(target, target)})
	tween(stroke, duration, {Transparency = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Once(function()
		ring:Destroy()
	end)
end

local function caption(text: string, duration: number)
	local label = Kit.new("TextLabel", {
		BackgroundTransparency = 1, FontFace = CAPTION_FONT, Text = spaced(text), TextColor3 = Color3.new(1, 1, 1), TextSize = 22,
		TextTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.new(1, -40, 0, 40),
		TextWrapped = true, ZIndex = 20, Parent = scene.ui,
	})
	tween(label, 0.6, {TextTransparency = 0.05})
	task.delay(duration, function()
		tween(label, 0.5, {TextTransparency = 1}).Completed:Once(function()
			label:Destroy()
		end)
	end)
end

local function shard(position: Vector3, color: Color3, size: number, velocity: Vector3, life: number)
	local bit = PartKit.base(Vector3.one * size, color)
	bit.CFrame = CF(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	Fx.toss(bit, velocity, life, 26)
end

-- Welt verdunkeln und wiederherstellen ---------------------------------------------------------
local function captureLighting(): any
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local grading = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	return {
		{Lighting, {ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation}},
		{atmosphere, {Density = atmosphere.Density, Color = atmosphere.Color, Decay = atmosphere.Decay, Haze = atmosphere.Haze, Glare = atmosphere.Glare}},
		{grading, {TintColor = grading.TintColor, Saturation = grading.Saturation, Contrast = grading.Contrast}},
		{bloom, {Intensity = bloom.Intensity, Threshold = bloom.Threshold, Size = bloom.Size}},
	}
end

local function restoreLighting(saved: any, duration: number)
	for _, entry in ipairs(saved) do
		tween(entry[1], duration, entry[2])
	end
end

local function darkenWorld(theme: any, duration: number)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local grading = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	tween(Lighting, duration, {ClockTime = 0.5, Brightness = 1.2, Ambient = rgb(40, 34, 60), OutdoorAmbient = rgb(50, 44, 80), ExposureCompensation = 0.1})
	tween(atmosphere, duration, {Density = 0.02, Color = theme.deep, Decay = theme.deep, Haze = 0, Glare = 0})
	tween(grading, duration, {TintColor = rgb(236, 232, 255), Saturation = 0.25, Contrast = 0.2})
	tween(bloom, duration, {Intensity = 0.7, Threshold = 0.95, Size = 36})
end

local function tintWorld(theme: any, duration: number)
	local grading = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	tween(grading, duration, {TintColor = theme.tint, Saturation = 0.3, Contrast = 0.2})
	tween(Lighting, duration, {Ambient = theme.deep, OutdoorAmbient = theme.deep})
end

-- Egg Roll --------------------------------------------------------------------------------------
local CARD_W, CARD_H, CARD_GAP = 132, 168, 12
local ROLL_CARDS = 26
local ROLL_TARGET = 22

local function rollCard(parent: Instance, index: number, duckId: string, mystery: any)
	local def = DuckData.get(duckId)
	local rarity = Rarities.get(def.rarity)
	local base = mystery and mystery.deep or rarity.dark:Lerp(rgb(14, 12, 22), 0.5)
	local card = Kit.new("Frame", {
		BackgroundColor3 = base, Position = UDim2.fromOffset((index - 1) * (CARD_W + CARD_GAP), 11), Size = UDim2.fromOffset(CARD_W, CARD_H), Parent = parent,
	})
	Kit.corner(card, 16)
	Kit.stroke(card, mystery and (mystery.bright or mystery.accent) or rarity.color, 2, 0.35)
	Kit.new("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165)), Rotation = 90, Parent = card,
	})
	if mystery then
		local orb = Kit.new("Frame", {
			BackgroundColor3 = rgb(250, 240, 240), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(62, 62), Parent = card,
		})
		Kit.round(orb)
		Kit.new("TextLabel", {
			BackgroundTransparency = 1, Font = Kit.Font, Text = "?", TextColor3 = mystery.deep, TextSize = 46, Size = UDim2.fromScale(1, 1), Parent = orb,
		})
		Kit.new("TextLabel", {
			BackgroundTransparency = 1, FontFace = TITLE_FONT, Text = "???", TextColor3 = mystery.bright or mystery.accent, TextSize = 17,
			Position = UDim2.new(0, 0, 1, -36), Size = UDim2.new(1, 0, 0, 26), Parent = card,
		})
	else
		Kit.duckView(duckId, {Size = UDim2.new(1, -12, 0, 118), Position = UDim2.fromOffset(6, 6), Parent = card})
		Kit.new("TextLabel", {
			BackgroundTransparency = 1, FontFace = TITLE_FONT, Text = string.upper(rarity.label), TextColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.3), TextSize = 15,
			Position = UDim2.new(0, 0, 1, -36), Size = UDim2.new(1, 0, 0, 26), Parent = card,
		})
	end
	return card
end

-- Zieht die sichtbaren Enten nach den echten Chancen des Eis.
local function rollPool(egg: any, resultId: string, mystery: boolean): {string}
	local rng = Random.new()
	local list = {}
	for index = 1, ROLL_CARDS do
		list[index] = EggData.roll(egg, rng)
	end
	list[ROLL_TARGET] = resultId
	-- Knapp daneben ist immer etwas Seltenes: das haelt die Spannung
	local best, bestIndex = resultId, 0
	for _, entry in ipairs(egg.drops) do
		if Rarities.index(entry.rarity) > bestIndex then
			best, bestIndex = entry.ducks[1], Rarities.index(entry.rarity)
		end
	end
	if not mystery then
		list[ROLL_TARGET + 1] = best
	end
	return list
end

local function stageRoll(info: any, egg: any, theme: any?): boolean
	local holder = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(1060, 250), ZIndex = 5, Parent = scene.ui,
	})
	Kit.scaled(holder)
	local titleLabel = Kit.new("TextLabel", {
		BackgroundColor3 = rgb(16, 14, 26), BackgroundTransparency = 0.2, FontFace = TITLE_FONT, Text = spaced("EGG ROLL"), TextColor3 = Color3.new(1, 1, 1), TextSize = 22,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(240, 38), ZIndex = 6, Parent = holder,
	})
	Kit.round(titleLabel)
	local band = Kit.new("Frame", {
		BackgroundColor3 = rgb(16, 14, 26), BackgroundTransparency = 0.2, ClipsDescendants = true,
		Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 190), ZIndex = 5, Parent = holder,
	})
	Kit.corner(band, 26)
	local strip = Kit.frame({Size = UDim2.new(0, ROLL_CARDS * (CARD_W + CARD_GAP), 1, 0), ZIndex = 6, Parent = band})

	local list = rollPool(egg, info.duck, theme ~= nil)
	local target: Frame
	for index, duckId in ipairs(list) do
		local card = rollCard(strip, index, duckId, index == ROLL_TARGET and theme or nil)
		if index == ROLL_TARGET then
			target = card
		end
	end

	local center = 1060 / 2 - CARD_W / 2
	local step = CARD_W + CARD_GAP
	local finish = center - (ROLL_TARGET - 1) * step
	local start = center - 1.5 * step
	strip.Position = UDim2.fromOffset(start, 0)

	local selector = Kit.new("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 139), Size = UDim2.fromOffset(CARD_W + 16, CARD_H + 16), ZIndex = 8, Parent = holder,
	})
	Kit.corner(selector, 20)
	Kit.stroke(selector, rgb(255, 240, 214), 3)
	for _, spec in ipairs({{"▼", -22}, {"▲", 0}}) do
		Kit.new("TextLabel", {
			BackgroundTransparency = 1, Font = Kit.Font, Text = spec[1], TextColor3 = rgb(255, 240, 214), TextSize = 17,
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, spec[2] == 0 and 1 or 0, spec[2]),
			Size = UDim2.fromOffset(24, 22), ZIndex = 9, Parent = selector,
		})
	end

	local lastCell = 0
	local done = false
	animate(3.6, function(alpha: number)
		local x = start + (finish - start) * alpha
		strip.Position = UDim2.fromOffset(x, 0)
		local cell = math.floor((center - x) / step + 0.5)
		if cell ~= lastCell then
			lastCell = cell
			Sfx.play("click", 1 + alpha * 0.5, 0.5)
		end
		if alpha >= 1 then
			done = true
		end
	end, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

	while not done do
		if not pause(0.05) then
			holder:Destroy()
			return false
		end
	end

	Sfx.play(theme and "rare" or "sparkle", 0.9, 0.8)
	local bump = Kit.new("UIScale", {Parent = target})
	bump.Scale = 1.12
	tween(bump, 0.3, {Scale = 1}, Enum.EasingStyle.Back)
	if not pause(theme and 0.9 or 0.55) then
		holder:Destroy()
		return false
	end

	if theme then
		shockRing(theme.bright or theme.accent, 1.5, 3, 60)
		darkenWorld(theme, 1.4)
	end
	for _, label in ipairs(holder:GetDescendants()) do
		if label:IsA("GuiObject") then
			tween(label, 0.45, {BackgroundTransparency = 1})
		end
		if label:IsA("TextLabel") then
			tween(label, 0.45, {TextTransparency = 1})
		end
		if label:IsA("ViewportFrame") then
			tween(label, 0.45, {ImageTransparency = 1})
		end
		if label:IsA("UIStroke") then
			tween(label, 0.45, {Transparency = 1})
		end
	end
	task.delay(0.5, function()
		holder:Destroy()
	end)
	return pause(theme and 0.7 or 0.15)
end

-- Mond --------------------------------------------------------------------------------------------
local function neonBall(size: number, color: Color3, cf: CFrame, transparency: number?): Part
	local ball = PartKit.base(Vector3.one * size, color, "Neon")
	ball.Shape = Enum.PartType.Ball
	ball.CFrame = cf
	ball.Transparency = transparency or 0
	ball.Parent = scene.folder
	return ball
end

local function stageMoon(theme: any): boolean
	local origin: Vector3 = scene.origin
	local direction: Vector3 = scene.direction
	local right = direction:Cross(UP).Unit
	local radius = 120
	local distance = 520
	local eye: Vector3 = scene.moonEye
	local risen = eye + direction * distance + UP * 205
	local low = eye + direction * distance - UP * 110
	scene.moonCenter = risen

	local moon = neonBall(radius * 2, theme.moonStart, CF(low))
	local halo = neonBall(radius * 2.36, theme.moonStart:Lerp(theme.accent, 0.5), CF(low), 0.62)
	scene.moon, scene.halo = moon, halo

	scene.cam.cf = CFrame.lookAt(eye, risen - UP * 70)
	scene.cam.fov = 58
	animate(4.2, function(alpha: number)
		local position = low:Lerp(risen, alpha)
		moon.CFrame = CF(position)
		halo.CFrame = CF(position)
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	moveCamera(CFrame.lookAt(eye, risen), 4.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	caption(theme.caption1, 3.2)
	Sfx.play("sparkle", 0.5, 0.8)
	if not pause(4.1) then
		return false
	end

	-- Finsternis schiebt sich vor den Mond
	local shadowFrom = risen + right * radius * 2.6 + UP * 40
	local shadowPart = PartKit.base(Vector3.one * radius * 2.02, rgb(8, 8, 18), "SmoothPlastic")
	shadowPart.Shape = Enum.PartType.Ball
	shadowPart.Parent = scene.folder
	local shadowOffset = (eye - risen).Unit * 60
	animate(1.7, function(alpha: number)
		shadowPart.CFrame = CF(shadowFrom:Lerp(risen, alpha) + shadowOffset)
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	setFov(46, 1.9)
	if not pause(1.7) then
		return false
	end

	shadowPart:Destroy()
	moon.Color = theme.accent
	halo.Color = theme.accent:Lerp(rgb(255, 120, 170), 0.3)
	halo.Transparency = 0.45
	tintWorld(theme, 0.8)
	flash(theme.accent, 0.04, 0.6)
	Sfx.play("rare", 0.7, 1)

	-- Strahlenkranz
	local facing = CFrame.lookAt(risen, eye)
	local rng = Random.new()
	scene.rays = {}
	for index = 1, 30 do
		local length = rng:NextNumber(90, 300)
		local ray = PartKit.ellipsoid(V(rng:NextNumber(7, 16), 2, 3), theme.accent:Lerp(rgb(255, 170, 190), rng:NextNumber(0, 0.3)), "Neon")
		ray.Parent = scene.folder
		table.insert(scene.rays, {part = ray, angle = index / 30 * math.pi * 2 + rng:NextNumber(-0.06, 0.06), length = length, phase = rng:NextNumber(0, 6)})
	end
	local grown = 0
	table.insert(scene.updaters, function(deltaTime: number)
		grown = math.min(1, grown + deltaTime * 1.6)
		local time = os.clock()
		for _, entry in ipairs(scene.rays) do
			local length = entry.length * grown * (0.9 + math.sin(time * 2.4 + entry.phase) * 0.12)
			local size = entry.part.Size
			entry.part.Size = V(size.X, length, size.Z)
			entry.part.CFrame = facing * CFrame.Angles(0, 0, entry.angle + time * 0.03) * CF(0, radius * 1.16 + length / 2, 0)
		end
		return scene.rays ~= nil
	end)
	if theme.rainbow then
		table.insert(scene.updaters, function()
			local hue = (os.clock() * 0.12) % 1
			moon.Color = Color3.fromHSV(hue, 0.6, 1)
			halo.Color = Color3.fromHSV((hue + 0.1) % 1, 0.5, 1)
			return moon.Parent ~= nil
		end)
	end
	setFov(36, 2.2)
	return pause(2)
end

-- Ritualkreis, Obelisken ---------------------------------------------------------------------------
local CIRCLE_RADIUS = 17

local function stageRitual(theme: any, short: boolean): boolean
	local origin: Vector3 = scene.origin
	local ground = CF(origin)
	local folder = scene.folder

	local base = PartKit.cyl(folder, 0.3, (CIRCLE_RADIUS + 4) * 2, ground * CF(0, 0.16, 0), rgb(12, 8, 14), "SmoothPlastic")
	base.CastShadow = false
	local core = PartKit.cyl(folder, 0.24, 13, ground * CF(0, 0.22, 0), theme.accent, "Neon")
	core.CastShadow = false

	local pieces = {}
	local segments = 44
	for index = 1, segments do
		local angle = index / segments * math.pi * 2
		local piece = PartKit.ellipsoid(V(0.9, 0.2, 2 * math.pi * CIRCLE_RADIUS / segments * 1.25), theme.accent, "Neon")
		piece.CFrame = ground * CFrame.Angles(0, angle, 0) * CF(CIRCLE_RADIUS, 0.26, 0)
		piece.Transparency = 1
		piece.Parent = folder
		table.insert(pieces, piece)
	end
	for index = 1, 8 do
		local angle = index / 8 * math.pi * 2
		local spoke = PartKit.base(V(CIRCLE_RADIUS - 6.5, 0.14, 0.42), theme.accent, "Neon")
		spoke.CFrame = ground * CFrame.Angles(0, angle, 0) * CF((CIRCLE_RADIUS + 6.5) / 2, 0.24, 0)
		spoke.Transparency = 1
		spoke.Parent = folder
		table.insert(pieces, spoke)
	end
	for index = 1, 20 do
		local angle = index / 20 * math.pi * 2
		local bead = PartKit.ellipsoid(V(1.1, 0.5, 1.1), theme.accent, "Neon")
		bead.CFrame = ground * CFrame.Angles(0, angle, 0) * CF(CIRCLE_RADIUS + 2.4, 0.3, 0)
		bead.Transparency = 1
		bead.Parent = folder
		table.insert(pieces, bead)
	end

	-- Kamera erst von oben, dann tief um den Kreis
	local back = -scene.direction
	local above = origin + UP * 42 + back * 16
	scene.cam.cf = CFrame.lookAt(above, origin)
	scene.cam.fov = 52
	flash(rgb(10, 4, 8), 0.02, 0.35)
	Sfx.play("sparkle", 0.7, 0.7)
	for index, piece in ipairs(pieces) do
		task.delay(index * (short and 0.006 or 0.012), function()
			if piece.Parent then
				piece.Transparency = 0
			end
		end)
	end
	if not pause(short and 0.7 or 1.3) then
		return false
	end

	local orbit = 0
	local orbiting = true
	scene.stopOrbit = function()
		orbiting = false
	end
	table.insert(scene.updaters, function(deltaTime: number)
		if not orbiting then
			return false
		end
		orbit += deltaTime * 0.3
		-- Innerhalb des Saeulenkreises bleibt die Sicht frei
		local offset = CFrame.Angles(0, orbit, 0) * (back * 15) + UP * 6.5
		scene.cam.cf = scene.cam.cf:Lerp(CFrame.lookAt(origin + offset, origin + UP * 7), math.min(1, deltaTime * 2.4))
		return true
	end)

	-- Obelisken wachsen aus dem Boden
	local rng = Random.new()
	local stone = rgb(70, 40, 36)
	for index = 1, 6 do
		local angle = index / 6 * math.pi * 2 + 0.26
		local spot = origin + V(math.cos(angle) * (CIRCLE_RADIUS + 6), 0, math.sin(angle) * (CIRCLE_RADIUS + 6))
		local facing = CFrame.lookAt(spot, V(origin.X, spot.Y, origin.Z))
		local height = rng:NextNumber(17, 25)
		local sink = height + 1.6
		local pillar = PartKit.block(folder, V(3.4, height, 3.4), facing * CF(0, height / 2 - sink, 0), stone, "Slate")
		local cap = PartKit.block(folder, V(4.4, 1.2, 4.4), facing * CF(0, height + 0.6 - sink, 0), stone:Lerp(rgb(0, 0, 0), 0.3), "Slate")
		local strip = PartKit.block(folder, V(0.9, height - 4, 0.3), facing * CF(0, height / 2 - sink, -1.74), theme.accent, "Neon")
		strip.CastShadow = false
		strip.Transparency = 1
		local startCF = {pillar.CFrame, cap.CFrame, strip.CFrame}
		task.delay((index - 1) * (short and 0.12 or 0.22), function()
			if not pillar.Parent then
				return
			end
			Fx.burst(spot + UP * 2, rgb(120, 96, 90), 14, "smoke")
			Sfx.play("crack", 0.55, 0.35)
			animate(short and 0.5 or 0.7, function(alpha: number)
				local lift = CF(0, sink * alpha, 0)
				pillar.CFrame = lift * startCF[1]
				cap.CFrame = lift * startCF[2]
				strip.CFrame = lift * startCF[3]
			end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			task.delay(short and 0.45 or 0.75, function()
				if strip.Parent then
					strip.Transparency = 0
				end
			end)
		end)

		-- Schwebender Fels ueber jedem Obelisken
		local rock = PartKit.block(folder, Vector3.one * rng:NextNumber(1.6, 3), CF(spot + UP * (height + 5)), stone)
		local phase = rng:NextNumber(0, 6)
		table.insert(scene.updaters, function(deltaTime: number)
			if not rock.Parent then
				return false
			end
			local time = os.clock()
			rock.CFrame = CF(spot + UP * (height + 5 + math.sin(time * 1.6 + phase) * 1.4)) * CFrame.Angles(time * 0.7 + phase, time * 0.9, 0)
			return true
		end)
	end
	return pause(short and 1.2 or 2.3)
end

-- Ei steigt auf, Strahl trifft es, alles zerbirst ------------------------------------------------------
local function stageAwaken(theme: any, info: any, eggDef: any, short: boolean): boolean
	local origin: Vector3 = scene.origin
	local folder = scene.folder
	local altarHeight = 4

	local altar = PartKit.cyl(folder, altarHeight, 8, CF(origin - UP * altarHeight / 2), rgb(26, 16, 20), "Slate")
	local altarRing = PartKit.cyl(folder, 0.5, 9.4, CF(origin - UP * 0.4), theme.accent, "Neon")
	altarRing.CastShadow = false
	local built = EggBuilder.build(eggDef, {scale = 2.3, cracks = true, noLight = true})
	built.model:PivotTo(CF(origin - UP * 9))
	built.model.Parent = PlotView.visuals
	scene.egg = built

	local glow = Instance.new("PointLight")
	glow.Color = theme.accent
	glow.Brightness = 4
	glow.Range = 40
	glow.Parent = altarRing

	if scene.stopOrbit then
		scene.stopOrbit()
	end
	local direction: Vector3 = scene.direction
	local eggTop = origin + UP * (altarHeight + 2.6)
	moveCamera(CFrame.lookAt(eggTop - direction * 15 + UP * 2, eggTop + UP * 3), 1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	setFov(46, 1.1)

	local restY = origin.Y + altarHeight
	animate(short and 0.9 or 1.3, function(alpha: number)
		altar.CFrame = CF(origin + UP * (altarHeight * alpha - altarHeight / 2)) * CFrame.Angles(0, 0, math.pi / 2)
		altarRing.CFrame = CF(origin + UP * (altarHeight * alpha - 0.3)) * CFrame.Angles(0, 0, math.pi / 2)
		built.model:PivotTo(CF(origin.X, restY - 9 + 9 * alpha, origin.Z) * CFrame.Angles(0, alpha * 5, 0))
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	caption(theme.caption2, short and 1.2 or 1.8)
	if not pause(short and 1 or 1.5) then
		return false
	end

	-- Lichtstrahl von oben mit aufsteigenden Sternen
	local beamTop = origin + UP * 340
	if scene.moonCenter then
		beamTop = origin:Lerp(scene.moonCenter, 0.72)
	end
	local eggCenter = V(origin.X, restY + 2.6, origin.Z)
	local beamLength = (beamTop - eggCenter).Magnitude
	local beam = PartKit.base(V(beamLength, 6.5, 6.5), theme.accent:Lerp(rgb(255, 230, 240), 0.55), "Neon")
	beam.Shape = Enum.PartType.Cylinder
	beam.Transparency = 0.45
	beam.CFrame = CFrame.lookAt((beamTop + eggCenter) / 2, beamTop) * CFrame.Angles(0, math.pi / 2, 0)
	beam.Parent = folder
	scene.beam = beam

	local stars = PartKit.base(Vector3.new(10, 8, 10), Color3.new(1, 1, 1))
	stars.Transparency = 1
	stars.CFrame = CF(eggCenter)
	stars.Parent = folder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(theme.accent:Lerp(Color3.new(1, 1, 1), 0.25))
	emitter.LightEmission = 1
	emitter.Rate = Fx.particles and 60 or 18
	emitter.Speed = NumberRange.new(4, 11)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.7, 1.5)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 1.1), NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = stars
	Sfx.play("sparkle", 0.6, 1)

	moveCamera(CFrame.lookAt(eggCenter - direction * 13 + UP * 1, eggCenter), short and 1.6 or 2.3, Enum.EasingStyle.Sine, Enum.EasingDirection.In)

	-- Ei zittert immer staerker, Risse springen auf
	local shakeTime = short and 1.7 or 2.4
	local elapsed, stage = 0, 0
	table.insert(scene.updaters, function(deltaTime: number)
		if not built.model.Parent then
			return false
		end
		elapsed += deltaTime
		local progress = math.clamp(elapsed / shakeTime, 0, 1)
		local strength = 0.03 + progress * progress * 0.24
		local time = os.clock()
		built.model:PivotTo(CF(origin.X, restY, origin.Z) * CFrame.Angles(math.cos(time * 30) * strength, elapsed * 0.6, math.sin(time * 37) * strength))
		scene.cam.shake = progress * progress * 0.55
		local wanted = math.floor(progress * 3.2)
		if wanted > stage then
			stage = wanted
			EggBuilder.setCracks(built, math.min(stage, 3))
			Sfx.play("crack", 0.9 + stage * 0.1, 1)
			Fx.burst(eggCenter, theme.accent, 16, "star")
		end
		return true
	end)
	return pause(shakeTime)
end

-- Exclusive: Amethyst-Riss --------------------------------------------------------------------------
-- Runen-Siegel am Boden, Kristalle brechen aus der Erde, ein Portal reisst ueber dem Hof auf,
-- ein Strahl senkt das Ei herab, Kristallsplitter kreisen und werden ins Ei gesaugt.
local function stageExclusive(theme: any, info: any, eggDef: any): boolean
	local origin: Vector3 = scene.origin
	local direction: Vector3 = scene.direction
	local folder = scene.folder
	local ground = CF(origin)
	local bright: Color3 = theme.bright or theme.accent
	local rng = Random.new()
	local RING = 16

	local portalPos = origin + UP * 22 + direction * 4
	local faceCF = CFrame.lookAt(portalPos, portalPos - direction)
	local eggBase = origin + UP * 2
	local center = origin + UP * 4.6

	-- Kamera: tief, Blick hinauf zum Himmel ueber dem Siegel
	local eye = origin - direction * 27 + UP * 5
	scene.cam.cf = CFrame.lookAt(eye, origin + UP * 14)
	scene.cam.fov = 62
	flash(rgb(22, 0, 32), 0.03, 0.55)
	tintWorld(theme, 0.8)
	Sfx.play("sparkle", 0.6, 0.7)

	-- Boden-Siegel: dunkle Scheibe, drei leuchtende Ringe, sechs Speichen
	local base = PartKit.cyl(folder, 0.3, (RING + 5) * 2, ground * CF(0, 0.16, 0), rgb(14, 4, 20), "SmoothPlastic")
	base.CastShadow = false
	local core = PartKit.cyl(folder, 0.24, 9, ground * CF(0, 0.22, 0), theme.accent, "Neon")
	core.CastShadow = false
	local pieces = {}
	for _, spec in ipairs({{6, 24}, {11, 36}, {RING, 48}}) do
		for index = 1, spec[2] do
			local angle = index / spec[2] * math.pi * 2
			local piece = PartKit.ellipsoid(V(0.7, 0.2, 2 * math.pi * spec[1] / spec[2] * 1.2), bright, "Neon")
			piece.CFrame = ground * CFrame.Angles(0, angle, 0) * CF(spec[1], 0.26, 0)
			piece.Transparency = 1
			piece.Parent = folder
			table.insert(pieces, piece)
		end
	end
	for index = 1, 6 do
		local angle = index / 6 * math.pi * 2
		local spoke = PartKit.base(V(RING - 6.5, 0.14, 0.4), theme.accent, "Neon")
		spoke.CFrame = ground * CFrame.Angles(0, angle, 0) * CF((RING + 6.5) / 2, 0.24, 0)
		spoke.Transparency = 1
		spoke.Parent = folder
		table.insert(pieces, spoke)
	end
	for index, piece in ipairs(pieces) do
		task.delay(index * 0.008, function()
			if piece.Parent then
				piece.Transparency = 0
			end
		end)
	end

	-- Kristalle brechen aus der Erde
	local crystalCount = 10
	for index = 1, crystalCount do
		local angle = index / crystalCount * math.pi * 2 + 0.2
		local spot = origin + V(math.cos(angle) * (RING + 3), 0, math.sin(angle) * (RING + 3))
		local height = rng:NextNumber(13, 22)
		local sink = height + 1
		local tilt = CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(8, 16)))
		local body = PartKit.block(folder, V(2.6, height, 2.6), CF(spot) * tilt * CF(0, height / 2 - sink, 0), theme.accent:Lerp(rgb(0, 0, 0), 0.15), "Neon")
		local tip = PartKit.block(folder, V(1.6, 4, 1.6), CF(spot) * tilt * CF(0, height + 2 - sink, 0) * CFrame.Angles(0, math.rad(45), 0), bright, "Neon")
		body.Transparency = 0.15
		body.CastShadow = false
		tip.CastShadow = false
		local bodyCF, tipCF = body.CFrame, tip.CFrame
		task.delay((index - 1) * 0.11, function()
			if not body.Parent then
				return
			end
			Fx.burst(spot + UP * 2, rgb(150, 100, 175), 14, "smoke")
			Sfx.play("crack", 0.6, 0.35)
			animate(0.65, function(alpha: number)
				local lift = CF(0, sink * alpha, 0)
				body.CFrame = lift * bodyCF
				tip.CFrame = lift * tipCF
			end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end)
	end
	if not pause(1.5) then
		return false
	end

	-- Portal reisst auf: dunkle Scheibe, Halo, zwei gegenlaeufige Ringe
	local disc = PartKit.ellipsoid(V(0.1, 0.1, 0.5), rgb(8, 0, 14), "SmoothPlastic")
	disc.CastShadow = false
	disc.Parent = folder
	local halo = PartKit.ellipsoid(V(0.1, 0.1, 0.3), theme.accent, "Neon")
	halo.Transparency = 0.4
	halo.CastShadow = false
	halo.Parent = folder
	local ringsOuter, ringsInner = {}, {}
	for index = 1, 30 do
		local seg = PartKit.ellipsoid(V(0.7, 3, 0.6), bright, "Neon")
		seg.CastShadow = false
		seg.Parent = folder
		table.insert(ringsOuter, {part = seg, angle = index / 30 * math.pi * 2})
	end
	for index = 1, 20 do
		local seg = PartKit.ellipsoid(V(0.6, 2.2, 0.6), Color3.new(1, 1, 1):Lerp(bright, 0.4), "Neon")
		seg.CastShadow = false
		seg.Parent = folder
		table.insert(ringsInner, {part = seg, angle = index / 20 * math.pi * 2})
	end
	local portalLight = Instance.new("PointLight")
	portalLight.Color = bright
	portalLight.Range = 60
	portalLight.Brightness = 3
	portalLight.Parent = halo

	local openAmount, closeAmount = 0, 1
	table.insert(scene.updaters, function(deltaTime: number)
		if not disc.Parent then
			return false
		end
		local size = openAmount * closeAmount
		local time = os.clock()
		disc.Size = V(math.max(0.1, 21 * size), math.max(0.1, 21 * size), 0.5)
		disc.CFrame = faceCF
		halo.Size = V(math.max(0.1, 25 * size), math.max(0.1, 25 * size), 0.3)
		halo.CFrame = faceCF * CF(0, 0, 0.6)
		for _, entry in ipairs(ringsOuter) do
			entry.part.CFrame = faceCF * CFrame.Angles(0, 0, entry.angle + time * 0.6) * CF(11.5 * size, 0, 0.2)
			entry.part.Size = V(0.7, 3 * math.max(size, 0.05), 0.6)
		end
		for _, entry in ipairs(ringsInner) do
			entry.part.CFrame = faceCF * CFrame.Angles(0, 0, entry.angle - time * 1.1) * CF(7.5 * size, 0, 0.3)
			entry.part.Size = V(0.6, 2.2 * math.max(size, 0.05), 0.6)
		end
		return true
	end)
	animate(1.7, function(alpha: number)
		openAmount = alpha
	end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	caption(theme.caption1, 2.6)
	Sfx.play("rare", 0.6, 0.9)
	scene.cam.shake = 0.25
	animate(1.5, function(alpha: number)
		scene.cam.shake = 0.25 * (1 - alpha)
	end)
	setFov(52, 1.8)
	if not pause(2) then
		return false
	end

	-- Strahl aus dem Portal, Ei sinkt kreiselnd herab
	local beamLength = (portalPos - origin).Magnitude
	local beam = PartKit.base(V(beamLength, 5, 5), bright:Lerp(Color3.new(1, 1, 1), 0.35), "Neon")
	beam.Shape = Enum.PartType.Cylinder
	beam.Transparency = 0.5
	beam.CFrame = CFrame.lookAt((portalPos + origin) / 2, portalPos) * CFrame.Angles(0, math.pi / 2, 0)
	beam.Parent = folder
	scene.beam = beam
	Sfx.play("sparkle", 0.7, 1)

	local built = EggBuilder.build(eggDef, {scale = 2.3, cracks = true, noLight = true})
	built.model:PivotTo(CF(portalPos - UP * 3))
	built.model.Parent = PlotView.visuals
	scene.egg = built

	local stars = PartKit.base(Vector3.new(6, 6, 6), Color3.new(1, 1, 1))
	stars.Transparency = 1
	stars.CFrame = CF(center)
	stars.Parent = folder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(bright)
	emitter.LightEmission = 1
	emitter.Rate = Fx.particles and 40 or 12
	emitter.Speed = NumberRange.new(3, 9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.7, 1.4)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = stars

	local descendTime, shakeTime = 1.8, 2.6
	local elapsed, stage = 0, 0
	table.insert(scene.updaters, function(deltaTime: number)
		if not built.model.Parent then
			return false
		end
		elapsed += deltaTime
		local time = os.clock()
		if elapsed < descendTime then
			local t = TweenService:GetValue(elapsed / descendTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local pos = (portalPos - UP * 3):Lerp(eggBase, t)
			built.model:PivotTo(CF(pos) * CFrame.Angles(0, elapsed * 4 * (1 - t) + elapsed, 0))
		else
			local progress = math.clamp((elapsed - descendTime) / shakeTime, 0, 1)
			local strength = 0.03 + progress * progress * 0.24
			local bob = math.sin(time * 2) * 0.35 * (1 - progress)
			built.model:PivotTo(CF(eggBase + UP * bob) * CFrame.Angles(math.cos(time * 30) * strength, elapsed * 0.7, math.sin(time * 37) * strength))
			scene.cam.shake = progress * progress * 0.55
			local wanted = math.floor(progress * 3.2)
			if wanted > stage then
				stage = wanted
				EggBuilder.setCracks(built, math.min(stage, 3))
				Sfx.play("crack", 0.9 + stage * 0.1, 1)
				Fx.burst(center, bright, 16, "star")
			end
		end
		return true
	end)

	moveCamera(CFrame.lookAt(center - direction * 15 + UP * 2.5, center + UP * 2), descendTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	setFov(46, descendTime)
	caption(theme.caption2, 2.2)
	if not pause(descendTime) then
		return false
	end

	-- Kristallsplitter kreisen um das Ei und werden zum Schluss hineingesaugt
	local orbitShards = {}
	for index = 1, 16 do
		local bit = PartKit.ellipsoid(V(0.7, 2.2, 0.7), index % 2 == 0 and bright or theme.accent, "Neon")
		bit.CastShadow = false
		bit.Parent = folder
		table.insert(orbitShards, {part = bit, phase = index / 16 * math.pi * 2, tilt = rng:NextNumber(-1, 1), speed = rng:NextNumber(1.2, 2)})
	end
	local pullStart = 1.9
	local orbitElapsed = 0
	table.insert(scene.updaters, function(deltaTime: number)
		if not built.model.Parent then
			for _, entry in ipairs(orbitShards) do
				entry.part:Destroy()
			end
			return false
		end
		orbitElapsed += deltaTime
		local time = os.clock()
		local pull = math.clamp((orbitElapsed - pullStart) / (shakeTime - pullStart), 0, 1)
		local grow = math.min(1, orbitElapsed / 0.6)
		local radius = (7.5 * grow) * (1 - pull * pull)
		for _, entry in ipairs(orbitShards) do
			local a = entry.phase + time * entry.speed
			entry.part.CFrame = CF(center) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, entry.tilt * 0.6)
				* CF(radius, math.sin(time * 2 + entry.phase) * 1.6, 0) * CFrame.Angles(time * 1.5, time * 2, 0)
		end
		return true
	end)
	moveCamera(CFrame.lookAt(center - direction * 10 + UP * 1, center), shakeTime, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	-- Portal schliesst sich in den letzten Sekunden
	task.delay(shakeTime - 0.8, function()
		if disc.Parent then
			animate(0.8, function(alpha: number)
				closeAmount = 1 - alpha
			end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
	return pause(shakeTime)
end

-- Duck-Enthuellung in der 3D-Szene ---------------------------------------------------------------------
local function revealDuck3D(theme: any, info: any, eggDef: any)
	local origin: Vector3 = scene.origin
	local rootHeight = 4
	local center = origin + UP * rootHeight
	local debrisAt = center + UP * 3
	local bright: Color3 = theme.bright or theme.accent

	flash(Color3.new(1, 1, 1), 0.16, 0.7)
	shockRing(Color3.new(1, 1, 1), 1, 10)
	shockRing(bright, 1.4, 5)
	scene.cam.shake = 0.9
	animate(1.1, function(alpha: number)
		scene.cam.shake = 0.9 * (1 - alpha)
	end)
	Sfx.play("rare", 1, 1)
	Sfx.play("hatch", 1, 1)
	if scene.egg then
		scene.egg.model:Destroy()
		scene.egg = nil
	end
	if scene.beam then
		scene.beam:Destroy()
		scene.beam = nil
	end
	-- Nach dem Knall soll die Ente in ihren echten Farben zu sehen sein
	local grading = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	tween(grading, 0.6, {TintColor = theme.tint:Lerp(Color3.new(1, 1, 1), 0.65), Saturation = 0.2})
	tween(Lighting, 0.6, {Ambient = rgb(150, 140, 150), OutdoorAmbient = rgb(150, 140, 150)})
	Fx.burst(debrisAt, bright, 90, "star")
	Fx.burst(debrisAt, Color3.new(1, 1, 1), 50, "sparkle")
	Fx.starBurst(debrisAt, bright, DuckData.get(info.duck).rarity)
	local rng = Random.new()
	for _ = 1, 26 do
		local direction = V(rng:NextNumber(-1, 1), rng:NextNumber(0.2, 1), rng:NextNumber(-1, 1)).Unit
		shard(debrisAt, rng:NextInteger(1, 3) == 1 and bright or eggDef.base, rng:NextNumber(0.5, 1.6), direction * rng:NextNumber(14, 44), rng:NextNumber(1.4, 2.6))
	end

	local direction: Vector3 = scene.direction
	local eye = origin - direction * 27 + UP * 2
	local elevation = math.rad(14)
	scene.cam.cf = CFrame.lookAt(eye, eye + direction * math.cos(elevation) + UP * math.sin(elevation))
	scene.cam.fov = 40
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	tween(bloom, 0.8, {Intensity = 0.35, Threshold = 1.2})

	local rig = DuckBuilder.build(info.duck, {shiny = info.shiny})
	rig.model.Parent = PlotView.visuals
	local pose = DuckBuilder.newPose()
	local root = CFrame.lookAt(center, V(eye.X, center.Y, eye.Z))
	DuckBuilder.setScale(rig, 0.1)
	DuckBuilder.place(rig, root, pose)
	scene.rig = rig

	animate(0.55, function(alpha: number)
		DuckBuilder.setScale(rig, 0.1 + 0.9 * alpha)
	end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local age = 0
	table.insert(scene.updaters, function(deltaTime: number)
		if not rig.model.Parent then
			return false
		end
		age += deltaTime
		local time = os.clock()
		local excited = math.max(0, 1 - age / 1.6)
		pose.bob = math.sin(time * 2) * 0.1 + math.abs(math.sin(time * 8)) * 0.5 * excited
		pose.wing = 0.3 + math.sin(time * 26) * 0.6 * excited + math.sin(time * 2) * 0.1
		pose.beak = math.abs(math.sin(time * 14)) * 0.5 * excited
		pose.tail = math.sin(time * 3) * 0.2
		pose.headYaw = math.sin(time * 1.3) * 0.2
		pose.spin = time
		DuckBuilder.place(rig, root * CFrame.Angles(0, excited * excited * 6.28, 0), pose)
		return true
	end)
end

-- Normale Enthuellung: Riss-Effekt am Ei ---------------------------------------------------------------
local function stageCrack(info: any, eggDef: any): boolean
	local origin: Vector3 = scene.origin
	local built = EggBuilder.build(eggDef, {scale = 1.5, cracks = true})
	built.model:PivotTo(CF(origin + UP * 0.35))
	built.model.Parent = PlotView.visuals
	scene.egg = built
	local center = origin + UP * 2.2
	local side = (scene.cam.cf.Position - origin) * V(1, 0, 1)
	local outward = side.Magnitude > 1 and side.Unit or -scene.direction
	moveCamera(CFrame.lookAt(center + outward * 12 + UP * 4.5, center), 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local shakeTime, elapsed, stage = 1.35, 0, 0
	table.insert(scene.updaters, function(deltaTime: number)
		if not built.model.Parent then
			return false
		end
		elapsed += deltaTime
		local progress = math.clamp(elapsed / shakeTime, 0, 1)
		local strength = 0.04 + progress * 0.22
		local time = os.clock()
		built.model:PivotTo(CF(origin + UP * 0.35) * CFrame.Angles(math.cos(time * 26) * strength, 0, math.sin(time * 33) * strength))
		local wanted = math.floor(progress * 3.2)
		if wanted > stage then
			stage = wanted
			EggBuilder.setCracks(built, math.min(stage, 3))
			Sfx.play("crack", 1 + stage * 0.08, 0.8)
			Fx.burst(center, eggDef.base, 10)
		end
		return true
	end)
	local ok = pause(shakeTime)
	if built.model.Parent then
		built.model:Destroy()
	end
	scene.egg = nil
	if ok then
		flash(Color3.new(1, 1, 1), 0.06, 0.4)
		Fx.burst(center, eggDef.base, 30, "star")
		local hatched = DuckData.get(info.duck)
		Fx.starBurst(center, eggDef.glow or eggDef.base, hatched and hatched.rarity or "Common")
		local rng = Random.new()
		for _ = 1, 10 do
			local away = V(rng:NextNumber(-1, 1), rng:NextNumber(0.4, 1), rng:NextNumber(-1, 1)).Unit
			shard(center, eggDef.base, rng:NextNumber(0.4, 0.9), away * rng:NextNumber(14, 26), 1.1)
		end
	end
	return ok
end

-- Sonnenkranz als Hintergrund der normalen Enthuellung ------------------------------------------------
local function sunburst(parent: Instance, color: Color3): (number) -> ()
	local frame = Kit.new("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = Color3.new(1, 1, 1), LightColor = Color3.new(1, 1, 1), LightDirection = V(0, 0, -1),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = parent,
	})
	local camera = Instance.new("Camera")
	camera.FieldOfView = 70
	camera.CFrame = CF(0, 0, 40)
	camera.Parent = frame
	frame.CurrentCamera = camera
	local length, count = 260, 16
	local width = length * math.tan(math.rad(5.5))
	for index = 1, count do
		local spin = CFrame.Angles(0, 0, index / count * math.pi * 2)
		for _, side in ipairs({-1, 1}) do
			local wedge = PartKit.wedge(frame, V(0.2, length, width), spin * CFrame.fromMatrix(
				V(side * width / 2, length / 2, 0), V(0, 0, -side), V(0, -1, 0), V(-side, 0, 0)
				), color:Lerp(Color3.new(1, 1, 1), 0.72))
			wedge.Transparency = 0.25
			wedge.CastShadow = false
		end
	end
	return function(angle: number)
		camera.CFrame = CF(0, 0, 40) * CFrame.Angles(0, 0, angle)
	end
end

-- Ergebniskarte im Stil einer Titeleinblendung -------------------------------------------------------
local function oddsFor(egg: any, duckId: string): number?
	for _, entry in ipairs(egg.drops) do
		if table.find(entry.ducks, duckId) then
			return entry.chance / #entry.ducks
		end
	end
	return nil
end

local function resultCard(info: any, egg: any, theme: any?)
	local def = DuckData.get(info.duck)
	local rarity = Rarities.get(def.rarity)
	local accent = theme and (theme.bright or theme.accent) or rarity.color
	local holder = Kit.frame({
		Name = "ResultCard", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(620, 158), ZIndex = 22, Parent = scene.ui,
	})
	Kit.scaled(holder)
	local body = Kit.new("Frame", {BackgroundColor3 = rgb(22, 12, 20), BackgroundTransparency = 0.08, Size = UDim2.fromScale(1, 1), ZIndex = 22, Parent = holder})
	Kit.corner(body, 20)
	Kit.stroke(body, accent, 2.5)
	local pop = Kit.new("UIScale", {Scale = 0.75, Parent = body})
	tween(pop, 0.32, {Scale = 1}, Enum.EasingStyle.Back)

	Kit.new("TextLabel", {
		BackgroundTransparency = 1, FontFace = CAPTION_FONT, Text = "—  " .. spaced(theme and theme.line or string.upper(rarity.label)) .. "  —", TextColor3 = accent, TextSize = 17,
		Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 22), ZIndex = 23, Parent = body,
	})
	local nameLabel = Kit.new("TextLabel", {
		BackgroundTransparency = 1, FontFace = TITLE_FONT, Text = (info.shiny and "✨ " or "") .. string.upper(def.name), TextColor3 = Color3.new(1, 1, 1), TextSize = 40,
		Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 52), ZIndex = 23, Parent = body,
	})
	if def.rarity == "Secret" then
		Kit.new("UIGradient", {Color = Rarities.SecretGradient, Parent = nameLabel})
	end
	if def.rarity == "Divine" then
		Kit.new("UIGradient", {Color = Rarities.DivineGradient, Parent = nameLabel})
	end
	Kit.new("Frame", {
		BackgroundColor3 = accent, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.new(0.7, 0, 0, 2), ZIndex = 23, Parent = body,
	})
	local odds = oddsFor(egg, info.duck)
	local oddsText = odds and ("1 ZU " .. Format.commas(math.max(1, math.floor(100 / odds + 0.5)))) or ""
	local sub = string.upper(rarity.label) .. " ENTE  •  " .. oddsText
	if not info.placed then
		sub ..= "  •  IM INVENTAR"
	end
	Kit.new("TextLabel", {
		BackgroundTransparency = 1, FontFace = CAPTION_FONT, Text = sub, TextColor3 = rgb(235, 225, 225), TextSize = 16,
		Position = UDim2.fromOffset(10, 104), Size = UDim2.new(1, -20, 0, 24), ZIndex = 23, Parent = body,
	})

	local function tag(text: string, color: Color3, x: UDim, anchor: number)
		local pill = Kit.new("TextLabel", {
			BackgroundColor3 = color, FontFace = TITLE_FONT, Text = text, TextColor3 = Color3.new(1, 1, 1), TextSize = 15,
			AnchorPoint = Vector2.new(anchor, 0.5), Position = UDim2.new(x.Scale, x.Offset, 0, 2), Size = UDim2.fromOffset(108, 30), Rotation = anchor == 1 and 5 or -5, ZIndex = 24, Parent = body,
		})
		Kit.round(pill)
		Kit.new("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = pill})
	end
	tag(string.upper(rarity.label), theme and theme.accent or accent, UDim.new(1, 14), 1)
	if info.isNew then
		tag("NEU!", rgb(70, 200, 110), UDim.new(0, -14), 0)
	end
	return holder
end

-- Enthuellung als Vollbild mit Strahlen (normale Enten und nach dem Ueberspringen) --------------------
-- Sterne fliegen aus der Bildmitte; ab Epic regnet es zusaetzlich Sterne im Hintergrund
local function uiStarBurst(parent: Instance, color: Color3, rarityName: string)
	local spec = (require(Root.Shared.Theme)).RarityFx[rarityName] or {stars = 12, rays = false}
	local count = math.clamp(math.floor(spec.stars * 0.6), 10, 90)
	local rng = Random.new()
	local palette = {color, Color3.new(1, 1, 1), rgb(255, 226, 120)}
	for _ = 1, count do
		local size = rng:NextNumber(18, 52)
		local star = Kit.new("TextLabel", {
			BackgroundTransparency = 1, Text = "★", FontFace = TITLE_FONT, TextSize = size, TextColor3 = palette[rng:NextInteger(1, #palette)],
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(size, size),
			Rotation = rng:NextNumber(0, 360), ZIndex = 3, Parent = parent,
		})
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(0.25, 0.75)
		local target = UDim2.fromScale(0.5 + math.cos(angle) * distance, 0.42 + math.sin(angle) * distance * 0.9)
		local duration = rng:NextNumber(0.9, 1.7)
		tween(star, duration, {Position = target, Rotation = star.Rotation + rng:NextNumber(-240, 240), TextTransparency = 1}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		task.delay(duration + 0.05, function()
			star:Destroy()
		end)
	end
	if spec.rays then
		local raining = true
		task.spawn(function()
			while raining and parent.Parent do
				local size = rng:NextNumber(14, 34)
				local star = Kit.new("TextLabel", {
					BackgroundTransparency = 1, Text = "★", FontFace = TITLE_FONT, TextSize = size, TextColor3 = palette[rng:NextInteger(1, #palette)],
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rng:NextNumber(0, 1), -0.05), Size = UDim2.fromOffset(size, size),
					TextTransparency = 0.15, ZIndex = 3, Parent = parent,
				})
				local fall = rng:NextNumber(2.2, 3.6)
				tween(star, fall, {Position = UDim2.fromScale(star.Position.X.Scale + rng:NextNumber(-0.1, 0.1), 1.05), Rotation = rng:NextNumber(-360, 360)}, Enum.EasingStyle.Linear)
				task.delay(fall, function()
					star:Destroy()
				end)
				task.wait(0.07)
			end
		end)
		task.delay(6, function()
			raining = false
		end)
	end
end

local function revealOverlay(info: any, egg: any, theme: any?)
	local def = DuckData.get(info.duck)
	local rarity = Rarities.get(def.rarity)
	local color = theme and theme.accent or (rarity.index == 1 and rgb(70, 180, 250) or rarity.color)
	local root = Kit.new("Frame", {BackgroundColor3 = color, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = scene.ui})
	Kit.new("UIGradient", {
		Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45), color:Lerp(Color3.new(0, 0, 0), 0.25)), Rotation = 90, Parent = root,
	})
	local spin = sunburst(root, color)
	local angle = 0
	table.insert(scene.updaters, function(deltaTime: number)
		if not root.Parent then
			return false
		end
		angle += deltaTime * 0.3
		spin(angle)
		return true
	end)

	local stage = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(520, 520), ZIndex = 4, Parent = scene.ui,
	})
	Kit.scaled(stage)
	local rim = Kit.duckView(info.duck, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.06, 1.06), yaw = -28, ZIndex = 4, Parent = stage,
	})
	rim.ImageColor3 = Color3.new(0, 0, 0)
	local duck = Kit.duckView(info.duck, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), yaw = -28, shiny = info.shiny, ZIndex = 5, Parent = stage,
	})
	duck.Ambient = Color3.fromRGB(215, 215, 225)
	local pop = Kit.new("UIScale", {Scale = 0.2, Parent = duck})
	local popRim = Kit.new("UIScale", {Scale = 0.2, Parent = rim})
	tween(pop, 0.45, {Scale = 1}, Enum.EasingStyle.Back)
	tween(popRim, 0.45, {Scale = 1}, Enum.EasingStyle.Back)

	local info2 = rarity.index >= 3 and "rare" or "hatch"
	Sfx.play(info2, 1, 0.9)
	if info.isNew then
		Sfx.play("sparkle", 1.1, 0.8)
	end
	shockRing(Color3.new(1, 1, 1), 0.8, 8)
	uiStarBurst(scene.ui, color, def.rarity)
	resultCard(info, egg, theme)
end

-- Ablauf -----------------------------------------------------------------------------------------------
local function frozenRoot(): BasePart?
	local character = LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function play(info: any)
	Camera = workspace.CurrentCamera
	local view = PlotView.mine()
	local eggDef = EggData.hatch(info.egg)
	if not eggDef then
		warn("[HatchDebug] Unbekannted Ei:", info.egg, "Ente:", info.duck)


		local fallbackByRarity = {
			Secret = "secret",
			Divine = "divine",
			Mythic = "mythic",
			Legendary = "legendary",
			Epic = "epic",
			Rare = "rare",
			Uncommon = "uncommon",
			Common = "basic",
			Exclusive = "secret",
		}


		local duckDef = DuckData.get(info.duck)
		local fallbackId = duckDef and fallbackByRarity[duckDef.rarity] or "basic"
		eggDef = EggData.hatch(fallbackId)
	end
	local def = DuckData.get(info.duck)
	if not view or not eggDef or not def then
		PlotView.releaseDuck(info.uid)
		return
	end
	local cinematic = Store.data.settings.hatchCam ~= false
	local theme = THEMES[def.rarity]
	local savedLighting = captureLighting()
	-- Die Szene uebernimmt das Licht; danach gilt wieder die aktuelle Stimmung (z. B. Event-Welt)
	local savedFov = Camera.FieldOfView
	local savedCameraType = Camera.CameraType
	local savedCameraCF = Camera.CFrame
	local hud = HatchScene.hud

	scene = {
		skip = false, updaters = {}, cam = {cf = Camera.CFrame, fov = Camera.FieldOfView, shake = 0}, cameraActive = false,
		folder = Instance.new("Folder"), ui = nil,
		origin = view.cf * V(info.x, 0, info.z),
	}
	local rootPart = frozenRoot()
	local previousAnchor = rootPart and rootPart.Anchored
	local hudEnabled = hud and hud.Enabled
	local clickEnabled = PlotView.clickEnabled
	local worldRestored = false
	local function restoreWorld()
		if worldRestored then return end
		worldRestored = true
		if scene.cameraActive then
			scene.cameraActive = false
			Camera.CameraType = savedCameraType
			Camera.CFrame = savedCameraCF
			Camera.FieldOfView = savedFov
			if rootPart and rootPart.Parent then rootPart.Anchored = previousAnchor == true end
		end
		restoreLighting(savedLighting, 0.3)
		LightMood.release(0.3)
	end
	scene.restoreWorld = restoreWorld
	scene.restoreControls = function()
		if hud and hud.Parent then hud.Enabled = hudEnabled == true end
		PlotView.clickEnabled = clickEnabled
	end
	LightMood.hold()
	-- Der Mond steigt hinter dem Hof auf, weg vom Weg zum Marktplatz
	local back = view.cf.LookVector * V(1, 0, 1)
	scene.direction = back.Magnitude > 0 and back.Unit or V(0, 0, -1)
	-- Die Kamera beim Mondaufgang bleibt innerhalb des Zauns, kurz vor dem Tor
	scene.moonEye = view.cf * V(-3, 7, view.half - 5)
	scene.folder.Name = "HatchScene"
	scene.folder.Parent = workspace
	scene.ui = Kit.frame({Name = "Scene", Size = UDim2.fromScale(1, 1), Parent = screen})

	Panels.close()
	Placement.cancel()
	PlotView.clickEnabled = false
	if hud then
		hud.Enabled = false
	end
	Sfx.duckMusic(true)

	local skipHolder = Kit.frame({
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(150, 46), ZIndex = 35, Parent = scene.ui,
	})
	Kit.scaled(skipHolder)
	local skipButton = Kit.button({
		Name = "Skip", Text = "Überspringen", Color = rgb(70, 66, 84), TextSize = 17, Size = UDim2.fromScale(1, 1), ZIndex = 35, Parent = skipHolder,
		OnClick = function()
			scene.skip = true
		end,
	})

	RunService:BindToRenderStep("BreedHatchScene", Enum.RenderPriority.Camera.Value + 1, function(deltaTime: number)
		for index = #scene.updaters, 1, -1 do
			if scene.updaters[index](deltaTime) == false then
				table.remove(scene.updaters, index)
			end
		end
		if scene.cameraActive then
			local cam = scene.cam
			local shake = cam.shake
			Camera.CFrame = cam.cf * CF((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
			Camera.FieldOfView = cam.fov
		end
	end)

	local function takeCamera()
		scene.cameraActive = true
		Camera.CameraType = Enum.CameraType.Scriptable
		if rootPart then
			rootPart.Anchored = true
		end
	end

	local finishedIn3D = false
	local replacementTier = def.rarity == "Epic"
	local ok = not replacementTier and stageRoll(info, eggDef, theme and cinematic and theme or nil)
	if info.duck == "alien" and cinematic then
		takeCamera()
		finishedIn3D = require(script.Parent.AlienArrival)(scene, info)
		scene.cam.shake = 0
		if finishedIn3D then resultCard(info, eggDef, nil) end
	elseif ok and cinematic then
		takeCamera()
		if theme and theme.exclusive then
			-- Exclusive: eigener Film (Amethyst-Riss), Spieler steht abseits der Szene
			if rootPart then
				local right = scene.direction:Cross(UP).Unit
				local stand = scene.origin + right * 34
				rootPart.CFrame = CFrame.lookAt(V(stand.X, Config.GROUND_Y + 3, stand.Z), scene.origin + UP * 3)
			end
			local reached = stageExclusive(theme, info, eggDef)
			if reached then
				revealDuck3D(theme, info, eggDef)
				resultCard(info, eggDef, theme)
				finishedIn3D = true
			end
		elseif theme then
			if rootPart and theme.moon then
				local right = scene.direction:Cross(UP).Unit
				local stand = scene.moonEye + scene.direction * 9 + right * 3.4
				rootPart.CFrame = CFrame.lookAt(V(stand.X, Config.GROUND_Y + 3, stand.Z), scene.moonEye + scene.direction * 60)
			end
			local short = not theme.moon
			local reached = true
			if theme.moon then
				reached = stageMoon(theme)
			else
				tintWorld(theme, 0.6)
			end
			if rootPart and reached then
				local right = scene.direction:Cross(UP).Unit
				rootPart.CFrame = CFrame.lookAt(scene.origin + right * 10 + UP * 3, scene.origin + UP * 3)
			end
			reached = reached and stageRitual(theme, short)
			reached = reached and stageAwaken(theme, info, eggDef, short)
			if reached then
				if theme.moon then
					revealDuck3D(theme, info, eggDef)
					resultCard(info, eggDef, theme)
					finishedIn3D = true
				else
					if scene.egg then
						scene.egg.model:Destroy()
						scene.egg = nil
					end
					flash(Color3.new(1, 1, 1), 0.1, 0.5)
				end
			end
		else
			stageCrack(info, eggDef)
		end
	end

	if not finishedIn3D then
		if scene.egg then
			scene.egg.model:Destroy()
			scene.egg = nil
		end
		if replacementTier then
			if scene.cameraActive then
				scene.folder:Destroy()
				restoreWorld()
			end
			local portrait = Kit.duckView(info.duck, {AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.4), Size = UDim2.fromScale(0.55,0.53), yaw = -28, shiny = info.shiny, ZIndex = 4, Parent = scene.ui})
			resultCard(info, eggDef, nil)
		else
			revealOverlay(info, eggDef, theme)
		end
	end

	-- Ergebnis zeigen, bis es weggeklickt wird oder die Zeit abgelaufen ist
	scene.skip = false
	skipButton.setText("Weiter")
	skipButton.setColor(rgb(72, 190, 104))
	pause(finishedIn3D and 4.5 or 3)

	-- Aufraeumen
	RunService:UnbindFromRenderStep("BreedHatchScene")
	local cover = Kit.new("Frame", {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50, Parent = screen})
	tween(cover, 0.22, {BackgroundTransparency = 0})
	task.wait(0.24)
	scene.rays = nil
	scene.folder:Destroy()
	scene.ui:Destroy()
	if scene.rig then
		scene.rig.model:Destroy()
	end
	if scene.egg then
		scene.egg.model:Destroy()
	end
	restoreWorld()
	scene.restoreControls()
	Sfx.duckMusic(false)
	PlotView.releaseDuck(info.uid)
	tween(cover, 0.35, {BackgroundTransparency = 1}).Completed:Once(function()
		cover:Destroy()
	end)
	scene = nil
end

local function runQueue()
	running = true
	while #queue > 0 do
		local info = table.remove(queue, 1)
		local ok, err = pcall(play, info)
		if not ok then
			warn("[BreedADuck] Hatch-Szene: " .. tostring(err))
			RunService:UnbindFromRenderStep("BreedHatchScene")
			if scene then
				if scene.restoreWorld then scene.restoreWorld() end
				if scene.restoreControls then scene.restoreControls() end
				scene.folder:Destroy()
				if scene.ui then
					scene.ui:Destroy()
				end
				scene = nil
			end
			Sfx.duckMusic(false)
			PlotView.releaseDuck(info.uid)
		end
	end
	running = false
end

function HatchScene.enqueue(info: any)
	table.insert(queue, info)
	if not running then
		task.spawn(runQueue)
	end
end

function HatchScene.init()
	if screen and screen.Parent then return end
	screen = Kit.new("ScreenGui", {
		Name = "BreedADuckHatch", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
end

return HatchScene