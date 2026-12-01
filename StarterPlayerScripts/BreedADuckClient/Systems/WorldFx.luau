-- Lebendige Welt: drehende Zahnraeder, schwebendes Sternen-Leuchtfeuer und Event-Effekte
-- (Sternschnuppen-Regen ueber Hub und Hof, leuchtender Stern, Himmels-Toenung).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Theme = require(Root.Shared.Theme)
local PartKit = require(Root.Build.PartKit)

local WorldFx = {}

local spinners: {any} = {}
local event: any = nil
local starRain: {ParticleEmitter} = {}
local LocalPlayer = Players.LocalPlayer

-- Zusatzteile des Hub-Sterns (Modelle mit Attribut "BeaconFx"):
--   Teile mit "Gyro" kreisen unabhaengig vom Stern (Ringe als Gyroskop, Trabanten auf Bahnen),
--   Lichter/Billboards mit "Pulse" pulsieren, Partikel mit "BaseRate" legen im Event zu.
local function scanExtras(s: any)
	local previous = {}
	for _, g in ipairs(s.gyros or {}) do
		previous[g.part] = g
	end
	local gyros, pulses, emitters = {}, {}, {}
	for _, d in ipairs(s.model:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("Gyro") then
			local tilt = d:GetAttribute("GyroTilt") or Vector3.zero
			local before = previous[d]
			table.insert(gyros, {
				part = d,
				tilt = CFrame.Angles(math.rad(tilt.X), math.rad(tilt.Y), math.rad(tilt.Z)),
				spin = math.rad(d:GetAttribute("GyroSpin") or 0),
				precess = math.rad(d:GetAttribute("GyroPrecess") or 0),
				radius = d:GetAttribute("OrbitRadius") or 0,
				selfSpin = math.rad(d:GetAttribute("SelfSpin") or 0),
				angle = before and before.angle or math.rad(d:GetAttribute("GyroPhase") or 0),
				prec = before and before.prec or 0,
				self = before and before.self or 0,
			})
		elseif d:GetAttribute("Pulse") and (d:IsA("Light") or d:IsA("BillboardGui")) then
			local image = d:IsA("BillboardGui") and d:FindFirstChildWhichIsA("ImageLabel") or nil
			table.insert(pulses, {
				inst = d,
				amp = d:GetAttribute("Pulse"),
				base = d:GetAttribute("BaseValue") or 1,
				image = image,
				color = image and (image:GetAttribute("BaseColor") or image.ImageColor3),
				phase = #pulses * 1.7,
			})
		elseif d:IsA("ParticleEmitter") and d:GetAttribute("BaseRate") then
			table.insert(emitters, d)
		end
	end
	s.gyros, s.pulses, s.emitters = gyros, pulses, emitters
	s.dirty = false
	s.shownEvent = false
end

local function animateExtras(s: any, t: number, dt: number, bob: number)
	if s.dirty then
		scanExtras(s)
	end
	local boost = event and 2.2 or 1
	local base = s.pivot * CFrame.new(0, bob, 0)
	for _, g in ipairs(s.gyros) do
		g.angle += g.spin * dt * boost
		g.prec += g.precess * dt * boost
		local frame = base * CFrame.Angles(0, g.prec, 0) * g.tilt * CFrame.Angles(0, g.angle, 0)
		if g.radius > 0 then
			-- Trabant: auf der geneigten Bahn, selbst aufrecht und um sich drehend
			g.self += g.selfSpin * dt
			g.part.CFrame = CFrame.new((frame * CFrame.new(g.radius, 0, 0)).Position) * CFrame.Angles(0, g.self, 0)
		else
			g.part.CFrame = frame
		end
	end
	-- Leuchten atmet langsam; im Event heller, schneller und etwas groesser
	local glow = event and 1.5 or 1
	local rate = event and 3.2 or 1.9
	local grow = event and 1.22 or 1
	for _, p in ipairs(s.pulses) do
		local k = 1 + p.amp * math.sin(t * rate + p.phase)
		if p.inst:IsA("Light") then
			p.inst.Brightness = p.base * k * glow
		else
			local size = p.base * k * grow
			p.inst.Size = UDim2.fromScale(size, size)
		end
	end
	if s.shownEvent ~= event then
		s.shownEvent = event
		for _, e in ipairs(s.emitters) do
			e.Rate = (e:GetAttribute("BaseRate") or e.Rate) * (if event then 2.5 else 1)
		end
		-- Flare und Aura nehmen die Akzentfarbe des Events an
		for _, p in ipairs(s.pulses) do
			if p.image and p.color then
				p.image.ImageColor3 = if event then p.color:Lerp(event.color, 0.45) else p.color
			end
		end
	end
end

local function addSpinner(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local s = {
		model = model, pivot = model:GetPivot(), axis = model:GetAttribute("SpinAxis") or "Y",
		speed = math.rad(model:GetAttribute("SpinSpeed") or 30), bob = model:GetAttribute("Bob") or 0, angle = 0,
	}
	if model:GetAttribute("BeaconFx") then
		s.dirty = true
		model.DescendantAdded:Connect(function()
			s.dirty = true
		end)
		model.DescendantRemoving:Connect(function()
			s.dirty = true
		end)
	end
	table.insert(spinners, s)
end

-- Sternschnuppen-Emitter ueber einer Flaeche
local function makeRain(center: Vector3, size: number, color: Color3): ParticleEmitter
	local area = PartKit.base(Vector3.new(size, 1, size), Color3.new(1, 1, 1))
	area.Transparency = 1
	area.CFrame = CFrame.new(center + Vector3.new(0, 70, 0))
	area.Parent = workspace:FindFirstChild("BreedADuckFx") or workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = Theme.Star.Texture
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Rate = 0
	e.Speed = NumberRange.new(55, 80)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(18, 18)
	e.Lifetime = NumberRange.new(1, 1.4)
	e.Rotation = NumberRange.new(0, 360)
	e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0.6)})
	e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1)})
	e.Parent = area
	return e
end

-- Startet die Event-Optik. kind: Name, color: Akzentfarbe, noRain: ohne Sternschnuppen
-- (das Candy-Event bringt mit CandyWorld seine eigene Optik mit)
function WorldFx.setEvent(kind: string?, color: Color3?, noRain: boolean?)
	for _, e in ipairs(starRain) do
		if e.Parent then
			e.Parent:Destroy()
		end
	end
	starRain = {}
	event = kind and {kind = kind, color = color or Theme.World.Gold, started = os.clock()} or nil
	-- Licht und Hub-Optik je Event uebernimmt Systems.EventWorld (mit LightMood). Hier bleibt nur
	-- der Sternenregen ueber dem eigenen Hof, damit man das Event auch dort spuert.
	if kind and not noRain then
		local index = LocalPlayer:GetAttribute("PlotIndex")
		local plot = index and workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("Plot" .. index)
		local cf = plot and plot:GetAttribute("PlotCFrame")
		if cf then
			table.insert(starRain, makeRain(cf.Position, 110, event.color))
		end
		for _, e in ipairs(starRain) do
			e.Rate = 26
		end
	end
end

function WorldFx.isEvent(): boolean
	return event ~= nil
end

local function update(dt: number)
	local t = os.clock()
	for _, s in ipairs(spinners) do
		if s.model.Parent then
			local boost = (event and s.model.Name == "StarBeacon") and 3.5 or 1
			s.angle += s.speed * dt * boost
			local rotation = s.axis == "Z" and CFrame.Angles(0, 0, s.angle) or CFrame.Angles(0, s.angle, 0)
			local bob = s.bob > 0 and math.sin(t * 1.4) * s.bob or 0
			s.model:PivotTo(s.pivot * CFrame.new(0, bob, 0) * rotation)
			if s.dirty ~= nil then
				animateExtras(s, t, dt, bob)
			end
		end
	end
end

function WorldFx.init()
	for _, model in ipairs(CollectionService:GetTagged("BreedHubSpin")) do
		addSpinner(model)
	end
	CollectionService:GetInstanceAddedSignal("BreedHubSpin"):Connect(addSpinner)
	RunService.RenderStepped:Connect(update)
end

return WorldFx
