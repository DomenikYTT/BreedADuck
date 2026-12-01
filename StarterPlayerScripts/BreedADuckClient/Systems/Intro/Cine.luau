-- Kino-Baukasten fuer das Intro "The Fall of the Ducks".
-- Eine Szene hat eine eigene Uhr (mit Zeitlupe), eine Kamera mit Fahrten, Verfolgung,
-- weichem Wackeln und Schaerfentiefe, dazu Overlays: Kinobalken, Untertitel, Titelkarten,
-- Blitze, Anime-Treffer-Frames und Speedlines. Alles laeuft nur auf diesem Client.
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LightMood = require(script.Parent.Parent:WaitForChild("LightMood"))

local DisplayText = require(game:GetService("ReplicatedStorage").BreedADuck.Shared.DisplayText)
local Cine = {}
Cine.__index = Cine

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local SERIF = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local SERIF_LIGHT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular)
local HEAVY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
Cine.SERIF, Cine.SERIF_LIGHT, Cine.HEAVY, Cine.BOLD = SERIF, SERIF_LIGHT, HEAVY, BOLD

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local function new(class: string, props: any, parent: Instance?): any
	local inst = Instance.new(class)
	for key, value in pairs(props) do
		inst[key] = value
	end
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	inst.Parent = parent
	return inst
end
Cine.make = new

local function ease(alpha: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(math.clamp(alpha, 0, 1), style or Enum.EasingStyle.Sine, direction or Enum.EasingDirection.InOut)
end
Cine.ease = ease

-- Catmull-Rom durch eine Liste von Punkten (alpha 0..1)
local function spline(points: {Vector3}, alpha: number): Vector3
	local n = #points
	if n == 1 then
		return points[1]
	end
	local f = math.clamp(alpha, 0, 1) * (n - 1)
	local k = math.min(math.floor(f) + 1, n - 1)
	local t = f - (k - 1)
	local p0 = points[math.max(1, k - 1)]
	local p1 = points[k]
	local p2 = points[k + 1]
	local p3 = points[math.min(n, k + 2)]
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end
Cine.spline = spline

-- Gesperrte Schrift ("E V I L   O M E G A")
local function spaced(text: string): string
	text = DisplayText.render(text)
	local out = {}
	for _, code in utf8.codes(text) do
		local char = utf8.char(code)
		table.insert(out, if char == " " then "  " else char)
	end
	return table.concat(out, " ")
end
Cine.spaced = spaced

-- Szene -------------------------------------------------------------------------------------
function Cine.create(): any
	local self = setmetatable({}, Cine)
	self.clock = 0
	self.real = 0
	self.timeScale = 1
	self.targetScale = 1
	self.scaleRate = 6
	self.skip = false
	self.updaters = {}
	self.cam = {cf = Camera.CFrame, fov = 70, roll = 0, trauma = 0, kick = 0}
	self.driver = nil
	self.cameraOn = false
	self.cleanup = {}
	self.studio = RunService:IsStudio()

	self.folder = new("Folder", {Name = "BreedADuckIntro"}, workspace)
	self.gui = new("ScreenGui", {
		Name = "BreedADuckIntro", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 120,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.None,
	}, LocalPlayer:WaitForChild("PlayerGui"))
	-- Ebenen: Welt-Overlays, Text, Balken, Deckel
	self.fx = new("Frame", {Name = "Fx", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10}, self.gui)
	self.text = new("Frame", {Name = "Text", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 40}, self.gui)
	self.barTop = new("Frame", {Name = "BarTop", BackgroundColor3 = BLACK, Size = UDim2.new(1, 0, 0, 0), ZIndex = 60}, self.gui)
	self.barBottom = new("Frame", {Name = "BarBottom", BackgroundColor3 = BLACK, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), ZIndex = 60}, self.gui)
	self.cover = new("Frame", {Name = "Cover", BackgroundColor3 = BLACK, BackgroundTransparency = 0, Size = UDim2.fromScale(1, 1), ZIndex = 90}, self.gui)
	self.top = new("Frame", {Name = "Top", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 95}, self.gui)
	-- Groesse der Schrift folgt dem Bildschirm (PC, Tablet, Handy). Die Textebene wird so
	-- vergroessert, dass sie nach dem Skalieren wieder genau den Bildschirm fuellt.
	self.uiScale = new("UIScale", {}, self.text)
	local function fit()
		local view = Camera.ViewportSize
		local s = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.5, 1.4)
		self.uiScale.Scale = s
		self.text.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	fit()
	table.insert(self.cleanup, Camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit))

	-- Eigene Licht-Effekte (werden am Ende entfernt)
	self.grade = new("ColorCorrectionEffect", {Name = "IntroGrade", Enabled = true}, Lighting)
	self.blur = new("BlurEffect", {Name = "IntroBlur", Size = 0}, Lighting)
	self.dof = new("DepthOfFieldEffect", {Name = "IntroFocus", Enabled = false, FarIntensity = 0.6, NearIntensity = 0.7, FocusDistance = 20, InFocusRadius = 12}, Lighting)
	self.savedLighting = self:captureLighting()
	-- Das Intro uebernimmt das Licht; danach gilt wieder die aktuelle Stimmung (z. B. Event-Welt)
	LightMood.hold()
	self.lightHeld = true
	return self
end

-- Uhr und Ablauf ------------------------------------------------------------------------------
function Cine:start()
	RunService:BindToRenderStep("BreedADuckIntro", Enum.RenderPriority.Camera.Value + 2, function(deltaTime: number)
		self:step(deltaTime)
	end)
end

function Cine:step(deltaTime: number)
	if self.studio and LocalPlayer:GetAttribute("IntroFreeze") then
		-- angehaltene Zeit zaehlt nicht gegen die Licht-Sperre der Szene
		if self.lightHeld then
			LightMood.extend(deltaTime)
		end
		if self.cameraOn then
			Camera.CameraType = Enum.CameraType.Scriptable
			Camera.CFrame = self.cam.cf * CFrame.Angles(0, 0, self.cam.roll)
			Camera.FieldOfView = math.clamp(self.cam.fov, 10, 120)
		end
		return
	end
	local dt = math.min(deltaTime, 1 / 15)
	self.timeScale += (self.targetScale - self.timeScale) * math.min(1, dt * self.scaleRate)
	local sdt = dt * self.timeScale
	self.clock += sdt
	self.real += dt
	local list = self.updaters
	for index = #list, 1, -1 do
		local entry = list[index]
		if entry.dead then
			table.remove(list, index)
		else
			local ok, keep = pcall(entry.fn, if entry.real then dt else sdt)
			if not ok then
				warn("[BreedADuck] Intro-Updater: " .. tostring(keep))
				table.remove(list, index)
			elseif keep == false then
				table.remove(list, index)
			end
		end
	end
	if self.cameraOn then
		Camera.CameraType = Enum.CameraType.Scriptable
		local cam = self.cam
		if self.driver then
			local ok, cf, fov = pcall(self.driver, sdt, self.clock, dt)
			if ok and cf then
				cam.cf = cf
				if fov then
					cam.fov = fov
				end
			end
		end
		-- Weiches Wackeln (Perlin-Rauschen), staerker je mehr "Trauma"
		local trauma = cam.trauma
		cam.trauma = math.max(0, trauma - dt * 1.25)
		local s = trauma * trauma
		local t = self.real * 24
		local shake = CFrame.new(math.noise(t, 11) * 1.2 * s, math.noise(t, 23) * 1.2 * s, 0)
			* CFrame.Angles(math.noise(t, 31) * 0.09 * s, math.noise(t, 47) * 0.09 * s, math.noise(t, 59) * 0.14 * s)
		Camera.CFrame = cam.cf * CFrame.Angles(0, 0, cam.roll) * shake
		Camera.FieldOfView = math.clamp(cam.fov + cam.kick, 10, 120)
		cam.kick *= math.exp(-dt * 6)
	end
end

-- Laeuft in Szenenzeit (Zeitlupe beachtet). Ergebnis false = abgebrochen.
function Cine:wait(seconds: number): boolean
	local target = self.clock + seconds
	while self.clock < target do
		if self.skip then
			return false
		end
		RunService.RenderStepped:Wait()
	end
	return not self.skip
end

-- Echtzeit (z. B. fuer Titelkarten)
function Cine:waitReal(seconds: number): boolean
	local target = self.real + seconds
	while self.real < target do
		if self.skip then
			return false
		end
		RunService.RenderStepped:Wait()
	end
	return not self.skip
end

function Cine:every(fn: (number) -> boolean?, real: boolean?)
	local entry = {fn = fn, real = real}
	table.insert(self.updaters, entry)
	return entry
end

function Cine:remove(entry: any)
	if entry then
		entry.dead = true
	end
end

-- Animiert 0..1 ueber duration (Szenenzeit). fn(alpha, t)
function Cine:animate(duration: number, fn: (number, number) -> (), style: Enum.EasingStyle?, direction: Enum.EasingDirection?, real: boolean?)
	local elapsed = 0
	return self:every(function(dt: number)
		elapsed += dt
		local t = math.clamp(elapsed / math.max(duration, 1e-3), 0, 1)
		fn(ease(t, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), t)
		return t < 1
	end, real)
end

-- Fuehrt fn nach seconds Szenenzeit aus (abbrechbar ueber skip)
function Cine:after(seconds: number, fn: () -> ())
	local elapsed = 0
	return self:every(function(dt: number)
		elapsed += dt
		if elapsed >= seconds then
			if not self.skip then
				task.spawn(fn)
			end
			return false
		end
		return true
	end)
end

function Cine:slowmo(scale: number, rate: number?)
	self.targetScale = scale
	self.scaleRate = rate or 6
end

-- Kamera -------------------------------------------------------------------------------------
function Cine:camera(on: boolean)
	self.cameraOn = on
	if on then
		Camera.CameraType = Enum.CameraType.Scriptable
	end
end

function Cine:cut(cf: CFrame, fov: number?)
	self.driver = nil
	self.cam.cf = cf
	if fov then
		self.cam.fov = fov
	end
end

function Cine:shot(driver: ((number, number) -> (CFrame?, number?))?)
	self.driver = driver
end

-- Fahrt von der aktuellen Kamera zu einem Ziel
function Cine:glide(target: CFrame, duration: number, fov: number?, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local from, fromFov = self.cam.cf, self.cam.fov
	local elapsed = 0
	self.driver = function(dt: number)
		elapsed += dt
		local a = ease(elapsed / duration, style or Enum.EasingStyle.Sine, direction or Enum.EasingDirection.InOut)
		return from:Lerp(target, a), if fov then fromFov + (fov - fromFov) * a else nil
	end
end

-- Kamerafahrt entlang einer Kurve; look ist Punktliste oder Funktion(alpha) -> Vector3
function Cine:path(points: {Vector3}, look: any, duration: number, fovFrom: number?, fovTo: number?, style: Enum.EasingStyle?)
	local elapsed = 0
	self.driver = function(dt: number)
		elapsed += dt
		local a = ease(elapsed / duration, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local position = spline(points, a)
		local target = if type(look) == "function" then look(a) else spline(look, a)
		local fov = if fovFrom then fovFrom + ((fovTo or fovFrom) - fovFrom) * a else nil
		return CFrame.lookAt(position, target), fov
	end
end

function Cine:shake(amount: number)
	self.cam.trauma = math.min(1, self.cam.trauma + amount)
end

function Cine:kick(fov: number)
	self.cam.kick += fov
end

function Cine:roll(angle: number, duration: number)
	local from = self.cam.roll
	self:animate(duration, function(a)
		self.cam.roll = from + (angle - from) * a
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

-- Schaerfentiefe: Fokus auf einen Abstand
function Cine:focus(distance: number?, radius: number?, far: number?)
	if not distance then
		self.dof.Enabled = false
		return
	end
	self.dof.Enabled = true
	self.dof.FocusDistance = distance
	self.dof.InFocusRadius = radius or 10
	self.dof.FarIntensity = far or 0.55
end

function Cine:blurPulse(size: number, duration: number)
	self.blur.Size = size
	TweenService:Create(self.blur, TweenInfo.new(duration, Enum.EasingStyle.Quad), {Size = 0}):Play()
end

-- Licht --------------------------------------------------------------------------------------
function Cine:captureLighting(): any
	local saved = {
		lighting = {
			ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation,
			FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor, GeographicLatitude = Lighting.GeographicLatitude,
		},
		effects = {},
	}
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			saved.effects[child] = {Density = child.Density, Offset = child.Offset, Color = child.Color, Decay = child.Decay, Glare = child.Glare, Haze = child.Haze}
		elseif child:IsA("ColorCorrectionEffect") and child ~= self.grade then
			saved.effects[child] = {TintColor = child.TintColor, Saturation = child.Saturation, Contrast = child.Contrast, Brightness = child.Brightness}
		elseif child:IsA("BloomEffect") then
			saved.effects[child] = {Intensity = child.Intensity, Size = child.Size, Threshold = child.Threshold}
		elseif child:IsA("SunRaysEffect") then
			saved.effects[child] = {Intensity = child.Intensity}
		end
	end
	saved.sky = Lighting:FindFirstChildOfClass("Sky")
	return saved
end

function Cine:applyLighting(lighting: any, atmosphere: any?, bloom: any?, sky: boolean?)
	for key, value in pairs(lighting) do
		(Lighting :: any)[key] = value
	end
	for child, _ in pairs(self.savedLighting.effects) do
		if child:IsA("Atmosphere") and atmosphere then
			for key, value in pairs(atmosphere) do
				(child :: any)[key] = value
			end
		elseif child:IsA("BloomEffect") and bloom then
			for key, value in pairs(bloom) do
				(child :: any)[key] = value
			end
		elseif child:IsA("SunRaysEffect") then
			child.Intensity = if sky == false then 0 else self.savedLighting.effects[child].Intensity
		end
	end
	local savedSky = self.savedLighting.sky
	if savedSky then
		savedSky.Parent = if sky == false then nil else Lighting
	end
end

function Cine:restoreLighting()
	local saved = self.savedLighting
	for key, value in pairs(saved.lighting) do
		(Lighting :: any)[key] = value
	end
	for child, props in pairs(saved.effects) do
		if child.Parent then
			for key, value in pairs(props) do
				(child :: any)[key] = value
			end
		end
	end
	if saved.sky then
		saved.sky.Parent = Lighting
	end
	self.grade.TintColor = WHITE
	self.grade.Saturation = 0
	self.grade.Contrast = 0
	self.grade.Brightness = 0
	if self.lightHeld then
		self.lightHeld = false
		LightMood.release(0)
	end
end

function Cine:tint(props: any, duration: number)
	TweenService:Create(self.grade, TweenInfo.new(duration, Enum.EasingStyle.Sine), props):Play()
end

-- Overlays -----------------------------------------------------------------------------------
function Cine:fade(opaque: boolean, duration: number, color: Color3?)
	self.cover.BackgroundColor3 = color or BLACK
	if duration <= 0 then
		self.cover.BackgroundTransparency = if opaque then 0 else 1
		return
	end
	TweenService:Create(self.cover, TweenInfo.new(duration, Enum.EasingStyle.Sine), {BackgroundTransparency = if opaque then 0 else 1}):Play()
end

function Cine:letterbox(on: boolean, duration: number?)
	local height = if on then 0.105 else 0
	local info = TweenInfo.new(duration or 0.8, Enum.EasingStyle.Quint)
	TweenService:Create(self.barTop, info, {Size = UDim2.new(1, 0, height, 0)}):Play()
	TweenService:Create(self.barBottom, info, {Size = UDim2.new(1, 0, height, 0)}):Play()
end

function Cine:flash(color: Color3, hold: number, fade: number, transparency: number?)
	local frame = new("Frame", {BackgroundColor3 = color, BackgroundTransparency = transparency or 0, Size = UDim2.fromScale(1, 1), ZIndex = 70}, self.gui)
	task.delay(hold, function()
		local tween = TweenService:Create(frame, TweenInfo.new(fade, Enum.EasingStyle.Quad), {BackgroundTransparency = 1})
		tween.Completed:Once(function()
			frame:Destroy()
		end)
		tween:Play()
	end)
end

-- Anime-Treffer-Frame: "spikes" = rot mit schwarzen Zacken, "void" = schwarz mit weissem Kreis
function Cine:impact(kind: string, at: Vector2?, duration: number?)
	local view = Camera.ViewportSize
	local center = at or Vector2.new(view.X / 2, view.Y / 2)
	local holder = new("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 72}, self.gui)
	local length = math.max(view.X, view.Y)
	if kind == "spikes" then
		self.grade.TintColor = Color3.fromRGB(255, 40, 40)
		self.grade.Saturation = -1
		self.grade.Contrast = 3
		for i = 1, 26 do
			local angle = (i / 26) * 360 + math.random(-6, 6)
			new("Frame", {
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(center.X, center.Y), Rotation = angle,
				Size = UDim2.fromOffset(length, math.random(10, 34)), BackgroundColor3 = BLACK, BackgroundTransparency = 0.05, ZIndex = 72,
			}, holder)
		end
		local hole = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(center.X, center.Y), Size = UDim2.fromOffset(view.Y * 0.32, view.Y * 0.32), BackgroundColor3 = Color3.fromRGB(255, 30, 40), ZIndex = 73}, holder)
		new("UICorner", {CornerRadius = UDim.new(1, 0)}, hole)
	else
		new("Frame", {BackgroundColor3 = BLACK, Size = UDim2.fromScale(1, 1), ZIndex = 72}, holder)
		local ring = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(center.X, center.Y), Size = UDim2.fromOffset(view.Y * 0.42, view.Y * 0.42), BackgroundColor3 = WHITE, ZIndex = 73}, holder)
		new("UICorner", {CornerRadius = UDim.new(1, 0)}, ring)
		for i = 1, 18 do
			new("Frame", {
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(center.X, center.Y), Rotation = i * 20 + math.random(-5, 5),
				Size = UDim2.fromOffset(length, math.random(2, 6)), BackgroundColor3 = WHITE, ZIndex = 73,
			}, holder)
		end
	end
	task.delay(duration or 0.12, function()
		holder:Destroy()
		if kind == "spikes" then
			self.grade.TintColor = WHITE
			self.grade.Saturation = 0
			self.grade.Contrast = 0
		end
	end)
end

-- Anime-Speedlines vom Bildmittelpunkt nach aussen (0 = aus)
function Cine:speedLines(intensity: number, color: Color3?)
	if not self.lines then
		local holder = new("Frame", {Name = "SpeedLines", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20}, self.gui)
		local lines = {}
		for i = 1, 46 do
			lines[i] = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 20}, holder)
		end
		self.lines = {holder = holder, items = lines, intensity = 0, color = WHITE}
		self:every(function()
			local data = self.lines
			if not data then
				return false
			end
			local view = Camera.ViewportSize
			local cx, cy = view.X / 2, view.Y / 2
			local reach = math.sqrt(cx * cx + cy * cy)
			for _, line in ipairs(data.items) do
				if data.intensity <= 0.01 or math.random() > 0.55 + data.intensity * 0.4 then
					line.BackgroundTransparency = 1
				else
					local angle = math.random() * math.pi * 2
					local start = reach * (0.42 + math.random() * 0.25) * (1.1 - data.intensity * 0.35)
					line.Position = UDim2.fromOffset(cx + math.cos(angle) * start, cy + math.sin(angle) * start)
					line.Rotation = math.deg(angle)
					line.Size = UDim2.fromOffset(reach * (0.3 + math.random() * 0.5), 1 + math.random() * 3.5 * data.intensity)
					line.BackgroundColor3 = data.color
					line.BackgroundTransparency = 0.15 + math.random() * 0.5
				end
			end
			return true
		end, true)
	end
	self.lines.intensity = intensity
	self.lines.color = color or WHITE
end

-- Ring auf dem Bildschirm (Schockwelle)
function Cine:uiRing(at: Vector2?, color: Color3, duration: number, thickness: number?)
	local view = Camera.ViewportSize
	local center = at or Vector2.new(view.X / 2, view.Y / 2)
	local ring = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(center.X, center.Y), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, ZIndex = 25}, self.fx)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, ring)
	local stroke = new("UIStroke", {Color = color, Thickness = thickness or 6}, ring)
	local target = math.max(view.X, view.Y) * 1.6
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quart), {Size = UDim2.fromOffset(target, target)}):Play()
	local fade = TweenService:Create(stroke, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Transparency = 1})
	fade.Completed:Once(function()
		ring:Destroy()
	end)
	fade:Play()
end

-- Vierzackiger Glanzstern (wie im Titel-Video)
function Cine:glint(parent: Instance, position: UDim2, size: number, color: Color3?, duration: number?)
	local holder = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Rotation = math.random(-12, 12), ZIndex = 45}, parent)
	for i, dims in ipairs({{1, 0.07}, {0.07, 1}, {0.5, 0.05}, {0.05, 0.5}}) do
		local arm = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(dims[1], dims[2]), BackgroundColor3 = color or WHITE, Rotation = if i > 2 then 45 else 0, ZIndex = 45}, holder)
		new("UIGradient", {
			Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1)}),
			Rotation = if dims[1] > dims[2] then 0 else 90,
		}, arm)
	end
	local core = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.12, 0.12), BackgroundColor3 = WHITE, ZIndex = 46}, holder)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, core)
	holder.Size = UDim2.fromOffset(0, 0)
	local life = duration or 0.9
	TweenService:Create(holder, TweenInfo.new(life * 0.35, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(size, size), Rotation = holder.Rotation + 20}):Play()
	task.delay(life * 0.55, function()
		local shrink = TweenService:Create(holder, TweenInfo.new(life * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size = UDim2.fromOffset(0, 0), Rotation = holder.Rotation + 30})
		shrink.Completed:Once(function()
			holder:Destroy()
		end)
		shrink:Play()
	end)
	return holder
end

-- Runenkreis als UI (Titelsequenz)
function Cine:sigil(size: number, color: Color3?): Frame
	local holder = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = 41}, self.text)
	local tint = color or WHITE
	for _, spec in ipairs({{1, 2}, {0.86, 1}, {0.6, 1.5}}) do
		local ring = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(spec[1], spec[1]), BackgroundTransparency = 1, ZIndex = 41}, holder)
		new("UICorner", {CornerRadius = UDim.new(1, 0)}, ring)
		new("UIStroke", {Color = tint, Thickness = spec[2], Transparency = 0.35}, ring)
	end
	for i = 0, 5 do
		local a1 = math.rad(i * 60 - 90)
		local a2 = math.rad((i + 2) * 60 - 90)
		local r = 0.43
		local x1, y1 = 0.5 + math.cos(a1) * r, 0.5 + math.sin(a1) * r
		local x2, y2 = 0.5 + math.cos(a2) * r, 0.5 + math.sin(a2) * r
		local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2),
			Size = UDim2.new(len, 0, 0, 1), Rotation = math.deg(math.atan2(y2 - y1, x2 - x1)),
			BackgroundColor3 = tint, BackgroundTransparency = 0.45, ZIndex = 41,
		}, holder)
	end
	for i = 1, 36 do
		local a = math.rad(i * 10)
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.cos(a) * 0.465, 0.5 + math.sin(a) * 0.465),
			Size = UDim2.fromOffset(if i % 3 == 0 then 10 else 5, 1), Rotation = math.deg(a), BackgroundColor3 = tint, BackgroundTransparency = 0.3, ZIndex = 41,
		}, holder)
	end
	return holder
end

-- Gesperrter Titel, Buchstabe fuer Buchstabe (wie "DEVASTATION" im Titel-Video)
function Cine:title(text: string, opts: any?): Frame
	text = DisplayText.render(text)
	local o = opts or {}
	local size = o.size or 54
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = o.position or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1400, size * 1.6), BackgroundTransparency = 1, ZIndex = 42,
	}, self.text)
	new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, o.spacing or size * 0.32), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
	local letters = {}
	local index = 0
	for _, code in utf8.codes(text) do
		local char = utf8.char(code)
		index += 1
		local label = new("TextLabel", {
			LayoutOrder = index, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(if char == " " then size * 0.35 else 0, size * 1.4),
			FontFace = o.font or SERIF, Text = char, TextSize = size, TextColor3 = o.color or WHITE,
			TextTransparency = 1, ZIndex = 42,
		}, holder)
		new("UIStroke", {Color = o.glow or WHITE, Thickness = 1.2, Transparency = 1}, label)
		table.insert(letters, label)
	end
	local delayPer = o.stagger or 0.06
	for i, label in ipairs(letters) do
		task.delay((i - 1) * delayPer, function()
			if not label.Parent then
				return
			end
			TweenService:Create(label, TweenInfo.new(o.fadeIn or 0.9, Enum.EasingStyle.Sine), {TextTransparency = 0}):Play()
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = 0.2
				TweenService:Create(stroke, TweenInfo.new(1.2, Enum.EasingStyle.Sine), {Transparency = 0.85}):Play()
			end
		end)
	end
	return holder
end

function Cine:fadeOut(holder: Instance, duration: number)
	for _, item in ipairs(holder:GetDescendants()) do
		if item:IsA("TextLabel") then
			TweenService:Create(item, TweenInfo.new(duration), {TextTransparency = 1}):Play()
		elseif item:IsA("UIStroke") then
			TweenService:Create(item, TweenInfo.new(duration), {Transparency = 1}):Play()
		elseif item:IsA("Frame") then
			TweenService:Create(item, TweenInfo.new(duration), {BackgroundTransparency = 1}):Play()
		end
	end
	task.delay(duration + 0.05, function()
		holder:Destroy()
	end)
end

-- Zeile wie im Titel-Video (Serifen), blendet ein und aus
function Cine:line(text: string, duration: number, opts: any?): TextLabel
	local o = opts or {}
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = o.position or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1100, (o.size or 30) * 2.4), BackgroundTransparency = 1, FontFace = o.font or SERIF_LIGHT,
		Text = text, TextSize = o.size or 30, TextColor3 = o.color or WHITE, TextTransparency = 1, TextWrapped = true, ZIndex = 42,
	}, self.text)
	local stroke = new("UIStroke", {Color = o.glow or BLACK, Thickness = o.glowSize or 0, Transparency = 1}, label)
	TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Sine), {TextTransparency = 0, Position = (o.position or UDim2.fromScale(0.5, 0.5)) - UDim2.fromOffset(0, 4)}):Play()
	if (o.glowSize or 0) > 0 then
		TweenService:Create(stroke, TweenInfo.new(0.9, Enum.EasingStyle.Sine), {Transparency = 0.4}):Play()
	end
	task.delay(math.max(0.2, duration - 0.7), function()
		TweenService:Create(label, TweenInfo.new(0.7, Enum.EasingStyle.Sine), {TextTransparency = 1}):Play()
		TweenService:Create(stroke, TweenInfo.new(0.7), {Transparency = 1}):Play()
		task.delay(0.75, function()
			label:Destroy()
		end)
	end)
	return label
end

-- Untertitel unten (wie im Kurzfilm-Video), mit Sprecher in Farbe
function Cine:subtitle(text: string, duration: number, speaker: string?, color: Color3?)
	if self.currentSubtitle then
		self.currentSubtitle:Destroy()
	end
	local holder = new("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.86, 0), Size = UDim2.fromOffset(1100, 96), BackgroundTransparency = 1, ZIndex = 50}, self.text)
	self.currentSubtitle = holder
	local items = {}
	if speaker then
		local name = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1,
			FontFace = HEAVY, Text = string.upper(speaker), TextSize = 20, TextColor3 = color or Color3.fromRGB(255, 80, 80), TextTransparency = 1, ZIndex = 50,
		}, holder)
		new("UIStroke", {Color = BLACK, Thickness = 2, Transparency = 1}, name)
		table.insert(items, name)
	end
	local line = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 28), Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1,
		FontFace = BOLD, Text = "„" .. text .. "“", TextSize = 30, TextWrapped = true, TextColor3 = Color3.fromRGB(255, 226, 92), TextTransparency = 1, ZIndex = 50,
	}, holder)
	new("UIStroke", {Color = BLACK, Thickness = 2.6, Transparency = 1}, line)
	table.insert(items, line)
	for _, item in ipairs(items) do
		TweenService:Create(item, TweenInfo.new(0.25), {TextTransparency = 0}):Play()
		TweenService:Create(item:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.25), {Transparency = 0.1}):Play()
	end
	task.delay(duration, function()
		if holder.Parent then
			for _, item in ipairs(items) do
				TweenService:Create(item, TweenInfo.new(0.35), {TextTransparency = 1}):Play()
				TweenService:Create(item:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.35), {Transparency = 1}):Play()
			end
			task.delay(0.4, function()
				holder:Destroy()
			end)
		end
	end)
end

-- Namenskarte des Bosses (schraeges Band wie in Kampfspielen)
function Cine:bossCard(name: string, title: string, color: Color3?, duration: number?)
	local accent = color or Color3.fromRGB(255, 52, 72)
	local life = duration or 3
	local holder = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 900, 0.7, 0), Size = UDim2.fromOffset(1280, 220), BackgroundTransparency = 1, ZIndex = 44}, self.text)
	local band = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1.5, 0, 0, 132), Rotation = -4, BackgroundColor3 = Color3.fromRGB(12, 6, 16), BackgroundTransparency = 0.12, ZIndex = 44}, holder)
	new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.08), NumberSequenceKeypoint.new(0.78, 0.08), NumberSequenceKeypoint.new(1, 1)})}, band)
	for _, y in ipairs({0, 1}) do
		local edge = new("Frame", {AnchorPoint = Vector2.new(0.5, y), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = accent, ZIndex = 45}, band)
		new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1)})}, edge)
	end
	local nameLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -14), Size = UDim2.fromOffset(1240, 80), Rotation = -4,
		BackgroundTransparency = 1, FontFace = SERIF, Text = spaced(string.upper(name)), TextSize = 50, TextColor3 = WHITE, ZIndex = 46,
	}, holder)
	new("UIStroke", {Color = accent, Thickness = 2, Transparency = 0.25}, nameLabel)
	local titleLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 38), Size = UDim2.fromOffset(1000, 30), Rotation = -4,
		BackgroundTransparency = 1, FontFace = SERIF_LIGHT, Text = title, TextSize = 22, TextColor3 = accent, ZIndex = 46,
	}, holder)
	new("UIStroke", {Color = BLACK, Thickness = 1.5, Transparency = 0.2}, titleLabel)
	TweenService:Create(holder, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0.5, 0, 0.7, 0)}):Play()
	task.delay(0.45, function()
		if holder.Parent then
			TweenService:Create(holder, TweenInfo.new(life - 0.9, Enum.EasingStyle.Linear), {Position = UDim2.new(0.5, -40, 0.7, 0)}):Play()
		end
	end)
	task.delay(life - 0.45, function()
		if holder.Parent then
			TweenService:Create(holder, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Position = UDim2.new(0.5, -1000, 0.7, 0)}):Play()
			task.delay(0.45, function()
				holder:Destroy()
			end)
		end
	end)
	return holder
end

-- Bildunterschrift fuer die Hof-Tour (freundlicher Spielstil)
function Cine:caption(title: string, text: string?, color: Color3?, duration: number?)
	if self.currentCaption then
		self.currentCaption:Destroy()
	end
	local accent = color or Color3.fromRGB(255, 199, 44)
	local life = duration or 2.6
	local holder = new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 40, 0.84, 0), Size = UDim2.fromOffset(760, 120), BackgroundTransparency = 1, ZIndex = 44}, self.text)
	self.currentCaption = holder
	local bar = new("Frame", {Position = UDim2.fromOffset(0, 18), Size = UDim2.fromOffset(8, 0), BackgroundColor3 = accent, ZIndex = 45}, holder)
	new("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
	local head = new("TextLabel", {
		Position = UDim2.fromOffset(26, 4), Size = UDim2.fromOffset(720, 64), BackgroundTransparency = 1, FontFace = HEAVY,
		Text = title, TextSize = 58, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1, ZIndex = 46,
	}, holder)
	local headStroke = new("UIStroke", {Color = Color3.fromRGB(34, 36, 56), Thickness = 4, Transparency = 1}, head)
	local sub = new("TextLabel", {
		Position = UDim2.fromOffset(28, 70), Size = UDim2.fromOffset(720, 34), BackgroundTransparency = 1, FontFace = BOLD,
		Text = text or "", TextSize = 25, TextColor3 = Color3.fromRGB(255, 244, 214), TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1, ZIndex = 46,
	}, holder)
	local subStroke = new("UIStroke", {Color = Color3.fromRGB(34, 36, 56), Thickness = 2.2, Transparency = 1}, sub)
	local info = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(bar, info, {Size = UDim2.fromOffset(8, 90)}):Play()
	head.Position = UDim2.fromOffset(-10, 4)
	TweenService:Create(head, info, {TextTransparency = 0, Position = UDim2.fromOffset(26, 4)}):Play()
	TweenService:Create(headStroke, info, {Transparency = 0}):Play()
	task.delay(0.12, function()
		TweenService:Create(sub, TweenInfo.new(0.4), {TextTransparency = 0}):Play()
		TweenService:Create(subStroke, TweenInfo.new(0.4), {Transparency = 0.1}):Play()
	end)
	task.delay(life - 0.35, function()
		if holder.Parent then
			self:fadeOut(holder, 0.35)
		end
	end)
	return holder
end

-- Zielkarte in der Bildmitte
function Cine:goalCard(label: string, text: string, duration: number)
	local holder = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(1100, 240), BackgroundTransparency = 1, ZIndex = 44}, self.text)
	local gold = Color3.fromRGB(255, 206, 84)
	local small = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(900, 34), BackgroundTransparency = 1,
		FontFace = BOLD, Text = spaced(label), TextSize = 24, TextColor3 = gold, TextTransparency = 1, ZIndex = 46,
	}, holder)
	new("UIStroke", {Color = BLACK, Thickness = 1.6, Transparency = 0.3}, small)
	local line = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = gold, ZIndex = 45}, holder)
	new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1)})}, line)
	local big = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(1060, 130), BackgroundTransparency = 1,
		FontFace = SERIF, Text = text, TextSize = 42, TextWrapped = true, TextColor3 = WHITE, TextTransparency = 1, ZIndex = 46,
	}, holder)
	new("UIStroke", {Color = BLACK, Thickness = 2.4, Transparency = 0.15}, big)
	TweenService:Create(small, TweenInfo.new(0.6), {TextTransparency = 0}):Play()
	TweenService:Create(line, TweenInfo.new(0.9, Enum.EasingStyle.Quint), {Size = UDim2.fromOffset(520, 2)}):Play()
	task.delay(0.35, function()
		TweenService:Create(big, TweenInfo.new(0.9, Enum.EasingStyle.Sine), {TextTransparency = 0}):Play()
	end)
	task.delay(duration - 0.6, function()
		if holder.Parent then
			self:fadeOut(holder, 0.6)
		end
	end)
	return holder
end

-- Ueberspringen: Knopf (Maus/Touch), Leertaste/Enter und Gamepad B/Start
function Cine:skipButton(onSkip: () -> ())
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local button = new("TextButton", {
		Name = "Skip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.fromOffset(if touch then 210 else 190, if touch then 58 else 46),
		BackgroundColor3 = Color3.fromRGB(20, 18, 28), BackgroundTransparency = 1, AutoButtonColor = true,
		FontFace = BOLD, Text = if touch then "Überspringen  ›" else "Überspringen  [Leertaste]", TextSize = if touch then 20 else 17,
		TextColor3 = WHITE, TextTransparency = 1, ZIndex = 96,
	}, self.top)
	new("UICorner", {CornerRadius = UDim.new(0, 12)}, button)
	local stroke = new("UIStroke", {Color = WHITE, Thickness = 1.5, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, button)
	task.delay(1.2, function()
		if button.Parent then
			TweenService:Create(button, TweenInfo.new(0.5), {BackgroundTransparency = 0.3, TextTransparency = 0.05}):Play()
			TweenService:Create(stroke, TweenInfo.new(0.5), {Transparency = 0.6}):Play()
		end
	end)
	local fired = false
	local function trigger()
		if fired then
			return
		end
		fired = true
		button.Text = "…"
		onSkip()
	end
	button.Activated:Connect(trigger)
	ContextActionService:BindActionAtPriority("BreedADuckSkipIntro", function(_, state)
		if state == Enum.UserInputState.Begin then
			trigger()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonStart)
	self.skipUi = button
end

function Cine:hideSkip()
	ContextActionService:UnbindAction("BreedADuckSkipIntro")
	if self.skipUi then
		self.skipUi:Destroy()
		self.skipUi = nil
	end
end

-- Aufraeumen -----------------------------------------------------------------------------------
function Cine:destroy(keepGui: boolean?)
	RunService:UnbindFromRenderStep("BreedADuckIntro")
	self:hideSkip()
	for _, connection in ipairs(self.cleanup) do
		connection:Disconnect()
	end
	self.updaters = {}
	self.lines = nil
	self:restoreLighting()
	self.grade:Destroy()
	self.blur:Destroy()
	self.dof:Destroy()
	self.folder:Destroy()
	if not keepGui then
		self.gui:Destroy()
	end
end

return Cine
