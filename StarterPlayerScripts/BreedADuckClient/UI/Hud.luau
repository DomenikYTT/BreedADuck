-- Dauerhaft sichtbare Oberflaeche im Designsystem: Waehrung, Navigationsleiste aus bunten
-- Klotz-Kacheln (jede mit eigenem Ton der Tonleiter), Schnellreise, Ziel-Chip, Aktionsleiste,
-- Toasts und Event-Banner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Rarities = require(Root.Shared.Rarities)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)
local Localization = require(Root.Shared.DisplayText)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Monetization = require(Systems.Monetization)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local Hud = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color
local RAINBOW_FROM = 1000000
local LABEL_IDLE = Color3.fromRGB(236, 238, 248)

local gui: ScreenGui
local fxLayer: Frame
local coinLabel: TextLabel
local coinGradient: UIGradient
local coinIcon: Frame
local incomeLabel: TextLabel
local basketLabel: TextLabel
local coinPopups: Frame
local toasts: Frame
local objectiveFrame: Frame
local objectiveLabel: TextLabel
local actions: Frame
local collectButton: any
local sellButton: any
local menuButtons: {[string]: any} = {}
local TutorialGuide = require(script.Parent.Parent.Systems.TutorialGuide)
local dailyChip: Frame? = nil
local dailyGuide = false
-- Fenster, die im jeweiligen Tutorial-Schritt erlaubt sind (Einstellungen, Admin und Tagesbonus immer)
local TUTORIAL_ALLOWED = {["objective.buyEgg"] = "EggShop", ["objective.place"] = "Inventory", ["objective.hatching"] = "Inventory", ["objective.buyUpgrade"] = "UpgradeShop", ["objective.expand"] = "Plot"}
local lastLockToast = 0
-- Knoepfe, die es als Laden auf dem Marktplatz gibt, erscheinen nicht mehr in der Leiste
local MARKET_ONLY = {EggShop = true, UpgradeShop = true, Collection = true, Achievements = true, Daily = true}
local TUTORIAL_STEP = {["objective.collect"] = 1, ["objective.marketSell"] = 2, ["objective.buyEgg"] = 3, ["objective.place"] = 4, ["objective.hatching"] = 4, ["objective.buyUpgrade"] = 5, ["objective.expand"] = 6}
local shownCoins = 0
local pulsing: {any} = {}
local bannerHolder: Frame
local rail: Frame

local localizedLabels: {any} = {}
local localizedButtons: {any} = {}

-- Labels registrieren, damit sie bei Sprachwechsel aktualisiert werden.
local function localizedLabel(parent: Instance, key: string, fallback: string?, props: any?, ...)
	local merged: any = {}

	for name, value in pairs(props or {}) do
		merged[name] = value
	end

	local arguments = table.pack(...)

	local function getText()
		local text = Localization.t(key, table.unpack(arguments, 1, arguments.n))

		if text == key then
			text = fallback or key
		end

		return text
	end

	merged.Text = getText()

	local label = Kit.title(merged)

	table.insert(localizedLabels, {
		label = label,
		key = key,
		fallback = fallback,
		arguments = arguments,
	})

	return label
end

-- Buttons mit Übersetzungsschlüssel registrieren.
local function localizedButton(button: any, key: string, fallback: string?, ...)
	local arguments = table.pack(...)

	local function update()
		local text = Localization.get(key, table.unpack(arguments, 1, arguments.n))

		if text == key then
			text = fallback or key
		end

		button.setText(text)
	end

	table.insert(localizedButtons, update)
	update()

	return button
end

local function refreshLocalizedLabels()
	for index = #localizedLabels, 1, -1 do
		local entry = localizedLabels[index]
		local label = entry.label

		if label and label.Parent then
			local arguments = entry.arguments or table.pack()

			local translated = Localization.t(
				entry.key,
				table.unpack(arguments, 1, arguments.n)
			)

			if translated == entry.key then
				translated = entry.fallback or entry.key
			end

			label.Text = translated
		else
			table.remove(localizedLabels, index)
		end
	end

	for index = #localizedButtons, 1, -1 do
		local success = pcall(localizedButtons[index])

		if not success then
			table.remove(localizedButtons, index)
		end
	end
end

local MENU = {
	{id = "EggShop", icon = "egg", labelKey = "nav.EggShop", color = Color.Orange},
	{id = "Inventory", icon = "basket", labelKey = "nav.Inventory", color = Color.Blue},
	{id = "Ducks", icon = "duck", labelKey = "nav.Ducks", color = Color.Yellow},
	{id = "Pets", icon = "paw", labelKey = "nav.Pets", color = Color.Pink},
	{id = "UpgradeShop", icon = "upgrade", labelKey = "nav.UpgradeShop", color = Color.Teal},
	{id = "Plot", icon = "house", labelKey = "nav.Plot", color = Color.Green},
	{id = "Collection", icon = "museum", labelKey = "nav.Collection", color = Color.Purple},
	{id = "Achievements", icon = "trophy", labelKey = "nav.Achievements", color = Color.Red},
	{id = "Daily", icon = "gift", labelKey = "nav.Daily", color = Color.Pink},
	{id = "Settings", icon = "gear", labelKey = "nav.Settings", color = Color.Indigo, divider = true},
}

local function tween(instance: Instance, info: TweenInfo | number, goal: any): Tween
	local t = TweenService:Create(instance, typeof(info) == "number" and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) or info, goal)
	t:Play()
	return t
end

local function count(map: any): number
	local total = 0
	for _ in pairs(map) do
		total += 1
	end
	return total
end

-- Navigationsleiste ----------------------------------------------------------------
local TILE_REST = 3
local TILE_LIFT = 0

local NavigationLogos = require(script.Parent.NavigationLogos)

local function menuButton(entry: any, order: number, parent: Instance, note: number?): any
	local pal = Kit.palette(entry.color)
	local button = Kit.new("TextButton", {
		Name = "Menu_" .. entry.id, AutoButtonColor = false, BackgroundTransparency = 1, Text = "",
		Size = UDim2.fromOffset(72, 78), LayoutOrder = order, Parent = parent,
	})

	local lip = Kit.new("Frame", {
		Name = "Lip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, TILE_REST + 5), Size = UDim2.fromOffset(54, 54),
		BackgroundColor3 = pal.deep, Parent = button,
	})
	Kit.corner(lip, 14)
	Kit.stroke(lip, Theme.darken(entry.color, 0.62), 3)

	local tile = Kit.new("Frame", {
		Name = "Tile", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, TILE_REST), Size = UDim2.fromOffset(54, 54),
		BackgroundColor3 = UI.White, Parent = button,
	})
	Kit.corner(tile, 14)

	Kit.new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, pal.light),
			ColorSequenceKeypoint.new(0.5, entry.color),
			ColorSequenceKeypoint.new(1, pal.dark),
		}),
		Rotation = 90, Parent = tile,
	})

	-- Kontur: dunkel, im aktiven Zustand weiss leuchtend
	local ring = Kit.stroke(tile, Theme.darken(entry.color, 0.62), 3, 0)
	Kit.pattern(tile, "Stripes", {tile = 20, transparency = 0.8, radius = 14, fade = {0, 1}, rotation = 40})
	local gloss = Kit.gloss(tile, 14, 0.3)
	if not NavigationLogos.mount(entry.id, tile) then
		Kit.icon(entry.icon, {Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, -6), Parent = tile})
	end

	local label = localizedLabel(button, entry.labelKey or ("nav." .. entry.id), entry.label, {
		TextSize = 14, TextColor3 = LABEL_IDLE, FontFace = Theme.Font.Display,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 0, 1, -17),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = button,
	})
	Kit.stroke(label, UI.Ink, 2, 0)

	local badge = Kit.new("TextLabel", {
		Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(19, 19),
		BackgroundColor3 = UI.Danger, Text = "!", FontFace = Theme.Font.Display, TextSize = 12, TextColor3 = UI.White,
		Visible = false, ZIndex = 3, Parent = button,
	})
	Kit.round(badge)
	Kit.stroke(badge, UI.White, 2)
	Kit.interactive(button, 1.06, {note = note or order, click = false})

	local hovering = false

	local function rest(): number
		return (hovering or Panels.isOpen(entry.id)) and TILE_LIFT or TILE_REST
	end

	button.MouseEnter:Connect(function()
		hovering = true
		tween(tile, Theme.Motion.Hover, {Position = UDim2.new(0.5, 0, 0, rest())})
		tween(gloss, Theme.Motion.Hover, {BackgroundTransparency = 0.5})
	end)

	button.MouseLeave:Connect(function()
		hovering = false
		tween(tile, Theme.Motion.Hover, {Position = UDim2.new(0.5, 0, 0, rest())})
		tween(gloss, Theme.Motion.Hover, {BackgroundTransparency = 0.7})
	end)

	button.MouseButton1Down:Connect(function()
		tween(tile, Theme.Motion.Press, {Position = UDim2.new(0.5, 0, 0, TILE_REST + 3)})
	end)

	button.MouseButton1Up:Connect(function()
		tween(tile, Theme.Motion.Pop, {Position = UDim2.new(0.5, 0, 0, rest())})
	end)

	button.Activated:Connect(function()
		Panels.toggle(entry.id)
	end)

	return {
		button = button,
		badge = badge,
		tile = tile,
		label = label,
		ring = ring,
		color = entry.color,
		rest = rest,
	}
end

local function setActive(id: string?)
	for menuId, entry in pairs(menuButtons) do
		local active = menuId == id
		tween(entry.ring, Theme.Motion.Hover, {Color = active and UI.White or Theme.darken(entry.color, 0.62), Thickness = active and 3.5 or 3})
		tween(entry.tile, Theme.Motion.Pop, {Position = UDim2.new(0.5, 0, 0, entry.rest())})
		entry.label.TextColor3 = active and Theme.lighten(entry.color, 0.45) or LABEL_IDLE
	end
end

function Hud.addMenu(entry: any, note: number?)
	if not rail or menuButtons[entry.id] then
		return
	end

	local order = 100 + (note or 0) * 2

	if entry.divider then
		Kit.new("Frame", {
			BackgroundColor3 = UI.White,
			BackgroundTransparency = 0.85,
			Size = UDim2.fromOffset(44, 2),
			LayoutOrder = order - 1,
			Parent = rail,
		})
	end

	menuButtons[entry.id] = menuButton(entry, order, rail, note)
end

local function buildMenu()
	rail = Kit.glass({
		Name = "Menu", AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 14),
		Size = UDim2.fromOffset(86, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 20,
		Parent = gui,
	}, 20)

	Kit.scaled(rail)
	Kit.pad(rail, 6, 6, 4, 6)
	Kit.list(rail, false, 1, Enum.HorizontalAlignment.Center)

	for order, entry in ipairs(MENU) do
		if entry.divider then
			Kit.new("Frame", {
				BackgroundColor3 = UI.White,
				BackgroundTransparency = 0.85,
				Size = UDim2.fromOffset(44, 2),
				LayoutOrder = order * 2 - 1,
				Parent = rail,
			})
		end

		menuButtons[entry.id] = menuButton(entry, order * 2, rail, order)
		if MARKET_ONLY[entry.id] then
			menuButtons[entry.id].button.Visible = false
		end
	end

	-- Hinweis links neben der Leiste, sobald der Tagesbonus bereitliegt
	local chip = Kit.glass({
		Name = "DailyReady", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 116),
		Active = true,
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
		Parent = gui,
	}, 14)
	Kit.scaled(chip)
	Kit.pad(chip, 0, 14, 0, 8)
	Kit.list(chip, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	Kit.icon("gift", {Size = UDim2.fromOffset(28, 28), LayoutOrder = 1, Parent = chip})
	localizedLabel(chip, "hud.dailyReady", "Tagesbonus liegt am Marktplatz bereit!", {
		TextSize = 14, TextColor3 = UI.White, FontFace = Theme.Font.Bold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40), LayoutOrder = 2, Parent = chip,
	})
	dailyChip = chip
	-- Antippen: Wegweiser zum Tagesbonus-Stand
	chip.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dailyGuide = true
			TutorialGuide.set("open:Daily")
		end
	end)

	Panels.onOpen = setActive

	local travel = Kit.glass({
		Name = "Travel", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(0, 46),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = gui,
	}, 16)

	Kit.scaled(travel)
	Kit.pad(travel, 5)
	Kit.list(travel, true, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	for order, spec in ipairs({
		{"plot", "travel.plot", "Mein Hof", "house", Color.Green},
		{"hub", "travel.hub", "Markt", "market", Color.Orange},
		}) do
		local button = Kit.new("TextButton", {
			Name = "Go_" .. spec[1],
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = spec[5],
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(122, 36),
			LayoutOrder = order,
			Parent = travel,
		})

		Kit.corner(button, 12)
		Kit.icon(spec[4], {
			Size = UDim2.fromOffset(30, 30),
			Position = UDim2.fromOffset(6, 3),
			Parent = button,
		})

		localizedLabel(button, spec[2], spec[3], {
			TextSize = 15,
			TextColor3 = UI.White,
			Position = UDim2.fromOffset(40, 0),
			Size = UDim2.new(1, -44, 1, 0),
			Parent = button,
		})

		Kit.interactive(button, 1.04, {click = "tab"})

		button.MouseEnter:Connect(function()
			tween(button, Theme.Motion.Hover, {BackgroundTransparency = 0.55})
		end)

		button.MouseLeave:Connect(function()
			tween(button, Theme.Motion.Hover, {BackgroundTransparency = 1})
		end)

		button.Activated:Connect(function()
			Hud.teleport(spec[1])
		end)
	end
end

-- Waehrung -------------------------------------------------------------------------
-- Unten rechts: die Coins stehen ganz unten, alle weiteren Waehrungen (Gold, Ducklings, Candy ...)
-- liegen darueber. Die Reihenfolge ergibt sich aus LayoutOrder: Coins haben den hoechsten Wert.
local function buildCoins()
	local wallet = Kit.frame({
		Name = "Wallet", AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(250, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = gui,
	})
	local scale = Kit.scaled(wallet)
	Kit.list(wallet, false, 6, Enum.HorizontalAlignment.Right)
	local function placeWallet()
		if wallet:GetAttribute("LayoutManaged") then
			return -- Handy/Tablet: UI.HudLayout setzt die Geldboerse neben den Verkaufen-Knopf
		end
		local narrow = gui.AbsoluteSize.X < (250 + 220) * scale.Scale * 2 + 32
		local bottom = narrow and (26 + 58 * scale.Scale) or 12
		if game:GetService("UserInputService").TouchEnabled then
			bottom = math.max(bottom, gui.AbsoluteSize.Y <= 500 and 92 or 138)
		end
		wallet.Position = UDim2.new(1, -12, 1, -bottom)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeWallet)
	scale:GetPropertyChangedSignal("Scale"):Connect(placeWallet)
	placeWallet()
	local holder = Kit.glass({
		Name = "Coins", LayoutOrder = 1000, -- hoechster Wert = ganz unten
		Size = UDim2.fromOffset(250, 84),
		Parent = wallet,
	}, 18)

	local rim = holder:FindFirstChildOfClass("UIStroke") :: UIStroke
	rim.Color = UI.CoinDeep
	rim.Transparency = 0
	rim.Thickness = 3
	Kit.pattern(holder, "Stripes", {Size = UDim2.new(0.55, 0, 1, 0), tile = 26, transparency = 0.9, color = UI.Coin, radius = 18, fade = {0, 1}, rotation = 0})
	local inner = Kit.frame({Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), Parent = holder})
	Kit.corner(inner, 15)
	Kit.stroke(inner, UI.Coin, 1.6, 0.55)

	coinIcon = Kit.coin(38, {
		Name = "CoinIcon",
		Position = UDim2.fromOffset(12, 10),
		Parent = holder,
	})

	coinLabel = Kit.outlined({
		Name = "Amount",
		Text = "0",
		TextSize = 34,
		FontFace = Theme.Font.Display,
		TextColor3 = UI.White,
		Position = UDim2.fromOffset(60, 6),
		Size = UDim2.new(1, -72, 0, 44),
		Parent = holder,
	})

	coinGradient = Kit.new("UIGradient", {
		Color = Rarities.SecretGradient,
		Enabled = false,
		Parent = coinLabel,
	})

	local row = Kit.frame({
		Position = UDim2.fromOffset(12, 51),
		Size = UDim2.new(1, -24, 0, 26),
		Parent = holder,
	})

	Kit.list(row, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local function chip(order: number, color: Color3): TextLabel
		local c = Kit.new("TextLabel", {
			BackgroundColor3 = color,
			BackgroundTransparency = 0.1,
			Text = "",
			FontFace = Theme.Font.Title,
			TextSize = 16,
			TextColor3 = Kit.chipInk(color),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 25),
			LayoutOrder = order,
			Parent = row,
		})

		Kit.corner(c, 8)
		Kit.pad(c, 0, 8, 0, 8)
		Kit.stroke(c, Theme.darken(color, 0.45), 2, 0)
		return c
	end

	incomeLabel = chip(1, UI.Success)
	basketLabel = chip(2, UI.Primary)

	-- Popups erscheinen links neben der Coin-Karte (darueber liegen die anderen Waehrungen)
	coinPopups = Kit.frame({
		Name = "Popups",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(0, -8, 0, 0),
		Size = UDim2.fromOffset(260, 100),
		ZIndex = 5,
		Parent = holder,
	})
end

-- Aktionsleiste ------------------------------------------------------------------------
local function buildActions()
	actions = Kit.frame({
		Name = "Actions",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(440, 58),
		Parent = gui,
	})

	Kit.scaled(actions)
	Kit.list(actions, true, 12, Enum.HorizontalAlignment.Center)

	collectButton = Kit.button({
		Name = "AutoCollect",
		Text = "AutoCollect",
		Color = UI.Accent,
		TextSize = 20,
		Size = UDim2.fromOffset(206, 56),
		LayoutOrder = 1,
		Parent = actions,
		OnClick = function()
			Monetization.buyPass("autocollect")
		end,
	})

	sellButton = Kit.button({
		Name = "SellAll",
		Text = Localization.t("hud.sell"),
		Color = UI.Primary,
		TextSize = 20,
		Size = UDim2.fromOffset(206, 56),
		LayoutOrder = 2,
		Parent = actions,
		OnClick = function()
			Monetization.sellBasket()
		end,
	})

	local collectText = "AutoCollect"
	local sellText = "hud.sell"

	table.insert(localizedButtons, function()
		collectButton.setText(collectText)
		sellButton.setText(Localization.get(sellText))
	end)
end

-- Ziel-Chip, Toasts, Event-Banner -----------------------------------------------------------
local skipTutorialButton
local function buildObjective()
	objectiveFrame = Kit.glass({
		Name = "Objective",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 66),
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
		Parent = gui,
	}, 21)

	Kit.scaled(objectiveFrame)

	local stroke = objectiveFrame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = UI.Primary
	stroke.Transparency = 0.35
	stroke.Thickness = 1.6

	Kit.pad(objectiveFrame, 0, 18, 0, 8)
	Kit.list(objectiveFrame, true, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	Kit.icon("star", {Size = UDim2.fromOffset(30, 30), LayoutOrder = 1, Parent = objectiveFrame})

	objectiveLabel = Kit.title({
		Name = "Text",
		Text = "",
		TextSize = 16,
		TextColor3 = UI.White,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 42),
		LayoutOrder = 2,
		Parent = objectiveFrame,
	})

	local pending = false
	skipTutorialButton = Kit.button({
		Name = "SkipTutorial", Text = Localization.t("hud.skipTutorial"), TextSize = 15,
		Color = UI.Accent, Size = UDim2.fromOffset(112, 36), LayoutOrder = 3, Parent = objectiveFrame,
		OnClick = function()
			if pending then return end
			pending = true
			skipTutorialButton.setEnabled(false)
			local response = Store.call("SkipTutorial")
			if not response.ok then
				pending = false
				skipTutorialButton.setEnabled(true)
			end
		end,
	})

	bannerHolder = Kit.frame({
		Name = "Banners",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 166),
		Size = UDim2.fromOffset(520, 150),
		Parent = gui,
	})

	Kit.scaled(bannerHolder)
	Kit.list(bannerHolder, false, 8, Enum.HorizontalAlignment.Center)

	-- Event-Anzeigen (Candy-Event-Banner, Sammel-Fortschritt) oben links statt in der Bildschirmmitte
	local eventStack = Kit.frame({
		Name = "EventStack",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 12, 0, 66), -- unter der Roblox-Leiste oben links
		Size = UDim2.fromOffset(560, 180),
		Parent = gui,
	})
	Kit.scaled(eventStack)
	Kit.list(eventStack, false, 6, Enum.HorizontalAlignment.Left)

	toasts = Kit.frame({
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -92),
		Size = UDim2.fromOffset(480, 300),
		ZIndex = 30,
		Parent = gui,
	})

	Kit.scaled(toasts)
	Kit.list(toasts, false, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
end

local TOAST_STYLES = {
	info = {color = UI.Accent, glyph = "i", sound = "notify"},
	success = {color = UI.Success, glyph = "✓"},
	error = {color = UI.Danger, glyph = "!", sound = "error"},
	rare = {color = Color.Purple, glyph = "✦"},
	gold = {color = UI.Primary, glyph = "★"},
}

local MAX_TOASTS = 4
local activeToasts: {any} = {}

local function dismissToast(entry: any)
	if entry.gone then
		return
	end

	entry.gone = true

	local index = table.find(activeToasts, entry)
	if index then
		table.remove(activeToasts, index)
	end

	tween(entry.toast, 0.28, {BackgroundTransparency = 1})
	tween(entry.label, 0.28, {TextTransparency = 1})
	tween(entry.badge, 0.28, {BackgroundTransparency = 1, TextTransparency = 1})

	for _, stroke in ipairs({entry.rim, entry.badge:FindFirstChildOfClass("UIStroke")}) do
		if stroke then
			tween(stroke, 0.28, {Transparency = 1})
		end
	end

	task.delay(0.3, function()
		entry.toast:Destroy()
	end)
end

function Hud.notify(text: string, style: string?)
	local styleName = style or "info"
	local spec = TOAST_STYLES[styleName] or TOAST_STYLES.info

	local last
	for _, active in ipairs(activeToasts) do
		if not active.gone and active.text == text and active.style == styleName then
			last = active
			break
		end
	end

	if last then
		last.count += 1
		last.label.Text = text .. "  ×" .. last.count
		last.expires = os.clock() + 3.4
		last.pop.Scale = 1.06
		tween(last.pop, Theme.Motion.Pop, {Scale = 1})

		if spec.sound then
			Sfx.ui(spec.sound)
		end

		return
	end

	local toast = Kit.glass({
		Size = UDim2.fromOffset(460, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 30,
		Parent = toasts,
	}, 14)

	toast.BackgroundTransparency = 0.1

	local rim = toast:FindFirstChildOfClass("UIStroke") :: UIStroke
	rim.Color = spec.color
	rim.Transparency = 0.3
	rim.Thickness = 1.8

	Kit.pad(toast, 10, 14, 10, 54)

	local badge = Kit.new("TextLabel", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -42, 0.5, 0),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = spec.color,
		Text = spec.glyph,
		FontFace = Theme.Font.Display,
		TextSize = 17,
		TextColor3 = Kit.contrast(spec.color),
		ZIndex = 31,
		Parent = toast,
	})

	Kit.round(badge)
	Kit.stroke(badge, Theme.lighten(spec.color, 0.4), 2, 0.2)

	local label = Kit.title({
		Text = text,
		TextSize = 16,
		FontFace = Theme.Font.Bold,
		TextColor3 = UI.White,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 20),
		ZIndex = 31,
		Parent = toast,
	})

	local pop = Kit.new("UIScale", {Scale = 0.85, Parent = toast})
	tween(pop, Theme.Motion.Pop, {Scale = 1})

	local badgePop = Kit.new("UIScale", {Scale = 0.4, Parent = badge})
	tween(badgePop, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1})

	if spec.sound then
		Sfx.ui(spec.sound)
	end

	local entry = {
		toast = toast,
		label = label,
		badge = badge,
		rim = rim,
		pop = pop,
		text = text,
		style = styleName,
		count = 1,
		expires = os.clock() + 3.4,
		gone = false,
	}

	table.insert(activeToasts, entry)

	while #activeToasts > MAX_TOASTS do
		dismissToast(activeToasts[1])
	end

	task.spawn(function()
		while not entry.gone and os.clock() < entry.expires do
			task.wait(0.2)
		end

		dismissToast(entry)
	end)
end

local activeBanners: {any} = {}

function Hud.banner(title: string, subtitle: string, color: Color3, duration: number?): Frame
	-- Gleiches Banner schon sichtbar? Dann nur Zähler erhöhen und Timer verlängern.
	local key = title .. "\n" .. subtitle
	for index = #activeBanners, 1, -1 do
		local item = activeBanners[index]
		if not item.banner.Parent then
			table.remove(activeBanners, index)
		elseif item.key == key then
			item.count += 1
			item.titleLabel.Text = title .. "  ×" .. item.count
			item.pop.Scale = 1.12
			tween(item.pop, Theme.Motion.Pop, {Scale = 1})
			if duration then
				item.expires = os.clock() + duration
			end
			return item.banner
		end
	end

	local banner = Kit.glass({
		Size = UDim2.fromOffset(500, 64),
		Parent = bannerHolder,
	}, 18)

	banner.BackgroundTransparency = 0.08

	local stroke = banner:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = color
	stroke.Transparency = 0
	stroke.Thickness = 2

	Kit.icon("star", {Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(8, 6), Parent = banner})

	local titleLabel = Kit.title({
		Name = "Title",
		Text = title,
		TextSize = 22,
		FontFace = Theme.Font.Display,
		TextColor3 = Theme.lighten(color, 0.25),
		Position = UDim2.fromOffset(68, 6),
		Size = UDim2.new(1, -80, 0, 28),
		Parent = banner,
	})

	Kit.title({
		Name = "Sub",
		Text = subtitle,
		TextSize = 15,
		FontFace = Theme.Font.Bold,
		TextColor3 = UI.White,
		Position = UDim2.fromOffset(68, 34),
		Size = UDim2.new(1, -80, 0, 22),
		Parent = banner,
	})

	local gradient = Kit.new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.5, Theme.lighten(color, 0.6)),
			ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
		}),
		Parent = stroke,
	})

	local pop = Kit.new("UIScale", {Scale = 0.6, Parent = banner})
	tween(pop, Theme.Motion.Pop, {Scale = 1})

	local item = {
		banner = banner,
		key = key,
		count = 1,
		titleLabel = titleLabel,
		pop = pop,
		expires = duration and (os.clock() + duration) or nil,
	}
	table.insert(activeBanners, item)

	task.spawn(function()
		while banner.Parent do
			gradient.Rotation = (os.clock() * 120) % 360
			RunService.RenderStepped:Wait()
		end
	end)

	task.spawn(function()
		while banner.Parent and not (item.expires and os.clock() >= item.expires) do
			task.wait(0.2)
		end
		if banner.Parent then
			tween(pop, 0.2, {Scale = 0.8})
			tween(banner, 0.2, {BackgroundTransparency = 1})
			task.wait(0.22)
			banner:Destroy()
		end
		local index = table.find(activeBanners, item)
		if index then
			table.remove(activeBanners, index)
		end
	end)

	return banner
end

-- Coin-Effekte ---------------------------------------------------------------------------
function Hud.coinPopup(amount: number, big: boolean?)
	local label = Kit.title({
		Text = "+" .. Format.short(amount),
		TextSize = big and 30 or 22,
		FontFace = Theme.Font.Display,
		TextColor3 = UI.Primary,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 30),
		Size = UDim2.fromOffset(260, 36),
		ZIndex = 6,
		Parent = coinPopups,
	})

	local stroke = Kit.stroke(label, UI.Ink, 2, 0.3)
	local pop = Kit.new("UIScale", {Scale = 0.5, Parent = label})
	tween(pop, Theme.Motion.Pop, {Scale = 1})
	tween(label, 1, {Position = UDim2.new(1, -4, 0, 0)})

	task.delay(0.7, function()
		tween(label, 0.4, {TextTransparency = 1})
		tween(stroke, 0.4, {Transparency = 1})
		task.wait(0.42)
		label:Destroy()
	end)

	local scale = coinIcon:FindFirstChild("Bump") :: UIScale?
	if scale then
		scale.Scale = 1.3
		tween(scale, Theme.Motion.Pop, {Scale = 1})
	end
end

function Hud.flyCoins(from: Vector2, amount: number)
	local target = coinIcon.AbsolutePosition + coinIcon.AbsoluteSize / 2 - fxLayer.AbsolutePosition

	for index = 1, amount do
		local size = 28 * Kit.currentScale()
		local coin = Kit.coin(size, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(from.X, from.Y),
			ZIndex = 50,
			Parent = fxLayer,
		})

		local spread = Vector2.new(math.random(-70, 70), math.random(-70, 30))
		local middle = from + spread

		tween(coin, 0.2, {Position = UDim2.fromOffset(middle.X, middle.Y)})

		task.delay(0.2 + index * 0.035, function()
			local fly = TweenService:Create(
				coin,
				TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{
					Position = UDim2.fromOffset(target.X, target.Y),
					Size = UDim2.fromOffset(size * 0.6, size * 0.6),
				}
			)

			fly.Completed:Once(function()
				coin:Destroy()
			end)

			fly:Play()
		end)
	end
end

function Hud.screenPosition(world: Vector3): Vector2?
	local point, visible = workspace.CurrentCamera:WorldToViewportPoint(world)

	if visible then
		return Vector2.new(point.X, point.Y)
	end

	return nil
end

function Hud.fxLayer(): Frame
	return fxLayer
end

-- Laufende Aktualisierung -------------------------------------------------------------------
local function setPulse(target: any, active: boolean)
	for index, entry in ipairs(pulsing) do
		if entry == target then
			if not active then
				table.remove(pulsing, index)

				local scale = target:FindFirstChildOfClass("UIScale")
				if scale then
					scale.Scale = 1
				end
			end

			return
		end
	end

	if active then
		table.insert(pulsing, target)
	end
end

local function currentObjective(data: any): (string?, any, string?)
	if data.settings and data.settings.tutorialSkipped then return nil, nil, nil end
	local stats = data.stats

	if stats.eggsCollected < 1 then
		return "objective.collect", nil
	end

	if stats.eggsSold < 1 then
		return "objective.marketSell", nil, "sell"
	end

	if stats.ducksHatched < 1 then
		if count(data.incubating) > 0 then
			return "objective.hatching", nil
		end

		if count(data.hatchEggs) > 0 then
			return "objective.place", menuButtons.Inventory.button
		end

		return "objective.buyEgg", nil, "open:EggShop"
	end

	local bought = 0

	for _, level in pairs(data.upgrades) do
		bought += level
	end

	if bought == 0 then
		return "objective.buyUpgrade", nil, "open:UpgradeShop"
	end

	if data.plotLevel < 2 then
		return "objective.expand", menuButtons.Plot.button
	end

	return nil, nil
end

local lastTarget: any = nil
local currentObjectiveKey: string? = nil

local function refreshObjective()
	local key, target, guide = currentObjective(Store.data)
	TutorialGuide.set(dailyGuide and "open:Daily" or guide)
	if dailyChip then
		dailyChip.Position = UDim2.new(0.5, 0, 0, key and 116 or 66)
	end

	objectiveFrame.Visible = key ~= nil
	currentObjectiveKey = key

	if key then
		skipTutorialButton.setText(Localization.t("hud.skipTutorial"))
		local step = TUTORIAL_STEP[key]
		objectiveLabel.Text = (step and ("Tutorial " .. step .. "/6  ·  ") or "") .. (Localization.get(key) or "")
	end

	if lastTarget ~= target then
		if lastTarget then
			setPulse(lastTarget, false)
		end

		if target then
			setPulse(target, true)
		end

		lastTarget = target
	end
end

local function refreshEconomy()
	local data = Store.data

	incomeLabel.Text = "+" .. Format.short(Formulas.income(data)) .. "/s"

	local eggs = Formulas.basketCount(data)
	local value = Formulas.basketValue(data)

	basketLabel.Text = eggs > 0
		and Localization.t("hud.basket", Format.short(eggs), Format.short(value))
		or Localization.t("hud.basketEmpty")

	local ownsSell = Monetization.owns("pocketmarket")

	if ownsSell then
		sellButton.setText(
			eggs > 0
				and Localization.t("hud.sellAmount", Format.short(value))
				or Localization.t("hud.sell")
		)
	else
		sellButton.setText(Localization.t("hud.sell") .. "  🔒")
	end

	sellButton.setEnabled(not ownsSell or eggs > 0)

	local auto = Monetization.owns("autocollect")

	collectButton.setText(
		auto
			and Localization.get("hud.autoCollect") .. "  ✓"
			or Localization.get("hud.autoCollect") .. "  🔒"
	)

	collectButton.setEnabled(not auto)
end

local function refreshBadges()
	local data = Store.data

	local dailyReady = Formulas.dailyAvailable(data, os.time())
	menuButtons.Daily.badge.Visible = dailyReady
	if dailyChip then
		dailyChip.Visible = dailyReady
	end
	if not dailyReady and dailyGuide then
		dailyGuide = false
		TutorialGuide.set(nil)
	end

	local hatch = count(data.hatchEggs)
	menuButtons.Inventory.badge.Visible = hatch > 0
end

local elapsed = 0

local function onFrame(deltaTime: number)
	local coins = Store.data.coins

	if shownCoins ~= coins then
		local gap = coins - shownCoins
		shownCoins += gap * math.min(1, deltaTime * 9)

		if math.abs(coins - shownCoins) < 1 then
			shownCoins = coins
		end

		coinLabel.Text = shownCoins < 1000000
			and Format.commas(shownCoins)
			or Format.short(shownCoins)

		coinGradient.Enabled = shownCoins >= RAINBOW_FROM
	end

	coinGradient.Rotation = (os.clock() * 40) % 360

	local pulse = 1 + math.abs(math.sin(os.clock() * 4)) * 0.08

	for _, target in ipairs(pulsing) do
		local scale = target:FindFirstChildOfClass("UIScale")

		if scale then
			scale.Scale = pulse
		end
	end

	elapsed += deltaTime

	if elapsed >= 0.35 then
		elapsed = 0
		refreshBadges()
	end
end

function Hud.setActionsVisible(visible: boolean)
	actions.Visible = visible
end

Hud.teleport = function(_target: string) end

function Hud.gui(): ScreenGui
	return gui
end

function Hud.init(screenGui: ScreenGui, effectsGui: ScreenGui)
	gui = screenGui
	fxLayer = Kit.frame({
		Name = "Fx",
		Size = UDim2.fromScale(1, 1),
		Parent = effectsGui,
	})

	buildCoins()
	buildMenu()
	buildActions()
	buildObjective()

	;(Panels :: any).guard = function(id: string): boolean
		local key = currentObjectiveKey
		if not key or id == "Settings" or id == "Admin" or id == "Daily" or TUTORIAL_ALLOWED[key] == id then
			return true
		end
		if os.clock() - lastLockToast > 2.5 then
			lastLockToast = os.clock()
			Hud.notify(Localization.get("hud.tutorialLocked") or "Schließe zuerst das Tutorial ab!")
		end
		return false
	end

	Kit.new("UIScale", {Name = "Bump", Parent = coinIcon})

	shownCoins = Store.data.coins
	coinLabel.Text = Format.commas(shownCoins)

	Store.on("*", function()
		refreshEconomy()
		refreshObjective()
	end)

	refreshEconomy()
	refreshObjective()
	refreshBadges()

	Localization.onChanged(function()
		task.defer(function()
			local ok, err = pcall(function()
				refreshLocalizedLabels()
				refreshEconomy()
				refreshObjective()
			end)
			if not ok then
				warn("[HUD] Sprachupdate fehlgeschlagen: " .. tostring(err))
			end
		end)
	end)
	require(script.Parent.Leaderboard).init(gui)

	RunService.RenderStepped:Connect(onFrame)
end

return Hud