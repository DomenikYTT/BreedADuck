-- Eier-Laden: Coin-Eier ansehen, Chancen pruefen und kaufen (Pet Eggs haben den eigenen Pet-Laden).
-- Egg-Stock: jede Karte zeigt den Restbestand, ausverkaufte Eier sind gesperrt bis zum Nachschub.
-- Oeffnen mit Argument: Panels.open("EggShop", {tab = "pet", egg = "pet_vip"})
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Rarities = require(Root.Shared.Rarities)
local DuckData = require(Root.Shared.DuckData)
local EggData = require(Root.Shared.EggData)
local EventData = require(Root.Shared.EventData)
local ShopData = require(Root.Shared.ShopData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)

local Store = require(script.Parent.Parent.Systems.Store)
local Monetization = require(script.Parent.Parent.Systems.Monetization)
local Stock = require(script.Parent.Parent.Systems.Stock)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local EggShop = {}

local Color = Kit.Color

local function currencyOf(egg: any): string
	return egg.currency or "coins"
end

local function costOf(egg: any): number
	return egg.currency and egg.cost or egg.price
end

local function balance(currency: string): number
	return currency == "coins" and Store.data.coins or (Store.data[currency] or 0)
end

-- Warum ein Pet Egg gerade nicht kaufbar ist (nil = kaufbar)
local function lockReason(egg: any): string?
	local data = Store.data
	if not egg.currency then
		return data.plotLevel < egg.unlockLevel and ("Ab Hof-Stufe " .. egg.unlockLevel) or nil
	end
	if egg.rewardOnly then
		return "Nur als Belohnung"
	end
	if egg.vipOnly and not Formulas.isVip(data) then
		return "Nur für VIP"
	end
	if egg.eventOnly and EventData.active() ~= egg.eventOnly then
		return "Nur im Candy-Event"
	end
	if egg.paidRandom and not Monetization.paidRandomAllowed() then
		return "In deiner Region nicht verfügbar"
	end
	return nil
end

function EggShop.init()
	local panel = Panels.create("EggShop", "Eier-Laden", Color.Orange)
	local content = panel.content
	local cards = {}
	local tab = "coins"
	local selected = "basic"
	local ticking = false

	local grid = Kit.new("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(506, 436), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Color.Muted, Parent = content,
	})
	Kit.pad(grid, 2)
	Kit.grid(grid, Vector2.new(158, 206), 12)

	local detail = Kit.card({Name = "Detail", Position = UDim2.fromOffset(514, 0), Size = UDim2.fromOffset(334, 490), Parent = content}, 18)
	Kit.pad(detail, 12)
	local detailIcon = Kit.frame({Size = UDim2.fromOffset(92, 104), Parent = detail})
	local detailName = Kit.title({Text = "", TextSize = 23, Position = UDim2.fromOffset(100, 0), Size = UDim2.new(1, -100, 0, 30), Parent = detail})
	local detailDesc = Kit.text({
		Text = "", TextSize = 13, TextColor3 = Color.Muted, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(100, 30), Size = UDim2.new(1, -100, 0, 54), Parent = detail,
	})
	local detailTime = Kit.title({
		Text = "", TextSize = 15, TextColor3 = Color.Blue, Position = UDim2.fromOffset(100, 86), Size = UDim2.new(1, -100, 0, 20), Parent = detail,
	})
	Kit.title({Text = "Schlüpf-Chancen", TextSize = 18, Position = UDim2.fromOffset(0, 112), Size = UDim2.new(1, 0, 0, 24), Parent = detail})
	local detailStock = Kit.title({
		Name = "StockLine", Text = "", TextSize = 14, TextColor3 = Color.Blue, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 115), Size = UDim2.new(0.55, 0, 0, 20), Parent = detail,
	})
	local chances = Kit.new("ScrollingFrame", {
		Name = "Chances", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 252),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5,
		ScrollBarImageColor3 = Color.Muted, Parent = detail,
	})
	local note = Kit.title({
		Text = "", TextSize = 14, TextColor3 = Color.Red, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 0, 1, -84), Size = UDim2.new(1, 0, 0, 22), Parent = detail,
	})
	local function buy(amount: number)
		Store.call("BuyEgg", selected, amount)
	end
	local buyOne = Kit.button({
		Name = "BuyOne", Text = "Kaufen", Color = Color.Green, TextSize = 20, Size = UDim2.new(0.6, -4, 0, 56),
		Position = UDim2.new(0, 0, 1, -56), Parent = detail,
		OnClick = function()
			buy(1)
		end,
	})
	local buyFive = Kit.button({
		Name = "BuyFive", Text = "x5", Color = Color.Teal, TextSize = 20, Size = UDim2.new(0.4, -4, 0, 56),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -56), Parent = detail,
		OnClick = function()
			buy(5)
		end,
	})

	local function renderChances(egg: any)
		chances:ClearAllChildren()
		Kit.list(chances, false, 6)
		for order, entry in ipairs(egg.drops) do
			local info = Rarities.get(entry.rarity)
			local row = Kit.new("Frame", {BackgroundColor3 = Color.CardAlt, Size = UDim2.new(1, -8, 0, 58), LayoutOrder = order, Parent = chances})
			Kit.corner(row, 10)
			Kit.title({
				Text = info.label, TextSize = 17, TextColor3 = info.dark, Position = UDim2.fromOffset(10, 3), Size = UDim2.new(0.6, 0, 0, 22), Parent = row,
			})
			Kit.title({
				Text = Format.percent(entry.chance), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 3), Size = UDim2.new(0.4, 0, 0, 22), Parent = row,
			})
			local bar = Kit.bar({Size = UDim2.new(1, -20, 0, 7), Position = UDim2.fromOffset(10, 27), Color = info.color, Parent = row})
			bar.set(math.max(0.02, entry.chance / 100))
			local names = {}
			for _, duckId in ipairs(entry.ducks) do
				table.insert(names, DuckData.get(duckId).name)
			end
			local share = #names > 1 and (" (je " .. Format.percent(entry.chance / #names) .. ")") or ""
			Kit.text({
				Text = #names > 3 and (#names .. " Enten" .. share) or (table.concat(names, ", ") .. share),
				TextSize = 12, TextColor3 = Color.Muted, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 18), Parent = row,
			})
		end
	end

	local function refresh()
		local data = Store.data
		for id, card in pairs(cards) do
			local egg = EggData.hatch(id)
			local reason = lockReason(egg)
			local text, color, empty = Stock.label(id)
			card.lock.Visible = reason ~= nil
			card.lockText.Text = reason or ""
			card.stock.Visible = text ~= nil and not empty and reason == nil
			card.stock.Text = text or ""
			card.soldOut.Visible = empty and reason == nil
			card.soldOut.Text = text == "AUSVERKAUFT" and "SOLD OUT" or "NICHT DA"
			card.stroke.Color = id == selected and Color.Orange or (card.rarity or Color.Line)
			card.stroke.Thickness = id == selected and 4 or 2
			card.price.TextColor3 = balance(currencyOf(egg)) >= costOf(egg) and Color.Ink or Color.Red
		end
		local egg = EggData.hatch(selected)
		local currency = currencyOf(egg)
		local cost = costOf(egg)
		local reason = lockReason(egg)
		local unit = currency == "coins" and "" or (" " .. ((ShopData.Currencies :: any)[currency] or {name = ""}).name)
		local left, max = Stock.left(selected)
		local soldOut = left ~= nil and left <= 0
		if left == nil then
			detailStock.Text = ""
		elseif max == 0 then
			detailStock.Text = "Diesmal nicht da · ⏱ " .. Stock.timer()
		elseif soldOut then
			detailStock.Text = "AUSVERKAUFT · ⏱ " .. Stock.timer()
		else
			detailStock.Text = "Auf Lager: " .. left .. " / " .. max .. "  ·  ⏱ " .. Stock.timer()
		end
		detailStock.TextColor3 = soldOut and Color.Red or Color.Blue
		note.Text = reason and ("🔒 " .. reason)
			or (soldOut and (max == 0 and ("Diesmal nicht im Angebot – vielleicht in " .. Stock.timer() .. "!") or ("Ausverkauft – Nachschub in " .. Stock.timer())))
			or ""
		buyOne.setText(reason and "Gesperrt" or (soldOut and "Ausverkauft" or ("Kaufen  " .. Format.short(cost) .. unit)))
		buyFive.setText("x5  " .. Format.short(cost * 5))
		buyOne.setEnabled(not reason and not soldOut and balance(currency) >= cost)
		buyFive.setEnabled(not reason and not soldOut and (left == nil or left >= 5) and balance(currency) >= cost * 5)
		buyFive.Instance.Visible = not egg.paidRandom
	end

	local function select(id: string)
		selected = id
		local egg = EggData.hatch(id)
		detailIcon:ClearAllChildren()
		ShopKit.spin(Kit.eggView(egg, {Parent = detailIcon}), 0.7)
		detailName.Text = egg.name
		detailDesc.Text = egg.desc
		detailTime.Text = "Brutzeit: " .. Format.time(Formulas.hatchTime(egg, Store.data))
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
		local order = tab == "pet" and EggData.PetOrder or EggData.HatchOrder
		for index, id in ipairs(order) do
			local egg = EggData.hatch(id)
			local rarity = egg.tier and Rarities.get(egg.tier) or nil
			local card = Kit.new("TextButton", {
				Name = "Egg_" .. id, AutoButtonColor = false, BackgroundColor3 = Color.Card, Text = "", LayoutOrder = index, Parent = grid,
			})
			Kit.corner(card, 16)
			if rarity then
				ShopKit.gradient(card, {Color.Card, Kit.Theme.lighten(rarity.color, 0.8)}, 90)
			end
			local stroke = Kit.stroke(card, rarity and rarity.color or Color.Line, 2)
			Kit.interactive(card, 1.04)
			Kit.eggView(egg, {Size = UDim2.new(1, -16, 0, 128), Position = UDim2.fromOffset(8, 4), Parent = card})
			Kit.title({
				Text = egg.name, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 134), Size = UDim2.new(1, -8, 0, 24), Parent = card,
			})
			if rarity then
				Kit.chip({Text = rarity.label, Color = rarity.color, TextSize = 11, Height = 18, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), ZIndex = 3, Parent = card})
			end
			local priceRow, price = ShopKit.amountRow(card, currencyOf(egg), Format.short(costOf(egg)), {
				Height = 28, TextSize = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 164),
			})
			priceRow.Visible = not egg.rewardOnly
			local stock = Kit.chip({Text = "", Color = Color3.fromRGB(60, 140, 230), TextSize = 12, Height = 19, Position = UDim2.fromOffset(6, 6), ZIndex = 3, Parent = card})
			local soldOut = Kit.outlined({
				Text = "SOLD OUT", TextSize = 26, TextColor3 = Color3.fromRGB(255, 70, 90), TextXAlignment = Enum.TextXAlignment.Center,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.new(1, 0, 0, 34), Rotation = -14, ZIndex = 5, Visible = false, Parent = card,
			}, 3)
			local lock = Kit.new("Frame", {
				BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3, Parent = card,
			})
			Kit.corner(lock, 16)
			local lockText = Kit.outlined({
				Text = "", TextSize = 18, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), ZIndex = 4, Parent = lock,
			}, 2)
			card.Activated:Connect(function()
				select(id)
			end)
			cards[id] = {stroke = stroke, price = price, lock = lock, lockText = lockText, rarity = rarity and rarity.color, stock = stock, soldOut = soldOut}
		end
	end

	local selectTab = Panels.tabs(content, {{"coins", "Enten-Eier", 170}, {"pet", "Pet Eggs ›", 170}}, Color.Orange, function(id: string)
		if id == "pet" then
			-- Pet Eggs haben einen eigenen Laden (Pets statt Enten)
			task.defer(function()
				Panels.open("PetShop")
			end)
			return
		end
		if id ~= tab then
			tab = id
			buildGrid()
			select(tab == "pet" and EggData.PetOrder[1] or EggData.HatchOrder[1])
		end
	end)
	Kit.text({
		Text = "Pet Eggs kosten Gold, Candy oder Ducklings.", TextSize = 14, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0, 506, 0, 12), Size = UDim2.fromOffset(150, 22), TextWrapped = true, Parent = content,
	}).Visible = false

	buildGrid()
	panel.onOpen = function(argument: any)
		if type(argument) == "table" and argument.tab == "pet" then
			task.defer(function()
				Panels.open("PetShop", argument.egg)
			end)
			return
		end
		local wantTab = "coins"
		local wantEgg = selected
		if type(argument) == "table" then
			wantEgg = argument.egg or wantEgg
		end
		if wantTab ~= tab then
			tab = wantTab
			buildGrid()
		end
		selectTab(tab)
		local egg = EggData.hatch(wantEgg)
		local valid = egg and ((tab == "pet") == (egg.pet == true)) and not egg.love
		select(valid and wantEgg or (tab == "pet" and EggData.PetOrder[1] or EggData.HatchOrder[1]))
		-- Countdown bis zum Nachschub: jede Sekunde neu, solange der Laden offen ist
		if not ticking then
			ticking = true
			task.spawn(function()
				while Panels.isOpen("EggShop") do
					task.wait(1)
					if Panels.isOpen("EggShop") then
						refresh()
					end
				end
				ticking = false
			end)
		end
	end
	Store.on("*", function()
		if Panels.isOpen("EggShop") then
			refresh()
		end
	end)
	Stock.onChanged(function()
		if Panels.isOpen("EggShop") then
			refresh()
		end
	end)
end

return EggShop
