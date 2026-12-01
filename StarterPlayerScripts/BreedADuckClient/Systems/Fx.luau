-- Welt-Effekte: Partikel-Explosionen, fliegende Muenzen, Text ueber Objekten, Ringe.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PartKit = require(Root.Build.PartKit)

local Fx = {}
Fx.particles = true

local folder = Instance.new("Folder")
folder.Name = "BreedADuckFx"
folder.Parent = workspace

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local holder = PartKit.base(Vector3.one, Color3.new(1, 1, 1))
holder.Name = "Emitter"
holder.Transparency = 1
holder.Parent = folder

local function emitter(texture: string, spec: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Rate = 0
	e.Enabled = false
	e.LightEmission = spec.light or 0.6
	e.Speed = spec.speed
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = spec.life
	e.Size = spec.size
	e.Acceleration = spec.accel or Vector3.zero
	e.Transparency = spec.alpha or NumberSequence.new(0)
	e.Parent = holder
	return e
end

local emitters = {
	sparkle = emitter(SPARKLE, {
		speed = NumberRange.new(6, 16),
		life = NumberRange.new(0.4, 0.8),
		size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0)}),
		accel = Vector3.new(0, -14, 0),
	}),
	star = emitter(SPARKLE, {
		speed = NumberRange.new(14, 30),
		life = NumberRange.new(0.6, 1.3),
		size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0)}),
		accel = Vector3.new(0, -12, 0),
		light = 1,
	}),
	smoke = emitter(SMOKE, {
		speed = NumberRange.new(2, 6),
		life = NumberRange.new(0.5, 1),
		size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 5)}),
		alpha = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1)}),
		light = 0.2,
	}),
}

function Fx.burst(position: Vector3, color: Color3, count: number, kind: string?)
	local e = emitters[kind or "sparkle"]
	holder.CFrame = CFrame.new(position)
	e.Color = ColorSequence.new(color)
	e:Emit(Fx.particles and count or math.ceil(count / 3))
end

-- Kurzlebige Teile mit Schwerkraft (Muenzen, Eierschalen, Konfetti)
local debris: {any} = {}

function Fx.toss(part: BasePart, velocity: Vector3, life: number, gravity: number?, spin: Vector3?)
	part.Parent = folder
	table.insert(debris, {
		part = part, velocity = velocity, life = life, age = 0,
		gravity = gravity or 60,
		spin = spin or Vector3.new(math.random() * 12 - 6, math.random() * 12 - 6, math.random() * 12 - 6),
	})
end

RunService.RenderStepped:Connect(function(deltaTime: number)
	for index = #debris, 1, -1 do
		local item = debris[index]
		item.age += deltaTime
		if item.age >= item.life then
			item.part:Destroy()
			table.remove(debris, index)
		else
			item.velocity += Vector3.new(0, -item.gravity * deltaTime, 0)
			local spin = item.spin * deltaTime
			item.part.CFrame = (item.part.CFrame + item.velocity * deltaTime) * CFrame.Angles(spin.X, spin.Y, spin.Z)
			local fade = (item.age / item.life)
			if fade > 0.7 then
				item.part.Transparency = (fade - 0.7) / 0.3
			end
		end
	end
end)

function Fx.coinBurst(position: Vector3, count: number)
	local total = Fx.particles and count or math.ceil(count / 2)
	for _ = 1, total do
		local coin = PartKit.base(Vector3.new(0.18, 0.95, 0.95), Color3.fromRGB(255, 205, 60), "Metal")
		coin.Shape = Enum.PartType.Cylinder
		coin.Reflectance = 0.2
		coin.CFrame = CFrame.new(position)
		local angle = math.random() * math.pi * 2
		local speed = 6 + math.random() * 8
		Fx.toss(coin, Vector3.new(math.cos(angle) * speed, 18 + math.random() * 10, math.sin(angle) * speed), 0.85, 70)
	end
end

function Fx.confetti(position: Vector3, colors: {Color3}, count: number)
	local total = Fx.particles and count or math.ceil(count / 3)
	for _ = 1, total do
		local bit = PartKit.base(Vector3.new(0.4, 0.06, 0.6), colors[math.random(1, #colors)])
		bit.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		local angle = math.random() * math.pi * 2
		local speed = 8 + math.random() * 16
		Fx.toss(bit, Vector3.new(math.cos(angle) * speed, 20 + math.random() * 22, math.sin(angle) * speed), 1.9, 34)
	end
end

-- Ring, der sich auf dem Boden oder Wasser ausbreitet
function Fx.ripple(position: Vector3, color: Color3, size: number, duration: number)
	local ring = PartKit.ellipsoid(Vector3.new(1, 0.08, 1), color)
	ring.Transparency = 0.45
	ring.CFrame = CFrame.new(position)
	ring.Parent = folder
	local tween = TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(size, 0.04, size),
		Transparency = 1,
	})
	tween.Completed:Once(function()
		ring:Destroy()
	end)
	tween:Play()
end

-- Text oder Symbol, das ueber einer Stelle aufsteigt
local activeTexts = 0

function Fx.floatText(position: Vector3, text: string, color: Color3, size: number?)
	if activeTexts >= 14 then
		return
	end
	activeTexts += 1
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = workspace.Terrain

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(180, 50)
	gui.StudsOffset = Vector3.new(0, 0, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.Adornee = attachment
	gui.Parent = attachment

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
	label.Text = text
	label.TextColor3 = color
	label.TextSize = (size or 26) * 0.4
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(34, 36, 56)
	stroke.Thickness = 2
	stroke.Parent = label

	local pop = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(label, pop, {TextSize = size or 26}):Play()
	local rise = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, {StudsOffset = Vector3.new(0, 3.5, 0)}):Play()
	local fade = TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.7)
	local fading = TweenService:Create(label, fade, {TextTransparency = 1})
	TweenService:Create(stroke, fade, {Transparency = 1}):Play()
	fading.Completed:Once(function()
		attachment:Destroy()
		activeTexts -= 1
	end)
	fading:Play()
end

-- Sternen-Signatur ---------------------------------------------------------------------------
-- Explosion aus Sternen, Lichtblitz, Schockwellen und (ab Epic) Sternenfontaene.
local Theme = require(Root.Shared.Theme)
local KP = NumberSequenceKeypoint.new

local starEmitter = emitter(Theme.Star.Texture, {
	speed = NumberRange.new(16, 44),
	life = NumberRange.new(0.8, 1.7),
	size = NumberSequence.new({KP(0, 2.4), KP(0.35, 1.8), KP(1, 0)}),
	accel = Vector3.new(0, -8, 0),
	light = 1,
})
starEmitter.Rotation = NumberRange.new(0, 360)
starEmitter.RotSpeed = NumberRange.new(-280, 280)
starEmitter.Drag = 2.2
local ringEmitter = emitter(Theme.Star.Shockwave, {
	speed = NumberRange.new(0, 0),
	life = NumberRange.new(0.55, 0.7),
	size = NumberSequence.new({KP(0, 2), KP(1, 28)}),
	alpha = NumberSequence.new({KP(0, 0.05), KP(1, 1)}),
	light = 1,
})
local glowEmitter = emitter(Theme.Star.Glow, {
	speed = NumberRange.new(0, 0),
	life = NumberRange.new(0.35, 0.45),
	size = NumberSequence.new({KP(0, 4), KP(0.25, 16), KP(1, 0)}),
	alpha = NumberSequence.new({KP(0, 0.2), KP(1, 1)}),
	light = 1,
})

local function fountain(position: Vector3, color: Color3, duration: number, rate: number)
	local anchor = PartKit.base(Vector3.one, Color3.new(1, 1, 1))
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = folder
	local e = Instance.new("ParticleEmitter")
	e.Texture = Theme.Star.Texture
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Speed = NumberRange.new(18, 30)
	e.SpreadAngle = Vector2.new(24, 24)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -26, 0)
	e.Lifetime = NumberRange.new(1.2, 1.8)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Size = NumberSequence.new({KP(0, 1.4), KP(1, 0.2)})
	e.Rate = Fx.particles and rate or rate / 3
	e.Parent = anchor
	task.delay(duration, function()
		e.Enabled = false
		task.wait(2)
		anchor:Destroy()
	end)
end

function Fx.starBurst(position: Vector3, color: Color3, rarity: string?)
	local spec = Theme.RarityFx[rarity or "Common"] or Theme.RarityFx.Common
	local scale = Fx.particles and 1 or 0.35
	holder.CFrame = CFrame.new(position)
	starEmitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	starEmitter:Emit(math.ceil(spec.stars * scale))
	emitters.sparkle.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emitters.sparkle:Emit(math.ceil(spec.stars * 0.5 * scale))
	glowEmitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5))
	glowEmitter:Emit(1)
	for i = 1, spec.rings do
		task.delay((i - 1) * 0.14, function()
			holder.CFrame = CFrame.new(position)
			ringEmitter.Color = ColorSequence.new(i % 2 == 1 and Color3.new(1, 1, 1) or color)
			ringEmitter:Emit(1)
		end)
	end
	if spec.rays then
		fountain(position, color, 0.6 + spec.rings * 0.35, 40 + spec.stars * 0.4)
	end
	-- Leuchtende Stern-Wuerfel, die herausgeschleudert werden
	local pieces = math.floor(spec.stars / 9 * scale)
	for _ = 1, pieces do
		local piece = PartKit.base(Vector3.new(0.55, 0.55, 0.55), math.random() < 0.5 and color or Theme.Star.Colors[math.random(1, #Theme.Star.Colors)], "Neon")
		piece.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(45), math.rad(45), 0)
		local angle = math.random() * math.pi * 2
		local speed = 10 + math.random() * 22
		Fx.toss(piece, Vector3.new(math.cos(angle) * speed, 16 + math.random() * 24, math.sin(angle) * speed), 1.4 + math.random() * 0.6, 34)
	end
end

-- Schockwelle ohne Sterne (z. B. Event-Beginn)
function Fx.shockwave(position: Vector3, color: Color3)
	holder.CFrame = CFrame.new(position)
	ringEmitter.Color = ColorSequence.new(color)
	ringEmitter:Emit(1)
	glowEmitter.Color = ColorSequence.new(color)
	glowEmitter:Emit(1)
end

Fx.fountain = fountain

return Fx
