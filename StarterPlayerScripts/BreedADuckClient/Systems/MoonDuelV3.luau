--!nonstrict
-- Mond-Duell, Regie Version 3 (Kampfstil wie "The Strongest Battlegrounds", Anime-Variante).
-- Eigenes Modul, damit MoonDuel klein bleibt (sehr grosse Skripte werden von Werkzeugen leicht
-- abgeschnitten). Die Bausteine (Boden-Koordinaten, Effekte, Schwerter) reicht MoonDuel beim
-- Aufruf als Tabelle herein, siehe Ende der Datei.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PartKit = require(Root:WaitForChild("Build"):WaitForChild("PartKit"))
local Audio = require(script.Parent:WaitForChild("Intro"):WaitForChild("Audio"))
local VFX = require(script.Parent:WaitForChild("MoonDuelVFX"))

local Camera = workspace.CurrentCamera
local V3 = Vector3.new
local CF = CFrame.new
local Angles = CFrame.Angles
local rad = math.rad
local sin = math.sin
local TAU = math.pi * 2
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local Ease = Enum.EasingStyle
local Dir = Enum.EasingDirection

-- von MoonDuel uebergeben (beim Aufruf gesetzt)
local G, S, STAGE, PLANET_DIR, PLANET_DISTANCE
local GOLD, GOLD_HOT, STAR_BLUE, VIOLET, VIOLET_HOT
local anchored, burst, debris, dust, eyeAt, faceShot, magicCircle, orbit, ring, screenOf, seq
local shootingStar, slash, starPillar, swordTip, swordTo

-- Regie Version 3 (Kampfstil wie "The Strongest Battlegrounds"): schwere Treffer mit langem Ausholen,
-- sehr kurzem Schlag und Nachschwingen, Freeze-Frames vor grossen Treffern, Mond-Schwerkraft (hohe,
-- langsame Boegen), harter Kontrast mit Randlicht vom Planeten.
-- Ablauf: Weite Einstellung -> Sprint (Begleitfahrt) -> Clash in der Luft (Schockwelle ueber den Boden)
-- -> Nahkampf -> Schattenregen -> Luft-Kombo + Meteor -> Strahlen-Duell -> Sternensaeule
-- -> Landung in Zeitlupe auf dem zersprungenen Mondboden. Rueckgabe false = uebersprungen.
local function directV3(ctx: any): boolean
	local scene = ctx.scene
	local hero, shadow = ctx.hero, ctx.shadow
	local H, D = hero.duck, shadow.duck
	local base = ctx.baseGrade or {TintColor = WHITE, Saturation = 0, Contrast = 0, Brightness = 0}
	-- Abstand Mitte zu Mitte im Nahkampf: die Enten sind gut 8 Studs lang (Schnabel bis Schwanz)
	-- und duerfen sich nie durchdringen; die langen Klingen reichen trotzdem bis zum Gegner
	local REACH = 8.8
	local function wait(t) return scene:wait(t) end
	local function real(t) return scene:waitReal(t) end
	local function camera(eye, target, fov, duration, style)
		local cf = CFrame.lookAt(eye, target)
		scene:focus((eye - target).Magnitude, 24, 0.12)
		if duration then scene:glide(cf, duration, fov, style) else scene:cut(cf, fov) end
	end
	-- Reissschwenk: sehr schnelle Kamerafahrt mit kurzer Unschaerfe
	local function whip(eye, target, fov)
		scene:blurPulse(12, 0.2)
		camera(eye, target, fov, 0.14, Ease.Quad)
	end
	local function screenAt(p: Vector3): Vector2
		local s = screenOf(p)
		return Vector2.new(s.X.Offset, s.Y.Offset)
	end
	local function colorOf(duck) return if duck == H then GOLD else VIOLET end
	local function hotOf(duck) return if duck == H then GOLD_HOT else VIOLET_HOT end
	local function flatDir(from: Vector3, to: Vector3): Vector3
		local d = (to - from) * V3(1, 0, 1)
		return if d.Magnitude > 0.01 then d.Unit else V3(1, 0, 0)
	end
	local function ground(p: Vector3): Vector3
		return V3(p.X, STAGE.Y, p.Z)
	end
	local function slowmo(scale, hold)
		scene:slowmo(scale, 30)
		Audio.slowmo(true, 0.7)
		local ok = real(hold)
		scene:slowmo(1, 16)
		Audio.slowmo(false)
		return ok
	end
	-- Freeze-Frame vor grossen Treffern: Bild steht, Farbe weicht, Kamera drueckt hinein
	local function freeze(duration)
		VFX.hitstop(ctx, duration, 0.012)
		scene:tint({TintColor = rgb(214, 226, 255), Saturation = -0.7, Contrast = 0.55, Brightness = 0}, 0.04)
		scene:kick(-7)
		scene:speedLines(0.9, WHITE)
		Audio.play("riser", 1.9, 0.35)
		local ok = real(duration)
		scene:speedLines(0)
		scene:tint(base, 0.06)
		return ok
	end

	local function hit(point, color, power)
		VFX.sparks(ctx, point, color, math.floor(16 * power), math.min(power, 2))
		VFX.flare(ctx, point, color, 3 + power * 2.5)
		VFX.impactStar(ctx, point, color, 2.5 + power * 2.2)
		if power >= 1.5 then
			VFX.hitstop(ctx, 0.05 + 0.025 * power)
		end
		burst(ctx, point, color, 8 * power, {hot = WHITE, size = 0.6, speed = {16, 42}, life = {0.2, 0.5}})
		scene:shake(0.16 * power)
		scene:kick(2.2 * power)
		ctx.signature.lightning(point, color, power)
		Audio.play("crack", 1.1 + ctx.rng:NextNumber(0, 0.2), 0.18)
		Audio.play("impact", 1.05 + ctx.rng:NextNumber(0, 0.15), math.min(1, 0.36 * power))
	end
	-- Grosser Treffer: Treffer-Frames, Druckwelle zur Kamera, tiefer Knall
	local function heavyImpact(point, color, power)
		hit(point, color, power)
		VFX.impactFrames(ctx, screenAt(point), if color == VIOLET then "violet" else "gold")
		VFX.shock(ctx, point, (Camera.CFrame.Position - point), 1, 6 + power * 3, WHITE, 0.35, 0.5)
		Audio.play("boom", 1.0, 0.5)
	end

	-- Sprung mit Mond-Schwerkraft: in die Knie, hoher langsamer Bogen, Landung mit Staub
	local function leap(duck, destination: CFrame, apex: number, duration: number, opts: any?)
		local o = opts or {}
		local from = duck.cf
		local p0, p1 = from.Position, destination.Position
		duck:setMode("fly", 0.06)
		duck:squash(0.3)
		duck.capeLift = 0.9
		if p0.Y < STAGE.Y + 0.5 then
			dust(ctx, ground(p0), 7, 0.7)
		end
		VFX.windRing(ctx, p0 + V3(0, 2, 0), p1 - p0 + V3(0, apex * 2, 0), 4, hotOf(duck), 0.35)
		Audio.play("whoosh", 0.85 + ctx.rng:NextNumber(0, 0.15), 0.45)
		Audio.play("wings", 0.9, 0.35)
		scene:animate(duration, function(_, t)
			local pos = p0:Lerp(p1, t) + V3(0, apex * 4 * t * (1 - t), 0)
			duck.cf = CFrame.new(pos) * from.Rotation:Lerp(destination.Rotation, math.min(1, t * 1.6))
		end, Ease.Linear)
		scene:after(duration, function()
			if o.land ~= false and p1.Y < STAGE.Y + 0.5 then
				duck:setMode("stance", 0.08)
				duck:squash(0.32)
				duck.capeLift = 0
				dust(ctx, p1, 8, 0.85)
				Audio.play("thud", 0.9, 0.4)
			end
		end)
	end

	-- Sprint ueber den Mondboden: grosse, flache Hopser, Staub bei jedem Aufsetzen
	local function sprint(duck, destination: CFrame, duration: number)
		local from = duck.cf
		duck:setMode("run", 0.06)
		local steps = 0
		scene:animate(duration, function(a, t)
			local hop = math.abs(sin(t * math.pi * 3)) * 1.1
			duck.cf = from:Lerp(destination, a) + V3(0, hop, 0)
			local n = math.floor(t * 3)
			if n > steps then
				steps = n
				dust(ctx, ground(duck.cf.Position), 4, 0.55)
				Audio.play("thud", 1.3, 0.2)
			end
		end, Ease.Quad, Dir.In)
	end

	-- Rutschen nach einem Treffer: Staubspur und Gesteinssplitter
	local function skid(duck, destination: CFrame, duration: number)
		local from = duck.cf
		local last = 0
		duck:setMode("hit", 0.03)
		scene:animate(duration, function(a, t)
			duck.cf = from:Lerp(destination, a)
			if t - last > 0.08 then
				last = t
				local p = ground(duck.cf.Position)
				VFX.smoke(ctx, p + V3(0, 0.4, 0), 2, 0.55)
				VFX.grit(ctx, p + V3(0, 0.3, 0), 3, 0.45)
			end
		end, Ease.Quart, Dir.Out)
		scene:after(duration, function()
			duck:setMode("stance", 0.12)
		end)
		Audio.play("rockBreak", 1.15, 0.35)
	end

	-- Rueckstoss durch die Luft (Mond-Schwerkraft) bis zum Boden
	local function knock(duck, destination: CFrame, apex: number, duration: number, flips: number?)
		local from = duck.cf
		local p0, p1 = from.Position, destination.Position
		local spin = (flips or 0) * TAU
		duck:setMode("hit", 0.03)
		scene:animate(duration, function(_, t)
			duck.cf = CFrame.new(p0:Lerp(p1, t) + V3(0, apex * 4 * t * (1 - t), 0)) * destination.Rotation
			duck.tumble = Angles(-spin * t, 0, 0)
		end, Ease.Linear)
		scene:after(duration, function()
			duck.tumble = CFrame.identity
			duck:squash(0.35)
			if p1.Y < STAGE.Y + 0.5 then
				dust(ctx, ground(p1), 10, 1)
				Audio.play("thud", 0.8, 0.5)
				Audio.play("rockBreak", 0.95, 0.4)
			end
		end)
	end

	-- Teleport: Nachbild und Windring am Start, Windring am Ziel
	local function blink(duck, destination: CFrame)
		local from = duck.cf.Position
		local travel = destination.Position - from
		ctx.signature.afterimage(duck, colorOf(duck))
		if travel.Magnitude > 0.5 then
			VFX.windRing(ctx, from + V3(0, 2.5, 0), travel, 5, hotOf(duck), 0.28)
			VFX.speedCone(ctx, from + V3(0, 2.5, 0), travel, math.min(16, travel.Magnitude), hotOf(duck), 0.22)
			VFX.windRing(ctx, destination.Position + V3(0, 2.5, 0), travel, 4, WHITE, 0.22)
		end
		duck.cf = destination
		Audio.play("zip", 1.1 + ctx.rng:NextNumber(0, 0.3), 0.65)
	end

	-- Schwerer Hieb: Ausholen (lang), Zuschlagen (sehr kurz), Durchziehen und Nachschwingen.
	-- o.body = trifft den Koerper, sonst Klinge gegen Klinge. o.onHit(point) beim Treffer.
	-- Rueckgabe: Zeit bis zum Treffer.
	local function strike(attacker, defender, kind: string, o: any?): number
		local opts = o or {}
		local duck, sword = attacker.duck, attacker.sword
		local power = opts.power or 1
		local wind = opts.wind or 0.16
		local toward = flatDir(duck.cf.Position, defender.duck.cf.Position)
		local up = V3(0, 1, 0)
		local token = {}
		duck.strikeToken = token
		-- Ausholen: in die Knie, zurueck lehnen, Klinge weit nach hinten
		duck:setMode("crouch", 0.05)
		duck.over.pitch = 0.24
		duck.over.wing = -1.7
		duck:squash(0.16)
		if kind == "side" then
			swordTo(ctx, sword, -80, 100, 0, wind, Ease.Quad, Dir.Out)
		elseif kind == "up" then
			swordTo(ctx, sword, -160, -10, 0, wind, Ease.Quad, Dir.Out)
		else
			swordTo(ctx, sword, 55, 0, 0, wind, Ease.Quad, Dir.Out)
		end
		scene:after(wind * 0.6, function()
			VFX.flare(ctx, swordTip(sword), sword.hot, 2.2 * power)
		end)
		-- Zuschlagen
		scene:after(wind, function()
			duck:setMode("swat", 0.02)
			duck.over.pitch = -0.3
			duck:stretch(0.14)
			local lungeFrom = duck.cf
			-- Ausfallschritt nur so weit, dass die Koerper Abstand halten
			local room = (defender.duck.cf.Position - lungeFrom.Position).Magnitude - REACH
			local lunge = math.min(opts.lunge or 1.8, math.max(0, room))
			scene:animate(0.12, function(a)
				duck.cf = lungeFrom + toward * (a * lunge)
			end, Ease.Quint, Dir.Out)
			local shoulder = (duck.rig.nodes[2] * CF(0, 1, 0)).Position
			local plane, from, to
			if kind == "side" then
				swordTo(ctx, sword, -90, -85, 0, 0.07, Ease.Quint, Dir.Out)
				plane = CFrame.fromMatrix(shoulder, toward, toward:Cross(up))
				from, to = rad(-80), rad(85)
			elseif kind == "up" then
				swordTo(ctx, sword, 15, 10, 0, 0.07, Ease.Quint, Dir.Out)
				plane = CFrame.fromMatrix(shoulder, toward, up)
				from, to = rad(-60), rad(100)
			else
				swordTo(ctx, sword, -125, 5, 0, 0.07, Ease.Quint, Dir.Out)
				plane = CFrame.fromMatrix(shoulder, toward, up)
				from, to = rad(105), rad(-55)
			end
			slash(ctx, plane, sword.length * 1.1, from, to, sword.color, sword.hot, 1.6 * power, 0.3)
			Audio.play("swing", 0.95 + ctx.rng:NextNumber(0, 0.2), 0.9)
			if not opts.body and (duck.cf.Position - defender.duck.cf.Position).Magnitude < 18 then
				local meet = (duck.cf.Position + defender.duck.cf.Position) / 2 + V3(0, 4.6, 0)
				sword.contact, defender.sword.contact = meet, meet
				scene:animate(0.06, function(a)
					sword.contactWeight, defender.sword.contactWeight = a, a
				end)
			end
		end)
		-- Treffer
		scene:after(wind + 0.07, function()
			if opts.body then
				local point = defender.duck.cf.Position + V3(0, 2.6, 0)
				if opts.heavy then heavyImpact(point, sword.color, power) else hit(point, sword.color, power) end
				defender.duck:squash(0.25)
				defender.duck:flash(WHITE, 0.06)
				if opts.onHit then task.spawn(opts.onHit, point) end
			elseif (duck.cf.Position - defender.duck.cf.Position).Magnitude < 18 then
				local contact = (swordTip(sword) + swordTip(defender.sword)) / 2
				if opts.heavy then heavyImpact(contact, sword.color, power) else hit(contact, sword.color, power) end
				Audio.play("metalClash", 0.85 + ctx.rng:NextNumber(0, 0.25), 0.8)
				defender.duck:wobble(-toward.X * 2.4 * power, -toward.Z * 2.4 * power)
				swordTo(ctx, defender.sword, -60, -25, 25, 0.08, Ease.Back, Dir.Out)
				if opts.onHit then
					task.spawn(opts.onHit, contact)
				else
					-- Parade: der Verteidiger wird ein Stueck zurueckgedrueckt
					local dFrom = defender.duck.cf
					local push = 0.9 * power
					scene:animate(0.14, function(a)
						defender.duck.cf = dFrom + toward * (a * push)
					end, Ease.Quad, Dir.Out)
				end
			end
		end)
		-- Durchziehen: die Klinge schwingt ueber das Ziel hinaus, der Koerper faengt sich
		scene:after(wind + 0.12, function()
			sword.contactWeight, defender.sword.contactWeight = 0, 0
			if duck.strikeToken ~= token then return end
			if kind == "side" then
				swordTo(ctx, sword, -95, -130, -10, 0.22, Ease.Back, Dir.Out)
			elseif kind == "up" then
				swordTo(ctx, sword, 40, 10, 0, 0.22, Ease.Back, Dir.Out)
			else
				swordTo(ctx, sword, -165, 5, 0, 0.22, Ease.Back, Dir.Out)
			end
			duck.over.pitch = -0.14
		end)
		scene:after(wind + 0.42, function()
			if duck.strikeToken ~= token then return end
			duck.over.pitch, duck.over.wing = nil, nil
			if duck.mode == "swat" or duck.mode == "crouch" then
				duck:setMode("stance", 0.14)
			end
			swordTo(ctx, sword, -55, -15, 0, 0.3, Ease.Sine, Dir.Out)
		end)
		return wind + 0.07
	end

	-- Schnelle Kette (M1): kurze Hiebe, jeder schiebt den Gegner ein Stueck zurueck
	local function chain(attacker, defender, count: number): boolean
		for i = 1, count do
			local kind = if i % 2 == 1 then "side" else "down"
			local back = flatDir(attacker.duck.cf.Position, defender.duck.cf.Position)
			strike(attacker, defender, kind, {wind = 0.06, power = 0.8 + i * 0.08, body = true, lunge = 1.2, onHit = function()
				local d = defender.duck
				local from = d.cf
				d:setMode("hit", 0.02)
				scene:animate(0.12, function(a)
					d.cf = from + back * (a * 1.8)
				end, Ease.Quad, Dir.Out)
			end})
			-- nachsetzen: so weit, wie der Gegner zurueckweicht (der Abstand bleibt gleich)
			scene:after(0.14, function()
				local a = attacker.duck
				local from = a.cf
				scene:animate(0.1, function(x)
					a.cf = from + back * (x * 1.0)
				end, Ease.Quad, Dir.Out)
			end)
			if not wait(0.2) then return false end
		end
		return true
	end

	-- Magiegeschoss (leuchtende Kugel mit Schweif)
	local function bolt(from, target, color, duration, callback, bend)
		local orb = anchored(Instance.new("Part"), ctx.fx)
		orb.Name = "SwordMagic"
		orb.Shape = Enum.PartType.Ball
		orb.Material = Enum.Material.Neon
		orb.Color = color
		orb.Size = V3(1.1, 1.1, 1.1)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V3(0, 0.45, 0), V3(0, -0.45, 0)
		a0.Parent, a1.Parent = orb, orb
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(WHITE, color)
		trail.Transparency = seq(0, 1)
		trail.Texture = VFX.texture("streak")
		trail.Lifetime = 0.22
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.Parent = orb
		orb.Position = from
		scene:animate(duration, function(a, t)
			orb.Position = from:Lerp(target, a) + (bend or V3(0, 2, 0)) * sin(t * math.pi)
			if t >= 1 then
				orb.Transparency = 1
				trail.Enabled = false
				if callback then task.spawn(callback, target) end
				scene:after(0.3, function() orb:Destroy() end)
			end
		end, Ease.Linear, Dir.InOut)
		Audio.play("zap", 1.1 + ctx.rng:NextNumber(0, 0.2), 0.5)
	end

	-- Energiestrahl (Zylinder aus Kern und Huelle), wird jedes Bild von a nach b gestreckt
	local function energyBeam(color: Color3, hot: Color3)
		local layers = {}
		for _, spec in ipairs({{d = 2.4, c = color, t = 0.35}, {d = 1.0, c = hot, t = 0}, {d = 3.6, c = color, t = 0.8}}) do
			local p = PartKit.base(V3(1, 1, 1), spec.c, "Neon")
			p.Shape = Enum.PartType.Cylinder
			p.Transparency = spec.t
			p.Parent = ctx.fx
			table.insert(layers, {part = p, d = spec.d})
		end
		local beam = {}
		function beam.set(a: Vector3, b: Vector3, width: number, flicker: number)
			local length = math.max(0.1, (b - a).Magnitude)
			local cf = CFrame.lookAt((a + b) / 2, b) * Angles(0, math.pi / 2, 0)
			for i, layer in ipairs(layers) do
				local w = math.max(0.05, layer.d * width * (if i == 3 then 1 + flicker * 0.25 else 1 + flicker * 0.08))
				layer.part.Size = V3(length, w, w)
				layer.part.CFrame = cf
			end
		end
		function beam.destroy()
			for _, layer in ipairs(layers) do layer.part:Destroy() end
		end
		return beam
	end

	-- ============================== 1: Weite Einstellung ======================================
	H.cf = CFrame.lookAt(G(-18, 0), G(18, 0))
	D.cf = CFrame.lookAt(G(18, 0), G(-18, 0))
	H:setMode("stance", 0)
	D:setMode("stance", 0)
	scene:letterbox(true, 0)
	do
		-- Richtung Planet: das Licht kommt von dort, die Kaempfer stehen im Gegenlicht
		local flat = (PLANET_DIR * V3(1, 0, 1)).Unit
		local side = flat:Cross(V3(0, 1, 0))
		local c = STAGE.Position
		camera(c - flat * 64 + side * 8 + V3(0, 2.5, 0), c + flat * 40 + V3(0, 15, 0), 50)
		camera(c - flat * 48 + side * 5 + V3(0, 3.5, 0), c + flat * 40 + V3(0, 13, 0), 46, 3.0, Ease.Sine)
	end
	scene:fade(false, 1.0)
	Audio.music("battle", 1.5)
	Audio.loop("thunderAmb", true, 1.2, 0.22)
	scene:line("Zwei Flügel. Zwei Klingen. Ein Mond.", 2.3, {position = UDim2.fromScale(0.5, 0.8), size = 27})
	if not wait(2.5) then return false end
	camera(faceShot(H, 5, 0.45).Position, eyeAt(H, 1), 30)
	camera(faceShot(H, 4.2, 0.4).Position, eyeAt(H, 1), 28, 0.4)
	if not wait(0.4) then return false end
	camera(faceShot(D, 5, -0.45).Position, eyeAt(D, -1), 30)
	D:setEyes(1)
	Audio.play("crack", 0.6, 0.35)
	if not wait(0.4) then return false end

	-- ============================== 2: Sprint und Clash in der Luft ===========================
	swordTo(ctx, hero.sword, 25, 0, 0, 0.12)
	swordTo(ctx, shadow.sword, 25, 0, 0, 0.12)
	sprint(H, CFrame.lookAt(G(-11, 0), G(11, 0)), 0.75)
	sprint(D, CFrame.lookAt(G(11, 0), G(-11, 0)), 0.75)
	-- Begleitfahrt: tief und seitlich, die Kamera rennt mit dem Helden mit
	scene:shot(function()
		local p = H.cf.Position
		return CFrame.lookAt(p + V3(-2, 2.4, -11), p + V3(9, 3, 0)), 68
	end)
	scene:speedLines(0.45, WHITE)
	Audio.play("wings", 1.1, 0.5)
	if not wait(0.75) then return false end
	scene:speedLines(0)
	-- Absprung: hohe, langsame Boegen aufeinander zu
	-- Treffpunkte mit Abstand: nur die Klingen beruehren sich, nicht die Koerper
	local meetH, meetD = G(-5.5, 0, 10), G(5.5, 0, 10)
	leap(H, CFrame.lookAt(meetH, meetD), 5, 0.9, {land = false})
	leap(D, CFrame.lookAt(meetD, meetH), 5, 0.9, {land = false})
	swordTo(ctx, hero.sword, 55, 0, 0, 0.5, Ease.Sine, Dir.Out)
	swordTo(ctx, shadow.sword, 55, 0, 0, 0.5, Ease.Sine, Dir.Out)
	do
		-- Weiter Schwenk: beide Flugbahnen vor dem Planeten
		local flat = (PLANET_DIR * V3(1, 0, 1)).Unit
		local side = flat:Cross(V3(0, 1, 0))
		local c = STAGE.Position
		scene:path({c - flat * 26 + side * 14 + V3(0, 2, 0), c - flat * 30 + side * 2 + V3(0, 6, 0), c - flat * 24 - side * 6 + V3(0, 9, 0)},
			{c + V3(0, 6, 0), c + V3(0, 9, 0), c + V3(0, 10.5, 0)}, 0.85, 58, 52)
	end
	if not wait(0.72) then return false end
	-- Freeze-Frame kurz vor dem Aufprall: Kamera auf der planetabgewandten Seite, leicht von unten.
	-- Held links, Schatten rechts, dahinter steht der Planet im Bild.
	do
		local m = (H.cf.Position + D.cf.Position) / 2
		camera(m + V3(-4.5, -1.5, 20), m + V3(2.5, 3.2, 0), 50)
	end
	if not freeze(0.38) then return false end
	if not wait(0.18) then return false end
	do
		-- Die Klingen kreuzen sich ueber den Koepfen (X-Silhouette vor dem Planeten)
		local clash = G(0, 0, 15.5)
		H:setMode("swat", 0.02)
		D:setMode("swat", 0.02)
		swordTo(ctx, hero.sword, -95, 8, 0, 0.05, Ease.Quint, Dir.Out)
		swordTo(ctx, shadow.sword, -95, -8, 0, 0.05, Ease.Quint, Dir.Out)
		hero.sword.contact, shadow.sword.contact = clash, clash
		hero.sword.contactWeight, shadow.sword.contactWeight = 1, 1
		VFX.impactFrames(ctx, screenAt(clash), "gold")
		VFX.hitstop(ctx, 0.2, 0.02)
		VFX.flare(ctx, clash, WHITE, 14)
		VFX.sparks(ctx, clash, GOLD, 46, 1.9)
		VFX.sparks(ctx, clash, VIOLET, 30, 1.6)
		VFX.shock(ctx, clash, V3(1, 0, 0), 1, 16, WHITE, 0.55, 0.5)
		-- Die Druckwelle rollt ueber den ganzen Mondboden
		VFX.shock(ctx, G(0, 0, 0.2), nil, 3, 70, STAR_BLUE, 1.2)
		VFX.shock(ctx, G(0, 0, 0.3), nil, 1, 34, WHITE, 0.6, 1.6)
		VFX.dustWave(ctx, G(0, 0), 55, 1.4)
		VFX.cracks(ctx, G(0, 0), 10, STAR_BLUE, 0.3)
		ctx.signature.eclipse(clash, 1.5, 7, true)
		ctx.signature.levitate(G(0, 0), 12, 2.6, 1.8)
		scene:shake(0.6)
		Audio.play("metalClash", 0.7, 1)
		Audio.play("sonic", 1.0, 0.7)
		Audio.play("bigBoom", 1.15, 0.6)
	end
	if not real(0.22) then return false end
	-- Zeitlupe: die Kamera kreist um die verhakten Klingen, beide haengen in der Luft
	orbit(scene, G(0, 0, 13), 19, 1.5, -math.pi / 2 - 0.7, -math.pi / 2 + 1.0, 1.3, 50)
	if not slowmo(0.14, 1.1) then return false end
	hero.sword.contactWeight, shadow.sword.contactWeight = 0, 0
	-- Auseinander geschleudert: lange Flugbahn, Landung, Rutschen
	knock(H, CFrame.lookAt(G(-13, 0), G(13, 0)), 2.5, 0.75)
	knock(D, CFrame.lookAt(G(13, 0), G(-13, 0)), 2.5, 0.75)
	whip(S(0, 5, -34), S(0, 4, 0), 62)
	if not wait(0.75) then return false end
	skid(H, CFrame.lookAt(G(-17, 0), G(17, 0)), 0.4)
	skid(D, CFrame.lookAt(G(17, 0), G(-17, 0)), 0.4)
	if not wait(0.45) then return false end

	-- ============================== 3: Nahkampf ==============================================
	-- Der Schatten stuermt heran, der Held pariert
	blink(D, CFrame.lookAt(G(-7.8, 0), G(-17, 0)))
	camera(S(-26, 4.5, -14), S(-12.5, 4, 0), 54)
	local t1 = strike(shadow, hero, "side", {wind = 0.12, power = 1.1})
	if not wait(t1 + 0.14) then return false end
	-- Gegenangriff: langes Ausholen, Freeze, Ueberkopf-Hieb; der Schatten wird weggedrueckt.
	-- Profil von der planetabgewandten Seite: Held links, Schatten rechts.
	do
		local m = (H.cf.Position + D.cf.Position) / 2
		camera(m + V3(-1.5, 1.4, 17.5), m + V3(0.8, 3.4, 0), 50)
	end
	local t2 = strike(hero, shadow, "down", {wind = 0.26, power = 1.6, heavy = true, onHit = function()
		skid(D, CFrame.lookAt(G(-3, 0), G(-17, 0)), 0.5)
		VFX.cracks(ctx, ground(D.cf.Position), 5, GOLD, 0.15)
	end})
	if not wait(0.2) then return false end
	if not freeze(0.24) then return false end
	if not wait(t2 - 0.2 + 0.2) then return false end
	whip(S(-14, 3, -18), S(-8, 3, 0), 56)
	if not wait(0.45) then return false end
	-- Der Schatten taucht ab und schlaegt den Helden mit einem Aufwaertshieb in die Luft
	blink(D, CFrame.lookAt(H.cf.Position + flatDir(H.cf.Position, D.cf.Position) * (REACH + 0.2), H.cf.Position))
	-- tiefe Kamera im Profil: der Aufwaertshieb schleudert den Helden aus dem Bild nach oben
	camera(H.cf.Position + V3(3.5, 0.6, 13.5), H.cf.Position + V3(2, 4.5, 0), 60)
	D:squash(0.35)
	local t3 = strike(shadow, hero, "up", {wind = 0.1, power = 1.7, body = true, heavy = true, onHit = function()
		local p = H.cf.Position
		knock(H, CFrame.lookAt(G(p.X - 9, p.Z), G(p.X, p.Z)), 9, 1.2, 1)
	end})
	if not wait(t3 + 0.05) then return false end
	scene:shot(function()
		local p = H.cf.Position
		return CFrame.lookAt(p + V3(3, -2.5, -15), p + V3(0, 2, 0)), 58
	end)
	if not wait(1.2) then return false end
	H:setMode("stance", 0.1)
	-- Der Held faengt sich, stuermt zurueck und schlaegt eine Kette
	sprint(H, CFrame.lookAt(D.cf.Position - flatDir(H.cf.Position, D.cf.Position) * (REACH + 0.6), D.cf.Position), 0.35)
	-- Begleitfahrt im Profil: die Kamera haelt beide im Bild, waehrend die Kette sie ueber den Boden treibt
	scene:shot(function()
		local m = (H.cf.Position + D.cf.Position) / 2
		return CFrame.lookAt(m + V3(-1, 2.4, 18), m + V3(1, 3.2, 0)), 50
	end)
	if not wait(0.35) then return false end
	if not chain(hero, shadow, 4) then return false end
	-- Letzter Hieb: Freeze, dann fliegt der Schatten weit und prallt zweimal auf
	camera(H.cf.Position + V3(-8, 3, -9.5), D.cf.Position + V3(0, 3, 0), 48)
	local t4 = strike(hero, shadow, "side", {wind = 0.24, power = 2.0, body = true, heavy = true, onHit = function()
		local p = D.cf.Position
		local away = flatDir(H.cf.Position, p)
		local first = ground(p + away * 9)
		local second = ground(p + away * 16)
		knock(D, CFrame.lookAt(first, first - away), 4, 0.6, 1)
		scene:after(0.6, function()
			VFX.crater(ctx, first, 3.5, GOLD)
			knock(D, CFrame.lookAt(second, second - away), 2, 0.45)
		end)
		scene:after(1.05, function()
			skid(D, CFrame.lookAt(ground(second + away * 3), second), 0.4)
		end)
	end})
	if not wait(0.14) then return false end
	if not freeze(0.26) then return false end
	if not wait(t4 - 0.14 + 0.05) then return false end
	scene:shot(function()
		local p = D.cf.Position
		return CFrame.lookAt(p + V3(-3, 3.5, -16), p + V3(2, 2, 0)), 56
	end)
	if not wait(1.45) then return false end

	-- ============================== 4: Schattenregen ========================================
	scene:tint({TintColor = rgb(222, 210, 255), Saturation = -0.1, Contrast = 0.36, Brightness = -0.02}, 0.4)
	local dp = ground(D.cf.Position)
	leap(D, CFrame.lookAt(dp + V3(0, 15, 0), ground(H.cf.Position) + V3(0, 15, 0)), 4, 0.6, {land = false})
	local stopAura = VFX.aura(ctx, function() return D.cf.Position + V3(0, 2.5, 0) end, VIOLET, 2.8, 1.2)
	magicCircle(ctx, (dp - STAGE.Position).X, (dp - STAGE.Position).Z, 7, VIOLET, 2.8)
	camera(H.cf.Position + V3(-8, 2, -10), dp + V3(0, 12, 0), 60, 0.5)
	Audio.play("riser", 1.2, 0.6)
	if not wait(0.65) then return false end
	D:setMode("charge", 0.08)
	swordTo(ctx, shadow.sword, -150, 0, 0, 0.2)
	scene:shot(function()
		local p = H.cf.Position
		return CFrame.lookAt(p + V3(-5, 6, -22), p + V3(4, 3, 0)), 60
	end)
	local hp = ground(H.cf.Position)
	local route = {hp + V3(2, 0, -7), hp + V3(5, 0, 4), hp + V3(7, 0, -3)}
	for i, spot in ipairs(route) do
		local origin = H.cf.Position
		bolt(swordTip(shadow.sword), origin + V3(0, 0.5, 0), VIOLET, 0.28, function(p)
			local g = ground(p)
			VFX.crater(ctx, g, 3, VIOLET)
			VFX.dome(ctx, g, 4.2, VIOLET, 0.4)
			VFX.sparks(ctx, g + V3(0, 1, 0), VIOLET, 18, 1.2)
			dust(ctx, g, 8, 0.8)
			scene:shake(0.2)
			Audio.play("boom", 1.1 + i * 0.05, 0.45)
		end, V3(0, 3, 0))
		scene:after(0.1, function()
			leap(H, CFrame.lookAt(spot, dp), 2.2, 0.26)
			ctx.signature.afterimage(H, GOLD)
		end)
		if not wait(0.36) then return false end
	end
	-- Abprall: der Held schlaegt das letzte Geschoss zurueck
	camera(H.cf.Position + V3(-8.5, 3.5, -11), H.cf.Position + V3(2, 4.5, 3), 54)
	local incoming = H.cf.Position + flatDir(H.cf.Position, dp) * 1.5 + V3(0, 4, 0)
	bolt(swordTip(shadow.sword), incoming, VIOLET, 0.3, nil, V3(0, 2, 0))
	if not wait(0.12) then return false end
	strike(hero, shadow, "up", {wind = 0.12, power = 1.4})
	if not wait(0.2) then return false end
	heavyImpact(incoming, GOLD, 1.8)
	local dPos = D.cf.Position + V3(0, 2.5, 0)
	bolt(incoming, dPos, GOLD_HOT, 0.3, function(p)
		hit(p, GOLD, 1.8)
		D:setMode("hit", 0.03)
		D:flash(WHITE, 0.1)
		stopAura()
	end, V3(0, 2, 0))
	whip(H.cf.Position + V3(-10, 6, -16), dPos, 50)
	if not wait(0.4) then return false end
	scene:tint(base, 0.3)

	-- ============================== 5: Luft-Kombo + Meteor ===================================
	do
		local dAir = D.cf.Position
		blink(H, CFrame.lookAt(dAir + V3(-7.6, -3, -3), dAir))
		H:setMode("fly", 0.04)
		camera(dAir + V3(-17, -8, -19.5), dAir + V3(-1.5, 2, 0), 62)
		scene:speedLines(0.55, GOLD_HOT)
		if not wait(0.1) then return false end
		D:setMode("hit", 0.04)
		local dBase = D.cf
		for i = 1, 6 do
			local target = dAir + V3(0, i * 0.85, 0)
			local side = if i % 2 == 0 then 1 else -1
			H.cf = CFrame.lookAt(target + V3(-8.2, -1 + side * 0.6, side * 2.6), target)
			H.over.wing = -1.2
			swordTo(ctx, hero.sword, if side > 0 then -140 else 30, side * 40, side * 20, 0.05, Ease.Quint, Dir.Out)
			slash(ctx, CF(target + V3(0, 1.5, 0)) * Angles(ctx.rng:NextNumber(0, TAU), ctx.rng:NextNumber(0, TAU), ctx.rng:NextNumber(0, TAU)), ctx.rng:NextNumber(4.5, 6.5), 0, rad(160 * side), if i % 3 == 0 then WHITE else GOLD, GOLD_HOT, 1.3, 0.22)
			D.cf = dBase + V3(0, i * 0.85, 0)
			D:wobble(ctx.rng:NextNumber(-2, 2), ctx.rng:NextNumber(-2, 2))
			hit(target + V3(0, 1.5, 0), GOLD, 0.8 + i * 0.12)
			Audio.play("swing", 1.15 + i * 0.05, 0.7)
			if i == 3 then
				-- Profil von der planetabgewandten Seite: Held links, Schatten rechts
				camera(target + V3(-4, 3, 17), target + V3(-4, 3.5, 0), 58)
			end
			if not wait(0.1) then return false end
		end
		scene:speedLines(0)
		H.over.wing = nil
		local dTop = D.cf.Position
		local top = dTop + V3(-1.5, 8.5, -1)
		blink(H, CFrame.lookAt(top, dTop))
		VFX.windRing(ctx, top + V3(0, 2, 0), V3(0, -1, 0), 6, GOLD_HOT, 0.3)
		camera(dTop + V3(-16, 8, -14), dTop + V3(0, 3, 0), 50)
		H:setMode("swat", 0.03)
		H.over.wing = -1.3
		H.over.pitch = 0.3
		swordTo(ctx, hero.sword, 55, 0, 0, 0.12, Ease.Quad, Dir.Out)
		Audio.play("riser", 1.6, 0.4)
		if not wait(0.12) then return false end
		if not freeze(0.3) then return false end
		H.over.pitch = -0.3
		swordTo(ctx, hero.sword, -165, 0, 0, 0.09, Ease.Quint, Dir.Out)
		slash(ctx, CFrame.fromMatrix(dTop + V3(0, 3, 0), V3(1, 0, 0), V3(0, 1, 0)), 8, rad(120), rad(-70), GOLD, GOLD_HOT, 2.4, 0.34)
		heavyImpact(dTop + V3(0, 2.5, 0), GOLD, 2)
		VFX.hitstop(ctx, 0.14)
		Audio.play("impact", 0.8, 1)
		H.over.wing, H.over.pitch = nil, nil
		if not wait(0.05) then return false end
		VFX.speedCone(ctx, dTop, V3(0, -1, 0), 14, GOLD_HOT, 0.35)
	end
	local impact = G(10, 6)
	do
		local dFrom = D.cf
		scene:animate(0.3, function(a)
			D.cf = dFrom:Lerp(CFrame.lookAt(impact, G(0, 0)), a)
		end, Ease.Quint, Dir.In)
		camera(S(-6, 9, -36), S(9, 4, 4), 60, 0.3)
		if not wait(0.3) then return false end
		D:squash(0.25)
		hit(impact + V3(0, 2, 0), GOLD, 2.2)
		VFX.crater(ctx, impact, 8, GOLD)
		VFX.shock(ctx, impact + V3(0, 0.2, 0), nil, 2, 34, GOLD_HOT, 0.75)
		VFX.shock(ctx, impact + V3(0, 0.4, 0), nil, 1, 16, WHITE, 0.4, 2)
		VFX.dome(ctx, impact, 11, GOLD, 0.6)
		VFX.dustWave(ctx, impact, 30, 1.2)
		VFX.impactFrames(ctx, screenAt(impact + V3(0, 2, 0)), "gold")
		ring(ctx, impact + V3(0, 0.15, 0), GOLD_HOT, 2, 32, 0.8, 0.65)
		Audio.play("bigBoom", 1.05, 0.7)
		Audio.play("rockBreak", 0.8, 0.6)
		dust(ctx, impact, 24, 1.4)
		debris(ctx, impact, 12, 24)
		ctx.signature.levitate(impact, 16, 2, 1.6)
		leap(H, CFrame.lookAt(G(-8, -2), impact), 4, 0.7)
	end
	if not wait(0.8) then return false end

	-- ============================== 6: Strahlen-Duell ===================================
	scene:tint({TintColor = rgb(214, 200, 255), Saturation = -0.35, Contrast = 0.4, Brightness = -0.05}, 0.5)
	D:setMode("charge", 0.1)
	D.cf = CFrame.lookAt(impact, G(-8, -2))
	camera(impact + V3(-10, 1.2, -15), impact + V3(0, 3.5, 0), 46)
	camera(impact + V3(-8.5, 1.0, -12.5), impact + V3(0, 4, 0), 42, 1.0)
	VFX.spiral(ctx, impact, 10, 3.5, VIOLET, 1.2)
	local stopShadowAura = VFX.aura(ctx, function() return D.cf.Position + V3(0, 2.5, 0) end, VIOLET, 6, 1.4)
	ctx.signature.levitate(impact, 9, 1.8, 1.2)
	Audio.loop("rumble", true, 0.4, 0.55)
	Audio.play("growl", 0.8, 0.5)
	if not wait(0.9) then return false end
	H:setMode("charge", 0.1)
	H.cf = CFrame.lookAt(G(-8, -2), impact)
	swordTo(ctx, hero.sword, -90, 0, 0, 0.2)
	swordTo(ctx, shadow.sword, -90, 0, 0, 0.2)
	VFX.spiral(ctx, G(-8, -2), 10, 3.5, GOLD, 4.6)
	VFX.spiral(ctx, impact, 10, 3.5, VIOLET, 4.6)
	local stopHeroAura = VFX.aura(ctx, function() return H.cf.Position + V3(0, 2.5, 0) end, GOLD, 5, 1.4)
	Audio.loop("plasma", true, 0.4, 0.45)
	if not wait(0.25) then return false end
	local heroBeam = energyBeam(GOLD, GOLD_HOT)
	local shadowBeam = energyBeam(VIOLET, VIOLET_HOT)
	local orb = anchored(Instance.new("Part"), ctx.fx)
	orb.Shape = Enum.PartType.Ball
	orb.Material = Enum.Material.Neon
	orb.Color = WHITE
	local aura = anchored(Instance.new("Part"), ctx.fx)
	aura.Shape = Enum.PartType.Ball
	aura.Material = Enum.Material.ForceField
	aura.Color = GOLD_HOT
	local clashU = 0.5
	local beamWidth = 0
	local struggle = true
	local pulseAt, sparkAt = 0, 0
	local age = 0
	scene:every(function(dt)
		if not struggle then return false end
		age += dt
		local a, b = swordTip(hero.sword), swordTip(shadow.sword)
		local clash = a:Lerp(b, clashU)
		local flicker = sin(age * 40) * 0.5 + sin(age * 23) * 0.5
		heroBeam.set(a, clash, beamWidth, flicker)
		shadowBeam.set(b, clash, beamWidth, -flicker)
		local r = math.max(0.1, beamWidth * (3.2 + flicker * 0.6))
		orb.Size = V3(r, r, r)
		orb.CFrame = CF(clash)
		aura.Size = V3(r * 2.2, r * 2.2, r * 2.2)
		aura.CFrame = CF(clash) * Angles(age, age * 1.3, 0)
		if age - sparkAt > 0.07 then
			sparkAt = age
			VFX.sparks(ctx, clash, if ctx.rng:NextNumber() < 0.5 then GOLD else VIOLET, 8, 1.2)
		end
		if age - pulseAt > 0.32 then
			pulseAt = age
			VFX.shock(ctx, clash, (b - a), 1, 7 + beamWidth * 3, WHITE, 0.35, 0.4)
			VFX.shock(ctx, ground(clash) + V3(0, 0.2, 0), nil, 1, 12 + beamWidth * 6, STAR_BLUE, 0.5, 0.6)
			scene:shake(0.12)
		end
		return true
	end)
	scene:animate(0.35, function(a) beamWidth = a end, Ease.Back, Dir.Out)
	Audio.play("sonic", 0.8, 0.8)
	Audio.play("thunder", 0.9, 0.5)
	-- Steine steigen eng um den Treffpunkt der Strahlen auf (die Kamerabahn liegt weit ausserhalb)
	ctx.signature.levitate(G(1, 2), 5, 4.2, 2.4)
	orbit(scene, G(1, 2, 4.5), 30, 5, -math.pi / 2 - 0.9, -math.pi / 2 + 0.5, 3.6, 54)
	-- Erst gewinnt der Schatten Boden ...
	scene:animate(1.2, function(a) clashU = 0.5 - 0.22 * a end, Ease.Sine, Dir.InOut)
	if not wait(1.25) then return false end
	-- ... dann legt der Held nach (Blick ueber seine Schulter den Strahl entlang)
	local title = scene:title("ECLIPSE BREAK", {size = 44, position = UDim2.fromScale(0.5, 0.2), color = WHITE, glow = GOLD, spacing = 9, stagger = 0.03, fadeIn = 0.3})
	do
		local hp2 = H.cf.Position
		local toward = (impact - hp2) * V3(1, 0, 1)
		local side = toward.Unit:Cross(V3(0, 1, 0))
		camera(hp2 - toward.Unit * 15 + side * 7 + V3(0, 9.5, 0), hp2:Lerp(impact, 0.55) + V3(0, 3, 0), 46)
		camera(hp2 - toward.Unit * 13 + side * 6 + V3(0, 9, 0), hp2:Lerp(impact, 0.6) + V3(0, 3, 0), 42, 0.55)
	end
	H:flash(GOLD_HOT, 0.15)
	Audio.play("riser", 0.9, 0.8)
	if not wait(0.55) then return false end
	scene:fadeOut(title, 0.25)
	orbit(scene, G(1, 2, 4.5), 26, 4, -math.pi / 2 + 0.2, -math.pi / 2 - 0.3, 1.4, 50)
	scene:speedLines(0.7, GOLD_HOT)
	scene:animate(1.0, function(a)
		clashU = 0.28 + 0.72 * a
		beamWidth = 1 + a * 0.45
	end, Ease.Quad, Dir.In)
	if not wait(1.0) then return false end
	struggle = false
	scene:speedLines(0)
	heroBeam.destroy()
	shadowBeam.destroy()
	orb:Destroy()
	aura:Destroy()
	stopShadowAura()
	stopHeroAura()
	Audio.loop("rumble", false, 0.2)
	Audio.loop("plasma", false, 0.25)
	heavyImpact(D.cf.Position + V3(0, 3, 0), GOLD, 2.4)
	VFX.dome(ctx, D.cf.Position, 14, GOLD_HOT, 0.6)
	D:setMode("hit", 0.03)
	D:flash(WHITE, 0.15)
	shadow.sword.model.Parent = nil
	Audio.play("bigBoom", 0.9, 0.8)
	if not wait(0.3) then return false end

	-- ============================== 7: Sternensaeule =====================================
	scene:tint(base, 0.3)
	local px, pz = 10, 6
	blink(H, CFrame.lookAt(G(px - 5, pz - 5, 16), G(px, pz, 16)))
	H:setMode("swat", 0.03)
	H.over.wing = -1.2
	swordTo(ctx, hero.sword, -120, 0, 0, 0.14, Ease.Quint, Dir.In)
	camera(S(-7, 11, -47), G(px, pz, 14), 62)
	scene:path({S(-7, 11, -47), S(-18, 18, -62), S(-36, 34, -86)}, {G(px, pz, 18), G(px, pz, 24), G(px, pz, 30)}, 1.7, 62, 66)
	ctx.signature.pillar(G(px, pz), 1.8)
	starPillar(ctx, px, pz, function()
		ring(ctx, G(px, pz, 0.15), GOLD, 2, 48, 1.2, 0.9)
		VFX.crater(ctx, G(px, pz), 13, GOLD_HOT)
		VFX.dome(ctx, G(px, pz), 30, GOLD_HOT, 1.0)
		VFX.shock(ctx, G(px, pz, 0.3), nil, 4, 75, GOLD, 1.1)
		VFX.shock(ctx, G(px, pz, 0.5), nil, 2, 40, WHITE, 0.6, 2.5)
		VFX.shock(ctx, G(px, pz, 6), V3(0, 1, 0), 1, 22, GOLD_HOT, 0.45, 0.4)
		VFX.dustWave(ctx, G(px, pz), 60, 1.6)
		VFX.impactFrames(ctx, nil, "gold")
		VFX.hitstop(ctx, 0.18)
		VFX.smoke(ctx, G(px, pz, 1), 30, 2.4)
		ctx.signature.eclipse(G(px, pz, 2), 1.25, 18, false)
		hit(G(px, pz, 4), GOLD, 2.4)
		dust(ctx, G(px, pz), 28, 1.7)
		debris(ctx, G(px, pz), 18, 35)
		Audio.play("blast", 0.95, 0.9)
		Audio.play("thunder", 0.75, 0.45)
		Audio.play("rockBreak", 0.72, 0.7)
		-- kurz: die Steine sollen vor der Landung (Akt 8) wieder liegen
		ctx.signature.levitate(G(px, pz), 28, 1.6, 2.6)
		D:flash(WHITE, 0.12)
	end)
	H.over.wing = nil
	if not wait(0.9) then return false end
	-- Der Schatten fliegt ins All: von der Kamera weg in den Himmel, am Ende ein Funkeln
	D:setMode("flail", 0.05)
	local far = S(70, 120, 230)
	do
		local from = D.cf
		scene:animate(1.1, function(a, t)
			D.cf = from:Lerp(CFrame.lookAt(far, far + V3(0, 20, 60)), a)
			D.tumble = Angles(t * TAU * 2.5, 0, t * TAU)
		end, Ease.Quad, Dir.In)
	end
	Audio.play("quack", 1.2, 0.6)
	if not wait(1.1) then return false end
	D:setVisible(false)
	VFX.flare(ctx, far + V3(0, 2, 0), WHITE, 16)
	VFX.impactStar(ctx, far + V3(0, 2, 0), STAR_BLUE, 12)
	Audio.play("chime", 1.3, 0.55)
	if not wait(0.35) then return false end

	-- ============================== 8: Landung in Zeitlupe ================================
	-- Der Held sinkt langsam herab; wo er aufsetzt, zerspringt der Mondboden. Die Kamera steht auf der
	-- planetabgewandten Seite: der Held landet im Gegenlicht, hinter ihm leuchtet der Planet.
	-- Landeplatz abseits der Kampfkrater (deren Gesteinsplatten wuerden die tiefe Kamera verdecken).
	local landing = G(-6, -24)
	local planet = STAGE.Position + PLANET_DIR * PLANET_DISTANCE
	local toPlanet = (PLANET_DIR * V3(1, 0, 1)).Unit
	local across = toPlanet:Cross(V3(0, 1, 0))
	local facing = landing - toPlanet -- Blick zur Kamera
	H:setMode("fly", 0.1)
	H.cf = CFrame.lookAt(landing + V3(0, 13, 0), facing + V3(0, 13, 0))
	-- tief am Boden, Blick nach oben: der Held sinkt vor dem Planeten herab
	camera(landing - toPlanet * 12 - across * 3 + V3(0, 0.8, 0), landing + V3(0, 6.5, 0), 62)
	scene:slowmo(0.42, 30)
	Audio.slowmo(true, 0.75)
	do
		local from = H.cf
		scene:animate(0.75, function(a)
			H.cf = from:Lerp(CFrame.lookAt(landing, facing), a)
		end, Ease.Quad, Dir.In)
	end
	camera(landing - toPlanet * 11 - across * 2.6 + V3(0, 1.2, 0), landing + V3(0, 3.6, 0), 56, 0.75)
	if not wait(0.75) then return false end
	H:setMode("crouch", 0.04)
	H:squash(0.4)
	VFX.cracks(ctx, landing, 9, GOLD_HOT, 0.7)
	VFX.shock(ctx, landing + V3(0, 0.2, 0), nil, 1, 18, GOLD_HOT, 1.0, 0.6)
	VFX.dustWave(ctx, landing, 14, 1.4)
	VFX.flare(ctx, landing + V3(0, 0.5, 0), GOLD_HOT, 6)
	scene:shake(0.25)
	Audio.play("thud", 0.6, 0.8)
	Audio.play("boom", 0.7, 0.5)
	-- Schnitt auf eine erhoehte Schraegsicht: die Risse breiten sich rund um seine Fuesse aus,
	-- die Kamera faehrt in Zeitlupe langsam heran
	camera(landing - toPlanet * 13 - across * 8 + V3(0, 8, 0), landing + V3(0, 0.5, 0), 50)
	camera(landing - toPlanet * 11.5 - across * 7 + V3(0, 7, 0), landing + V3(0, 0.8, 0), 48, 0.55)
	if not real(1.3) then return false end
	scene:slowmo(1, 10)
	Audio.slowmo(false)
	-- Schlussbild: der Held dreht sich zum Planeten, die Kamera steigt hinter ihm auf
	H:setMode("proud", 0.3)
	swordTo(ctx, hero.sword, -40, 20, 0, 0.4)
	do
		local from = H.cf
		scene:animate(0.9, function(a)
			H.cf = from:Lerp(CFrame.lookAt(landing, landing + toPlanet), a)
		end, Ease.Sine, Dir.InOut)
	end
	camera(landing - toPlanet * 15 + across * 4 + V3(0, 3.5, 0), landing + toPlanet * 80 + V3(0, 22, 0), 60, 1.6, Ease.Sine)
	-- Schaerfe auf den Helden (der Planet ist so gross, dass er auch leicht unscharf wirkt)
	scene:focus(16, 40, 0.1)
	for i = 1, (if ctx.fxScale < 1 then 12 else 24) do
		scene:after(i * 0.045, function()
			shootingStar(ctx, S(ctx.rng:NextNumber(-120, 120), ctx.rng:NextNumber(120, 260), 40), planet + V3(ctx.rng:NextNumber(-180, 180), ctx.rng:NextNumber(-150, 150), 0), 850, if i % 2 == 0 then STAR_BLUE else GOLD, 1.8)
		end)
	end
	if not wait(1.6) then return false end
	scene:fade(true, 0.55, WHITE)
	Audio.fadeAll(0.6)
	return wait(0.6)
end

return function(ctx: any, env: any): boolean
	G, S, STAGE, PLANET_DIR, PLANET_DISTANCE = env.G, env.S, env.STAGE, env.PLANET_DIR, env.PLANET_DISTANCE
	GOLD, GOLD_HOT, STAR_BLUE, VIOLET, VIOLET_HOT = env.GOLD, env.GOLD_HOT, env.STAR_BLUE, env.VIOLET, env.VIOLET_HOT
	anchored, burst, debris, dust, eyeAt, faceShot = env.anchored, env.burst, env.debris, env.dust, env.eyeAt, env.faceShot
	magicCircle, orbit, ring, screenOf, seq = env.magicCircle, env.orbit, env.ring, env.screenOf, env.seq
	shootingStar, slash, starPillar, swordTip, swordTo = env.shootingStar, env.slash, env.starPillar, env.swordTip, env.swordTo
	return directV3(ctx)
end
