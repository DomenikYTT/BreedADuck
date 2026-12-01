-- Regie des Intros "The Fall of the Ducks".
-- Zustandsautomat: prepare -> title -> reveal -> fight -> defeat -> portal -> tunnel
--                  -> (Teleport) -> farm -> tour -> goal -> handoff -> done
-- Modi:  battle  = eigener Einzelspieler-Server: Titel bis Portal, danach Teleport zurueck
--        landing = zurueck im Spiel: Landung auf dem Hof, Tour, Uebergabe an die Steuerung
--        full    = alles auf diesem Server (Studio oder wenn der Teleport scheitert)
--        replay  = "Intro ansehen" aus den Optionen (lokal, ohne Serverwechsel)
--        arrive  = Intro wurde auf dem Schlacht-Server uebersprungen: kurze Ankunft
-- Ueberspringen geht jederzeit (Knopf, Leertaste/Enter, Gamepad B/Start).
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local Remotes = Root:WaitForChild("Remotes")
local StoryData = require(Shared:WaitForChild("StoryData"))
local DuckData = require(Shared:WaitForChild("DuckData"))
local Config = require(Shared:WaitForChild("Config"))

local Cine = require(script.Parent:WaitForChild("Cine"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Actors = require(script.Parent:WaitForChild("Actors"))
local Stage = require(script.Parent:WaitForChild("Stage"))

local Cutscene = {}
Cutscene.running = false
Cutscene.state = "idle"
Cutscene.hooks = {} :: any
Cutscene.prepared = nil :: any
Cutscene.bridge = nil :: ScreenGui?

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local CF = CFrame.new
local V3 = Vector3.new
local Angles = CFrame.Angles
local rad = math.rad
local sin, cos = math.sin, math.cos
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local BOSS_RED = Color3.fromRGB(255, 64, 84)
local DUST = Color3.fromRGB(120, 100, 140)
local SAND = Color3.fromRGB(200, 176, 128)

local SKIP = setmetatable({}, {__tostring = function()
	return "IntroSkip"
end})

local function setState(name: string)
	Cutscene.state = name
	LocalPlayer:SetAttribute("IntroScene", name)
end

local function hold(scene: any, seconds: number)
	if not scene:wait(seconds) then
		error(SKIP, 0)
	end
end

local function introRemote(): RemoteEvent?
	return Remotes:FindFirstChild("Intro") :: RemoteEvent?
end

local function tell(action: string)
	local remote = introRemote()
	if remote then
		remote:FireServer(action)
	end
end

local function teleportData(): any
	local ok, data = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	return if ok and type(data) == "table" then data else nil
end

-- Arena-Koordinaten --------------------------------------------------------------------------------
local ARENA = Stage.ARENA
local function A(x: number, y: number, z: number): Vector3
	return (ARENA * CF(x, y, z)).Position
end
local function groundAt(x: number, z: number, lookX: number, lookZ: number): CFrame
	return CFrame.lookAt(A(x, 0, z), A(lookX, 0, lookZ))
end
local BOSS_X, BOSS_Z = 0, -46
local PORTAL_CENTER = A(0, 38, 100)

local function node(duck: any, index: number): CFrame
	return duck.rig.nodes[index]
end
local function unit(duck: any): number
	return duck.rig.size * duck.rig.scale
end
local function bossHead(boss: any): Vector3
	return node(boss, 3).Position
end
local function bossEyes(boss: any): Vector3
	local s = unit(boss)
	return (node(boss, 3) * CF(0, 0.3 * s, -1.0 * s)).Position
end
local function beakTip(duck: any): Vector3
	local s = unit(duck)
	return (node(duck, 4) * CF(0, -0.2 * s, -0.95 * s)).Position
end
local function duckHead(duck: any): Vector3
	return node(duck, 3).Position
end
local function heroPart(hero: any, ...: string): BasePart?
	for _, name in ipairs({...}) do
		local part = hero.model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end
local function heroHand(hero: any): Vector3
	local hand = heroPart(hero, "RightHand", "Right Arm")
	return if hand then hand.Position else hero.root.Position + V3(0, 2, 0)
end
local function heroHands(hero: any): Vector3
	local r, l = heroPart(hero, "RightHand", "Right Arm"), heroPart(hero, "LeftHand", "Left Arm")
	if r and l then
		return (r.Position + l.Position) / 2 + hero.cf.LookVector * 0.9
	end
	return hero.root.Position + hero.cf.LookVector * 2 + V3(0, 0.6, 0)
end
local function heroHead(hero: any): Vector3
	local head = heroPart(hero, "Head")
	return if head then head.Position else hero.root.Position + V3(0, 1.5, 0)
end
local function screen(point: Vector3): Vector2
	local v = Camera:WorldToViewportPoint(point)
	return Vector2.new(v.X, v.Y)
end

-- Kamera folgt weich einem Ziel
local function chase(scene: any, getFocus: () -> Vector3, getEye: () -> Vector3, fov: number?, stiffness: number?)
	local eye, focus = nil, nil
	local k = stiffness or 8
	scene:shot(function(dt: number, _clock: number, realDt: number?)
		local e, f = getEye(), getFocus()
		if not eye then
			eye, focus = e, f
		else
			local a = 1 - math.exp(-(realDt or dt) * k)
			eye = eye:Lerp(e, a)
			focus = focus:Lerp(f, a)
		end
		return CFrame.lookAt(eye, focus), fov
	end)
end

-- Bewegung eines Darstellers (cf) mit optionalem Bogen
local function move(scene: any, actor: any, to: CFrame, duration: number, height: number?, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local from = actor.cf
	local h = height or 0
	return scene:animate(duration, function(a, t)
		actor.cf = from:Lerp(to, a) + V3(0, 4 * h * t * (1 - t), 0)
	end, style or Enum.EasingStyle.Linear, direction or Enum.EasingDirection.InOut)
end

-- Umgebung: Steuerung, HUD, CoreGui, Prompts, eigener Charakter ---------------------------------------
local function setControls(enabled: boolean)
	pcall(function()
		local playerModule = require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5) :: ModuleScript) :: any
		local controls = playerModule:GetControls()
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

local function setCharacterHidden(hidden: boolean)
	local character = LocalPlayer.Character
	if character then
		local value = if hidden then 1 else 0
		for _, item in ipairs(character:GetDescendants()) do
			if item:IsA("BasePart") or item:IsA("Decal") then
				item.LocalTransparencyModifier = value
			end
		end
	end
end

local function enterCinema(ctx: any)
	if ctx.env then
		return
	end
	local env = {core = {}}
	ctx.env = env
	for _, kind in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if kind ~= Enum.CoreGuiType.All then
			local ok, on = pcall(function()
				return StarterGui:GetCoreGuiEnabled(kind)
			end)
			if ok then
				env.core[kind] = on
			end
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	env.prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	setControls(false)
	local hooks = Cutscene.hooks
	if hooks.setHudVisible then
		pcall(hooks.setHudVisible, false)
	end
	if hooks.plotView then
		hooks.plotView.clickEnabled = false
	end
	if hooks.companion then
		hooks.companion.suppressLocal = true
	end
	if hooks.sfx and hooks.sfx.setMusicPaused then
		pcall(hooks.sfx.setMusicPaused, true)
	end
	ctx.hidden = true
	ctx.scene:every(function()
		setCharacterHidden(ctx.hidden)
		return ctx.hidden
	end, true)
end

local function leaveCinema(ctx: any)
	local env = ctx.env
	if not env or env.left then
		return
	end
	env.left = true
	for kind, on in pairs(env.core) do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(kind, on)
		end)
	end
	ProximityPromptService.Enabled = env.prompts ~= false
	setControls(true)
	local hooks = Cutscene.hooks
	if hooks.setHudVisible then
		pcall(hooks.setHudVisible, true)
	end
	if hooks.plotView then
		hooks.plotView.clickEnabled = true
	end
	if hooks.companion then
		hooks.companion.suppressLocal = false
	end
	ctx.hidden = false
	setCharacterHidden(false)
end

local function waitCharacter(): Model
	local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	if not LocalPlayer:HasAppearanceLoaded() then
		local done = false
		local connection = LocalPlayer.CharacterAppearanceLoaded:Connect(function()
			done = true
		end)
		local deadline = os.clock() + 6
		while not done and os.clock() < deadline do
			task.wait(0.1)
		end
		connection:Disconnect()
	end
	character = LocalPlayer.Character or character
	character:WaitForChild("HumanoidRootPart", 5)
	character:WaitForChild("Humanoid", 5)
	return character
end

-- Einstellungen (Lautstaerke, Partikel): vom Spielstand oder aus den Teleport-Daten
local function currentSettings(): any
	local store = Cutscene.hooks.store
	local data = store and store.data
	if data and type(data.settings) == "table" then
		return data.settings
	end
	local td = teleportData()
	if td and type(td.settings) == "table" then
		return td.settings
	end
	return {}
end

-- Kontext -------------------------------------------------------------------------------------------
local function makeContext(mode: string): any
	local scene = Cine.create()
	if mode == "landing" or mode == "arrive" then
		scene:fade(true, 0, WHITE)
	end
	scene:start()
	if Cutscene.bridge then
		Cutscene.bridge:Destroy()
		Cutscene.bridge = nil
	end
	local settings = currentSettings()
	if settings.language then require(Shared.DisplayText).setLanguage(settings.language) end
	-- Intro-Texte (Prolog, Untertitel, Tour, Ziel) in der eingestellten Sprache
	StoryData.apply(require(Shared.DisplayText).getLanguage())
	local quality = if settings.particles == false then 0.45 else 1
	return {mode = mode, scene = scene, stage = Stage.new(scene, quality), settings = settings, quality = quality}
end

local speaking: any = nil
local function speak(ctx: any, key: string, echo: boolean?): number
	local line = StoryData.LINES[key]
	if not line then
		return 0
	end
	local scene = ctx.scene
	local duration = Audio.say(key, echo)
	local shown = duration or math.max(1.8, #line.sub * 0.065)
	scene:subtitle(line.sub, shown + 0.3, StoryData.BOSS_NAME, BOSS_RED)
	local boss = ctx.boss
	if boss and not boss.dead then
		if duration then
			speaking = boss
			scene:after(duration + 0.1, function()
				if speaking == boss then
					speaking = nil
					boss.mouth = 0
				end
			end)
		else
			scene:animate(shown, function(_, t)
				boss.mouth = math.abs(sin(t * shown * 11)) * 0.65 * (1 - t ^ 6)
			end, Enum.EasingStyle.Linear)
		end
	end
	return shown
end

local function pop(ctx: any, minion: any)
	if minion.dead then
		return
	end
	local stage = ctx.stage
	local p = minion.cf.Position + V3(0, 2, 0)
	stage:burst(p, Color3.fromRGB(150, 60, 200), 10, "smoke")
	stage:burst(p, Color3.fromRGB(255, 80, 120), 18, "spark")
	stage:burst(p, Stage.PURPLE, 1, "ring")
	Audio.play("pop", 0.75, 1.2)
	minion:destroy()
end

-- Aufbau der Schlacht -------------------------------------------------------------------------------
local function setupBattle(ctx: any)
	local scene, stage = ctx.scene, ctx.stage
	Audio.init(ctx.settings)
	task.spawn(Audio.preload)
	Audio.prepareVoices(StoryData.LINES, StoryData.VOICE)
	stage.onThunder = function(distance: number)
		Audio.play("thunder", 0.85 + math.random() * 0.3, math.clamp(1.25 - distance / 500, 0.3, 1))
	end
	local light = Stage.BATTLE_LIGHT
	scene:applyLighting(light.lighting, light.atmosphere, light.bloom, false)
	stage:clouds(true)
	ctx.arena = stage:buildArena(V3(BOSS_X, 0, BOSS_Z))

	local boss = Actors.duck(scene, StoryData.BOSS, {mode = "proud", stiff = 70, damp = 4.5, breathe = 0.018, stepRate = 4, name = "OmegaKing"})
	boss.cf = groundAt(BOSS_X, BOSS_Z, 0, 40)
	boss:setEyes(0.3)
	ctx.boss = boss
	local puddle = Actors.duck(scene, StoryData.companionDef(DuckData.get(StoryData.COMPANION)), {mode = "stance", stiff = 180, damp = 8, name = "IntroPuddle"})
	puddle.cf = groundAt(5, 32, 3, BOSS_Z)
	ctx.puddle = puddle

	-- Kleine Teufelsenten kreisen um den Boss
	ctx.minions = {}
	for i = 1, 6 do
		local minion = Actors.duck(scene, StoryData.MINION, {mode = "fly", stiff = 220, damp = 10, name = "Minion" .. i})
		minion.orbit = {r = 30 + (i % 3) * 7, h = 26 + (i % 2) * 10 + i, a = i / 6 * TAU, speed = 0.5 + (i % 3) * 0.12}
		ctx.minions[i] = minion
	end
	scene:every(function(dt: number)
		if not ctx.minions then
			return false
		end
		local center = A(BOSS_X, 0, BOSS_Z)
		for _, minion in ipairs(ctx.minions) do
			local orbit = minion.orbit
			if orbit and not minion.dead then
				orbit.a += dt * orbit.speed
				local p = center + V3(cos(orbit.a) * orbit.r, orbit.h + sin(scene.clock * 2 + orbit.a) * 2, sin(orbit.a) * orbit.r)
				minion.cf = CFrame.lookAt(p, p + V3(-sin(orbit.a), 0, cos(orbit.a)))
			end
		end
		return ctx.minions ~= nil
	end)
	-- Lippen-Synchronisierung des Bosses mit der echten Stimme
	scene:every(function()
		if speaking and not speaking.dead then
			speaking.mouth = math.clamp(Audio.voiceLevel() * 9, 0, 1)
		end
		return true
	end, true)

	local character = waitCharacter()
	local hero = Actors.hero(scene, character)
	if not hero then
		error("Avatar konnte nicht dargestellt werden")
	end
	hero.cf = groundAt(-5, 34, -3, BOSS_Z)
	hero:loop("idle", 0)
	ctx.hero = hero
	local fill = Instance.new("PointLight")
	fill.Color = Color3.fromRGB(190, 205, 255)
	fill.Range = 14
	fill.Brightness = 1.3
	fill.Shadows = false
	fill.Parent = hero.root
	local warm = Instance.new("PointLight")
	warm.Color = Color3.fromRGB(255, 232, 170)
	warm.Range = 9
	warm.Brightness = 0.9
	warm.Shadows = false
	warm.Parent = puddle.model.PrimaryPart
	ctx.fills = {fill, warm}
	local under = stage:part({Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(A(BOSS_X, 3, BOSS_Z + 14))}, ctx.arena.model)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(170, 70, 255)
	glow.Range = 60
	glow.Brightness = 1.4
	glow.Shadows = false
	glow.Parent = under
	scene:camera(true)
end

local function teardownBattle(ctx: any)
	if ctx.arena then
		ctx.arena:destroy()
		ctx.arena = nil
	end
	if ctx.boss then
		ctx.boss:destroy()
		ctx.boss = nil
	end
	if ctx.minions then
		for _, minion in ipairs(ctx.minions) do
			if not minion.dead then
				minion:destroy()
			end
		end
		ctx.minions = nil
	end
	if ctx.portal then
		ctx.portal:destroy()
		ctx.portal = nil
	end
	if ctx.tunnel then
		ctx.tunnel:destroy()
		ctx.tunnel = nil
	end
	for _, item in ipairs(ctx.fills or {}) do
		item:Destroy()
	end
	ctx.fills = nil
	for _, tween in ipairs(ctx.tweens or {}) do
		tween:Cancel()
	end
	ctx.tweens = nil
	ctx.stage:clouds(false)
	ctx.scene:restoreLighting()
	ctx.scene:slowmo(1, 50)
	ctx.scene:speedLines(0)
	ctx.scene:focus(nil)
	ctx.scene.cam.roll = 0
	Audio.slowmo(false)
end

-- Titel -------------------------------------------------------------------------------------------
local function runTitle(ctx: any)
	setState("title")
	local scene, stage = ctx.scene, ctx.stage
	Audio.loop("thunderAmb", true, 2)
	Audio.loop("hell", true, 3)
	scene:path({A(-170, 95, 280), A(-120, 72, 205)}, {A(0, 26, -40), A(0, 24, -46)}, 11, 58, 54)
	TweenService:Create(scene.cover, TweenInfo.new(3, Enum.EasingStyle.Sine), {BackgroundTransparency = 0.55}):Play()
	hold(scene, 0.8)
	scene:line(StoryData.PROLOGUE[1], 3.3, {size = 34, position = UDim2.fromScale(0.5, 0.46)})
	task.delay(0.5, function()
		scene:glint(scene.text, UDim2.fromScale(0.3, 0.44), 46, nil, 1.3)
	end)
	task.delay(1.4, function()
		scene:glint(scene.text, UDim2.fromScale(0.71, 0.49), 34, nil, 1.1)
	end)
	hold(scene, 3.1)
	stage:skyBolt()
	scene:flash(Color3.fromRGB(255, 40, 60), 0.03, 0.5, 0.75)
	scene:line(StoryData.PROLOGUE[2], 3.3, {size = 34, position = UDim2.fromScale(0.5, 0.46), color = Color3.fromRGB(255, 214, 214)})
	hold(scene, 3.1)
	-- Titelkarte
	Audio.play("braam")
	local sigil = scene:sigil(300, Color3.fromRGB(255, 70, 90))
	scene:every(function(dt: number)
		if not sigil.Parent then
			return false
		end
		sigil.Rotation += dt * 9
		return true
	end, true)
	local title = scene:title(StoryData.TITLE, {size = 56, glow = Color3.fromRGB(255, 80, 100)})
	stage:skyBolt()
	scene:shake(0.3)
	TweenService:Create(scene.cover, TweenInfo.new(0.6), {BackgroundTransparency = 0.3}):Play()
	task.delay(0.9, function()
		scene:glint(scene.text, UDim2.fromScale(0.62, 0.45), 56, nil, 1.2)
	end)
	hold(scene, 3.3)
	scene:fadeOut(title, 0.8)
	scene:fadeOut(sigil, 0.8)
	hold(scene, 0.5)
end

-- Szene 1: The Final Battle -----------------------------------------------------------------------------
local function runReveal(ctx: any)
	setState("reveal")
	local scene, stage, boss, hero, puddle = ctx.scene, ctx.stage, ctx.boss, ctx.hero, ctx.puddle
	Audio.music("battle", 2.5)
	Audio.loop("drone", true, 3, 0.7)
	TweenService:Create(scene.cover, TweenInfo.new(1.6, Enum.EasingStyle.Sine), {BackgroundTransparency = 1}):Play()
	scene:letterbox(true, 1.4)
	hero:style("ready", 1, 4)
	-- 1A: Weite Kranfahrt ueber das Schlachtfeld auf die drei zu
	scene:path({A(-96, 80, 196), A(-62, 52, 146), A(-28, 20, 88), A(-13, 9, 62)},
		{A(0, 34, -36), A(0, 28, -32), A(0, 20, -20), A(-1, 9, 4)}, 6.6, 62, 50)
	hold(scene, 6.6)
	-- 1B: Untersicht hinter den Helden, die Augen des Koenigs gluehen auf
	scene:path({A(-10, 2.4, 48), A(-6.5, 3, 42.5)}, {A(0, 24, -30), A(0, 27, -30)}, 3.4, 46, 42)
	hold(scene, 0.9)
	boss:setEyes(1.8)
	boss:setMode("roar", 0.15)
	boss:stretch(0.12)
	boss:wobble(0, 0.6)
	Audio.play("roar")
	Audio.later(0.1, "growl", 0.8)
	scene:shake(0.6)
	scene:kick(5)
	scene:flash(Color3.fromRGB(255, 30, 50), 0.04, 0.5, 0.65)
	stage:burst(bossEyes(boss), Color3.fromRGB(255, 60, 60), 30, "spark")
	ctx.arena.crackBoost = 1
	scene:animate(1.6, function(a)
		if ctx.arena then
			ctx.arena.crackBoost = 1 - a
		end
	end)
	puddle.add.wing = -0.7
	hero:style("brace", 0.8, 8)
	scene:after(1.4, function()
		puddle.add.wing = nil
		hero:style("ready", 1, 4)
	end)
	hold(scene, 2.4)
	-- 1C: Der Koenig von vorn: erst die Namenskarte, dann seine ersten Worte
	boss:setMode("proud", 0.4)
	local eyes = bossEyes(boss)
	scene:path({A(22, 18, 34), A(16, 21, 26)}, {eyes + V3(0, 2, 0), eyes + V3(0, 3, 0)}, 6.4, 36, 32)
	scene:bossCard(StoryData.BOSS_NAME, StoryData.BOSS_TITLE or "", BOSS_RED, 2.9)
	Audio.play("impact", 0.8)
	hold(scene, 2.7)
	local d = speak(ctx, "reveal")
	hold(scene, math.max(2.6, d + 0.3))
end

-- Szene 2: The Fight (ca. 20 Sekunden) -------------------------------------------------------------------
local function knockback(ctx: any, distance: number, duration: number)
	local scene, hero, puddle = ctx.scene, ctx.hero, ctx.puddle
	local hFrom, pFrom = hero.cf, puddle.cf
	local hTo = hFrom + V3(0, 0, distance)
	local pTo = pFrom + V3(0, 0, distance * 0.9)
	hero:style("hurt", 1, 20)
	puddle:setMode("flail", 0.05)
	scene:animate(duration, function(a, t)
		hero.cf = hFrom:Lerp(hTo, a) + V3(0, 3 * 4 * t * (1 - t), 0)
		hero.offset = Angles(-sin(t * math.pi) * 1.0, 0, 0)
		puddle.cf = pFrom:Lerp(pTo, a) + V3(0, 3.5 * 4 * t * (1 - t), 0)
		puddle.tumble = Angles(-t * TAU, 0, 0)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

local function runFight(ctx: any)
	setState("fight")
	local scene, stage, boss, hero, puddle = ctx.scene, ctx.stage, ctx.boss, ctx.hero, ctx.puddle
	local bossGround = A(BOSS_X, 0, BOSS_Z)

	-- Schlag 1: Puddle stuermt los und prallt am Schild ab
	puddle:setMode("run", 0.1)
	puddle.stepRate = 13
	Audio.play("quack", 1.15, 1.1)
	move(scene, puddle, groundAt(4, 12, 2, BOSS_Z), 1.0, 0, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	chase(scene, function()
		return puddle.cf.Position + V3(0, 2, -8)
	end, function()
		return puddle.cf.Position + V3(-16, 4, 4)
	end, 50, 10)
	hold(scene, 1.0)
	local shieldCenter = node(boss, 2).Position
	local shield = stage:shield(shieldCenter, 31, Stage.PURPLE)
	Audio.play("glass", 1.3, 0.5)
	puddle:setMode("fly", 0.1)
	puddle:trail(true, Stage.GOLD)
	Audio.play("wings")
	Audio.play("swing", 1.2)
	local impactPoint = shieldCenter + (A(2, 13, 14) - shieldCenter).Unit * 31
	local jumpFrom = puddle.cf
	local jumpTo = CFrame.lookAt(impactPoint - V3(0, 1.6, 0), impactPoint - V3(0, 1.6, 0) + (shieldCenter - impactPoint) * V3(1, 0, 1))
	scene:animate(0.55, function(_, t)
		puddle.cf = jumpFrom:Lerp(jumpTo, t) + V3(0, 3 * 4 * t * (1 - t), 0)
		puddle.tumble = Angles(0, t * TAU * 3, 0)
	end, Enum.EasingStyle.Linear)
	chase(scene, function()
		return puddle.cf.Position + V3(0, 4, -10)
	end, function()
		return puddle.cf.Position + V3(-6, 4, 11)
	end, 54, 12)
	hold(scene, 0.55)
	shield:hit(impactPoint, Stage.GOLD)
	scene:impact("void", screen(impactPoint), 0.07)
	scene:shake(0.5)
	scene:kick(-6)
	Audio.play("impact")
	Audio.play("glass")
	Audio.play("thud", 1.3)
	stage:burst(impactPoint, Stage.GOLD, 40, "spark")
	stage:burst(impactPoint, WHITE, 3, "core")
	puddle:squash(0.5)
	puddle:trail(false)
	puddle.tumble = CFrame.identity
	scene:slowmo(0.15, 40)
	scene:after(0.05, function()
		scene:slowmo(1, 6)
	end)
	scene:cut(CFrame.lookAt(impactPoint + V3(-12, 2, 7), impactPoint), 50)
	hold(scene, 0.12)
	puddle:setMode("flail", 0.05)
	local bounceFrom = puddle.cf
	local bounceTo = groundAt(9, 27, 0, BOSS_Z)
	scene:animate(0.95, function(_, t)
		puddle.cf = bounceFrom:Lerp(bounceTo, t) + V3(0, 8 * 4 * t * (1 - t), 0)
		puddle.tumble = Angles(-t * TAU, 0, 0)
	end, Enum.EasingStyle.Linear)
	scene:path({A(-26, 9, 44), A(-22, 8, 40)}, {A(4, 7, 10), A(7, 3, 22)}, 1.2, 55, 55)
	hold(scene, 0.95)
	puddle.tumble = CFrame.identity
	puddle.cf = bounceTo
	puddle:squash(0.55)
	puddle:wobble(0.4, 0)
	puddle:setMode("dizzy", 0.1)
	Audio.play("bodyfall", 1.5)
	Audio.play("wobble", 1.1, 0.7)
	stage:burst(puddle.cf.Position + V3(0, 0.5, 0), DUST, 10, "dust")
	shield:destroy(0.6)
	boss.add.headYaw = 0.22
	hold(scene, 0.6)
	puddle:setMode("stance", 0.3)
	scene:path({A(-12, 4, 44), A(-8, 4.5, 41)}, {A(-4, 4, 30), A(-2, 8, 0)}, 1.2, 50, 46)
	hero:style("ready", 1, 6)
	hold(scene, 0.9)
	boss.add.headYaw = nil

	-- Schlag 2: Der Spieler greift mit einer Energiekugel an
	hero:release(10)
	hero:loop("run", 0.12, 1.25)
	Audio.play("whoosh", 0.9)
	move(scene, hero, groundAt(-3, 8, -1, BOSS_Z), 1.25, 0, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	chase(scene, function()
		return hero.root.Position + hero.cf.LookVector * 20 + V3(0, 4, 0)
	end, function()
		return hero.root.Position - hero.cf.LookVector * 10 + hero.cf.RightVector * 3.5 + V3(0, 3.5, 0)
	end, 58, 9)
	hold(scene, 1.25)
	hero:act("jump", 0.05, 1)
	hero:loop("fall", 0.2)
	hero:style("windup", 1, 14)
	move(scene, hero, groundAt(-2, 0, -1, BOSS_Z) + V3(0, 15, 0), 0.7, 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local orb = stage:orb(Stage.GOLD, 0.3, {rate = 90})
	local orbFollow = scene:every(function()
		if not orb.alive then
			return false
		end
		orb:set(heroHand(hero) + V3(0, 1.2, 0))
		return true
	end)
	scene:animate(0.7, function(a)
		orb.radius = 0.3 + 2.2 * a
	end)
	Audio.play("zip", 1.1)
	Audio.play("sparkle", 0.9)
	scene:path({A(-26, 5, 10), A(-22, 9, 4)}, function()
		return hero.root.Position + V3(0, 2, 0)
	end, 0.75, 50, 46)
	hold(scene, 0.7)
	scene:remove(orbFollow)
	hero:act("toolslash", 0.05, 1.3)
	hero:style("punch", 1, 18)
	Audio.play("swing", 1.1)
	local throwFrom = orb.position
	local throwTo = bossHead(boss) - V3(0, 2, 0)
	scene:animate(0.42, function(a)
		orb:set(throwFrom:Lerp(throwTo, a))
	end, Enum.EasingStyle.Linear)
	scene:after(0.2, function()
		boss:setMode("swat", 0.05)
		Audio.play("swing", 0.55, 1.2)
	end)
	scene:cut(CFrame.lookAt(A(48, 20, -4), A(0, 18, -18)), 52)
	hold(scene, 0.42)
	local hitPoint = orb.position
	stage:burst(hitPoint, Stage.GOLD, 30, "spark")
	Audio.play("thud", 0.9)
	scene:shake(0.35)
	boss:wobble(0.5, 0)
	boss:pulse(-0.6)
	local away = A(110, 70, -140)
	scene:animate(0.55, function(a)
		orb:set(hitPoint:Lerp(away, a), 2.4 * (1 - a * 0.4))
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	scene:after(0.55, function()
		stage:explosion(away, Stage.GOLD, 3.2)
		orb:destroy()
		Audio.later(0.25, "boom", 1.1, 0.7)
	end)
	-- Gegenschlag: eine Druckwelle trifft den Spieler in der Luft
	local heroAir = hero.root.Position
	local chest = node(boss, 2).Position
	stage:slash(CFrame.lookAt(chest + V3(0, 2, 8), heroAir), Stage.PURPLE, 9, (heroAir - chest).Magnitude - 8, 0.32)
	Audio.play("swing", 0.7)
	hold(scene, 0.32)
	scene:impact("spikes", screen(heroAir), 0.09)
	hero:flash(WHITE, 0.08)
	scene:slowmo(0.22, 40)
	scene:after(0.07, function()
		scene:slowmo(1, 5)
	end)
	Audio.play("impact")
	Audio.play("sonic", 1.2)
	hero:style("hurt", 1, 20)
	hero:trail(true)
	local flyFrom = hero.cf
	local landAt = groundAt(-7, 31, -5, BOSS_Z)
	scene:animate(1.0, function(_, t)
		hero.cf = flyFrom:Lerp(landAt, t) + V3(0, 7 * 4 * t * (1 - t), 0)
		hero.offset = Angles(-t * TAU, 0, 0)
	end, Enum.EasingStyle.Linear)
	chase(scene, function()
		return hero.root.Position
	end, function()
		return hero.root.Position + V3(-22, 6, -6)
	end, 55, 7)
	hold(scene, 1.0)
	hero.offset = CFrame.identity
	hero.cf = landAt
	hero:trail(false)
	hero:style("kneel", 1, 14)
	hero:loop("idle", 0.2)
	Audio.play("bodyfall")
	scene:shake(0.3)
	stage:burst(landAt.Position + V3(0, 0.5, 0), DUST, 14, "dust")
	boss:setMode("proud", 0.3)
	scene:cut(CFrame.lookAt(A(-16, 1.8, 41), hero.root.Position + V3(0, 0.5, 0)), 48)
	hold(scene, 0.8)
	hero:style("ready", 1, 5)

	-- Schlag 3: Der Koenig springt und stampft: Schockwelle ueber die ganze Arena
	scene:path({A(-72, 5, 6), A(-66, 6, 2)}, {A(0, 16, -26), A(0, 18, -26)}, 3.4, 56, 54)
	boss:setMode("crouch", 0.15)
	boss:squash(0.16)
	Audio.play("growl")
	hold(scene, 0.35)
	boss:setMode("charge", 0.1)
	boss:stretch(0.28)
	Audio.play("wings", 0.6)
	local base = boss.cf
	scene:animate(1.0, function(_, t)
		boss.cf = base + V3(0, 26 * 4 * t * (1 - t), 0)
	end, Enum.EasingStyle.Linear)
	hold(scene, 1.0)
	boss.cf = base
	boss:setMode("proud", 0.2)
	boss:squash(0.42)
	Audio.play("bigBoom")
	Audio.play("wobble", 0.55, 1.4)
	Audio.play("impact")
	scene:shake(0.95)
	scene:kick(9)
	stage:shockwave(base * CF(0, 0.8, 0), Stage.PURPLE, 140, 1.5, {thickness = 2.6, height = 3.2})
	stage:debris(base.Position + V3(0, 1, 0), 26, {floor = base.Y + 0.5, spread = 22, speedMin = 30, speedMax = 70})
	stage:burst(base.Position + V3(0, 2, 0), DUST, 30, "dust")
	ctx.arena.crackBoost = 1
	scene:animate(1.4, function(a)
		if ctx.arena then
			ctx.arena.crackBoost = 1 - a
		end
	end)
	scene:after(0.22, function()
		hero:act("jump", 0.05)
		local f = hero.cf
		scene:animate(0.75, function(_, t)
			hero.cf = f + V3(0, 6 * 4 * t * (1 - t), 0)
		end, Enum.EasingStyle.Linear)
		puddle:setMode("fly", 0.05)
		local g = puddle.cf
		scene:animate(0.75, function(_, t)
			puddle.cf = g + V3(0, 5 * 4 * t * (1 - t), 0)
		end, Enum.EasingStyle.Linear)
		Audio.play("whoosh", 1.2, 0.6)
	end)
	scene:after(0.97, function()
		puddle:setMode("stance", 0.2)
		puddle:squash(0.3)
	end)
	hold(scene, 0.2)
	scene:path({A(-4, 1.4, 50), A(-3, 2.2, 46)}, {A(0, 4, 0), A(0, 6, 10)}, 1.4, 60, 58)
	hold(scene, 1.4)

	-- Schlag 4: Teufelsenten stuerzen sich herab, Puddle quakt sie weg
	local divers = {ctx.minions[1], ctx.minions[3], ctx.minions[5]}
	local center = (hero.cf.Position + puddle.cf.Position) / 2
	local angle = rad(200)
	scene:shot(function(dt: number)
		angle += dt * 0.6
		return CFrame.lookAt(center + V3(cos(angle) * 17, 6, sin(angle) * 17), center + V3(0, 4, -4)), 56
	end)
	for i, minion in ipairs(divers) do
		scene:after((i - 1) * 0.28, function()
			if minion.dead then
				return
			end
			minion.orbit = nil
			local from = minion.cf.Position
			local target = if i == 3 then hero.root.Position else puddle.cf.Position + V3(0, 1, 0)
			local stop = target + (from - target).Unit * 7
			scene:animate(0.55, function(a)
				if not minion.dead then
					minion.cf = CFrame.lookAt(from:Lerp(stop, a), target)
				end
			end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Audio.play("whoosh", 1.4, 0.5)
		end)
	end
	local function quackAt(target: any)
		if target.dead then
			return
		end
		puddle:face(target.cf.Position)
		puddle:setMode("quack", 0.05)
		stage:sonic(CFrame.lookAt(beakTip(puddle), target.cf.Position + V3(0, 2, 0)), Color3.fromRGB(255, 240, 160), 4, 12, 0.5)
		Audio.play("quack", 0.85, 1.3)
		Audio.play("sonic", 1.4, 0.6)
	end
	scene:after(0.45, function()
		quackAt(divers[1])
	end)
	scene:after(0.75, function()
		pop(ctx, divers[1])
	end)
	scene:after(0.85, function()
		quackAt(divers[2])
	end)
	scene:after(1.15, function()
		pop(ctx, divers[2])
	end)
	scene:after(1.0, function()
		if divers[3].dead then
			return
		end
		hero:face(divers[3].cf.Position)
		hero:act("toolslash", 0.05, 1.4)
		hero:style("punch", 1, 18)
		Audio.play("swing", 1.3)
	end)
	scene:after(1.15, function()
		local minion = divers[3]
		if minion.dead then
			return
		end
		local p = minion.cf.Position + V3(0, 2, 0)
		stage:burst(p, Stage.GOLD, 24, "spark")
		stage:burst(p, WHITE, 2, "core")
		scene:shake(0.25)
		Audio.play("thud", 1.4)
		local from = minion.cf.Position
		local away = from + (from - hero.root.Position) * V3(1, 0, 1) * 4 + V3(0, 25, 0)
		minion:setMode("flail")
		scene:animate(0.8, function(a, t)
			if not minion.dead then
				minion.cf = CFrame.new(from:Lerp(away, a)) * Angles(t * 12, t * 9, 0)
			end
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		scene:after(0.8, function()
			pop(ctx, minion)
		end)
	end)
	hold(scene, 2.2)
	hero:style("ready", 1, 6)
	hero:face(A(BOSS_X, 0, BOSS_Z))
	puddle:face(A(BOSS_X, 0, BOSS_Z))
	puddle:setMode("stance", 0.2)

	-- Schlag 5: Strahlen-Duell, der Koenig drueckt alles zurueck
	setState("clash")
	hero:style("beam", 1, 10)
	puddle:setMode("shoot", 0.15)
	boss:setMode("shoot", 0.3)
	scene:path({A(-74, 11, 10), A(-67, 12, 6)}, {A(0, 11, 8), A(0, 12, 6)}, 2.6, 50, 46)
	local orbA = stage:orb(Stage.GOLD, 0.2, {rate = 80})
	local orbB = stage:orb(Stage.GOLD, 0.2, {rate = 60})
	local orbC = stage:orb(Stage.PURPLE, 0.5, {rate = 90})
	local charge = scene:every(function()
		orbA:set(heroHands(hero))
		orbB:set(beakTip(puddle))
		orbC:set(beakTip(boss))
		return true
	end)
	scene:animate(0.8, function(a)
		orbA.radius = 0.2 + 1.0 * a
		orbB.radius = 0.2 + 0.8 * a
		orbC.radius = 0.5 + 3 * a
	end)
	Audio.play("riser", 1.5)
	Audio.play("zip", 0.8)
	hold(scene, 0.8)
	scene:remove(charge)
	local beamA = stage:beam(Stage.GOLD, 1.6)
	local beamB = stage:beam(Stage.GOLD, 1.3)
	local beamC = stage:beam(Stage.PURPLE, 5.5)
	local clash = stage:orb(Color3.fromRGB(255, 230, 255), 2.4, {rate = 140, coreTint = 0.1})
	local bias = 0.5
	local zap = 0
	local struggle = scene:every(function(dt: number)
		local hands, beak, bossBeak = heroHands(hero), beakTip(puddle), beakTip(boss)
		local clashPos = ((hands + beak) / 2):Lerp(bossBeak, bias)
		beamA:set(hands, clashPos)
		beamB:set(beak, clashPos)
		beamC:set(bossBeak, clashPos)
		orbA:set(hands)
		orbB:set(beak)
		orbC:set(bossBeak)
		clash:set(clashPos)
		zap -= dt
		if zap <= 0 then
			zap = 0.09
			stage:burst(clashPos, if math.random() < 0.5 then Stage.GOLD else Stage.PURPLE, 10, "spark")
			if math.random() < 0.55 then
				stage:lightning(clashPos, clashPos + V3(math.random(-12, 12), math.random(-6, 10), math.random(-12, 12)), Color3.fromRGB(240, 200, 255), 0.35, 0.12, {segments = 6})
			end
		end
		return true
	end)
	Audio.play("sonic", 0.9)
	Audio.play("zap")
	Audio.loop("plasma", true, 0.3, 1.2)
	Audio.loop("rumble", true, 0.5)
	scene:shake(0.4)
	local clashStart = scene.clock
	local push = scene:every(function()
		bias = 0.5 + sin((scene.clock - clashStart) * 3.2) * 0.07
		scene.cam.trauma = math.max(scene.cam.trauma, 0.18)
		return true
	end)
	hold(scene, 1.0)
	-- Ueber die Schulter des Spielers: der goldene Strahl gegen den violetten
	local face = heroHead(hero)
	local shoulder = face - hero.cf.LookVector * 4.5 + hero.cf.RightVector * 2.2 + V3(0, 0.9, 0)
	scene:cut(CFrame.lookAt(shoulder, face:Lerp(beakTip(boss), 0.5)), 48)
	hero:flash(Color3.fromRGB(255, 220, 120), 0.8, true)
	Audio.play("zap", 1.3, 0.6)
	hold(scene, 0.8)
	local bh = bossHead(boss)
	scene:cut(CFrame.lookAt(bh + boss.cf.LookVector * 30 + V3(8, -6, 0), bh), 36)
	boss.add.headYaw = 0.12
	Audio.play("growl", 1.1, 0.6)
	hold(scene, 0.8)
	boss.add.headYaw = nil
	scene:remove(push)
	scene:cut(CFrame.lookAt(A(-70, 10, 8), A(0, 10, 8)), 50)
	beamC.width = 8
	Audio.play("riser", 1.8, 0.7)
	scene:animate(0.45, function(a)
		bias = 0.43 - 0.43 * a
		beamA.power = 1 - a * 0.7
		beamB.power = 1 - a * 0.7
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	hold(scene, 0.45)
	scene:remove(struggle)
	for _, item in ipairs({beamA, beamB, beamC, clash, orbA, orbB, orbC}) do
		item:destroy()
	end
	Audio.loop("plasma", false, 0.3)
	Audio.loop("rumble", false, 1)
	local blastAt = (hero.cf.Position + puddle.cf.Position) / 2 + V3(0, 2, -3)
	stage:explosion(blastAt, Stage.PURPLE, 2.4, {ground = V3(blastAt.X, ARENA.Y, blastAt.Z)})
	scene:flash(WHITE, 0.04, 0.35)
	scene:shake(0.85)
	scene:kick(8)
	Audio.play("boom")
	Audio.play("impact")
	puddle:setMode("flail", 0.05)
	knockback(ctx, 8, 0.7)
	hold(scene, 0.75)
	hero.offset = CFrame.identity
	puddle.tumble = CFrame.identity
	hero:style("kneel", 1, 10)
	hero:loop("idle", 0.2)
	puddle:setMode("dizzy", 0.1)
	puddle:squash(0.4)

	-- Schlag 6: Gelaechter und Spott
	setState("taunt")
	scene:path({A(-7, 1.8, 47), A(-5, 2.4, 44)}, {A(0, 24, -30), A(0, 27, -30)}, 4.5, 50, 44)
	boss:setMode("laugh", 0.2)
	local d1 = speak(ctx, "laugh")
	hold(scene, math.max(1.6, d1 * 0.9))
	local bh2 = bossHead(boss)
	local look = boss.cf.LookVector
	scene:path({bh2 + look * 34 + V3(-6, -8, 0), bh2 + look * 28 + V3(-3, -6, 0)}, {bh2, bh2}, 3, 40, 36)
	boss:setMode("proud", 0.3)
	local d2 = speak(ctx, "mock")
	hold(scene, math.max(1.8, d2 + 0.3))
end

-- Szene 3: The Defeat ---------------------------------------------------------------------------------
local function runDefeat(ctx: any)
	setState("defeat")
	local scene, stage, boss, hero, puddle = ctx.scene, ctx.stage, ctx.boss, ctx.hero, ctx.puddle
	boss:setMode("charge", 0.3)
	boss.capeLift = -0.5
	local base = boss.cf
	scene:animate(2.4, function(a)
		boss.cf = base + V3(0, 9 * a, 0)
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local circle = stage:magicCircle(CFrame.new(A(BOSS_X, 0.32, BOSS_Z)), 44, Color3.fromRGB(255, 50, 90))
	local dark = stage:orb(Color3.fromRGB(150, 40, 255), 0.6, {rate = 160, coreTint = 0.15})
	local orbFollow = scene:every(function()
		if not dark.alive then
			return false
		end
		dark:set(beakTip(boss) + boss.cf.LookVector * (6 + dark.radius))
		return true
	end)
	scene:animate(3.0, function(a)
		dark.radius = 0.6 + 8.4 * a
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	-- Felsbrocken heben ab und kreisen
	local rocks = {}
	for i = 1, 12 do
		local a = i / 12 * TAU
		local r = 30 + (i % 3) * 8
		local s = 2 + (i % 4)
		local rock = stage:part({Size = V3(s, s * 0.8, s), Color = Color3.fromRGB(46, 40, 58), Material = Enum.Material.Plastic, CFrame = CFrame.new(A(BOSS_X + cos(a) * r, 0.5, BOSS_Z + sin(a) * r))})
		rock.TopSurface = Enum.SurfaceType.Studs
		table.insert(rocks, {part = rock, a = a, r = r, h = 8 + (i % 5) * 5, spin = (i % 2) * 2 - 1})
	end
	local lift = 0
	scene:animate(2.6, function(a)
		lift = a
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local rockUpdater = scene:every(function(dt: number)
		for _, rock in ipairs(rocks) do
			rock.a += dt * 0.5 * rock.spin
			rock.part.CFrame = CFrame.new(A(BOSS_X + cos(rock.a) * rock.r, 0.5 + rock.h * lift + sin(scene.clock * 2 + rock.r) * lift, BOSS_Z + sin(rock.a) * rock.r))
				* Angles(scene.clock * 0.7, scene.clock * rock.spin, 0)
		end
		return true
	end)
	scene:tint({TintColor = Color3.fromRGB(205, 160, 255), Saturation = -0.3, Contrast = 0.25}, 2.4)
	TweenService:Create(Lighting, TweenInfo.new(2.4), {ExposureCompensation = 0.05}):Play()
	Audio.play("riser", 0.8)
	Audio.loop("rumble", true, 1.5, 1.2)
	Audio.play("growl", 0.7)
	ctx.arena.storm = false
	scene:animate(2.5, function(a)
		if ctx.arena then
			ctx.arena.crackBoost = a
		end
	end)
	for _, at in ipairs({0.5, 1.3, 2.1}) do
		scene:after(at, function()
			stage:skyBolt()
		end)
	end
	scene:path({A(-46, 5, 46), A(-32, 8, 32)}, function()
		return dark.position:Lerp(bossHead(boss), 0.4) - V3(0, 4, 0)
	end, 3.0, 56, 48)
	hold(scene, 3.0)

	-- Nahaufnahme der Augen
	setState("eyes")
	local s = unit(boss)
	local headCF = node(boss, 3)
	local eye = (headCF * CF(0, 0.28 * s, -1.05 * s)).Position
	local forward = headCF.LookVector
	scene:path({eye + forward * 31 + V3(0, 0.6, 0), eye + forward * 24 + V3(0, 0.4, 0)}, {eye + V3(0, 1, 0), eye + V3(0, 1, 0)}, 3.0, 28, 24)
	scene:focus(26, 8, 0.85)
	boss:setEyes(2.6)
	Audio.play("crack")
	Audio.play("zap", 0.7)
	scene:shake(0.15)
	scene:after(0.15, function()
		for side = -1, 1, 2 do
			local p = screen((node(boss, 3) * CF(side * 0.5 * s, 0.28 * s, -1.06 * s)).Position)
			local view = Camera.ViewportSize
			scene:glint(scene.text, UDim2.fromScale(p.X / view.X, p.Y / view.Y), 90, Color3.fromRGB(255, 120, 120), 1.1)
		end
	end)
	local d = speak(ctx, "charge")
	hold(scene, math.max(2.4, d + 0.25))
	scene:focus(nil)

	-- Entfesselung
	setState("blast")
	scene:cut(CFrame.lookAt(A(-5, 5, 54), dark.position), 58)
	scene:impact("void", nil, 0.07)
	Audio.play("braam")
	task.delay(0.08, function()
		scene:impact("spikes", nil, 0.07)
	end)
	task.delay(0.16, function()
		scene:impact("void", nil, 0.06)
	end)
	hold(scene, 0.22)
	scene:remove(orbFollow)
	local mega = stage:beam(Color3.fromRGB(160, 50, 255), 14)
	local from = dark.position
	local targetPos = (hero.cf.Position + puddle.cf.Position) / 2 + V3(0, 2, 0)
	scene:animate(0.28, function(a)
		mega:set(from, from:Lerp(targetPos, a))
		dark.radius = 9 * (1 - a * 0.6)
		dark:set(from)
	end, Enum.EasingStyle.Linear)
	Audio.play("sonic", 0.8)
	Audio.play("zap", 0.6)
	hold(scene, 0.28)
	dark:destroy()
	stage:explosion(targetPos, Color3.fromRGB(170, 60, 255), 3, {ground = V3(targetPos.X, ARENA.Y, targetPos.Z)})
	stage:blast(targetPos, WHITE, 15, 0.5)
	scene:flash(WHITE, 0.06, 0.6)
	scene:shake(1)
	scene:kick(14)
	Audio.play("bigBoom")
	Audio.play("impact")
	Audio.play("boom", 0.8)
	circle:destroy(1.5)
	scene:remove(rockUpdater)
	for _, rock in ipairs(rocks) do
		rock.part:Destroy()
	end
	stage:debris(targetPos, 20, {floor = ARENA.Y + 0.5, speedMin = 40, speedMax = 90})
	scene:after(0.1, function()
		mega:destroy()
	end)
	-- Erst werden beide aus der Explosion geschleudert, dann friert die Zeit fast ein
	scene:after(0.12, function()
		scene:slowmo(0.12, 25)
		Audio.slowmo(true, 0.6)
	end)
	scene:blurPulse(12, 1.5)
	scene:speedLines(0.55)
	hero:style("flail", 1, 16)
	hero:loop("fall", 0.1)
	hero:trail(true)
	puddle:setMode("flail", 0.05)
	puddle:trail(true, WHITE, 0.4)
	boss:setMode("proud", 0.5)
	boss.capeLift = 0
	local hover = boss.cf
	scene:animate(1.6, function(a)
		boss.cf = hover:Lerp(base, a)
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	-- Flugbahn: hoch und weit zurueck, Richtung Portal
	local hStart, pStart = hero.cf, puddle.cf
	local portalCenter = PORTAL_CENTER
	local flight = {f = 0}
	ctx.flight = flight
	scene:every(function(dt: number)
		if flight.stop then
			return false
		end
		flight.f = math.min(1, flight.f + dt / 1.6)
		local u = 1 - (1 - flight.f) ^ 2.2
		local function path(start: CFrame, side: number): CFrame
			local p0 = start.Position
			local p1 = portalCenter + V3(side * 3, -3, -14)
			local pos = p0:Lerp(p1, u) + V3(0, 18 * sin(u * math.pi) * (1 - u * 0.5), 0)
			return CFrame.lookAt(pos, pos - (p1 - p0) * V3(1, 0, 1))
		end
		hero.cf = path(hStart, -1)
		hero.offset = Angles(-u * 5, u * 2, 0)
		puddle.cf = path(pStart, 1)
		puddle.tumble = Angles(u * 7, u * 3, 0)
		return flight.f < 1
	end)
	chase(scene, function()
		return (hero.root.Position + puddle.cf.Position) / 2
	end, function()
		return (hero.root.Position + puddle.cf.Position) / 2 + V3(-17, 3, -7)
	end, 50, 6)
	scene:roll(rad(-7), 2)
	hold(scene, 0.22)
end

-- Szene 4: The Portal -------------------------------------------------------------------------------
local function runPortal(ctx: any)
	setState("portal")
	local scene, stage, hero, puddle = ctx.scene, ctx.stage, ctx.hero, ctx.puddle
	local center = PORTAL_CENTER
	local portal = stage:portal(CFrame.lookAt(center, center + V3(0, 0, 100)), 16, {
		Color3.fromRGB(160, 90, 255), Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 220, 140),
	})
	ctx.portal = portal
	portal:openUp(1.1)
	stage:burst(center, Color3.fromRGB(150, 220, 255), 2, "ring")
	stage:burst(center, WHITE, 30, "star")
	Audio.play("chime", 0.9)
	Audio.play("rare", 0.8)
	Audio.play("zip", 0.7)
	Audio.play("sparkle", 0.8)
	Audio.music("portal", 2.5)
	scene:slowmo(0.35, 4)
	scene:roll(0, 1)
	scene:speedLines(0.2)
	-- Seitenansicht: links die beiden im Flug, rechts oeffnet sich das Portal hinter ihnen
	scene:path({center + V3(-50, -8, -46), center + V3(-44, -5, -36)}, function()
		local mid = (hero.root.Position + puddle.cf.Position) / 2
		return mid:Lerp(center, 0.5)
	end, 1.8, 58, 52)
	hold(scene, 0.55)
	-- Sog: Zeitlupe endet, beide werden hineingerissen
	Audio.slowmo(false)
	scene:slowmo(1, 3)
	scene:speedLines(0.8, Color3.fromRGB(220, 240, 255))
	portal.pull = 1
	Audio.play("whoosh", 0.75)
	Audio.loop("plasma", true, 0.6, 1.1)
	for _, name in ipairs({"drone", "hell", "thunderAmb", "rumble"}) do
		Audio.loop(name, false, 2)
	end
	if ctx.flight then
		ctx.flight.stop = true
	end
	local hFrom, pFrom = hero.cf, puddle.cf
	scene:animate(1.1, function(a, t)
		local spin = t * 5
		local function pull(from: CFrame, phase: number): CFrame
			local r = (1 - a) * 4
			local p = from.Position:Lerp(center + V3(0, 0, 6), a) + V3(cos(spin + phase) * r, sin(spin + phase) * r, 0)
			return CFrame.lookAt(p, p + V3(0, 0, -1))
		end
		hero.cf = pull(hFrom, 0)
		puddle.cf = pull(pFrom, math.pi)
		hero.offset = Angles(-t * 8, 0, t * 4)
		puddle.tumble = Angles(t * 9, 0, t * 5)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	chase(scene, function()
		return center + V3(0, 0, 10)
	end, function()
		return (hero.root.Position + puddle.cf.Position) / 2 + V3(0, 3, -13)
	end, 66, 5)
	hold(scene, 1.0)
	-- Durch das Portal: Blitz und Lichttunnel
	scene:flash(WHITE, 0.08, 0.45)
	Audio.play("sonic", 1.3)
	if ctx.arena then
		ctx.arena:destroy()
		ctx.arena = nil
	end
	if ctx.boss then
		ctx.boss:destroy()
		ctx.boss = nil
	end
	for _, minion in ipairs(ctx.minions or {}) do
		if not minion.dead then
			minion:destroy()
		end
	end
	portal:destroy()
	ctx.portal = nil
	ctx.stage:clouds(false)
	hold(scene, 0.06)
	setState("tunnel")
	local start = CFrame.new(A(0, 1400, 0))
	local tunnel = stage:tunnel(start, 640, 22, {
		Color3.fromRGB(150, 70, 255), Color3.fromRGB(70, 110, 255), Color3.fromRGB(80, 220, 255),
		Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 248, 228),
	})
	ctx.tunnel = tunnel
	Lighting.ClockTime = 0.5
	ctx.tweens = {
		TweenService:Create(Lighting, TweenInfo.new(6.2, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
			ClockTime = 9, Brightness = 2.2, ExposureCompensation = 0.25,
			Ambient = Color3.fromRGB(130, 120, 160), OutdoorAmbient = Color3.fromRGB(150, 140, 176),
		}),
	}
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		table.insert(ctx.tweens, TweenService:Create(atmosphere, TweenInfo.new(6.2, Enum.EasingStyle.Sine), {
			Color = Color3.fromRGB(205, 186, 255), Decay = Color3.fromRGB(255, 196, 150), Density = 0.22, Haze = 1.2,
		}))
	end
	for _, tween in ipairs(ctx.tweens) do
		tween:Play()
	end
	scene.grade.TintColor = Color3.fromRGB(190, 150, 255)
	scene.grade.Saturation = 0.1
	scene.grade.Contrast = 0.1
	scene:tint({TintColor = Color3.fromRGB(255, 244, 222), Saturation = 0.15, Contrast = 0}, 6.5)
	local travel = 0
	local fly = scene:every(function(dt: number)
		travel += dt * 82
		local camPos = start * CF(0, 0, -travel)
		local w = scene.clock
		hero.cf = camPos * CF(-1.6 + sin(w * 1.3) * 1.2, -1.6 + cos(w * 1.1) * 0.8, -11) * Angles(0, math.pi, 0)
		hero.offset = Angles(sin(w * 2) * 0.4, w * 0.8, cos(w * 1.7) * 0.3)
		puddle.cf = camPos * CF(2.2 + cos(w * 1.2), -1.2 + sin(w * 1.6) * 0.9, -12.5) * Angles(0, math.pi, 0)
		puddle.tumble = Angles(sin(w * 2.4) * 0.5, w * 1.1, 0)
		return true
	end)
	scene:shot(function()
		return start * CF(0, 0, -travel) * Angles(0, 0, sin(scene.clock * 0.7) * 0.15), 74
	end)
	hero:style("flail", 0.6, 4)
	hero:trail(false)
	puddle:setMode("fly", 0.3)
	puddle:trail(false)
	hold(scene, 1.3)
	speak(ctx, "farewell", true)
	Audio.play("sparkle", 0.7)
	hold(scene, 3.4)
	Audio.play("chime", 1.2)
	Audio.play("riser", 1.2, 0.6)
	scene:fade(true, 1.4, WHITE)
	scene:speedLines(1, WHITE)
	hold(scene, 1.5)
	scene:remove(fly)
	tunnel:destroy()
	ctx.tunnel = nil
end

-- Szene 5: The Farm -------------------------------------------------------------------------------------
local function landingSpot(): (CFrame?, any)
	local hooks = Cutscene.hooks
	local view = hooks.plotView and hooks.plotView.mine()
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		-- Der Server stellt die Spielfigur vor das Hoftor und haelt sie fest
		local deadline = os.clock() + 3
		while not root.Anchored and os.clock() < deadline do
			task.wait(0.1)
		end
		local height = if humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight + root.Size.Y / 2 else root.Size.Y * 1.5
		local look = root.CFrame.LookVector
		local flat = V3(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then
			flat = V3(0, 0, -1)
		end
		local feet = root.Position - V3(0, height, 0)
		return CFrame.lookAt(feet, feet + flat.Unit), view
	end
	if view and view.cf then
		local half = view.half or 24
		local p = (view.cf * CF(0, 0, half - 13)).Position
		return CFrame.lookAt(V3(p.X, Config.GROUND_Y, p.Z), V3(view.cf.X, Config.GROUND_Y, view.cf.Z)), view
	end
	return nil, view
end

-- Puddle zieht auf den Hof: Die Puddle Duck des Spielers wird waehrend der Landung versteckt,
-- damit es nur eine Puddle gibt. Nach der Landung watschelt Puddle zu ihr und wird zu ihr.
local function farmPuddle(view: any): any?
	if not view or not view.ducks then
		return nil
	end
	for _, duck in pairs(view.ducks) do
		local rig = duck.rig
		if rig and rig.def and rig.def.id == StoryData.COMPANION and rig.model and rig.model.Parent then
			return duck
		end
	end
	return nil
end

local function setDuckHidden(entry: any, hidden: boolean)
	local model = entry.rig and entry.rig.model
	if model then
		for _, item in ipairs(model:GetDescendants()) do
			if item:IsA("BasePart") or item:IsA("Decal") then
				item.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
	if entry.label then
		local plotView = Cutscene.hooks.plotView
		entry.label.Enabled = not hidden and (plotView == nil or plotView.showLabels ~= false)
	end
end

local function restoreFarmDuck(ctx: any)
	if ctx.farmDuck then
		setDuckHidden(ctx.farmDuck, false)
		ctx.farmDuck = nil
	end
end

local function puddleMovesIn(ctx: any)
	local actor = ctx.puddle
	if not actor or actor.dead then
		restoreFarmDuck(ctx)
		return
	end
	local scene, stage, view = ctx.scene, ctx.stage, ctx.view
	local pond = if view and view.cf then (view.cf * CF(Config.POND_CENTER.X, 0, Config.POND_CENTER.Y)).Position else nil
	actor:setMode("run", 0.15)
	actor.stepRate = 13
	Audio.play("quack", 1.2, 0.8)
	scene:every(function(dt: number)
		if actor.dead then
			return false
		end
		local entry = ctx.farmDuck
		local goalCF: CFrame? = if entry and entry.rig then entry.rig.nodes[1] else nil
		local goal = if goalCF then goalCF.Position elseif pond then V3(pond.X, actor.cf.Y, pond.Z) else nil
		local pos = actor.cf.Position
		local flat = if goal then V3(goal.X - pos.X, 0, goal.Z - pos.Z) else Vector3.zero
		if not goal or flat.Magnitude < 1.2 then
			-- Angekommen: aus dem Darsteller wird die Ente auf dem Hof
			stage:burst(pos + V3(0, 1.6, 0), Color3.fromRGB(255, 236, 140), 14, "star")
			Audio.play("pop", 1.2, 0.6)
			actor:destroy()
			ctx.puddle = nil
			restoreFarmDuck(ctx)
			return false
		end
		local nextPos = pos + flat.Unit * math.min(flat.Magnitude, 12 * dt)
		nextPos = V3(nextPos.X, pos.Y + ((goal :: Vector3).Y - pos.Y) * math.min(1, dt * 6), nextPos.Z)
		local facing = CFrame.lookAt(nextPos, nextPos + flat)
		if goalCF and flat.Magnitude < 2.5 then
			facing = CFrame.new(nextPos) * facing.Rotation:Lerp(goalCF.Rotation, 1 - flat.Magnitude / 2.5)
		end
		actor.cf = facing
		return true
	end)
end

-- Echte Spielfigur uebernimmt vom Darsteller; Puddle laeuft auf den Hof (walkIn) oder
-- wird sofort zur Hof-Ente (Ueberspringen). Optional als Begleiter (StoryData.COMPANION_FOLLOWS).
local function handOver(ctx: any, walkIn: boolean?)
	if ctx.handedOver then
		return
	end
	ctx.handedOver = true
	local hooks = Cutscene.hooks
	if ctx.hero then
		ctx.hero:destroy()
		ctx.hero = nil
	end
	ctx.hidden = false
	setCharacterHidden(false)
	if StoryData.COMPANION_FOLLOWS then
		local cf = if ctx.puddle and not ctx.puddle.dead then ctx.puddle.cf else nil
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if cf and (not root or (cf.Position - root.Position).Magnitude > 30) then
			cf = nil
		end
		if ctx.puddle then
			ctx.puddle:destroy()
			ctx.puddle = nil
		end
		restoreFarmDuck(ctx)
		if hooks.companion then
			hooks.companion.suppressLocal = false
			pcall(hooks.companion.spawnAt, LocalPlayer, cf)
		end
	elseif walkIn then
		puddleMovesIn(ctx)
	else
		if ctx.puddle then
			ctx.puddle:destroy()
			ctx.puddle = nil
		end
		restoreFarmDuck(ctx)
	end
end

local function runFarm(ctx: any)
	setState("farm")
	local scene, stage = ctx.scene, ctx.stage
	local landing, view = landingSpot()
	if not landing then
		error("Kein Landeplatz gefunden")
	end
	ctx.view = view
	if not StoryData.COMPANION_FOLLOWS and not ctx.farmDuck then
		ctx.farmDuck = farmPuddle(view)
		if ctx.farmDuck then
			setDuckHidden(ctx.farmDuck, true)
		end
	end
	Audio.init(ctx.settings)
	scene:restoreLighting()
	scene:camera(true)
	scene:letterbox(true, 0.01)
	if not ctx.hero then
		local hero = Actors.hero(scene, waitCharacter())
		if not hero then
			error("Avatar konnte nicht dargestellt werden")
		end
		ctx.hero = hero
	end
	if not ctx.puddle then
		ctx.puddle = Actors.duck(scene, StoryData.companionDef(DuckData.get(StoryData.COMPANION)), {mode = "fly", stiff = 180, damp = 8, name = "IntroPuddle"})
	end
	local hero, puddle = ctx.hero, ctx.puddle
	hero:release(20)
	hero.offset = CFrame.identity
	hero.cf = landing + V3(0, 300, 0)
	puddle.cf = landing + V3(0, 300, 0)
	puddle.tumble = CFrame.identity

	-- Kleines Himmelsportal ueber dem Hof
	local skyCenter = landing.Position + V3(0, 44, 0)
	local portal = stage:portal(CFrame.new(skyCenter) * Angles(rad(-90), 0, 0), 9, {
		Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 255, 255),
	})
	portal:openUp(0.9)
	Audio.music("farm", 3)
	Audio.loop("birds", true, 3)
	Audio.loop("plasma", false, 1.5)
	local camPos = (landing * CF(9, 2.2, -15)).Position
	scene:cut(CFrame.lookAt(camPos, skyCenter), 62)
	scene:fade(false, 1.2, WHITE)
	Audio.play("chime", 1.1)
	hold(scene, 1.3)

	-- Beide fallen heraus
	hero:style("flail", 1, 12)
	hero:loop("fall", 0.1)
	puddle:setMode("flail", 0.05)
	Audio.play("whoosh", 1.25)
	Audio.play("quack", 1.4, 0.8)
	stage:burst(skyCenter, WHITE, 24, "star")
	local heroLand = landing
	local puddleLand = landing * CF(3.4, 0, -1.4) * Angles(0, rad(-12), 0)
	local fallTime = 1.35
	scene:animate(fallTime, function(_, t)
		local th = math.min(1, t * fallTime / (fallTime - 0.15))
		hero.cf = heroLand + V3(0, 40 * (1 - th * th), 0)
		hero.offset = Angles(th * TAU, 0, 0)
		local tp = math.clamp((t * fallTime - 0.15) / (fallTime - 0.15), 0, 1)
		puddle.cf = puddleLand + V3(0, 40 * (1 - tp * tp), 0)
		puddle.tumble = Angles(tp * TAU, 0, 0)
	end, Enum.EasingStyle.Linear)
	scene:shot(function()
		return CFrame.lookAt(camPos, hero.root.Position:Lerp(skyCenter, 0.15)), 62
	end)
	hold(scene, fallTime - 0.15)
	-- Landung
	hero.offset = CFrame.identity
	hero.cf = heroLand
	hero:style("land", 1, 30)
	hero:loop("idle", 0.1)
	Audio.play("bodyfall")
	Audio.play("thud", 1.25, 0.8)
	scene:shake(0.35)
	stage:burst(heroLand.Position + V3(0, 0.4, 0), SAND, 18, "dust")
	hold(scene, 0.15)
	puddle.tumble = CFrame.identity
	puddle.cf = puddleLand
	puddle:setMode("idle", 0.05)
	puddle:squash(0.6)
	puddle:wobble(0.5, 0.3)
	Audio.play("wobble", 1)
	Audio.play("quack", 1.3, 0.9)
	stage:burst(puddleLand.Position + V3(0, 0.3, 0), SAND, 10, "dust")

	-- Beide sind verwirrt
	setState("confused")
	scene:path({(landing * CF(1, 3.6, -12)).Position, (landing * CF(1.4, 3.2, -10)).Position},
		{(landing * CF(1.4, 3.1, 0)).Position, (landing * CF(1.4, 3.1, 0)).Position}, 3.4, 50, 46)
	local stars1 = stage:dizzy(function()
		return heroHead(hero) + V3(0, 1.4, 0)
	end, 1.2)
	local stars2 = stage:dizzy(function()
		return duckHead(puddle) + V3(0, 1.6, 0)
	end, 1.0)
	hold(scene, 0.5)
	hero:style("lookAround", 1, 5)
	puddle:setMode("dizzy", 0.2)
	local headPart = heroPart(hero, "Head")
	local duckHeadPart = puddle.model:FindFirstChild("Head") :: BasePart?
	local q1 = if headPart then stage:bubble(headPart, V3(1.5, 1.2, 0), "?", WHITE, 2.2) else nil
	local q2 = if duckHeadPart then stage:bubble(duckHeadPart, V3(-1.3, 1.5, 0), "?", Color3.fromRGB(255, 230, 120), 1.9) else nil
	Audio.play("pop", 1.3, 0.6)
	portal:close(0.9)
	scene:after(0.9, function()
		Audio.play("sparkle", 1.3, 0.6)
	end)
	hold(scene, 1.4)
	stars1:destroy()
	stars2:destroy()
	hero:style("scratch", 1, 6)
	puddle:setMode("idle", 0.3)
	puddle.add.headYaw = 0.6
	Audio.play("quack", 1.1, 0.7)
	hold(scene, 1.2)
	if q1 then
		q1:destroy()
	end
	if q2 then
		q2:destroy()
	end
	puddle.add.headYaw = nil
	hero:release(6)

	-- Tour ueber den Hof und die Welt. Die echte Spielfigur uebernimmt, waehrend die Kamera
	-- wegschaut; Puddle watschelt auf den Hof und wird dort zur ersten Ente.
	setState("tour")
	handOver(ctx, true)
	local tour = StoryData.TOUR or {}
	local plotCF = if view and view.cf then view.cf else landing
	local half = if view and view.half then view.half else 24
	local plotCenter = plotCF.Position + V3(0, 2, 0)
	local function stop(index: number, points: {Vector3}, look: {Vector3}, duration: number, fovA: number, fovB: number)
		local entry = tour[index]
		scene:path(points, look, duration, fovA, fovB)
		if entry then
			scene:caption(entry.title, entry.text, nil, duration)
			Audio.play("sparkle", 1.4, 0.35)
		end
		hold(scene, duration)
	end
	stop(1, {(plotCF * CF(-half - 26, 30, half + 34)).Position, (plotCF * CF(0, 38, half + 46)).Position, (plotCF * CF(half + 26, 30, half + 30)).Position},
		{plotCenter, plotCenter, plotCenter}, 3.6, 58, 54)
	local duckModel: Model? = nil
	if view and view.ducks then
		for _, duck in pairs(view.ducks) do
			if duck ~= ctx.farmDuck and duck.rig and duck.rig.model and duck.rig.model.Parent then
				duckModel = duck.rig.model
				break
			end
		end
	end
	if duckModel then
		local p = duckModel:GetPivot().Position
		stop(2, {p + V3(-7, 3.2, 9), p + V3(-2, 2.6, 10)}, {p + V3(0, 1.5, 0), p + V3(0, 1.5, 0)}, 2.8, 44, 40)
	end
	local nest = (plotCF * CF(Config.NEST_POS.X, 2, Config.NEST_POS.Y)).Position
	stop(3, {nest + V3(10, 8, 12), nest + V3(-4, 9, 14)}, {nest, nest}, 2.8, 50, 46)
	stop(4, {V3(-70, 52, 118), V3(0, 40, 82), V3(66, 46, 104)}, {V3(0, 10, 0), V3(0, 12, 0), V3(0, 10, 0)}, 3.6, 60, 56)
	stop(5, {V3(-280, 200, 240), V3(0, 230, 330), V3(280, 200, 240)}, {V3(0, 0, -30), V3(0, 0, -30), V3(0, 0, -30)}, 4.0, 62, 60)

	-- Das Ziel
	setState("goal")
	scene:glide(CFrame.lookAt(V3(0, 260, 380), V3(0, 60, -400)), 3.6, 58)
	Audio.loop("drone", true, 1.2, 0.45)
	scene:goalCard(StoryData.GOAL_TITLE, StoryData.GOAL_TEXT, 3.6)
	hold(scene, 3.6)
	Audio.loop("drone", false, 1.5)

	-- Elegante Fahrt zur normalen Spielkamera hinter der Spielfigur
	setState("handoff")
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local focus = root.Position + V3(0, 1.5, 0)
		local look = root.CFrame.LookVector
		local flat = V3(look.X, 0, look.Z).Unit
		local dir = (flat * cos(rad(20)) - V3(0, sin(rad(20)), 0)).Unit
		local goalPos = focus - dir * 12.5
		local from = scene.cam.cf
		local mid = plotCF.Position + V3(0, 70, 0) + (goalPos - plotCF.Position) * V3(1, 0, 1) * 1.6
		scene:path({from.Position, mid, goalPos}, function(a)
			return (from.Position + from.LookVector * 300):Lerp(focus, Cine.ease(a, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
		end, 3.2, 60, 70)
		scene:letterbox(false, 2.2)
		hold(scene, 3.2)
	end
end

-- Abschluss -----------------------------------------------------------------------------------------
local function finish(ctx: any, skipped: boolean)
	setState("done")
	local scene = ctx.scene
	handOver(ctx)
	if ctx.puddle then
		ctx.puddle:destroy()
		ctx.puddle = nil
	end
	restoreFarmDuck(ctx)
	scene:hideSkip()
	scene:camera(false)
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		Camera.CameraSubject = humanoid
	end
	if skipped then
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local look = root.CFrame.LookVector
			local flat = V3(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.01 then flat.Unit else V3(0, 0, -1)
			local focus = root.Position + V3(0, 1.5, 0)
			local dir = (flat * cos(rad(20)) - V3(0, sin(rad(20)), 0)).Unit
			Camera.CFrame = CFrame.lookAt(focus - dir * 12.5, focus)
		end
	end
	Camera.CameraType = Enum.CameraType.Custom
	leaveCinema(ctx)
	ctx.stage:clouds(false)
	Audio.fadeAll(1.2)
	Audio.destroy(1.4)
	tell("done")
	local hooks = Cutscene.hooks
	if hooks.sfx then
		if hooks.sfx.setMusicPaused then
			pcall(hooks.sfx.setMusicPaused, false)
		end
		pcall(hooks.sfx.startMusic)
	end
	scene:letterbox(false, 0.6)
	scene:fade(false, if skipped then 0.6 else 0.4, scene.cover.BackgroundColor3)
	task.delay(0.7, function()
		scene:destroy()
	end)
	if hooks.onFinished then
		task.spawn(hooks.onFinished, skipped)
	end
	if skipped and hooks.hud and hooks.hud.notify then
		task.delay(1, function()
			pcall(hooks.hud.notify, StoryData.GOAL_TITLE .. ": " .. StoryData.GOAL_TEXT, "gold")
		end)
	end
	Cutscene.prepared = nil
	Cutscene.running = false
end

-- Ueberspringen oder Fehler: schnell und sauber ins Spiel
local function bailOut(ctx: any)
	local scene = ctx.scene
	scene.skip = true
	scene:hideSkip()
	scene:fade(true, 0.25, if scene.cover.BackgroundTransparency < 0.5 then scene.cover.BackgroundColor3 else nil)
	task.wait(0.27)
	pcall(teardownBattle, ctx)
	scene:restoreLighting()
	scene:speedLines(0)
	finish(ctx, true)
end

-- Teleport-Bildschirm (weiss = Licht des Portals, schwarz = Kino)
local function teleportGui(color: Color3): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "BreedADuckTeleport"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 200
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = gui
	return gui
end

-- Oeffentliche Schnittstelle ---------------------------------------------------------------------------
function Cutscene.configure(hooks: any)
	Cutscene.hooks = hooks or {}
	local remote = introRemote()
	if remote and not Cutscene.listening then
		Cutscene.listening = true
		remote.OnClientEvent:Connect(function(kind: any, mode: any)
			if kind == "start" and type(mode) == "string" and not Cutscene.running then
				task.spawn(Cutscene.play, mode)
			end
		end)
	end
end

function Cutscene.isBattleServer(): boolean
	local td = teleportData()
	if td and td.intro == "battle" then
		return true
	end
	if RunService:IsStudio() and workspace:GetAttribute("IntroTestBattle") == true then
		return true
	end
	return LocalPlayer:GetAttribute("IntroState") == "battle"
end

-- Modus aus dem Spielstand (vom Server gesetzt)
function Cutscene.pending(): string?
	local store = Cutscene.hooks.store
	local mode = store and store.data and store.data.intro
	if mode == "full" or mode == "landing" or mode == "arrive" then
		return mode
	end
	return nil
end

-- Legt den Kino-Deckel, bevor der Ladebildschirm verschwindet
function Cutscene.prepare(mode: string): any
	if not Cutscene.prepared then
		Cutscene.prepared = makeContext(mode)
	end
	return Cutscene.prepared
end

function Cutscene.play(mode: string)
	if Cutscene.running then
		return
	end
	Cutscene.running = true
	local ctx = Cutscene.prepare(mode)
	ctx.mode = mode
	local scene = ctx.scene
	setState("prepare")
	scene:every(function()
		if scene.real > 240 and Cutscene.running then
			scene.skip = true
			return false
		end
		return Cutscene.running
	end, true)
	local ok, err = pcall(function()
		enterCinema(ctx)
		if mode == "arrive" then
			error(SKIP, 0)
		end
		scene:skipButton(function()
			scene.skip = true
		end)
		if mode == "full" or mode == "replay" then
			scene:fade(true, 0)
			setupBattle(ctx)
			runTitle(ctx)
			runReveal(ctx)
			runFight(ctx)
			runDefeat(ctx)
			runPortal(ctx)
			teardownBattle(ctx)
		end
		runFarm(ctx)
	end)
	if ok then
		finish(ctx, false)
	else
		if err ~= SKIP then
			warn("[BreedADuck] Intro abgebrochen: " .. tostring(err))
		end
		bailOut(ctx)
	end
end

-- Eigener Einzelspieler-Server: Schlacht bis zum Portal, danach zurueck ins Spiel
function Cutscene.runBattle()
	if Cutscene.running then
		return
	end
	Cutscene.running = true
	local ctx = makeContext("battle")
	local scene = ctx.scene
	LocalPlayer:SetAttribute("BreedADuckReady", true)
	local ok, err = pcall(function()
		enterCinema(ctx)
		scene:skipButton(function()
			scene.skip = true
		end)
		setupBattle(ctx)
		runTitle(ctx)
		runReveal(ctx)
		runFight(ctx)
		runDefeat(ctx)
		runPortal(ctx)
	end)
	if not ok and err ~= SKIP then
		warn("[BreedADuck] Intro abgebrochen: " .. tostring(err))
	end
	local skipped = not ok
	setState("transfer")
	scene:hideSkip()
	scene:fade(true, if skipped then 0.3 else 0, WHITE)
	pcall(function()
		TeleportService:SetTeleportGui(teleportGui(WHITE))
	end)
	Audio.fadeAll(1.5)
	tell(if skipped then "skip" else "portal")
	-- Entweder teleportiert der Server zurueck (dieser Client endet hier) oder er startet das
	-- Spiel ausnahmsweise auf diesem Server; dann geht es unten weiter.
	local asked = os.clock()
	while LocalPlayer:GetAttribute("IntroState") == "battle" or LocalPlayer:GetAttribute("IntroState") == "returning" do
		task.wait(0.2)
		if os.clock() - asked > 25 then
			asked = os.clock()
			tell(if skipped then "skip" else "portal")
		end
	end
	-- Weisser Uebergang bleibt liegen, bis die Landung ihren eigenen Deckel hat
	local bridge = teleportGui(WHITE)
	bridge.DisplayOrder = 130
	bridge.ResetOnSpawn = false
	bridge.Parent = LocalPlayer:WaitForChild("PlayerGui")
	Cutscene.bridge = bridge
	pcall(teardownBattle, ctx)
	leaveCinema(ctx)
	Audio.destroy(0)
	scene:destroy()
	Cutscene.running = false
end

return Cutscene
