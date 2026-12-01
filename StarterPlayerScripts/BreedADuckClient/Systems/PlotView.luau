-- Stellt alle Grundstuecke dar: Enten mit ihrem Verhalten, Eier und Brutnester.
-- Der Server meldet nur Daten; Bewegung und Animation laufen rein auf dem Client.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Config = require(Root.Shared.Config)
local Rarities = require(Root.Shared.Rarities)
local DuckData = require(Root.Shared.DuckData)
local EggData = require(Root.Shared.EggData)
local MutationData = require(Root.Shared.MutationData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)
local DuckBuilder = require(Root.Build.DuckBuilder)
local EggBuilder = require(Root.Build.EggBuilder)
local DecorBuilder = require(Root.Build.DecorBuilder)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.Fx)

local PlotView = {}
PlotView.showLabels = true
PlotView.onEggCollected = nil :: ((Vector3, any) -> ())?
PlotView.holdNewDucks = nil :: ((string) -> number)?
PlotView.clickEnabled = true

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local WALK_SPEED, HURRY_SPEED = 3.6, 10
local HIDE_DISTANCE = 320
local EGG_SCALE = 0.8
local MAX_FLYING_EGGS = 10

local views: {[Instance]: any} = {}
local myView: any = nil
local rng = Random.new()

-- Ein gemeinsames Modell fuer alle Enten und Eier. So reicht ein einziges Highlight
-- fuer die schwarzen Comic-Outlines, egal wie viele Objekte im Spiel sind.
local visuals = Instance.new("Model")
visuals.Name = "BreedADuckVisuals"
visuals.Parent = workspace
PlotView.visuals = visuals


local outline = Instance.new("Highlight")
outline.Name = "Outline"
outline.Adornee = visuals
outline.FillTransparency = 1
outline.OutlineColor = Color3.fromRGB(40, 32, 48)
outline.OutlineTransparency = 0.45
outline.DepthMode = Enum.HighlightDepthMode.Occluded
outline.Parent = visuals







local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function angleDelta(from: number, to: number): number
	local delta = (to - from) % (math.pi * 2)
	if delta > math.pi then
		delta -= math.pi * 2
	end
	return delta
end

-- Kleine Skalier-Animation fuer Modelle
local scaling: {any} = {}

local function scaleModel(model: Model, from: number, to: number, duration: number, onDone: (() -> ())?)
	model:ScaleTo(math.max(from, 0.02))
	table.insert(scaling, {model = model, from = from, to = to, duration = duration, age = 0, onDone = onDone})
end

-- Geometrie -------------------------------------------------------------------
local function inPond(view: any, x: number, z: number, margin: number): boolean
	local pond = Config.POND_CENTER
	return math.sqrt((x - pond.X) ^ 2 + (z - pond.Y) ^ 2) < view.pondRadius + margin
end

local function surfaceY(view: any, duck: any, x: number, z: number): (number, number)
	local pond = Config.POND_CENTER
	local distance = math.sqrt((x - pond.X) ^ 2 + (z - pond.Y) ^ 2)
	local edge = view.pondRadius + 0.6
	if distance >= edge then
		return Config.GROUND_Y, 0
	end
	local depth = math.clamp((edge - distance) / 2.2, 0, 1)
	local frozen = view.liquid == "ice"
	local floating = frozen and Config.WATER_Y + 0.05 or Config.WATER_Y + duck.rig.layout.swim * 0.8
	return lerp(Config.GROUND_Y, floating, depth), frozen and 0 or depth
end

local function wanderTarget(view: any, duck: any): (number, number)
	local limit = view.half - 3
	for _ = 1, 6 do
		local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(3, 11)
		local x = math.clamp(duck.homeX + math.cos(angle) * distance, -limit, limit)
		local z = math.clamp(duck.homeZ + math.sin(angle) * distance, -limit, limit)
		if not inPond(view, x, z, 2) then
			return x, z
		end
	end
	return duck.homeX, duck.homeZ
end

local function pondTarget(view: any): (number, number)
	local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.2, 0.75) * view.pondRadius
	return Config.POND_CENTER.X + math.cos(angle) * distance, Config.POND_CENTER.Y + math.sin(angle) * distance
end

-- Ernte-Eier --------------------------------------------------------------------
local function eggWorldCFrame(view: any, egg: any): CFrame
	local lift = egg.inNest and 0.55 or 0
	return view.cf * CFrame.new(egg.x, lift, egg.z) * CFrame.Angles(0, egg.yaw, 0)
end

local function revealEgg(view: any, egg: any, animated: boolean)
	if egg.shown or egg.gone then
		return
	end
	egg.shown = true
	egg.model:PivotTo(eggWorldCFrame(view, egg))
	egg.model.Parent = view.eggFolder
	if animated then
		scaleModel(egg.model, 0.1, 1, 0.3)
	end
end

local function addEgg(view: any, entry: Instance)
	local laidId = entry:GetAttribute("Type")
	local def = EggData.laid(laidId)
	if not def then
		return
	end
	local built = EggBuilder.build(def, {scale = EGG_SCALE, noLight = true, icon = def.glow == nil})
	local egg = {
		id = entry.Name, entry = entry, def = def, model = built.model,
		x = entry:GetAttribute("X"), z = entry:GetAttribute("Z"),
		inNest = entry:GetAttribute("Nest"), yaw = rng:NextNumber(0, 6.28),
		shown = false, gone = false, requested = false,
	}
	view.eggs[entry.Name] = egg
	entry:GetAttributeChangedSignal("X"):Connect(function()
		egg.x = entry:GetAttribute("X")
		egg.z = entry:GetAttribute("Z")
		if egg.shown then
			egg.model:PivotTo(eggWorldCFrame(view, egg))
		end
	end)

	local duck = view.ducks[entry:GetAttribute("Duck")]
	if duck and view.visible and duck.state ~= "held" then
		table.insert(duck.layQueue, egg)
		egg.revealAt = os.clock() + 4 -- Sicherheitsnetz, falls die Ente nicht ankommt
	else
		revealEgg(view, egg, false)
	end
end

local function flyAway(egg: any, target: Vector3)
	local start = egg.model:GetPivot()
	local progress = Instance.new("NumberValue")
	progress.Changed:Connect(function(t: number)
		if egg.model.Parent then
			local position = start.Position:Lerp(target, t) + Vector3.new(0, math.sin(t * math.pi) * 4, 0)
			egg.model:PivotTo(CFrame.new(position) * CFrame.Angles(t * 6, t * 8, 0))
		end
	end)
	local tween = TweenService:Create(progress, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Value = 1})
	tween.Completed:Once(function()
		egg.model:Destroy()
		progress:Destroy()
	end)
	tween:Play()
end

local flyingThisFrame = 0

local function removeEgg(view: any, entry: Instance)
	local egg = view.eggs[entry.Name]
	if not egg then
		return
	end
	view.eggs[entry.Name] = nil
	egg.gone = true

	if not view.mine or not egg.shown then
		egg.model:Destroy()
		return
	end
	local position = egg.model:GetPivot().Position + Vector3.new(0, 1, 0)
	if PlotView.onEggCollected then
		PlotView.onEggCollected(position, egg.def)
	end
	local rootPart = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if rootPart and flyingThisFrame < MAX_FLYING_EGGS then
		flyingThisFrame += 1
		flyAway(egg, rootPart.Position)
	else
		egg.model:Destroy()
	end
end

-- Brutplaetze: Sockel im gewaehlten Design (IncubatorBuilder), Fortschrittsring aus Segmenten,
-- kreisender Lichtring, Effekt und grosse Anzeige mit Ei-Name, Restzeit und Balken ---------------
local PartKit = require(Root.Build.PartKit)
local Theme = require(Root.Shared.Theme)
local IncubatorData = require(Root.Shared.IncubatorData)
local IncubatorBuilder = require(Root.Build.IncubatorBuilder)

local INCUBATOR_EGG_SCALE = 1.85

local function makeHatchLabel(adornee: BasePart, color: Color3, eggName: string, height: number): any
	local gui = Instance.new("BillboardGui")
	gui.Name = "HatchLabel"
	gui.Size = UDim2.fromOffset(190, 72)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 95
	gui.LightInfluence = 0
	gui.Adornee = adornee
	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Theme.UI.Glass
	pill.BackgroundTransparency = 0.12
	pill.Parent = gui
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 18)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2.5
	stroke.Transparency = 0.1
	stroke.Parent = pill
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(0, 5)
	name.Size = UDim2.new(1, 0, 0, 15)
	name.FontFace = Theme.Font.Bold
	name.TextSize = 13
	name.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.55)
	name.Text = eggName
	name.Parent = pill
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(0, 19)
	text.Size = UDim2.new(1, 0, 0, 28)
	text.FontFace = Theme.Font.Display
	text.TextSize = 27
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Parent = pill
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 51)
	bar.Size = UDim2.new(1, -26, 0, 11)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BackgroundTransparency = 0.8
	bar.Parent = pill
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.Parent = bar
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	return {gui = gui, text = text, fill = fill, stroke = stroke, name = name}
end

local function addIncubator(view: any, entry: Instance)
	local def = EggData.hatch(entry:GetAttribute("Egg"))
	if not def then
		return
	end
	local nest = IncubatorBuilder.build(view.style)
	local x, z = entry:GetAttribute("X"), entry:GetAttribute("Z")
	local base = view.cf * CFrame.new(x, 0, z)
	nest.model:PivotTo(base)
	nest.model.Parent = view.eggFolder
	local built = EggBuilder.build(def, {scale = INCUBATOR_EGG_SCALE, cracks = true, noLight = true})
	local eggBase = base * CFrame.new(0, nest.eggY, 0)
	built.model:PivotTo(eggBase)
	built.model.Parent = view.eggFolder
	-- Krone und Anzeige ueber der Eispitze (Eier sind je nach Art verschieden hoch)
	local eggHeight = built.model:GetExtentsSize().Y
	local label = makeHatchLabel(nest.top, nest.accent, def.name, eggHeight + (nest.crown and 2.5 or 1.5))
	label.gui.Parent = nest.model
	if view.mine then
		-- Eigene Brutplaetze: direkt ins Brutplatz-Design (Taste F)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Gestalten"
		prompt.ObjectText = "Brutplatz"
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Action", "open:Incubator")
		prompt.Parent = nest.top
	end
	local light = Instance.new("PointLight")
	light.Color = nest.accent
	light.Range = 12
	light.Brightness = 0.8
	light.Shadows = false
	light.Parent = nest.top

	scaleModel(built.model, 0.1, 1, 0.35)
	view.incubators[entry.Name] = {
		entry = entry, def = def, built = built, nest = nest, light = light, label = label,
		orbitBase = base * CFrame.new(0, nest.eggY + 1.7, 0), crownBase = base * CFrame.new(0, nest.eggY + eggHeight + 0.9, 0),
		base = eggBase, start = entry:GetAttribute("Start"), finish = entry:GetAttribute("End"), crackStage = 0,
		offset = rng:NextNumber(0, 6.28),
	}
	-- Turbo-Zahnrad (Event-Welt): der Server verkuerzt die Brutzeit, Ring und Timer ziehen mit
	local record = view.incubators[entry.Name]
	entry:GetAttributeChangedSignal("End"):Connect(function()
		local finish = entry:GetAttribute("End")
		if type(finish) == "number" then
			record.finish = finish
		end
	end)
end

local function removeIncubator(view: any, entry: Instance)
	local incubator = view.incubators[entry.Name]
	if incubator then
		view.incubators[entry.Name] = nil
		incubator.built.model:Destroy()
		incubator.nest.model:Destroy()
	end
end

-- Design gewechselt (Plot-Attribut IncStyle): alle Brutplaetze dieses Hofs neu bauen
local function restyle(view: any)
	local style = IncubatorData.decode(view.plot:GetAttribute("IncStyle"))
	if view.style and IncubatorData.encode(style) == IncubatorData.encode(view.style) then
		return
	end
	view.style = style
	local entries = {}
	for _, incubator in pairs(view.incubators) do
		table.insert(entries, incubator.entry)
	end
	for _, entry in ipairs(entries) do
		removeIncubator(view, entry)
		if entry.Parent then
			addIncubator(view, entry)
		end
	end
end

local function updateIncubator(view: any, incubator: any, time: number, serverTime: number)
	local total = math.max(1, incubator.finish - incubator.start)
	local progress = math.clamp((serverTime - incubator.start) / total, 0, 1)
	local remaining = incubator.finish - serverTime
	local nest = incubator.nest

	-- Ruhige Ei-Animation: das Ei schwebt nur sanft auf und ab und bleibt gut erkennbar.
	-- Erst kurz vor dem Schlupf (letzte 15 %) wackelt es ab und zu einmal kurz und leicht.
	local hover = math.sin(time * 1.2 + incubator.offset) * 0.08
	local wobble = 0
	if progress >= 0.85 then
		local cycle = (time + incubator.offset) % 3.4
		if cycle < 0.6 then
			local k = cycle / 0.6
			wobble = math.sin(k * math.pi * 4) * 0.07 * (1 - k)
		end
	end
	incubator.built.model:PivotTo(incubator.base * CFrame.new(0, hover, 0) * CFrame.Angles(0, 0, wobble))

	-- Regenbogen: Leuchtfarbe wandert durch alle Farben
	if nest.rainbow then
		local color = Color3.fromHSV((time * 0.12 + incubator.offset * 0.08) % 1, 0.72, 1)
		IncubatorBuilder.setColor(nest, color)
		incubator.label.stroke.Color = color
		incubator.label.fill.BackgroundColor3 = color
		incubator.light.Color = color
	end
	-- Fortschrittsring: Segment fuer Segment leuchtet auf
	IncubatorBuilder.setProgress(nest, progress)

	-- Lichtring kreist schneller und neigt sich, Krone schwebt, Effekt nimmt zu
	if view.nearby then
		local spin = time * (0.8 + progress * 2.6) + incubator.offset
		nest.orbit:PivotTo(incubator.orbitBase * CFrame.Angles(math.rad(14), 0, math.rad(10)) * CFrame.Angles(0, spin, 0))
		if nest.crown then
			nest.crown:PivotTo(incubator.crownBase * CFrame.new(0, math.sin(time * 2 + incubator.offset) * 0.25, 0) * CFrame.Angles(0, time * 1.4, 0))
		end
	end
	IncubatorBuilder.setRate(nest, 1 + progress * progress * 4)
	incubator.light.Brightness = 0.6 + progress * 1.2 + math.sin(time * 3) * 0.2 * progress

	local stage = progress >= 0.88 and 3 or progress >= 0.62 and 2 or progress >= 0.33 and 1 or 0
	if stage ~= incubator.crackStage then
		incubator.crackStage = stage
		EggBuilder.setCracks(incubator.built, stage)
		if stage > 0 and view.mine and view.visible then
			Fx.burst(incubator.base.Position + Vector3.new(0, 3, 0), incubator.def.glow or incubator.def.base, 10)
			Sfx.play("crack", 1 + stage * 0.08, 0.5)
		end
	end

	incubator.label.text.Text = remaining > 0 and Format.time(remaining) or "Schlüpft …"
	incubator.label.fill.Size = UDim2.fromScale(progress, 1)
end

-- Enten -----------------------------------------------------------------------------
local function makeDuckLabel(duck: any)
	local def = duck.rig.def
	local info = Rarities.get(def.rarity)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 26)
	gui.StudsOffset = Vector3.new(0, 3.6 * duck.rig.size, 0)
	gui.MaxDistance = 42
	gui.LightInfluence = 0
	gui.Adornee = duck.rig.model.PrimaryPart
	gui.Enabled = PlotView.showLabels
	gui.Parent = duck.rig.model
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	text.TextSize = 17
	local icons = MutationData.icons(duck.mutations)
	text.Text = (duck.shiny and "✨ " or "") .. (icons ~= "" and icons .. " " or "") .. def.name
	text.TextColor3 = info.color:Lerp(Color3.new(1, 1, 1), 0.35)
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(40, 30, 24)
	stroke.Thickness = 1.8
	stroke.Parent = text
	duck.label = gui
end

local function addDuck(view: any, entry: Instance)
	local duckId = entry:GetAttribute("Duck")
	if not DuckData.get(duckId) then
		return
	end
	local shiny = entry:GetAttribute("Shiny") == true
	-- Mutationen (Attribut "Mutations" = "charged,frozen") bestimmen die Optik
	local mutations = MutationData.parse(entry:GetAttribute("Mutations"))
	local rig = DuckBuilder.build(duckId, {shiny = shiny, mutations = mutations})
	local spawnX, spawnZ = entry:GetAttribute("SpawnX"), entry:GetAttribute("SpawnZ")
	local homeX, homeZ = entry:GetAttribute("HomeX"), entry:GetAttribute("HomeZ")
	local duck: any = {
		uid = entry.Name, entry = entry, rig = rig, pose = DuckBuilder.newPose(), shiny = shiny, mutations = mutations,
		x = spawnX or homeX, z = spawnZ or homeZ, homeX = homeX, homeZ = homeZ,
		yaw = rng:NextNumber(0, 6.28), state = "idle", timer = rng:NextNumber(0.3, 2.5), stateTime = 0,
		phase = rng:NextNumber(0, 6.28), offset = rng:NextNumber(0, 6.28),
		walkBlend = 0, swim = 0, height = Config.GROUND_Y, frameSkip = 0, accumulated = 0,
		targetX = 0, targetZ = 0, speed = WALK_SPEED, layQueue = {}, lookYaw = 0, lookTimer = 0,
		rippleTimer = 0, fxTimer = 0, sleepSpeed = 0,
	}
	rig.model.Parent = visuals
	view.ducks[entry.Name] = duck
	makeDuckLabel(duck)

	-- Mutation dazugekommen oder entfernt: Ente mit neuer Optik neu bauen (Zustand bleibt)
	entry:GetAttributeChangedSignal("Mutations"):Connect(function()
		local list = MutationData.parse(entry:GetAttribute("Mutations"))
		if MutationData.key(list) == MutationData.key(duck.mutations) then
			return
		end
		duck.mutations = list
		local old = duck.rig
		local newRig = DuckBuilder.build(duckId, {shiny = shiny, mutations = list})
		newRig.model.Parent = old.model.Parent
		duck.rig = newRig
		old.model:Destroy()
		makeDuckLabel(duck)
	end)

	entry:GetAttributeChangedSignal("HomeX"):Connect(function()
		duck.homeX = entry:GetAttribute("HomeX")
		duck.homeZ = entry:GetAttribute("HomeZ")
	end)

	local holdFor = spawnX and view.mine and PlotView.holdNewDucks and PlotView.holdNewDucks(entry.Name) or 0
	if holdFor > 0 then
		duck.state = "held"
		duck.timer = holdFor
		rig.model.Parent = nil
	elseif spawnX then
		duck.popIn = 0
		DuckBuilder.setScale(rig, 0.05)
	end
end

local function removeDuck(view: any, entry: Instance)
	local duck = view.ducks[entry.Name]
	if duck then
		view.ducks[entry.Name] = nil
		for _, egg in ipairs(duck.layQueue) do
			revealEgg(view, egg, false)
		end
		duck.rig.model:Destroy()
	end
end

local function setState(duck: any, state: string, duration: number)
	duck.state = state
	duck.timer = duration
	duck.stateTime = 0
end

local function goTo(duck: any, x: number, z: number, speed: number)
	duck.targetX, duck.targetZ = x, z
	duck.speed = speed
	setState(duck, "walk", 14)
end

local function chooseAction(view: any, duck: any)
	local roll = rng:NextNumber()
	if roll < 0.55 then
		local x, z = wanderTarget(view, duck)
		goTo(duck, x, z, WALK_SPEED)
	elseif roll < 0.72 then
		local x, z = pondTarget(view)
		goTo(duck, x, z, WALK_SPEED * 1.2)
	elseif roll < 0.82 then
		setState(duck, "flap", 0.9)
	elseif roll < 0.92 then
		setState(duck, "quack", 0.8)
		if view.mine and view.nearby and rng:NextNumber() < 0.35 then
			Sfx.play("quack", rng:NextNumber(0.9, 1.15), 0.5)
		end
	else
		setState(duck, "preen", 1.6)
	end
end

local function nextLay(view: any, duck: any): boolean
	while #duck.layQueue > 0 do
		local egg = duck.layQueue[1]
		if egg.gone or egg.shown then
			table.remove(duck.layQueue, 1)
		else
			local away = math.sqrt((egg.x - duck.x) ^ 2 + (egg.z - duck.z) ^ 2)
			if away > 1.2 then
				goTo(duck, egg.x, egg.z, HURRY_SPEED)
				duck.timer = 3.2
			else
				setState(duck, "lay", 1.05)
				duck.laying = egg
				local top = view.cf * CFrame.new(duck.x, duck.height - Config.GROUND_Y + 5.2 * duck.rig.size, duck.z)
				if view.visible then
					Fx.floatText(top.Position, "🥚", Color3.new(1, 1, 1), 30)
				end
			end
			return true
		end
	end
	return false
end

local function behave(view: any, duck: any, dt: number)
	duck.timer -= dt
	duck.stateTime += dt
	local state = duck.state

	if state == "walk" then
		local dx, dz = duck.targetX - duck.x, duck.targetZ - duck.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if #duck.layQueue > 0 and duck.speed ~= HURRY_SPEED then
			nextLay(view, duck)
		elseif distance < 0.4 or duck.timer <= 0 then
			setState(duck, "idle", rng:NextNumber(1, 3.5))
			nextLay(view, duck)
		else
			local step = math.min(distance, duck.speed * (duck.sleepSpeed or 1) * dt)
			duck.x += dx / distance * step
			duck.z += dz / distance * step
			local wanted = math.atan2(-dx, -dz)
			duck.yaw += angleDelta(duck.yaw, wanted) * math.min(1, dt * 9)
		end
	elseif state == "lay" then
		local egg = duck.laying
		if egg and not egg.shown and duck.stateTime >= 0.7 then
			revealEgg(view, egg, true)
			if view.visible then
				Fx.burst(view.cf * Vector3.new(egg.x, 1, egg.z), egg.def.base, 6)
				if view.mine and view.nearby then
					Sfx.play("pop", rng:NextNumber(1, 1.3), 0.6)
				end
			end
		end
		if duck.timer <= 0 then
			duck.laying = nil
			setState(duck, "idle", rng:NextNumber(0.5, 1.5))
			nextLay(view, duck)
		end
	elseif state == "held" then
		if duck.timer <= 0 then
			duck.rig.model.Parent = visuals
			setState(duck, "idle", 0.4)
		end
	else
		if #duck.layQueue > 0 and state == "idle" and nextLay(view, duck) then
			return
		end
		if duck.timer <= 0 then
			if state == "idle" then
				chooseAction(view, duck)
			else
				setState(duck, "idle", rng:NextNumber(1, 3))
			end
		end
	end
end

local function animate(view: any, duck: any, dt: number, time: number)
	local pose = duck.pose
	local state = duck.state
	local moving = state == "walk"
	local sleepSpeed: number = duck.sleepSpeed or 1
	duck.walkBlend += ((moving and sleepSpeed or 0) - duck.walkBlend) * math.min(1, dt * 8)
	local walk = duck.walkBlend
	if moving then
		duck.phase += dt * duck.speed * 2.5 * sleepSpeed
	end

	local height, depth = surfaceY(view, duck, duck.x, duck.z)
	duck.height += (height - duck.height) * math.min(1, dt * 7)
	duck.swim += (depth - duck.swim) * math.min(1, dt * 6)
	local swim = duck.swim
	local land = 1 - swim

	local s, c = math.sin(duck.phase), math.cos(duck.phase)
	local breathe = math.sin(time * 1.8 + duck.offset)
	pose.bob = breathe * 0.035 + math.abs(s) * 0.17 * walk * land + math.sin(time * 2.1 + duck.offset) * 0.09 * swim
	pose.roll = s * 0.16 * walk * land + math.sin(time * 1.3 + duck.offset) * 0.05 * swim
	pose.pitch = 0.05 * walk
	pose.liftL = math.max(0, s) * 0.42 * walk * land
	pose.liftR = math.max(0, -s) * 0.42 * walk * land
	pose.strideL = c * 0.4 * walk
	pose.strideR = -c * 0.4 * walk
	pose.wing = 0.07 + 0.13 * walk * land + 0.1 * math.abs(s) * walk
	pose.tail = math.sin(time * 2.4 + duck.offset) * 0.1 + s * 0.28 * walk
	pose.beak = 0
	pose.spin = time * 0.9

	-- Kopf schaut sich um oder folgt dem Spieler
	duck.lookTimer -= dt
	if duck.lookTimer <= 0 then
		duck.lookTimer = rng:NextNumber(1.2, 3.5)
		duck.lookYaw = rng:NextNumber(-0.9, 0.9)
		local character = LocalPlayer.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if rootPart and view.mine then
			local player = view.cf:PointToObjectSpace(rootPart.Position)
			if (Vector2.new(player.X, player.Z) - Vector2.new(duck.x, duck.z)).Magnitude < 16 then
				duck.lookYaw = math.clamp(angleDelta(duck.yaw, math.atan2(duck.x - player.X, duck.z - player.Z)), -1.1, 1.1)
			end
		end
	end
	local headYaw, headPitch = duck.lookYaw * (1 - walk), math.sin(duck.phase * 2) * 0.07 * walk

	if state == "lay" then
		local t = duck.stateTime
		local squat = math.sin(math.clamp(t / 0.75, 0, 1) * math.pi)
		pose.bob -= squat * 0.5
		pose.pitch = -squat * 0.18
		pose.wing = 0.3 + math.abs(math.sin(time * 26)) * 0.55 * squat
		pose.tail = math.sin(time * 22) * 0.4 * squat
		headPitch = -squat * 0.25
		if t > 0.72 then
			pose.bob += math.sin(math.clamp((t - 0.72) / 0.32, 0, 1) * math.pi) * 0.7
		end
	elseif state == "flap" then
		pose.wing = 0.75 + math.sin(time * 32) * 0.65
		pose.bob += math.abs(math.sin(duck.stateTime * math.pi / 0.9)) * 0.55 * land
		headPitch = -0.2
	elseif state == "quack" then
		pose.beak = math.abs(math.sin(time * 15)) * 0.6
		headPitch = -0.28
		pose.tail += math.sin(time * 18) * 0.25
	elseif state == "preen" then
		headYaw = 1.35
		headPitch = 0.42 + math.sin(time * 12) * 0.06
		pose.wing = 0.22
	end
	pose.headYaw += (headYaw - pose.headYaw) * math.min(1, dt * 6)
	pose.headPitch += (headPitch - pose.headPitch) * math.min(1, dt * 8)

	if duck.popIn then
		duck.popIn += dt
		local t = math.clamp(duck.popIn / 0.4, 0, 1)
		local scale = 1 + 1.7 * (t - 1) ^ 3 + 0.7 * (t - 1) ^ 2
		DuckBuilder.setScale(duck.rig, math.max(0.05, scale))
		if t >= 1 then
			DuckBuilder.setScale(duck.rig, 1)
			duck.popIn = nil
		end
	end

	if swim > 0.8 and view.mine and view.nearby then
		duck.rippleTimer -= dt
		if duck.rippleTimer <= 0 then
			duck.rippleTimer = rng:NextNumber(0.9, 1.6)
			Fx.ripple(view.cf * Vector3.new(duck.x, Config.WATER_Y - Config.GROUND_Y + 0.08, duck.z), Color3.new(1, 1, 1), 7, 1)
		end
	end

	local fx = duck.rig.def.look.fx
	if fx then
		duck.fxTimer -= dt
		if duck.fxTimer <= 0 then
			duck.fxTimer = fx == "glitch" and 0.12 or 0.08
			for index, part in ipairs(duck.rig.colorable) do
				if fx == "rainbow" then
					part.Color = Color3.fromHSV((time * 0.2 + index * 0.07) % 1, 0.6, 1)
				elseif rng:NextNumber() < 0.14 then
					local palette = {Color3.fromRGB(20, 20, 26), Color3.fromRGB(0, 240, 255), Color3.fromRGB(255, 0, 170), Color3.fromRGB(0, 255, 160)}
					part.Color = palette[rng:NextInteger(1, #palette)]
				end
			end
		end
	end

	local root = view.cf * CFrame.new(duck.x, duck.height - Config.GROUND_Y, duck.z) * CFrame.Angles(0, duck.yaw, 0)
	-- Schlaf (nur Enten mit look.sleepy): Kopf-Offsets nur fuer dieses Frame anwenden
	local savedPitch, savedYaw = pose.headPitch, pose.headYaw
	duck.sleepSpeed = DuckBuilder.updateSleep(duck.rig, pose, dt)
	DuckBuilder.solve(duck.rig, root, pose)
	pose.headPitch, pose.headYaw = savedPitch, savedYaw
	workspace:BulkMoveTo(duck.rig.parts, duck.rig.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Grundstueck-Ansicht ----------------------------------------------------------------
local function refreshAttributes(view: any)
	local plot = view.plot
	view.half = plot:GetAttribute("Half") or 24
	view.pondRadius = plot:GetAttribute("PondRadius") or 7
	view.liquid = plot:GetAttribute("Liquid") or "water"
	local mine = plot:GetAttribute("OwnerId") == LocalPlayer.UserId
	if mine ~= view.mine then
		view.mine = mine
		if mine then
			myView = view
		elseif myView == view then
			myView = nil
		end
	end
	for _, descendant in ipairs(plot.Base:GetDescendants()) do
		if descendant:IsA("ProximityPrompt") then
			descendant.Enabled = mine
		end
	end
end

local function attach(plot: Instance)
	local view: any = {
		plot = plot, cf = plot:GetAttribute("PlotCFrame"),
		ducks = {}, eggs = {}, incubators = {}, mine = false, visible = true, nearby = false,
	}
	view.eggFolder = Instance.new("Folder")
	view.eggFolder.Name = plot.Name
	view.eggFolder.Parent = visuals
	views[plot] = view
	refreshAttributes(view)

	for _, name in ipairs({"OwnerId", "Half", "PondRadius", "Liquid"}) do
		plot:GetAttributeChangedSignal(name):Connect(function()
			refreshAttributes(view)
		end)
	end
	view.style = IncubatorData.decode(plot:GetAttribute("IncStyle"))
	plot:GetAttributeChangedSignal("IncStyle"):Connect(function()
		restyle(view)
	end)
	plot.Base.DescendantAdded:Connect(function(descendant: Instance)
		if descendant:IsA("ProximityPrompt") then
			descendant.Enabled = view.mine
		end
	end)

	local function connect(folderName: string, onAdd: (any, Instance) -> (), onRemove: (any, Instance) -> ())
		local folder = plot:WaitForChild(folderName)
		folder.ChildAdded:Connect(function(entry: Instance)
			onAdd(view, entry)
		end)
		folder.ChildRemoved:Connect(function(entry: Instance)
			onRemove(view, entry)
		end)
		for _, entry in ipairs(folder:GetChildren()) do
			onAdd(view, entry)
		end
	end
	connect("Ducks", addDuck, removeDuck)
	connect("Eggs", addEgg, removeEgg)
	connect("Incubators", addIncubator, removeIncubator)
end

-- Einsammeln ---------------------------------------------------------------------------
local pendingIds: {string} = {}

local function requestCollect(egg: any)
	if not egg.requested then
		egg.requested = true
		table.insert(pendingIds, egg.id)
	end
end

local function collectNearby()
	if not myView then
		return
	end
	local character = LocalPlayer.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if rootPart then
		local position = myView.cf:PointToObjectSpace(rootPart.Position)
		local reach = Formulas.magnetRadius(Store.data)
		for _, egg in pairs(myView.eggs) do
			if egg.shown and not egg.requested then
				local dx, dz = egg.x - position.X, egg.z - position.Z
				if dx * dx + dz * dz <= reach * reach then
					requestCollect(egg)
				end
			end
		end
	end
	if #pendingIds > 0 then
		local ids = pendingIds
		pendingIds = {}
		task.spawn(Store.call, "CollectEggs", ids)
	end
end

-- Tippen oder Klicken auf ein Ei sammelt es ein. Prueft den Abstand zum Blickstrahl.
local function pickEgg(screen: Vector2): boolean
	if not myView then
		return false
	end
	local ray = Camera:ViewportPointToRay(screen.X, screen.Y)
	local best, bestScore = nil, 2.4
	for _, egg in pairs(myView.eggs) do
		if egg.shown and not egg.requested then
			local center = (myView.cf * Vector3.new(egg.x, 1, egg.z)) - ray.Origin
			local along = center:Dot(ray.Direction)
			if along > 0 then
				local miss = (center - ray.Direction * along).Magnitude
				if miss < bestScore then
					best, bestScore = egg, miss
				end
			end
		end
	end
	if best then
		requestCollect(best)
		return true
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not PlotView.clickEnabled then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		pickEgg(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

-- Hauptschleife --------------------------------------------------------------------------
local frame = 0
local collectTimer = 0

local function step(dt: number)
	frame += 1
	local time = os.clock()
	local serverTime = workspace:GetServerTimeNow()
	local cameraPosition = Camera.CFrame.Position
	flyingThisFrame = 0

	for index = #scaling, 1, -1 do
		local item = scaling[index]
		item.age += dt
		local t = math.clamp(item.age / item.duration, 0, 1)
		local eased = 1 + 2.7 * (t - 1) ^ 3 + 1.7 * (t - 1) ^ 2
		if item.model.Parent then
			item.model:ScaleTo(math.max(0.02, lerp(item.from, item.to, eased)))
		end
		if t >= 1 then
			table.remove(scaling, index)
			if item.onDone then
				item.onDone()
			end
		end
	end

	for _, view in pairs(views) do
		local center = view.cf.Position
		local distance = (center - cameraPosition).Magnitude
		local visible = view.mine or distance < HIDE_DISTANCE
		if visible ~= view.visible then
			view.visible = visible
			view.eggFolder.Parent = visible and visuals or nil
			for _, duck in pairs(view.ducks) do
				if duck.state ~= "held" then
					duck.rig.model.Parent = visible and visuals or nil
				end
			end
		end
		view.nearby = distance < 110

		if visible then
			for _, duck in pairs(view.ducks) do
				-- Weit entfernte Enten werden seltener berechnet
				local gap = (Vector3.new(duck.x, 0, duck.z) + center - cameraPosition).Magnitude
				local skip = gap < 70 and 1 or gap < 150 and 2 or 4
				duck.accumulated += dt
				if frame % skip == 0 then
					local elapsed = duck.accumulated
					duck.accumulated = 0
					behave(view, duck, elapsed)
					if duck.state ~= "held" then
						animate(view, duck, elapsed, time)
					end
				end
				for _, queued in ipairs(duck.layQueue) do
					if not queued.shown and queued.revealAt and time > queued.revealAt then
						revealEgg(view, queued, true)
					end
				end
			end
			for _, incubator in pairs(view.incubators) do
				updateIncubator(view, incubator, time, serverTime)
			end
		end
	end

	collectTimer += dt
	if collectTimer >= 0.15 then
		collectTimer = 0
		collectNearby()
	end

	for _, model in ipairs(CollectionService:GetTagged("BreedSpin")) do
		if model:IsA("Model") then
			model:PivotTo(model:GetPivot() * CFrame.Angles(0, 0, math.rad(model:GetAttribute("SpinSpeed") or 30) * dt))
		end
	end
end

function PlotView.init()
	local plotsFolder = workspace:WaitForChild("Plots")
	plotsFolder.ChildAdded:Connect(attach)
	for _, plot in ipairs(plotsFolder:GetChildren()) do
		attach(plot)
	end
	RunService.RenderStepped:Connect(step)
end

function PlotView.mine(): any
	return myView
end

-- Laesst eine waehrend der Schlupf-Szene zurueckgehaltene Ente erscheinen.
function PlotView.releaseDuck(uid: string)
	local duck = myView and myView.ducks[uid]
	if duck and duck.state == "held" then
		duck.timer = 0
		duck.popIn = 0
		DuckBuilder.setScale(duck.rig, 0.05)
	end
end

function PlotView.setOutlines(enabled: boolean)
	outline.Enabled = enabled
end

function PlotView.setLabels(enabled: boolean)
	PlotView.showLabels = enabled
	for _, view in pairs(views) do
		for _, duck in pairs(view.ducks) do
			duck.label.Enabled = enabled
		end
	end
end

function PlotView.eggCount(): number
	local total = 0
	if myView then
		for _ in pairs(myView.eggs) do
			total += 1
		end
	end
	return total
end

return PlotView
