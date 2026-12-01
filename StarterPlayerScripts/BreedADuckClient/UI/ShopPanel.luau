-- Haupt-Shop (Redesign 2026-11): kraeftige Kacheln mit Kontur, Streifen und Glitzer auf Teichblau.
-- Bereiche: Featured (Tagesgeschenk, Bestseller, Wochen-Deko), Gamepasses, VIP, Ducklings, Pet Eggs,
-- Boosts, Limitiert, Event-Shop. Oeffnen: Knopf "Shop" oder Panels.open("Shop", kategorie).
-- Alle Kaeufe laufen ueber den Server (BuyShopItem / ClaimDaily) bzw. Roblox-Kaufdialoge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local Rarities = require(Shared.Rarities)
local EggData = require(Shared.EggData)
local DecorData = require(Shared.DecorData)
local DisplayText = require(Shared.DisplayText)
local ShopData = require(Shared.ShopData)
local EventData = require(Shared.EventData)
local CandyData = require(Shared.CandyData)
local VipData = require(Shared.VipData)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local MonetizationData = require(Shared.MonetizationData)
local ProgressData = require(Shared.ProgressData)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Monetization = require(Systems.Monetization)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local ShopPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb

local INK = rgb(24, 20, 44)
local SOFT = rgb(232, 236, 252)
local BUY = rgb(72, 204, 92)
local POND_TOP, POND_BOTTOM = rgb(98, 178, 248), rgb(46, 112, 210)

local CATEGORIES = {
	{id = "featured", label = "Featured", icon = "cat_featured", color = rgb(244, 70, 128), tag = "NEU!"},
	{id = "passes", label = "Gamepasses", icon = "cat_passes", color = rgb(255, 146, 36)},
	{id = "vip", label = "VIP", icon = "cat_vip", color = rgb(232, 172, 24)},
	{id = "ducklings", label = "Ducklings", icon = "cat_ducklings", color = rgb(124, 70, 226)},
	{id = "eggs", label = "Pet Eggs", icon = "cat_eggs", color = rgb(46, 160, 236)},
	{id = "boosts", label = "Boosts", icon = "cat_boosts", color = rgb(60, 184, 84)},
	{id = "limited", label = "Limitiert", icon = "cat_limited", color = rgb(28, 166, 168)},
	{id = "event", label = "Event-Shop", icon = "cat_event", color = rgb(255, 100, 184)},
}
local SIDEBAR = 184
local TOPBAR = 44

local function isCandyEvent(): boolean
	return EventData.active() == CandyData.EVENT_ID
end

local refreshers: {() -> ()} = {}
local function onRefresh(callback: () -> ())
	table.insert(refreshers, callback)
	callback()
end

local function buy(category: string, id: string)
	Store.call("BuyShopItem", category, id)
end

local selectCategory: (string?) -> () = function() end

-- Bausteine ---------------------------------------------------------------------------------
-- Weisser Titel mit dunkler Kante
local function bigText(props: any): TextLabel
	local merged: any = {TextColor3 = UI.White, FontFace = Theme.Font.Display, TextXAlignment = Enum.TextXAlignment.Left}
	for key, value in pairs(props) do
		merged[key] = value
	end
	local edge, thick = merged.Edge, merged.Thick
	merged.Edge, merged.Thick = nil, nil
	local label = Kit.title(merged)
	Kit.stroke(label, edge or INK, thick or 2.5, 0)
	return label
end

-- Heller Fliesstext fuer dunkle Kacheln
local function softText(props: any): TextLabel
	local merged: any = {TextColor3 = SOFT, TextSize = 13, FontFace = Theme.Font.Bold, TextYAlignment = Enum.TextYAlignment.Top}
	for key, value in pairs(props) do
		merged[key] = value
	end
	return Kit.text(merged)
end

-- Kachel: dunkle Kante, Farbverlauf, helle Innenkante, Punkte und Eck-Streifen. Rueckgabe: Flaeche, Halter
local function tile(props: any): (Frame, Frame)
	local color: Color3 = props.Color
	local r = props.Radius or 16
	local holder = Kit.new("Frame", {
		Name = props.Name or "Tile", BackgroundColor3 = Theme.darken(color, 0.68), Size = props.Size, Position = props.Position,
		AnchorPoint = props.AnchorPoint, LayoutOrder = props.LayoutOrder, Parent = props.Parent,
	})
	Kit.corner(holder, r + 3)
	local face = Kit.new("Frame", {Name = "Face", BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), Parent = holder})
	Kit.corner(face, r)
	ShopKit.gradient(face, {Theme.lighten(color, 0.14), color, Theme.darken(color, 0.42)}, 90)
	Kit.stroke(face, Theme.lighten(color, 0.42), 2, 0.1)
	Kit.pattern(face, "Dots", {tile = 14, transparency = 0.9, radius = r})
	Kit.pattern(face, "Stripes", {Size = UDim2.fromOffset(86, 56), Position = UDim2.fromOffset(4, 4), tile = 26, transparency = 0.7, fade = {0, 1}, rotation = 35, radius = math.max(4, r - 4)})
	Kit.pattern(face, "Stripes", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(64, 42), tile = 26, transparency = 0.7, fade = {1, 0}, rotation = 35, radius = math.max(4, r - 4)})
	return face, holder
end

-- Schraeges Etikett ("NEU!", "BELIEBT", "+24% MEHR")
local function tag(parent: Instance, text: string, color: Color3, props: any?): Frame
	local p = props or {}
	local pill = Kit.new("Frame", {
		Name = "Tag", BackgroundColor3 = color, Size = UDim2.fromOffset(0, p.Height or 24), AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = p.AnchorPoint, Position = p.Position, Rotation = p.Rotation or 0, ZIndex = p.ZIndex or 6, Parent = parent,
	})
	Kit.corner(pill, 999)
	Kit.new("UIStroke", {Color = Theme.darken(color, 0.62), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = pill})
	Kit.pad(pill, 0, 10, 0, 10)
	bigText({
		Text = text, TextSize = p.TextSize or 14, Size = UDim2.fromOffset(0, p.Height or 24), AutomaticSize = Enum.AutomaticSize.X,
		TextXAlignment = Enum.TextXAlignment.Center, Edge = Theme.darken(color, 0.62), Thick = 2, ZIndex = (p.ZIndex or 6) + 1, Parent = pill,
	})
	return pill
end

local function buyButton(parent: Instance, props: any): any
	return Kit.button({
		Name = props.Name or "Buy", Text = props.Text or "Kaufen", Color = props.Color or BUY, TextSize = props.TextSize or 18,
		Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = parent, OnClick = props.OnClick,
	})
end

-- Scrollende Seite mit vertikaler Liste
local function page(main: Frame): ScrollingFrame
	local scroll = Kit.new("ScrollingFrame", {
		Name = "Page", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, TOPBAR + 2), Size = UDim2.new(1, 0, 1, -(TOPBAR + 2)),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6,
		ScrollBarImageColor3 = rgb(255, 255, 255), ScrollBarImageTransparency = 0.3, Parent = main,
	})
	Kit.pad(scroll, 2, 10, 10, 4)
	Kit.list(scroll, false, 10)
	return scroll
end

-- Bereichs-Ueberschrift: Icon, grosser Titel, Untertitel
local function section(parent: Instance, order: number, icon: string, title: string, subtitle: string?): TextLabel?
	local row = Kit.frame({Name = "Section", Size = UDim2.new(1, 0, 0, subtitle and 58 or 40), LayoutOrder = order, Parent = parent})
	Kit.icon(icon, {Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(-4, -4), Parent = row})
	bigText({Text = title, TextSize = 30, Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -46, 0, 36), Thick = 3, Parent = row})
	if subtitle then
		return bigText({Text = subtitle, TextSize = 14, TextColor3 = rgb(255, 240, 190), Position = UDim2.fromOffset(48, 34), Size = UDim2.new(1, -48, 0, 20), Thick = 1.6, Parent = row})
	end
	return nil
end

local function grid(parent: Instance, order: number, cell: Vector2, gap: number?): Frame
	local holder = Kit.frame({Name = "Grid", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = parent})
	Kit.grid(holder, cell, gap or 10)
	return holder
end

-- Ducklings-Pakete: Mehrwert gegenueber dem kleinsten Paket
local function bonusPercent(product: any): number
	local base = MonetizationData.Products[1]
	local rate = product.amount / product.price
	local baseRate = base.amount / base.price
	return math.floor((rate / baseRate - 1) * 100 + 0.5)
end

local renderers = {}

-- Featured ------------------------------------------------------------------------------------
local function dailyStrip(parent: Instance, order: number)
	local face = tile({Name = "DailyGift", Color = rgb(64, 176, 70), Size = UDim2.new(1, -4, 0, 168), LayoutOrder = order, Parent = parent})
	local gift = Kit.icon("gift", {Size = UDim2.fromOffset(112, 112), Position = UDim2.fromOffset(6, 28), Parent = face})
	ShopKit.bob(gift, 0.06, 2.2)
	bigText({Text = "Tägliches Geschenk", TextSize = 24, TextColor3 = rgb(255, 232, 110), Position = UDim2.fromOffset(122, 6), Size = UDim2.fromOffset(300, 30), Edge = rgb(20, 70, 24), Thick = 3, Parent = face})
	local row = Kit.frame({Position = UDim2.fromOffset(120, 40), Size = UDim2.fromOffset(384, 110), Parent = face})
	Kit.list(row, true, 4)
	local days = {}
	for day, extra in ipairs(ProgressData.DailyExtra) do
		local special = day == #ProgressData.DailyExtra
		local dayFace, dayHolder = tile({Name = "Day" .. day, Color = special and rgb(150, 80, 230) or rgb(40, 130, 52), Radius = 10, Size = UDim2.fromOffset(52, 106), LayoutOrder = day, Parent = row})
		bigText({Text = "TAG " .. day, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 3), Thick = 1.6, Parent = dayFace})
		local kind, amount = "gold", ""
		if extra.duck then
			kind, amount = "duck", "Sunny"
		elseif extra.egg then
			kind, amount = "petegg", (extra.amount or 1) .. "x"
		elseif extra.ducklings then
			kind, amount = "ducklings", tostring(extra.ducklings)
		elseif extra.gold then
			kind, amount = "gold", tostring(extra.gold)
		end
		Kit.icon(kind, {Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(2, 22), Parent = dayFace})
		bigText({Text = amount, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 0, 20), Thick = 2, Parent = dayFace})
		local check = Kit.new("TextLabel", {
			BackgroundColor3 = BUY, Text = "✓", FontFace = Theme.Font.Display, TextSize = 16, TextColor3 = UI.White, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(24, 24), ZIndex = 4, Visible = false, Parent = dayHolder,
		})
		Kit.round(check)
		Kit.new("UIStroke", {Color = UI.White, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = check})
		local glow = Kit.new("UIStroke", {Color = rgb(255, 226, 80), Thickness = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = dayHolder})
		local pop = Kit.new("UIScale", {Parent = dayHolder})
		days[day] = {check = check, glow = glow, pop = pop, holder = dayHolder}
	end
	local status = bigText({Text = "", TextSize = 15, TextColor3 = rgb(255, 240, 190), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 30), Size = UDim2.fromOffset(110, 20), Thick = 1.6, Parent = face})
	local timer = bigText({Text = "", TextSize = 24, TextColor3 = rgb(255, 232, 110), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 52), Size = UDim2.fromOffset(110, 30), Thick = 2.5, Parent = face})
	local claim = buyButton(face, {
		Name = "ClaimDaily", Text = "Abholen!", Color = rgb(255, 196, 40), TextSize = 18, Size = UDim2.fromOffset(110, 48), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12),
		OnClick = function(enabled: boolean)
			if enabled then
				Store.call("ClaimDaily")
			else
				Panels.open("Daily")
			end
		end,
	})
	local pulse = 0
	onRefresh(function()
		local data = Store.data
		local now = os.time()
		local available = Formulas.dailyAvailable(data, now)
		local current = Formulas.nextDailyIndex(data, now)
		pulse += 1
		for day, entry in pairs(days) do
			local claimed = day < current or (day == current and not available)
			local today = day == current and available
			entry.check.Visible = claimed
			entry.glow.Thickness = today and 3 or 0
			if today then
				entry.pop.Scale = 0.96
				TweenService:Create(entry.pop, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.06}):Play()
			else
				entry.pop.Scale = 1
			end
		end
		if available then
			status.Text = "Tag " .. current .. " wartet!"
			timer.Text = "JETZT"
			claim.setText("Abholen!")
			claim.setEnabled(true)
		else
			status.Text = "Nächstes in"
			timer.Text = ShopKit.time((Formulas.dailyDay(now) + 1) * 86400 - now)
			claim.setText("Details")
			claim.setEnabled(false)
		end
	end)
end

local function vipCard(parent: Instance, order: number)
	local face = tile({Name = "FeaturedVip", Color = rgb(112, 54, 210), Size = UDim2.fromOffset(300, 252), LayoutOrder = order, Parent = parent})
	ShopKit.sparkles(face, {C.vip, rgb(255, 236, 150), rgb(190, 150, 255)}, 10)
	tag(face, "BELIEBT", rgb(240, 60, 110), {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -8), Rotation = 8})
	local crown = Kit.icon("pass_vip", {Size = UDim2.fromOffset(112, 112), Position = UDim2.fromOffset(4, 30), Parent = face})
	ShopKit.bob(crown, 0.05, 1.8)
	bigText({Text = "VIP", TextSize = 40, TextColor3 = rgb(255, 220, 90), Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(200, 44), Edge = rgb(70, 30, 0), Thick = 3, Parent = face})
	local perks = Kit.frame({Position = UDim2.fromOffset(122, 50), Size = UDim2.new(1, -132, 0, 110), Parent = face})
	Kit.list(perks, false, 4)
	for index, perk in ipairs(VipData.Perks) do
		if index > 4 then
			break
		end
		softText({Text = "• " .. perk.title, TextSize = 13, Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Center, LayoutOrder = index, Parent = perks})
	end
	local button = buyButton(face, {
		Name = "BuyVip", Text = "", Color = C.vip, Size = UDim2.new(1, -24, 0, 50), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12),
		OnClick = function()
			if Monetization.owns("vip") then
				Panels.open("Vip")
			else
				selectCategory("vip")
			end
		end,
	})
	onRefresh(function()
		button.setText(Monetization.owns("vip") and "✓ VIP-Menü" or ("VIP ansehen  " .. Monetization.priceText("vip")))
	end)
end

local function bestPackCard(parent: Instance, order: number)
	local best = MonetizationData.Products[1]
	for _, product in ipairs(MonetizationData.Products) do
		if product.tag == "Bester Wert" then
			best = product
		end
	end
	local face = tile({Name = "FeaturedPack", Color = rgb(226, 150, 20), Size = UDim2.fromOffset(300, 252), LayoutOrder = order, Parent = parent})
	tag(face, "BESTER WERT", rgb(240, 60, 110), {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -8), Rotation = 8})
	tag(face, "+" .. bonusPercent(best) .. "% MEHR", BUY, {Position = UDim2.fromOffset(14, 52), TextSize = 13})
	bigText({Text = "Ducklings-Paket", TextSize = 26, Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(240, 34), Edge = rgb(90, 50, 0), Thick = 3, Parent = face})
	local icon = Kit.icon("ducklings", {Size = UDim2.fromOffset(120, 120), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 40), Parent = face})
	ShopKit.bob(icon, 0.06, 2.4)
	bigText({Text = "+" .. Format.commas(best.amount), TextSize = 42, TextColor3 = rgb(255, 236, 140), Position = UDim2.fromOffset(14, 92), Size = UDim2.fromOffset(170, 48), Edge = rgb(90, 50, 0), Thick = 3.5, Parent = face})
	softText({Text = "Premium-Währung für Pet Eggs, Boosts und Deko.", Position = UDim2.fromOffset(14, 142), Size = UDim2.fromOffset(160, 40), Parent = face})
	local button = buyButton(face, {
		Name = "BuyBestPack", Text = "", Size = UDim2.new(1, -24, 0, 50), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12),
		OnClick = function()
			Monetization.buyProduct(best.key)
		end,
	})
	onRefresh(function()
		button.setText(Monetization.available(best.key) and Monetization.priceText(best.key) or "Bald")
	end)
end

local function limitedTeaser(parent: Instance, order: number)
	local row = Kit.frame({Name = "LimitedRow", Size = UDim2.new(1, 0, 0, 150), LayoutOrder = order, Parent = parent})
	Kit.list(row, true, 10)
	for index, id in ipairs(ShopData.limitedFor(ShopData.week(os.time()))) do
		local def = DecorData.get(id)
		local face, holder = tile({Name = "Teaser_" .. id, Color = rgb(28, 166, 168), Size = UDim2.fromOffset(196, 146), LayoutOrder = index, Parent = row})
		local view = ShopKit.decorView(id, {Size = UDim2.new(1, -12, 0, 88), Position = UDim2.fromOffset(6, 4), Parent = face})
		if view:IsA("ViewportFrame") then
			ShopKit.spin(view :: ViewportFrame, 0.5)
		end
		bigText({Text = def.name, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Position = UDim2.fromOffset(4, 92), Size = UDim2.new(1, -8, 0, 20), Thick = 2, Parent = face})
		ShopKit.amountRow(face, def.currency, def.price, {Height = 24, TextSize = 18, TextColor3 = UI.White, Stroke = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 114)})
		local hit = Kit.new("TextButton", {BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = holder})
		Kit.interactive(hit, 1.03)
		hit.Activated:Connect(function()
			selectCategory("limited")
		end)
	end
end

function renderers.featured(main: Frame)
	local scroll = page(main)
	section(scroll, 1, "cat_featured", "Featured", "Tägliches Geschenk, Bestseller und die Deko der Woche")
	dailyStrip(scroll, 2)
	local pair = Kit.frame({Name = "Pair", Size = UDim2.new(1, 0, 0, 256), LayoutOrder = 3, Parent = scroll})
	Kit.list(pair, true, 12)
	vipCard(pair, 1)
	bestPackCard(pair, 2)
	local sub = section(scroll, 4, "cat_limited", "Diese Woche limitiert", "")
	onRefresh(function()
		if sub then
			sub.Text = "Neue Artikel in " .. ShopKit.time(ShopData.weekEnds(os.time()) - os.time())
		end
	end)
	limitedTeaser(scroll, 5)
end

-- Gamepasses ------------------------------------------------------------------------------------
function renderers.passes(main: Frame)
	local scroll = page(main)
	section(scroll, 1, "cat_passes", "Gamepasses", "Einmal kaufen – für immer freigeschaltet.")
	local holder = grid(scroll, 2, Vector2.new(306, 156))
	for order, pass in ipairs(MonetizationData.Passes) do
		local face = tile({Name = "Pass_" .. pass.key, Color = Theme.darken(pass.color, 0.12), LayoutOrder = order, Parent = holder})
		local iconTile = Kit.new("Frame", {BackgroundColor3 = UI.White, Position = UDim2.fromOffset(10, 12), Size = UDim2.fromOffset(84, 84), Parent = face})
		Kit.corner(iconTile, 16)
		ShopKit.gradient(iconTile, {Theme.lighten(pass.color, 0.55), Theme.lighten(pass.color, 0.2)}, 90)
		Kit.new("UIStroke", {Color = Theme.darken(pass.color, 0.62), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = iconTile})
		Kit.gloss(iconTile, 16, 0.3)
		Kit.icon(pass.icon, {Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, -6), Parent = iconTile})
		if pass.badge then
			tag(iconTile, pass.badge, rgb(240, 60, 110), {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -8, 1, 8), Rotation = -8, TextSize = 14, Height = 22, ZIndex = 4})
		end
		local owned = Kit.new("TextLabel", {
			BackgroundColor3 = BUY, Text = "✓", FontFace = Theme.Font.Display, TextSize = 18, TextColor3 = UI.White,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(28, 28), ZIndex = 3, Visible = false, Parent = iconTile,
		})
		Kit.round(owned)
		Kit.new("UIStroke", {Color = UI.White, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = owned})
		bigText({Text = pass.name, TextSize = 21, Position = UDim2.fromOffset(104, 8), Size = UDim2.new(1, -112, 0, 26), Edge = Theme.darken(pass.color, 0.65), Thick = 2.5, Parent = face})
		softText({Text = pass.short, Position = UDim2.fromOffset(104, 36), Size = UDim2.new(1, -112, 0, 54), Parent = face})
		local button = buyButton(face, {
			Name = "BuyPass_" .. pass.key, Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 1, -52),
			OnClick = function()
				if pass.key == "vip" and not Monetization.owns("vip") then
					selectCategory("vip")
				elseif Monetization.owns(pass.key) then
					if pass.key == "vip" then
						Panels.open("Vip")
					elseif pass.key == "quicksell" then
						Panels.open("Ducks", "quicksell")
					elseif pass.petSlot then
						Panels.open("PetSlots", pass.petSlot)
					end
				elseif pass.petSlot and pass.petSlot > 3 and not Monetization.owns("petslot3") then
					Panels.open("PetSlots", 3)
				else
					Monetization.buyPass(pass.key)
				end
			end,
		})
		onRefresh(function()
			local has = Monetization.owns(pass.key)
			owned.Visible = has
			if has then
				button.setText(pass.key == "quicksell" and "✓ Aktiv · Öffnen" or (pass.key == "vip" and "✓ VIP-Menü"
					or (pass.key == "autocollect" and "✓ Gekauft · aktiv" or (pass.petSlot and "✓ Gekauft · Pet-Plätze" or "✓ Gekauft"))))
				button.setColor(rgb(120, 200, 130))
			elseif not Monetization.available(pass.key) then
				button.setText("Bald verfügbar")
				button.setColor(UI.Disabled)
			elseif pass.petSlot and pass.petSlot > 3 and not Monetization.owns("petslot3") then
				button.setText("Erst Pet-Slot 3")
				button.setColor(UI.Disabled)
			else
				button.setText((pass.key == "vip" and "Ansehen  " or "Kaufen  ") .. Monetization.priceText(pass.key))
				button.setColor(pass.key == "vip" and C.vipViolet or BUY)
			end
		end)
	end
end

-- VIP (eigene Buehne) ---------------------------------------------------------------------------
function renderers.vip(main: Frame)
	local banner = Kit.new("Frame", {Name = "VipBanner", BackgroundColor3 = UI.White, Position = UDim2.fromOffset(0, TOPBAR + 4), Size = UDim2.new(1, -6, 1, -(TOPBAR + 8)), ClipsDescendants = true, Parent = main})
	Kit.corner(banner, 20)
	ShopKit.gradient(banner, {rgb(44, 22, 84), C.vipBlack, rgb(70, 30, 120)}, 120)
	Kit.new("UIStroke", {Color = C.vip, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = banner})
	Kit.pattern(banner, "Stripes", {Size = UDim2.fromOffset(160, 100), Position = UDim2.fromOffset(4, 4), tile = 30, transparency = 0.85, fade = {0, 1}, rotation = 35, color = C.vip, radius = 16})
	ShopKit.sparkles(banner, {C.vip, rgb(255, 236, 150), rgb(190, 150, 255)}, 22)
	local crown = Kit.icon("cat_vip", {Size = UDim2.fromOffset(200, 200), Position = UDim2.fromOffset(14, 6), Parent = banner})
	ShopKit.spin(crown, 0.9)
	local title = Kit.title({
		Text = "VIP", TextSize = 76, FontFace = Theme.Font.Display, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(14, 196), Size = UDim2.fromOffset(200, 76), Parent = banner,
	})
	Kit.stroke(title, rgb(110, 60, 0), 4, 0)
	local gradient = ShopKit.gradient(title, {rgb(255, 236, 150), C.vip, rgb(255, 250, 220), C.vip, rgb(255, 236, 150)}, 0)
	ShopKit.shimmer(gradient, 0.5)
	local priceLabel = bigText({
		Text = "", TextSize = 26, TextColor3 = rgb(255, 226, 120), TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(14, 274), Size = UDim2.fromOffset(200, 30), Edge = rgb(60, 20, 90), Parent = banner,
	})
	local cta = Kit.button({
		Name = "BuyVip", Text = "", Color = C.vip, TextSize = 20, Size = UDim2.fromOffset(200, 56), Position = UDim2.fromOffset(14, 312), Parent = banner,
		OnClick = function()
			if Monetization.owns("vip") then
				Panels.open("Vip")
			else
				Monetization.buyPass("vip")
			end
		end,
	})
	local perks = Kit.frame({Position = UDim2.fromOffset(228, 14), Size = UDim2.new(1, -240, 1, -28), Parent = banner})
	bigText({Text = "Deine VIP-Vorteile", TextSize = 24, TextColor3 = rgb(255, 222, 110), Size = UDim2.new(1, 0, 0, 32), Edge = rgb(60, 20, 90), Parent = perks})
	local list = Kit.frame({Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), Parent = perks})
	Kit.grid(list, Vector2.new(184, 50), 8)
	for order, perk in ipairs(VipData.Perks) do
		local row = Kit.new("Frame", {BackgroundColor3 = rgb(60, 34, 104), LayoutOrder = order, Parent = list})
		Kit.corner(row, 12)
		Kit.new("UIStroke", {Color = C.vip, Thickness = 2, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = row})
		Kit.icon(perk.icon, {Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(3, 4), Parent = row})
		bigText({Text = perk.title, TextSize = 14, TextWrapped = true, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -52, 1, 0), Edge = rgb(30, 10, 50), Thick = 1.6, Parent = row})
	end
	onRefresh(function()
		local owned = Monetization.owns("vip")
		priceLabel.Text = owned and "Du bist VIP!" or (Monetization.price("vip") .. " Robux · für immer")
		if owned then
			cta.setText("VIP-Menü öffnen")
		elseif not Monetization.available("vip") then
			cta.setText("Bald verfügbar")
		else
			cta.setText("VIP kaufen  " .. Monetization.priceText("vip"))
		end
	end)
end

-- Ducklings ---------------------------------------------------------------------------------------
-- Alte Karten (helles Design) bleiben fuer andere Fenster erhalten
local function ducklingCards(parent: Instance, width: number, height: number)
	local row = Kit.frame({Size = UDim2.new(1, 0, 0, height), Parent = parent})
	Kit.list(row, true, 12, Enum.HorizontalAlignment.Center)
	for order, product in ipairs(MonetizationData.Products) do
		local card = Kit.new("Frame", {Name = "Pack_" .. product.key, BackgroundColor3 = UI.White, Size = UDim2.fromOffset(width, height), LayoutOrder = order, ClipsDescendants = true, Parent = row})
		Kit.corner(card, 18)
		ShopKit.gradient(card, {rgb(150, 100, 250), C.ducklings, rgb(70, 30, 150)}, 90)
		Kit.stroke(card, C.ducklingsGold, 2.5, 0)
		if product.tag then
			ShopKit.ribbon(card, product.tag, C.ducklingsGold)
		end
		local iconSize = 58 + order * 12
		local icon = Kit.icon("ducklings", {Size = UDim2.fromOffset(iconSize, iconSize), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 82), Parent = card})
		ShopKit.bob(icon, 0.05, 2 + order * 0.3)
		local amount = Kit.title({
			Text = Format.commas(product.amount), TextSize = 30, FontFace = Theme.Font.Display, TextColor3 = rgb(255, 230, 130), TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 0, 0, 150), Size = UDim2.new(1, 0, 0, 34), Parent = card,
		})
		Kit.stroke(amount, rgb(60, 20, 110), 2.5, 0)
		Kit.title({Text = "Ducklings", TextSize = 15, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 0, 184), Size = UDim2.new(1, 0, 0, 20), Parent = card})
		local button = Kit.button({
			Name = "BuyPack", Text = "", Color = C.ducklingsGold, TextSize = 19, Size = UDim2.new(1, -16, 0, 46), Position = UDim2.new(0, 8, 1, -54), Parent = card,
			OnClick = function()
				Monetization.buyProduct(product.key)
			end,
		})
		onRefresh(function()
			button.setText(Monetization.available(product.key) and Monetization.priceText(product.key) or "Bald")
		end)
	end
	return row
end
ShopPanel.ducklingCards = function(parent: Instance, width: number, height: number)
	return ducklingCards(parent, width, height)
end

function renderers.ducklings(main: Frame)
	local scroll = page(main)
	section(scroll, 1, "cat_ducklings", "Ducklings", "Premium-Währung für Pet Eggs, exklusive Enten, Boosts und Deko")
	local row = Kit.frame({Name = "Packs", Size = UDim2.new(1, 0, 0, 290), LayoutOrder = 2, Parent = scroll})
	Kit.list(row, true, 8)
	for order, product in ipairs(MonetizationData.Products) do
		local face = tile({Name = "Pack_" .. product.key, Color = rgb(150, 92, 20), Size = UDim2.fromOffset(118, 282), LayoutOrder = order, Parent = row})
		face.ClipsDescendants = false
		local amountRow = Kit.frame({Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 8), Parent = face})
		Kit.list(amountRow, true, 3, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		ShopKit.currencyIcon("ducklings", 22, {LayoutOrder = 1, Parent = amountRow})
		bigText({Text = Format.commas(product.amount), TextSize = 18, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26), LayoutOrder = 2, Thick = 2, Parent = amountRow})
		local iconSize = 54 + order * 10
		local icon = Kit.icon("ducklings", {Size = UDim2.fromOffset(iconSize, iconSize), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 110), Parent = face})
		ShopKit.bob(icon, 0.05, 2 + order * 0.3)
		if order > 1 then
			tag(face, "+" .. bonusPercent(product) .. "% MEHR", BUY, {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 38), TextSize = 12, Height = 22})
		end
		if product.tag then
			tag(face, string.upper(product.tag), rgb(240, 60, 110), {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -6), Rotation = -6, TextSize = 12, Height = 22})
		end
		bigText({Text = "+" .. Format.short(product.amount), TextSize = 34, TextColor3 = rgb(255, 232, 130), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 168), Size = UDim2.new(1, 0, 0, 40), Edge = rgb(70, 36, 0), Thick = 3, Parent = face})
		local button = buyButton(face, {
			Name = "BuyPack_" .. product.key, Text = "", TextSize = 17, Size = UDim2.new(1, -14, 0, 46), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10),
			OnClick = function()
				Monetization.buyProduct(product.key)
			end,
		})
		onRefresh(function()
			button.setText(Monetization.available(product.key) and Monetization.priceText(product.key) or "Bald")
		end)
	end
	local info = tile({Name = "Info", Color = rgb(108, 60, 210), Size = UDim2.new(1, -4, 0, 96), LayoutOrder = 3, Parent = scroll})
	local _, balanceLabel = ShopKit.amountRow(info, "ducklings", 0, {Position = UDim2.fromOffset(14, 10), Height = 34, TextSize = 26, TextColor3 = UI.White, Stroke = INK})
	softText({
		Text = "Gratis: Login-Belohnung (Tag 2, 5, 7), Quests, VIP-Geschenke und Candy-Belohnungen.",
		Position = UDim2.fromOffset(14, 50), Size = UDim2.new(1, -250, 0, 36), Parent = info,
	})
	Kit.button({
		Name = "OpenDucklingsShop", Text = "Ducklings ausgeben", Color = rgb(255, 196, 40), TextSize = 17, Size = UDim2.fromOffset(210, 52),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Parent = info,
		OnClick = function()
			Panels.open("Ducklings", "spend")
		end,
	})
	onRefresh(function()
		balanceLabel.Text = Format.commas(Store.data.ducklings or 0)
	end)
end

-- Pet Eggs ------------------------------------------------------------------------------------------
local function eggLockText(egg: any): string?
	if egg.vipOnly and not Formulas.isVip(Store.data) then
		return "👑 Nur für VIP"
	end
	if egg.eventOnly and EventData.active() ~= egg.eventOnly then
		return "🍬 Nur im Candy-Event"
	end
	if egg.paidRandom and not Monetization.paidRandomAllowed() then
		return "In deiner Region nicht verfügbar"
	end
	return nil
end
ShopPanel.eggLockText = eggLockText

function renderers.eggs(main: Frame)
	local scroll = page(main)
	section(scroll, 1, "cat_eggs", "Pet Eggs", "Pets statt Enten: Begleiter mit Boni. Tippe ein Ei an für alle Chancen.")
	local holder = grid(scroll, 2, Vector2.new(148, 214))
	for order, id in ipairs(EggData.PetOrder) do
		local egg = EggData.hatch(id)
		local rarity = Rarities.get(egg.tier or "Common")
		local face, cell = tile({Name = "Egg_" .. id, Color = Theme.darken(rarity.color, 0.18), LayoutOrder = order, Parent = holder})
		local view = Kit.eggView(egg, {Size = UDim2.new(1, -16, 0, 108), Position = UDim2.fromOffset(8, 4), Parent = face})
		ShopKit.spin(view, 0.6)
		bigText({Text = egg.name or DisplayText.t(egg.nameKey), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Position = UDim2.fromOffset(4, 112), Size = UDim2.new(1, -8, 0, 22), Thick = 2, Parent = face})
		tag(face, rarity.label, rarity.color, {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 138), TextSize = 12, Height = 20})
		local priceRow = ShopKit.amountRow(face, egg.currency, egg.cost, {Height = 28, TextSize = 19, TextColor3 = UI.White, Stroke = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 166)})
		priceRow.ZIndex = 2
		local hit = Kit.new("TextButton", {Name = "Open", BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = cell})
		Kit.interactive(hit, 1.04)
		local lock: Frame? = nil
		onRefresh(function()
			local text = eggLockText(egg)
			if text and not lock then
				lock = ShopKit.lock(face, text)
			elseif not text and lock then
				lock:Destroy()
				lock = nil
			end
		end)
		hit.Activated:Connect(function()
			Panels.open("PetShop", id)
		end)
	end
end

-- Boosts ----------------------------------------------------------------------------------------------
function renderers.boosts(main: Frame)
	local scroll = page(main)
	section(scroll, 1, "cat_boosts", "Boosts", "15 Minuten volle Power. Nochmal kaufen verlängert (bis 2 Stunden).")
	for order, boost in ipairs(ShopData.Boosts) do
		local face = tile({Name = "Boost_" .. boost.id, Color = Theme.darken(boost.color, 0.2), Size = UDim2.new(1, -4, 0, 86), LayoutOrder = order + 1, Parent = scroll})
		local iconTile = Kit.new("Frame", {BackgroundColor3 = UI.White, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(64, 64), Parent = face})
		Kit.corner(iconTile, 14)
		ShopKit.gradient(iconTile, {Theme.lighten(boost.color, 0.55), Theme.lighten(boost.color, 0.15)}, 90)
		Kit.new("UIStroke", {Color = Theme.darken(boost.color, 0.62), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = iconTile})
		Kit.icon(boost.icon, {Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -4), Parent = iconTile})
		if boost.badge then
			tag(iconTile, boost.badge, rgb(240, 60, 110), {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -8, 1, 8), Rotation = -8, TextSize = 13, Height = 20, ZIndex = 4})
		end
		bigText({Text = boost.name, TextSize = 21, Position = UDim2.fromOffset(84, 6), Size = UDim2.new(1, -330, 0, 26), Edge = Theme.darken(boost.color, 0.65), Parent = face})
		softText({Text = boost.desc, Position = UDim2.fromOffset(84, 32), Size = UDim2.new(1, -330, 0, 20), Parent = face})
		local timer = bigText({Text = "", TextSize = 14, TextColor3 = rgb(255, 236, 120), Position = UDim2.fromOffset(84, 54), Size = UDim2.new(1, -330, 0, 20), Thick = 1.6, Parent = face})
		ShopKit.amountRow(face, boost.currency, boost.price, {Height = 30, TextSize = 22, TextColor3 = UI.White, Stroke = INK, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -150, 0.5, 0)})
		local button = buyButton(face, {
			Name = "BuyBoost_" .. boost.id, Text = "Kaufen", Color = boost.currency == "candy" and C.candy or BUY, Size = UDim2.fromOffset(128, 52),
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
			OnClick = function()
				buy("boost", boost.id)
			end,
		})
		onRefresh(function()
			local left = Formulas.boostLeft(Store.data, boost.id)
			timer.Text = left > 0 and ("⚡ Aktiv · noch " .. ShopKit.time(left)) or ""
			button.setText(left > 0 and "Verlängern" or "Kaufen")
			button.setEnabled((Store.data[boost.currency] or 0) >= boost.price)
		end)
	end
end

-- Limitiert -------------------------------------------------------------------------------------------
function renderers.limited(main: Frame)
	local scroll = page(main)
	local sub = section(scroll, 1, "cat_limited", "Limitierte Deko", "")
	onRefresh(function()
		if sub then
			sub.Text = "Jede Woche neu, je Artikel nur einmal kaufbar. Neue Artikel in " .. ShopKit.time(ShopData.weekEnds(os.time()) - os.time())
		end
	end)
	local row = Kit.frame({Size = UDim2.new(1, 0, 0, 384), LayoutOrder = 2, Parent = scroll})
	Kit.list(row, true, 12)
	for order, id in ipairs(ShopData.limitedFor(ShopData.week(os.time()))) do
		local def = DecorData.get(id)
		local face = tile({Name = "Limited_" .. id, Color = rgb(28, 150, 156), Size = UDim2.fromOffset(196, 378), LayoutOrder = order, Parent = row})
		tag(face, "LIMITIERT", rgb(240, 60, 110), {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -8), Rotation = 8, TextSize = 12})
		local stage = Kit.new("Frame", {BackgroundColor3 = UI.White, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 170), Parent = face})
		Kit.corner(stage, 14)
		ShopKit.gradient(stage, {rgb(220, 250, 248), rgb(150, 226, 222)}, 90)
		Kit.new("UIStroke", {Color = rgb(10, 70, 72), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = stage})
		local view = ShopKit.decorView(id, {Size = UDim2.fromScale(1, 1), Parent = stage})
		if view:IsA("ViewportFrame") then
			ShopKit.spin(view :: ViewportFrame, 0.5)
		end
		bigText({Text = def.name, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 184), Size = UDim2.new(1, -12, 0, 26), Parent = face})
		softText({Text = def.desc, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 212), Size = UDim2.new(1, -20, 0, 40), Parent = face})
		local state = bigText({Text = "", TextSize = 13, TextColor3 = rgb(255, 236, 120), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 254), Size = UDim2.new(1, -12, 0, 18), Thick = 1.6, Parent = face})
		ShopKit.amountRow(face, def.currency, def.price, {Height = 30, TextSize = 22, TextColor3 = UI.White, Stroke = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 276)})
		local button = buyButton(face, {
			Name = "BuyLimited_" .. id, Text = "Kaufen", Color = C.ducklings, Size = UDim2.new(1, -20, 0, 50), Position = UDim2.new(0, 10, 1, -60),
			OnClick = function()
				local limited = Store.data.limited
				if limited and limited.week == ShopData.week(os.time()) and limited.bought[id] then
					Panels.open("Plot", "decor")
				else
					buy("limited", id)
				end
			end,
		})
		onRefresh(function()
			local limited = Store.data.limited
			local bought = limited and limited.week == ShopData.week(os.time()) and limited.bought[id]
			local owned = (Store.data.decorOwned or {})[id] or 0
			state.Text = bought and "✓ Diese Woche gekauft" or "Nur 1x pro Woche"
			if bought then
				button.setText(owned > 0 and "Aufstellen" or "✓ Gekauft")
				button.setColor(BUY)
			else
				button.setText("Kaufen")
				button.setColor(C.ducklings)
				button.setEnabled((Store.data.ducklings or 0) >= def.price)
			end
		end)
	end
end

-- Event-Shop (Candy) -------------------------------------------------------------------------------
function renderers.event(main: Frame)
	local scroll = page(main)
	local sub = section(scroll, 1, "cat_event", "Event-Shop", "")
	onRefresh(function()
		if sub then
			if isCandyEvent() then
				sub.Text = "Candy-Event läuft noch " .. ShopKit.time((Root:GetAttribute("EventEnds") or 0) - workspace:GetServerTimeNow()) .. " – jetzt gibt es das Candy Egg!"
			else
				sub.Text = "Candy sammelst du im Candy-Event und in Quests. Deko gibt es immer."
			end
		end
	end)
	local holder = grid(scroll, 2, Vector2.new(148, 222))
	for order, item in ipairs(ShopData.EventShop) do
		local face = tile({Name = "Event_" .. item.id, Color = rgb(226, 80, 160), LayoutOrder = order, Parent = holder})
		local stage = Kit.frame({Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 0, 100), Parent = face})
		local name, currency, price
		if item.kind == "egg" then
			local egg = EggData.hatch(item.id)
			Kit.eggView(egg, {Parent = stage})
			name, currency, price = egg.name or DisplayText.t(egg.nameKey), egg.currency, egg.cost
		elseif item.kind == "boost" then
			local boost = ShopData.boost(item.id)
			Kit.icon(boost.icon, {Parent = stage})
			name, currency, price = boost.name, boost.currency, boost.price
		else
			local def = DecorData.get(item.id)
			ShopKit.decorView(item.id, {Parent = stage})
			name, currency, price = def.name, def.currency, def.price
		end
		local nameLabel = bigText({Text = name, TextSize = 15, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 112), Size = UDim2.new(1, -12, 0, 22), Thick = 2, Parent = face})
		Kit.new("UITextSizeConstraint", {MaxTextSize = 15, MinTextSize = 9, Parent = nameLabel})
		ShopKit.amountRow(face, currency, price, {Height = 24, TextSize = 18, TextColor3 = UI.White, Stroke = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 142)})
		local isPet = item.kind == "egg" and EggData.hatch(item.id).pet
		local button = buyButton(face, {
			Name = "BuyEvent_" .. item.id, Text = isPet and "Kaufen & knacken" or "Kaufen", Color = rgb(255, 196, 40), TextSize = 15, Size = UDim2.new(1, -16, 0, 40), Position = UDim2.new(0, 8, 1, -48),
			OnClick = function()
				if isPet then
					require(script.Parent.Parent.Systems.PetCrack).buyAndOpen(item.id, "Shop")
				else
					buy("event", item.id)
				end
			end,
		})
		local lock: Frame? = nil
		onRefresh(function()
			local eventLocked = item.kind == "egg" and not isCandyEvent()
			if eventLocked and not lock then
				lock = ShopKit.lock(face, "🍬 Nur im Candy-Event")
			elseif not eventLocked and lock then
				lock:Destroy()
				lock = nil
			end
			button.setEnabled(not eventLocked and (Store.data.candy or 0) >= price)
		end)
	end
end

-- Kopfleiste: Kontostaende mit Plus und Codes ------------------------------------------------------
local function currencyPill(parent: Instance, order: number, currency: string, color: Color3, onPlus: (() -> ())?): TextLabel
	local pill = Kit.new("Frame", {Name = "Pill_" .. currency, BackgroundColor3 = rgb(30, 26, 60), Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = parent})
	Kit.corner(pill, 999)
	Kit.new("UIStroke", {Color = color, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = pill})
	Kit.pad(pill, 0, onPlus and 4 or 14, 0, 4)
	Kit.list(pill, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	ShopKit.currencyIcon(currency, 30, {LayoutOrder = 1, Parent = pill})
	local label = bigText({Text = "0", TextSize = 19, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 38), LayoutOrder = 2, Thick = 2, Parent = pill})
	if onPlus then
		local plus = Kit.new("TextButton", {Name = "Plus", AutoButtonColor = false, Text = "+", FontFace = Theme.Font.Display, TextSize = 22, TextColor3 = UI.White, BackgroundColor3 = BUY, Size = UDim2.fromOffset(30, 30), LayoutOrder = 3, Parent = pill})
		Kit.round(plus)
		Kit.new("UIStroke", {Color = rgb(20, 70, 30), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = plus})
		Kit.interactive(plus, 1.12)
		plus.Activated:Connect(onPlus)
	end
	return label
end

function ShopPanel.init()
	local panel = Panels.create("Shop", "Shop", C.shop)
	local content = panel.content
	local current = "featured"
	local entries = {}

	-- Inhaltsflaeche in Teichblau statt Papier (wie ein Schaufenster)
	local sheet = content.Parent :: Frame
	sheet.BackgroundColor3 = Color3.new(1, 1, 1)
	for _, old in ipairs(sheet:GetChildren()) do
		if old:IsA("UIGradient") then
			old:Destroy()
		end
	end
	ShopKit.gradient(sheet, {POND_TOP, POND_BOTTOM}, 90)
	local studs = sheet:FindFirstChild("PatternStuds") :: ImageLabel?
	if studs then
		studs.ImageColor3 = Color3.new(1, 1, 1)
		studs.ImageTransparency = 0.9
	end

	local sidebar = Kit.frame({Name = "Sidebar", Size = UDim2.fromOffset(SIDEBAR, 490), Parent = content})
	Kit.list(sidebar, false, 5)
	Kit.pad(sidebar, 2, 4, 2, 2)
	local main = Kit.frame({Name = "Main", Position = UDim2.fromOffset(SIDEBAR + 10, 0), Size = UDim2.new(1, -(SIDEBAR + 10), 1, 0), Parent = content})

	-- Kopfleiste (bleibt beim Wechseln der Bereiche stehen)
	local topbar = Kit.frame({Name = "TopBar", Size = UDim2.new(1, -8, 0, TOPBAR), Parent = main})
	Kit.list(topbar, true, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local ducklingsLabel = currencyPill(topbar, 1, "ducklings", rgb(80, 160, 255), function()
		selectCategory("ducklings")
	end)
	local candyLabel = currencyPill(topbar, 2, "candy", rgb(255, 120, 190))
	Kit.button({
		Name = "Codes", Text = "CODES", Color = rgb(52, 70, 170), TextSize = 17, Size = UDim2.fromOffset(104, 40), Parent = topbar,
		OnClick = function()
			Panels.open("Settings", "codes")
		end,
	}).Instance.LayoutOrder = 3

	local body = Kit.frame({Name = "Body", Size = UDim2.fromScale(1, 1), Parent = main})

	local function paint()
		for id, entry in pairs(entries) do
			local active = id == current
			entry.gradient.Color = active and entry.bright or entry.dim
			entry.arrow.Visible = active
			entry.label.TextColor3 = active and UI.White or rgb(226, 226, 240)
			TweenService:Create(entry.scale, Theme.Motion.Pop, {Scale = active and 1.04 or 1}):Play()
		end
	end

	local function render()
		body:ClearAllChildren()
		refreshers = {}
		renderers[current](body)
		paint()
	end

	selectCategory = function(id: string?)
		if id and renderers[id] then
			current = id
		end
		render()
	end

	for order, category in ipairs(CATEGORIES) do
		local color: Color3 = category.color
		local button = Kit.new("TextButton", {
			Name = "Cat_" .. category.id, AutoButtonColor = false, Text = "", BackgroundColor3 = Theme.darken(color, 0.68),
			Size = UDim2.fromOffset(SIDEBAR - 8, 55), LayoutOrder = order, Parent = sidebar,
		})
		Kit.corner(button, 14)
		local face = Kit.new("Frame", {Name = "Face", BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), Parent = button})
		Kit.corner(face, 11)
		local bright = ColorSequence.new({ColorSequenceKeypoint.new(0, Theme.lighten(color, 0.2)), ColorSequenceKeypoint.new(0.5, color), ColorSequenceKeypoint.new(1, Theme.darken(color, 0.38))})
		local dim = ColorSequence.new({ColorSequenceKeypoint.new(0, Theme.darken(color, 0.2)), ColorSequenceKeypoint.new(0.5, Theme.darken(color, 0.42)), ColorSequenceKeypoint.new(1, Theme.darken(color, 0.6))})
		local gradient = Kit.new("UIGradient", {Color = dim, Rotation = 90, Parent = face})
		Kit.stroke(face, Theme.lighten(color, 0.35), 2, 0.1)
		Kit.pattern(face, "Dots", {tile = 12, transparency = 0.9, radius = 11})
		Kit.pattern(face, "Stripes", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(54, 40), tile = 20, transparency = 0.65, fade = {1, 0}, rotation = 35, radius = 9})
		Kit.icon(category.icon, {Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(0, -2), Parent = face})
		local label = bigText({Text = category.label, TextSize = 18, Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, -72, 1, 0), Edge = Theme.darken(color, 0.65), Thick = 2.5, Parent = face})
		local arrow = bigText({Text = "▶", TextSize = 16, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(18, 20), Visible = false, Edge = Theme.darken(color, 0.65), Thick = 2, Parent = face})
		if category.tag then
			tag(button, category.tag, rgb(230, 40, 60), {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -8), Rotation = 6, TextSize = 11, Height = 18, ZIndex = 8})
		end
		local scale = Kit.interactive(button, 1.06, {click = "tab"})
		local pop = Kit.new("UIScale", {Parent = face})
		button.Activated:Connect(function()
			if current ~= category.id then
				selectCategory(category.id)
			end
		end)
		entries[category.id] = {gradient = gradient, bright = bright, dim = dim, arrow = arrow, label = label, scale = pop, hover = scale}
	end

	panel.onOpen = function(argument: any)
		selectCategory(type(argument) == "string" and argument or nil)
	end

	local function refreshAll()
		if not Panels.isOpen("Shop") then
			return
		end
		ducklingsLabel.Text = Format.commas(Store.data.ducklings or 0)
		candyLabel.Text = Format.commas(Store.data.candy or 0)
		for _, refresh in ipairs(refreshers) do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[BreedADuck] Shop: " .. tostring(err))
			end
		end
	end
	Store.on("*", refreshAll)
	Monetization.onPrice(refreshAll)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= 1 then
			elapsed = 0
			refreshAll()
		end
	end)
end

ShopPanel.isCandyEvent = isCandyEvent

return ShopPanel
