-- Robux-Kaeufe: Gamepasses (MarketplaceService) und Ducklings-Pakete (ProcessReceipt).
-- Gamepasses: Besitz wird bei jedem Beitritt ueber UserOwnsGamePassAsync geprueft und nach
--   einem Kauf im Spiel sofort freigeschaltet (PromptGamePassPurchaseFinished auf dem Server).
-- Developer Products: Gutschrift nur in ProcessReceipt. Jede PurchaseId wird im Spielstand
--   vermerkt und gespeichert, bevor Roblox "PurchaseGranted" bekommt - keine Doppelbuchung.
-- Zufalls-Kaeufe mit Robux-Waehrung (Premium Egg) sind an PolicyService gebunden.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local MonetizationData = require(Shared.MonetizationData)

local Session = require(script.Parent.Session)
local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)

local MonetizationService = {}

local MAX_RECEIPTS = 60
local CHECK_COOLDOWN = 10

local listeners: {(any, string, boolean, boolean) -> ()} = {}

-- callback(session, key, owned, fromPurchase) bei jeder Aenderung
function MonetizationService.onPassChanged(callback: (any, string, boolean, boolean) -> ())
	table.insert(listeners, callback)
end

function MonetizationService.owns(session: any, key: string): boolean
	return session.data.passes[key] == true
end

local function setPass(session: any, key: string, owned: boolean, fromPurchase: boolean)
	local passes = session.data.passes
	local before = passes[key] == true
	passes[key] = owned or nil
	Session.touch(session, "passes")
	if before ~= owned or fromPurchase then
		for _, callback in ipairs(listeners) do
			task.spawn(callback, session, key, owned, fromPurchase)
		end
	end
end
MonetizationService.setPass = setPass

-- Prueft alle Gamepasses (yieldet). Bei API-Fehlern bleibt der letzte bekannte Stand.
function MonetizationService.refreshPasses(session: any)
	local player = session.player
	for _, pass in ipairs(MonetizationData.Passes) do
		if pass.id > 0 and player.Parent then
			local ok, owned = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok then
				-- Vom Team geschenkte Paesse (Admin-Panel) zaehlen wie gekaufte.
				-- Spieler-Ansicht (Admin-Panel): echte Paesse ausblenden - der Ersteller des Spiels besitzt
				-- automatisch alle Gamepasses und koennte gesperrte Inhalte sonst nie testen.
				local granted = session.data.passGrants ~= nil and session.data.passGrants[pass.key] == true
				local has = (owned == true and not session.passPreview) or granted
				if has or not session.boughtHere or not session.boughtHere[pass.key] then
					setPass(session, pass.key, has, false)
				end
			else
				warn("[BreedADuck] Gamepass-Pruefung fehlgeschlagen (" .. pass.key .. "): " .. tostring(owned))
			end
		end
	end
	-- Bekannte Paesse ohne ID (noch nicht angelegt) gelten als nicht gekauft
	for _, pass in ipairs(MonetizationData.Passes) do
		if pass.id == 0 and session.data.passes[pass.key] and not (session.testPasses and session.testPasses[pass.key]) then
			setPass(session, pass.key, false, false)
		end
	end
end

-- Admin-Panel: Pass schenken oder Geschenk zuruecknehmen (echter Kauf bleibt immer erhalten)
function MonetizationService.grantPass(session: any, key: string, on: boolean)
	local data = session.data
	data.passGrants = data.passGrants or {}
	data.passGrants[key] = on or nil
	Session.touch(session, "passGrants")
	setPass(session, key, on, false)
	if not on then
		task.spawn(MonetizationService.refreshPasses, session)
	end
end

-- Duerfen Zufalls-Inhalte gegen Robux-Waehrung gekauft werden? (Laender-Richtlinien)
local function loadPolicy(session: any)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(session.player)
	end)
	session.paidRandomAllowed = ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false
	Session.fx(session, "policy", {paidRandom = session.paidRandomAllowed})
end

function MonetizationService.paidRandomAllowed(session: any): boolean
	return session.paidRandomAllowed == true
end

-- Developer Products -----------------------------------------------------------------------
local function processReceipt(info: any): Enum.ProductPurchaseDecision
	local product = MonetizationData.productById(info.ProductId)
	if not product then
		warn("[BreedADuck] Unbekanntes Produkt " .. tostring(info.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local session = player and Session.get(player)
	if not session or not session.ready then
		-- Spieler gerade nicht (fertig geladen) hier: Roblox versucht es spaeter erneut
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = session.data
	if table.find(data.receipts, info.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	data.ducklings = (data.ducklings or 0) + product.amount
	data.stats.ducklingsBought = (data.stats.ducklingsBought or 0) + product.amount
	table.insert(data.receipts, info.PurchaseId)
	while #data.receipts > MAX_RECEIPTS do
		table.remove(data.receipts, 1)
	end
	Session.touch(session, "ducklings", "stats")

	if not DataService.save(player) then
		-- Noch nicht gesichert: Roblox fragt erneut. Die PurchaseId ist vermerkt, also kein Doppel.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Session.fx(session, "purchase", {kind = "ducklings", amount = product.amount, key = product.key})
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.init()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
		if not wasPurchased then
			return
		end
		local pass = MonetizationData.passById(passId)
		local session = Session.get(player)
		if pass and session then
			session.boughtHere = session.boughtHere or {}
			session.boughtHere[pass.key] = true
			setPass(session, pass.key, true, true)
			Session.fx(session, "passBought", {key = pass.key})
		end
	end)

	GameService.on("sessionStart", function(session: any)
		task.spawn(function()
			MonetizationService.refreshPasses(session)
			loadPolicy(session)
		end)
	end)

	Actions.addStateHook(function(session: any, state: any)
		state.policy = {paidRandom = session.paidRandomAllowed == true}
	end)

	-- Nach einem Kauf ausserhalb des Spiels (z. B. Website) erneut pruefen
	Actions.register("CheckPasses", function(session: any)
		local now = os.clock()
		if now - (session.lastPassCheck or -math.huge) < CHECK_COOLDOWN then
			return Actions.result(true)
		end
		session.lastPassCheck = now
		MonetizationService.refreshPasses(session)
		return Actions.result(true)
	end)

	-- Nur in Studio: Gamepasses ohne Kauf testen
	-- ServerStorage.BreedDebugPass:Fire(player, "vip", true)
	if RunService:IsStudio() then
		local debug = ServerStorage:FindFirstChild("BreedDebugPass")
		if not debug then
			debug = Instance.new("BindableEvent")
			debug.Name = "BreedDebugPass"
			debug.Parent = ServerStorage
		end
		(debug :: BindableEvent).Event:Connect(function(player: Player, key: string, owned: boolean?)
			local session = Session.get(player)
			if session and MonetizationData.pass(key) then
				session.testPasses = session.testPasses or {}
				session.testPasses[key] = owned ~= false
				setPass(session, key, owned ~= false, owned ~= false)
			end
		end)
	end
end

return MonetizationService
