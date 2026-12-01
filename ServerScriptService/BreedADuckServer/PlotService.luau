-- Verwaltet Grundstuecke und spiegelt Enten, Eier und Deko in Instanzen,
-- aus denen alle Clients ihre Darstellung aufbauen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Config = require(Root.Shared.Config)
local DecorData = require(Root.Shared.DecorData)
local DecorBuilder = require(Root.Build.DecorBuilder)
local PlotBuilder = require(script.Parent.PlotBuilder)

local PlotService = {}

local plotsFolder = workspace:WaitForChild("Plots")
local plots: {Instance} = {}

function PlotService.init()
	for index = 1, #Config.PLOT_CENTERS do
		plots[index] = PlotBuilder.createPlot(index, plotsFolder)
	end
end

local function freePlot(): Instance?
	for _, plot in ipairs(plots) do
		if plot:GetAttribute("OwnerId") == 0 then
			return plot
		end
	end
	return nil
end

local function buildState(session: any): any
	local data = session.data
	return {
		level = data.plotLevel,
		biome = data.biome,
		fence = data.fence,
		ownerName = session.player.DisplayName,
		ownerId = session.player.UserId,
	}
end

local function levelInfo(session: any): any
	return Config.PlotLevels[session.data.plotLevel]
end

local function localDistance(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function PlotService.isInPond(session: any, x: number, z: number, margin: number): boolean
	return localDistance(x, z, Config.POND_CENTER.X, Config.POND_CENTER.Y) < levelInfo(session).pond + margin
end

-- Schiebt einen Punkt aus dem Teich heraus.
function PlotService.pushOutOfPond(session: any, x: number, z: number, margin: number): (number, number)
	local radius = levelInfo(session).pond + margin
	local pond = Config.POND_CENTER
	local offset = Vector2.new(x - pond.X, z - pond.Y)
	if offset.Magnitude >= radius then
		return x, z
	end
	local direction = offset.Magnitude > 0.1 and offset.Unit or Vector2.new(1, 1).Unit
	local result = pond + direction * radius
	return result.X, result.Y
end

-- Zufaelliger freier Punkt an Land innerhalb des Zauns.
function PlotService.randomLandPoint(session: any, near: Vector2?, spread: number?): (number, number)
	local half = levelInfo(session).half - 4
	local rng = session.rng
	for _ = 1, 16 do
		local x, z
		if near then
			local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(1.5, spread or 6)
			x, z = near.X + math.cos(angle) * distance, near.Y + math.sin(angle) * distance
		else
			x, z = rng:NextNumber(-half, half), rng:NextNumber(-half, half)
		end
		if math.abs(x) <= half and math.abs(z) <= half and not PlotService.isInPond(session, x, z, 2) then
			return x, z
		end
	end
	return PlotService.pushOutOfPond(session, math.clamp(near and near.X or 0, -half, half), math.clamp(near and near.Y or 0, -half, half), 2)
end

-- Enten ---------------------------------------------------------------------
local function pickHome(session: any): (number, number)
	-- Unter mehreren Kandidaten den Punkt nehmen, der am weitesten von anderen Enten liegt
	local bestX, bestZ, bestScore = 0, 0, -1
	local ducksFolder = session.plot.Ducks
	for _ = 1, 8 do
		local x, z = PlotService.randomLandPoint(session)
		local nearest = math.huge
		for _, duck in ipairs(ducksFolder:GetChildren()) do
			nearest = math.min(nearest, localDistance(x, z, duck:GetAttribute("HomeX"), duck:GetAttribute("HomeZ")))
		end
		if nearest > bestScore then
			bestX, bestZ, bestScore = x, z, nearest
		end
	end
	return bestX, bestZ
end

-- spawnX/spawnZ: optionaler Startpunkt, z. B. dort, wo das Ei geschluepft ist.
function PlotService.addDuck(session: any, uid: string, spawnX: number?, spawnZ: number?)
	local duck = session.data.ducks[uid]
	if session.plot.Ducks:FindFirstChild(uid) then
		return
	end
	local x, z = pickHome(session)
	local entry = Instance.new("Folder")
	entry.Name = uid
	entry:SetAttribute("Duck", duck.id)
	entry:SetAttribute("Shiny", duck.s == true)
	entry:SetAttribute("HomeX", x)
	entry:SetAttribute("HomeZ", z)
	entry:SetAttribute("SpawnX", spawnX)
	entry:SetAttribute("SpawnZ", spawnZ)
	entry.Parent = session.plot.Ducks
end

function PlotService.removeDuck(session: any, uid: string)
	local entry = session.plot.Ducks:FindFirstChild(uid)
	if entry then
		entry:Destroy()
	end
end

function PlotService.duckHome(session: any, uid: string): Vector2?
	local entry = session.plot.Ducks:FindFirstChild(uid)
	if entry then
		return Vector2.new(entry:GetAttribute("HomeX"), entry:GetAttribute("HomeZ"))
	end
	return nil
end

-- Ernte-Eier -----------------------------------------------------------------
function PlotService.addEgg(session: any, laidId: string, x: number, z: number, duckUid: string, inNest: boolean): string
	local id = tostring(session.nextEggId)
	session.nextEggId += 1
	session.eggs[id] = {type = laidId, inNest = inNest, duck = duckUid}
	session.eggCount += 1
	if inNest then
		session.nestEggs += 1
	end
	local entry = Instance.new("Folder")
	entry.Name = id
	entry:SetAttribute("Type", laidId)
	entry:SetAttribute("X", x)
	entry:SetAttribute("Z", z)
	entry:SetAttribute("Duck", duckUid)
	entry:SetAttribute("Nest", inNest)
	entry.Parent = session.plot.Eggs
	return id
end

function PlotService.removeEgg(session: any, id: string)
	local egg = session.eggs[id]
	if not egg then
		return
	end
	session.eggs[id] = nil
	session.eggCount -= 1
	if egg.inNest then
		session.nestEggs -= 1
	end
	local entry = session.plot.Eggs:FindFirstChild(id)
	if entry then
		entry:Destroy()
	end
end

-- Brut-Eier ------------------------------------------------------------------
function PlotService.addIncubator(session: any, uid: string)
	local incubating = session.data.incubating[uid]
	local entry = Instance.new("Folder")
	entry.Name = uid
	entry:SetAttribute("Egg", incubating.egg)
	entry:SetAttribute("Start", incubating.start)
	entry:SetAttribute("End", incubating.ends)
	entry:SetAttribute("X", incubating.x)
	entry:SetAttribute("Z", incubating.z)
	entry.Parent = session.plot.Incubators
end

function PlotService.removeIncubator(session: any, uid: string)
	local entry = session.plot.Incubators:FindFirstChild(uid)
	if entry then
		entry:Destroy()
	end
end

-- Deko ------------------------------------------------------------------------
function PlotService.addDecor(session: any, uid: string)
	local decor = session.data.decor[uid]
	local model = DecorBuilder.item(decor.id)
	if not model then
		return
	end
	local cf: CFrame = session.plot:GetAttribute("PlotCFrame")
	model.Name = uid
	model:SetAttribute("DecorId", decor.id)
	model:SetAttribute("X", decor.x)
	model:SetAttribute("Z", decor.z)
	model:PivotTo(cf * CFrame.new(decor.x, 0, decor.z) * CFrame.Angles(0, math.rad(decor.r or 0), 0))
	model.Parent = session.plot.Decor
end

function PlotService.removeDecor(session: any, uid: string)
	local model = session.plot.Decor:FindFirstChild(uid)
	if model then
		model:Destroy()
	end
end

-- Prueft, ob an dieser Stelle ein Ei oder Deko-Objekt stehen darf.
function PlotService.isSpotFree(session: any, x: number, z: number, radius: number, ignoreUid: string?): (boolean, string?)
	local data = session.data
	local info = levelInfo(session)
	local limit = info.half - 2 - radius
	if math.abs(x) > limit or math.abs(z) > limit then
		return false, "Das liegt außerhalb deines Grundstücks."
	end
	if PlotService.isInPond(session, x, z, 1.5 + radius) then
		return false, "Nicht im Teich!"
	end
	if localDistance(x, z, Config.NEST_POS.X, Config.NEST_POS.Y) < 4 + radius then
		return false, "Zu nah am Nest."
	end
	for uid, incubating in pairs(data.incubating) do
		if uid ~= ignoreUid and localDistance(x, z, incubating.x, incubating.z) < 4 + radius then
			return false, "Zu nah an einem anderen Ei."
		end
	end
	for uid, decor in pairs(data.decor) do
		local def = DecorData.get(decor.id)
		if uid ~= ignoreUid and def and localDistance(x, z, decor.x, decor.z) < (def.radius + radius) * 0.8 then
			return false, "Hier steht schon Deko."
		end
	end
	return true
end

-- Baut die Plot-Basis neu und ordnet alles Bewegliche passend ein.
function PlotService.rebuild(session: any)
	local plot = session.plot
	PlotBuilder.build(plot, buildState(session))

	local data = session.data
	for uid, incubating in pairs(data.incubating) do
		local x, z = PlotService.pushOutOfPond(session, incubating.x, incubating.z, 2)
		if x ~= incubating.x or z ~= incubating.z then
			incubating.x, incubating.z = x, z
			PlotService.removeIncubator(session, uid)
			PlotService.addIncubator(session, uid)
		end
	end
	for uid, decor in pairs(data.decor) do
		local def = DecorData.get(decor.id)
		local x, z = PlotService.pushOutOfPond(session, decor.x, decor.z, 2 + (def and def.radius or 2))
		if x ~= decor.x or z ~= decor.z then
			decor.x, decor.z = x, z
			PlotService.removeDecor(session, uid)
			PlotService.addDecor(session, uid)
		end
	end
	for _, entry in ipairs(plot.Eggs:GetChildren()) do
		local x, z = PlotService.pushOutOfPond(session, entry:GetAttribute("X"), entry:GetAttribute("Z"), 2)
		entry:SetAttribute("X", x)
		entry:SetAttribute("Z", z)
	end
end

-- Verteilt alle Enten nach einer Vergroesserung neu ueber die Flaeche.
function PlotService.rehomeDucks(session: any)
	local ducks = session.plot.Ducks:GetChildren()
	for _, entry in ipairs(ducks) do
		local x, z = pickHome(session)
		entry:SetAttribute("HomeX", x)
		entry:SetAttribute("HomeZ", z)
	end
end

function PlotService.claim(session: any): boolean
	local plot = freePlot()
	if not plot then
		return false
	end
	plot:SetAttribute("OwnerId", session.player.UserId)
	plot:SetAttribute("OwnerName", session.player.DisplayName)
	session.plot = plot
	session.player:SetAttribute("PlotIndex", plot:GetAttribute("Index"))
	PlotService.rebuild(session)
	for uid, duck in pairs(session.data.ducks) do
		if duck.p then
			PlotService.addDuck(session, uid)
		end
	end
	for uid in pairs(session.data.incubating) do
		PlotService.addIncubator(session, uid)
	end
	for uid in pairs(session.data.decor) do
		PlotService.addDecor(session, uid)
	end
	return true
end

function PlotService.release(session: any)
	local plot = session.plot
	if not plot then
		return
	end
	session.plot = nil
	for _, name in ipairs({"Ducks", "Eggs", "Incubators", "Decor"}) do
		plot:FindFirstChild(name):ClearAllChildren()
	end
	plot:SetAttribute("OwnerId", 0)
	plot:SetAttribute("OwnerName", nil)
	plot:SetAttribute("Level", nil)
	plot:SetAttribute("Half", nil)
	plot:SetAttribute("IncStyle", nil)
	PlotBuilder.buildEmpty(plot)
end

function PlotService.spawnCFrame(session: any): CFrame
	local cf: CFrame = session.plot:GetAttribute("PlotCFrame")
	local half = levelInfo(session).half
	return cf * CFrame.new(0, 4, half - 13)
end

return PlotService
