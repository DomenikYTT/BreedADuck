-- Ducklings-Shop (Violett und Gold): Ducklings-Pakete per Robux kaufen (Developer Products)
-- und Ducklings ausgeben (Premium Egg, Sapphire Duck, Boosts, limitierte Deko).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local Rarities = require(Shared.Rarities)
local EggData = require(Shared.EggData)
local DuckData = require(Shared.DuckData)
local ShopData = require(Shared.ShopData)
local Format = require(Shared.Format)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Monetization = require(Systems.Monetization)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)
local ShopPanel = require(script.Parent.ShopPanel)

local DucklingsPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb
local GOLD = C.ducklingsGold

function DucklingsPanel.init()
	local panel = Panels.create("Ducklings", "Ducklings-Shop", C.ducklings)
	local content = panel.content
	local tab = "buy"
	local refreshers: {() -> ()} = {}

	local balance, balanceLabel = ShopKit.amountRow(content, "ducklings", 0, {
		Height = 40, IconSize = 44, TextSize = 28, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 2), TextColor3 = C.ducklings,
	})
	balance.Name = "Balance"
	local body = Kit.frame({Name = "Body", Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -56), Parent = content})

	local function renderBuy()
		local stage = Kit.new("Frame", {BackgroundColor3 = UI.White, Size = UDim2.new(1, 0, 0, 330), ClipsDescendants = true, Parent = body})
		Kit.corner(stage, 18)
		ShopKit.gradient(stage, {rgb(60, 28, 120), rgb(36, 18, 70)}, 90)
		Kit.stroke(stage, GOLD, 2, 0.2)
		ShopKit.sparkles(stage, {GOLD, rgb(160, 210, 255), rgb(200, 160, 255)}, 16)
		local row = Kit.frame({Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 302), Parent = stage})
		ShopPanel.ducklingCards(row, 150, 300)
		local info = Kit.card({Position = UDim2.fromOffset(0, 342), Size = UDim2.new(1, 0, 0, 92), Parent = body}, 16)
		Kit.title({Text = "Was sind Ducklings?", TextSize = 19, TextColor3 = C.ducklings, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 24), Parent = info})
		Kit.text({
			Text = "Ducklings sind die Premium-Währung. Du bekommst sie für Robux – oder gratis beim Login (Tag 2, 5, 7), in Quests, als VIP-Geschenk und bei Candy-Belohnungen. Gold verdienst du dagegen ganz normal beim Spielen.",
			TextSize = 14, TextColor3 = UI.InkSoft, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 52), Parent = info,
		})
	end

	local function spendCard(parent: Instance, order: number, title: string, desc: string): Frame
		local card = Kit.card({Name = "Spend" .. order, LayoutOrder = order, Parent = parent}, 18)
		ShopKit.gradient(card, {UI.White, rgb(240, 230, 255)}, 90)
		Kit.stroke(card, GOLD, 2, 0.1)
		Kit.title({Text = title, TextSize = 19, Position = UDim2.fromOffset(150, 10), Size = UDim2.new(1, -160, 0, 26), Parent = card})
		Kit.text({Text = desc, TextSize = 13, TextColor3 = UI.InkSoft, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(150, 36), Size = UDim2.new(1, -160, 0, 64), Parent = card})
		return card
	end

	local function renderSpend()
		local grid = Kit.frame({Size = UDim2.fromScale(1, 1), Parent = body})
		Kit.grid(grid, Vector2.new(418, 208), 12)

		-- Premium Egg (Zufallsinhalt: Chancen sichtbar, Richtlinie wird geprueft)
		local egg = EggData.hatch("pet_premium")
		local odds = {}
		for _, entry in ipairs(egg.drops) do
			table.insert(odds, Rarities.get(entry.rarity).label .. " " .. Format.percent(entry.chance))
		end
		local eggCard = spendCard(grid, 1, egg.name, egg.desc .. "\nChancen: " .. table.concat(odds, " · "))
		local eggView = Kit.eggView(egg, {Size = UDim2.fromOffset(130, 150), Position = UDim2.fromOffset(10, 10), Parent = eggCard})
		ShopKit.spin(eggView, 0.6)
		ShopKit.amountRow(eggCard, "ducklings", egg.cost, {Height = 28, TextSize = 20, Position = UDim2.fromOffset(150, 110)})
		local eggButton = Kit.button({
			Name = "BuyPremiumEgg", Text = "Chancen & Kaufen", Color = C.ducklings, TextSize = 17, Size = UDim2.new(1, -160, 0, 48), Position = UDim2.new(0, 150, 1, -58), Parent = eggCard,
			OnClick = function()
				Panels.open("EggShop", {tab = "pet", egg = "pet_premium"})
			end,
		})
		table.insert(refreshers, function()
			local allowed = Monetization.paidRandomAllowed()
			eggButton.setEnabled(allowed)
			eggButton.setText(allowed and "Chancen & Kaufen" or "In deiner Region nicht verfügbar")
		end)

		-- Exklusive Ente
		local item = ShopData.premium("sapphire")
		local duck = DuckData.get("sapphire")
		local duckCard = spendCard(grid, 2, duck.name .. "  (" .. duck.rarity .. ")", item.desc)
		local duckView = Kit.duckView("sapphire", {Size = UDim2.fromOffset(130, 150), Position = UDim2.fromOffset(10, 10), Parent = duckCard})
		ShopKit.spin(duckView, 0.6)
		ShopKit.amountRow(duckCard, "ducklings", item.price, {Height = 28, TextSize = 20, Position = UDim2.fromOffset(150, 110)})
		local duckButton = Kit.button({
			Name = "BuySapphire", Text = "Kaufen", Color = C.ducklings, TextSize = 18, Size = UDim2.new(1, -160, 0, 48), Position = UDim2.new(0, 150, 1, -58), Parent = duckCard,
			OnClick = function()
				Panels.confirm(duck.name .. " für " .. item.price .. " Ducklings kaufen?", "Kaufen", function()
					Store.call("BuyShopItem", "premium", "sapphire")
				end, C.ducklings)
			end,
		})
		table.insert(refreshers, function()
			duckButton.setEnabled((Store.data.ducklings or 0) >= item.price)
		end)

		-- Boosts und limitierte Deko (im Haupt-Shop)
		local boostCard = spendCard(grid, 3, "Boosts", "2x Coins, 2x Gold, Glücks-Boost und Turbo-Brüten für je 15 Minuten.")
		Kit.icon("potion", {Size = UDim2.fromOffset(130, 150), Position = UDim2.fromOffset(10, 10), Parent = boostCard})
		Kit.button({
			Name = "OpenBoosts", Text = "Zu den Boosts", Color = GOLD, TextSize = 18, Size = UDim2.new(1, -160, 0, 48), Position = UDim2.new(0, 150, 1, -58), Parent = boostCard,
			OnClick = function()
				Panels.open("Shop", "boosts")
			end,
		})
		local limitedCard = spendCard(grid, 4, "Limitierte Deko", "Jede Woche drei neue, seltene Deko-Objekte für deinen Hof – nur 1x pro Woche.")
		Kit.icon("hourglass", {Size = UDim2.fromOffset(130, 150), Position = UDim2.fromOffset(10, 10), Parent = limitedCard})
		Kit.button({
			Name = "OpenLimited", Text = "Zur limitierten Deko", Color = GOLD, TextSize = 17, Size = UDim2.new(1, -160, 0, 48), Position = UDim2.new(0, 150, 1, -58), Parent = limitedCard,
			OnClick = function()
				Panels.open("Shop", "limited")
			end,
		})
	end

	local function render()
		body:ClearAllChildren()
		refreshers = {}
		if tab == "buy" then
			renderBuy()
		else
			renderSpend()
		end
		for _, refresh in ipairs(refreshers) do
			refresh()
		end
	end

	local selectTab = Panels.tabs(content, {{"buy", "Ducklings kaufen", 190}, {"spend", "Ducklings ausgeben", 190}}, C.ducklings, function(id: string)
		tab = id
		render()
	end)

	local function refresh()
		balanceLabel.Text = Format.commas(Store.data.ducklings or 0)
		for _, callback in ipairs(refreshers) do
			callback()
		end
	end

	panel.onOpen = function(argument: any)
		selectTab(type(argument) == "string" and argument or tab)
		refresh()
	end
	Store.on("*", function()
		if Panels.isOpen("Ducklings") then
			refresh()
		end
	end)
end

return DucklingsPanel
