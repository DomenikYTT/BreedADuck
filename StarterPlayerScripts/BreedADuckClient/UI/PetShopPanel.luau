-- Pet-Laden: alle Pet Eggs mit sichtbaren Chancen (ergeben je Ei genau 100 %), Bestand und Preis.
-- "Kaufen & knacken" kauft ein Ei und startet sofort das Goldbarren-Knacken.
-- Oeffnen mit Argument: Panels.open("PetShop", "pet_vip") oder {egg = "pet_vip"}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PetData = require(Root.Shared.PetData)
local PetEggData = require(Root.Shared.PetEggData)
local Rarities = require(Root.Shared.Rarities)
local EventData = require(Root.Shared.EventData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)


local Localization = require(Root.Shared:WaitForChild("DisplayText"))


local function t(key: string, ...: any): string
	return Localization.t(key, ...)
end



local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Monetization = require(Systems.Monetization)
local PetCrack = require(Systems.PetCrack)
local Stock = require(Systems.Stock)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local PetShopPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color
local rgb = Color3.fromRGB
local SHOP_COLOR = rgb(255, 120, 170)

-- Bestand (Egg-Stock): (uebrig, Bestand der Runde) je Ei, nil = unbegrenzt
PetShopPanel.stockOf = Stock.left :: ((string) -> (number?, number?))?

local function balance(currency: string): number
	return currency == "coins" and Store.data.coins or (Store.data[currency] or 0)
end

local function lockReason(egg: any): string?
	return PetEggData.lockReason(egg, EventData.active(), Formulas.isVip(Store.data), Monetization.paidRandomAllowed())
end

local UNIT_KEYS = {
	gold = "currency.general.gold",
	candy = "event.candy.candy",
	ducklings = "duck.general.ducklings",
}

local function buyLabel(): string
	return t("market.general.buy") .. " & " .. t("ui.general.crack_open")
end

local function shopOrder(): {string}
	local list = table.clone(PetEggData.ShopOrder)
	-- Event-Eier: das aktive zuerst nach vorne, die anderen als Vorschau dahinter
	local active = EventData.active()
	local activeEgg = active and PetEggData.EventEggs[active]
	if activeEgg then
		table.insert(list, 1, activeEgg)
	end
	for _, id in ipairs(PetEggData.EventOrder) do
		if id ~= activeEgg then
			table.insert(list, id)
		end
	end
	table.insert(list, "pet_lucky")
	return list
end

function PetShopPanel.init()
	local panel = Panels.create("PetShop", t("datalabel.petShopTitle"), SHOP_COLOR)
	local content = panel.content
	local cards = {}
	local selected = "pet_basic"
	local orderKey = ""

	-- Eier-Animation (ruhig und gut erkennbar): alle Eier stehen still in der Vorderansicht und
	-- schweben nur sanft zwei Pixel auf und ab. Kein Drehen, kein Zoomen.
	-- Eine einzige Schleife, die nur laeuft, solange der Laden offen ist.
	local floaters: {any} = {}
	local animConnection: RBXScriptConnection? = nil
	local lastTick = 0
	local refreshNow: () -> () = function() end
	local function animate()
		local now = os.clock()
		-- einmal pro Sekunde: Bestand und Nachschub-Countdown neu anzeigen
		if now - lastTick >= 1 then
			lastTick = now
			refreshNow()
		end
		for _, entry in ipairs(floaters) do
			entry.view.Position = UDim2.fromOffset(8, 4 + math.sin(now * 1.2 + entry.phase) * 2)
			local yaw = 0
			if yaw ~= entry.yaw and entry.camera then
				entry.yaw = yaw
				entry.camera.CFrame = CFrame.lookAt(entry.center + CFrame.Angles(0, yaw, 0) * entry.offset, entry.center)
			end
		end
	end
	local function startAnim()
		if not animConnection then
			animConnection = RunService.RenderStepped:Connect(animate)
		end
	end
	local function stopAnim()
		if animConnection then
			animConnection:Disconnect()
			animConnection = nil
		end
	end

	ShopKit.header(content, t("shop.egg.pet_eggs"), t("shop.egg.pets_are_not_ducks_companions_with_bonuses_crack_eggs_with_gold_bars"), SHOP_COLOR)
	local grid = Kit.new("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 58), Size = UDim2.fromOffset(506, 432), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Color.Muted, Parent = content,
	})
	Kit.pad(grid, 4, 4, 4, 4)
	Kit.grid(grid, Vector2.new(158, 214), 10)

	local detail = Kit.card({Name = "Detail", Position = UDim2.fromOffset(514, 0), Size = UDim2.fromOffset(334, 490), Parent = content}, 18)
	Kit.pad(detail, 12)
	local iconSlot = Kit.frame({Size = UDim2.fromOffset(96, 108), Parent = detail})
	local name = Kit.title({Text = "", TextSize = 21, Position = UDim2.fromOffset(102, 0), Size = UDim2.new(1, -102, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd, Parent = detail})
	local desc = Kit.text({
		Text = "", TextSize = 13, TextColor3 = UI.InkSoft, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(102, 28), Size = UDim2.new(1, -102, 0, 50), Parent = detail,
	})
	local stockLine = Kit.title({Text = "", TextSize = 14, TextColor3 = Color.Blue, Position = UDim2.fromOffset(102, 80), Size = UDim2.new(1, -102, 0, 22), Parent = detail})
	local chancesTitle = Kit.title({Text = t("game.general.chances"), TextSize = 18, Position = UDim2.fromOffset(0, 110), Size = UDim2.new(0.5, 0, 0, 24), Parent = detail})
	local sum = Kit.text({Text = "", TextSize = 12, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 114), Size = UDim2.new(0.5, 0, 0, 20), Parent = detail})
	local chances = Kit.new("ScrollingFrame", {
		Name = "Chances", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 214),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = Color.Muted, Parent = detail,
	})
	local note = Kit.title({Text = "", TextSize = 14, TextColor3 = Color.Red, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 1, -124), Size = UDim2.new(1, 0, 0, 20), Parent = detail})
	local buyOpen = Kit.button({
		Name = "BuyOpen", Text = buyLabel(), Color = SHOP_COLOR, TextSize = 19, Size = UDim2.new(1, 0, 0, 52), Position = UDim2.new(0, 0, 1, -100), Parent = detail, Sound = "claim",
		OnClick = function()
			PetCrack.buyAndOpen(selected, "PetShop")
		end,
	})
	local buyThree = Kit.button({
		Name = "BuyThree", Text = t("market.general.buy_x3"), Color = Color.Teal, TextSize = 16, Size = UDim2.new(0.5, -4, 0, 44), Position = UDim2.new(0, 0, 1, -44), Parent = detail,
		OnClick = function()
			Store.call("BuyPetEgg", selected, 3)
		end,
	})
	local openOwned = Kit.button({
		Name = "OpenOwned", Text = t("ui.general.crack_open"), Color = rgb(255, 176, 30), TextSize = 16, Size = UDim2.new(0.5, -4, 0, 44),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -44), Parent = detail, Sound = "claim",
		OnClick = function()
			PetCrack.open(selected, "PetShop")
		end,
	})

	local function renderChances(egg: any)
		chances:ClearAllChildren()
		Kit.list(chances, false, 6)
		local total = 0
		for order, drop in ipairs(egg.pets) do
			total += drop.chance
			local pet = PetData.get(drop.pet)
			local rarity = Rarities.get(pet.rarity)
			local known = (Store.data.petIndex or {})[pet.id] ~= nil
			local row = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, -8, 0, 56), LayoutOrder = order, Parent = chances})
			Kit.corner(row, 12)
			Kit.stroke(row, rarity.color, 1.5, 0.3)
			Kit.petView(pet.id, {Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(2, 1), Parent = row})
			Kit.title({Text = pet.name .. (known and "" or "  ·  " .. t("game.general.new")), TextSize = 15, TextColor3 = rarity.dark, Position = UDim2.fromOffset(60, 4), Size = UDim2.new(1, -130, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row})
			Kit.text({Text = rarity.label .. " · " .. PetData.bonusText(pet), TextSize = 12, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(60, 25), Size = UDim2.new(1, -130, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row})
			local bar = Kit.bar({Size = UDim2.new(1, -136, 0, 6), Position = UDim2.fromOffset(60, 44), Color = rarity.color, Parent = row})
			bar.set(math.max(0.03, drop.chance / 100))
			Kit.title({
				Text = Format.percent(drop.chance), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(64, 24), Parent = row,
			})
		end
		sum.Text = Format.percent(total)


		local function refreshLanguage()
			chancesTitle.Text = t("data.petEggs.chances")
			buyOpen.setText(t("data.petEggs.buyOpen"))
			buyThree.setText(t("data.petEggs.buyThree"))
			openOwned.setText(t("data.petEggs.crack"))

			-- Grid neu bauen, damit Namen und Karten-Texte die neue Sprache haben
			orderKey = ""
			if Panels.isOpen("PetShop") then
				orderKey = table.concat(shopOrder(), ",")
				buildGrid()
				select(selected)
			end
		end

		Panels.registerLanguageRefresh("PetShopPanel", refreshLanguage)
	end

	-- (Text, ausverkauft?, diesmal gar nicht im Angebot?)
	local function stockText(eggId: string): (string?, boolean, boolean, string?)
		if not PetShopPanel.stockOf then
			return nil, false, false, nil
		end
		local left, max = PetShopPanel.stockOf(eggId)
		if left == nil then
			return nil, false, false, nil
		end
		if max == 0 then
			return t("game.general.this_time_not_in_the_offer"), true, true, nil
		end
		if left <= 0 then
			return t("market.general.sold_out_2"), true, false, nil
		end
		local amount = max and (left .. " / " .. max) or tostring(left)
		return t("market.general.in_stock_value", amount), false, false, "x" .. left
	end

	local function refresh()
		local data = Store.data
		for id, card in pairs(cards) do
			local egg = PetEggData.get(id)
			local reason = lockReason(egg)
			local stock, soldOut, absent, short = stockText(id)
			card.lock.Visible = reason ~= nil
			card.lockText.Text = reason and t(reason) or ""
			card.soldOut.Visible = soldOut and reason == nil
			card.soldOut.Text = absent and string.upper(t("game.general.not_there_this_time")) or t("market.general.sold_out")
			card.stock.Text = (short and not soldOut) and short or ""
			card.stock.Visible = stock ~= nil and not soldOut and reason == nil
			card.stroke.Thickness = id == selected and 4 or 2
			card.price.TextColor3 = balance(egg.currency) >= egg.cost and UI.Ink or Color.Red
			local owned = (data.petEggs or {})[id] or 0
			card.owned.Visible = owned > 0
			card.owned.Text = "x" .. owned
		end
		local egg = PetEggData.get(selected)
		local reason = lockReason(egg)
		local stock, soldOut, absent = stockText(selected)
		local owned = (data.petEggs or {})[selected] or 0
		local unitKey = UNIT_KEYS[egg.currency]
		local unit = unitKey and (" " .. t(unitKey)) or ""
		stockLine.Text = stock and (stock .. "  ·  ⏱ " .. Stock.timer()) or t("currency.general.cracking_value_gold_bars", egg.crackHits)
		stockLine.TextColor3 = soldOut and Color.Red or Color.Blue
		note.Text = reason and ("🔒 " .. t(reason))
			or (absent and t("game.general.not_on_offer_this_time_maybe_in_value", Stock.timer()))
			or (soldOut and t("market.general.sold_out_replenishment_in_value", Stock.timer()) or "")
		local canBuy = not reason and not soldOut and balance(egg.currency) >= egg.cost
		buyOpen.setText(reason and t("game.general.locked")
			or (soldOut and t("market.general.sold_out_2")
				or (buyLabel() .. " " .. Format.short(egg.cost) .. unit)))
		buyOpen.setEnabled(canBuy)
		buyThree.setText("x3  " .. Format.short(egg.cost * 3) .. unit)
		local left = PetShopPanel.stockOf and PetShopPanel.stockOf(selected)
		buyThree.setEnabled(not reason and not soldOut and balance(egg.currency) >= egg.cost * 3 and (left == nil or left >= 3))
		buyThree.Instance.Visible = not egg.paidRandom and not egg.rewardOnly
		openOwned.setText(owned > 0 and t("game.general.cracking_xvalue", owned) or t("inventory.general.none_in_the_inventory"))
		openOwned.setEnabled(owned > 0)
	end

	local function select(id: string)
		selected = id
		-- kleiner Hopser des gewaehlten Eis
		for _, entry in ipairs(floaters) do
			if entry.id == id then
				local hop = entry.view:FindFirstChild("Hop") :: UIScale?
				if hop then
					hop.Scale = 1.14
					TweenService:Create(hop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
				end
			end
		end
		local egg = PetEggData.get(id)
		iconSlot:ClearAllChildren()
		ShopKit.spin(Kit.eggView(egg, {Parent = iconSlot}), 0.7)
		name.Text = egg.nameKey and Localization.t(egg.nameKey) or egg.name or ""
		desc.Text = egg.descKey and Localization.t(egg.descKey) or egg.desc or ""
		renderChances(egg)
		refresh()
	end

	local function buildGrid()
		for _, child in ipairs(grid:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		cards = {}
		floaters = {}
		for index, id in ipairs(shopOrder()) do
			local egg = PetEggData.get(id)
			local rarity = Rarities.get(egg.tier)
			local card = Kit.new("TextButton", {Name = "Egg_" .. id, AutoButtonColor = false, BackgroundColor3 = UI.Card, Text = "", LayoutOrder = index, ClipsDescendants = true, Parent = grid})
			Kit.corner(card, 16)
			ShopKit.gradient(card, {UI.Card, Theme.lighten(rarity.color, 0.75)}, 90)
			local stroke = Kit.stroke(card, rarity.color, 2)
			Kit.interactive(card, 1.04)
			local view = Kit.eggView(egg, {Size = UDim2.new(1, -16, 0, 124), Position = UDim2.fromOffset(8, 4), Parent = card})
			local camera = view.CurrentCamera
			local center = Vector3.new(0, 1.15, 0)
			table.insert(floaters, {
				view = view, id = id, phase = index * 0.9, yaw = 0, camera = camera, center = center,
				offset = camera and (camera.CFrame.Position - center) or Vector3.zero,
			})
			Kit.new("UIScale", {Name = "Hop", Parent = view})
			if Rarities.index(egg.tier) >= 5 then
				ShopKit.sparkles(card, {rarity.color, UI.White}, 5, 2)
			end
			Kit.title({
				Text = egg.nameKey and Localization.t(egg.nameKey) or egg.name or "",
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(4, 130),
				Size = UDim2.new(1, -8, 0, 22),
				Parent = card,
			})
			Kit.chip({Text = rarity.label, Color = rarity.color, TextSize = 11, Height = 17, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), ZIndex = 3, Parent = card})
			local priceRow, price = ShopKit.amountRow(card, egg.currency == "reward" and "gold" or egg.currency, Format.short(egg.cost), {
				Height = 28, TextSize = 19, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 158),
			})
			priceRow.Visible = not egg.rewardOnly
			if egg.rewardOnly then
				Kit.text({Text = t("game.general.rewards"), TextSize = 14, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 160), Size = UDim2.new(1, 0, 0, 24), Parent = card})
			end
			local stock = Kit.chip({Text = "", Color = rgb(60, 140, 230), TextSize = 12, Height = 19, Position = UDim2.fromOffset(6, 6), ZIndex = 3, Parent = card})
			local owned = Kit.chip({Text = "", Color = rgb(52, 48, 78), TextSize = 12, Height = 19, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), ZIndex = 3, Parent = card})
			local soldOut = Kit.outlined({
				Text = t("market_general_sold_out"), TextSize = 26, TextColor3 = rgb(255, 70, 90), TextXAlignment = Enum.TextXAlignment.Center,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.new(1, 0, 0, 34), Rotation = -14, ZIndex = 5, Visible = false, Parent = card,
			}, 3)
			local lock = Kit.new("Frame", {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 6, Parent = card})
			Kit.corner(lock, 16)
			local lockText = Kit.outlined({Text = "", TextSize = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), ZIndex = 7, Parent = lock}, 2)
			card.Activated:Connect(function()
				select(id)
			end)
			cards[id] = {stroke = stroke, price = price, lock = lock, lockText = lockText, soldOut = soldOut, stock = stock, owned = owned}
		end
	end

	refreshNow = refresh
	Stock.onChanged(function()
		if Panels.isOpen("PetShop") then
			refresh()
		end
	end)
	local function refreshLanguage()
		chancesTitle.Text = t("game.general.chances")
		buyThree.setText(t("market.general.buy_x3"))
		openOwned.setText(t("ui.general.crack_open"))

		orderKey = ""
		if Panels.isOpen("PetShop") then
			orderKey = table.concat(shopOrder(), ",")
			buildGrid()
			select(selected) -- ruft refresh() auf und setzt damit auch buyOpen neu
		end
	end

	Panels.registerLanguageRefresh("PetShopPanel", refreshLanguage)

	panel.onOpen = function(argument: any)
		local want = type(argument) == "table" and argument.egg or argument
		local key = table.concat(shopOrder(), ",")
		if key ~= orderKey then
			orderKey = key
			buildGrid()
		end
		select(type(want) == "string" and PetEggData.get(want) and want or (selected or "pet_basic"))
		startAnim()
	end
	panel.onClose = stopAnim
	Store.on("*", function()
		if Panels.isOpen("PetShop") then
			refresh()
		end
	end)
	PetShopPanel.refresh = function()
		if Panels.isOpen("PetShop") then
			refresh()
		end
	end
end

return PetShopPanel
