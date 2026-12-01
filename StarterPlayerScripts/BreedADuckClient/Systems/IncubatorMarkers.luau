-- "Hier ausbrueten"-Markierungen auf dem eigenen Hof: Ist ein Brutplatz frei und liegt ein Ei
-- im Inventar, leuchten in der Naehe des Spielers freie Stellen auf. Ein Klick (oder E bzw.
-- Antippen) legt das Ei dort ab. Frei platzieren geht weiterhin ueber das Eier-Inventar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local EggData = require(Root.Shared.EggData)
local Formulas = require(Root.Shared.Formulas)
local Theme = require(Root.Shared.Theme)
local PartKit = require(Root.Build.PartKit)
local EggBuilder = require(Root.Build.EggBuilder)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)
local PlotView = require(script.Parent.PlotView)
local Placement = require(script.Parent.Placement)

local IncubatorMarkers = {}

local LocalPlayer = Players.LocalPlayer
local MAX_MARKERS = 3
local SPOT_RADIUS = 2.6 -- etwas mehr Platz als der Server verlangt (1.6), damit nichts ueberlappt
local SPACING = 7
local MINT = Color3.fromRGB(90, 230, 150)

local markers: {any} = {}
local folder: Folder? = nil
local animConnection: RBXScriptConnection? = nil
local computedAt: Vector3? = nil
local busy = false

local function count(map: any): number
	local total = 0
	for _ in pairs(map or {}) do
		total += 1
	end
	return total
end

-- Welches Ei kommt auf die Markierung? Das, von dem der Spieler am meisten hat
local function pickEgg(): (string?, number)
	local bestId, bestCount = nil, 0
	for _, id in ipairs(EggData.InventoryOrder) do
		local amount = (Store.data.hatchEggs or {})[id] or 0
		if amount > bestCount then
			bestId, bestCount = id, amount
		end
	end
	return bestId, bestCount
end

local function clear()
	for _, marker in ipairs(markers) do
		marker.model:Destroy()
	end
	markers = {}
	computedAt = nil
	if animConnection then
		animConnection:Disconnect()
		animConnection = nil
	end
end

local function place(marker: any)
	if busy or not marker.eggId then
		return
	end
	busy = true
	Sfx.ui("press")
	local response = Store.call("PlaceEgg", marker.eggId, marker.x, marker.z)
	busy = false
	if response and response.ok then
		Sfx.play("pop", 1.1, 0.8)
		clear()
	end
end

local function buildMarker(view: any, x: number, z: number, eggId: string, amount: number): any
	local def = EggData.hatch(eggId)
	local model = Instance.new("Model")
	model.Name = "HatchSpot"
	local base = view.cf * CFrame.new(x, 0, z)
	local ring = PartKit.round(model, 0.12, 5.2, base * CFrame.new(0, 0.08, 0), MINT, {material = "Neon"})
	ring.Transparency = 0.35
	ring.CanQuery = true
	local disc = PartKit.round(model, 0.1, 4.4, base * CFrame.new(0, 0.1, 0), Color3.new(1, 1, 1), {material = "Neon"})
	disc.Transparency = 0.82
	disc.CanQuery = true
	local egg = EggBuilder.build(def, {scale = 1.1, icon = true})
	for _, part in ipairs(egg.model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Transparency = math.max(part.Transparency, 0.45)
		end
	end
	egg.model:PivotTo(base * CFrame.new(0, 1.2, 0))
	egg.model.Parent = model

	local anchor = PartKit.base(Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
	anchor.Transparency = 1
	anchor.CFrame = base * CFrame.new(0, 1.5, 0)
	anchor.Parent = model
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ei ausbrüten"
	prompt.ObjectText = def.name .. " (x" .. amount .. ")"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = anchor
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 80
	click.Parent = disc

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Adornee = anchor
	gui.Parent = model
	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Theme.UI.Glass
	pill.BackgroundTransparency = 0.15
	pill.Parent = gui
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = MINT
	stroke.Thickness = 2
	stroke.Parent = pill
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 24)
	title.Position = UDim2.fromOffset(0, 2)
	title.FontFace = Theme.Font.Display
	title.TextSize = 18
	title.TextColor3 = MINT
	title.Text = "+ Hier ausbrüten"
	title.Parent = pill
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Size = UDim2.new(1, 0, 0, 16)
	sub.Position = UDim2.fromOffset(0, 24)
	sub.FontFace = Theme.Font.Bold
	sub.TextSize = 13
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.Text = def.name .. "  ·  x" .. amount
	sub.Parent = pill

	local marker = {model = model, x = x, z = z, eggId = eggId, ring = ring, egg = egg.model, base = base, phase = math.random() * 6}
	prompt.Triggered:Connect(function()
		place(marker)
	end)
	click.MouseClick:Connect(function()
		place(marker)
	end)
	model.Parent = folder
	return marker
end

-- Freie Stellen nahe beim Spieler (nicht direkt unter ihm), mit Abstand zueinander
local function findSpots(view: any, near: Vector3, wanted: number): {Vector2}
	local list = {}
	local limit = view.half - 2 - SPOT_RADIUS
	local step = 2.5
	local x = -limit
	while x <= limit do
		local z = -limit
		while z <= limit do
			local d = (x - near.X) ^ 2 + (z - near.Z) ^ 2
			if d > 16 and Placement.isValid(view, x, z, SPOT_RADIUS) then
				table.insert(list, {x = x, z = z, d = d})
			end
			z += step
		end
		x += step
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local chosen = {}
	for _, spot in ipairs(list) do
		local free = true
		for _, other in ipairs(chosen) do
			if (spot.x - other.X) ^ 2 + (spot.z - other.Y) ^ 2 < SPACING * SPACING then
				free = false
				break
			end
		end
		if free then
			table.insert(chosen, Vector2.new(spot.x, spot.z))
			if #chosen >= wanted then
				break
			end
		end
	end
	return chosen
end

local function animate()
	local now = os.clock()
	for _, marker in ipairs(markers) do
		local pulse = (math.sin(now * 3 + marker.phase) + 1) / 2
		marker.ring.Transparency = 0.2 + pulse * 0.45
		marker.egg:PivotTo(marker.base * CFrame.new(0, 1.25 + math.sin(now * 2 + marker.phase) * 0.25, 0) * CFrame.Angles(0, now * 0.8, 0))
	end
end

local function refresh()
	local view = PlotView.mine()
	local data = Store.data
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not view or not data or not root or Placement.isActive() or data.settings and data.settings.hatchSpots == false then
		clear()
		return
	end
	local near = view.cf:PointToObjectSpace(root.Position)
	local onPlot = math.abs(near.X) < view.half + 12 and math.abs(near.Z) < view.half + 12
	local free = Formulas.hatchSlots(data) - count(data.incubating)
	local eggId, amount = pickEgg()
	if not onPlot or free <= 0 or not eggId then
		clear()
		return
	end
	local wanted = math.min(free, MAX_MARKERS)
	-- Bestehende Markierungen behalten, solange sie gueltig sind und der Spieler nicht weit weg ist
	local stale = #markers ~= wanted or computedAt == nil or (computedAt - near).Magnitude > 22
	if not stale then
		for _, marker in ipairs(markers) do
			if marker.eggId ~= eggId or not Placement.isValid(view, marker.x, marker.z, SPOT_RADIUS) then
				stale = true
				break
			end
		end
	end
	if not stale then
		return
	end
	clear()
	for _, spot in ipairs(findSpots(view, near, wanted)) do
		table.insert(markers, buildMarker(view, spot.X, spot.Y, eggId, amount))
	end
	computedAt = near
	if #markers > 0 and not animConnection then
		animConnection = RunService.RenderStepped:Connect(animate)
	end
end

function IncubatorMarkers.init()
	local f = Instance.new("Folder")
	f.Name = "BreedADuckHatchSpots"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[HatchSpots] " .. tostring(err))
			end
			task.wait(0.6)
		end
	end)
end

return IncubatorMarkers
