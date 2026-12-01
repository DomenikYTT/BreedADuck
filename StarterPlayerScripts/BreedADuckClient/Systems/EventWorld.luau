-- Event-Welten im Hub (Major Update). Waehrend eines Server-Events verwandelt sich der Marktplatz:
-- Platz, Wiese, Wege, Baeume, Brunnen und Laternen faerben sich um, die Beete werden zu Event-Beeten,
-- ueber dem Brunnen erscheint ein grosses Wahrzeichen, drei Bauten wachsen aus dem Boden, ein
-- Event-Stand zeigt das Event-Ei. Dazu Licht, Musik, Partikel, eine kurze Kamerafahrt und die
-- Sammel-Objekte, die der Server (EventHubService) vergibt und prueft.
-- Alles entsteht nur im Client: jeder Spieler sieht dieselbe Welt und sammelt seine eigenen Objekte.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local Remotes = Root:WaitForChild("Remotes")
local EventData = require(Shared.EventData)
local EventWorldData = require(Shared.EventWorldData)
local PetEggData = require(Shared.PetEggData)
local Format = require(Shared.Format)
local Theme = require(Shared.Theme)
local Builder = require(Root.Build.EventWorldBuilder)
local EggBuilder = require(Root.Build.EggBuilder)
local PartKit = require(Root.Build.PartKit)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.Fx)
local LightMood = require(script.Parent.LightMood)
local MoonDuel = require(script.Parent:WaitForChild("MoonDuel"))
local Kit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Kit"))

local EventWorld = {}
-- Von ClientMain gesetzt
EventWorld.isBusy = nil :: (() -> boolean)? -- Fenster offen, Platzieren, Pet-Knacken, Schlupf-Szene ...
EventWorld.bannerHolder = nil :: Instance? -- Banner-Leiste oben im HUD
EventWorld.notify = nil :: ((string, string?) -> ())?
EventWorld.banner = nil :: ((string, string, Color3, number?) -> Frame)?

local LocalPlayer = Players.LocalPlayer
local rgb = Color3.fromRGB

-- Sprache: Deutsch nur bei "de", sonst Englisch (statt Wort-fuer-Wort-Uebersetzung)
local Localization = require(Shared.DisplayText)
local function L(de: string, en: string): string
	return if Localization.getLanguage():sub(1, 2) == "de" then de else en
end
-- Theme-Text (world, pickup, pickups, hint) in der eingestellten Sprache
local function T(theme: any, key: string): string
	if Localization.getLanguage():sub(1, 2) ~= "de" and theme[key .. "En"] then
		return theme[key .. "En"]
	end
	return theme[key] or ""
end
local V = Vector3.new
local TAU = math.pi * 2
local GROUND = 2 -- Bodenhoehe des Hubs (Config.GROUND_Y)
local PLAZA_TOP = 2.56

-- Aussehen je Event ---------------------------------------------------------------------------------
local LOOKS = {
	starfall = {
		field = rgb(54, 60, 128), ring = rgb(40, 44, 100), inner = rgb(80, 88, 164), edge = rgb(32, 36, 84),
		spoke = rgb(186, 136, 54), spokeMaterial = Enum.Material.Neon,
		tiles = {rgb(240, 190, 70), rgb(120, 140, 240)}, tileMaterial = Enum.Material.Neon,
		rimTop = rgb(150, 160, 240), rimWall = rgb(62, 68, 132),
		water = {Color = rgb(70, 100, 230), Transparency = 0.4, Material = Enum.Material.Neon},
		ground = {rgb(46, 92, 104), rgb(40, 82, 96), rgb(54, 104, 112)},
		path = rgb(96, 100, 160),
		leaves = {rgb(92, 104, 214), rgb(122, 134, 240), rgb(70, 80, 184), rgb(150, 162, 255)},
		lamp = rgb(255, 232, 150),
		music = "rbxassetid://1840954608", -- APM: Starlight Flight
		ambient = "stars",
	},
	goldrush = {
		field = rgb(226, 186, 110), ring = rgb(160, 116, 72), inner = rgb(246, 214, 140), edge = rgb(140, 100, 62),
		spoke = rgb(255, 198, 58), spokeMaterial = Enum.Material.Foil,
		tiles = {rgb(255, 206, 70), rgb(255, 236, 150)}, tileMaterial = Enum.Material.Foil,
		rimTop = rgb(255, 200, 60), rimWall = rgb(170, 120, 70),
		water = {Color = rgb(255, 196, 52), Transparency = 0, Material = Enum.Material.Foil},
		ground = {rgb(196, 178, 96), rgb(184, 164, 84), rgb(206, 188, 110)},
		path = rgb(204, 160, 96),
		leaves = {rgb(255, 206, 80), rgb(240, 176, 58), rgb(255, 228, 130), rgb(214, 148, 40)},
		lamp = rgb(255, 200, 90),
		music = "rbxassetid://1838909465", -- APM: Joyful Country
		ambient = "gold",
	},
	luckymoon = {
		field = rgb(104, 80, 162), ring = rgb(74, 56, 128), inner = rgb(146, 118, 206), edge = rgb(60, 46, 104),
		spoke = rgb(76, 196, 116), spokeMaterial = Enum.Material.Neon,
		tiles = {rgb(84, 200, 124), rgb(150, 116, 220)}, tileMaterial = Enum.Material.Neon,
		rimTop = rgb(200, 176, 255), rimWall = rgb(96, 76, 150),
		water = {Color = rgb(150, 110, 255), Transparency = 0.4, Material = Enum.Material.Neon},
		ground = {rgb(84, 96, 150), rgb(76, 88, 140), rgb(94, 106, 162)},
		path = rgb(150, 130, 200),
		leaves = {rgb(136, 104, 226), rgb(166, 136, 246), rgb(104, 82, 196), rgb(196, 166, 255)},
		lamp = rgb(150, 236, 176),
		music = "rbxassetid://1837500963", -- APM: Fairy Dream
		ambient = "fireflies",
	},
	turbohatch = {
		field = rgb(74, 64, 66), ring = rgb(54, 46, 48), inner = rgb(100, 84, 82), edge = rgb(44, 38, 40),
		spoke = rgb(255, 120, 40), spokeMaterial = Enum.Material.Neon,
		tiles = {rgb(255, 160, 60), rgb(255, 90, 40)}, tileMaterial = Enum.Material.Neon,
		rimTop = rgb(255, 150, 70), rimWall = rgb(60, 52, 54),
		water = {Color = rgb(255, 104, 32), Transparency = 0, Material = Enum.Material.CrackedLava},
		ground = {rgb(98, 78, 70), rgb(86, 68, 62), rgb(110, 88, 76)},
		path = rgb(120, 96, 84),
		leaves = {rgb(255, 122, 50), rgb(214, 80, 40), rgb(255, 170, 70), rgb(150, 58, 40)},
		lamp = rgb(255, 150, 70),
		music = "rbxassetid://1835289964", -- APM: Dancing Sparks
		ambient = "embers",
	},
	candy = {
		field = rgb(255, 186, 216), ring = rgb(244, 144, 190), inner = rgb(255, 214, 232), edge = rgb(226, 122, 172),
		spoke = rgb(255, 96, 140), spokeMaterial = Enum.Material.SmoothPlastic,
		tiles = {rgb(120, 230, 200), rgb(255, 226, 110)}, tileMaterial = Enum.Material.SmoothPlastic,
		rimTop = rgb(255, 255, 255), rimWall = rgb(255, 150, 200),
		water = {Color = rgb(255, 120, 190), Transparency = 0.15, Material = Enum.Material.Glass},
		ground = {rgb(168, 236, 200), rgb(150, 224, 186), rgb(184, 244, 212)},
		path = rgb(255, 206, 226),
		leaves = {rgb(255, 170, 214), rgb(206, 170, 255), rgb(170, 220, 255), rgb(255, 214, 240)},
		lamp = rgb(255, 150, 210),
		music = "rbxassetid://1837658986", -- APM: Sugar Rush (Candy-Event-Song)
		ambient = "sprinkles",
	},
}

-- Licht je Event (siehe LightMood)
local MOODS = {
	starfall = {
		Lighting = {ClockTime = 20.6, Brightness = 1.8, Ambient = rgb(84, 88, 142), OutdoorAmbient = rgb(112, 118, 192), ColorShift_Top = rgb(190, 200, 255), ExposureCompensation = 0.2},
		Atmosphere = {Density = 0.28, Color = rgb(112, 118, 204), Decay = rgb(70, 52, 140), Haze = 1.2, Glare = 0.4},
		Grade = {TintColor = rgb(232, 234, 255), Saturation = 0.18, Contrast = 0.14, Brightness = 0.02},
		-- Neon leuchtet nachts ohnehin stark: wenig Bloom, sonst werden Mond und Wege zu weissen Flecken
		Bloom = {Intensity = 0.5, Threshold = 1.5, Size = 24},
		Sky = {MoonAngularSize = 16},
	},
	goldrush = {
		Lighting = {ClockTime = 17.2, Brightness = 2.2, Ambient = rgb(112, 92, 74), OutdoorAmbient = rgb(160, 136, 108), ColorShift_Top = rgb(236, 200, 150), ExposureCompensation = 0},
		Atmosphere = {Density = 0.3, Color = rgb(232, 204, 160), Decay = rgb(200, 146, 96), Haze = 1.4, Glare = 0.25},
		Grade = {TintColor = rgb(255, 244, 228), Saturation = 0.14, Contrast = 0.16, Brightness = 0},
		Bloom = {Intensity = 0.6, Threshold = 1.5, Size = 26},
	},
	luckymoon = {
		Lighting = {ClockTime = 0, Brightness = 1.6, Ambient = rgb(112, 94, 162), OutdoorAmbient = rgb(140, 120, 200), ColorShift_Top = rgb(210, 190, 255), ExposureCompensation = 0.2},
		Atmosphere = {Density = 0.32, Color = rgb(156, 128, 226), Decay = rgb(90, 70, 160), Haze = 1.3, Glare = 0.3},
		Grade = {TintColor = rgb(240, 232, 255), Saturation = 0.16, Contrast = 0.12, Brightness = 0.01},
		Bloom = {Intensity = 0.5, Threshold = 1.5, Size = 24},
		Sky = {MoonAngularSize = 32},
	},
	turbohatch = {
		Lighting = {ClockTime = 18.4, Brightness = 2, Ambient = rgb(130, 84, 70), OutdoorAmbient = rgb(176, 112, 92), ColorShift_Top = rgb(255, 150, 90), ExposureCompensation = 0.25},
		Atmosphere = {Density = 0.38, Color = rgb(255, 160, 110), Decay = rgb(150, 70, 50), Haze = 2.2, Glare = 0.5},
		Grade = {TintColor = rgb(255, 236, 222), Saturation = 0.2, Contrast = 0.16, Brightness = 0.02},
		Bloom = {Intensity = 0.85, Threshold = 1.2, Size = 28},
	},
	candy = {
		-- Pastellfarben werden schnell weiss: etwas weniger Licht und Bloom als die anderen Tag-Welten
		Lighting = {ClockTime = 14.6, Brightness = 2.1, Ambient = rgb(132, 106, 136), OutdoorAmbient = rgb(180, 146, 184), ColorShift_Top = rgb(255, 224, 240), ExposureCompensation = -0.1},
		Atmosphere = {Density = 0.28, Color = rgb(255, 206, 230), Decay = rgb(250, 160, 204), Haze = 1.3, Glare = 0.15},
		Grade = {TintColor = rgb(255, 242, 250), Saturation = 0.2, Contrast = 0.12, Brightness = 0},
		Bloom = {Intensity = 0.5, Threshold = 1.6, Size = 24},
	},
}
EventWorld.Looks = LOOKS
EventWorld.Moods = MOODS

-- Zustand ------------------------------------------------------------------------------------------
local current: any = nil -- aktive Welt
local generation = 0
local originals: {[Instance]: {[string]: any}} = setmetatable({}, {__mode = "k"}) :: any
local pickups: {[number]: any} = {}
local pill: any = nil

local function particlesOn(): boolean
	local settings = Store.data and Store.data.settings
	return not (settings and settings.particles == false)
end

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

-- Originalwerte nur einmal merken, damit auch schnelle Event-Wechsel sauber zurueckfinden
local function original(inst: Instance, key: string): any
	local saved = originals[inst]
	if not saved then
		saved = {}
		originals[inst] = saved
	end
	if saved[key] == nil then
		saved[key] = (inst :: any)[key]
	end
	return saved[key]
end

local function tweenTo(inst: Instance, props: {[string]: any}, duration: number, gen: number)
	local smooth, instant = {}, {}
	for key, value in pairs(props) do
		original(inst, key)
		if typeof(value) == "EnumItem" then
			instant[key] = value
		else
			smooth[key] = value
		end
	end
	if next(smooth) then
		if duration > 0 then
			TweenService:Create(inst, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), smooth):Play()
		else
			for key, value in pairs(smooth) do
				(inst :: any)[key] = value
			end
		end
	end
	if next(instant) then
		task.delay(duration * 0.5, function()
			if generation == gen and inst.Parent then
				for key, value in pairs(instant) do
					(inst :: any)[key] = value
				end
			end
		end)
	end
end

local function restoreAll(duration: number, gen: number)
	for inst, saved in pairs(originals) do
		if inst.Parent then
			local smooth, instant = {}, {}
			for key, value in pairs(saved) do
				if typeof(value) == "EnumItem" then
					instant[key] = value
				else
					smooth[key] = value
				end
			end
			if next(smooth) then
				TweenService:Create(inst, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), smooth):Play()
			end
			if next(instant) then
				task.delay(duration * 0.5, function()
					if generation == gen and inst.Parent then
						for key, value in pairs(instant) do
							(inst :: any)[key] = value
						end
					end
				end)
			end
		end
	end
end

-- Teile des Hubs finden ----------------------------------------------------------------------------
local WOOD = Theme.World.Wood

local function isWood(color: Color3): boolean
	for _, wood in ipairs(WOOD) do
		local dr, dg, db = color.R - wood.R, color.G - wood.G, color.B - wood.B
		if dr * dr + dg * dg + db * db < 0.004 then
			return true
		end
	end
	return false
end

local function collectLeaves(model: Instance, list: {BasePart})
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 0.5 and not isWood(part.Color) then
			local size = part.Size
			if size.Y <= math.max(size.X, size.Z) * 1.6 then
				table.insert(list, part)
			end
		end
	end
end

local function findHub(): any
	local world = workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("Hub")
	if not hub then
		return nil
	end
	local found = {
		hub = hub, discs = {}, spokes = {}, tiles = {}, rimTop = {}, rimWall = {}, water = nil :: BasePart?,
		lamps = {}, flowerbeds = {}, leaves = {}, ground = {}, paths = {},
	}
	local plaza = hub:FindFirstChild("Plaza")
	if plaza then
		for _, part in ipairs(plaza:GetChildren()) do
			if part:IsA("BasePart") then
				local size = part.Size
				if size.Y > 40 then
					local d = size.Y
					found.discs[part] = d >= 126 and "edge" or d >= 116 and "ring" or d >= 100 and "field" or "inner"
				elseif size.Z > 25 then
					table.insert(found.spokes, part)
				elseif size.X < 3 and size.Z < 3 then
					table.insert(found.tiles, part)
				end
			end
		end
	end
	local fountain = hub:FindFirstChild("Fountain")
	if fountain then
		for _, part in ipairs(fountain:GetChildren()) do
			if part:IsA("BasePart") then
				if part.Name == "Water" then
					found.water = part
				elseif part:GetAttribute("FountainRole") == "Rim" or (not fountain:GetAttribute("BlenderAuthored") and part.Size.X > 11 and part.Size.Y <= 0.6) then
					table.insert(found.rimTop, part)
				elseif not fountain:GetAttribute("BlenderAuthored") and part.Size.X > 11 and part.Size.Y >= 2 then
					table.insert(found.rimWall, part)
				elseif not fountain:GetAttribute("BlenderAuthored") and part.Size.Magnitude < 1.2 then
					table.insert(found.rimTop, part)
				end
			end
		end
	end
	local props = hub:FindFirstChild("Props")
	if props then
		for _, child in ipairs(props:GetChildren()) do
			if child:IsA("Model") and child.Name == "Flowerbed" then
				table.insert(found.flowerbeds, child)
			elseif child:IsA("Model") and child.Name == "Tree" then
				collectLeaves(child, found.leaves)
			elseif child:IsA("BasePart") and math.abs(child.Size.X - 1.3) < 0.05 and math.abs(child.Size.Y - 1.3) < 0.05 then
				table.insert(found.lamps, child)
			end
		end
	end
	return found
end

-- Umfaerben ------------------------------------------------------------------------------------------
local function luminance(c: Color3): number
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end

local IslandColors = require(script.Parent.IslandColors)

local function paintHub(state: any, look: any, duration: number)
	local found = state.found
	local gen = state.gen
	for part, kind in pairs(found.discs) do
		tweenTo(part, {Color = look[kind]}, duration, gen)
	end
	for _, part in ipairs(found.spokes) do
		tweenTo(part, {Color = look.spoke, Material = look.spokeMaterial}, duration, gen)
	end
	for index, part in ipairs(found.tiles) do
		tweenTo(part, {Color = look.tiles[(index % #look.tiles) + 1], Material = look.tileMaterial}, duration, gen)
	end
	for _, part in ipairs(found.rimTop) do
		tweenTo(part, {Color = look.rimTop}, duration, gen)
	end
	for _, part in ipairs(found.rimWall) do
		tweenTo(part, {Color = look.rimWall}, duration, gen)
	end
	if found.water then
		tweenTo(found.water, look.water, duration, gen)
	end
	for _, part in ipairs(found.leaves) do
		local index = math.floor(luminance(original(part, "Color")) * 9) % #look.leaves + 1
		tweenTo(part, {Color = look.leaves[index]}, duration * 1.3, gen)
	end
	for _, part in ipairs(found.lamps) do
		tweenTo(part, {Color = look.lamp, Material = Enum.Material.Neon}, duration, gen)
		local lamp = Instance.new("PointLight")
		lamp.Name = "EventLamp"
		lamp.Color = look.lamp
		lamp.Range = 14
		lamp.Brightness = 0
		lamp.Shadows = false
		lamp.Parent = part
		TweenService:Create(lamp, TweenInfo.new(duration), {Brightness = 0.9}):Play()
		table.insert(state.lights, lamp)
	end
end

-- Bauten platzieren und animieren --------------------------------------------------------------------
local function anchorAll(model: Instance)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
end

local function addAnims(state: any, root: Model, anims: {any})
	for _, entry in ipairs(anims) do
		entry.root = root
		table.insert(state.anims, entry)
	end
end

local function setEmitters(model: Instance, on: boolean)
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("ParticleEmitter") then
			item.Enabled = on
		end
	end
end

-- Waechst aus dem Boden (fuer Bauten mit Animationen; Skalieren wuerde die Animation stoeren)
local function rise(state: any, model: Model, final: CFrame, depth: number, duration: number, delay: number)
	model:PivotTo(final * CFrame.new(0, -depth, 0))
	model.Parent = state.folder
	local value = Instance.new("NumberValue")
	value.Value = 0
	value.Changed:Connect(function(t: number)
		if model.Parent then
			model:PivotTo(final * CFrame.new(0, -depth * (1 - t), 0))
		end
	end)
	task.delay(delay, function()
		if not model.Parent then
			value:Destroy()
			return
		end
		Fx.burst(final.Position + V(0, 1, 0), rgb(214, 200, 176), 8, "smoke")
		Sfx.play("swish", 0.7, 0.5)
		local tween = TweenService:Create(value, TweenInfo.new(duration, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Value = 1})
		tween.Completed:Once(function()
			value:Destroy()
		end)
		tween:Play()
	end)
end

-- Ploppt mit einem Hopser auf (fuer Beete ohne Animation)
local function pop(state: any, model: Model, final: CFrame, delay: number)
	model:PivotTo(final)
	model:ScaleTo(0.05)
	model:PivotTo(final)
	model.Parent = state.folder
	local value = Instance.new("NumberValue")
	value.Value = 0.05
	value.Changed:Connect(function(scale: number)
		if model.Parent then
			model:ScaleTo(math.max(0.05, scale))
			model:PivotTo(final)
		end
	end)
	task.delay(delay, function()
		local tween = TweenService:Create(value, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Value = 1})
		tween.Completed:Once(function()
			value:Destroy()
		end)
		tween:Play()
	end)
end

local function plazaCF(angle: number, r: number): CFrame
	local position = EventWorldData.spot(angle, r)
	local center = EventWorldData.CENTER
	local ground = V(position.X, PLAZA_TOP, position.Z)
	return CFrame.lookAt(ground, V(center.X, PLAZA_TOP, center.Z))
end

-- Billboard und Prompt am Event-Stand
local function standInfo(state: any, stand: Model, eggId: string?)
	local theme = EventWorldData.theme(state.id)
	local egg = eggId and PetEggData.get(eggId)
	local anchor = stand:FindFirstChild("InfoAnchor") :: BasePart?
	if anchor and egg then
		local board = Instance.new("BillboardGui")
		board.Name = "EventStandInfo"
		board.Size = UDim2.fromScale(9, 3.4)
		board.LightInfluence = 0
		board.MaxDistance = 90
		board.Parent = anchor
		local function label(name: string, text: string, y: number, h: number, color: Color3, font: Font, stroke: Color3)
			local t = Instance.new("TextLabel")
			t.Name = name
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, h)
			t.Position = UDim2.fromScale(0, y)
			t.FontFace = font
			t.TextScaled = true
			t.Text = text
			t.TextColor3 = color
			local s = Instance.new("UIStroke")
			s.Thickness = 3
			s.Color = stroke
			s.Parent = t
			t.Parent = board
			return t
		end
		local dark = Theme.darken(theme.color, 0.6)
		label("Title", L("EVENT-EI: ", "EVENT EGG: ") .. string.upper(Localization.t(egg.nameKey)), 0, 0.36, Theme.lighten(theme.color, 0.2), Theme.Font.Display, dark)
		local goal = label("Goal", "", 0.38, 0.32, rgb(255, 255, 255), Theme.Font.Bold, dark)
		label("Price", L("oder für ", "or ") .. Format.commas(egg.cost) .. " " .. (egg.currency == "candy" and "Candy" or "Gold") .. L(" im Pet-Laden", " in the pet shop"), 0.72, 0.26, rgb(255, 222, 120), Theme.Font.Bold, dark)
		state.goalLabel = goal
	end
	local promptAnchor = stand:FindFirstChild("PromptAnchor") :: BasePart?
	if promptAnchor and egg then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = L("Event-Ei ansehen", "View event egg")
		prompt.ObjectText = Localization.t(egg.nameKey)
		prompt.MaxActivationDistance = 11
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt:SetAttribute("Action", "open:PetShop:" .. eggId)
		prompt.Parent = promptAnchor
	end
end

-- Fortschritt (Sammel-Ziel fuer das Event-Ei) -----------------------------------------------------
local function progress(): (number, number, boolean)
	local hub = Store.data and Store.data.eventHub
	local theme = current and EventWorldData.theme(current.id)
	local goal = theme and theme.goal or 20
	local key = math.floor(Root:GetAttribute("EventEnds") or 0)
	if type(hub) ~= "table" or not current or hub.event ~= current.id or hub.key ~= key then
		return 0, goal, false
	end
	return hub.count or 0, goal, hub.claimed == true
end

local function refreshProgress()
	if not current then
		return
	end
	local count, goal, claimed = progress()
	local theme = EventWorldData.theme(current.id)
	if current.goalLabel then
		current.goalLabel.Text = claimed and L("✔ Geschenkt bekommen!", "✔ Claimed for free!") or string.format(L("Gratis ab %d %s: %d/%d", "Free at %d %s: %d/%d"), goal, T(theme, "pickups"), math.min(count, goal), goal)
	end
	if pill and pill.frame.Parent then
		pill.label.Text = claimed and string.format(L("%s %s gesammelt: %d  ·  Event-Ei erhalten ✔", "%s %s collected: %d  ·  Event egg received ✔"), theme.icon, T(theme, "pickups"), count)
			or string.format(L("%s Sammle %s: %d/%d  →  Event-Ei gratis", "%s Collect %s: %d/%d  →  free event egg"), theme.icon, T(theme, "pickups"), math.min(count, goal), goal)
		TweenService:Create(pill.fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {Size = UDim2.fromScale(claimed and 1 or math.clamp(count / goal, 0, 1), 1)}):Play()
	end
end

local function showPill(state: any)
	local hudGui = EventWorld.bannerHolder and EventWorld.bannerHolder.Parent
	local holder = (hudGui and hudGui:FindFirstChild("EventStack")) or EventWorld.bannerHolder
	if pill then
		pill.frame:Destroy()
		pill = nil
	end
	if not holder then
		return
	end
	local theme = EventWorldData.theme(state.id)
	local frame = Kit.glass({Name = "EventGoal", Size = UDim2.fromOffset(440, 40), LayoutOrder = 2, Parent = holder}, 14)
	frame.BackgroundTransparency = 0.12
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = theme.color
		stroke.Transparency = 0.1
		stroke.Thickness = 1.6
	end
	local track = Kit.new("Frame", {BackgroundColor3 = rgb(20, 18, 30), BackgroundTransparency = 0.45, Position = UDim2.new(0, 10, 1, -9), Size = UDim2.new(1, -20, 0, 5), Parent = frame})
	Kit.corner(track, 3)
	local fill = Kit.new("Frame", {BackgroundColor3 = theme.color, Size = UDim2.fromScale(0, 1), Parent = track})
	Kit.corner(fill, 3)
	local label = Kit.title({
		Text = "", TextSize = 16, FontFace = Theme.Font.Bold, TextColor3 = rgb(255, 255, 255), TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -20, 0, 26), Parent = frame,
	})
	local pop = Kit.new("UIScale", {Scale = 0.7, Parent = frame})
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	pill = {frame = frame, label = label, fill = fill, scale = pop}
	refreshProgress()
end

local function bumpPill()
	if pill and pill.scale.Parent then
		pill.scale.Scale = 1.08
		TweenService:Create(pill.scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	end
end

-- Umgebung je Event (Sternschnuppen, Goldstaub, Gluehwuermchen, Glut, Streusel) ---------------------
local function ambientArea(state: any, size: Vector3, position: Vector3): BasePart
	local area = PartKit.base(size, rgb(255, 255, 255))
	area.Name = "Ambient"
	area.Transparency = 1
	area.CFrame = CFrame.new(position)
	area.Parent = state.folder
	state.ambientFields = state.ambientFields or {}
	state.ambientFields[area] = position.Y - EventWorldData.CENTER.Y
	return area
end

local function buildAmbient(state: any, look: any)
	if not particlesOn() then
		return
	end
	local center = EventWorldData.CENTER
	if look.ambient == "stars" then
		-- Sternschnuppen: kleine Leuchtteile mit Schweif, die schraeg ueber den Himmel ziehen
		state.shooting = {}
		for _ = 1, 6 do
			local star = PartKit.base(V(0.7, 0.7, 0.7), rgb(255, 244, 200), "Neon")
			star.Name = "ShootingStar"
			star.Transparency = 1
			local a0 = Instance.new("Attachment")
			a0.Position = V(0, 0.45, 0)
			a0.Parent = star
			local a1 = Instance.new("Attachment")
			a1.Position = V(0, -0.45, 0)
			a1.Parent = star
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Lifetime = 0.45
			trail.FaceCamera = true
			trail.LightEmission = 1
			trail.Color = ColorSequence.new(rgb(255, 244, 200), rgb(150, 180, 255))
			trail.Transparency = NumberSequence.new(0.1, 1)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Enabled = false
			trail.Parent = star
			star.Parent = state.folder
			table.insert(state.shooting, {part = star, trail = trail, active = false})
		end
		state.nextShooting = os.clock() + 0.5
	elseif look.ambient == "gold" then
		local area = ambientArea(state, V(110, 1, 110), V(center.X, 34, center.Z))
		local e = Instance.new("ParticleEmitter")
		e.Texture = Theme.Star.Texture
		e.Color = ColorSequence.new(rgb(255, 230, 140), rgb(255, 196, 60))
		e.LightEmission = 0.8
		e.LightInfluence = 0
		e.Rate = 22
		e.Speed = NumberRange.new(2, 4)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Lifetime = NumberRange.new(6, 8)
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.2)})
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Parent = area
		state.nextCoins = os.clock() + 2
	elseif look.ambient == "fireflies" then
		local area = ambientArea(state, V(108, 6, 108), V(center.X, 7, center.Z))
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/forcefield_glow_main.dds"
		e.Color = ColorSequence.new(rgb(220, 255, 150), rgb(190, 255, 210))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Rate = 26
		e.Speed = NumberRange.new(0.4, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 0.6
		e.Lifetime = NumberRange.new(4, 6)
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.5), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 0)})
		e.Parent = area
		local high = ambientArea(state, V(120, 1, 120), V(center.X, 40, center.Z))
		local s = Instance.new("ParticleEmitter")
		s.Texture = Theme.Star.Texture
		s.Color = ColorSequence.new(rgb(220, 196, 255), rgb(170, 255, 190))
		s.LightEmission = 1
		s.LightInfluence = 0
		s.Rate = 12
		s.Speed = NumberRange.new(1.5, 3)
		s.EmissionDirection = Enum.NormalId.Bottom
		s.Lifetime = NumberRange.new(5, 7)
		s.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1)})
		s.Parent = high
	elseif look.ambient == "embers" then
		local area = ambientArea(state, V(110, 1, 110), V(center.X, 3.2, center.Z))
		local e = Instance.new("ParticleEmitter")
		e.Texture = Theme.Star.Texture
		e.Color = ColorSequence.new(rgb(255, 190, 90), rgb(255, 90, 40))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Rate = 30
		e.Speed = NumberRange.new(2, 5)
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(25, 25)
		e.Lifetime = NumberRange.new(3, 5)
		e.Acceleration = V(0, 1, 0)
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0)})
		e.Parent = area
	elseif look.ambient == "sprinkles" then
		local area = ambientArea(state, V(120, 1, 120), V(center.X, 46, center.Z))
		local e = Instance.new("ParticleEmitter")
		e.Texture = Theme.Star.Texture
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 120, 180)), ColorSequenceKeypoint.new(0.25, rgb(255, 226, 110)),
			ColorSequenceKeypoint.new(0.5, rgb(140, 230, 200)), ColorSequenceKeypoint.new(0.75, rgb(120, 200, 255)),
			ColorSequenceKeypoint.new(1, rgb(190, 150, 255)),
		})
		e.LightEmission = 0.5
		e.LightInfluence = 0
		e.Rate = 26
		e.Speed = NumberRange.new(9, 15)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(12, 12)
		e.Lifetime = NumberRange.new(3.5, 4.5)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-120, 120)
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.5)})
		e.Parent = area
	end
end

local function updateAmbient(state: any, now: number, dt: number)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local focus = root and root.Position or EventWorldData.CENTER
	if state.ambientFields and (not state.fieldFocus or (focus-state.fieldFocus).Magnitude > 12) then
		state.fieldFocus = focus
		for field, altitude in state.ambientFields do
			field.Position = V(focus.X, focus.Y - 2 + altitude, focus.Z)
		end
	end
	if state.shooting then
		if now >= (state.nextShooting or 0) then
			state.nextShooting = now + 0.35 + math.random() * 0.8
			for _, s in ipairs(state.shooting) do
				if not s.active then
					local angle = math.random() * TAU
					local dir = V(math.cos(angle), -0.5, math.sin(angle)).Unit
					local start = focus + V(math.random(-120, 120), 95 + math.random() * 40, math.random(-120, 120)) - V(dir.X, 0, dir.Z) * 60
					s.active = true
					s.position = start
					s.velocity = dir * (130 + math.random() * 50)
					s.age = 0
					s.life = 0.8 + math.random() * 0.4
					s.part.CFrame = CFrame.lookAt(start, start + dir) * CFrame.Angles(math.pi / 2, 0, 0)
					s.part.Transparency = 0
					s.trail.Enabled = true
					break
				end
			end
		end
		for _, s in ipairs(state.shooting) do
			if s.active then
				s.age += dt
				s.position += s.velocity * dt
				s.part.CFrame = CFrame.lookAt(s.position, s.position + s.velocity) * CFrame.Angles(math.pi / 2, 0, 0)
				if s.age >= s.life then
					s.active = false
					s.trail.Enabled = false
					s.part.Transparency = 1
				end
			end
		end
	end
	if state.nextCoins and now >= state.nextCoins and state.centerpiece and state.centerpiece.Parent then
		-- Goldrausch: die Schatztruhe wirft Muenzen auf den Platz
		state.nextCoins = now + 3.5 + math.random() * 2
		local origin = state.centerpiece:GetPivot().Position + V(0, 46, 0)
		for _ = 1, 6 do
			local coinPart = PartKit.base(V(0.18, 1.2, 1.2), rgb(255, 204, 70), "Foil")
			coinPart.Shape = Enum.PartType.Cylinder
			coinPart.CFrame = CFrame.new(origin)
			local angle = math.random() * TAU
			local speed = 10 + math.random() * 12
			Fx.toss(coinPart, V(math.cos(angle) * speed, 18 + math.random() * 12, math.sin(angle) * speed), 3.2, 30)
		end
		Sfx.play("jingle", 0.9 + math.random() * 0.2, 0.25)
	end
end

-- Sammel-Objekte -------------------------------------------------------------------------------------
local PICKUP_COLORS = {
	starfall = rgb(255, 226, 120), goldrush = rgb(255, 200, 60), luckymoon = rgb(196, 160, 255),
	turbohatch = rgb(255, 132, 50), candy = rgb(255, 120, 190),
}

local function removePickup(id: number, poof: boolean)
	local entry = pickups[id]
	if not entry then
		return
	end
	pickups[id] = nil
	if poof and entry.model.Parent then
		Fx.burst(entry.model:GetPivot().Position, PICKUP_COLORS[entry.event] or rgb(255, 255, 255), 6)
	end
	entry.model:Destroy()
end

local function clearPickups()
	for id in pairs(pickups) do
		removePickup(id, false)
	end
end

local function addPickup(info: any, fresh: boolean)
	if pickups[info.id] or not current or info.event ~= current.id or not Builder.has(info.event) then
		return
	end
	local model = Builder.pickup(info.event, info.id)
	local base = V(info.x, info.y, info.z)
	anchorAll(model)
	model:PivotTo(CFrame.new(base + V(0, fresh and 7 or 0, 0)))
	model.Parent = current.folder
	if not particlesOn() then
		setEmitters(model, false)
	end
	local timer = Instance.new("BillboardGui")
	timer.Name = "ExpiryTimer"
	timer.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	timer.Size = UDim2.fromOffset(42, 22)
	timer.StudsOffsetWorldSpace = V(0, 2.6, 0)
	timer.MaxDistance = 38
	timer.Enabled = false
	timer.Parent = model
	local seconds = Instance.new("TextLabel")
	seconds.Size = UDim2.fromScale(1, 1)
	seconds.BackgroundTransparency = 1
	seconds.TextColor3 = PICKUP_COLORS[info.event] or Color3.new(1, 1, 1)
	seconds.TextStrokeTransparency = 0.2
	seconds.Font = Enum.Font.GothamBold
	seconds.TextSize = 16
	seconds.Parent = timer
	pickups[info.id] = {
		timer = timer, seconds = seconds,
		model = model, base = base, event = info.event, born = os.clock(), life = info.life or EventWorldData.Pickup.LIFETIME,
		phase = math.random() * TAU, drop = fresh and 0 or 1, blink = false,
	}
	if fresh then
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - base).Magnitude < 60 then
			Sfx.play("pop", 1.5, 0.3)
		end
	end
end

local function updatePickups(now: number, dt: number)
	for id, entry in pairs(pickups) do
		local model = entry.model
		if not model.Parent then
			pickups[id] = nil
		else
			if entry.drop < 1 then
				entry.drop = math.min(1, entry.drop + dt / 0.45)
				if entry.drop >= 1 then
					Fx.ripple(entry.base - V(0, EventWorldData.Pickup.HEIGHT - 0.1, 0), PICKUP_COLORS[entry.event] or rgb(255, 255, 255), 6, 0.6)
				end
			end
			local fall = (1 - ease(entry.drop)) * 7
			local bob = math.sin(now * 2.4 + entry.phase) * 0.35
			model:PivotTo(CFrame.new(entry.base + V(0, fall + bob, 0)) * CFrame.Angles(0, now * 1.8 + entry.phase, 0))
			-- kurz vor dem Verschwinden blinken
			local left = entry.life - (now - entry.born)
			local remaining = math.max(0, math.ceil(left))
			if remaining <= 4 and remaining ~= entry.lastSecond then
				entry.lastSecond = remaining
				entry.timer.Enabled = remaining > 0
				entry.seconds.Text = tostring(remaining) .. " s"
			end
			local blink = left < 4 and math.floor(now * 6) % 2 == 0
			if blink ~= entry.blink then
				entry.blink = blink
				for _, part in ipairs(model:GetDescendants()) do
					if part:IsA("BasePart") then
						part.LocalTransparencyModifier = blink and 0.4 or 0
					end
				end
			end
		end
	end
end

local function collected(payload: any)
	local entry = pickups[payload.id]
	local position = entry and entry.model:GetPivot().Position or V(payload.x or 0, payload.y or 0, payload.z or 0)
	removePickup(payload.id, false)
	local color = PICKUP_COLORS[payload.event] or rgb(255, 255, 255)
	Fx.burst(position, color, 18)
	Fx.ripple(position - V(0, 2.2, 0), color, 9, 0.5)
	local count = payload.count or 0
	Sfx.play("chime", Sfx.note(math.min(count, 10)), 0.6)
	local text, textColor = nil, color
	if payload.egg then
		text, textColor = "🍀 Lucky Pet Egg!", rgb(170, 255, 150)
		Fx.starBurst(position + V(0, 2, 0), textColor, "Epic")
		Sfx.play("rare", 1.1, 0.7)
		if EventWorld.notify then
			EventWorld.notify(L("Glückstreffer! Ein Lucky Pet Egg liegt in deinem Pet-Inventar.", "Lucky find! A Lucky Pet Egg is now in your pet inventory."), "rare")
		end
	elseif payload.turbo then
		text = string.format("⚡ −%d s · %d %s", payload.turbo, payload.eggs or 1, (payload.eggs or 1) == 1 and "Ei" or "Eier")
	elseif payload.gold then
		text, textColor = "+" .. Format.commas(payload.gold) .. " Gold", rgb(255, 214, 80)
	elseif payload.candy then
		text = "+" .. Format.commas(payload.candy) .. " Candy"
	elseif payload.coins then
		text, textColor = "+" .. Format.short(payload.coins), rgb(255, 226, 90)
		Fx.coinBurst(position, 3)
	end
	if text then
		Fx.floatText(position + V(0, 1.5, 0), text, textColor, 30)
	end
	bumpPill()
end

local function goalReached(payload: any)
	local egg = PetEggData.get(payload.egg)
	local theme = EventWorldData.theme(payload.event)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Fx.starBurst(root.Position + V(0, 4, 0), theme and theme.color or rgb(255, 220, 120), "Legendary")
		Fx.confetti(root.Position + V(0, 3, 0), {rgb(255, 120, 180), rgb(255, 226, 110), rgb(140, 230, 200), rgb(120, 200, 255)}, 40)
	end
	Sfx.ui("claim")
	Sfx.play("rare", 1, 0.8)
	if egg and EventWorld.banner then
		EventWorld.banner(L("EVENT-EI GESCHENKT!", "FREE EVENT EGG!"), Localization.t(egg.nameKey) .. L(" liegt jetzt in deinem Pet-Inventar.", " is now in your pet inventory."), theme and theme.color or rgb(255, 220, 120), 6)
	end
	if egg and EventWorld.notify then
		EventWorld.notify(L("Du hast genug gesammelt: " .. Localization.t(egg.nameKey) .. " gehört dir! Öffne es im Pet-Menü.", "You collected enough: " .. Localization.t(egg.nameKey) .. " is yours! Open it in the pet menu."), "gold")
	end
	refreshProgress()
end

local function syncPickups()
	local gen = generation
	local response = Store.call("HubPickups")
	if gen ~= generation or type(response) ~= "table" or type(response.list) ~= "table" then
		return
	end
	for _, info in ipairs(response.list) do
		addPickup(info, false)
	end
end

-- Kamerafahrt beim Event-Start --------------------------------------------------------------------
local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function pathPoint(points: {Vector3}, u: number): Vector3
	local n = #points
	local scaled = math.clamp(u, 0, 1) * (n - 1)
	local i = math.min(math.floor(scaled) + 1, n - 1)
	local t = scaled - (i - 1)
	local p0 = points[math.max(1, i - 1)]
	local p1 = points[i]
	local p2 = points[i + 1]
	local p3 = points[math.min(n, i + 2)]
	return catmull(p0, p1, p2, p3, t)
end

local function titleCard(state: any): ScreenGui
	local theme = EventWorldData.theme(state.id)
	local def = EventData.get(state.id)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BreedADuckEventIntro"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	local function bar(top: boolean): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3 = rgb(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, top and 0 or 1)
		f.Position = UDim2.fromScale(0, top and 0 or 1)
		f.Size = UDim2.fromScale(1, 0)
		f.Parent = gui
		TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Quint), {Size = UDim2.fromScale(1, 0.1)}):Play()
		return f
	end
	bar(true)
	bar(false)
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0.13)
	title.Size = UDim2.fromScale(0.8, 0.09)
	title.FontFace = Theme.Font.Display
	title.TextScaled = true
	title.Text = string.upper(T(theme, "world"))
	title.TextColor3 = Theme.lighten(theme.color, 0.25)
	title.TextTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Theme.darken(theme.color, 0.65)
	stroke.Transparency = 1
	stroke.Parent = title
	title.Parent = gui
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, 0.225)
	sub.Size = UDim2.fromScale(0.7, 0.045)
	sub.FontFace = Theme.Font.Bold
	sub.TextScaled = true
	sub.Text = (def and def.name or "") .. " · " .. T(theme, "hint")
	sub.TextColor3 = rgb(255, 255, 255)
	sub.TextTransparency = 1
	local subStroke = Instance.new("UIStroke")
	subStroke.Thickness = 2
	subStroke.Color = rgb(20, 18, 30)
	subStroke.Transparency = 1
	subStroke.Parent = sub
	sub.Parent = gui
	local skip = Instance.new("TextLabel")
	skip.BackgroundTransparency = 1
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -24, 1, -18)
	skip.Size = UDim2.fromOffset(260, 22)
	skip.FontFace = Theme.Font.Bold
	skip.TextSize = 16
	skip.TextXAlignment = Enum.TextXAlignment.Right
	skip.Text = L("Tippen oder Taste = überspringen", "Tap or press any key to skip")
	skip.TextColor3 = rgb(220, 220, 230)
	skip.TextTransparency = 1
	skip.Parent = gui
	local info = TweenInfo.new(0.7, Enum.EasingStyle.Sine)
	task.delay(0.4, function()
		TweenService:Create(title, info, {TextTransparency = 0}):Play()
		TweenService:Create(stroke, info, {Transparency = 0}):Play()
		TweenService:Create(sub, info, {TextTransparency = 0}):Play()
		TweenService:Create(subStroke, info, {Transparency = 0.2}):Play()
		TweenService:Create(skip, info, {TextTransparency = 0.3}):Play()
	end)
	return gui
end

local function closeCard(gui: ScreenGui)
	for _, child in ipairs(gui:GetChildren()) do
		if child:IsA("Frame") then
			TweenService:Create(child, TweenInfo.new(0.5, Enum.EasingStyle.Quint), {Size = UDim2.fromScale(1, 0)}):Play()
		elseif child:IsA("TextLabel") then
			TweenService:Create(child, TweenInfo.new(0.4), {TextTransparency = 1}):Play()
			local stroke = child:FindFirstChildOfClass("UIStroke")
			if stroke then
				TweenService:Create(stroke, TweenInfo.new(0.4), {Transparency = 1}):Play()
			end
		end
	end
	task.delay(0.6, function()
		gui:Destroy()
	end)
end

local flying = false
local function flyBy(state: any)
	if flying or not state.alive or generation ~= state.gen then
		return
	end
	local camera = workspace.CurrentCamera
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or camera.CameraType ~= Enum.CameraType.Custom or (EventWorld.isBusy and EventWorld.isBusy()) then
		return
	end
	flying = true
	-- HUD ausblenden, solange die Kamera fliegt: nur die Titelkarte ist zu sehen
	local hud = EventWorld.bannerHolder and EventWorld.bannerHolder:FindFirstAncestorOfClass("ScreenGui")
	local hidHud = hud ~= nil and hud.Enabled
	if hud and hidHud then
		hud.Enabled = false
	end
	local aborted = false
	local startCF = camera.CFrame
	local offset = startCF.Position - root.Position
	local startLook = startCF.Position + startCF.LookVector * 30
	local center = EventWorldData.CENTER
	local target = V(center.X, 24, center.Z)
	local a0 = math.atan2(startCF.Position.Z - center.Z, startCF.Position.X - center.X)
	local function orbit(angle: number, radius: number, height: number): Vector3
		return V(center.X + math.cos(angle) * radius, height, center.Z + math.sin(angle) * radius)
	end
	local points = {
		startCF.Position,
		orbit(a0 + 0.25, 110, 82),
		orbit(a0 + 1.05, 92, 62),
		orbit(a0 + 1.85, 78, 44),
		startCF.Position, -- wird laufend auf die Kamera hinter der Spielfigur gesetzt
	}
	local looks = {startLook, target, target, target, startLook}
	local card = titleCard(state)
	camera.CameraType = Enum.CameraType.Scriptable
	local duration = 7
	local started = os.clock()
	local skipAt: number? = nil
	local input = UserInputService.InputBegan:Connect(function(object: InputObject)
		local kind = object.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.Gamepad1 then
			skipAt = skipAt or os.clock()
		end
	end)
	Sfx.play("sparkle", 0.8, 0.6)
	local skipFrom: CFrame? = nil
	while state.alive and generation == state.gen do
		if workspace:FindFirstChild("HatchScene") then
			-- eine Schlupf-Szene hat die Kamera uebernommen: sofort raus, ohne die Kamera anzufassen
			aborted = true
			break
		end
		local now = os.clock()
		local liveRoot = character and character.Parent and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local back = liveRoot and (liveRoot.Position + offset) or startCF.Position
		local backLook = liveRoot and (liveRoot.Position + offset + startCF.LookVector * 30) or startLook
		points[5] = back
		looks[5] = backLook
		if skipAt then
			-- Ueberspringen: sanft in 0,45 s zurueck hinter die Spielfigur
			skipFrom = skipFrom or camera.CFrame
			local t = math.clamp((now - skipAt) / 0.45, 0, 1)
			local goal = CFrame.lookAt(back, backLook)
			camera.CFrame = (skipFrom :: CFrame):Lerp(goal, ease(t))
			if t >= 1 then
				break
			end
		else
			local t = (now - started) / duration
			if t >= 1 then
				break
			end
			local u = ease(t)
			local position = pathPoint(points, u)
			local look = pathPoint(looks, u)
			camera.CFrame = CFrame.lookAt(position, look)
		end
		RunService.RenderStepped:Wait()
	end
	input:Disconnect()
	if not aborted then
		camera.CameraType = Enum.CameraType.Custom
	end
	closeCard(card)
	-- HUD zurueck (laeuft gerade eine Schlupf-Szene, blendet die es am Ende selbst wieder ein)
	if hud and hidHud and hud.Parent and not workspace:FindFirstChild("HatchScene") then
		hud.Enabled = true
	end
	flying = false
end

-- Aufbau und Abbau --------------------------------------------------------------------------------
local function animate(state: any, dt: number)
	local now = os.clock()
	for _, entry in ipairs(state.anims) do
		local rootModel = entry.root
		if rootModel.Parent and entry.target.Parent then
			local cf = rootModel:GetPivot() * entry.rel
			local orbit = entry.orbit
			if orbit then
				local angle = now * orbit[2] + orbit[3]
				if entry.flight then
					local radius = orbit[1]
					local offset = V(math.sin(angle)*radius, math.sin(angle*2+orbit[3])*2.4, -math.cos(angle)*radius*0.74)
					cf = cf * CFrame.new(offset) * CFrame.Angles(0, -angle, math.rad(13)*math.sin(angle))
				else
					cf = cf * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -orbit[1])
				end
			end
			local bob = entry.bob
			if bob then
				cf = cf * CFrame.new(0, math.sin(now * bob[2] + bob[3]) * bob[1], 0)
			end
			local spin = entry.spin
			if spin then
				cf = cf * CFrame.fromAxisAngle(spin.Unit, spin.Magnitude * now)
			end
			if entry.target:IsA("Model") then
				(entry.target :: Model):PivotTo(cf)
			else
				(entry.target :: BasePart).CFrame = cf
			end
		end
	end
	updatePickups(now, dt)
	updateAmbient(state, now, dt)
end

local function build(state: any, live: boolean)
	local id = state.id
	local delayScale = live and 1 or 0.15
	-- Wahrzeichen ueber dem Brunnen: schwebt von oben herab
	local centerpiece, anims = Builder.centerpiece(id)
	anchorAll(centerpiece)
	local final = CFrame.new(0, GROUND, 0)
	addAnims(state, centerpiece, anims)
	state.centerpiece = centerpiece
	centerpiece:PivotTo(final * CFrame.new(0, live and 80 or 0, 0))
	centerpiece.Parent = state.folder
	if live then
		local value = Instance.new("NumberValue")
		value.Changed:Connect(function(t: number)
			if centerpiece.Parent then
				centerpiece:PivotTo(final * CFrame.new(0, 80 * (1 - t), 0))
			end
		end)
		task.delay(1.2, function()
			local tween = TweenService:Create(value, TweenInfo.new(2.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Value = 1})
			tween.Completed:Once(function()
				value:Destroy()
				if state.alive then
					Fx.shockwave(V(0, 44, 0), EventWorldData.theme(id).color)
					Sfx.play("sparkle", 0.7, 0.8)
				end
			end)
			tween:Play()
		end)
	end
	task.wait()
	if not state.alive then
		return
	end
	-- Beete werden zu Event-Beeten
	for index, bed in ipairs(state.found.flowerbeds) do
		local cf, size = bed:GetBoundingBox()
		local base = CFrame.new(cf.X, cf.Y - size.Y / 2, cf.Z) * (cf - cf.Position)
		local planter = Builder.planter(id, index)
		anchorAll(planter)
		pop(state, planter, base, (0.6 + index * 0.18) * delayScale)
		task.delay((0.6 + index * 0.18) * delayScale, function()
			if state.alive and generation == state.gen then
				for _, part in ipairs(bed:GetDescendants()) do
					if part:IsA("BasePart") then
						part.LocalTransparencyModifier = 1
					end
				end
				table.insert(state.hidden, bed)
			end
		end)
		task.wait()
		if not state.alive then
			return
		end
	end
	-- drei Bauten wachsen aus dem Boden
	for index, spot in ipairs(EventWorldData.Landmarks) do
		local model, landmarkAnims = Builder.landmark(id, index)
		anchorAll(model)
		addAnims(state, model, landmarkAnims)
		local _, size = model:GetBoundingBox()
		rise(state, model, plazaCF(spot.angle, spot.r), size.Y + 1, 1.3, (1.6 + index * 0.45) * delayScale)
		task.wait()
		if not state.alive then
			return
		end
	end
	-- Event-Stand mit dem Event-Ei
	local eggId = PetEggData.EventEggs[id]
	local eggDef = eggId and PetEggData.get(eggId)
	local eggModel: Model? = nil
	if eggDef then
		local built = EggBuilder.build(eggDef, {scale = 1.8, icon = true})
		eggModel = built.model
	end
	local stand, standAnims = Builder.stand(id, eggModel)
	anchorAll(stand)
	addAnims(state, stand, standAnims)
	local spot = EventWorldData.Stand
	rise(state, stand, plazaCF(spot.angle, spot.r), 19, 1.2, 1.2 * delayScale)
	standInfo(state, stand, eggId)
	refreshProgress()
	task.wait()
	if not state.alive then
		return
	end
	-- kleine Gelaende-Stuecke auf der Wiese rund um den Platz
	local rng = Random.new(#id * 97 + 11)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local island = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Island")
	local groundFolder = island and island:FindFirstChild("Ground")
	if groundFolder then
		params.FilterDescendantsInstances = {groundFolder}
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = {groundFolder, state.folder}
		local placed = 0
		for _ = 1, 90 do
			if placed >= 26 then
				break
			end
			local angle = rng:NextNumber(0, TAU)
			local radius = rng:NextNumber(68, 118)
			local x = EventWorldData.CENTER.X + math.cos(angle) * radius
			local z = EventWorldData.CENTER.Z + math.sin(angle) * radius
			if math.abs(z) < 58 and math.abs(x) < 132 then
				local hit = workspace:Raycast(V(x, 40, z), V(0, -60, 0), params)
				if hit and hit.Position.Y > 1 and hit.Position.Y < 3 then
					local blocked = workspace:GetPartBoundsInBox(CFrame.new(hit.Position + V(0, 3, 0)), V(5, 5, 5), overlap)
					if #blocked == 0 then
						local piece = Builder.scatter(id, rng)
						anchorAll(piece)
						if not particlesOn() then
							setEmitters(piece, false)
						end
						pop(state, piece, CFrame.new(hit.Position) * CFrame.Angles(0, rng:NextNumber(0, TAU), 0), (2.2 + placed * 0.06) * delayScale)
						placed += 1
					end
				end
			end
		end
	end
	if not particlesOn() then
		setEmitters(state.folder, false)
	end
	buildAmbient(state, LOOKS[id])
end

local function stop(fast: boolean?)
	local state = current
	if not state then
		return
	end
	current = nil
	generation += 1
	local gen = generation
	state.alive = false
	if state.connection then
		state.connection:Disconnect()
	end
	clearPickups()
	if pill then
		local old = pill
		pill = nil
		TweenService:Create(old.scale, TweenInfo.new(0.25), {Scale = 0.6}):Play()
		task.delay(0.26, function()
			old.frame:Destroy()
		end)
	end
	local duration = fast and 0.4 or 2.4
	IslandColors.set(nil)
	restoreAll(duration, gen)
	for _, bed in ipairs(state.hidden) do
		for _, part in ipairs(bed:GetDescendants()) do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 0
			end
		end
	end
	for _, lamp in ipairs(state.lights) do
		local fade = TweenService:Create(lamp, TweenInfo.new(duration), {Brightness = 0})
		fade.Completed:Once(function()
			lamp:Destroy()
		end)
		fade:Play()
	end
	if not fast then
		LightMood.set(nil, 3)
		Sfx.setEventMusic(nil)
	end
	-- Bauten versinken, Wahrzeichen steigt auf und verschwindet
	local folder = state.folder
	if folder then
		setEmitters(folder, false)
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") then
				local from = child:GetPivot()
				local _, size = child:GetBoundingBox()
				local lift = child == state.centerpiece and 90 or -(size.Y + 2)
				local value = Instance.new("NumberValue")
				value.Changed:Connect(function(t: number)
					if child.Parent then
						child:PivotTo(from * CFrame.new(0, lift * t, 0))
					end
				end)
				TweenService:Create(value, TweenInfo.new(fast and 0.3 or 1.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Value = 1}):Play()
			end
		end
		task.delay(fast and 0.4 or 1.6, function()
			folder:Destroy()
		end)
	end
end

local function start(id: string, live: boolean, cinematic: boolean?)
	if current and current.id == id then
		return
	end
	if current then
		stop(true)
	end
	local look = LOOKS[id]
	local found = findHub()
	if not look or not found or not Builder.has(id) or not EventWorldData.theme(id) then
		return
	end
	generation += 1
	local folder = Instance.new("Folder")
	folder.Name = "BreedADuckEventWorld"
	folder.Parent = workspace
	local state = {
		id = id, gen = generation, alive = true, folder = folder, found = found,
		anims = {}, hidden = {}, lights = {}, centerpiece = nil, goalLabel = nil,
	}
	current = state
	LightMood.set(MOODS[id], live and 3.2 or 0.6)
	Sfx.setEventMusic(look.music)
	IslandColors.set(look)
	paintHub(state, look, live and 2.6 or 0.5)
	showPill(state)
	state.connection = RunService.RenderStepped:Connect(function(dt: number)
		animate(state, dt)
	end)
	task.spawn(function()
		build(state, live)
		if state.alive then
			syncPickups()
		end
	end)
	if live and not cinematic then
		task.delay(0.3, flyBy, state)
	end
end

-- Oeffentlich ------------------------------------------------------------------------------------
function EventWorld.active(): string?
	return current and current.id or nil
end

function EventWorld.isFlying(): boolean
	return flying or MoonDuel.isPlaying()
end

-- Queue only a newly starting starfall event; late joiners see the hub immediately.
local pendingDuel: any = nil
local function update(live: boolean)
	local id = EventData.active()
	if pendingDuel and pendingDuel.id ~= id then
		pendingDuel.cancelled = true
		pendingDuel = nil
		MoonDuel.abort()
	end
	if id == "starfall" and live and not (current and current.id == id) then
		if pendingDuel then return end
		local request = {id = id, cancelled = false}
		pendingDuel = request
		task.spawn(function()
			local deadline = os.clock() + 12
			while not request.cancelled and EventData.active() == id and not MoonDuel.canPlay(EventWorld.isBusy) and os.clock() < deadline do
				task.wait(0.2)
			end
			if not request.cancelled and EventData.active() == id then
				if MoonDuel.canPlay(EventWorld.isBusy) then
					MoonDuel.play(function()
						if not request.cancelled and EventData.active() == id then start(id, true, true) end
					end)
				else
					start(id, false)
				end
			end
			if pendingDuel == request then pendingDuel = nil end
		end)
	elseif id and LOOKS[id] then
		start(id, live)
	elseif current then
		stop(false)
	end
end

function EventWorld.init()
	Remotes.Fx.OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "hubPickup" and type(payload) == "table" then
			if payload.op == "add" then
				addPickup(payload, true)
			elseif payload.op == "got" then
				collected(payload)
			elseif payload.op == "del" then
				removePickup(payload.id, true)
			elseif payload.op == "clear" then
				clearPickups()
			end
		elseif kind == "hubGoal" and type(payload) == "table" then
			goalReached(payload)
		end
	end)
	Store.on("eventHub", refreshProgress)
	-- Event-Wechsel kommen ueber die Attribute am BreedADuck-Ordner
	local pending = false
	local function changed()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			update(true)
		end)
	end
	Root:GetAttributeChangedSignal("Event"):Connect(changed)
	Root:GetAttributeChangedSignal("EventEnds"):Connect(changed)
	task.spawn(function()
		-- Beim Beitritt mitten im Event: Welt sofort da, ohne Kamerafahrt
		task.wait(1)
		update(false)
		-- Sicherheitsnetz: Ende nach Ablauf der Zeit, auch ohne Attribut-Aenderung
		while true do
			task.wait(1)
			local id = EventData.active()
			if (current and current.id) ~= (id and LOOKS[id] and id or nil) then
				update(true)
			end
		end
	end)
end

return EventWorld
