--!nonstrict
-- Alles, was man an Mutationen SIEHT:
--   * Ente:  duckLook()      veraendert Farben/Material, addDuckParts() baut Zusatzteile (Eis, Blitze, Taco ...)
--   * Ei:    eggLook()       veraendert Farben/Material, addEggParts() baut Zusatzteile
--   * Cutscenes: playCutscene() spielt die Szene ab, wenn eine Ente mutiert (nur beim Besitzer, ueberspringbar)
-- Die Daten (Name, Multiplikator ...) stehen in Shared.MutationData.
--
-- DuckBuilder.build(id, {mutations = {...}}) und EggBuilder.build(def) rufen die Funktionen hier auf.
-- Die Cutscenes laufen nur auf dem Client (Kamera, Gui) und bauen ihre Buehne weit weg vom Hof auf.
local MutationData = require(script.Parent.Parent.Shared.MutationData)

local MutationBuilder = {}

local V = Vector3.new
local CF = CFrame.new
local rad = math.rad

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local WHITE = c(255, 255, 255)

-- ===========================================================================================
-- ENTE
-- ===========================================================================================

-- Farben/Material/Licht der Ente je Mutation. Gibt eine NEUE look-Tabelle zurueck.
function MutationBuilder.duckLook(look: any, mutations: any): any
	local result = table.clone(look)
	for _, id in ipairs(MutationData.normalize(mutations)) do
		if id == "charged" then
			result.body = result.body:Lerp(c(255, 226, 90), 0.16)
			result.wing = result.wing:Lerp(c(255, 240, 150), 0.22)
			result.glow = c(255, 235, 100)
			result.aura = "spark"
		elseif id == "glitched" then
			-- Doppelbild-Kanten und zuckende Splitter baut DuckBuilder fuer look.glitchBits
			result.glitchBits = true
			result.glow = c(0, 230, 255)
			result.aura = "spark"
		elseif id == "frozen" then
			local ice = c(190, 236, 255)
			result.body = result.body:Lerp(ice, 0.5)
			result.belly = result.belly:Lerp(c(235, 250, 255), 0.5)
			result.head = result.head:Lerp(ice, 0.45)
			result.wing = result.wing:Lerp(c(140, 205, 250), 0.5)
			result.material = "Ice"
			result.glow = c(150, 225, 255)
			result.aura = "snow"
		elseif id == "taco" then
			result.body = result.body:Lerp(c(236, 186, 92), 0.55)
			result.belly = result.belly:Lerp(c(255, 228, 150), 0.5)
			result.wing = result.wing:Lerp(c(214, 150, 64), 0.5)
			result.glow = result.glow or c(255, 190, 80)
		end
	end
	return result
end

-- Ein Zacken-Blitz aus drei Balken (zeigt nach oben). base ist relativ zum Knoten.
local function zigzag(ctx: any, node: number, base: CFrame, height: number, color: Color3, flicker: boolean)
	local third = height / 3
	local specs = {
		{V(0.18, third, 0.14), V(0.1, third * 0.5, 0), -22},
		{V(0.34, 0.14, 0.14), V(0, third * 1.1, 0), 0},
		{V(0.18, third, 0.14), V(-0.08, third * 1.7, 0), -22},
	}
	for _, spec in ipairs(specs) do
		local part = ctx.neon(spec[1], color)
		local entry = ctx.add(node, part, base * CF(spec[2]) * CFrame.Angles(0, 0, rad(spec[3])))
		if flicker then
			entry.glitch = {phase = math.random() * 100, amp = 0.15, rate = 7, duty = 0.8}
		end
	end
end

-- Taco-Schale mit Fuellung auf dem Ruecken (ein Taco liegt in V-Form, oben offen)
local function tacoOnBack(ctx: any)
	local shell = c(240, 188, 84)
	local shellDark = c(214, 150, 56)
	local lettuce = c(88, 190, 70)
	local tomato = c(226, 58, 46)
	local cheese = c(255, 210, 60)
	local BODY = ctx.BODY
	local function p(size: Vector3, color: Color3, material: string?): Part
		return ctx.piece(size, color, "none", material or "SmoothPlastic")
	end
	-- Schale: Boden + zwei schraege Seiten
	ctx.add(BODY, p(V(1.0, 0.3, 3.4), shellDark), CF(0, 1.5, 0.45))
	ctx.add(BODY, p(V(0.3, 1.3, 3.4), shell), CF(-0.62, 2.0, 0.45) * CFrame.Angles(0, 0, rad(-24)))
	ctx.add(BODY, p(V(0.3, 1.3, 3.4), shell), CF(0.62, 2.0, 0.45) * CFrame.Angles(0, 0, rad(24)))
	-- Salat, Tomaten, Kaese
	for i = 0, 4 do
		local z = -0.95 + i * 0.7
		ctx.add(BODY, p(V(1.1, 0.34, 0.5), lettuce, "SmoothPlastic"), CF((i % 2 == 0) and -0.08 or 0.08, 2.18, z) * CFrame.Angles(0, rad(i * 9), rad((i % 2 == 0) and 6 or -6)))
	end
	for _, z in ipairs({-0.4, 0.5, 1.3}) do
		ctx.add(BODY, p(V(0.36, 0.36, 0.36), tomato), CF(((z > 0.4) and 0.2 or -0.2), 2.45, 0.45 + z * 0.9))
	end
	ctx.add(BODY, p(V(0.8, 0.14, 1.6), cheese), CF(0, 2.4, 0.5))
	-- Salatkragen um den Hals
	ctx.add(BODY, p(V(2.2, 0.35, 2.1), lettuce, "SmoothPlastic"), CF(0, 0.86, -1.5))
	ctx.add(BODY, p(V(2.3, 0.18, 2.2), c(120, 214, 96), "SmoothPlastic"), CF(0, 1.06, -1.5))
end

-- Baut die Zusatzteile. ctx = {add, piece, neon, BODY, HEAD, TAIL, WING_L, WING_R}
--   add(node, part, offset) -> Eintrag (entry.glitch = {phase, amp, rate, duty} laesst Teile flackern)
function MutationBuilder.addDuckParts(ctx: any, mutations: any)
	local list = MutationData.normalize(mutations)
	local BODY, HEAD, TAIL = ctx.BODY, ctx.HEAD, ctx.TAIL
	local stack = 0 -- bei mehreren Mutationen die Zusatzteile etwas versetzen, damit nichts ineinander liegt
	for _, id in ipairs(list) do
		if id == "charged" then
			local yellow, white = c(255, 232, 80), c(235, 248, 255)
			-- Blitz-Krone auf dem Kopf
			zigzag(ctx, HEAD, CF(0.1 + stack * 0.0, 1.25 + stack * 0.0, 0), 1.5, yellow, true)
			-- Funkenbogen rund um den Koerper (flackert)
			local rng = Random.new(77)
			for i = 1, 9 do
				local angle = i / 9 * math.pi * 2
				local color = (i % 2 == 0) and yellow or white
				local arc = ctx.neon(V(0.09, rng:NextNumber(0.5, 1.2), 0.09), color)
				local entry = ctx.add(BODY, arc, CF(math.cos(angle) * 1.85, rng:NextNumber(-0.6, 0.9), math.sin(angle) * 2.3 + 0.2)
					* CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 3), rng:NextNumber(-0.8, 0.8)))
				entry.glitch = {phase = rng:NextNumber(0, 100), amp = 0.5, rate = rng:NextNumber(6, 12), duty = rng:NextNumber(0.3, 0.6)}
			end
			-- Blitz am Schwanz
			zigzag(ctx, TAIL, CF(0, 0.7, 0.3), 1.1, white, true)
		elseif id == "frozen" then
			local ice, frost = c(205, 244, 255), c(246, 252, 255)
			-- Eiskristalle auf dem Ruecken
			for i, spec in ipairs({{-0.7, 1.9, 0.9, 18, 1.4}, {0.1, 2.1, 0.2, -10, 1.8}, {0.8, 1.9, 1.3, -22, 1.3}, {-0.2, 1.8, 1.9, 12, 1.0}}) do
				local crystal = ctx.piece(V(0.4, spec[5], 0.4), ice, "none", "Ice")
				crystal.Transparency = 0.15
				ctx.add(BODY, crystal, CF(spec[1], spec[2], spec[3]) * CFrame.Angles(0, rad(i * 35), rad(spec[4])))
			end
			-- Eiszapfen unter dem Bauch und an den Fluegeln
			for i, x in ipairs({-1.1, -0.4, 0.4, 1.1}) do
				local icicle = ctx.piece(V(0.22, 0.5 + (i % 2) * 0.35, 0.22), ice, "none", "Ice")
				icicle.Transparency = 0.2
				ctx.add(BODY, icicle, CF(x, -1.45 - (i % 2) * 0.17, 0.2 + (i - 2.5) * 0.35))
			end
			-- Schneehaube auf dem Kopf und Schneefleck auf dem Ruecken
			ctx.add(HEAD, ctx.piece(V(1.7, 0.3, 1.7), frost, "none", "SmoothPlastic"), CF(0, 1.2, 0.05))
			ctx.add(HEAD, ctx.piece(V(1.1, 0.25, 1.1), frost, "none", "SmoothPlastic"), CF(0, 1.4, 0.05))
			ctx.add(BODY, ctx.piece(V(1.6, 0.3, 1.6), frost, "none", "SmoothPlastic"), CF(0, 1.4, 1.0))
		elseif id == "taco" then
			tacoOnBack(ctx)
		end
		stack += 1
	end
end

-- ===========================================================================================
-- EI
-- ===========================================================================================

-- Farben/Material/Licht des Eis. Gibt eine NEUE Eier-Definition zurueck. lite = Ernte-Ei (wenige Teile).
function MutationBuilder.eggLook(def: any, lite: boolean): any
	local result = table.clone(def)
	for _, id in ipairs(MutationData.normalize(def.mutations)) do
		if id == "charged" then
			result.base = result.base:Lerp(c(255, 232, 100), 0.3)
			result.accent = c(255, 240, 120)
			result.glow = c(255, 235, 100)
		elseif id == "glitched" then
			result.base = result.base:Lerp(c(20, 20, 26), 0.55)
			result.accent = c(0, 255, 200)
			result.material = "Metal"
			result.glow = c(0, 230, 255)
		elseif id == "frozen" then
			result.base = result.base:Lerp(c(190, 236, 255), 0.55)
			result.accent = c(246, 252, 255)
			result.material = "Ice"
			result.glow = c(150, 225, 255)
		elseif id == "taco" then
			result.base = result.base:Lerp(c(240, 188, 84), 0.6)
			result.accent = c(226, 58, 46)
		end
	end
	if lite then
		-- Ernte-Eier tragen kein Partikel-/Lichtspiel (davon liegen viele auf dem Hof)
		result.glow = nil
	end
	return result
end

-- Zusatzteile am Ei. add(size, color, material, cf, studs) kommt aus EggBuilder (Skalierung inklusive).
-- Das Ei ist ca. 2.3 hoch, Mitte bei Y = 1.15, Breite ca. 1.7.
function MutationBuilder.addEggParts(add: any, def: any, lite: boolean)
	for _, id in ipairs(MutationData.normalize(def.mutations)) do
		if id == "charged" then
			local yellow = c(255, 232, 80)
			-- kleine Blitze, die um das Ei schweben
			for i = 1, lite and 3 or 5 do
				local angle = i / (lite and 3 or 5) * math.pi * 2 + 0.4
				add(V(0.12, 0.5, 0.12), yellow, "Neon", CF(math.cos(angle) * 1.05, 0.7 + (i % 3) * 0.45, math.sin(angle) * 1.05)
					* CFrame.Angles(0, -angle, rad(((i % 2) == 0) and 25 or -25)))
			end
			add(V(0.16, 0.7, 0.16), yellow, "Neon", CF(0.1, 2.65, 0) * CFrame.Angles(0, 0, rad(-20)))
		elseif id == "glitched" then
			local rng = Random.new(5)
			for i = 1, lite and 4 or 8 do
				local angle = rng:NextNumber(0, math.pi * 2)
				local tint = (i % 2 == 0) and c(255, 0, 200) or c(0, 240, 255)
				add(V(0.36, 0.1, 0.1), tint, "Neon", CF(math.cos(angle) * 0.95, rng:NextNumber(0.4, 1.9), math.sin(angle) * 0.95)
					* CFrame.Angles(0, -angle, 0))
			end
		elseif id == "frozen" then
			local ice = c(214, 246, 255)
			add(V(0.28, 0.8, 0.28), ice, "Ice", CF(0, 2.6, 0) * CFrame.Angles(0, rad(45), 0))
			add(V(0.2, 0.55, 0.2), ice, "Ice", CF(0.28, 2.42, 0.05) * CFrame.Angles(0, rad(45), rad(-22)))
			add(V(0.2, 0.55, 0.2), ice, "Ice", CF(-0.28, 2.42, -0.05) * CFrame.Angles(0, rad(45), rad(22)))
			if not lite then
				for i = 1, 3 do
					local angle = i / 3 * math.pi * 2
					add(V(0.14, 0.45, 0.14), ice, "Ice", CF(math.cos(angle) * 0.62, 0.2, math.sin(angle) * 0.62))
				end
			end
		elseif id == "taco" then
			local shell, lettuce, tomato = c(240, 188, 84), c(88, 190, 70), c(226, 58, 46)
			-- Mini-Taco auf der Spitze des Eis
			add(V(0.9, 0.12, 0.5), shell, "SmoothPlastic", CF(0, 2.38, 0))
			add(V(0.1, 0.5, 0.5), shell, "SmoothPlastic", CF(-0.4, 2.62, 0) * CFrame.Angles(0, 0, rad(-24)))
			add(V(0.1, 0.5, 0.5), shell, "SmoothPlastic", CF(0.4, 2.62, 0) * CFrame.Angles(0, 0, rad(24)))
			add(V(0.5, 0.18, 0.4), lettuce, "SmoothPlastic", CF(0, 2.6, 0))
			add(V(0.18, 0.18, 0.18), tomato, "SmoothPlastic", CF(0.1, 2.76, 0))
		end
	end
end

-- ===========================================================================================
-- CUTSCENES (nur Client)
-- ===========================================================================================
-- MutationBuilder.playCutscene(id, ctx) -> Szene, die abgespielt wird
--   id  = Mutation, die gerade dazukommt ("glitched", "charged", "frozen", "taco")
--   ctx = {
--     duckId   = Enten-Id,
--     before   = Mutationen VOR dem Ereignis, after = Mutationen DANACH,
--     shiny    = bool,
--     Fx, Sfx  = die Client-Module Systems.Fx und Systems.Sfx (optional, ohne sie bleibt es stumm),
--     onDone   = Funktion, wird am Ende (auch beim Ueberspringen) aufgerufen,
--   }
-- Rueckgabe: {skip = function, isDone = function}
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local STAGE_ORIGIN = V(7000, 3400, -7000) -- weit weg vom Hof und vom Hub
local DUCK_SPOT = STAGE_ORIGIN + V(0, 0, 0)

local function tween(instance: Instance, seconds: number, goal: any, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local t = TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function newPart(parent: Instance, size: Vector3, color: Color3, material: string?, cf: CFrame, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material[material or "SmoothPlastic"]
	if shape then
		part.Shape = shape
	end
	part.CFrame = cf
	part.Parent = parent
	return part
end

-- Die Szene (Buehne, Kamera, Text, Blitzlicht, Skip) ---------------------------------------
local Scene = {}
Scene.__index = Scene

local function safe(callback: any, ...: any)
	if callback then
		local ok, err = pcall(callback, ...)
		if not ok then
			warn("[Mutation] Cutscene-Effekt fehlgeschlagen: " .. tostring(err))
		end
	end
end

function Scene:fx(name: string, ...: any)
	local Fx = self.ctx.Fx
	if Fx and Fx[name] then
		safe(Fx[name], ...)
	end
end

function Scene:sound(name: string, pitch: number?, volume: number?)
	local Sfx = self.ctx.Sfx
	if Sfx and Sfx.play then
		safe(Sfx.play, name, pitch or 1, volume or 1)
	end
end

-- Eine Phase von "seconds" Sekunden. step(t) mit t = 0..1. Wird beim Ueberspringen sofort beendet.
function Scene:phase(seconds: number, step: ((number) -> ())?)
	local started = os.clock()
	while not self.skipped do
		local t = (os.clock() - started) / seconds
		if t >= 1 then
			break
		end
		if step then
			step(t)
		end
		RunService.RenderStepped:Wait()
	end
	if not self.skipped and step then
		step(1)
	end
end

function Scene:wait(seconds: number)
	self:phase(seconds, nil)
end

-- Kamera: Position, Blickpunkt, Sichtfeld. Wird jedes Bild mit Wackeln angewendet.
function Scene:cam(position: Vector3, look: Vector3, fov: number?)
	self.camPos, self.camLook = position, look
	if fov then
		self.camFov = fov
	end
end

function Scene:shake(power: number)
	self.shakePower = math.max(self.shakePower, power)
end

function Scene:flash(color: Color3, alpha: number?, seconds: number?)
	local frame = self.flashFrame
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 1 - (alpha or 1)
	tween(frame, seconds or 0.5, {BackgroundTransparency = 1})
end

-- Grosser Text in der Bildmitte (poppt auf und verblasst)
function Scene:say(text: string, color: Color3?, seconds: number?, size: number?)
	local label = self.text
	label.Text = text
	label.TextColor3 = color or WHITE
	label.TextSize = size or 64
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.2
	self.textScale.Scale = 0.6
	tween(self.textScale, 0.25, {Scale = 1}, Enum.EasingStyle.Back)
	task.delay(seconds or 1.6, function()
		if label.Parent and label.Text == text then
			tween(label, 0.4, {TextTransparency = 1, TextStrokeTransparency = 1})
		end
	end)
end

-- Ente (neu) bauen: mutations = Liste der Mutationen, die sie gerade traegt
function Scene:setDuck(mutations: any)
	local DuckBuilder = require(script.Parent.DuckBuilder)
	if self.rig then
		self.rig.model:Destroy()
		self.rig = nil
	end
	local ok, rig = pcall(DuckBuilder.build, self.ctx.duckId, {mutations = mutations, shiny = self.ctx.shiny})
	if ok and rig then
		rig.model.Parent = self.stage
		self.rig = rig
		self.DuckBuilder = DuckBuilder
	else
		warn("[Mutation] Ente konnte nicht gebaut werden: " .. tostring(rig))
	end
end

function Scene:duckHeight(): number
	return 4.5 * ((self.rig and self.rig.size) or 1)
end

function Scene:duckCenter(): Vector3
	return self.duckCF.Position + V(0, 1.8 * ((self.rig and self.rig.size) or 1), 0)
end

-- Kleine Hilfen fuer Effekte -----------------------------------------------------------------
function Scene:part(size: Vector3, color: Color3, material: string?, cf: CFrame, shape: Enum.PartType?): Part
	return newPart(self.stage, size, color, material, cf, shape)
end

function Scene:fade(part: BasePart, seconds: number, destroyAfter: boolean?)
	tween(part, seconds, {Transparency = 1})
	if destroyAfter ~= false then
		Debris:AddItem(part, seconds + 0.1)
	end
end

-- Zickzack-Blitz von a nach b (Neon, blendet schnell aus). Rueckgabe: die Teile
function Scene:bolt(from: Vector3, to: Vector3, color: Color3, thickness: number?, segments: number?)
	local count = segments or 9
	local width = thickness or 0.5
	local points = {from}
	local direction = to - from
	local side = direction.Unit:Cross(V(0, 1, 0))
	if side.Magnitude < 0.1 then
		side = V(1, 0, 0)
	end
	side = side.Unit
	local up = direction.Unit:Cross(side).Unit
	for i = 1, count - 1 do
		local base = from + direction * (i / count)
		local spread = (direction.Magnitude / count) * 0.9
		table.insert(points, base + side * (math.random() - 0.5) * spread + up * (math.random() - 0.5) * spread)
	end
	table.insert(points, to)
	local parts = {}
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		local segment = newPart(self.stage, V(width, width, length), color, "Neon", CFrame.lookAt((a + b) / 2, b))
		table.insert(parts, segment)
		self:fade(segment, 0.25 + math.random() * 0.15)
	end
	return parts
end

-- Szenen-Aufbau ---------------------------------------------------------------------------------
-- Raum aus sechs Waenden in der Stimmungsfarbe, damit nichts vom Hof hereinscheint
local function buildRoom(stage: Folder, wall: Color3, floor: Color3)
	local size = 260
	local origin = STAGE_ORIGIN
	local function face(offset: Vector3, dims: Vector3, color: Color3)
		newPart(stage, dims, color, "SmoothPlastic", CF(origin + offset))
	end
	face(V(0, -3, 0), V(size, 4, size), floor)
	face(V(0, size / 2, 0), V(size, 4, size), wall)
	face(V(size / 2, size / 2 - 3, 0), V(4, size, size), wall)
	face(V(-size / 2, size / 2 - 3, 0), V(4, size, size), wall)
	face(V(0, size / 2 - 3, size / 2), V(size, size, 4), wall)
	face(V(0, size / 2 - 3, -size / 2), V(size, size, 4), wall)
end

local function newScene(id: string, ctx: any, mood: any): any
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	local self = setmetatable({}, Scene)
	self.id = id
	self.ctx = ctx
	self.skipped = false
	self.done = false
	self.shakePower = 0
	self.pose = nil
	self.camFov = 70
	self.camPos = DUCK_SPOT + V(0, 5, 18)
	self.camLook = DUCK_SPOT + V(0, 2.5, 0)
	self.duckCF = CF(DUCK_SPOT) * CFrame.Angles(0, rad(180), 0) -- Ente schaut zur Kamera (+Z)
	self.cleanups = {}

	local stage = Instance.new("Folder")
	stage.Name = "MutationStage"
	stage.Parent = workspace
	self.stage = stage
	buildRoom(stage, mood.wall, mood.floor)

	-- Beleuchtung der Buehne
	local lightHolder = newPart(stage, V(1, 1, 1), WHITE, "SmoothPlastic", CF(DUCK_SPOT + V(0, 30, 10)))
	lightHolder.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = mood.light
	light.Brightness = 2.2
	light.Range = 120
	light.Parent = lightHolder
	self.light = light

	-- Gui: Text, Blitz, Skip. Alle anderen Oberflaechen werden waehrenddessen ausgeblendet.
	local gui = Instance.new("ScreenGui")
	gui.Name = "MutationCutscene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 500
	local hidden = {}
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		for _, other in ipairs(playerGui:GetChildren()) do
			if other:IsA("ScreenGui") and other.Enabled then
				table.insert(hidden, other)
				other.Enabled = false
			end
		end
		gui.Parent = playerGui
	end
	self.hiddenGuis = hidden
	self.gui = gui

	local bars = {}
	for i = 1, 2 do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.Size = UDim2.new(1, 0, 0, 0)
		bar.AnchorPoint = Vector2.new(0, i == 2 and 1 or 0)
		bar.Position = UDim2.fromScale(0, i == 2 and 1 or 0)
		bar.Parent = gui
		tween(bar, 0.5, {Size = UDim2.new(1, 0, 0.11, 0)})
		bars[i] = bar
	end
	self.bars = bars

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.78)
	label.Size = UDim2.fromScale(0.9, 0.16)
	label.Font = Enum.Font.FredokaOne
	label.Text = ""
	label.TextScaled = false
	label.TextSize = 64
	label.TextColor3 = WHITE
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	self.text = label
	local textScale = Instance.new("UIScale")
	textScale.Parent = label
	self.textScale = textScale

	local flash = Instance.new("Frame")
	flash.BackgroundColor3 = WHITE
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 5
	flash.Parent = gui
	self.flashFrame = flash

	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -18, 1, -18)
	skip.Size = UDim2.fromOffset(150, 44)
	skip.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	skip.BackgroundTransparency = 0.25
	skip.Font = Enum.Font.FredokaOne
	skip.Text = MutationData.t("mut.skip") .. "  ▶▶"
	skip.TextColor3 = WHITE
	skip.TextSize = 20
	skip.AutoButtonColor = true
	skip.ZIndex = 10
	skip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = skip
	skip.Activated:Connect(function()
		self.skipped = true
	end)

	-- Kamera uebernehmen
	-- Gehoerte die Kamera gerade einer anderen Szene (Scriptable), merken wir sie nicht als "vorher":
	-- sonst bliebe sie nach der Cutscene fuer immer Scriptable (kein Drehen, keine Bewegung mehr).
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local previousType = camera.CameraType
	if previousType == Enum.CameraType.Scriptable then
		previousType = Enum.CameraType.Custom
	end
	self.savedCamera = {
		type = previousType, cframe = camera.CFrame, fov = camera.FieldOfView,
		subject = camera.CameraSubject or humanoid, fallbackFov = 70,
	}
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = self.camFov

	-- Bild fuer Bild: Kamera mit Wackeln, Ente in ihre Pose setzen
	self.connection = RunService.RenderStepped:Connect(function(dt: number)
		self.shakePower = self.shakePower * math.max(0, 1 - dt * 5)
		local shake = self.shakePower
		local jitter = shake > 0.01 and CFrame.Angles((math.random() - 0.5) * shake * 0.05, (math.random() - 0.5) * shake * 0.05, (math.random() - 0.5) * shake * 0.03)
			* CF((math.random() - 0.5) * shake * 0.4, (math.random() - 0.5) * shake * 0.4, 0) or CFrame.identity
		camera.CFrame = CFrame.lookAt(self.camPos, self.camLook) * jitter
		camera.FieldOfView = self.camFov
		if self.rig and self.DuckBuilder then
			pcall(self.DuckBuilder.place, self.rig, self.duckCF, self.pose)
		end
		if self.onFrame then
			self.onFrame(dt)
		end
	end)

	return self
end

function Scene:destroy()
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	local camera = workspace.CurrentCamera
	local saved = self.savedCamera
	if camera and saved then
		local player = Players.LocalPlayer
		local humanoid = player and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		camera.FieldOfView = saved.fov
		if saved.subject and saved.subject.Parent then
			camera.CameraSubject = saved.subject
		elseif humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CFrame = saved.cframe
		camera.CameraType = saved.type -- zuletzt, damit der Kamera-Controller sauber uebernimmt
	end
	for _, other in ipairs(self.hiddenGuis) do
		if other.Parent then
			other.Enabled = true
		end
	end
	if self.gui then
		self.gui:Destroy()
	end
	if self.stage then
		self.stage:Destroy()
	end
end

-- Ente "spielt": einfache Posen (Wippen, Zittern, Kippen)
local function newPose(self: any): any
	local DuckBuilder = require(script.Parent.DuckBuilder)
	self.DuckBuilder = DuckBuilder
	self.pose = DuckBuilder.newPose()
	return self.pose
end

-- Schneefall/Regen/Funken als Partikelquelle ueber der Buehne
local function emitterBox(self: any, center: Vector3, size: Vector3, props: any): ParticleEmitter
	local holder = newPart(self.stage, size, WHITE, "SmoothPlastic", CF(center))
	holder.Transparency = 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = props.texture or "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(props.color or WHITE)
	emitter.LightEmission = props.lightEmission or 0.6
	emitter.Rate = props.rate or 50
	emitter.Lifetime = props.lifetime or NumberRange.new(2, 3)
	emitter.Speed = props.speed or NumberRange.new(0, 0)
	emitter.Acceleration = props.acceleration or V(0, -20, 0)
	emitter.SpreadAngle = props.spread or Vector2.new(0, 0)
	emitter.EmissionDirection = props.direction or Enum.NormalId.Bottom
	emitter.Size = props.size or NumberSequence.new(0.5)
	emitter.Transparency = props.transparency or NumberSequence.new(0.1)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.Parent = holder
	return emitter
end

-- ------------------------------------------------------------------------------------------
-- GLITCHED: Aliens schiessen die Ente ab, sie kommt verbuggt zurueck
-- ------------------------------------------------------------------------------------------
local function buildUfo(self: any, position: Vector3): any
	local ufo = {}
	local model = Instance.new("Model")
	model.Name = "Ufo"
	model.Parent = self.stage
	local disc = newPart(model, V(1.2, 11, 11), c(86, 90, 128), "Metal", CF(position) * CFrame.Angles(0, 0, rad(90)), Enum.PartType.Cylinder)
	local rim = newPart(model, V(0.5, 11.6, 11.6), c(60, 255, 200), "Neon", CF(position + V(0, -0.3, 0)) * CFrame.Angles(0, 0, rad(90)), Enum.PartType.Cylinder)
	local dome = newPart(model, V(5.6, 5.6, 5.6), c(140, 255, 220), "Glass", CF(position + V(0, 1.5, 0)), Enum.PartType.Ball)
	dome.Transparency = 0.35
	local lights = {}
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		local bulb = newPart(model, V(0.8, 0.8, 0.8), c(255, 80, 220), "Neon", CF(position + V(math.cos(angle) * 5.2, -0.2, math.sin(angle) * 5.2)), Enum.PartType.Ball)
		table.insert(lights, bulb)
	end
	local glow = Instance.new("PointLight")
	glow.Color = c(60, 255, 200)
	glow.Range = 40
	glow.Brightness = 3
	glow.Parent = disc
	ufo.model, ufo.disc, ufo.rim, ufo.dome, ufo.lights, ufo.position = model, disc, rim, dome, lights, position
	-- alle Teile als Liste, damit das ganze UFO per Offset bewegt werden kann
	ufo.parts = {}
	for _, descendant in ipairs(model:GetChildren()) do
		if descendant:IsA("BasePart") then
			table.insert(ufo.parts, {part = descendant, offset = descendant.CFrame.Position - position, rotation = descendant.CFrame.Rotation})
		end
	end
	function ufo.moveTo(target: Vector3, spin: number)
		ufo.position = target
		local spinCF = CFrame.Angles(0, spin, 0)
		for _, entry in ipairs(ufo.parts) do
			entry.part.CFrame = CF(target) * spinCF * CF(entry.offset) * entry.rotation
		end
	end
	return ufo
end

local function playGlitched(self: any)
	local pose = newPose(self)
	self:setDuck(self.ctx.before)
	local spot = DUCK_SPOT
	self.light.Color = c(120, 255, 220)

	-- 1) Ruhige Szene, etwas liegt in der Luft
	self:cam(spot + V(0, 5, 22), spot + V(0, 3, 0), 60)
	self:say(MutationData.t("mut.cs.glitched.1"), c(200, 255, 240), 2.0, 46)
	local idleStart = os.clock()
	self.onFrame = function()
		local t = os.clock() - idleStart
		pose.bob = math.sin(t * 3) * 0.08
		pose.headYaw = math.sin(t * 0.9) * 0.25
	end
	self:phase(2.0, function(t)
		self:cam(spot + V(0, 5, 22 - t * 3), spot + V(0, 3, 0), 60)
	end)

	-- 2) Drei UFOs schweben ein
	self:sound("arrivalEngine", 0.8, 1)
	local ufos = {}
	local targets = {V(-16, 24, -4), V(16, 26, -6), V(0, 30, 10)}
	for i, target in ipairs(targets) do
		local ufo = buildUfo(self, spot + target + V((i - 2) * 80, 60, 0))
		ufo.target = spot + target
		ufo.start = ufo.position
		ufo.spin = 0
		table.insert(ufos, ufo)
	end
	self:say(MutationData.t("mut.cs.glitched.2"), c(90, 255, 190), 2.2, 84)
	self:shake(2)
	self:phase(2.2, function(t)
		local ease = 1 - (1 - t) ^ 3
		for _, ufo in ipairs(ufos) do
			ufo.spin += 0.05
			ufo.moveTo(ufo.start:Lerp(ufo.target, ease) + V(0, math.sin(os.clock() * 3) * 0.4, 0), ufo.spin)
		end
		self:cam(spot + V(math.sin(t * 2) * 6, 6 + t * 3, 19), spot + V(0, 10 + t * 4, 0), 70 + t * 8)
		pose.headPitch = -0.5 * t
		pose.wing = 0.4 * math.sin(os.clock() * 18) * t
	end)

	-- 3) Tractor-Beams und Laserfeuer
	local duckPoint = self:duckCenter()
	local beams = {}
	for _, ufo in ipairs(ufos) do
		local length = (ufo.position - spot).Magnitude
		local beam = newPart(self.stage, V(length, 4, 4), c(110, 255, 210), "Neon",
			CFrame.lookAt((ufo.position + spot) / 2, spot) * CFrame.Angles(0, rad(90), 0), Enum.PartType.Cylinder)
		beam.Transparency = 0.82
		table.insert(beams, beam)
	end
	local shots = 9
	for shot = 1, shots do
		if self.skipped then break end
		local ufo = ufos[(shot - 1) % #ufos + 1]
		local from = ufo.position + V(0, -2.5, 0)
		local laser = newPart(self.stage, V(0.45, 0.45, (from - duckPoint).Magnitude), c(255, 70, 220), "Neon", CFrame.lookAt((from + duckPoint) / 2, duckPoint))
		self:fade(laser, 0.2)
		self:sound("arrivalClash", 1.4 + shot * 0.05, 0.5)
		self:fx("burst", duckPoint + V((math.random() - 0.5) * 3, math.random() * 2, 0), c(255, 120, 230), 14, "spark")
		self:flash(c(255, 140, 240), 0.25, 0.25)
		self:shake(3 + shot * 0.5)
		pose.roll = (shot % 2 == 0 and 1 or -1) * 0.35
		pose.pitch = -0.2
		pose.bob = 0.5
		self:wait(0.24)
		pose.roll, pose.pitch, pose.bob = 0, 0, 0
	end

	-- 4) Der grosse Treffer: Ente wird abgeschossen
	self:sound("arrivalImpact", 0.7, 1)
	self:sound("crack", 0.6, 1)
	self:flash(WHITE, 1, 1.0)
	self:shake(14)
	self:fx("shockwave", spot + V(0, 1, 0), c(0, 255, 200))
	self:fx("starBurst", duckPoint, c(255, 80, 220), "Legendary")
	for _, beam in ipairs(beams) do
		beam:Destroy()
	end
	local fallStart = os.clock()
	self:phase(1.1, function(t)
		pose.roll = t * 3.4
		pose.pitch = -t * 1.2
		pose.bob = -t * 0.7
		pose.wing = math.sin(os.clock() * 30) * 0.8
		if math.random() < 0.3 then
			self:fx("burst", duckPoint + V((math.random() - 0.5) * 2, (math.random() - 0.5) * 2, 0), c(255, 160, 40), 6, "fire")
		end
		self:cam(spot + V(math.sin(os.clock() * 20) * 0.4, 4.5, 14 - t * 2), spot + V(0, 2.5 - t, 0), 62)
	end)

	-- 5) Glitch-Verwandlung: Bild zuckt, Ente taucht verbuggt wieder auf
	self:say(MutationData.t("mut.cs.glitched.3"), c(0, 255, 210), 2.4, 96)
	self:phase(1.2, function(t)
		if math.random() < 0.55 then
			local bar = Instance.new("Frame")
			bar.BorderSizePixel = 0
			bar.BackgroundColor3 = ({c(255, 0, 220), c(0, 255, 230), c(255, 255, 255)})[math.random(1, 3)]
			bar.BackgroundTransparency = 0.35
			bar.Position = UDim2.fromScale(math.random() * 0.4, math.random())
			bar.Size = UDim2.fromScale(0.3 + math.random() * 0.7, 0.01 + math.random() * 0.05)
			bar.ZIndex = 4
			bar.Parent = self.gui
			Debris:AddItem(bar, 0.08)
		end
		self:cam(spot + V((math.random() - 0.5) * 1.5, 4.5, 13), spot + V(0, 2, 0), 62 + math.random() * 6)
		-- zwischen alter und neuer Ente hin- und herspringen
		if math.random() < 0.5 then
			self:setDuck(t > 0.5 and self.ctx.after or self.ctx.before)
		end
	end)
	self:setDuck(self.ctx.after)
	pose.roll, pose.pitch, pose.bob, pose.wing, pose.headPitch = 0, 0, 0, 0, 0
	self:flash(c(0, 255, 220), 0.9, 0.8)
	self:sound("rare", 1, 1)
	self:fx("starBurst", self:duckCenter(), c(0, 255, 210), "Mythic")
	self:fx("confetti", self:duckCenter(), {c(255, 0, 220), c(0, 255, 230), c(255, 255, 255)}, 40)

	-- 6) UFOs ziehen ab, Ente huepft
	local leaveStart = os.clock()
	self.onFrame = function()
		local t = os.clock() - leaveStart
		pose.bob = math.abs(math.sin(t * 7)) * 0.9 * math.max(0, 1 - t / 1.8)
		pose.wing = math.sin(t * 20) * 0.5 * math.max(0, 1 - t / 1.8)
	end
	self:phase(2.0, function(t)
		for _, ufo in ipairs(ufos) do
			ufo.spin += 0.12
			ufo.moveTo(ufo.target + V(0, t * t * 90, 0), ufo.spin)
		end
		self:cam(spot + V(0, 4.5 + t * 1.5, 13 + t * 4), spot + V(0, 2.5, 0), 62 + t * 6)
	end)
end

-- ------------------------------------------------------------------------------------------
-- CHARGED: Gewitter, Blitzeinschlag
-- ------------------------------------------------------------------------------------------
local function playCharged(self: any)
	local pose = newPose(self)
	self:setDuck(self.ctx.before)
	local spot = DUCK_SPOT
	self.light.Color = c(160, 170, 255)
	self.light.Brightness = 1.2
	local yellow = c(255, 236, 90)

	-- Gewitterwolken ueber der Ente
	local clouds = {}
	for i = 1, 14 do
		local angle = i / 14 * math.pi * 2
		local radius = 16 + (i % 3) * 14
		local cloud = newPart(self.stage, V(26 + (i % 4) * 6, 8, 22), c(52 + (i % 3) * 8, 56 + (i % 3) * 8, 78), "SmoothPlastic",
			CF(spot + V(math.cos(angle) * radius, 52 + (i % 4) * 3, math.sin(angle) * radius)) * CFrame.Angles(0, angle, 0))
		table.insert(clouds, cloud)
	end
	local rain = emitterBox(self, spot + V(0, 48, 0), V(70, 1, 70), {
		texture = "rbxasset://textures/particles/smoke_main.dds", color = c(170, 200, 255), rate = 220, lifetime = NumberRange.new(1, 1.3),
		acceleration = V(0, -120, 0), size = NumberSequence.new(0.35), transparency = NumberSequence.new(0.35),
	})

	self:cam(spot + V(0, 5, 21), spot + V(0, 8, 0), 62)
	self:say(MutationData.t("mut.cs.charged.1"), c(200, 215, 255), 2.2, 46)
	local idleStart = os.clock()
	self.onFrame = function()
		local t = os.clock() - idleStart
		pose.bob = math.sin(t * 3) * 0.06
		pose.headPitch = -0.3
	end
	self:sound("arrivalEngine", 0.5, 0.8)
	self:phase(2.0, function(t)
		self:cam(spot + V(math.sin(t * 2) * 3, 5 + t, 21 - t * 2), spot + V(0, 8, 0), 62)
	end)

	-- Warnblitze in den Wolken
	for i = 1, 3 do
		if self.skipped then break end
		local x = (i - 2) * 22
		self:bolt(spot + V(x, 56, -6), spot + V(x + (math.random() - 0.5) * 10, 18, -6), c(220, 230, 255), 0.7, 10)
		self:flash(c(200, 210, 255), 0.35, 0.3)
		self:sound("crack", 0.5 + i * 0.1, 0.5)
		self:shake(3)
		self:wait(0.55)
	end

	-- Donner
	self:say(MutationData.t("mut.cs.charged.2"), yellow, 1.6, 92)
	self:shake(7)
	pose.headPitch = -0.7
	pose.wing = 0.6
	self:wait(1.1)

	-- Der grosse Einschlag
	local top = spot + V(0, 56, 0)
	local duckPoint = self:duckCenter()
	self:sound("arrivalImpact", 0.5, 1)
	self:sound("crack", 0.4, 1)
	for i = 1, 3 do
		self:bolt(top + V((math.random() - 0.5) * 4, 0, 0), duckPoint, i == 1 and WHITE or yellow, i == 1 and 2.2 or 1.0, 12)
	end
	self:flash(WHITE, 1, 1.2)
	self:shake(16)
	self:fx("shockwave", spot + V(0, 1, 0), yellow)
	self:fx("starBurst", duckPoint, yellow, "Epic")
	-- Ente zuckt, Knochen-Blitz: kurz Weiss/Schwarz
	self:phase(0.9, function(t)
		pose.roll = math.sin(t * 60) * 0.4
		pose.bob = math.abs(math.sin(t * 40)) * 0.5
		pose.wing = math.sin(t * 50) * 1.0
		if math.random() < 0.5 then
			self:bolt(duckPoint + V((math.random() - 0.5) * 6, (math.random() - 0.5) * 4, (math.random() - 0.5) * 4), duckPoint, yellow, 0.25, 5)
		end
		self:cam(spot + V((math.random() - 0.5) * 0.6, 4.5, 13), spot + V(0, 2.5, 0), 58 + t * 4)
	end)

	-- Verwandlung
	self:setDuck(self.ctx.after)
	pose.roll, pose.bob, pose.wing, pose.headPitch = 0, 0, 0, 0
	self:say(MutationData.t("mut.cs.charged.3"), yellow, 2.4, 96)
	self:fx("starBurst", self:duckCenter(), yellow, "Mythic")
	self:fx("confetti", self:duckCenter(), {yellow, WHITE, c(120, 200, 255)}, 36)
	self:sound("rare", 1.1, 1)
	local startAt = os.clock()
	self.onFrame = function()
		local t = os.clock() - startAt
		pose.bob = math.abs(math.sin(t * 6)) * 0.6 * math.max(0, 1 - t / 1.8)
		pose.wing = math.sin(t * 22) * 0.5 * math.max(0, 1 - t / 1.8)
		if math.random() < 0.18 then
			local center = self:duckCenter()
			self:bolt(center + V((math.random() - 0.5) * 5, math.random() * 3, (math.random() - 0.5) * 3), center, yellow, 0.2, 4)
		end
	end
	rain.Rate = 40
	self:phase(2.2, function(t)
		for _, cloud in ipairs(clouds) do
			cloud.Transparency = t * 0.6
		end
		self:cam(spot + V(math.sin(t * 2) * 4, 4.5 + t, 13 + t * 3), spot + V(0, 2.5, 0), 62)
	end)
end

-- ------------------------------------------------------------------------------------------
-- FROZEN: Schneesturm, Ente friert ein
-- ------------------------------------------------------------------------------------------
local function playFrozen(self: any)
	local pose = newPose(self)
	self:setDuck(self.ctx.before)
	local spot = DUCK_SPOT
	self.light.Color = c(170, 220, 255)
	local ice = c(205, 244, 255)

	self:cam(spot + V(0, 5, 20), spot + V(0, 3, 0), 60)
	self:say(MutationData.t("mut.cs.frozen.1"), c(210, 240, 255), 2.2, 46)
	local snow = emitterBox(self, spot + V(-50, 25, 0), V(2, 50, 90), {
		texture = "rbxasset://textures/particles/smoke_main.dds", color = WHITE, rate = 5, lifetime = NumberRange.new(3, 4),
		speed = NumberRange.new(40, 70), acceleration = V(0, -6, 0), spread = Vector2.new(8, 8), direction = Enum.NormalId.Right,
		size = NumberSequence.new(0.6), transparency = NumberSequence.new(0.15), lightEmission = 0.3,
	})
	local flakes = emitterBox(self, spot + V(0, 40, 0), V(80, 1, 80), {
		color = WHITE, rate = 60, lifetime = NumberRange.new(2.5, 3.5), acceleration = V(10, -12, 0), size = NumberSequence.new(0.7),
	})
	local startAt = os.clock()
	self.onFrame = function()
		local t = os.clock() - startAt
		pose.bob = math.sin(t * 3) * 0.05
	end
	self:phase(2.0, function(t)
		self:cam(spot + V(0, 5, 20 - t * 2), spot + V(0, 3, 0), 60)
	end)

	-- Blizzard bricht los
	self:say(MutationData.t("mut.cs.frozen.2"), c(200, 235, 255), 2.4, 88)
	snow.Rate = 260
	flakes.Rate = 220
	self:sound("arrivalEngine", 0.4, 0.9)
	self:shake(2)
	-- Eis waechst von unten um die Ente
	local shards = {}
	for i = 1, 14 do
		local angle = i / 14 * math.pi * 2
		local radius = 3.2 + (i % 3) * 0.6
		local shard = newPart(self.stage, V(0.8, 0.1, 0.8), ice, "Ice", CF(spot + V(math.cos(angle) * radius, 0, math.sin(angle) * radius)) * CFrame.Angles(rad(math.random(-14, 14)), angle, rad(math.random(-14, 14))))
		shard.Transparency = 0.2
		table.insert(shards, {part = shard, height = 3 + (i % 4) * 1.2, base = shard.CFrame})
	end
	self:phase(2.8, function(t)
		pose.roll = math.sin(t * 60) * 0.08 * t
		pose.bob = math.sin(t * 40) * 0.05
		for _, shard in ipairs(shards) do
			local h = shard.height * t
			shard.part.Size = V(0.8 + t * 0.6, math.max(0.1, h), 0.8 + t * 0.6)
			shard.part.CFrame = shard.base * CF(0, h / 2, 0)
		end
		self:cam(spot + V(math.sin(t * 5) * 1.4, 5 + t * 1.5, 18 - t * 3), spot + V(0, 3, 0), 60 - t * 6)
	end)

	-- Komplett eingefroren: Eisblock um die Ente
	local block = newPart(self.stage, V(7, 7, 8), c(190, 236, 255), "Ice", CF(spot + V(0, 3.2, 0)))
	block.Transparency = 0.45
	block.Reflectance = 0.2
	self:flash(c(200, 240, 255), 0.7, 0.8)
	self:sound("crack", 1.6, 0.9)
	self:shake(5)
	pose.roll, pose.bob = 0, 0
	self:wait(1.2)

	-- Der Block zerbricht, die gefrorene Ente kommt hervor
	self:sound("arrivalImpact", 1.3, 0.8)
	self:sound("crack", 0.9, 1)
	self:flash(WHITE, 0.9, 0.9)
	self:shake(9)
	block:Destroy()
	for _, shard in ipairs(shards) do
		shard.part:Destroy()
	end
	for i = 1, 26 do
		local piece = newPart(self.stage, V(0.5 + math.random() * 0.7, 0.5 + math.random() * 0.8, 0.5 + math.random() * 0.7), ice, "Ice", CF(spot + V((math.random() - 0.5) * 5, 1 + math.random() * 5, (math.random() - 0.5) * 5)))
		piece.Transparency = 0.2
		local angle = math.random() * math.pi * 2
		local speed = 8 + math.random() * 18
		if self.ctx.Fx and self.ctx.Fx.toss then
			piece.Parent = self.stage
			safe(self.ctx.Fx.toss, piece, V(math.cos(angle) * speed, 10 + math.random() * 20, math.sin(angle) * speed), 1.6 + math.random(), 55)
		else
			Debris:AddItem(piece, 1.5)
		end
	end
	self:setDuck(self.ctx.after)
	self:say(MutationData.t("mut.cs.frozen.3"), c(190, 235, 255), 2.4, 96)
	self:fx("starBurst", self:duckCenter(), c(170, 230, 255), "Mythic")
	self:fx("confetti", self:duckCenter(), {WHITE, c(170, 230, 255), c(120, 190, 255)}, 36)
	self:sound("rare", 0.9, 1)
	snow.Rate = 40
	flakes.Rate = 40
	local shivered = os.clock()
	self.onFrame = function()
		local t = os.clock() - shivered
		pose.bob = math.abs(math.sin(t * 6)) * 0.5 * math.max(0, 1 - t / 1.8)
		pose.roll = math.sin(t * 50) * 0.06 * math.max(0, 1 - t / 2.4)
	end
	self:phase(2.2, function(t)
		self:cam(spot + V(math.sin(t * 2) * 4, 4.5 + t, 13 + t * 3), spot + V(0, 2.5, 0), 62)
	end)
end

-- ------------------------------------------------------------------------------------------
-- TACO: Taco-Regen, die Ente wird ein Taco
-- ------------------------------------------------------------------------------------------
local function buildTaco(self: any, position: Vector3, scale: number, rotation: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Taco"
	local shell, lettuce, tomato, cheese = c(240, 188, 84), c(88, 190, 70), c(226, 58, 46), c(255, 210, 60)
	local function p(size: Vector3, color: Color3, offset: CFrame, material: string?)
		return newPart(model, size * scale, color, material or "SmoothPlastic", CF(position) * rotation * CF(offset.Position * scale) * offset.Rotation)
	end
	p(V(1.0, 0.3, 3.0), c(214, 150, 56), CF(0, 0, 0))
	p(V(0.3, 1.5, 3.0), shell, CF(-0.7, 0.62, 0) * CFrame.Angles(0, 0, rad(-26)))
	p(V(0.3, 1.5, 3.0), shell, CF(0.7, 0.62, 0) * CFrame.Angles(0, 0, rad(26)))
	p(V(1.2, 0.4, 2.8), lettuce, CF(0, 0.95, 0), "Fabric")
	p(V(0.5, 0.5, 0.5), tomato, CF(0.15, 1.2, 0.7))
	p(V(0.5, 0.5, 0.5), tomato, CF(-0.2, 1.2, -0.6))
	p(V(0.8, 0.16, 1.6), cheese, CF(0, 1.2, 0))
	model.Parent = self.stage
	return model
end

local function playTaco(self: any)
	local pose = newPose(self)
	self:setDuck(self.ctx.before)
	local spot = DUCK_SPOT
	self.light.Color = c(255, 214, 150)
	local orange = c(255, 176, 56)

	self:cam(spot + V(0, 5, 20), spot + V(0, 3, 0), 60)
	self:say(MutationData.t("mut.cs.taco.1"), c(255, 230, 180), 2.2, 46)
	local startAt = os.clock()
	self.onFrame = function()
		local t = os.clock() - startAt
		pose.bob = math.sin(t * 3) * 0.06
		pose.headYaw = math.sin(t * 2.2) * 0.4
	end
	self:wait(2.0)

	-- Taco-Regen
	self:say(MutationData.t("mut.cs.taco.2"), orange, 2.6, 88)
	self:sound("swish", 0.8, 1)
	local tacos = {}
	for i = 1, 34 do
		local angle = math.random() * math.pi * 2
		local radius = 3 + math.random() * 16
		local target = spot + V(math.cos(angle) * radius, 0.6, math.sin(angle) * radius)
		local scale = 0.7 + math.random() * 0.5
		local model = buildTaco(self, target + V(0, 70, 0), scale, CFrame.Angles(math.random() * 6, math.random() * 6, 0))
		table.insert(tacos, {model = model, target = target, delay = i * 0.06, scale = scale, spin = V(math.random() * 4 - 2, math.random() * 4 - 2, 0), start = target + V(0, 70 + math.random() * 20, 0), landed = false})
	end
	self:phase(3.4, function(t)
		local elapsed = t * 3.4
		for _, item in ipairs(tacos) do
			local k = math.clamp((elapsed - item.delay) / 0.9, 0, 1)
			local position = item.start:Lerp(item.target, k * k)
			local rotation = CFrame.Angles(item.spin.X * k * 3, item.spin.Y * k * 3, 0)
			item.model:PivotTo(CF(position) * rotation)
			if k >= 1 and not item.landed then
				item.landed = true
				self:fx("burst", item.target + V(0, 1, 0), orange, 5, "sparkle")
				self:sound("pop", 0.8 + math.random() * 0.8, 0.35)
			end
		end
		self:cam(spot + V(math.sin(t * 3) * 5, 6 + t * 2, 20 - t * 2), spot + V(0, 3, 0), 62)
		pose.headPitch = -0.4
	end)

	-- Riesen-Taco faellt auf die Ente
	local giant = buildTaco(self, spot + V(0, 60, 0), 3.2, CFrame.Angles(0, 0, 0))
	self:sound("arrivalEngine", 1.2, 0.5)
	self:phase(1.0, function(t)
		giant:PivotTo(CF(spot + V(0, 60 - t * t * 56, 0)))
	end)
	self:sound("arrivalImpact", 0.8, 1)
	self:flash(c(255, 226, 150), 1, 1.0)
	self:shake(14)
	self:fx("shockwave", spot + V(0, 1, 0), orange)
	giant:Destroy()
	for _, item in ipairs(tacos) do
		item.model:Destroy()
	end
	self:setDuck(self.ctx.after)
	self:say(MutationData.t("mut.cs.taco.3"), orange, 2.4, 100)
	self:fx("starBurst", self:duckCenter(), orange, "Mythic")
	self:fx("confetti", self:duckCenter(), {c(88, 190, 70), c(226, 58, 46), c(255, 210, 60), c(240, 188, 84)}, 44)
	self:sound("rare", 1, 1)
	local popAt = os.clock()
	self.onFrame = function()
		local t = os.clock() - popAt
		pose.bob = math.abs(math.sin(t * 6)) * 0.8 * math.max(0, 1 - t / 1.8)
		pose.wing = math.sin(t * 20) * 0.5 * math.max(0, 1 - t / 1.8)
	end
	self:phase(2.2, function(t)
		self:cam(spot + V(math.sin(t * 2) * 4, 4.5 + t, 13 + t * 3), spot + V(0, 2.5, 0), 62)
	end)
end

local MOODS = {
	glitched = {wall = c(8, 20, 24), floor = c(10, 30, 34), light = c(120, 255, 220), play = playGlitched},
	charged = {wall = c(26, 28, 44), floor = c(36, 40, 60), light = c(160, 170, 255), play = playCharged},
	frozen = {wall = c(60, 90, 120), floor = c(190, 220, 240), light = c(170, 220, 255), play = playFrozen},
	taco = {wall = c(110, 62, 30), floor = c(150, 100, 56), light = c(255, 214, 150), play = playTaco},
}

local playing = false
local waiting = 0 -- Szenen, die auf ihren Start warten (laufen strikt nacheinander, nie gleichzeitig)

function MutationBuilder.isPlaying(): boolean
	return playing or waiting > 0
end

local function runScene(id: string, ctx: any, mood: any, handle: any)
	local ok, scene = pcall(newScene, id, ctx, mood)
	if not ok then
		warn("[Mutation] Cutscene konnte nicht starten: " .. tostring(scene))
		playing = false
		handle.finished = true
		if ctx.onDone then
			safe(ctx.onDone)
		end
		return
	end
	handle.scene = scene
	if handle.skipRequested then
		scene.skipped = true
	end
	local played, err = pcall(mood.play, scene)
	if not played then
		warn("[Mutation] Cutscene " .. id .. " abgebrochen: " .. tostring(err))
	end
	-- Zum Schluss: wer ueberspringt, sieht trotzdem kurz die fertige Ente
	pcall(function()
		if scene.skipped and scene.stage.Parent then
			scene.onFrame = nil
			scene:setDuck(ctx.after)
			local pose = newPose(scene)
			scene:cam(DUCK_SPOT + V(0, 4.5, 14), DUCK_SPOT + V(0, 2.5, 0), 62)
			scene:say(MutationData.nameOf(id) .. "!", MutationData.get(id).color, 1.0, 80)
			local started = os.clock()
			while os.clock() - started < 1.0 do
				pose.bob = math.abs(math.sin((os.clock() - started) * 7)) * 0.4
				RunService.RenderStepped:Wait()
			end
		else
			scene:wait(0.6)
		end
	end)
	scene.done = true
	pcall(function()
		scene:destroy()
	end)
	playing = false
	handle.finished = true
	if ctx.onDone then
		safe(ctx.onDone)
	end
end

function MutationBuilder.playCutscene(id: string, ctx: any): any
	local mood = MOODS[id]
	local handle: any = {finished = false, skipRequested = false}
	if not mood then
		if ctx and ctx.onDone then
			task.defer(ctx.onDone)
		end
		handle.finished = true
		return {skip = function() end, isDone = function(): boolean return true end}
	end
	-- Laeuft schon eine Cutscene (oder warten andere), reihen wir uns hinten an statt zu stoeren
	waiting += 1
	task.spawn(function()
		while playing do
			task.wait(0.1)
		end
		playing = true
		waiting -= 1
		runScene(id, ctx, mood, handle)
	end)
	return {
		skip = function()
			handle.skipRequested = true
			if handle.scene then
				handle.scene.skipped = true
			end
		end,
		isDone = function(): boolean
			return handle.finished
		end,
	}
end

return MutationBuilder