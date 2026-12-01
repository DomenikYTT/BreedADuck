-- Brutplatz-Design: Sockel, Leuchtfarbe, Effekt und Deko fuer alle eigenen Brutplaetze.
-- Links eine drehende 3D-Vorschau (zeigt auch noch nicht gekaufte Teile zum Anprobieren),
-- rechts die Teile je Kategorie. Kaufen und Auswaehlen prueft nur der Server (IncubatorService).
-- Oeffnen: Panels.open("Incubator") oder Panels.open("Incubator", "effect") (Reiter vorwaehlen)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local IncubatorData = require(Root.Shared.IncubatorData)
local EggData = require(Root.Shared.EggData)
local Rarities = require(Root.Shared.Rarities)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)
local IncubatorBuilder = require(Root.Build.IncubatorBuilder)
local EggBuilder = require(Root.Build.EggBuilder)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local IncubatorPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color
local rgb = Color3.fromRGB
local PANEL_COLOR = rgb(150, 110, 255)
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 90, 90)), ColorSequenceKeypoint.new(0.25, rgb(255, 210, 70)),
	ColorSequenceKeypoint.new(0.5, rgb(90, 220, 120)), ColorSequenceKeypoint.new(0.75, rgb(80, 170, 255)),
	ColorSequenceKeypoint.new(1, rgb(200, 110, 255)),
})
local CURRENCY_NAME = {coins = "Coins", gold = "Gold", candy = "Candy", ducklings = "Ducklings"}

local function balance(currency: string): number
	return currency == "coins" and (Store.data.coins or 0) or (Store.data[currency] or 0)
end

local function access(item: any): (boolean, string?, boolean)
	return IncubatorData.access(Store.data, item, Formulas.isVip(Store.data))
end

-- Ei fuer die Vorschau: das, was gerade bruetet, sonst das beste Ei im Inventar
local function previewEgg(): any
	for _, incubating in pairs(Store.data.incubating or {}) do
		local def = EggData.hatch(incubating.egg)
		if def then
			return def
		end
	end
	for index = #EggData.HatchOrder, 1, -1 do
		local id = EggData.HatchOrder[index]
		if (Store.data.hatchEggs or {})[id] then
			return EggData.hatch(id)
		end
	end
	return EggData.hatch("forest")
end

function IncubatorPanel.init()
	local panel = Panels.create("Incubator", "Brutplatz-Design", PANEL_COLOR)
	local content = panel.content
	local tab = "skin"
	local preview: any = nil -- Auswahl zum Anprobieren {kind, id}
	local cards: {[string]: any} = {}

	-- Vorschau links ------------------------------------------------------------------------------
	local previewCard = Kit.card({Name = "Preview", Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(300, 490), Parent = content}, 18)
	ShopKit.gradient(previewCard, {UI.Card, Theme.lighten(PANEL_COLOR, 0.8)}, 90)
	local stage = Kit.frame({Name = "Stage", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 280), Parent = previewCard})
	local tryBadge = Kit.chip({Text = "Vorschau", Color = PANEL_COLOR, TextSize = 12, Height = 20, Position = UDim2.fromOffset(10, 10), ZIndex = 3, Parent = previewCard})
	tryBadge.Visible = false
	local summary = Kit.frame({Name = "Summary", Position = UDim2.fromOffset(14, 294), Size = UDim2.new(1, -28, 0, 132), Parent = previewCard})
	Kit.list(summary, false, 4)
	local summaryRows = {}
	for order, kind in ipairs(IncubatorData.Kinds) do
		local row = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = order, Parent = summary})
		Kit.corner(row, 9)
		Kit.text({Text = IncubatorData.KindLabels[kind], TextSize = 13, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.4, 0, 1, 0), Parent = row})
		summaryRows[kind] = Kit.title({Text = "", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.new(0.6, 0, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row})
	end
	Kit.text({
		Text = "Gilt für alle deine Brutplätze – und alle Spieler sehen es. Tippe ein Teil an, um es anzuprobieren.",
		TextSize = 12, TextColor3 = UI.InkSoft, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(12, 432), Size = UDim2.new(1, -24, 0, 50), Parent = previewCard,
	})

	-- 3D-Vorschau: Brutplatz + Ei, Kamera kreist langsam (nur solange das Fenster offen ist)
	local view: ViewportFrame? = nil
	local viewCamera: Camera? = nil
	local viewCenter = Vector3.zero
	local viewNest: any = nil
	local viewKey = ""
	local function currentStyle(): any
		local style = IncubatorData.style(Store.data)
		if preview then
			style[preview.kind] = preview.id
		end
		return style
	end
	local function buildPreview()
		local style = currentStyle()
		local key = IncubatorData.encode(style)
		if key == viewKey and view and view.Parent then
			return
		end
		viewKey = key
		stage:ClearAllChildren()
		local holder = Instance.new("Model")
		local nest = IncubatorBuilder.build(style, {effects = false})
		IncubatorBuilder.setProgress(nest, 0.6)
		nest.model.Parent = holder
		local egg = EggBuilder.build(previewEgg(), {scale = 1.85, icon = true})
		egg.model:PivotTo(CFrame.new(0, nest.eggY, 0))
		egg.model.Parent = holder
		nest.orbit:PivotTo(CFrame.new(0, nest.eggY + 1.7, 0) * CFrame.Angles(math.rad(14), 0, math.rad(10)))
		if nest.crown then
			nest.crown:PivotTo(CFrame.new(0, nest.eggY + egg.model:GetExtentsSize().Y + 0.9, 0))
		end
		holder.WorldPivot = CFrame.identity
		local frame = ShopKit.modelView(holder, {Size = UDim2.fromScale(1, 1), Parent = stage, zoom = 0.95, pitch = 0.5, live = true})
		view = frame
		viewCamera = frame.CurrentCamera
		viewNest = nest
		local cf = holder:GetBoundingBox()
		viewCenter = cf.Position
		tryBadge.Visible = preview ~= nil
		for _, kind in ipairs(IncubatorData.Kinds) do
			local item = IncubatorData.get(kind, style[kind])
			summaryRows[kind].Text = item and item.name or ""
			summaryRows[kind].TextColor3 = (preview and preview.kind == kind) and PANEL_COLOR or UI.Ink
		end
	end
	local spinConnection: RBXScriptConnection? = nil
	local function spin()
		if not viewCamera then
			return
		end
		local camera = viewCamera :: Camera
		local offset = camera.CFrame.Position - viewCenter
		local radius = Vector3.new(offset.X, 0, offset.Z).Magnitude
		local angle = os.clock() * 0.45
		camera.CFrame = CFrame.lookAt(viewCenter + Vector3.new(math.sin(angle) * radius, offset.Y, -math.cos(angle) * radius), viewCenter)
		if viewNest and viewNest.rainbow then
			IncubatorBuilder.setColor(viewNest, Color3.fromHSV((os.clock() * 0.12) % 1, 0.72, 1))
		end
	end

	-- Teile rechts --------------------------------------------------------------------------------
	local tabHolder = Kit.frame({Name = "TabHolder", Position = UDim2.fromOffset(312, 0), Size = UDim2.fromOffset(536, 46), Parent = content})
	local grid = Kit.new("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(312, 54), Size = UDim2.fromOffset(536, 326), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Color.Muted, Parent = content,
	})
	Kit.pad(grid, 4, 4, 4, 4)
	Kit.grid(grid, Vector2.new(122, 150), 8)

	local detail = Kit.card({Name = "Detail", Position = UDim2.fromOffset(312, 388), Size = UDim2.fromOffset(536, 102), Parent = content}, 16)
	local detailName = Kit.title({Text = "", TextSize = 20, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -230, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = detail})
	local detailRarity = Kit.chip({Text = "", Color = PANEL_COLOR, TextSize = 11, Height = 18, Position = UDim2.fromOffset(14, 36), Parent = detail})
	local detailDesc = Kit.text({
		Text = "", TextSize = 13, TextColor3 = UI.InkSoft, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(14, 58), Size = UDim2.new(1, -230, 0, 40), Parent = detail,
	})
	local action = Kit.button({
		Name = "Action", Text = "", Color = Color.Green, TextSize = 17, Size = UDim2.fromOffset(200, 60),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Parent = detail,
		OnClick = function()
			IncubatorPanel.act()
		end,
	})

	local function focusItem(): any
		if preview and preview.kind == tab then
			return IncubatorData.get(preview.kind, preview.id)
		end
		return IncubatorData.get(tab, IncubatorData.style(Store.data)[tab])
	end

	local function refreshDetail()
		local item = focusItem()
		if not item then
			return
		end
		local rarity = Rarities.get(item.rarity)
		detailName.Text = item.name
		detailRarity.Text = rarity.label
		detailRarity.BackgroundColor3 = rarity.color
		local ok, reason, buyable = access(item)
		local active = IncubatorData.style(Store.data)[item.kind] == item.id
		detailDesc.Text = (item.desc or "") .. ((not ok and reason) and ("  🔒 " .. reason .. ".") or "")
		detailDesc.TextColor3 = (not ok and reason) and Color.Red or UI.InkSoft
		-- setEnabled setzt die Farbe zurueck, darum zuerst aktivieren und dann umfaerben
		if active then
			action.setEnabled(false)
			action.setText("✔ Aktiv")
		elseif ok then
			action.setEnabled(true)
			action.setColor(Color.Green)
			action.setText("Auswählen")
		elseif buyable then
			local enough = balance(item.currency) >= item.price
			action.setEnabled(enough)
			if enough then
				action.setColor(Color.Orange)
			end
			action.setText("Kaufen · " .. Format.short(item.price) .. " " .. (CURRENCY_NAME[item.currency] or item.currency))
		else
			action.setEnabled(false)
			action.setText("🔒 Gesperrt")
		end
	end

	local function refreshCards()
		local style = IncubatorData.style(Store.data)
		for _, card in pairs(cards) do
			local item = card.item
			local ok, reason, buyable = access(item)
			local active = style[item.kind] == item.id
			local focused = preview and preview.kind == item.kind and preview.id == item.id
			card.check.Visible = active
			card.owned.Visible = ok and not active and not IncubatorData.isFree(item)
			card.priceRow.Visible = buyable and not ok
			if card.priceLabel and buyable then
				card.priceLabel.TextColor3 = balance(item.currency) >= item.price and UI.Ink or Color.Red
			end
			card.lock.Visible = not ok and not buyable
			card.lockText.Text = reason or ""
			card.free.Visible = ok and not active and IncubatorData.isFree(item)
			card.stroke.Color = (focused or active) and PANEL_COLOR or card.rarityColor
			card.stroke.Thickness = focused and 4 or (active and 3 or 2)
		end
	end

	local function iconFor(item: any, parent: Instance)
		local style = IncubatorData.style(Store.data)
		local accent = IncubatorData.colorOf(style)
		if item.kind == "skin" then
			ShopKit.modelView(IncubatorBuilder.skinPreview(item.id, accent), {Size = UDim2.fromScale(1, 1), Parent = parent, zoom = 0.9, pitch = 0.55})
		elseif item.kind == "color" then
			local dot = Kit.new("Frame", {BackgroundColor3 = item.color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(58, 58), Parent = parent})
			Kit.round(dot)
			Kit.stroke(dot, Theme.darken(item.color, 0.3), 3)
			if item.rainbow then
				dot.BackgroundColor3 = UI.White
				Kit.new("UIGradient", {Color = RAINBOW, Rotation = 35, Parent = dot})
			end
			local shine = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 0.45, Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(16, 10), Parent = dot})
			Kit.round(shine)
		elseif item.kind == "effect" then
			local texture, color, rainbow = IncubatorBuilder.effectIcon(item.id, accent)
			local night = rgb(40, 34, 64)
			local back = Kit.new("Frame", {BackgroundColor3 = UI.White, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(70, 70), Parent = parent})
			Kit.round(back)
			-- Nachthimmel mit einem Hauch der Effektfarbe am Boden
			Kit.new("UIGradient", {Color = ColorSequence.new(night, color:Lerp(night, 0.62)), Rotation = 90, Parent = back})
			if item.id == "fireflies" then
				-- Leuchtpunkte mit weichem Hof
				for _, spot in ipairs({{0.3, 0.34, 9}, {0.64, 0.26, 7}, {0.72, 0.6, 11}, {0.36, 0.7, 6}, {0.52, 0.48, 5}}) do
					local halo = Kit.new("Frame", {BackgroundColor3 = color, BackgroundTransparency = 0.72, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spot[1], spot[2]), Size = UDim2.fromOffset(spot[3] * 2.4, spot[3] * 2.4), Parent = back})
					Kit.round(halo)
					local dot = Kit.new("Frame", {BackgroundColor3 = color:Lerp(UI.White, 0.35), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(spot[3], spot[3]), Parent = halo})
					Kit.round(dot)
				end
			elseif item.id == "bubbles" then
				-- Seifenblasen: zarte Fuellung, heller Rand, kleiner Glanzpunkt
				for _, spot in ipairs({{0.36, 0.62, 26}, {0.66, 0.4, 19}, {0.46, 0.26, 11}, {0.7, 0.72, 10}}) do
					local bubble = Kit.new("Frame", {BackgroundColor3 = color, BackgroundTransparency = 0.7, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spot[1], spot[2]), Size = UDim2.fromOffset(spot[3], spot[3]), Parent = back})
					Kit.round(bubble)
					Kit.stroke(bubble, color:Lerp(UI.White, 0.5), spot[3] > 15 and 2 or 1.5, 0.1)
					local shine = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 0.15, Position = UDim2.fromScale(0.22, 0.18), Size = UDim2.fromScale(0.26, 0.2), Parent = bubble})
					Kit.round(shine)
				end
			else
				local image = Kit.new("ImageLabel", {BackgroundTransparency = 1, Image = texture, ImageColor3 = color, Size = UDim2.fromScale(1, 1), Parent = back})
				if rainbow then
					Kit.new("UIGradient", {Color = RAINBOW, Rotation = 45, Parent = image})
				end
			end
		else
			local model = IncubatorBuilder.decorPreview(item.id, accent)
			if model then
				ShopKit.modelView(model, {Size = UDim2.fromScale(1, 1), Parent = parent, zoom = 1.0, pitch = 0.45})
			else
				Kit.title({Text = "—", TextSize = 34, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = parent})
			end
		end
	end

	local function buildGrid()
		for _, child in ipairs(grid:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		cards = {}
		for order, item in ipairs(IncubatorData.Items[tab]) do
			local rarity = Rarities.get(item.rarity)
			local card = Kit.new("TextButton", {Name = "Item_" .. item.id, AutoButtonColor = false, BackgroundColor3 = UI.Card, Text = "", LayoutOrder = order, ClipsDescendants = true, Parent = grid})
			Kit.corner(card, 14)
			ShopKit.gradient(card, {UI.Card, Theme.lighten(rarity.color, 0.78)}, 90)
			local stroke = Kit.stroke(card, rarity.color, 2)
			Kit.interactive(card, 1.04)
			local iconSlot = Kit.frame({Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 84), Parent = card})
			iconFor(item, iconSlot)
			Kit.title({Text = item.name, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(4, 92), Size = UDim2.new(1, -8, 0, 18), Parent = card})
			local priceRow, priceLabel = nil, nil
			if item.price and item.currency then
				priceRow, priceLabel = ShopKit.amountRow(card, item.currency, Format.short(item.price), {
					Height = 22, TextSize = 15, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 116),
				})
			else
				priceRow = Kit.frame({Size = UDim2.fromOffset(0, 0), Visible = false, Parent = card})
			end
			local free = Kit.text({Text = "Gratis", TextSize = 13, TextColor3 = Color.Green, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 18), Parent = card})
			local owned = Kit.text({Text = "Besitzt du", TextSize = 13, TextColor3 = Color.Blue, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 18), Parent = card})
			local check = Kit.chip({Text = "✔ Aktiv", Color = Color.Green, TextSize = 11, Height = 18, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 118), ZIndex = 3, Parent = card})
			Kit.chip({Text = rarity.label, Color = rarity.color, TextSize = 10, Height = 16, Position = UDim2.fromOffset(6, 6), ZIndex = 3, Parent = card})
			local lock = Kit.new("Frame", {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 6, Parent = card})
			Kit.corner(lock, 14)
			local lockText = Kit.outlined({Text = "", TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -10, 1, 0), Position = UDim2.fromOffset(5, 0), ZIndex = 7, Parent = lock}, 2)
			if Rarities.index(item.rarity) >= 5 then
				ShopKit.sparkles(card, {rarity.color, UI.White}, 3, 2)
			end
			card.Activated:Connect(function()
				Sfx.ui("select")
				local style = IncubatorData.style(Store.data)
				preview = style[item.kind] ~= item.id and {kind = item.kind, id = item.id} or nil
				buildPreview()
				refreshCards()
				refreshDetail()
			end)
			cards[item.id] = {
				item = item, stroke = stroke, rarityColor = rarity.color, check = check, owned = owned, free = free,
				priceRow = priceRow, priceLabel = priceLabel, lock = lock, lockText = lockText,
			}
		end
		refreshCards()
	end

	local selectTab = Panels.tabs(tabHolder, {
		{"skin", "Sockel", 124}, {"color", "Farbe", 112}, {"effect", "Effekt", 112}, {"decor", "Deko", 112},
	}, PANEL_COLOR, function(id: string)
		if id ~= tab then
			tab = id
			buildGrid()
			refreshDetail()
		end
	end)

	function IncubatorPanel.act()
		local item = focusItem()
		if not item then
			return
		end
		local ok, _, buyable = access(item)
		if ok then
			local response = Store.call("SetIncubatorStyle", item.kind, item.id)
			if response and response.ok then
				Sfx.ui("toggle", true)
				preview = nil
			end
		elseif buyable then
			local function purchase()
				local response = Store.call("BuyIncubatorItem", item.kind, item.id)
				if response and response.ok then
					preview = nil
				end
			end
			if item.currency == "ducklings" then
				Panels.confirm(item.name .. " für " .. Format.commas(item.price) .. " Ducklings kaufen?", "Kaufen", purchase, Color.Orange)
			else
				purchase()
			end
		end
	end

	-- Gekauft: Konfetti ueber der Vorschau
	function IncubatorPanel.celebrate(kind: string, id: string)
		local item = IncubatorData.get(kind, id)
		if not item or not Panels.isOpen("Incubator") then
			return
		end
		local rarity = Rarities.get(item.rarity)
		Sfx.ui("claim")
		ShopKit.confetti(previewCard, {rarity.color, PANEL_COLOR, UI.White}, 36)
		local pop = stage:FindFirstChild("Pop") :: UIScale? or Kit.new("UIScale", {Name = "Pop", Parent = stage})
		pop.Scale = 1.12
		TweenService:Create(pop, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	end

	local function refreshAll()
		buildPreview()
		refreshCards()
		refreshDetail()
	end

	panel.onOpen = function(argument: any)
		preview = nil
		local wanted = type(argument) == "string" and IncubatorData.Items[argument] and argument or tab
		if wanted ~= tab or next(cards) == nil then
			tab = wanted
			buildGrid()
		end
		selectTab(tab)
		viewKey = ""
		refreshAll()
		if not spinConnection then
			spinConnection = RunService.RenderStepped:Connect(spin)
		end
	end
	panel.onClose = function()
		preview = nil
		if spinConnection then
			spinConnection:Disconnect()
			spinConnection = nil
		end
	end
	Store.on("*", function()
		if Panels.isOpen("Incubator") then
			refreshAll()
		end
	end)
end

return IncubatorPanel
