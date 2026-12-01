-- Begleiter-Enten: Wer das Attribut "Companion" traegt (z. B. "puddle"), bekommt seine Ente,
-- die ihm ueberallhin folgt, mithuepft und sich zwischendurch selbst beschaeftigt.
-- Laeuft auf jedem Client fuer alle Spieler (rein visuell, kein Netzverkehr) und nutzt dieselben
-- Jelly-Darsteller wie das Intro, damit Puddle nach der Landung genauso aussieht und wackelt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local DuckData = require(Root.Shared.DuckData)
local StoryData = require(Root.Shared.StoryData)
local Actors = require(script.Parent:WaitForChild("Intro"):WaitForChild("Actors"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Companion = {}
Companion.suppressLocal = false

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local V3 = Vector3.new

local SHOW_DISTANCE = 260
local GRAVITY = 80

local folder = Instance.new("Folder")
folder.Name = "BreedADuckCompanions"
folder.Parent = workspace

-- Kleine Szene fuer die Darsteller (Updater fuer Pose und Jelly)
local updaters = {}
local scene: any = {folder = folder, timeScale = 1}
function scene.every(_, fn: (number) -> boolean?)
	local entry = {fn = fn}
	table.insert(updaters, entry)
	return entry
end
function scene.remove(_, entry: any)
	if entry then
		entry.dead = true
	end
end
function scene.animate(self: any, duration: number, fn: (number, number) -> ())
	local elapsed = 0
	return self:every(function(dt: number)
		elapsed += dt
		local t = math.clamp(elapsed / math.max(duration, 1e-3), 0, 1)
		fn(t, t)
		return t < 1
	end)
end

local companions: {[Player]: any} = {}
local pendingSpawn: CFrame? = nil

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = false

local function refreshFilter()
	local list: {Instance} = {folder}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	for _, name in ipairs({"BreedADuckVisuals", "BreedADuckFx", "BreedADuckIntro"}) do
		local item = workspace:FindFirstChild(name)
		if item then
			table.insert(list, item)
		end
	end
	params.FilterDescendantsInstances = list
end

local function groundY(position: Vector3, fallback: number): number
	local result = workspace:Raycast(position + V3(0, 6, 0), V3(0, -40, 0), params)
	return if result then result.Position.Y else fallback
end

local function lerpAngle(from: number, to: number, t: number): number
	local delta = (to - from) % (math.pi * 2)
	if delta > math.pi then
		delta -= math.pi * 2
	end
	return from + delta * math.min(1, t)
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local function feetHeight(character: Model, root: BasePart): number
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then
		return humanoid.HipHeight + root.Size.Y / 2
	end
	return root.Size.Y * 1.5
end

local function create(player: Player, id: string): any?
	local base = DuckData.get(id)
	if not base then
		return nil
	end
	local def = StoryData.companionDef(base)
	local duck = Actors.duck(scene, def, {mode = "idle", stiff = 170, damp = 8, parent = folder, name = "Companion_" .. player.Name})
	duck:setVisible(false)
	return {
		player = player, id = id, duck = duck, hidden = true,
		position = nil, y = nil, ground = nil, groundTimer = 0, yaw = 0, speed = 0,
		airborne = false, vy = 0, jumpCooldown = 0, action = nil, actionTime = 0, actionTimer = math.random(4, 8),
		pending = nil,
	}
end

local function hide(state: any)
	if not state.hidden then
		state.duck:setVisible(false)
		state.hidden = true
	end
	state.position = nil
end

local function update(state: any, dt: number)
	local player = state.player
	local duck = state.duck
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root or (player == LocalPlayer and Companion.suppressLocal) then
		hide(state)
		return
	end
	if (root.Position - Camera.CFrame.Position).Magnitude > SHOW_DISTANCE and not state.pending then
		hide(state)
		return
	end
	local rootCF = root.CFrame
	local look = V3(rootCF.LookVector.X, 0, rootCF.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else V3(0, 0, -1)
	local right = V3(-look.Z, 0, look.X)
	local target = rootCF.Position + right * 2.8 - look * 2.4
	local playerFeet = root.Position.Y - feetHeight(character, root)

	-- Erscheinen (oder nach einem Teleport nachkommen)
	if state.pending or not state.position or (V3(target.X, 0, target.Z) - state.position).Magnitude > 70 then
		local spot = state.pending
		local position = if spot then spot.Position else target
		state.position = V3(position.X, 0, position.Z)
		state.ground = groundY(V3(position.X, playerFeet + 2, position.Z), playerFeet)
		state.y = state.ground
		state.yaw = if spot then yawOf(spot.LookVector) else yawOf(look)
		state.speed = 0
		state.airborne = false
		local fromIntro = spot ~= nil
		state.pending = nil
		if state.hidden then
			duck:setVisible(true)
			state.hidden = false
			if not fromIntro then
				duck:squash(0.45)
				duck:wobble(0.3, 0)
			end
		end
	end

	local pos = state.position
	local toTarget = V3(target.X - pos.X, 0, target.Z - pos.Z)
	local distance = toTarget.Magnitude
	local goalSpeed = if distance > 1.0 then math.clamp((distance - 0.6) * 3.2, 0, 28) else 0
	state.speed += (goalSpeed - state.speed) * math.min(1, dt * 6)
	if distance > 0.05 and state.speed > 0.05 then
		pos += toTarget.Unit * math.min(distance, state.speed * dt)
		state.yaw = lerpAngle(state.yaw, yawOf(toTarget), dt * 10)
	else
		local toPlayer = root.Position - V3(pos.X, root.Position.Y, pos.Z)
		if toPlayer.Magnitude > 0.1 then
			state.yaw = lerpAngle(state.yaw, yawOf(toPlayer), dt * 3)
		end
	end
	state.position = pos

	state.groundTimer -= dt
	if state.groundTimer <= 0 or not state.ground then
		state.groundTimer = 0.1
		state.ground = groundY(V3(pos.X, math.max(playerFeet, state.y or playerFeet) + 2, pos.Z), playerFeet)
	end
	local y = state.y or state.ground
	state.jumpCooldown -= dt
	if state.airborne then
		state.vy -= GRAVITY * dt
		y += state.vy * dt
		if y <= state.ground and state.vy < 0 then
			y = state.ground
			state.airborne = false
			duck:squash(0.35)
			duck:wobble(0, 0.2)
		end
	else
		if math.abs(y - state.ground) > 4 then
			y = state.ground
		else
			y += (state.ground - y) * math.min(1, dt * 12)
		end
		local velocity = root.AssemblyLinearVelocity.Y
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local jumping = humanoid and humanoid:GetState() == Enum.HumanoidStateType.Jumping
		if (jumping or velocity > 14) and distance < 9 and state.jumpCooldown <= 0 then
			state.airborne = true
			state.vy = 26
			state.jumpCooldown = 0.6
			duck:stretch(0.25)
		end
	end
	state.y = y
	duck.cf = CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0, state.yaw, 0)

	-- Haltung und kleine Eigenheiten
	if state.airborne then
		duck:setMode("fly", 0.08)
	elseif state.speed > 1.2 then
		state.action = nil
		duck:setMode(if state.speed > 12 then "run" else "walk", 0.15)
		duck.stepRate = 6 + state.speed * 0.9
	elseif state.action then
		state.actionTime -= dt
		if state.actionTime <= 0 then
			state.action = nil
			duck:setMode("idle", 0.25)
		end
	else
		duck:setMode("idle", 0.25)
		state.actionTimer -= dt
		if state.actionTimer <= 0 then
			state.actionTimer = math.random(6, 12)
			local roll = math.random()
			if roll < 0.4 then
				state.action, state.actionTime = "quack", 0.6
				duck:setMode("quack", 0.1)
				if player == LocalPlayer and (pos - Camera.CFrame.Position * V3(1, 0, 1)).Magnitude < 60 then
					Sfx.play("quack", 1.05 + math.random() * 0.2, 0.55)
				end
			elseif roll < 0.7 then
				state.action, state.actionTime = "hop", 0.7
				state.airborne = true
				state.vy = 15
				duck:stretch(0.2)
			else
				state.action, state.actionTime = "proud", 1.8
				duck:setMode("proud", 0.25)
			end
		end
	end
end

local function sync(player: Player)
	local id = player:GetAttribute("Companion")
	local state = companions[player]
	if type(id) ~= "string" or id == "" then
		if state then
			state.duck:destroy()
			companions[player] = nil
		end
		return
	end
	if state and state.id == id then
		return
	end
	if state then
		state.duck:destroy()
	end
	state = create(player, id)
	companions[player] = state
	if state and player == LocalPlayer and pendingSpawn then
		state.pending = pendingSpawn
		pendingSpawn = nil
	end
end

local function watch(player: Player)
	sync(player)
	player:GetAttributeChangedSignal("Companion"):Connect(function()
		sync(player)
	end)
end

-- Laesst die Ente an einer bestimmten Stelle erscheinen (nahtloser Uebergang aus dem Intro)
function Companion.spawnAt(player: Player, cf: CFrame?)
	local spot = cf
	if not spot then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local feet = root.Position - V3(0, feetHeight(character :: Model, root), 0)
			spot = CFrame.lookAt(feet, feet + root.CFrame.LookVector * V3(1, 0, 1)) * CFrame.new(2.8, 0, 2.4)
		end
	end
	if not spot then
		return
	end
	local state = companions[player]
	if state then
		state.pending = spot
	elseif player == LocalPlayer then
		pendingSpawn = spot
	end
end

function Companion.get(player: Player): any?
	local state = companions[player]
	return state and state.duck
end

local started = false
function Companion.init()
	if started then
		return
	end
	started = true
	for _, player in ipairs(Players:GetPlayers()) do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player: Player)
		local state = companions[player]
		if state then
			state.duck:destroy()
			companions[player] = nil
		end
	end)
	local filterTimer = 0
	RunService.RenderStepped:Connect(function(deltaTime: number)
		local dt = math.min(deltaTime, 1 / 15)
		filterTimer -= dt
		if filterTimer <= 0 then
			filterTimer = 1
			refreshFilter()
		end
		for _, state in pairs(companions) do
			local ok, err = pcall(update, state, dt)
			if not ok then
				warn("[BreedADuck] Begleiter: " .. tostring(err))
			end
		end
		for index = #updaters, 1, -1 do
			local entry = updaters[index]
			if entry.dead then
				table.remove(updaters, index)
			else
				local ok, keep = pcall(entry.fn, dt)
				if not ok or keep == false then
					table.remove(updaters, index)
				end
			end
		end
	end)
end

return Companion
