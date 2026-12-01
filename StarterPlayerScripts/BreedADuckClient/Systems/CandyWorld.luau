-- Candy-Event in der Welt (nur Optik im Client): Candy-Deko am eigenen Hof, bunter Zucker-Glitzer
-- ueber dem Hof und drehende Candy-Pickups (Tag "BreedCandy"). Den Marktplatz ("Zuckerland"),
-- das Licht und die Event-Musik baut Systems.EventWorld wie bei allen anderen Events.
-- Ob das Event laeuft, kommt vom Server (Attribut "Event" am BreedADuck-Ordner).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local EventData = require(Shared.EventData)
local CandyData = require(Shared.CandyData)
local Theme = require(Shared.Theme)
local PartKit = require(Root.Build.PartKit)
local DecorBuilder = require(Root.Build.DecorBuilder)

local Sfx = require(script.Parent.Sfx)

local CandyWorld = {}

local LocalPlayer = Players.LocalPlayer
local PLOT_SCALE = 1.1

-- Ecken des eigenen Hofs (knapp ausserhalb, in Hof-Koordinaten als Anteil der halben Breite)
local PLOT_SPOTS = {
	{id = "candycane", x = 1, z = 1},
	{id = "lollipop", x = -1, z = 1},
	{id = "lollipop", x = 1, z = -1},
	{id = "candycane", x = -1, z = -1},
}
local SPRINKLES = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 180)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 226, 110)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(140, 230, 200)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(120, 200, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 150, 255)),
})

local folder: Folder? = nil
local running = false
local pickups: {[Instance]: {base: CFrame, phase: number}} = {}

local function isActive(): boolean
	return EventData.active() == CandyData.EVENT_ID
end

local function groundAt(x: number, z: number): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: {Instance} = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	if folder then
		table.insert(ignore, folder)
	end
	local drops = workspace:FindFirstChild("CandyDrops")
	if drops then
		table.insert(ignore, drops)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(x, 160, z), Vector3.new(0, -400, 0), params)
	return hit and hit.Position or nil
end

-- Deko waechst mit einem kleinen Hopser aus dem Boden
local function popIn(model: Model, scale: number, delay: number)
	model:ScaleTo(0.05)
	local value = Instance.new("NumberValue")
	value.Value = 0.05
	value.Changed:Connect(function(current: number)
		if model.Parent then
			model:ScaleTo(math.max(0.05, current))
		end
	end)
	task.delay(delay, function()
		local tween = TweenService:Create(value, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Value = scale})
		tween.Completed:Once(function()
			value:Destroy()
		end)
		tween:Play()
	end)
end

local function placeDecor(id: string, position: Vector3, facing: Vector3, scale: number, delay: number)
	local model = DecorBuilder.item(id)
	if not model or not folder then
		return
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local look = Vector3.new(facing.X, position.Y, facing.Z)
	if (look - position).Magnitude < 0.1 then
		look = position + Vector3.new(0, 0, -1)
	end
	model:PivotTo(CFrame.lookAt(position, look))
	model.Parent = folder
	popIn(model, scale, delay)
end

local function sprinkleRain(center: Vector3, size: number): BasePart
	local area = PartKit.base(Vector3.new(size, 1, size), Color3.new(1, 1, 1))
	area.Name = "CandySprinkles"
	area.Transparency = 1
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	area.Anchored = true
	area.CFrame = CFrame.new(center + Vector3.new(0, 45, 0))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = Theme.Star.Texture
	emitter.Color = SPRINKLES
	emitter.LightEmission = 0.5
	emitter.Rate = math.clamp(size * 0.22, 10, 30)
	emitter.Speed = NumberRange.new(9, 15)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(12, 12)
	emitter.Lifetime = NumberRange.new(3.5, 4.5)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	emitter.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.5)})
	emitter.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1)})
	emitter.Parent = area
	area.Parent = folder
	return area
end

local function start()
	if running then
		return
	end
	running = true
	local holder = Instance.new("Folder")
	holder.Name = "CandyEventWorld"
	holder.Parent = workspace
	folder = holder

	-- Eigener Hof
	local index = LocalPlayer:GetAttribute("PlotIndex")
	local plot = index and workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("Plot" .. tostring(index))
	local cf = plot and plot:GetAttribute("PlotCFrame")
	if typeof(cf) == "CFrame" then
		local half = (plot :: Instance):GetAttribute("Half") or 24
		for order, spot in ipairs(PLOT_SPOTS) do
			local point = cf * Vector3.new(spot.x * (half + 4), 0, spot.z * (half + 4))
			local ground = groundAt(point.X, point.Z)
			if ground and math.abs(ground.Y - cf.Position.Y) < 8 then
				placeDecor(spot.id, ground, cf.Position, PLOT_SCALE, 0.4 + order * 0.15)
			end
		end
		sprinkleRain(cf.Position, half * 2 + 10)
	end
end

local function stop()
	if not running then
		return
	end
	running = false
	local old = folder
	folder = nil
	if not old then
		return
	end
	for _, child in ipairs(old:GetChildren()) do
		local emitter = child:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter.Enabled = false
		end
		if child:IsA("Model") then
			local value = Instance.new("NumberValue")
			value.Value = child:GetScale()
			value.Changed:Connect(function(current: number)
				if child.Parent then
					child:ScaleTo(math.max(0.05, current))
				end
			end)
			TweenService:Create(value, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Value = 0.05}):Play()
		end
	end
	task.delay(5, function()
		old:Destroy()
	end)
end

-- Candy zum Aufheben dreht sich und wippt (der Server setzt nur die Position)
local function trackPickup(model: Instance)
	if model:IsA("Model") and not pickups[model] then
		pickups[model] = {base = model:GetPivot(), phase = math.random() * math.pi * 2}
	end
end

function CandyWorld.init()
	CollectionService:GetInstanceAddedSignal("BreedCandy"):Connect(trackPickup)
	CollectionService:GetInstanceRemovedSignal("BreedCandy"):Connect(function(model: Instance)
		pickups[model] = nil
	end)
	for _, model in ipairs(CollectionService:GetTagged("BreedCandy")) do
		trackPickup(model)
	end
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for model, info in pairs(pickups) do
			if model.Parent then
				(model :: Model):PivotTo(info.base * CFrame.new(0, math.sin(t * 2.6 + info.phase) * 0.35, 0) * CFrame.Angles(0, t * 1.9 + info.phase, math.rad(12)))
			else
				pickups[model] = nil
			end
		end
	end)

	local function update()
		if isActive() then
			start()
		else
			stop()
		end
	end
	Root:GetAttributeChangedSignal("Event"):Connect(update)
	Root:GetAttributeChangedSignal("EventEnds"):Connect(update)
	-- Sicherheitsnetz: Event-Ende nach Ablauf der Zeit, auch ohne Attribut-Aenderung
	task.spawn(function()
		while true do
			task.wait(1)
			if running ~= isActive() then
				update()
			end
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("PlotIndex"):Connect(function()
		if running then
			stop()
			task.wait(0.6)
			update()
		end
	end)
	update()
end

CandyWorld.isActive = isActive

return CandyWorld
