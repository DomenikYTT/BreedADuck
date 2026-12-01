-- Platzieren von Eiern und Deko auf dem eigenen Grundstueck.
-- PC: Maus bewegt die Vorschau, Klick platziert. Handy: Tippen setzt die Vorschau, Knopf bestaetigt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Config = require(Root.Shared.Config)
local DecorData = require(Root.Shared.DecorData)
local EggData = require(Root.Shared.EggData)
local EggBuilder = require(Root.Build.EggBuilder)
local DecorBuilder = require(Root.Build.DecorBuilder)
local PartKit = require(Root.Build.PartKit)
local IncubatorBuilder = require(Root.Build.IncubatorBuilder)
local IncubatorData = require(Root.Shared.IncubatorData)

local Store = require(script.Parent.Store)
local PlotView = require(script.Parent.PlotView)

local Placement = {}
-- Wird von der UI gesetzt: zeigt oder versteckt die Bedienleiste
Placement.onChanged = nil :: ((any) -> ())?
Placement.closePanels = nil :: (() -> ())?

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local VALID = Color3.fromRGB(90, 230, 120)
local INVALID = Color3.fromRGB(240, 70, 70)
local EGG_RADIUS = 1.6

local active: any = nil
local connections: {RBXScriptConnection} = {}

local function disconnect()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	connections = {}
end

-- Vorabpruefung auf dem Client. Die endgueltige Entscheidung trifft der Server.
local function isValid(view: any, x: number, z: number, radius: number): boolean
	local limit = view.half - 2 - radius
	if math.abs(x) > limit or math.abs(z) > limit then
		return false
	end
	local function near(px: number, pz: number, gap: number): boolean
		return (x - px) ^ 2 + (z - pz) ^ 2 < gap * gap
	end
	if near(Config.POND_CENTER.X, Config.POND_CENTER.Y, view.pondRadius + 1.5 + radius) then
		return false
	end
	if near(Config.NEST_POS.X, Config.NEST_POS.Y, 4 + radius) then
		return false
	end
	local data = Store.data
	for _, incubating in pairs(data.incubating) do
		if near(incubating.x, incubating.z, 4 + radius) then
			return false
		end
	end
	for _, decor in pairs(data.decor) do
		local def = DecorData.get(decor.id)
		if def and near(decor.x, decor.z, (def.radius + radius) * 0.8) then
			return false
		end
	end
	return true
end

-- Fuer die "Hier ausbrueten"-Markierungen (IncubatorMarkers): dieselbe Vorabpruefung
function Placement.isValid(view: any, x: number, z: number, radius: number?): boolean
	return isValid(view, x, z, radius or EGG_RADIUS)
end

local function setFromScreen(screen: Vector2)
	local view = PlotView.mine()
	if not active or not view then
		return
	end
	local ray = Camera:ViewportPointToRay(screen.X, screen.Y)
	if math.abs(ray.Direction.Y) < 0.01 then
		return
	end
	local distance = (Config.GROUND_Y - ray.Origin.Y) / ray.Direction.Y
	if distance <= 0 then
		return
	end
	local point = view.cf:PointToObjectSpace(ray.Origin + ray.Direction * distance)
	local limit = view.half - 1
	active.x = math.clamp(point.X, -limit, limit)
	active.z = math.clamp(point.Z, -limit, limit)
end

local function stop()
	if not active then
		return
	end
	active.ghost:Destroy()
	active.ring:Destroy()
	active = nil
	disconnect()
	PlotView.clickEnabled = true
	if Placement.onChanged then
		Placement.onChanged(nil)
	end
end

function Placement.cancel()
	stop()
end

function Placement.rotate()
	if active then
		active.rotation = (active.rotation + 45) % 360
	end
end

function Placement.confirm()
	if not active or active.busy then
		return
	end
	active.busy = true
	local current = active
	local response = current.submit(current.x, current.z, current.rotation)
	if active == current then
		active.busy = false
		if response.ok then
			stop()
		end
	end
end

local function begin(spec: any)
	stop()
	local view = PlotView.mine()
	if not view then
		return
	end
	if Placement.closePanels then
		Placement.closePanels()
	end

	-- Ausserhalb des Hofs erst nach Hause reisen
	local rootPart = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local startX, startZ = 0, 0
	if rootPart then
		local position = view.cf:PointToObjectSpace(rootPart.Position)
		if math.abs(position.X) > view.half or math.abs(position.Z) > view.half then
			task.spawn(Store.call, "Teleport", "plot")
		else
			startX, startZ = position.X, position.Z - 8
		end
	end

	local ghost: Model = spec.model
	for _, part in ipairs(ghost:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.Transparency = math.max(part.Transparency, 0.35)
		end
	end
	ghost.Parent = PlotView.visuals
	local ring = PartKit.ellipsoid(Vector3.new(spec.radius * 2 + 1, 0.2, spec.radius * 2 + 1), VALID, "Neon")
	ring.Transparency = 0.55
	ring.Parent = PlotView.visuals

	active = {
		kind = spec.kind, label = spec.label, radius = spec.radius, ghost = ghost, ring = ring, submit = spec.submit,
		x = startX, z = startZ, rotation = 0, busy = false, valid = false,
	}
	PlotView.clickEnabled = false
	if Placement.onChanged then
		Placement.onChanged(active)
	end

	table.insert(connections, RunService.RenderStepped:Connect(function()
		local mine = PlotView.mine()
		if not active or not mine then
			return
		end
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
			setFromScreen(UserInputService:GetMouseLocation())
		end
		active.valid = isValid(mine, active.x, active.z, active.radius)
		local base = mine.cf * CFrame.new(active.x, 0.06, active.z)
		ring.CFrame = base
		ring.Color = active.valid and VALID or INVALID
		ghost:PivotTo(base * CFrame.Angles(0, math.rad(active.rotation), 0))
	end))

	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not active then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if not UserInputService.TouchEnabled then
				Placement.confirm()
			end
		elseif input.UserInputType == Enum.UserInputType.Touch then
			setFromScreen(Vector2.new(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.R then
			Placement.rotate()
		elseif input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Q then
			stop()
		end
	end))
end

function Placement.startEgg(eggId: string)
	local def = EggData.hatch(eggId)
	if not def then
		return
	end
	-- Vorschau: Ei auf dem Brutplatz im eigenen Design
	local ghost = Instance.new("Model")
	ghost.Name = "EggGhost"
	local nest = IncubatorBuilder.build(IncubatorData.style(Store.data), {effects = false})
	nest.model.Parent = ghost
	local built = EggBuilder.build(def, {scale = 1.85, icon = true})
	built.model:PivotTo(CFrame.new(0, nest.eggY, 0))
	built.model.Parent = ghost
	ghost.WorldPivot = CFrame.identity
	begin({
		kind = "egg", label = def.name, radius = EGG_RADIUS, model = ghost,
		submit = function(x: number, z: number)
			return Store.call("PlaceEgg", eggId, x, z)
		end,
	})
end

function Placement.startDecor(decorId: string)
	local def = DecorData.get(decorId)
	local model = DecorBuilder.item(decorId)
	if not def or not model then
		return
	end
	begin({
		kind = "decor", label = def.name, radius = def.radius, model = model,
		submit = function(x: number, z: number, rotation: number)
			return Store.call("BuyDecor", decorId, x, z, rotation)
		end,
	})
end

-- Premium-Deko aus dem Deko-Inventar (data.decorOwned) aufstellen: kostet nichts mehr
function Placement.startOwnedDecor(decorId: string)
	local def = DecorData.get(decorId)
	local model = DecorBuilder.item(decorId)
	if not def or not model then
		return
	end
	begin({
		kind = "decor", label = def.name, radius = def.radius, model = model,
		submit = function(x: number, z: number, rotation: number)
			return Store.call("PlaceOwnedDecor", decorId, x, z, rotation)
		end,
	})
end

function Placement.isActive(): boolean
	return active ~= nil
end

return Placement
