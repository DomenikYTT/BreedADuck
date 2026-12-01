-- Darsteller fuer das Intro "The Fall of the Ducks" (und den Begleiter im Spiel).
-- hero: Klon des eigenen Avatars. Er behaelt Aussehen und die eigenen Animationen aus dem
--       Animate-Skript; darueber legt eine Posen-Ebene Schlag, Energiestrahl, Wirbeln usw.
-- duck: Ente aus dem DuckBuilder mit Bewegungsmodi und "Jelly"-Federn (stauchen, strecken,
--       nachwabbeln). Der Endgegner ist dieselbe Ente, nur riesig.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local DuckBuilder = require(Root.Build.DuckBuilder)

local Actors = {}

local CF = CFrame.new
local V3 = Vector3.new
local Angles = CFrame.Angles
local rad = math.rad
local sin, cos, abs = math.sin, math.cos, math.abs

local function approach(current: number, goal: number, rate: number, dt: number): number
	return current + (goal - current) * math.min(1, dt * rate)
end

-- Posen fuer den Avatar (R15-Gelenknamen; fehlende Gelenke werden uebersprungen) -------------------
local POSES = {}
Actors.POSES = POSES

-- Kampfhaltung
function POSES.ready(t: number)
	local breathe = sin(t * 3) * rad(2)
	return {
		Root = CF(0, -0.3, 0) * Angles(rad(-8), 0, 0),
		Waist = Angles(rad(4) + breathe, rad(-12), 0),
		RightShoulder = Angles(rad(35), 0, rad(12)),
		RightElbow = Angles(rad(70), 0, 0),
		LeftShoulder = Angles(rad(45), 0, rad(-12)),
		LeftElbow = Angles(rad(80), 0, 0),
		RightHip = Angles(rad(-14), 0, rad(6)),
		LeftHip = Angles(rad(22), 0, rad(-6)),
		RightKnee = Angles(rad(-18), 0, 0),
		LeftKnee = Angles(rad(-24), 0, 0),
	}
end

-- Faustschlag rechts
function POSES.punch(_t: number)
	return {
		Root = Angles(rad(-12), rad(-20), 0),
		Waist = Angles(rad(-4), rad(30), 0),
		RightShoulder = Angles(rad(92), 0, rad(-6)),
		RightElbow = Angles(rad(4), 0, 0),
		LeftShoulder = Angles(rad(30), 0, rad(-25)),
		LeftElbow = Angles(rad(90), 0, 0),
		RightHip = Angles(rad(-25), 0, 0),
		LeftHip = Angles(rad(35), 0, 0),
		LeftKnee = Angles(rad(-30), 0, 0),
	}
end

-- Ausholen zum Wurf (Energiekugel ueber dem Kopf)
function POSES.windup(t: number)
	return {
		Waist = Angles(rad(10), rad(-28), 0),
		RightShoulder = Angles(rad(165 + sin(t * 30) * 2), 0, rad(18)),
		RightElbow = Angles(rad(55), 0, 0),
		LeftShoulder = Angles(rad(70), 0, rad(-10)),
		LeftElbow = Angles(rad(20), 0, 0),
		LeftHip = Angles(rad(30), 0, 0),
		RightHip = Angles(rad(-20), 0, 0),
		Neck = Angles(rad(10), 0, 0),
	}
end

-- Beide Haende nach vorn: Energiestrahl
function POSES.beam(t: number)
	local tremble = sin(t * 47) * rad(1.6)
	return {
		Root = CF(0, -0.45, 0) * Angles(rad(-10), 0, 0),
		Waist = Angles(rad(-4) + tremble, 0, 0),
		RightShoulder = Angles(rad(88) + tremble, 0, rad(-14)),
		LeftShoulder = Angles(rad(88) - tremble, 0, rad(14)),
		RightElbow = Angles(rad(6), 0, 0),
		LeftElbow = Angles(rad(6), 0, 0),
		RightHip = Angles(rad(-24), 0, rad(8)),
		LeftHip = Angles(rad(30), 0, rad(-8)),
		RightKnee = Angles(rad(-10), 0, 0),
		LeftKnee = Angles(rad(-38), 0, 0),
		Neck = Angles(rad(-6), 0, 0),
	}
end

-- Durch die Luft geschleudert
function POSES.flail(t: number)
	return {
		Waist = Angles(rad(10 * sin(t * 6)), rad(14 * sin(t * 4)), 0),
		RightShoulder = Angles(rad(140 + 35 * sin(t * 15)), 0, rad(35 + 25 * sin(t * 11))),
		LeftShoulder = Angles(rad(140 + 35 * sin(t * 15 + 2.1)), 0, rad(-35 - 25 * sin(t * 13))),
		RightElbow = Angles(rad(30 + 30 * sin(t * 17)), 0, 0),
		LeftElbow = Angles(rad(30 + 30 * sin(t * 16 + 1)), 0, 0),
		RightHip = Angles(rad(25 * sin(t * 13)), 0, rad(14)),
		LeftHip = Angles(rad(-25 * sin(t * 13)), 0, rad(-14)),
		RightKnee = Angles(rad(-35 + 25 * sin(t * 12)), 0, 0),
		LeftKnee = Angles(rad(-35 - 25 * sin(t * 12)), 0, 0),
		Neck = Angles(rad(18 * sin(t * 7)), rad(20 * sin(t * 5)), 0),
	}
end

-- Getroffen, nach hinten geworfen
function POSES.hurt(_t: number)
	return {
		Waist = Angles(rad(20), 0, 0),
		Neck = Angles(rad(24), 0, 0),
		RightShoulder = Angles(rad(65), 0, rad(35)),
		LeftShoulder = Angles(rad(65), 0, rad(-35)),
		RightElbow = Angles(rad(25), 0, 0),
		LeftElbow = Angles(rad(25), 0, 0),
		RightHip = Angles(rad(35), 0, 0),
		LeftHip = Angles(rad(15), 0, 0),
		RightKnee = Angles(rad(-30), 0, 0),
	}
end

-- Erschoepft auf einem Knie
function POSES.kneel(t: number)
	local pant = sin(t * 5.5)
	return {
		Root = CF(0, -1.0, 0) * Angles(rad(-20 + pant * 3), 0, 0),
		Waist = Angles(rad(-10 + pant * 4), 0, 0),
		Neck = Angles(rad(16 - pant * 4), 0, 0),
		RightHip = Angles(rad(75), 0, rad(4)),
		RightKnee = Angles(rad(-95), 0, 0),
		LeftHip = Angles(rad(20), 0, rad(-6)),
		LeftKnee = Angles(rad(-110), 0, 0),
		RightShoulder = Angles(rad(30), 0, rad(-8)),
		RightElbow = Angles(rad(40), 0, 0),
		LeftShoulder = Angles(rad(-10), 0, rad(-14)),
	}
end

-- Arme schuetzend vors Gesicht
function POSES.brace(_t: number)
	return {
		Root = CF(0, -0.45, 0) * Angles(rad(-14), 0, 0),
		RightShoulder = Angles(rad(105), 0, rad(-40)),
		RightElbow = Angles(rad(95), 0, 0),
		LeftShoulder = Angles(rad(100), 0, rad(40)),
		LeftElbow = Angles(rad(95), 0, 0),
		Neck = Angles(rad(-18), 0, 0),
		RightHip = Angles(rad(-10), 0, 0),
		LeftHip = Angles(rad(28), 0, 0),
		LeftKnee = Angles(rad(-35), 0, 0),
		RightKnee = Angles(rad(-20), 0, 0),
	}
end

-- Landung in der Hocke
function POSES.land(_t: number)
	return {
		Root = CF(0, -0.65, 0) * Angles(rad(-14), 0, 0),
		RightHip = Angles(rad(55), 0, rad(10)),
		LeftHip = Angles(rad(55), 0, rad(-10)),
		RightKnee = Angles(rad(-80), 0, 0),
		LeftKnee = Angles(rad(-80), 0, 0),
		RightShoulder = Angles(rad(40), 0, rad(35)),
		LeftShoulder = Angles(rad(40), 0, rad(-35)),
	}
end

-- Verwirrt umsehen
function POSES.lookAround(t: number)
	local turn = sin(t * 1.7)
	return {
		Neck = Angles(rad(6 * sin(t * 2.3)), rad(48 * turn), rad(-8 * turn)),
		Waist = Angles(0, rad(14 * turn), 0),
		RightShoulder = Angles(rad(18), 0, rad(10)),
		LeftShoulder = Angles(rad(18), 0, rad(-10)),
	}
end

-- Am Kopf kratzen
function POSES.scratch(t: number)
	return {
		Neck = Angles(rad(-8), rad(10 * sin(t * 2)), rad(12)),
		RightShoulder = Angles(rad(150), 0, rad(30)),
		RightElbow = Angles(rad(110 + 10 * sin(t * 14)), 0, 0),
		LeftShoulder = Angles(rad(10), 0, rad(-6)),
	}
end

-- Avatar-Darsteller ------------------------------------------------------------------------------
local function readAnimations(character: Model): {[string]: string}
	local ids = {}
	local animate = character:FindFirstChild("Animate")
	if not animate then
		return ids
	end
	for _, value in ipairs(animate:GetChildren()) do
		if value:IsA("StringValue") then
			local chosen: Animation? = nil
			for _, child in ipairs(value:GetChildren()) do
				if child:IsA("Animation") and child.AnimationId ~= "" and (chosen == nil or child.Name == "Animation1") then
					chosen = child
				end
			end
			if chosen then
				ids[string.lower(value.Name)] = chosen.AnimationId
			end
		end
	end
	return ids
end

function Actors.hero(scene: any, source: Model): any?
	local wasArchivable = source.Archivable
	source.Archivable = true
	local ok, cloned = pcall(function()
		return source:Clone()
	end)
	source.Archivable = wasArchivable
	if not ok or not cloned then
		return nil
	end
	local model = cloned :: Model
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local rootPart = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		model:Destroy()
		return nil
	end
	local ids = readAnimations(source)
	model.Name = "IntroHero"
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("ForceField") or item:IsA("BodyMover") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Anchored = false
			item.LocalTransparencyModifier = 0
		elseif item:IsA("Decal") then
			item.LocalTransparencyModifier = 0
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.EvaluateStateMachine = false
	rootPart.Anchored = true
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local joints = {}
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("Motor6D") or item:IsA("AnimationConstraint") then
			joints[item.Name] = item
		end
	end
	local r15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local height = if r15 then humanoid.HipHeight + rootPart.Size.Y / 2 else rootPart.Size.Y * 1.5

	local hero: any = {
		model = model, humanoid = humanoid, root = rootPart, animator = animator, joints = joints,
		height = height, r15 = r15, scene = scene,
		cf = rootPart.CFrame * CF(0, -height, 0), -- Bodenpunkt, Blickrichtung = LookVector
		offset = CFrame.identity, -- Drehung um die Koerpermitte (Salto, Wirbeln)
		tracks = {}, speeds = {}, base = nil,
		layer = {}, styleFn = nil, styleTime = 0, styleWeight = 1, styleRate = 10,
	}
	model.Parent = scene.folder
	rootPart.CFrame = hero.cf * CF(0, height, 0)

	local function load(name: string): AnimationTrack?
		local cached = hero.tracks[name]
		if cached ~= nil then
			return cached or nil
		end
		local track = nil
		local id = ids[name]
		if id then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local loaded, result = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if loaded then
				track = result
			end
		end
		hero.tracks[name] = track or false
		return track
	end
	hero.load = load
	for _, name in ipairs({"idle", "walk", "run", "jump", "fall", "toolslash", "toollunge", "point", "cheer", "wave", "laugh"}) do
		load(name)
	end
	task.spawn(function()
		local list = {}
		for _, id in pairs(ids) do
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			table.insert(list, animation)
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)

	-- Grundbewegung (Schleife): idle, walk, run, fall ...
	function hero:loop(name: string, fade: number?, speed: number?)
		local track = load(name)
		if self.base == name then
			if track and speed then
				self.speeds[track] = speed
			end
			return
		end
		local old = self.base and load(self.base)
		if old then
			old:Stop(fade or 0.25)
		end
		self.base = name
		if track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Core
			track:Play(fade or 0.25, 1, (speed or 1) * scene.timeScale)
			self.speeds[track] = speed or 1
		end
	end

	-- Einmalige Aktion (Schlag, Jubeln, Zeigen ...)
	function hero:act(name: string, fade: number?, speed: number?, looped: boolean?): AnimationTrack?
		local track = load(name)
		if track then
			track.Looped = looped == true
			track.Priority = Enum.AnimationPriority.Action
			track:Play(fade or 0.1, 1, (speed or 1) * scene.timeScale)
			self.speeds[track] = speed or 1
		end
		return track
	end

	function hero:stopAct(name: string, fade: number?)
		local track = load(name)
		if track and track.IsPlaying then
			track:Stop(fade or 0.2)
		end
	end

	-- Prozedurale Pose (Funktion der Zeit oder Name aus POSES) ueber die Animationen legen
	function hero:style(fn: any, weight: number?, rate: number?)
		local f = if type(fn) == "string" then POSES[fn] else fn
		self.styleFn = f
		self.styleTime = 0
		self.styleWeight = weight or 1
		self.styleRate = rate or 10
		for _, entry in pairs(self.layer) do
			entry.goal = 0
		end
		if f then
			for name, cf in pairs(f(0)) do
				local entry = self.layer[name]
				if not entry then
					entry = {cf = cf, weight = 0}
					self.layer[name] = entry
				end
				entry.cf = cf
				entry.goal = self.styleWeight
				entry.rate = self.styleRate
			end
		end
	end

	function hero:release(rate: number?)
		self.styleFn = nil
		for _, entry in pairs(self.layer) do
			entry.goal = 0
			entry.rate = rate or 8
		end
	end

	function hero:face(target: Vector3)
		local p = self.cf.Position
		local flat = V3(target.X, p.Y, target.Z)
		if (flat - p).Magnitude > 0.01 then
			self.cf = CFrame.lookAt(p, flat)
		end
	end

	-- Bewegungsunschaerfe als Schweif am Oberkoerper
	function hero:trail(on: boolean, color: Color3?)
		if on and not self.trailParts then
			local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or rootPart
			local a0 = Instance.new("Attachment")
			a0.Position = V3(0, 1.1, 0)
			a0.Parent = torso
			local a1 = Instance.new("Attachment")
			a1.Position = V3(0, -1.6, 0)
			a1.Parent = torso
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Lifetime = 0.32
			trail.LightEmission = 0.7
			trail.FaceCamera = true
			trail.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
			trail.Transparency = NumberSequence.new(0.25, 1)
			trail.WidthScale = NumberSequence.new(1, 0.15)
			trail.Parent = torso
			self.trailParts = {trail, a0, a1}
		elseif not on and self.trailParts then
			for _, item in ipairs(self.trailParts) do
				item:Destroy()
			end
			self.trailParts = nil
		end
	end

	-- Kurzes Aufleuchten (Treffer, Anime-Frame)
	function hero:flash(color: Color3, duration: number, outline: boolean?)
		local light = Instance.new("Highlight")
		light.FillColor = color
		light.FillTransparency = if outline then 1 else 0
		light.OutlineColor = color
		light.OutlineTransparency = if outline then 0 else 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.Adornee = model
		light.Parent = model
		task.delay(duration, function()
			light:Destroy()
		end)
	end

	-- Animationen laufen mit der Szenen-Uhr (Zeitlupe), Posen-Ebene nach dem Animator
	hero.updater = scene:every(function(dt: number)
		if not model.Parent then
			return false
		end
		for track, speed in pairs(hero.speeds) do
			if track.IsPlaying then
				track:AdjustSpeed(speed * scene.timeScale)
			else
				hero.speeds[track] = nil
			end
		end
		if hero.styleFn then
			hero.styleTime += dt
			for name, cf in pairs(hero.styleFn(hero.styleTime)) do
				local entry = hero.layer[name]
				if entry then
					entry.cf = cf
				end
			end
		end
		rootPart.CFrame = hero.cf * CF(0, height, 0) * hero.offset
		return true
	end)
	hero.connection = RunService.PreSimulation:Connect(function(dt: number)
		for name, entry in pairs(hero.layer) do
			entry.weight = approach(entry.weight, entry.goal, entry.rate or 10, dt)
			if entry.weight > 0.002 then
				local joint = joints[name]
				if joint then
					joint.Transform = joint.Transform:Lerp(entry.cf, math.min(1, entry.weight))
				end
			end
		end
	end)

	function hero:destroy()
		scene:remove(hero.updater)
		hero.connection:Disconnect()
		model:Destroy()
	end

	return hero
end

-- Enten-Darsteller -------------------------------------------------------------------------------
local KEYS = {"bob", "roll", "pitch", "headYaw", "headPitch", "beak", "wing", "tail", "liftL", "liftR", "strideL", "strideR", "spin"}
local SCALED = {bob = true, liftL = true, liftR = true, strideL = true, strideR = true}

local function clearPose(out: any)
	for _, key in ipairs(KEYS) do
		out[key] = 0
	end
end

-- Fluegel: negative Werte spreizen nach aussen/oben, positive legen an.
local function modePose(duck: any, mode: string, mt: number, out: any)
	clearPose(out)
	local t = duck.time
	if mode == "idle" then
		out.bob = sin(t * 1.8) * 0.035
		out.wing = 0.05
		out.tail = sin(t * 2.4) * 0.1
		out.headYaw = sin(t * 0.55) * 0.35
		out.headPitch = sin(t * 0.8) * 0.05
	elseif mode == "stance" then
		local hop = sin(t * 5.5)
		out.bob = -0.16 + abs(hop) * 0.14
		out.pitch = -0.1
		out.wing = -0.5 + sin(t * 11) * 0.09
		out.tail = sin(t * 8) * 0.3
		out.liftL = math.max(0, hop) * 0.12
		out.liftR = math.max(0, -hop) * 0.12
		out.headPitch = -0.04
	elseif mode == "walk" or mode == "run" then
		local k = if mode == "run" then 1.45 else 1
		local s, c = sin(duck.phase), cos(duck.phase)
		out.bob = abs(s) * 0.17 * k
		out.roll = s * 0.15
		out.pitch = if mode == "run" then -0.14 else 0.04
		out.liftL = math.max(0, s) * 0.42 * k
		out.liftR = math.max(0, -s) * 0.42 * k
		out.strideL = c * 0.4 * k
		out.strideR = -c * 0.4 * k
		out.wing = if mode == "run" then -0.55 + abs(s) * 0.25 else 0.12
		out.tail = s * 0.28
		out.headPitch = sin(duck.phase * 2) * 0.07
	elseif mode == "fly" then
		local f = sin(t * 30)
		out.wing = -1.1 + f * 0.95
		out.bob = f * 0.1
		out.pitch = -0.15
		out.liftL, out.liftR, out.strideL, out.strideR = 0.35, 0.35, 0.3, 0.3
		out.tail = sin(t * 15) * 0.2
		out.headPitch = 0.1
	elseif mode == "flail" then
		out.wing = -1.0 + sin(t * 36) * 1.1
		out.beak = 0.55 + abs(sin(t * 21)) * 0.35
		out.liftL = 0.35 + sin(t * 23) * 0.3
		out.liftR = 0.35 + sin(t * 23 + 2) * 0.3
		out.strideL = sin(t * 19) * 0.5
		out.strideR = -sin(t * 19) * 0.5
		out.headYaw = sin(t * 9) * 0.6
		out.headPitch = sin(t * 7) * 0.35
		out.tail = sin(t * 26) * 0.45
		out.roll = sin(t * 5) * 0.2
	elseif mode == "dizzy" then
		out.roll = sin(t * 3) * 0.2
		out.headYaw = sin(t * 2.4) * 0.7
		out.headPitch = cos(t * 2.4) * 0.25
		out.bob = -0.05 + sin(t * 6) * 0.03
		out.wing = -0.2 + sin(t * 3) * 0.1
		out.beak = 0.15
	elseif mode == "quack" then
		out.beak = abs(sin(t * 15)) * 0.6
		out.headPitch = 0.25
		out.tail = sin(t * 18) * 0.25
		out.bob = abs(sin(t * 15)) * 0.05
	elseif mode == "roar" then
		local a = math.min(1, mt / 0.3)
		out.beak = 0.95 * a + sin(t * 45) * 0.04 * a
		out.headPitch = 0.12 * a + sin(t * 30) * 0.02
		out.pitch = 0.08 * a
		out.wing = -1.5 * a + sin(t * 20) * 0.08 * a
		out.tail = sin(t * 25) * 0.2 * a
		out.bob = -0.25 * a
	elseif mode == "laugh" then
		local beat = sin(t * 13)
		out.headPitch = 0.35 + beat * 0.06
		out.beak = 0.35 + abs(beat) * 0.5
		out.bob = abs(beat) * 0.22
		out.wing = -0.35 + beat * 0.15
		out.pitch = 0.1 + beat * 0.04
		out.tail = beat * 0.3
	elseif mode == "charge" then
		local a = math.min(1, mt / 0.6)
		out.wing = -2.0 * a + sin(t * 22) * 0.06
		out.headPitch = 0.25 * a
		out.beak = 0.25 + sin(t * 30) * 0.05
		out.pitch = 0.18 * a
		out.tail = sin(t * 30) * 0.12
		out.bob = sin(t * 40) * 0.02 * a
	elseif mode == "shoot" then
		out.beak = 0.9 + sin(t * 50) * 0.04
		out.headPitch = 0.04
		out.wing = -1.2 + sin(t * 26) * 0.1
		out.pitch = -0.06
		out.bob = sin(t * 44) * 0.03
	elseif mode == "crouch" then
		local a = math.min(1, mt / 0.25)
		out.bob = -0.55 * a
		out.wing = -1.3 * a
		out.pitch = -0.12 * a
		out.headPitch = -0.1 * a
		out.tail = 0.3 * a
	elseif mode == "swat" then
		-- Fluegel hoch, dann kraeftig nach vorn/unten schlagen
		local a = math.clamp(mt / 0.18, 0, 1)
		local b = math.clamp((mt - 0.18) / 0.12, 0, 1)
		out.wing = -2.1 * a + 2.5 * b
		out.headPitch = 0.1 - 0.25 * b
		out.pitch = -0.15 * b
		out.beak = 0.3 * b
	elseif mode == "hit" then
		out.headPitch = 0.3
		out.pitch = 0.25
		out.wing = -1.4
		out.beak = 0.6
		out.tail = sin(t * 30) * 0.3
	elseif mode == "proud" then
		out.headPitch = 0.22 + sin(t * 2) * 0.03
		out.pitch = 0.06
		out.wing = 0.1
		out.tail = sin(t * 3) * 0.2
		out.bob = sin(t * 1.8) * 0.03
	end
end

local function findCape(rig: any): any?
	for _, entry in ipairs(rig.entries) do
		if entry.part.Material == Enum.Material.Fabric then
			return entry
		end
	end
	return nil
end

local function applyJelly(duck: any, ground: CFrame)
	local rig = duck.rig
	local j = duck.jelly
	local sy = math.clamp(j.sy, 0.4, 1.9)
	local side = 1 / math.sqrt(sy)
	local shearX, shearZ = j.x, j.z
	local cframes = rig.cframes
	local deform = abs(sy - 1) > 0.0015 or abs(shearX) > 0.0015 or abs(shearZ) > 0.0015
	if deform then
		for i = 1, #cframes do
			local c = cframes[i]
			local p = ground:PointToObjectSpace(c.Position)
			cframes[i] = c.Rotation + ground:PointToWorldSpace(V3(p.X * side + shearX * p.Y, p.Y * sy, p.Z * side + shearZ * p.Y))
		end
	end
	local sizeSy = if deform then sy else 1
	if abs(sizeSy - duck.sizeSy) > 0.006 or (sizeSy == 1 and duck.sizeSy ~= 1) then
		duck.sizeSy = sizeSy
		local scale = rig.scale
		local groundRot = ground.Rotation
		local s2 = 1 / math.sqrt(sizeSy)
		for i, entry in ipairs(rig.entries) do
			local base = entry.size0 * scale
			if sizeSy == 1 then
				entry.part.Size = base
			else
				local r = groundRot:ToObjectSpace(cframes[i].Rotation)
				local a, b, c = r.RightVector, r.UpVector, r.LookVector
				local fx = math.sqrt((a.X * s2) ^ 2 + (a.Y * sizeSy) ^ 2 + (a.Z * s2) ^ 2)
				local fy = math.sqrt((b.X * s2) ^ 2 + (b.Y * sizeSy) ^ 2 + (b.Z * s2) ^ 2)
				local fz = math.sqrt((c.X * s2) ^ 2 + (c.Y * sizeSy) ^ 2 + (c.Z * s2) ^ 2)
				entry.part.Size = V3(base.X * fx, base.Y * fy, base.Z * fz)
			end
		end
	end
end

local function updateDuck(duck: any, dt: number)
	duck.time += dt
	duck.modeTime += dt
	duck.prevTime += dt
	if duck.mode == "walk" or duck.mode == "run" then
		duck.phase += dt * duck.stepRate * (if duck.mode == "run" then 1.5 else 1)
	end
	local target, prev = duck.target, duck.prev
	modePose(duck, duck.mode, duck.modeTime, target)
	if duck.blend < 1 then
		duck.blend = math.min(1, duck.blend + dt / duck.blendTime)
		modePose(duck, duck.prevMode, duck.prevTime, prev)
		local a = duck.blend * duck.blend * (3 - 2 * duck.blend)
		for _, key in ipairs(KEYS) do
			target[key] = prev[key] + (target[key] - prev[key]) * a
		end
	end
	for key, value in pairs(duck.over) do
		target[key] = value
	end
	for key, value in pairs(duck.add) do
		target[key] += value
	end
	if duck.mouth > target.beak then
		target.beak = duck.mouth
	end
	local rig = duck.rig
	local unit = rig.size * rig.scale
	local pose = duck.pose
	for _, key in ipairs(KEYS) do
		pose[key] = if SCALED[key] then target[key] * unit else target[key]
	end

	-- Jelly-Federn (halb-implizit, stabil auch bei Rucklern)
	local j = duck.jelly
	local step = math.min(dt, 1 / 30)
	local rest = 1 + sin(duck.time * 1.7) * j.breathe
	j.vy += (-(j.sy - rest) * j.stiff - j.vy * j.damp) * step
	j.sy += j.vy * step
	j.vx += (-j.x * j.stiff - j.vx * j.damp) * step
	j.x += j.vx * step
	j.vz += (-j.z * j.stiff - j.vz * j.damp) * step
	j.z += j.vz * step
	if duck.mode == "laugh" then
		duck.beat -= dt
		if duck.beat <= 0 then
			duck.beat = 0.24
			j.vy += 0.9
		end
	end

	local ground = duck.cf
	if duck.tumble ~= CFrame.identity then
		local cy = rig.layout.body.Y
		ground = ground * CF(0, cy, 0) * duck.tumble * CF(0, -cy, 0)
	end
	if duck.cape then
		local entry = duck.cape
		local scale = rig.scale
		local half = entry.size0.Y * scale * 0.5
		local base = entry.base.Rotation + entry.base.Position * scale
		local flutter = sin(duck.time * 2.6) * 0.07 + sin(duck.time * 4.9) * 0.035 + duck.capeLift
		entry.offset = base * CF(0, half, 0) * Angles(flutter, 0, 0) * CF(0, -half, 0)
	end
	DuckBuilder.solve(rig, ground, pose)
	applyJelly(duck, ground)
	workspace:BulkMoveTo(rig.parts, rig.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function Actors.duck(scene: any, def: any, opts: any?): any
	local o = opts or {}
	local rig = DuckBuilder.build(def, {shiny = o.shiny})
	local model = rig.model
	model.Name = o.name or ("Intro_" .. tostring(def.id))
	model.Parent = o.parent or scene.folder
	local look = def.look
	local duck: any = {
		rig = rig, model = model, def = def, scene = scene,
		cf = o.cf or CFrame.identity, tumble = CFrame.identity,
		pose = DuckBuilder.newPose(), target = {}, prev = {},
		mode = o.mode or "idle", modeTime = 0, prevMode = "idle", prevTime = 0, blend = 1, blendTime = 0.2,
		time = math.random() * 20, phase = 0, stepRate = o.stepRate or 9, beat = 0,
		over = {}, add = {}, mouth = 0, capeLift = 0,
		jelly = {sy = 1, vy = 0, x = 0, vx = 0, z = 0, vz = 0, stiff = o.stiff or 160, damp = o.damp or 9, breathe = o.breathe or 0.012},
		sizeSy = 1, eyes = {}, cape = findCape(rig),
	}
	clearPose(duck.target)
	clearPose(duck.prev)
	if look.eyes then
		for _, part in ipairs(rig.parts) do
			if part.Material == Enum.Material.Neon and part.Color == look.eyes then
				table.insert(duck.eyes, part)
			end
		end
		local head = model:FindFirstChild("Head")
		if head then
			local light = Instance.new("PointLight")
			light.Color = look.eyes
			light.Range = math.min(60, 3.5 * rig.size)
			light.Brightness = 0
			light.Shadows = false
			light.Parent = head
			duck.eyeLight = light
		end
	end

	function duck:setMode(mode: string, blend: number?)
		if self.mode == mode then
			return
		end
		self.prevMode, self.prevTime = self.mode, self.modeTime
		self.mode, self.modeTime = mode, 0
		self.blendTime = blend or 0.2
		self.blend = if self.blendTime <= 0 then 1 else 0
	end

	-- Jelly: sofort stauchen (0..1) bzw. Stoss in die Feder
	function duck:squash(amount: number)
		self.jelly.sy = math.min(self.jelly.sy, 1 - amount)
		self.jelly.vy = 0
	end

	function duck:stretch(amount: number)
		self.jelly.sy = math.max(self.jelly.sy, 1 + amount)
		self.jelly.vy = 0
	end

	function duck:pulse(velocity: number)
		self.jelly.vy += velocity
	end

	function duck:wobble(x: number, z: number)
		self.jelly.vx += x
		self.jelly.vz += z
	end

	function duck:face(target: Vector3)
		local p = self.cf.Position
		local flat = V3(target.X, p.Y, target.Z)
		if (flat - p).Magnitude > 0.01 then
			self.cf = CFrame.lookAt(p, flat)
		end
	end

	function duck:setEyes(level: number)
		local color = def.look.eyes
		if not color then
			return
		end
		local dark = color:Lerp(Color3.new(0, 0, 0), 0.8)
		for _, eye in ipairs(self.eyes) do
			eye.Color = dark:Lerp(color, math.clamp(level, 0, 1))
			eye.Material = if level > 0.2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if self.eyeLight then
			self.eyeLight.Brightness = math.max(0, level - 0.6) * 1.2
		end
	end

	function duck:setVisible(visible: boolean)
		model.Parent = if visible then (o.parent or scene.folder) else nil
	end

	-- Farbschweif an den Fluegelspitzen (Wirbelattacke, Flug)
	function duck:trail(on: boolean, color: Color3?, lifetime: number?)
		if on and not self.trailParts then
			local wings = {}
			for _, entry in ipairs(rig.entries) do
				if (entry.node == 5 or entry.node == 6) and not wings[entry.node] then
					wings[entry.node] = entry.part
				end
			end
			if not wings[5] or not wings[6] then
				return
			end
			local a0 = Instance.new("Attachment")
			a0.Parent = wings[5]
			local a1 = Instance.new("Attachment")
			a1.Parent = wings[6]
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Lifetime = lifetime or 0.3
			trail.LightEmission = 0.8
			trail.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.Parent = wings[5]
			self.trailParts = {trail, a0, a1}
		elseif not on and self.trailParts then
			for _, item in ipairs(self.trailParts) do
				item:Destroy()
			end
			self.trailParts = nil
		end
	end

	function duck:flash(color: Color3, duration: number, outline: boolean?)
		local light = Instance.new("Highlight")
		light.FillColor = color
		light.FillTransparency = if outline then 1 else 0
		light.OutlineColor = color
		light.OutlineTransparency = if outline then 0 else 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.Adornee = model
		light.Parent = model
		task.delay(duration, function()
			light:Destroy()
		end)
	end

	duck.updater = scene:every(function(dt: number)
		if duck.dead then
			return false
		end
		if model.Parent then
			updateDuck(duck, dt)
		end
		return true
	end)

	function duck:destroy()
		self.dead = true
		scene:remove(self.updater)
		model:Destroy()
	end

	updateDuck(duck, 0)
	return duck
end

Actors.approach = approach
return Actors
