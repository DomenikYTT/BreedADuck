-- Fenster-System: immer nur ein Menue offen. Jedes Menue ist ein farbiger Spielstein mit Noppen,
-- weissem Titel und eigener Farbwelt (getoente Inhalte, farbige Reiter, eigener Oeffnungs-Ton).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("DisplayText"))

local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Parent.Systems.Sfx)
local Theme = Kit.Theme
local UI = Theme.UI

local Panels = {}
Panels.gui = nil :: ScreenGui?
Panels.onOpen = nil :: ((string?) -> ())?

local registry: {[string]: any} = {}
local current: string? = nil
local blur = Lighting:WaitForChild("MenuBlur") :: BlurEffect

local listeners: {[any]: (string) -> ()} = {}

-- Panels.lua
local Localization = require(
	game:GetService("ReplicatedStorage")
		.BreedADuck.Shared:WaitForChild("DisplayText")
)

local refreshCallbacks = {}

function Panels.registerLanguageRefresh(name, callback)
	assert(type(name) == "string", "Name muss ein String sein!")
	assert(type(callback) == "function", "Callback muss eine Funktion sein!")

	refreshCallbacks[name] = callback

	return function()
		refreshCallbacks[name] = nil
	end
end

function Panels.refreshLanguage()
	for name, callback in pairs(refreshCallbacks) do
		local success, err = pcall(callback)

		if not success then
			warn("[Panels] Sprachaktualisierung fehlgeschlagen:", name, err)
		end
	end
end






Localization.onChanged(function()
	Panels.refreshLanguage()
end)





local PANEL_SIZE = Vector2.new(880, 580)
local HEADER_HEIGHT = 72

local ICONS = {
	EggShop = "egg", UpgradeShop = "upgrade", Inventory = "basket", Ducks = "duck", Plot = "house",
	Collection = "museum", Achievements = "trophy", Daily = "gift", Settings = "gear", Admin = "crown",
	Shop = "shop", Vip = "crown", Ducklings = "ducklings", Quests = "quest",
	CandyEvent = "candy", LuckyWheel = "wheel", CandyProgress = "lollipop", Titles = "star",
	Pets = "paw", PetShop = "petegg", PetSlots = "lock", Incubator = "incubator",
}
-- Ton der Tonleiter je Menue (gleiche Reihenfolge wie die Navigationsleiste)
local NOTES = {
	EggShop = 1, Inventory = 2, Ducks = 3, UpgradeShop = 4, Plot = 5,
	Collection = 6, Achievements = 7, Daily = 8, Settings = 9, Admin = 10,
	Shop = 11, Vip = 12, Ducklings = 13, Quests = 4, CandyEvent = 6, LuckyWheel = 7, CandyProgress = 8, Titles = 9,
	Pets = 4, PetShop = 3, PetSlots = 5, Incubator = 6,
}
Panels.ICONS = ICONS

local function setBlur(size: number)
	TweenService:Create(blur, TweenInfo.new(0.25), {Size = size}):Play()
end

-- Inhalte uebernehmen die Farbwelt des Fensters: Linien, Mulden und Scrollbalken werden
-- in der Fensterfarbe getoent - auch fuer spaeter erzeugte oder umgefaerbte Elemente.
local function tintTree(root: Instance, pal: any)
	local function apply(instance: Instance)
		if instance:IsA("UIStroke") then
			local function fix()
				if instance.Color == UI.Line then
					instance.Color = pal.line
				end
			end
			fix()
			instance:GetPropertyChangedSignal("Color"):Connect(fix)
		elseif instance:IsA("GuiObject") then
			local function fix()
				local color = instance.BackgroundColor3
				if color == UI.Sunk then
					instance.BackgroundColor3 = pal.sunk
				elseif color == UI.Line then
					instance.BackgroundColor3 = pal.line
				end
			end
			fix()
			instance:GetPropertyChangedSignal("BackgroundColor3"):Connect(fix)
			if instance:IsA("ScrollingFrame") and instance.ScrollBarImageColor3 == UI.InkSoft then
				instance.ScrollBarImageColor3 = pal.base
			end
		end
	end
	for _, descendant in ipairs(root:GetDescendants()) do
		apply(descendant)
	end
	root.DescendantAdded:Connect(apply)
end
Panels.tintTree = tintTree

-- Schliessen-Knopf: pinker Klotz mit dickem Rand, Streifen und weissem X; wackelt beim Darueberfahren
local CLOSE_EDGE = Color3.fromRGB(56, 18, 46)
local function closeButton(parent: Instance, _pal: any, onClose: () -> ()): TextButton
	local button = Kit.new("TextButton", {
		Name = "Close", AutoButtonColor = false, Text = "", BackgroundTransparency = 1, ZIndex = 16,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 18, 0, -22), Size = UDim2.fromOffset(60, 64), Parent = parent,
	})
	local lip = Kit.new("Frame", {BackgroundColor3 = Color3.fromRGB(176, 36, 110), Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(60, 58), ZIndex = 16, Parent = button})
	Kit.corner(lip, 15)
	Kit.stroke(lip, CLOSE_EDGE, 4)
	local face = Kit.new("Frame", {Name = "Face", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(60, 58), ZIndex = 16, Parent = button})
	Kit.corner(face, 15)
	Kit.stroke(face, CLOSE_EDGE, 4)
	local gradient = Kit.new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 156, 214), Color3.fromRGB(236, 66, 152)), Rotation = 90, Parent = face,
	})
	Kit.pattern(face, "Stripes", {tile = 22, transparency = 0.72, radius = 15, fade = {0.2, 1}, rotation = 35})
	Kit.gloss(face, 15, 0.32)
	for _, angle in ipairs({45, -45}) do
		local bar = Kit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(32, 9),
			Rotation = angle, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 17, Parent = face,
		})
		Kit.round(bar)
		Kit.stroke(bar, CLOSE_EDGE, 2.5)
	end
	Kit.interactive(button, 1.1, {click = false})
	button.MouseEnter:Connect(function()
		TweenService:Create(face, Theme.Motion.Pop, {Rotation = 8}):Play()
		gradient.Color = ColorSequence.new(Color3.fromRGB(255, 178, 224), Color3.fromRGB(246, 86, 168))
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(face, Theme.Motion.Pop, {Rotation = 0}):Play()
		gradient.Color = ColorSequence.new(Color3.fromRGB(255, 156, 214), Color3.fromRGB(236, 66, 152))
		face.Position = UDim2.fromOffset(0, 0)
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(face, Theme.Motion.Press, {Position = UDim2.fromOffset(0, 4)}):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(face, Theme.Motion.Press, {Position = UDim2.fromOffset(0, 0)}):Play()
	end)
	button.Activated:Connect(onClose)
	return button
end

-- Titel-Banner: schraeges Band ueber der linken oberen Ecke, Icon-Plakette, grosser Titel, Glitzer
local NavigationLogos = require(script.Parent.NavigationLogos)

local function titleBanner(holder: Instance, id: string, title: string, color: Color3, pal: any): any
	local edge = Theme.darken(color, 0.62)
	local SLICE = Rect.new(60, 2, 452, 126)
	local root = Kit.new("Frame", {
		Name = "Banner", BackgroundTransparency = 1, Position = UDim2.fromOffset(-30, -40), Size = UDim2.fromOffset(0, 104),
		AutomaticSize = Enum.AutomaticSize.X, ZIndex = 14, Parent = holder,
	})
	local function layer(name: string, image: string, tint: Color3, transparency: number?): ImageLabel
		return Kit.new("ImageLabel", {
			Name = name, BackgroundTransparency = 1, Image = image, ImageColor3 = tint, ImageTransparency = transparency or 0,
			ScaleType = Enum.ScaleType.Slice, SliceCenter = SLICE, SliceScale = 104 / 128,
			Size = UDim2.fromScale(1, 1), ZIndex = 14, Parent = root,
		})
	end
	layer("Line", Kit.TEX.BannerLine, edge)
	local fill = layer("Fill", Kit.TEX.Banner, Color3.new(1, 1, 1))
	Kit.new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.lighten(color, 0.35)), ColorSequenceKeypoint.new(0.45, color), ColorSequenceKeypoint.new(1, pal.dark),
		}),
		Rotation = 90, Parent = fill,
	})
	layer("Stripes", Kit.TEX.BannerStripes, Color3.new(1, 1, 1), 0.82)
	local pad = Kit.frame({Name = "TitleHolder", Size = UDim2.fromOffset(0, 104), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 15, Parent = root})
	Kit.pad(pad, 0, 96, 6, 118)
	local label = Kit.title({
		Name = "Title", Text = title, TextSize = 54, FontFace = Theme.Font.Display, TextColor3 = UI.White,
		Size = UDim2.fromOffset(0, 98), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 15, Parent = pad,
	})
	Kit.stroke(label, edge, 3, 0)
	-- Titel mit leichtem Verlauf (oben weiss, unten cremig)
	Kit.new("UIGradient", {Color = ColorSequence.new(UI.White, Color3.fromRGB(255, 240, 200)), Rotation = 90, Parent = label})
	-- Icon-Plakette, leicht schraeg
	local badge = Kit.new("Frame", {
		Name = "IconBadge", BackgroundColor3 = UI.White, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(66, 54), Size = UDim2.fromOffset(78, 78), Rotation = -4, ZIndex = 16, Parent = root,
	})
	Kit.corner(badge, 18)
	Kit.stroke(badge, edge, 4)
	Kit.new("UIGradient", {Color = ColorSequence.new(UI.White, pal.tint), Rotation = 90, Parent = badge})
	local badgeScale = Kit.new("UIScale", {Parent = badge})
	if not NavigationLogos.mount(id, badge) then
		Kit.icon(Panels.ICONS[id] or "star", {Size = UDim2.new(1, 14, 1, 14), Position = UDim2.fromOffset(-7, -9), ZIndex = 17, Parent = badge})
	end
	-- Glitzer am Bandende
	Kit.sparkle(root, UDim2.new(1, -40, 0, 8), 36, 0, 16)
	Kit.sparkle(root, UDim2.new(1, 0, 0, 52), 40, 0.4, 16)
	Kit.sparkle(root, UDim2.new(1, -78, 1, -2), 30, 0.8, 16)
	Kit.sparkle(root, UDim2.fromOffset(18, 6), 26, 1.2, 17)
	return {root = root, title = label, badge = badgeScale}
end

-- Erzeugt ein leeres Fenster. Rueckgabe enthaelt content (848 x 490 Einheiten).
function Panels.create(id: string, title: string, color: Color3): any
	local gui = Panels.gui
	local root = Kit.new("Frame", {
		Name = "Panel_" .. id, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 10, Parent = gui,
	})
	-- Der abgedunkelte Hintergrund bleibt ein Button, damit Klicks nicht zur Spielwelt durchgehen,
	-- schliesst das Fenster aber nicht mehr. Geschlossen wird nur ueber das X.
	local dim = Kit.new("TextButton", {
		BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = root,
	})
	-- Active: Klicks auf das Fenster selbst werden vom Fenster abgefangen
	local holder = Kit.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 6), Active = true,
		Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y), BackgroundTransparency = 1, ZIndex = 11, Parent = root,
	})
	-- passt immer vollstaendig auf den Bildschirm (inkl. Titel-Banner oben links und X oben rechts)
	Kit.scaled(holder, {fitSize = Vector2.new(PANEL_SIZE.X + 60, PANEL_SIZE.Y + 64)})
	local pop = Kit.new("UIScale", {Parent = holder})

	-- Der Spielstein: farbiger Rahmen mit Noppen, Unterkante und Schatten
	local brick = Kit.brick({Name = "Brick", Color = color, Size = UDim2.fromScale(1, 1), ZIndex = 11, Radius = 24, Lip = 8, Studs = 12, Parent = holder})
	local body = brick.Body
	local pal = brick.Palette

	-- Kopf: schraeges Titel-Banner ueber der Ecke, Schliessen-Knopf ueber der rechten Ecke
	local header = Kit.frame({Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_HEIGHT), Parent = body})
	local translatedTitle = Localization.t("panel." .. id)
	if translatedTitle == "panel." .. id then
		translatedTitle = title
	end
	local banner = titleBanner(holder, id, translatedTitle, color, pal)
	local titleLabel = banner.title
	local badgeScale = banner.badge
	closeButton(holder, pal, function()
		Panels.close()
	end)

	-- Inhalt: helles Blatt, leicht in der Fensterfarbe getoent
	local sheet = Kit.new("Frame", {
		Name = "Sheet", BackgroundColor3 = pal.paper, Position = UDim2.fromOffset(10, HEADER_HEIGHT),
		Size = UDim2.new(1, -20, 1, -(HEADER_HEIGHT + 8)), Parent = body,
	})
	Kit.corner(sheet, 18)
	Kit.stroke(sheet, Theme.darken(color, 0.62), 3, 0.25)
	Kit.pattern(sheet, "Studs", {tile = 36, transparency = 0.93, color = color, radius = 18})
	local content = Kit.frame({Name = "Content", Position = UDim2.fromOffset(6, 5), Size = UDim2.new(1, -12, 1, -10), Parent = sheet})
	tintTree(content, pal)

	local panel = {
		id = id, root = root, content = content, pop = pop, dim = dim, color = color, palette = pal,
		studs = brick.Studs, badge = badgeScale, title = titleLabel, baseTitle = title, banner = banner.root,
	}
	registry[id] = panel
	
	Panels.registerLanguageRefresh("PanelTitle_" .. id, function()
		titleLabel.Text = Localization.t("panel." .. id)
	end)
	
	
	return panel
end

-- Nur im Studio: Fenster zum Testen per Spieler-Attribut oeffnen (DevOpenPanel = "Id"),
-- DevPanelUnlock = true hebt die Tutorial-Sperre auf
do
	local RunService = game:GetService("RunService")
	local player = game:GetService("Players").LocalPlayer
	if RunService:IsStudio() and player then
		player:GetAttributeChangedSignal("DevOpenPanel"):Connect(function()
			local id = player:GetAttribute("DevOpenPanel")
			local P: any = Panels
			if type(id) == "string" and id ~= "" then
				local guard = P.guard
				if player:GetAttribute("DevPanelUnlock") then
					P.guard = nil
				end
				Panels.open(id)
				P.guard = guard
			elseif current then
				Panels.close()
			end
		end)
	end
end

function Panels.isOpen(id: string?): boolean
	if id then
		return current == id
	end
	return current ~= nil
end

-- Einblend-Choreografie: Fenster federt auf, Noppen ploppen nacheinander, Plakette wackelt
local function animateIn(panel: any)
	panel.pop.Scale = 0.88
	panel.dim.BackgroundTransparency = 1
	TweenService:Create(panel.pop, Theme.Motion.Pop, {Scale = 1}):Play()
	TweenService:Create(panel.dim, Theme.Motion.Fade, {BackgroundTransparency = 0.5}):Play()
	for index, stud in ipairs(panel.studs) do
		stud.Scale = 0
		task.delay(0.05 + index * 0.022, function()
			TweenService:Create(stud, Theme.Motion.Pop, {Scale = 1}):Play()
		end)
	end
	if panel.banner then
		panel.banner.Position = UDim2.fromOffset(-100, -40)
		TweenService:Create(panel.banner, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(-30, -40)}):Play()
	end
	panel.badge.Scale = 0.6
	TweenService:Create(panel.badge, TweenInfo.new(0.55, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
end

function Panels.open(id: string, argument: any?)
	local panel = registry[id]
	if not panel then
		return
	end
	-- Tutorial-Sperre: Hud setzt Panels.guard, solange das Tutorial laeuft
	if (Panels :: any).guard and not (Panels :: any).guard(id) then
		return
	end
	if current and current ~= id then
		registry[current].root.Visible = false
		if registry[current].onClose then
			registry[current].onClose()
		end
	end
	current = id
	if panel.onOpen then
		panel.onOpen(argument)
	end
	panel.root.Visible = true
	animateIn(panel)
	setBlur(14)
	Sfx.ui("open", NOTES[id])
	if Panels.onOpen then
		Panels.onOpen(id)
	end
end

function Panels.close()
	if not current then
		return
	end
	local panel = registry[current]
	current = nil
	local shrink = TweenService:Create(panel.pop, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0.94})
	TweenService:Create(panel.dim, TweenInfo.new(0.12), {BackgroundTransparency = 1}):Play()
	shrink.Completed:Once(function()
		if current ~= panel.id then
			panel.root.Visible = false
		end
	end)
	shrink:Play()
	if panel.onClose then
		panel.onClose()
	end
	setBlur(0)
	Sfx.ui("close")
	if Panels.onOpen then
		Panels.onOpen(nil)
	end
end

function Panels.toggle(id: string, argument: any?)
	if current == id then
		Panels.close()
	else
		Panels.open(id, argument)
	end
end

-- Segment-Reiter in der Fensterfarbe. tabs = {{id, label, width}}. Rueckgabe: select(id)
function Panels.tabs(parent: Instance, tabs: {any}, color: Color3, onSelect: (string) -> ()): (string) -> ()
	local pal = Kit.palette(color)
	local track = Kit.new("Frame", {Name = "Tabs", BackgroundColor3 = UI.Sunk, Size = UDim2.new(0, 0, 0, 46), AutomaticSize = Enum.AutomaticSize.X, Parent = parent})
	Kit.corner(track, 15)
	Kit.stroke(track, Theme.darken(color, 0.62), 2.5, 0.35)
	Kit.pad(track, 4)
	Kit.list(track, true, 4)
	local buttons = {}
	local selected: string? = nil
	local function paint(entry: any, active: boolean, hover: boolean)
		local fade = active and 0 or 1
		TweenService:Create(entry.pill, Theme.Motion.Hover, {BackgroundTransparency = fade}):Play()
		TweenService:Create(entry.lip, Theme.Motion.Hover, {BackgroundTransparency = fade}):Play()
		TweenService:Create(entry.hover, Theme.Motion.Hover, {BackgroundTransparency = (not active and hover) and 0.45 or 1}):Play()
		entry.label.TextColor3 = active and UI.White or (hover and UI.Ink or UI.InkSoft)
		entry.stroke.Enabled = active
		if entry.pillStroke then
			entry.pillStroke.Transparency = active and 0 or 1
		end
	end
	local function select(id: string)
		selected = id
		for tabId, entry in pairs(buttons) do
			local active = tabId == id
			paint(entry, active, false)
			if active then
				entry.pop.Scale = 0.9
				TweenService:Create(entry.pop, Theme.Motion.Pop, {Scale = 1}):Play()
			end
		end
		onSelect(id)
	end
	for order, tab in ipairs(tabs) do
		local button = Kit.new("TextButton", {
			Name = "Tab_" .. tab[1], AutoButtonColor = false, Text = "", BackgroundTransparency = 1,
			Size = UDim2.fromOffset(math.min(tab[3] or 160, 190), 38), LayoutOrder = order, Parent = track,
		})
		local pop = Kit.new("UIScale", {Parent = button})
		local hover = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = button})
		Kit.corner(hover, 11)
		local lip = Kit.new("Frame", {BackgroundColor3 = pal.deep, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 1, -3), Parent = button})
		Kit.corner(lip, 11)
		local pill = Kit.new("Frame", {BackgroundColor3 = color, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -3), Parent = button})
		Kit.corner(pill, 11)
		Kit.new("UIGradient", {Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 226, 226)), Rotation = 90, Parent = pill})
		local pillStroke = Kit.stroke(pill, Theme.darken(color, 0.62), 2.5, 1)
		
		
		
		
		local label = Kit.title({
			Text = tab[2], TextSize = 16, TextColor3 = UI.InkSoft, Size = UDim2.new(1, 0, 1, -3),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = button,
		})
		local stroke = Kit.stroke(label, Theme.darken(color, 0.6), 2.2, 0)
		stroke.Enabled = false
		local entry = {button = button, label = label, pill = pill, lip = lip, hover = hover, stroke = stroke, pop = pop, pillStroke = pillStroke}
		button.MouseEnter:Connect(function()
			paint(entry, selected == tab[1], true)
			Sfx.ui("hover")
		end)
		button.MouseLeave:Connect(function()
			paint(entry, selected == tab[1], false)
		end)
		button.Activated:Connect(function()
			if selected ~= tab[1] then
				Sfx.ui("tab")
			end
			select(tab[1])
		end)
		buttons[tab[1]] = entry
	end
	local function updateLabels(newTabs)
		for _, tab in ipairs(newTabs) do
			local entry = buttons[tab[1]]
			if entry then
				entry.label.Text = tab[2]
			end
		end
	end

	return select, updateLabels
end

-- Bestaetigungsdialog ueber allem (Standard: rot, weil meist etwas verloren geht)
function Panels.confirm(text: string, confirmText: string, onConfirm: () -> (), color: Color3?)
	local gui = Panels.gui
	local tone = color or UI.Danger
	local root = Kit.new("TextButton", {
		BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1), ZIndex = 40, Parent = gui,
	})
	local holder = Kit.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(460, 240),
		BackgroundTransparency = 1, Active = true, ZIndex = 41, Parent = root,
	})
	Kit.scaled(holder, {fitSize = Vector2.new(490, 270)})
	local pop = Kit.new("UIScale", {Scale = 0.86, Parent = holder})
	TweenService:Create(pop, Theme.Motion.Pop, {Scale = 1}):Play()
	local brick = Kit.brick({Color = tone, Size = UDim2.fromScale(1, 1), ZIndex = 41, Radius = 22, Lip = 7, Studs = 6, Parent = holder})
	local pal = brick.Palette
	local heading = Kit.title({
		Text = Localization.t("confirm.title"), TextSize = 24, FontFace = Theme.Font.Display, TextColor3 = UI.White,
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 40), Parent = brick.Body,
	})
	Kit.stroke(heading, pal.deep, 2.5, 0)
	local sheet = Kit.new("Frame", {BackgroundColor3 = pal.paper, Position = UDim2.fromOffset(10, 50), Size = UDim2.new(1, -20, 1, -58), Parent = brick.Body})
	Kit.corner(sheet, 16)
	Kit.stroke(sheet, pal.deep, 2, 0.7)
	Kit.text({
		Text = text, TextSize = 18, FontFace = Theme.Font.Bold, Size = UDim2.new(1, -40, 0, 92), Position = UDim2.fromOffset(20, 6),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = sheet,
	})
	local function close()
		root:Destroy()
	end
	root.Activated:Connect(function()
		Sfx.ui("close")
		close()
	end)
	Kit.button({
		Name = "Cancel", Text = Localization.t("confirm.cancel"), Color = UI.Card, Size = UDim2.fromOffset(190, 52),
		Position = UDim2.new(0, 16, 1, -66), Parent = sheet, OnClick = close,
	})
	Kit.button({
		Name = "Confirm", Text = confirmText, Color = tone, Size = UDim2.fromOffset(190, 52),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 1, -66), Parent = sheet,
		OnClick = function()
			close()
			onConfirm()
		end,
	})
	Sfx.ui("notify")
	for index, stud in ipairs(brick.Studs) do
		stud.Scale = 0
		task.delay(0.04 + index * 0.03, function()
			TweenService:Create(stud, Theme.Motion.Pop, {Scale = 1}):Play()
		end)
	end
end

return Panels
