-- Einziger Eingang fuer Client-Anfragen. Alles von dort gilt als unzuverlaessig:
-- Typen, Wertebereiche und Aufrufhaeufigkeit werden hier geprueft.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Config = require(Root.Shared.Config)
local Formulas = require(Root.Shared.Formulas)
local Localization = require(Root.Shared.Translations)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local PlotService = require(script.Parent.PlotService)
local DataService = require(script.Parent.DataService)

local Actions = {}

local MAX_CALLS_PER_SECOND = 40
local MAX_COLLECT_IDS = 150
local SETTINGS = {
	music = "number",
	event_music = "number",
	sfx = "number",
	uiScale = "number",
	hatchCam = "boolean",
	particles = "boolean", 
	shadows = "boolean", 
	duckLabels = "boolean",
	outlines = "boolean", 
	ultra = "boolean",
	language = "string",
}

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e6
end

local function isId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 32
end

local function result(ok: boolean, message: string?): any
	return {ok = ok, message = message}
end

local handlers = {}

function handlers.BuyEgg(session: any, eggId: any, amount: any)
	if not isId(eggId) or not isNumber(amount) or amount % 1 ~= 0 or amount < 1 or amount > 10 then
		return result(false)
	end
	return result(GameService.buyEgg(session, eggId, amount))
end

function handlers.PlaceEgg(session: any, eggId: any, x: any, z: any)
	if not isId(eggId) or not isNumber(x) or not isNumber(z) then
		return result(false)
	end
	return result(GameService.placeEgg(session, eggId, x, z))
end

function handlers.CollectEggs(session: any, ids: any)
	if type(ids) ~= "table" or #ids > MAX_COLLECT_IDS then
		return result(false)
	end
	for _, id in ipairs(ids) do
		if not isId(id) then
			return result(false)
		end
	end
	GameService.collect(session, ids)
	return result(true)
end

function handlers.CollectAll(session: any)
	if not Formulas.hasPass(session.data, "autocollect") then return result(false) end
	if GameService.collectAll(session) == 0 then
		return result(false, "Gerade liegen keine Eier herum.")
	end
	return result(true)
end

function handlers.SellAtStand(session: any, prompt: any)
	if typeof(prompt) ~= "Instance" or not prompt:IsA("ProximityPrompt") or not prompt.Enabled or prompt:GetAttribute("Action") ~= "sell" then
		return result(false)
	end
	local world = workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("Hub")
	local market = hub and hub:FindFirstChild("Market")
	if not ((market and prompt:IsDescendantOf(market)) or (session.plot and prompt:IsDescendantOf(session.plot))) then return result(false) end
	local part = prompt.Parent
	local root = session.player.Character and session.player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not part or not part:IsA("BasePart") or (root.Position-part.Position).Magnitude > prompt.MaxActivationDistance + 3 then return result(false) end
	return result(GameService.sellAll(session))
end

function handlers.SellAll(session: any)
	if not Formulas.hasPass(session.data, "pocketmarket") then return result(false) end
	return result(GameService.sellAll(session))
end

function handlers.SellEggType(session: any, laidId: any)
	if not Formulas.hasPass(session.data, "pocketmarket") then return result(false) end
	if not isId(laidId) then
		return result(false)
	end
	return result(GameService.sellEggType(session, laidId))
end

function handlers.SetDuckPlaced(session: any, uid: any, placed: any)
	if not isId(uid) or type(placed) ~= "boolean" then
		return result(false)
	end
	return result(GameService.setDuckPlaced(session, uid, placed))
end

function handlers.SellDuck(session: any, uid: any)
	if not isId(uid) then
		return result(false)
	end
	return result(GameService.sellDuck(session, uid))
end

function handlers.AutoPlaceBest(session: any)
	return result(GameService.autoPlaceBest(session))
end

function handlers.Breed(session: any, uidA: any, uidB: any)
	if not isId(uidA) or not isId(uidB) then
		return result(false)
	end
	return result(GameService.breed(session, uidA, uidB))
end

function handlers.BuyUpgrade(session: any, id: any)
	if not isId(id) then
		return result(false)
	end
	return result(GameService.buyUpgrade(session, id))
end

function handlers.UpgradePlot(session: any)
	return result(GameService.upgradePlot(session))
end

function handlers.BuyBiome(session: any, id: any)
	if not isId(id) then
		return result(false)
	end
	return result(GameService.buyBiome(session, id))
end

function handlers.SetBiome(session: any, id: any)
	if not isId(id) then
		return result(false)
	end
	return result(GameService.setBiome(session, id))
end

function handlers.SetFence(session: any, index: any)
	if not isNumber(index) then
		return result(false)
	end
	return result(GameService.setFence(session, index))
end

function handlers.BuyDecor(session: any, id: any, x: any, z: any, rotation: any)
	if not isId(id) or not isNumber(x) or not isNumber(z) or not isNumber(rotation) then
		return result(false)
	end
	return result(GameService.buyDecor(session, id, x, z, rotation))
end

function handlers.RemoveDecor(session: any, uid: any)
	if not isId(uid) then
		return result(false)
	end
	return result(GameService.removeDecor(session, uid))
end

function handlers.ClaimDaily(session: any)
	return result(GameService.claimDaily(session))
end

function handlers.SkipTutorial(session: any)
	if not session.data.settings.tutorialSkipped then
		session.data.settings.tutorialSkipped = true
		Session.touch(session, "settings")
	end
	return result(true)
end

function handlers.SetSetting(session: any, key: any, value: any)
	
	
	
	if type(key) ~= "string" or SETTINGS[key] == nil or type(value) ~= SETTINGS[key] then
		return result(false)
	end
	if key == "language" then
		local supported = false

		for _, language in ipairs(Localization.getLanguages()) do
			if language == value then
				supported = true
				break
			end
		end

		if not supported then
			return result(false)
		end
	end
	if type(value) == "number" and (value ~= value or value < 0 or value > 2) then
		return result(false)
	end
	session.data.settings[key] = value
	
	return result(true)
end

function handlers.Teleport(session: any, target: any)
	local character = session.player.Character
	if not character then
		return result(false)
	end
	if target == "hub" then
		character:PivotTo(CFrame.new(Config.HUB_POSITION))
	elseif target == "plot" then
		character:PivotTo(PlotService.spawnCFrame(session))
	else
		return result(false)
	end
	return result(true)
end

-- Erweiterungen (Shop, Quests, Candy-Event, VIP ...) melden hier ihre Aktionen an.
-- Gleiche Regeln wie oben: Argumente sind unzuverlaessig und werden im Handler geprueft.
function Actions.register(name: string, handler: (any, ...any) -> any)
	handlers[name] = handler
end
Actions.isId = isId
Actions.isNumber = isNumber
Actions.result = result

local stateHooks: {(any, any) -> ()} = {}
function Actions.addStateHook(hook: (any, any) -> ())
	table.insert(stateHooks, hook)
end

-- Vollstaendiger Spielstand fuer den Client (ohne Server-Interna)
local function clientState(session: any): any
	local state = {}
	for key, value in pairs(session.data) do
		if key ~= "lock" then
			state[key] = value
		end
	end
	state.persistent = DataService.persistent
	state.intro = session.intro
	state.offline = session.offline
	session.offline = nil
	state.receipts = nil
	for _, hook in ipairs(stateHooks) do
		hook(session, state)
	end
	return state
end

local calls: {[Player]: {count: number, window: number}} = {}

function Actions.onInvoke(player: Player, action: any, ...: any): any
	if type(action) ~= "string" then
		return result(false)
	end
	local session = Session.get(player)
	if not session or not session.ready then
		return nil
	end
	if action == "GetState" then
		return clientState(session)
	end

	local now = os.clock()
	local bucket = calls[player]
	if not bucket or now - bucket.window >= 1 then
		bucket = {count = 0, window = now}
		calls[player] = bucket
	end
	bucket.count += 1
	if bucket.count > MAX_CALLS_PER_SECOND then
		return result(false)
	end

	local handler = handlers[action]
	if not handler then
		return result(false)
	end
	local ok, response = pcall(handler, session, ...)
	if not ok then
		warn("[BreedADuck] Aktion " .. action .. " fehlgeschlagen: " .. tostring(response))
		return result(false, "Das hat gerade nicht geklappt.")
	end
	return response
end

function Actions.forget(player: Player)
	calls[player] = nil
end

return Actions
