-- Candy-Event-Oberflaeche (Rosa, Lila, Hellblau):
--   CandyEvent    Event-Zentrale mit Countdown, Infos und Wegen zu Rad, Belohnungen und Shop
--   LuckyWheel    Gluecksrad mit sichtbaren Chancen (Ergebnis kommt vom Server)
--   CandyProgress Candy-Enten-Belohnungen (1, 5, 10, 25, 50) mit Fortschrittsbalken
--   Banner        "CANDY EVENT! 4:59 Minuten verbleibend!" oben im HUD, solange das Event laeuft
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local CandyData = require(Shared.CandyData)
local EventData = require(Shared.EventData)
local Rewards = require(Shared.Rewards)
local Format = require(Shared.Format)
local PartKit = require(Root.Build.PartKit)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)
local HudExtras = require(script.Parent.HudExtras)

local CandyPanels = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb
local CANDY = {C.candy, C.candyLilac, C.candySky}
local DEEP = rgb(150, 50, 140)

local function active(): boolean
	return EventData.active() == CandyData.EVENT_ID
end

local function timeLeft(): number
	return math.max(0, (Root:GetAttribute("EventEnds") or 0) - workspace:GetServerTimeNow())
end

local function minutesText(seconds: number): string
	return ShopKit.time(seconds) .. (seconds >= 60 and " Minuten verbleibend!" or " Sekunden verbleibend!")
end

-- Candy-Hintergrund: Verlauf, Funkeln und schwebende Suessigkeiten
local function candyBackground(parent: GuiObject, radius: number?): Frame
	local back = Kit.new("Frame", {Name = "CandyBack", BackgroundColor3 = UI.White, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = parent})
	Kit.corner(back, radius or 18)
	ShopKit.gradient(back, {rgb(255, 196, 228), rgb(222, 196, 255), rgb(190, 232, 255)}, 135)
	ShopKit.sparkles(back, {UI.White, C.candy, C.candySky, rgb(255, 236, 120)}, 22)
	for index, spec in ipairs({{"candy", 0.06, 0.12, 60}, {"lollipop", 0.9, 0.1, 70}, {"candy", 0.94, 0.72, 54}, {"lollipop", 0.04, 0.78, 64}}) do
		local icon = Kit.icon(spec[1], {Size = UDim2.fromOffset(spec[4], spec[4]), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spec[2], spec[3]), Parent = back})
		icon.ImageTransparency = 0.25
		ShopKit.bob(icon, 0.08, 1.5 + index * 0.3)
	end
	return back
end

-- Event-Zentrale ------------------------------------------------------------------------------
local function initEvent()
	local panel = Panels.create("CandyEvent", "Candy-Event", C.candy)
	local back = candyBackground(panel.content)
	local title = Kit.title({
		Text = "CANDY EVENT!", TextSize = 56, FontFace = Theme.Font.Display, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 64), Parent = back,
	})
	Kit.stroke(title, DEEP, 4, 0)
	ShopKit.shimmer(ShopKit.gradient(title, {UI.White, rgb(255, 200, 236), UI.White, rgb(200, 236, 255), UI.White}, 0), 0.4)
	local countdown = Kit.title({
		Text = "", TextSize = 26, FontFace = Theme.Font.Display, TextColor3 = DEEP, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 34), Parent = back,
	})
	local info = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 0.15, Position = UDim2.fromOffset(110, 116), Size = UDim2.new(1, -220, 0, 156), Parent = back})
	Kit.corner(info, 18)
	Kit.stroke(info, C.candy, 2, 0.3)
	Kit.pad(info, 10, 14, 10, 14)
	Kit.list(info, false, 4)
	for order, line in ipairs({
		{"egg", "Brüte Eier aus: " .. math.floor(CandyData.DUCK_CHANCE * 100) .. " % Chance auf eine Candy Duck (nur im Event)!"},
		{"candy", "Candy regnet auf deinen Hof – lauf hin und sammle es ein."},
		{"wheel", "Glücksrad: 1x gratis pro Event, danach " .. CandyData.SPIN_COST .. " Candy pro Dreh."},
		{"lollipop", "Candy-Enten bringen Belohnungen bei 1, 5, 10, 25 und 50."},
	}) do
		local row = Kit.frame({Size = UDim2.new(1, 0, 0, 32), LayoutOrder = order, Parent = info})
		Kit.icon(line[1], {Size = UDim2.fromOffset(32, 32), Parent = row})
		Kit.title({Text = line[2], TextSize = 15, TextWrapped = true, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -40, 1, 0), Parent = row})
	end
	local stats = Kit.frame({Position = UDim2.fromOffset(0, 282), Size = UDim2.new(1, 0, 0, 40), Parent = back})
	Kit.list(stats, true, 14, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local _, candyLabel = ShopKit.amountRow(stats, "candy", 0, {Height = 36, TextSize = 24, TextColor3 = DEEP, LayoutOrder = 1})
	local ducks = Kit.title({Text = "", TextSize = 20, TextColor3 = DEEP, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), LayoutOrder = 2, Parent = stats})
	local spins = Kit.title({Text = "", TextSize = 20, TextColor3 = DEEP, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), LayoutOrder = 3, Parent = stats})
	local buttons = Kit.frame({Position = UDim2.fromOffset(60, 332), Size = UDim2.new(1, -120, 0, 140), Parent = back})
	Kit.grid(buttons, Vector2.new(354, 64), 10)
	local wheelButton = Kit.button({Name = "OpenWheel", Text = "Glücksrad", Color = C.candyLilac, TextSize = 22, Size = UDim2.fromScale(1, 1), LayoutOrder = 1, Parent = buttons,
		OnClick = function()
			Panels.open("LuckyWheel")
		end})
	Kit.button({Name = "OpenProgress", Text = "Candy-Belohnungen", Color = C.candy, TextSize = 22, Size = UDim2.fromScale(1, 1), LayoutOrder = 2, Parent = buttons,
		OnClick = function()
			Panels.open("CandyProgress")
		end})
	local eggButton = Kit.button({Name = "OpenCandyEgg", Text = "Candy-Entenei kaufen", Color = C.candySky, TextSize = 22, Size = UDim2.fromScale(1, 1), LayoutOrder = 3, Parent = buttons,
		OnClick = function()
			Panels.open("EggShop", {tab = "coins", egg = "candy_duck"})
		end})
	Kit.button({Name = "OpenEventShop", Text = "Event-Shop", Color = rgb(255, 150, 90), TextSize = 22, Size = UDim2.fromScale(1, 1), LayoutOrder = 4, Parent = buttons,
		OnClick = function()
			Panels.open("Shop", "event")
		end})

	local function refresh()
		local data = Store.data
		local state = data.candyEvent or {}
		local on = active()
		if on then
			countdown.Text = minutesText(timeLeft())
		else
			local nextAt = Root:GetAttribute("NextEvent")
			local wait = type(nextAt) == "number" and nextAt - workspace:GetServerTimeNow() or 0
			countdown.Text = wait > 0 and ("Gerade kein Candy-Event · nächstes Server-Event in " .. ShopKit.time(wait)) or "Gerade kein Candy-Event – es kommt bald wieder!"
		end
		candyLabel.Text = Format.commas(data.candy or 0) .. " Candy"
		ducks.Text = "·  " .. (state.hatched or 0) .. " Candy-Enten"
		local free = on and (state.freeSpins or 0) > 0
		spins.Text = free and "·  Gratis-Dreh bereit!" or ""
		wheelButton.setText(free and "Glücksrad (gratis!)" or "Glücksrad")
		eggButton.setEnabled(on)
	end
	panel.onOpen = refresh
	return refresh
end

-- Gluecksrad ------------------------------------------------------------------------------------
-- Dreieck aus zwei Keilen zwischen drei Punkten (klassisches Verfahren)
local function triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, color: Color3, thickness: number)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local function wedge(size: Vector3, cf: CFrame)
		local part = PartKit.wedge(parent, size, cf, color, "SmoothPlastic")
		part.CastShadow = false
		return part
	end
	wedge(Vector3.new(thickness, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back))
	wedge(Vector3.new(thickness, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back))
end

local RADIUS = 10

local function buildWheel(): (Model, {BasePart})
	local model = Instance.new("Model")
	model.Name = "Wheel"
	local count = #CandyData.Wheel
	for index, segment in ipairs(CandyData.Wheel) do
		local a0 = math.rad((index - 1) * 360 / count)
		local a1 = math.rad(index * 360 / count)
		-- Bildschirm-Rechts entspricht hier Welt -X (Kamera schaut entlang +Z)
		local p0 = Vector3.new(-math.sin(a0) * RADIUS, math.cos(a0) * RADIUS, 0)
		local p1 = Vector3.new(-math.sin(a1) * RADIUS, math.cos(a1) * RADIUS, 0)
		triangle(model, Vector3.zero, p0, p1, segment.color, 0.6)
		local divider = PartKit.base(Vector3.new(0.25, RADIUS, 0.8), UI.White, "SmoothPlastic")
		divider.CFrame = CFrame.Angles(0, 0, a0) * CFrame.new(0, RADIUS / 2, -0.1)
		divider.Parent = model
		local peg = PartKit.ellipsoid(Vector3.new(0.62, 0.62, 0.62), UI.White, "SmoothPlastic")
		peg.CFrame = CFrame.Angles(0, 0, a0) * CFrame.new(0, RADIUS - 0.55, -0.6)
		peg.Parent = model
	end
	local lights = {}
	for index = 0, 31 do
		local a = index / 32 * math.pi * 2
		local rim = PartKit.base(Vector3.new(2.1, 0.9, 1.2), Theme.World.Gold, "Metal")
		rim.CFrame = CFrame.Angles(0, 0, a) * CFrame.new(0, RADIUS + 0.35, 0)
		rim.Parent = model
		if index % 2 == 0 then
			local bulb = PartKit.ellipsoid(Vector3.new(0.7, 0.7, 0.7), UI.White, "Neon")
			bulb.CFrame = CFrame.Angles(0, 0, a) * CFrame.new(0, RADIUS + 0.35, -0.6)
			bulb.Parent = model
			table.insert(lights, bulb)
		end
	end
	local hub = PartKit.base(Vector3.new(1.4, 3.2, 3.2), UI.White, "SmoothPlastic")
	hub.Shape = Enum.PartType.Cylinder
	hub.CFrame = CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, 0)
	hub.Parent = model
	local cap = PartKit.base(Vector3.new(1.6, 1.8, 1.8), C.candy, "SmoothPlastic")
	cap.Shape = Enum.PartType.Cylinder
	cap.CFrame = CFrame.Angles(0, math.rad(90), 0)
	cap.Parent = model
	model.WorldPivot = CFrame.identity
	return model, lights
end

-- Easing fuer das Glücksrad
local function easeOutQuad(t: number): number
	return 1 - (1 - t) ^ 2
end

local function easeInOutSine(t: number): number
	return -(math.cos(math.pi * t) - 1) / 2
end

-- Anlauf (ACCEL s beschleunigen) und langes Ausrollen (DECEL s); die Geschwindigkeit bleibt stetig
local ACCEL, DECEL = 0.35, 4.3
local SPIN_SHARE = (2 * ACCEL / DECEL) / (1 + 2 * ACCEL / DECEL)
local function spinEase(t: number): number
	local time = t * (ACCEL + DECEL)
	if time <= ACCEL then
		local u = time / ACCEL
		return SPIN_SHARE * u * u
	end
	local u = (time - ACCEL) / DECEL
	return SPIN_SHARE + (1 - SPIN_SHARE) * (1 - (1 - u) ^ 4)
end

local HALO_COLOR = rgb(255, 244, 196)

local function initWheel()
	local panel = Panels.create("LuckyWheel", "Glücksrad", C.candyLilac)
	local content = panel.content
	local back = candyBackground(content)
	local count = #CandyData.Wheel
	local segmentAngle = 360 / count
	local centerX, centerY = 16 + 223, 22 + 223

	-- Leuchtkranz hinter dem Rad: pulsiert bei jedem Stift und leuchtet beim Gewinn in der Feldfarbe
	local halo = {}
	for i, spec in ipairs({{484, 0.9}, {468, 0.8}, {452, 0.7}}) do
		local ring = Kit.new("Frame", {
			Name = "Halo" .. i, BackgroundColor3 = HALO_COLOR, BackgroundTransparency = spec[2], BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(centerX, centerY), Size = UDim2.fromOffset(spec[1], spec[1]), Parent = back,
		})
		Kit.round(ring)
		halo[i] = {frame = ring, base = spec[2]}
	end

	-- Rad in 3D, Beschriftung als mitdrehende 2D-Ebene
	local holder = Kit.frame({Name = "WheelHolder", Position = UDim2.fromOffset(16, 22), Size = UDim2.fromOffset(446, 446), Parent = back})
	local viewport = Kit.new("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = rgb(230, 230, 236), LightColor = rgb(255, 255, 255), LightDirection = Vector3.new(0, -0.3, 1),
		Size = UDim2.fromScale(1, 1), Parent = holder,
	})
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local span = (RADIUS + 1.3) / math.tan(math.rad(10))
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, -span), Vector3.zero)
	local wheel, lights = buildWheel()
	wheel.Parent = viewport
	local overlay = Kit.frame({Name = "Labels", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = holder})
	local pixelsPerStud = 223 / (RADIUS + 1.3)
	local labels = {}
	for index, segment in ipairs(CandyData.Wheel) do
		local spoke = Kit.frame({AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = (index - 0.5) * segmentAngle, Parent = overlay})
		local label = Kit.title({
			Text = segment.label, TextSize = 16, FontFace = Theme.Font.Display, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -RADIUS * 0.64 * pixelsPerStud), Size = UDim2.fromOffset(110, 24), Parent = spoke,
		})
		local stroke = Kit.stroke(label, Theme.darken(segment.color, 0.55), 2.5, 0)
		labels[index] = {label = label, stroke = stroke, scale = Kit.new("UIScale", {Parent = label})}
	end
	-- Zeiger oben: wippt bei jedem Stift, der unter ihm durchlaeuft
	local pointer = Kit.new("Frame", {
		Name = "Pointer", BackgroundColor3 = rgb(240, 60, 90), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(32, 32), Rotation = 45, ZIndex = 4, Parent = holder,
	})
	Kit.corner(pointer, 5)
	Kit.stroke(pointer, UI.White, 3, 0)
	local pointerCap = Kit.new("Frame", {BackgroundColor3 = rgb(240, 60, 90), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(36, 22), ZIndex = 5, Parent = holder})
	Kit.corner(pointerCap, 10)
	Kit.stroke(pointerCap, UI.White, 3, 0)
	-- Grosse Schrift fuer Haupt-Gewinne
	local cheer = Kit.outlined({
		Text = "", TextSize = 58, FontFace = Theme.Font.Display, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 76), ZIndex = 8, Visible = false, Parent = holder,
	}, 4)
	cheer.TextColor3 = rgb(255, 228, 80)
	local cheerScale = Kit.new("UIScale", {Parent = cheer})

	-- Rechte Seite: Chancen, Dreh-Knopf, Ergebnis
	local side = Kit.frame({Position = UDim2.fromOffset(478, 12), Size = UDim2.new(1, -490, 1, -24), Parent = back})
	local oddsCard = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 0.1, Size = UDim2.new(1, 0, 0, 270), Parent = side})
	Kit.corner(oddsCard, 16)
	Kit.stroke(oddsCard, C.candyLilac, 2, 0.2)
	Kit.pad(oddsCard, 8, 12, 8, 12)
	Kit.list(oddsCard, false, 2)
	Kit.title({Text = "Gewinnchancen", TextSize = 18, TextColor3 = DEEP, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 0, Parent = oddsCard})
	for index, segment in ipairs(CandyData.Wheel) do
		local row = Kit.frame({Size = UDim2.new(1, 0, 0, 27), LayoutOrder = index, Parent = oddsCard})
		local swatch = Kit.new("Frame", {BackgroundColor3 = segment.color, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(18, 18), Parent = row})
		Kit.corner(swatch, 5)
		Kit.stroke(swatch, Theme.darken(segment.color, 0.4), 1.5, 0)
		Kit.title({Text = segment.label, TextSize = 15, Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -96, 1, 0), Parent = row})
		Kit.title({Text = Format.percent(CandyData.chance(index)), TextSize = 15, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 70, 1, 0), Parent = row})
	end
	local costLabel = Kit.title({Text = "", TextSize = 15, TextColor3 = DEEP, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 278), Size = UDim2.new(1, 0, 0, 40), Parent = side})
	local result = Kit.new("Frame", {Name = "Result", BackgroundColor3 = UI.White, Position = UDim2.fromOffset(0, 322), Size = UDim2.new(1, 0, 0, 74), Visible = false, Parent = side})
	Kit.corner(result, 16)
	ShopKit.gradient(result, {rgb(255, 250, 200), rgb(255, 214, 90)}, 90)
	Kit.stroke(result, rgb(220, 150, 20), 2, 0)
	local resultScale = Kit.new("UIScale", {Parent = result})
	local resultTitle = Kit.title({Text = "", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 24), Parent = result})
	local resultChips: Frame? = nil

	local spinning = false
	local ready = false
	local angle = 0
	local speed = 0
	local chase = 0
	local lightMode = "idle"
	local winColor = UI.White
	local winUntil = 0
	local lastTick = 0
	local lastBoundary = 0

	-- Ein Stift laeuft unter dem Zeiger durch: Tick, Zeiger wippt, Kranz zuckt
	local function setAngle(value: number)
		angle = value
		wheel:PivotTo(CFrame.Angles(0, 0, math.rad(angle)))
		overlay.Rotation = angle
		local boundary = math.floor(angle / segmentAngle)
		if boundary == lastBoundary then
			return
		end
		lastBoundary = boundary
		local fast = math.clamp(math.abs(speed) / 900, 0, 1)
		local now = os.clock()
		if now - lastTick > 0.035 then
			lastTick = now
			Sfx.play("tok", 1.04 + fast * 0.3 + math.random() * 0.05, 0.55 + (1 - fast) * 0.5)
		end
		pointer.Rotation = 45 - (8 + fast * 18)
		TweenService:Create(pointer, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Rotation = 45}):Play()
		for _, ring in ipairs(halo) do
			ring.frame.BackgroundTransparency = math.max(0, ring.base - 0.14)
			TweenService:Create(ring.frame, TweenInfo.new(0.22), {BackgroundTransparency = ring.base}):Play()
		end
	end

	local function tweenAngle(duration: number, goal: number, ease: (number) -> number)
		local from = angle
		local began = os.clock()
		local last = began
		while true do
			local now = os.clock()
			local t = math.clamp((now - began) / duration, 0, 1)
			local value = from + (goal - from) * ease(t)
			speed = (value - angle) / math.max(now - last, 1 / 240)
			last = now
			setAngle(value)
			if t >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		speed = 0
	end

	-- Ausholen, Drehen, kurz ueber das Ziel hinaus und einrasten. Das Ergebnis steht vorher fest (Server).
	local function spinTo(index: number)
		local center = (index - 0.5) * segmentAngle
		local offset = (math.random() - 0.5) * segmentAngle * 0.5
		local goal = -center + offset
		Sfx.play("swish", 0.78, 0.6)
		tweenAngle(0.32, angle - segmentAngle * 0.3, easeOutQuad)
		local finish = goal + 360 * math.ceil((angle - goal) / 360) + 360 * 6
		Sfx.play("swish", 1.18, 0.9)
		lightMode = "spin"
		tweenAngle(ACCEL + DECEL, finish + segmentAngle * 0.1, spinEase)
		tweenAngle(0.42, finish, easeInOutSine)
	end

	local function shake()
		local origin = holder.Position
		for _ = 1, 9 do
			holder.Position = origin + UDim2.fromOffset(math.random(-6, 6), math.random(-6, 6))
			task.wait(0.03)
		end
		holder.Position = origin
	end

	local function reveal(index: number)
		local segment = CandyData.Wheel[index]
		local big = segment.id == "jackpot" or segment.id == "gold500" or segment.id == "decor"
		winColor = segment.color
		lightMode = "win"
		winUntil = os.clock() + (big and 2.8 or 1.6)
		for i, entry in ipairs(labels) do
			entry.label.TextTransparency = i == index and 0 or 0.55
			entry.stroke.Transparency = i == index and 0 or 0.55
		end
		local pop = labels[index].scale
		pop.Scale = 1.8
		TweenService:Create(pop, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1.35}):Play()
		for _, ring in ipairs(halo) do
			ring.frame.BackgroundColor3 = winColor:Lerp(UI.White, 0.35)
			ring.frame.BackgroundTransparency = math.max(0, ring.base - 0.35)
			TweenService:Create(ring.frame, TweenInfo.new(1.6), {BackgroundTransparency = ring.base, BackgroundColor3 = HALO_COLOR}):Play()
		end
		-- Kleine aufsteigende Melodie, bei Haupt-Gewinnen laenger
		local notes = big and {3, 4, 5, 7, 8} or {3, 5, 7}
		for n, note in ipairs(notes) do
			task.delay((n - 1) * 0.085, Sfx.play, "ding", Sfx.note(note), 0.9)
		end
		Sfx.ui("claim")
		result.Visible = true
		resultTitle.Text = segment.id == "jackpot" and "JACKPOT! Du gewinnst:" or "Gewonnen:"
		if resultChips then
			resultChips:Destroy()
		end
		resultChips = ShopKit.rewardChips(result, segment.reward, {Height = 34, TextSize = 16, Align = Enum.HorizontalAlignment.Center, Position = UDim2.fromOffset(6, 32), Size = UDim2.new(1, -12, 0, 34)})
		resultScale.Scale = 0.4
		TweenService:Create(resultScale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
		if big then
			Sfx.play("rare", 1.1, 0.9)
			ShopKit.confetti(back, nil, 90)
			cheer.Text = segment.id == "jackpot" and "JACKPOT!" or "SUPER!"
			cheer.Visible = true
			cheerScale.Scale = 0.3
			TweenService:Create(cheerScale, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
			task.delay(1.9, function()
				cheer.Visible = false
			end)
			task.spawn(shake)
		else
			ShopKit.confetti(back, {winColor, UI.White, rgb(255, 236, 120)}, 26)
		end
	end

	local refresh: () -> ()
	local spinButton
	spinButton = Kit.button({
		Name = "Spin", Text = "Drehen!", Color = C.candy, TextSize = 24, Size = UDim2.new(1, 0, 0, 64), Position = UDim2.new(0, 0, 1, -66), Parent = side,
		OnClick = function()
			if spinning then
				return
			end
			spinning = true
			ready = false
			spinButton.setEnabled(false)
			spinButton.setText("Viel Glück …")
			result.Visible = false
			cheer.Visible = false
			for _, entry in ipairs(labels) do
				entry.label.TextTransparency = 0
				entry.stroke.Transparency = 0
				entry.scale.Scale = 1
			end
			-- HUD-Zahlen anhalten, damit der Gewinn erst nach dem Stopp hochzaehlt
			HudExtras.hold(12)
			local response = Store.call("SpinWheel")
			if not response.ok or type(response.index) ~= "number" then
				HudExtras.release()
				spinning = false
				refresh()
				return
			end
			spinTo(response.index)
			reveal(response.index)
			task.wait(0.6)
			HudExtras.release()
			spinning = false
			refresh()
		end,
	})
	local buttonScale = Kit.new("UIScale", {Parent = spinButton.Instance})

	-- Lauflicht (Tempo folgt dem Rad), Gewinn-Blinken und pulsierender Knopf
	RunService.RenderStepped:Connect(function(deltaTime: number)
		if not panel.root.Visible then
			return
		end
		local now = os.clock()
		if lightMode == "win" and now < winUntil then
			local on = math.floor(now * 8) % 2 == 0
			for i, bulb in ipairs(lights) do
				bulb.Color = ((i % 2 == 0) == on) and winColor or rgb(255, 250, 232)
			end
		else
			if lightMode == "win" then
				lightMode = spinning and "spin" or "idle"
			end
			chase += deltaTime * (lightMode == "spin" and (4 + math.abs(speed) / 40) or 3)
			local head = math.floor(chase) % #lights
			local half = #lights // 2
			for i, bulb in ipairs(lights) do
				local d = (i - 1 - head) % half
				bulb.Color = d == 0 and rgb(255, 206, 50) or (d == 1 and rgb(255, 232, 140) or rgb(255, 250, 235))
			end
		end
		buttonScale.Scale = (ready and not spinning) and (1 + math.sin(now * 4.2) * 0.035) or 1
	end)

	refresh = function()
		local data = Store.data
		local state = data.candyEvent or {}
		local on = active()
		local free = on and (state.freeSpins or 0) > 0
		if not spinning then
			if not on then
				spinButton.setText("Nur im Candy-Event")
				spinButton.setEnabled(false)
				ready = false
			elseif free then
				spinButton.setText("Gratis drehen!")
				spinButton.setEnabled(true)
				ready = true
			else
				local can = (data.candy or 0) >= CandyData.SPIN_COST
				spinButton.setText("Drehen (" .. CandyData.SPIN_COST .. " Candy)")
				spinButton.setEnabled(can)
				ready = can
			end
		end
		costLabel.Text = on and ("Du hast " .. Format.commas(data.candy or 0) .. " Candy · noch " .. ShopKit.time(timeLeft()))
			or "Das Rad dreht sich nur während des Candy-Events."
	end
	CandyPanels.refreshWheel = refresh
	panel.onOpen = function()
		result.Visible = false
		cheer.Visible = false
		refresh()
	end
	return refresh
end

-- Candy-Enten-Belohnungen -------------------------------------------------------------------
local function initProgress()
	local panel = Panels.create("CandyProgress", "Candy-Belohnungen", C.candy)
	local back = candyBackground(panel.content)
	Kit.duckView("candy", {Size = UDim2.fromOffset(110, 96), Position = UDim2.fromOffset(12, 6), Parent = back})
	local count = Kit.title({Text = "", TextSize = 28, FontFace = Theme.Font.Display, TextColor3 = DEEP, Position = UDim2.fromOffset(130, 14), Size = UDim2.new(1, -440, 0, 36), Parent = back})
	local nextLabel = Kit.title({Text = "", TextSize = 17, TextColor3 = UI.Ink, Position = UDim2.fromOffset(130, 52), Size = UDim2.new(1, -440, 0, 24), Parent = back})
	local titleButton = Kit.button({
		Name = "TitleToggle", Text = "", Color = C.candyLilac, TextSize = 16, Size = UDim2.fromOffset(280, 50),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 24), Parent = back,
		OnClick = function()
			local data = Store.data
			if not data.titles or not data.titles.candylegend then
				return
			end
			Store.call("SetTitle", data.title == "candylegend" and "" or "candylegend")
		end,
	})

	-- Fortschrittsbalken mit fuenf Stufen (gleichmaessig verteilt)
	local track = Kit.frame({Position = UDim2.fromOffset(40, 112), Size = UDim2.new(1, -80, 0, 40), Parent = back})
	local bar = Kit.bar({Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0.5, -8), Color = C.candy, Back = UI.White, Parent = track})
	local nodes = {}
	local milestones = CandyData.Milestones
	for index, milestone in ipairs(milestones) do
		local node = Kit.new("TextLabel", {
			BackgroundColor3 = UI.White, Text = tostring(milestone.goal), FontFace = Theme.Font.Display, TextSize = 16, TextColor3 = DEEP,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(index / #milestones, 0.5), Size = UDim2.fromOffset(40, 40), ZIndex = 3, Parent = track,
		})
		Kit.round(node)
		Kit.stroke(node, C.candy, 3, 0)
		nodes[index] = node
	end

	local cards = Kit.frame({Position = UDim2.fromOffset(10, 166), Size = UDim2.new(1, -20, 0, 314), Parent = back})
	Kit.list(cards, true, 10, Enum.HorizontalAlignment.Center)
	local states = {}
	for index, milestone in ipairs(milestones) do
		local card = Kit.new("Frame", {Name = "Milestone" .. milestone.goal, BackgroundColor3 = UI.White, BackgroundTransparency = 0.05, Size = UDim2.fromOffset(158, 312), LayoutOrder = index, Parent = cards})
		Kit.corner(card, 16)
		local stroke = Kit.stroke(card, C.candy, 2, 0.2)
		local goal = Kit.title({
			Text = tostring(milestone.goal), TextSize = 34, FontFace = Theme.Font.Display, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 40), Parent = card,
		})
		Kit.stroke(goal, DEEP, 3, 0)
		Kit.title({Text = milestone.goal == 1 and "Candy-Ente" or "Candy-Enten", TextSize = 13, TextColor3 = DEEP, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), Parent = card})
		Kit.title({Text = milestone.name, TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 60), Size = UDim2.new(1, -12, 0, 38), Parent = card})
		local reward = milestone.reward
		local preview = Kit.frame({Position = UDim2.fromOffset(14, 98), Size = UDim2.new(1, -28, 0, 96), Parent = card})
		if reward.duck then
			ShopKit.spin(Kit.duckView(reward.duck, {Parent = preview}), 0.7)
		elseif reward.egg then
			Kit.eggView(require(Shared.EggData).hatch(reward.egg), {Parent = preview})
		elseif reward.decor then
			ShopKit.decorView(reward.decor, {Parent = preview})
		else
			Kit.icon(reward.gold and "gold" or "gift", {Parent = preview})
		end
		ShopKit.rewardChips(card, reward, {Vertical = true, Height = 26, TextSize = 12, Gap = 4, Align = Enum.HorizontalAlignment.Center, Position = UDim2.fromOffset(4, 200), Size = UDim2.new(1, -8, 0, 64)})
		local state = Kit.title({Text = "", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -8), Size = UDim2.new(1, -12, 0, 30), Parent = card})
		states[index] = {card = card, stroke = stroke, state = state}
	end

	local function refresh()
		local data = Store.data
		local candy = data.candyEvent or {hatched = 0, claimed = {}}
		local hatched = candy.hatched or 0
		count.Text = "Candy-Enten ausgebrütet: " .. hatched
		local nextMilestone = CandyData.nextMilestone(hatched)
		nextLabel.Text = nextMilestone and ("Nächste Belohnung bei " .. nextMilestone.goal .. " (noch " .. (nextMilestone.goal - hatched) .. ")") or "Alle Candy-Belohnungen freigeschaltet – du bist eine Candy-Legende!"
		-- Balken: zwischen den gleichmaessig verteilten Stufen interpolieren
		local fill, previous = 0, 0
		for index, milestone in ipairs(milestones) do
			if hatched >= milestone.goal then
				fill = index / #milestones
			else
				fill += (hatched - previous) / (milestone.goal - previous) / #milestones
				break
			end
			previous = milestone.goal
		end
		bar.set(fill)
		for index, milestone in ipairs(milestones) do
			local claimed = candy.claimed and candy.claimed[tostring(milestone.goal)]
			local entry = states[index]
			local isNext = nextMilestone == milestone
			nodes[index].BackgroundColor3 = claimed and C.candy or UI.White
			nodes[index].TextColor3 = claimed and UI.White or DEEP
			entry.state.Text = claimed and "✓ Freigeschaltet" or (isNext and "Nächste Stufe" or "🔒 Gesperrt")
			entry.state.TextColor3 = claimed and rgb(40, 150, 70) or (isNext and DEEP or UI.InkSoft)
			entry.stroke.Thickness = isNext and 4 or 2
			entry.stroke.Color = claimed and rgb(90, 200, 110) or (isNext and DEEP or C.candy)
			entry.card.BackgroundColor3 = claimed and rgb(236, 255, 236) or UI.White
		end
		local hasTitle = data.titles and data.titles.candylegend
		titleButton.Instance.Visible = hasTitle == true
		titleButton.setText(data.title == "candylegend" and "Titel ablegen" or "Titel „Candy-Legende“ tragen")
	end
	panel.onOpen = refresh
	return refresh
end

-- HUD-Banner ---------------------------------------------------------------------------------
local banner: Frame? = nil
local bannerText: TextLabel? = nil
local spacer: Frame? = nil -- Platzhalter in der HUD-Banner-Leiste, solange das Candy-Banner davor liegt

function CandyPanels.showBanner(gui: ScreenGui)
	if banner then
		return
	end
	local stack = gui:FindFirstChild("EventStack")
	local holder = Kit.frame({
		Name = "CandyBanner", AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 12, 0, 8), Size = UDim2.fromOffset(500, 66), ZIndex = 15,
		LayoutOrder = 1, Parent = stack or gui,
	})
	if not stack then
		Kit.scaled(holder)
	end
	local body = Kit.new("Frame", {BackgroundColor3 = UI.White, Size = UDim2.fromScale(1, 1), ZIndex = 15, ClipsDescendants = true, Parent = holder})
	Kit.corner(body, 22)
	ShopKit.shimmer(ShopKit.gradient(body, {C.candy, C.candyLilac, C.candySky, C.candyLilac, C.candy}, 0), 0.15)
	Kit.stroke(body, UI.White, 3, 0)
	Kit.icon("candy", {Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(6, 4), ZIndex = 16, Parent = body})
	local title = Kit.outlined({Text = "CANDY EVENT!", TextSize = 26, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(74, 4), Size = UDim2.new(1, -260, 0, 32), ZIndex = 16, Parent = body}, 3)
	title.TextColor3 = UI.White
	bannerText = Kit.outlined({Text = "", TextSize = 17, Position = UDim2.fromOffset(74, 36), Size = UDim2.new(1, -260, 0, 26), ZIndex = 16, Parent = body}, 2)
	local buttons = Kit.frame({AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(176, 56), ZIndex = 16, Parent = body})
	Kit.list(buttons, true, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	Kit.button({Name = "BannerWheel", Text = "Rad", Color = C.candyLilac, TextSize = 17, Size = UDim2.fromOffset(80, 48), LayoutOrder = 1, ZIndex = 17, Parent = buttons,
		OnClick = function()
			Panels.open("LuckyWheel")
		end})
	Kit.button({Name = "BannerEvent", Text = "Event", Color = C.candy, TextSize = 17, Size = UDim2.fromOffset(88, 48), LayoutOrder = 2, ZIndex = 17, Parent = buttons,
		OnClick = function()
			Panels.open("CandyEvent")
		end})
	local pop = Kit.new("UIScale", {Scale = 0.4, Parent = body})
	TweenService:Create(pop, TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
	banner = holder
	-- Das Candy-Banner liegt ueber der Banner-Leiste des HUD: ein unsichtbarer Platzhalter oben in der
	-- Leiste schiebt alle anderen Banner (z. B. die Sammel-Anzeige der Event-Welt) darunter
	local list = gui:FindFirstChild("Banners")
	if list and not spacer and not gui:FindFirstChild("EventStack") then
		spacer = Kit.frame({Name = "CandySpacer", Size = UDim2.fromOffset(10, 72), LayoutOrder = -100, Parent = list})
	end
end

function CandyPanels.hideBanner()
	local old = banner
	banner = nil
	bannerText = nil
	local oldSpacer = spacer
	spacer = nil
	if oldSpacer then
		task.delay(0.3, function()
			oldSpacer:Destroy()
		end)
	end
	if old then
		local body = old:FindFirstChildWhichIsA("Frame")
		local pop = body and body:FindFirstChildOfClass("UIScale")
		if pop then
			TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Scale = 0}):Play()
		end
		task.delay(0.3, function()
			old:Destroy()
		end)
	end
end

function CandyPanels.init(gui: ScreenGui)
	local refreshEvent = initEvent()
	local refreshWheel = initWheel()
	local refreshProgress = initProgress()

	local wasActive = false
	local function update()
		local on = active()
		if on and not wasActive then
			CandyPanels.showBanner(gui)
			Sfx.play("event", 1.1, 1)
			ShopKit.confetti(gui, CANDY, 50)
		elseif not on and wasActive then
			-- Event vorbei: Banner und Event-Fenster schliessen, Countdown stoppt
			CandyPanels.hideBanner()
			if Panels.isOpen("CandyEvent") or Panels.isOpen("LuckyWheel") then
				Panels.close()
			end
		end
		wasActive = on
		if bannerText then
			bannerText.Text = minutesText(timeLeft())
		end
		if Panels.isOpen("CandyEvent") then
			refreshEvent()
		elseif Panels.isOpen("LuckyWheel") then
			refreshWheel()
		elseif Panels.isOpen("CandyProgress") then
			refreshProgress()
		end
	end
	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= 0.5 then
			elapsed = 0
			update()
		end
	end)
	Store.on("*", function()
		if Panels.isOpen("CandyProgress") then
			refreshProgress()
		end
	end)
	update()
end

CandyPanels.active = active

return CandyPanels
