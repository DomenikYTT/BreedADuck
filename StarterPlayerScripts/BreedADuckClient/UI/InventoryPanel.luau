-- Egg Inventory: Brut-Eier platzieren und Ernte-Eier verkaufen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Rarities = require(Root.Shared.Rarities)
local EggData = require(Root.Shared.EggData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Monetization = require(Systems.Monetization)
local Placement = require(Systems.Placement)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local InventoryPanel = {}

local Color = Kit.Color

local function count(map: any): number
	local total = 0
	for _ in pairs(map) do
		total += 1
	end
	return total
end

function InventoryPanel.init()
	local panel = Panels.create("Inventory", "Eier-Korb", Color.Blue)
	local content = panel.content
	local activeTab = "hatch"
	local body = Kit.frame({Name = "Body", Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), Parent = content})
	local status = Kit.title({
		Text = "", TextSize = 18, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(380, 42), Parent = content,
	})

	local function emptyState(text: string, buttonText: string, onClick: () -> ())
		Kit.title({
			Text = text, TextSize = 24, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 120), Position = UDim2.fromOffset(0, 110), TextWrapped = true, Parent = body,
		})
		Kit.button({
			Name = "Empty", Text = buttonText, Color = Color.Orange, Size = UDim2.fromOffset(260, 62), AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 240), Parent = body, OnClick = onClick,
		})
	end

	local function renderHatch()
		body:ClearAllChildren()
		local data = Store.data
		status.Text = "Brutplätze: " .. count(data.incubating) .. " / " .. Formulas.hatchSlots(data)

		-- Coin-Eier, Pet Eggs, Belohnungs-Eier und Love Eggs (EggData.InventoryOrder)
		local ids = {}
		for _, id in ipairs(EggData.InventoryOrder) do
			if (data.hatchEggs[id] or 0) > 0 then
				table.insert(ids, id)
			end
		end
		if #ids == 0 then
			emptyState("Du hast gerade keine Brut-Eier.", "Zum Eier-Shop", function()
				Panels.open("EggShop")
			end)
			return
		end

		local scroller = Kit.new("ScrollingFrame", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 7, ScrollBarImageColor3 = Color.Muted, Parent = body,
		})
		Kit.pad(scroller, 3)
		Kit.grid(scroller, Vector2.new(158, 214), 11)
		for order, id in ipairs(ids) do
			local egg = EggData.hatch(id)
			local card = Kit.card({Name = "Egg_" .. id, LayoutOrder = order, Parent = scroller})
			Kit.eggView(egg, {Size = UDim2.new(1, -24, 0, 112), Position = UDim2.fromOffset(12, 4), Parent = card})
			Kit.title({
				Text = egg.name, TextSize = (egg.love or #egg.name > 14) and 15 or 18, TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 118), Size = UDim2.new(1, -8, 0, 22), Parent = card,
			})
			Kit.text({
				Text = "Brutzeit " .. Format.time(Formulas.hatchTime(egg, data)), TextSize = 13, TextColor3 = Color.Muted,
				TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 139), Size = UDim2.new(1, -8, 0, 16), Parent = card,
			})
			local amount = Kit.outlined({
				Text = "x" .. data.hatchEggs[id], TextSize = 24, TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(70, 28), Parent = card,
			}, 2.5)
			amount.ZIndex = 3
			Kit.button({
				Name = "Place_" .. id, Text = "Platzieren", Color = Color.Green, TextSize = 19, Size = UDim2.new(1, -20, 0, 46),
				Position = UDim2.fromOffset(10, 160), Parent = card,
				OnClick = function()
					Placement.startEgg(id)
				end,
			})
		end
	end

	local function renderBasket()
		body:ClearAllChildren()
		local data = Store.data
		local total = Formulas.basketValue(data)
		status.Text = Format.short(Formulas.basketCount(data)) .. " Eier im Korb"

		if Formulas.basketCount(data) == 0 then
			emptyState("Dein Korb ist leer. Sammle Eier auf deinem Hof ein!", "Zum Hof", function()
				Panels.close()
				Store.call("Teleport", "plot")
			end)
			return
		end

		local scroller = Kit.new("ScrollingFrame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -72), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 7, ScrollBarImageColor3 = Color.Muted, Parent = body,
		})
		Kit.pad(scroller, 3)
		Kit.list(scroller, false, 7)
		for order, id in ipairs(EggData.LaidOrder) do
			local amount = data.basket[id] or 0
			if amount > 0 then
				local egg = EggData.laid(id)
				local rarity = Rarities.get(egg.rarity)
				local row = Kit.card({Name = "Laid_" .. id, Size = UDim2.new(1, -10, 0, 66), LayoutOrder = order, Parent = scroller})
				Kit.eggView(egg, {Size = UDim2.fromOffset(58, 60), Position = UDim2.fromOffset(8, 3), Parent = row})
				Kit.title({Text = egg.name, TextSize = 20, Position = UDim2.fromOffset(74, 7), Size = UDim2.new(0.5, 0, 0, 26), Parent = row})
				Kit.title({Text = rarity.label, TextSize = 15, TextColor3 = rarity.dark, Position = UDim2.fromOffset(74, 33), Size = UDim2.new(0.5, 0, 0, 22), Parent = row})
				Kit.title({
					Text = "x" .. amount .. "   je " .. Format.short(Formulas.eggValue(id, data)), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right,
					Position = UDim2.new(0.42, 0, 0, 0), Size = UDim2.new(0.58, -194, 1, 0), Parent = row,
				})
				Kit.button({
					Name = "Sell_" .. id, Text = "+" .. Format.short(amount * Formulas.eggValue(id, data)), Color = Color.Green, TextSize = 19,
					Size = UDim2.fromOffset(170, 50), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Parent = row,
					OnClick = function()
						Monetization.sellBasket(id)
					end,
				})
			end
		end
		Kit.button({
			Name = "SellAllEggs", Text = "Alle verkaufen:  +" .. Format.short(total) .. " Coins", Color = Color.Green, TextSize = 23,
			Size = UDim2.new(1, 0, 0, 62), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = body,
			OnClick = function()
				Monetization.sellBasket()
			end,
		})
	end

	local function render()
		if activeTab == "hatch" then
			renderHatch()
		else
			renderBasket()
		end
	end

	local selectTab = Panels.tabs(content, {{"hatch", "Brut-Eier", 180}, {"basket", "Ernte-Korb", 180}}, Color.Blue, function(id: string)
		activeTab = id
		render()
	end)

	panel.onOpen = function(tab: string?)
		selectTab(tab or activeTab)
	end
	-- Jeder Datenschluessel zeichnet nur "seinen" Tab neu. Der Auto-Sammler aendert "basket",
	-- darum bleiben die Brut-Eier-Karten (und ihre Platzieren-Knoepfe) dabei unberuehrt.
	local keyTab = {hatchEggs = "hatch", incubating = "hatch", basket = "basket"}
	for key, tab in pairs(keyTab) do
		Store.on(key, function()
			if Panels.isOpen("Inventory") and activeTab == tab then
				render()
			end
		end)
	end
end

return InventoryPanel
