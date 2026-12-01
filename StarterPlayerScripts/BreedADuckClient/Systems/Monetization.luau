-- Robux-Kaeufe im Client: oeffnet die Roblox-Kaufdialoge und liest die Live-Preise.
-- Freigeschaltet wird nur auf dem Server (MonetizationService); der Client zeigt nur an.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local MonetizationData = require(Root.Shared:WaitForChild("MonetizationData"))
local Store = require(script.Parent.Store)

local Monetization = {}

local LocalPlayer = Players.LocalPlayer
local prices: {[string]: number} = {}
local priceListeners: {() -> ()} = {}

local function fetch(item: any, infoType: Enum.InfoType)
	if item.id <= 0 then
		return
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(item.id, infoType)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			prices[item.key] = info.PriceInRobux
			for _, callback in ipairs(priceListeners) do
				task.spawn(callback)
			end
		end
	end)
end

local function item(key: string): any
	return MonetizationData.pass(key) or MonetizationData.product(key)
end

-- Gibt es den Artikel schon im Dashboard (ID eingetragen)?
function Monetization.available(key: string): boolean
	local entry = item(key)
	return entry ~= nil and entry.id > 0
end

-- Live-Preis, sonst der hinterlegte Preis
function Monetization.price(key: string): number
	local entry = item(key)
	return prices[key] or (entry and entry.price) or 0
end

function Monetization.priceText(key: string): string
	return "R$ " .. tostring(Monetization.price(key))
end

function Monetization.onPrice(callback: () -> ())
	table.insert(priceListeners, callback)
end

function Monetization.owns(key: string): boolean
	local passes = Store.data and Store.data.passes
	return type(passes) == "table" and passes[key] == true
end

function Monetization.buyPass(key: string)
	local pass = MonetizationData.pass(key)
	if not pass then
		return
	end
	if Monetization.owns(key) then
		if Store.notify then
			Store.notify(pass.name .. " hast du schon – er bleibt für immer freigeschaltet.", "info")
		end
		return
	end
	if pass.id <= 0 then
		if Store.notify then
			Store.notify(pass.name .. " wird gerade eingerichtet und ist bald kaufbar.", "info")
		end
		return
	end
	MarketplaceService:PromptGamePassPurchase(LocalPlayer, pass.id)
end

function Monetization.sellBasket(laidId: string?)
	if not Monetization.owns("pocketmarket") then
		Monetization.buyPass("pocketmarket")
	elseif laidId then
		Store.call("SellEggType", laidId)
	else
		Store.call("SellAll")
	end
end

function Monetization.buyProduct(key: string)
	local product = MonetizationData.product(key)
	if not product then
		return
	end
	if product.id <= 0 then
		if Store.notify then
			Store.notify("Ducklings-Pakete werden gerade eingerichtet und sind bald kaufbar.", "info")
		end
		return
	end
	MarketplaceService:PromptProductPurchase(LocalPlayer, product.id)
end

-- Zahlungsrichtlinie fuer Zufalls-Inhalte (Premium Egg)
function Monetization.paidRandomAllowed(): boolean
	local policy = Store.data and Store.data.policy
	return type(policy) == "table" and policy.paidRandom == true
end

function Monetization.init()
	for _, pass in ipairs(MonetizationData.Passes) do
		fetch(pass, Enum.InfoType.GamePass)
	end
	for _, product in ipairs(MonetizationData.Products) do
		fetch(product, Enum.InfoType.Product)
	end
	-- Nach einem Kauf zur Sicherheit noch einmal pruefen lassen (z. B. wenn das Event verspaetet kommt)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, _passId: number, purchased: boolean)
		if player == LocalPlayer and purchased then
			task.delay(3, Store.call, "CheckPasses")
		end
	end)
	Root:WaitForChild("Remotes"):WaitForChild("Fx").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "policy" and Store.data then
			Store.data.policy = payload
		end
	end)
end

return Monetization
