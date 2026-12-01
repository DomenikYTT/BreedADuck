-- HUD-Erweiterungen des Shop-Updates:
--   * Gold-, Ducklings- und Candy-Anzeige unter den Coins
--   * Knopf-Leiste am rechten Bildschirmrand (Shop, VIP, Quests, Event)
--   * Belohnungs-Karten, Kauf-Feiern und Hinweise zu Quests, Candy und Auto-Verkauf
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local EventData = require(Shared.EventData)
local DuckData = require(Shared.DuckData)
local QuestData = require(Shared.QuestData)
local CandyData = require(Shared.CandyData)
local MonetizationData = require(Shared.MonetizationData)
local TitleData = require(Shared.TitleData)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Fx = require(Systems.Fx)
local Kit = require(script.Parent.Kit)
local NavigationLogos = require(script.Parent.NavigationLogos)
local Panels = require(script.Parent.Panels)
local Hud = require(script.Parent.Hud)
local ShopKit = require(script.Parent.ShopKit)



local Shared = Root:WaitForChild("Shared")

local Localization = require(Shared:WaitForChild("DisplayText"))




local HudExtras = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb
local LocalPlayer = Players.LocalPlayer

-- true = Candy-Anzeige immer zeigen, false = nur mit Candy > 0 oder waehrend des Candy-Events
local SHOW_CANDY_ALWAYS = true

local gui: ScreenGui
local labels: {[string]: TextLabel} = {}
local shown: {[string]: number} = {}
local candyPill: Frame
local buttons: {[string]: any} = {}
local popupHolder: Frame
local popupQueue: {any} = {}
local popupBusy = false

local function tween(instance: Instance, info: TweenInfo | number, goal: any): Tween
	local t = TweenService:Create(instance, typeof(info) == "number" and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) or info, goal)
	t:Play()
	return t
end

-- Waehrungs-Anzeige -----------------------------------------------------------------------
local function pill(parent: Instance, currency: string, order: number, width: number, onClick: () -> ()): Frame
	local info = ({gold = C.vip, ducklings = rgb(80, 150, 255), candy = C.candy} :: any)[currency]
	local button = Kit.new("TextButton", {
		Name = "Pill_" .. currency, AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Glass, BackgroundTransparency = 0.22,
		Size = UDim2.fromOffset(width, 38), LayoutOrder = order, Parent = parent,
	})
	Kit.corner(button, 14)
	local stroke = Kit.stroke(button, info, 1.6, 0.4)
	ShopKit.currencyIcon(currency, 34, {Position = UDim2.fromOffset(3, 2), Parent = button})
	labels[currency] = Kit.title({
		Name = "Amount", Text = "0", TextSize = 25, FontFace = Theme.Font.Display, TextColor3 = UI.White,

		Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -66, 1, 0), Parent = button,
	})
	local plus = Kit.new("TextLabel", {
		BackgroundColor3 = info, Text = "+", FontFace = Theme.Font.Display, TextSize = 18, TextColor3 = Kit.contrast(info),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(20, 20), Parent = button,
	})
	Kit.round(plus)
	Kit.interactive(button, 1.05)
	button.MouseEnter:Connect(function()
		tween(stroke, Theme.Motion.Hover, {Transparency = 0})
	end)
	button.MouseLeave:Connect(function()
		tween(stroke, Theme.Motion.Hover, {Transparency = 0.4})
	end)
	button.Activated:Connect(onClick)
	return button
end

local function bump(currency: string)
	local label = labels[currency]
	if label then
		label.TextSize = 31
		tween(label, Theme.Motion.Pop, {TextSize = 25})
	end
end

local function buildCurrencies()
	-- Gleicher Anker wie die Coin-Anzeige, damit beides gemeinsam skaliert
	-- LayoutOrder 2 liegt ueber den Coins (die haben 1000 und stehen ganz unten)
	local holder = Kit.frame({
		Name = "Currencies", LayoutOrder = 2, Size = UDim2.fromOffset(250, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = gui:WaitForChild("Wallet"),
	})
	Kit.list(holder, false, 6, Enum.HorizontalAlignment.Right)
	-- Reihenfolge von oben nach unten: Candy, dann Gold und Ducklings, darunter die Coins
	local row = Kit.frame({LayoutOrder = 2, Size = UDim2.fromOffset(250, 38), Parent = holder})
	Kit.list(row, true, 6, Enum.HorizontalAlignment.Right)
	pill(row, "gold", 1, 122, function()
		Panels.open("Shop", "eggs")
	end)
	pill(row, "ducklings", 2, 122, function()
		Panels.open("Ducklings")
	end)
	local row2 = Kit.frame({LayoutOrder = 1, Size = UDim2.fromOffset(250, 38), Parent = holder})
	Kit.list(row2, true, 6, Enum.HorizontalAlignment.Right)
	candyPill = pill(row2, "candy", 1, 122, function()
		Panels.open("CandyEvent")
	end)
	local function updateCandyRow()
		row2.Visible = candyPill.Visible
	end
	candyPill:GetPropertyChangedSignal("Visible"):Connect(updateCandyRow)
	updateCandyRow()
end

-- Anzeige kurz anhalten (z. B. waehrend das Gluecksrad dreht), damit ein Gewinn nicht vorher hochzaehlt
local holdUntil = 0

function HudExtras.hold(seconds: number)
	holdUntil = math.max(holdUntil, os.clock() + seconds)
end

function HudExtras.release()
	holdUntil = 0
	local data = Store.data or {}
	for _, currency in ipairs({"gold", "ducklings", "candy"}) do
		if shown[currency] and shown[currency] ~= (data[currency] or 0) then
			bump(currency)
		end
	end
end

local function refreshCurrencies(deltaTime: number)
	if os.clock() < holdUntil then
		return
	end
	local data = Store.data
	for _, currency in ipairs({"gold", "ducklings", "candy"}) do
		local target = data[currency] or 0
		local current = shown[currency] or target
		if current ~= target then
			current += (target - current) * math.min(1, deltaTime * 8)
			if math.abs(target - current) < 1 then
				current = target
			end
		end
		shown[currency] = current
		local label = labels[currency]
		if label then
			label.Text = current < 100000 and Format.commas(current) or Format.short(current)
		end
	end
	candyPill.Visible = SHOW_CANDY_ALWAYS or (data.candy or 0) > 0 or EventData.active() == CandyData.EVENT_ID
end

-- Knopf-Leiste rechts ---------------------------------------------------------------------
local function sideButton(parent: Instance, spec: any, order: number): any
	local pal = Kit.palette(spec.color)
	local button = Kit.new("TextButton", {
		Name = "Side_" .. spec.id, AutoButtonColor = false, BackgroundTransparency = 1, Text = "",
		Size = UDim2.fromOffset(72, 78), LayoutOrder = order, Parent = parent,
	})
	local holder = Kit.frame({Size = UDim2.fromScale(1, 1), Parent = button})
	local lip = Kit.new("Frame", {BackgroundColor3 = pal.deep, Position = UDim2.fromOffset(9, 8), Size = UDim2.fromOffset(54, 54), Parent = holder})
	Kit.corner(lip, 18)
	local tile = Kit.new("Frame", {Name = "Tile", BackgroundColor3 = UI.White, Position = UDim2.fromOffset(9, 3), Size = UDim2.fromOffset(54, 54), Parent = holder})
	Kit.corner(tile, 18)
	ShopKit.gradient(tile, spec.gradient or {pal.light, spec.color, pal.dark}, 90)
	Kit.stroke(tile, spec.rim or UI.White, 2.5, spec.rim and 0 or 0.35)
	Kit.gloss(tile, 18, 0.32)
	NavigationLogos.mount(spec.panel, tile)
	local label = Kit.outlined({
		Name = "Label", Text = spec.label, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = spec.labelColor or UI.White, Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 20), Parent = holder,
	}, 2.4)
	local badge = Kit.new("TextLabel", {
		Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = UI.Danger, Text = "!", FontFace = Theme.Font.Display, TextSize = 14, TextColor3 = UI.White, Visible = false, ZIndex = 4, Parent = holder,
	})
	Kit.round(badge)
	Kit.stroke(badge, UI.White, 2)
	Kit.interactive(button, 1.08, {click = false})
	button.MouseButton1Down:Connect(function()
		tween(tile, Theme.Motion.Press, {Position = UDim2.fromOffset(9, 7)})
	end)
	button.MouseButton1Up:Connect(function()
		tween(tile, Theme.Motion.Pop, {Position = UDim2.fromOffset(9, 3)})
	end)
	button.MouseLeave:Connect(function()
		tween(tile, Theme.Motion.Pop, {Position = UDim2.fromOffset(9, 3)})
	end)
	button.Activated:Connect(function()
		Sfx.ui("open", order)
		Panels.toggle(spec.panel)
	end)
	if spec.bob then
		ShopKit.bob(holder, 0.045, 2.6)
	end
	return {button = button, label = label, badge = badge, tile = tile}
end

local function buildSide()
	local column = Kit.glass({
		Name = "SideButtons", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 30),
		Size = UDim2.fromOffset(86, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 20, Parent = gui,
	}, 20)
	Kit.pad(column, 6, 4, 6, 4)
	Kit.scaled(column)
	Kit.list(column, false, 1, Enum.HorizontalAlignment.Center)
	local specs = {
		{id = "shop", panel = "Shop", icon = "shop", label = Localization.t("hud.shop"), color = rgb(255, 176, 40), gradient = {rgb(255, 236, 120), rgb(255, 176, 40), rgb(240, 120, 30)}, bob = true},
		{id = "vip", panel = "Vip", icon = "crown", label = Localization.t("hud.vip"), color = C.vipViolet, gradient = {rgb(160, 100, 255), C.vipViolet, rgb(40, 20, 80)}, rim = C.vip, labelColor = rgb(255, 222, 110)},
		{id = "quests", panel = "Quests", icon = "quest", label = Localization.t("hud.quests"), color = C.quest, gradient = {rgb(150, 236, 120), C.quest, rgb(40, 140, 70)}},
		{id = "titles", panel = "Titles", icon = "star", label = Localization.t("hud.titles"), color = rgb(255, 120, 60), gradient = {rgb(255, 222, 100), rgb(255, 120, 60), rgb(206, 40, 90)}},
		{id = "event", panel = "CandyEvent", icon = "candy", label = Localization.t("hud.event"), color = C.candy, gradient = {C.candySky, C.candy, C.candyLilac}, bob = true},
	}
	for order, spec in ipairs(specs) do
		buttons[spec.id] = sideButton(column, spec, order)
	end
	buttons.event.button.Visible = false
end

local function refreshSide()
	local data = Store.data
	-- Quests: Anzahl abholbarer Belohnungen
	local ready = 0
	local today = Formulas.dailyDay(os.time())
	if data.quests and data.quests.day == today then
		local all = #data.quests.list > 0
		for _, quest in ipairs(data.quests.list) do
			if not quest.claimed and quest.progress >= quest.goal then
				ready += 1
			end
			all = all and quest.claimed
		end
		if all and not data.quests.bonus then
			ready += 1
		end
	end
	buttons.quests.badge.Visible = ready > 0
	buttons.quests.badge.Text = tostring(ready)
	-- VIP: taegliches Geschenk bereit
	local vipReady = Formulas.isVip(data) and (data.vip.lastDaily or 0) < today
	buttons.vip.badge.Visible = vipReady
	buttons.vip.badge.Text = "!"
	-- Event-Knopf mit Countdown nur waehrend des Candy-Events
	local candy = EventData.active() == CandyData.EVENT_ID
	buttons.event.button.Visible = candy
	if candy then
		local left = (Root:GetAttribute("EventEnds") or 0) - workspace:GetServerTimeNow()
		buttons.event.label.Text = ShopKit.time(left)
		local free = (data.candyEvent and data.candyEvent.freeSpins or 0) > 0
		buttons.event.badge.Visible = free
		buttons.event.badge.Text = "1"
	end
end

-- Belohnungs-Karten -------------------------------------------------------------------------
local TITLES = {
	daily = "hud.rewards.daily",
	quest = "hud.rewards.quest",
	questBonus = "hud.rewards.quest_bonus",
	vipDaily = "hud.rewards.vip_daily",
	vipWelcome = "hud.rewards.vip_welcome",
	shop = "hud.rewards.shop",
	candyMilestone = "hud.rewards.candy_milestone",
	wheel = "hud.rewards.wheel",
	admin = "hud.rewards.admin",
}

local function showNextPopup()
	if popupBusy or #popupQueue == 0 then
		return
	end
	popupBusy = true
	local entry = table.remove(popupQueue, 1)
	local color = entry.color or C.shop
	local brick = Kit.brick({
		Name = "RewardPopup", Color = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(440, 132), Radius = 20, Lip = 6, Studs = 6, Parent = popupHolder,
	})
	local heading = Kit.title({
		Text = entry.title, TextSize = 24, FontFace = Theme.Font.Display, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 34), Parent = brick.Body,
	})
	Kit.stroke(heading, brick.Palette.deep, 2.5, 0)
	local sheet = Kit.new("Frame", {BackgroundColor3 = brick.Palette.paper, Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 1, -48), Parent = brick.Body})
	Kit.corner(sheet, 14)
	if entry.reward then
		ShopKit.rewardChips(sheet, entry.reward, {
			Height = 34, TextSize = 16, Align = Enum.HorizontalAlignment.Center, Wrap = true,
			Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0),
		})
	else
		Kit.title({
			Text = entry.text or "", TextSize = 18, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Parent = sheet,
		})
	end
	local pop = Kit.new("UIScale", {Scale = 0.5, Parent = brick.Instance})
	tween(pop, Theme.Motion.Pop, {Scale = 1})
	Sfx.ui("claim")
	if entry.confetti then
		ShopKit.confetti(gui)
	end
	task.delay(entry.duration or 3.2, function()
		tween(pop, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0})
		task.wait(0.22)
		brick.Instance:Destroy()
		popupBusy = false
		showNextPopup()
	end)
end

-- entry = {title, reward? | text?, color?, confetti?, duration?}
function HudExtras.popup(entry: any)
	table.insert(popupQueue, entry)
	showNextPopup()
end

-- Server-Ereignisse ---------------------------------------------------------------------------
local handlers = {}

function handlers.reward(payload: any)
	local titleKey = TITLES[payload.source or ""]
	local title = titleKey and Localization.t(titleKey) or Localization.t("hud.rewards.default")
	local color = ({vipDaily = C.vipViolet, vipWelcome = C.vipViolet, quest = C.quest, questBonus = C.quest, candyMilestone = C.candy} :: any)[payload.source or ""]
	HudExtras.popup({title = title, reward = payload.reward, color = color, confetti = payload.source == "vipWelcome" or payload.source == "questBonus"})
	for _, currency in ipairs({"gold", "ducklings", "candy"}) do
		if payload.reward[currency] then
			bump(currency)
		end
	end
end

-- Neuer Titel freigeschaltet (Owner, Developer, Tester, VIP, Candy-Legende)
function handlers.titleGranted(payload: any)
	local def = TitleData.get(payload.id)
	if not def then
		return
	end
	Sfx.play("rare", 1.05, 0.9)
	HudExtras.popup({
		title = "Neuer Titel: " .. def.emoji .. " " .. def.name .. "!",
		text = (payload.by and ("Geschenkt von " .. payload.by .. ". ") or "") .. "Ausrüsten im Titel-Menü (rechts).",
		color = def.color, confetti = true, duration = 4.5,
	})
	local button = buttons.titles
	if button then
		button.badge.Visible = true
		button.badge.Text = "!"
		task.delay(12, function()
			button.badge.Visible = false
		end)
	end
end

function handlers.passBought(payload: any)
	local pass = MonetizationData.pass(payload.key)
	Sfx.play("rare", 1, 0.9)
	HudExtras.popup({
		title = "Gamepass freigeschaltet!", text = (pass and pass.name or payload.key) .. " gehört jetzt dir – für immer. Danke!",
		color = payload.key == "vip" and C.vipViolet or C.shop, confetti = true, duration = 4,
	})
end

function handlers.purchase(payload: any)
	Sfx.play("rare", 1.1, 0.8)
	HudExtras.popup({title = "Danke für deinen Kauf!", reward = {ducklings = payload.amount}, color = C.ducklings, confetti = true})
	bump("ducklings")
end

function handlers.questDone(payload: any)
	local quests = Store.data.quests
	local quest = quests and quests.list[payload.index]
	if quest and not Formulas.hasPass(Store.data, "autocollect") then
		Hud.notify("Quest geschafft: " .. QuestData.text(quest) .. " – hol dir die Belohnung!", "success")
	end
end

function handlers.questsReset()
	Hud.notify("Neue tägliche Quests sind da!", "gold")
end

function handlers.candy(payload: any)
	local position = payload.position
	if typeof(position) == "Vector3" then
		Fx.burst(position, C.candy, 10)
		Fx.floatText(position + Vector3.new(0, 2, 0), "+" .. tostring(payload.amount) .. " Candy", C.candy, 24)
	end
	Sfx.play("pop", 1.3 + math.random() * 0.2, 0.8)
	bump("candy")
end

function handlers.candyMilestone(payload: any)
	for _, milestone in ipairs(CandyData.Milestones) do
		if milestone.goal == payload.goal then
			Sfx.play("rare", 1.15, 0.8)
			HudExtras.popup({
				title = milestone.goal .. (milestone.goal == 1 and " Candy-Ente: " or " Candy-Enten: ") .. milestone.name,
				reward = milestone.reward, color = C.candy, confetti = true, duration = 4,
			})
		end
	end
end

function handlers.autoSold(payload: any)
	local def = DuckData.get(payload.duck)
	Hud.notify("Auto-Verkauf: " .. (def and def.name or "Ente") .. "  +" .. Format.short(payload.coins or 0) .. " Coins", "success")
end

local function goldPopup(amount: number?)
	if amount and amount > 0 then
		bump("gold")
	end
end

function handlers.collected(payload: any)
	goldPopup(payload.gold)
end

function handlers.sold(payload: any)
	if payload.gold and payload.gold > 0 then
		Hud.notify("+" .. Format.commas(payload.gold) .. " Gold", "gold")
		bump("gold")
	end
end



local function refreshTranslations()
	local labelsById = {
		shop = "hud.shop",
		vip = "hud.vip",
		quests = "hud.quests",
		titles = "hud.titles",
		event = "hud.event",
	}

	for id, key in pairs(labelsById) do
		local button = buttons[id]
		if button then
			button.label.Text = Localization.t(key)
		end
	end
end



function HudExtras.init(screenGui: ScreenGui)
	gui = screenGui
	buildCurrencies()
	buildSide()
	Panels.registerLanguageRefresh("HudExtras", refreshTranslations)
	popupHolder = Kit.frame({
		Name = "RewardPopups", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(460, 150), ZIndex = 35, Parent = gui,
	})
	Kit.scaled(popupHolder)

	Root:WaitForChild("Remotes"):WaitForChild("Fx").OnClientEvent:Connect(function(kind: string, payload: any)
		local handler = handlers[kind]
		if handler then
			handler(payload)
		end
	end)

	local elapsed = 0
	RunService.RenderStepped:Connect(function(deltaTime: number)
		refreshCurrencies(deltaTime)
		elapsed += deltaTime
		if elapsed >= 0.5 then
			elapsed = 0
			refreshSide()
		end
	end)
	refreshSide()
end

function HudExtras.setVisible(visible: boolean)
	for _, name in ipairs({"Currencies", "SideButtons"}) do
		local frame = gui and gui:FindFirstChild(name, true)
		if frame then
			(frame :: GuiObject).Visible = visible
		end
	end
end

return HudExtras