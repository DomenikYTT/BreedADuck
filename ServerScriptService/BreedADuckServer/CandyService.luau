-- Candy-Event auf dem Server: Candy-Regen auf dem eigenen Hof, Candy Duck beim Schluepfen,
-- Candy-Enten-Belohnungen und das Gluecksrad. Gewinne werden nur hier ausgewuerfelt.
-- Das Event selbst startet und endet ueber den EventService (Attribut "Event" = "candy").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Shared = Root.Shared
local Rarities = require(Shared.Rarities)
local DuckData = require(Shared.DuckData)
local CandyData = require(Shared.CandyData)
local EventData = require(Shared.EventData)
local Formulas = require(Shared.Formulas)
local DecorBuilder = require(Root.Build.DecorBuilder)

local Session = require(script.Parent.Session)
local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local IslandSpawns = require(script.Parent.IslandSpawns)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)

local CandyService = {}

local CANDY_RARITY = Rarities.index(DuckData.get(CandyData.DUCK).rarity)
local PICKUP_HEIGHT = 1.8

local dropsFolder: Folder

local function active(): boolean
	return EventData.active() == CandyData.EVENT_ID
end
CandyService.active = active

local function eventKey(): number
	return math.floor(Root:GetAttribute("EventEnds") or 0)
end

local function boost(session: any): number
	local factor = Formulas.boostActive(session.data, "candy") and 2 or 1
	-- Pets mit Candy-Bonus (Gummibaer, Schoko-Hase ...)
	return factor * (1 + Formulas.petBonus(session.data, "candy"))
end

-- Ganze Candy mit zufaelliger Rundung, damit auch kleine Pet-Boni zaehlen
local function candyAmount(session: any, base: number): number
	local amount = base * boost(session)
	local whole = math.floor(amount)
	if session.rng:NextNumber() < amount - whole then
		whole += 1
	end
	return whole
end

-- Gratis-Dreh je Event einmal gutschreiben
local function setupEvent(session: any)
	local state = session.data.candyEvent
	local key = eventKey()
	if state.eventKey ~= key then
		state.eventKey = key
		state.freeSpins = CandyData.FREE_SPINS
		Session.touch(session, "candyEvent")
	end
	session.candyDrops = session.candyDrops or {}
	session.nextCandyDrop = os.clock() + session.rng:NextNumber(1.5, 3)
end

-- Candy-Regen ---------------------------------------------------------------------------------
local function removeDrop(session: any, id: number)
	local drop = session.candyDrops and session.candyDrops[id]
	if drop then
		session.candyDrops[id] = nil
		drop.model:Destroy()
	end
end

local function clearDrops(session: any)
	if session.candyDrops then
		for id in pairs(session.candyDrops) do
			removeDrop(session, id)
		end
	end
end

local function dropCount(session: any): number
	local total = 0
	for _ in pairs(session.candyDrops or {}) do
		total += 1
	end
	return total
end

local function spawnDrop(session: any)
	local character = session.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local point = IslandSpawns.pick(session.rng, root, session.candyDrops, 8)
	if not point then return end
	session.candySeq = (session.candySeq or 0) + 1
	local id = session.candySeq
	local model = DecorBuilder.candyPickup(session.rng:NextInteger(1, 4))
	model.Name = "Candy_" .. session.player.UserId .. "_" .. id
	model:SetAttribute("Owner", session.player.UserId)
	local position = point + Vector3.new(0, PICKUP_HEIGHT, 0)
	model:PivotTo(CFrame.new(position))
	model:AddTag("BreedCandy")
	model.Parent = dropsFolder
	session.candyDrops[id] = {model = model, position = position, born = os.clock()}
end

local function collectDrop(session: any, id: number)
	local drop = session.candyDrops[id]
	if not drop then
		return
	end
	local amount = CurrencyService.add(session, "candy", candyAmount(session, 1), "pickup")
	Session.fx(session, "candy", {position = drop.position, amount = amount})
	removeDrop(session, id)
end

local function tickDrops(session: any, clock: number)
	if not session.candyDrops then
		return
	end
	local character = session.player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for id, drop in pairs(session.candyDrops) do
		if clock - drop.born > CandyData.DROP_LIFETIME then
			removeDrop(session, id)
		elseif rootPart and (rootPart.Position - drop.position).Magnitude <= CandyData.DROP_RADIUS then
			collectDrop(session, id)
		end
	end
	if active() and clock >= (session.nextCandyDrop or 0) then
		session.nextCandyDrop = clock + session.rng:NextNumber(CandyData.DROP_INTERVAL_MIN, CandyData.DROP_INTERVAL_MAX)
		if dropCount(session) < CandyData.DROP_MAX then
			spawnDrop(session)
		end
	end
end

-- Candy-Enten-Belohnungen -------------------------------------------------------------------
local function checkMilestones(session: any)
	local state = session.data.candyEvent
	for _, milestone in ipairs(CandyData.Milestones) do
		local key = tostring(milestone.goal)
		if state.hatched >= milestone.goal and not state.claimed[key] then
			state.claimed[key] = true
			Session.touch(session, "candyEvent")
			CurrencyService.grant(session, milestone.reward, "candyMilestone", true)
			Session.fx(session, "candyMilestone", {goal = milestone.goal})
		end
	end
end

-- Gluecksrad ----------------------------------------------------------------------------------
local function pickSegment(rng: Random): number
	local roll = rng:NextNumber() * CandyData.totalWeight()
	for index, segment in ipairs(CandyData.Wheel) do
		roll -= segment.weight
		if roll <= 0 then
			return index
		end
	end
	return #CandyData.Wheel
end

local function spin(session: any): any
	if not active() then
		return Actions.result(false, "Das Glücksrad dreht sich nur während des Candy-Events.")
	end
	local now = os.clock()
	if now < (session.wheelBusy or 0) then
		return Actions.result(false, "Das Rad dreht sich noch!")
	end
	setupEvent(session)
	local data = session.data
	local state = data.candyEvent
	local free = (state.freeSpins or 0) > 0
	if free then
		state.freeSpins -= 1
	else
		local ok, message = CurrencyService.spend(session, "candy", CandyData.SPIN_COST)
		if not ok then
			return Actions.result(false, message)
		end
	end
	session.wheelBusy = now + CandyData.SPIN_COOLDOWN
	local index = pickSegment(session.rng)
	CurrencyService.grant(session, CandyData.Wheel[index].reward, "wheel", true)
	data.stats.wheelSpins = (data.stats.wheelSpins or 0) + 1
	Session.touch(session, "candyEvent", "stats")
	return {ok = true, index = index, free = free}
end

-- Event-Wechsel ---------------------------------------------------------------------------------
local wasActive = false

local function onEventChanged()
	local isActive = active() or Root:GetAttribute("Event") == CandyData.EVENT_ID
	if isActive then
		for _, session in pairs(Session.all()) do
			if session.ready then
				setupEvent(session)
			end
		end
	elseif wasActive then
		-- Event vorbei: Candy-Regen weg, Fortschritt sichern, alle informieren
		for player, session in pairs(Session.all()) do
			clearDrops(session)
			session.candyDrops = nil
			if session.ready then
				task.spawn(DataService.save, player)
			end
		end
		dropsFolder:ClearAllChildren()
		Root.Remotes.Notify:FireAllClients("Das Candy-Event ist vorbei! Deine Candy und Candy-Enten sind gespeichert.", "rare")
	end
	wasActive = isActive
end

function CandyService.init()
	dropsFolder = Instance.new("Folder")
	dropsFolder.Name = "CandyDrops"
	dropsFolder.Parent = workspace

	Root:GetAttributeChangedSignal("Event"):Connect(onEventChanged)
	Root:GetAttributeChangedSignal("EventEnds"):Connect(onEventChanged)

	Actions.register("SpinWheel", spin)

	GameService.on("sessionStart", function(session: any)
		if active() then
			setupEvent(session)
		end
	end)
	GameService.on("tick", function(session: any, clock: number)
		tickDrops(session, clock)
	end)

	-- Waehrend des Events: Chance auf eine Candy Duck statt einer Common-/Uncommon-/Rare-Ente
	GameService.on("rollDuck", function(duckId: string, session: any, egg: any): string?
		if not active() or egg.id == "pet_candy" or CandyData.Family[duckId] then
			return nil
		end
		local def = DuckData.get(duckId)
		if def and Rarities.index(def.rarity) <= CANDY_RARITY and session.rng:NextNumber() < CandyData.DUCK_CHANCE * boost(session) then
			return CandyData.DUCK
		end
		return nil
	end)

	GameService.on("hatched", function(session: any, _uid: string, _duck: any, def: any, _egg: any, _isNew: boolean, payload: any)
		local data = session.data
		if CandyData.Family[def.id] then
			data.candyEvent.hatched += 1
			data.stats.candyHatched = (data.stats.candyHatched or 0) + 1
			payload.candyDuck = true
			Session.touch(session, "candyEvent", "stats")
			checkMilestones(session)
		end
		if active() then
			CurrencyService.add(session, "candy", candyAmount(session, CandyData.CANDY_PER_HATCH), "hatch")
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		for _, model in ipairs(dropsFolder:GetChildren()) do
			if model:GetAttribute("Owner") == player.UserId then
				model:Destroy()
			end
		end
	end)

	onEventChanged()
end

return CandyService
