-- Pets folgen ihren Spielern. Jeder Client baut die Pets aller Spieler in der Naehe aus dem
-- Spieler-Attribut "Pets" (z. B. "puppy,dragon") und bewegt sie lokal: laufen, huepfen, fliegen,
-- schweben. Kein Netzverkehr pro Frame; alle Teile werden in einem BulkMoveTo gesetzt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PetBuilder = require(Root.Build.PetBuilder)
local PetData = require(Root.Shared.PetData)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)

local PetFollow = {}

local LocalPlayer = Players.LocalPlayer
local V3 = Vector3.new
local SHOW_DISTANCE = 170
local FAR_DISTANCE = 70 -- ab hier seltener aktualisieren
local MAX_PETS = 4
-- Plaetze (rechts, hinten) relativ zum Spieler; rechts hinten steht die Begleit-Ente
local SLOTS = {V3(-2.9, 0, 2.6), V3(0.3, 0, 4.9), V3(-5.0, 0, 4.4), V3(3.8, 0, 5.8)}

local folder = Instance.new("Folder")
folder.Name = "BreedADuckPets"
folder.Parent = workspace

local states: {[Player]: any} = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local function refreshFilter()
	local list = {folder}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	local companions = workspace:FindFirstChild("BreedADuckCompanions")
	if companions then
		table.insert(list, companions)
	end
	local drops = workspace:FindFirstChild("CandyDrops")
	if drops then
		table.insert(list, drops)
	end
	params.FilterDescendantsInstances = list
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local function lerpAngle(from: number, to: number, t: number): number
	local delta = (to - from + math.pi) % (math.pi * 2) - math.pi
	return from + delta * math.clamp(t, 0, 1)
end

local function effectsOn(): boolean
	local settings = Store.data and Store.data.settings
	return not settings or settings.particles ~= false
end

local function clear(state: any)
	for _, pet in ipairs(state.pets) do
		pet.rig.model:Destroy()
	end
	state.pets = {}
end

local function rebuild(state: any)
	clear(state)
	local raw = state.player:GetAttribute("Pets")
	state.raw = raw
	if type(raw) ~= "string" or raw == "" then
		return
	end
	local mine = state.player == LocalPlayer
	local index = 0
	for petId in string.gmatch(raw, "[^,]+") do
		if index >= MAX_PETS then
			break
		end
		if PetData.get(petId) then
			index += 1
			local rig = PetBuilder.build(petId, {effects = effectsOn(), noLight = not mine, scale = 0.9})
			rig.model.Parent = folder
			table.insert(state.pets, {
				rig = rig, pose = PetBuilder.newPose(), slot = SLOTS[index], seed = index * 1.7 + state.player.UserId % 10,
				pos = nil, yaw = 0, speed = 0, ground = nil, groundTimer = 0, visible = true,
			})
		end
	end
	if mine and #state.pets > 0 then
		Sfx.play("bloop", 1.1, 0.6)
	end
end

local function setVisible(pet: any, visible: boolean)
	if pet.visible ~= visible then
		pet.visible = visible
		pet.rig.model.Parent = visible and folder or nil
	end
end

local function groundY(position: Vector3, fallback: number): number
	local hit = workspace:Raycast(position + V3(0, 6, 0), V3(0, -24, 0), params)
	return hit and hit.Position.Y or fallback
end

local allParts: {BasePart} = {}
local allCFrames: {CFrame} = {}
local frame = 0

local function step(dt: number)
	frame += 1
	table.clear(allParts)
	table.clear(allCFrames)
	local camera = workspace.CurrentCamera
	local now = os.clock()
	for player, state in pairs(states) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local distance = root and (root.Position - camera.CFrame.Position).Magnitude or math.huge
		local show = root ~= nil and distance < SHOW_DISTANCE
		-- Weit entfernte Spieler nur jeden dritten Frame
		local far = distance > FAR_DISTANCE and player ~= LocalPlayer
		local skip = far and frame % 3 ~= 0
		for _, pet in ipairs(state.pets) do
			setVisible(pet, show)
			if show and root and not skip then
				local rootCF = root.CFrame
				local look = V3(rootCF.LookVector.X, 0, rootCF.LookVector.Z)
				look = if look.Magnitude > 0.01 then look.Unit else V3(0, 0, -1)
				local right = V3(-look.Z, 0, look.X)
				local scale = pet.rig.scale
				local target = rootCF.Position + right * pet.slot.X * (0.85 + scale * 0.2) - look * pet.slot.Z * (0.85 + scale * 0.2)
				local feet = root.Position.Y - (humanoid and humanoid.HipHeight or 2) - root.Size.Y / 2
				local elapsed = far and dt * 3 or dt
				if not pet.pos or (V3(target.X, 0, target.Z) - pet.pos).Magnitude > 60 then
					pet.pos = V3(target.X, 0, target.Z)
					pet.yaw = yawOf(look)
					pet.ground = feet
				end
				local toTarget = V3(target.X - pet.pos.X, 0, target.Z - pet.pos.Z)
				local gap = toTarget.Magnitude
				local goal = gap > 0.6 and math.clamp((gap - 0.4) * 3.6, 0, 34) or 0
				pet.speed += (goal - pet.speed) * math.min(1, elapsed * 7)
				if gap > 0.05 and pet.speed > 0.05 then
					pet.pos += toTarget.Unit * math.min(gap, pet.speed * elapsed)
					pet.yaw = lerpAngle(pet.yaw, yawOf(toTarget), elapsed * 9)
				else
					pet.yaw = lerpAngle(pet.yaw, yawOf(look), elapsed * 2)
				end
				pet.groundTimer -= elapsed
				if pet.groundTimer <= 0 or not pet.ground then
					pet.groundTimer = far and 0.4 or 0.12
					local ground = groundY(V3(pet.pos.X, feet + 2, pet.pos.Z), feet)
					-- nicht in Loecher fallen, die der Spieler nicht hat
					if math.abs(ground - feet) > 6 then
						ground = feet
					end
					pet.ground = pet.ground and (pet.ground + (ground - pet.ground) * 0.6) or ground
				end
				local move = math.clamp(pet.speed / 14, 0, 1)
				local lift = PetBuilder.pose(pet.rig, pet.pose, now, move, pet.seed)
				PetBuilder.solve(pet.rig, CFrame.new(pet.pos.X, pet.ground + lift, pet.pos.Z) * CFrame.Angles(0, pet.yaw, 0), pet.pose)
				local parts, cframes = pet.rig.parts, pet.rig.cframes
				for i = 1, #parts do
					allParts[#allParts + 1] = parts[i]
					allCFrames[#allCFrames + 1] = cframes[i]
				end
			end
		end
	end
	if #allParts > 0 then
		workspace:BulkMoveTo(allParts, allCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function watch(player: Player)
	local state = {player = player, pets = {}, raw = nil}
	states[player] = state
	rebuild(state)
	player:GetAttributeChangedSignal("Pets"):Connect(function()
		if states[player] == state then
			rebuild(state)
		end
	end)
	player.CharacterAdded:Connect(function()
		task.defer(refreshFilter)
		for _, pet in ipairs(state.pets) do
			pet.pos = nil
		end
	end)
end

-- Alle Pets eines Spielers (z. B. fuer Klick-Erkennung)
function PetFollow.modelsOf(player: Player): {Model}
	local list = {}
	local state = states[player]
	if state then
		for _, pet in ipairs(state.pets) do
			table.insert(list, pet.rig.model)
		end
	end
	return list
end

function PetFollow.init()
	refreshFilter()
	for _, player in ipairs(Players:GetPlayers()) do
		watch(player)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		watch(player)
		refreshFilter()
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local state = states[player]
		if state then
			clear(state)
			states[player] = nil
		end
		refreshFilter()
	end)
	-- Partikel-Einstellung umgeschaltet: Pets neu bauen
	local lastEffects = effectsOn()
	Store.on("settings", function()
		local now = effectsOn()
		if now ~= lastEffects then
			lastEffects = now
			for _, state in pairs(states) do
				rebuild(state)
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return PetFollow
