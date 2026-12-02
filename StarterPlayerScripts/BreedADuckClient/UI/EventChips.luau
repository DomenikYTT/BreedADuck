--!nonstrict
-- Kleine Event-Kaestchen: abgerundete Quadrate mit Icon, die zeigen, welche Events gerade laufen.
-- Normale Server-Events (EventData) und alle laufenden Mutation Events erscheinen nebeneinander
-- in einer Ecke. Beim Drueberfahren (oder Antippen am Handy) erscheint ein Tooltip mit Name,
-- Beschreibung, Multiplikator und Restzeit. Mehrere Events koennen gleichzeitig laufen.
--
-- EventChips.makeTile() wird auch vom Admin-Panel benutzt (gleiche Optik, gleicher Tooltip).
-- Start: EventChips.init() einmal im Client-Hauptscript aufrufen (nach dem Hud).
--
-- Position der Kaestchen: CHIP_ANCHOR / CHIP_POSITION weiter unten (eine Stelle zum Verschieben).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local EventData = require(Shared:WaitForChild("EventData"))
local MutationData = require(Shared:WaitForChild("MutationData"))
local Localization = require(Shared:WaitForChild("DisplayText"))

local EventChips = {}

local LocalPlayer = Players.LocalPlayer

-- Ecke fuer die Kaestchen (unten links). Beispiele:
--   oben rechts:  AnchorPoint (1, 0), Position UDim2.new(1, -14, 0, 70)
local CHIP_ANCHOR = Vector2.new(0, 1)
local CHIP_POSITION = UDim2.new(0, 14, 1, -14)
local CHIP_SIZE = 54

-- Icons der normalen Events
local EVENT_ICONS = {starfall = "⭐", goldrush = "💰", luckymoon = "🌙", turbohatch = "🥚", candy = "🍬"}

local TIP_WIDTH = 250
local PANEL = Color3.fromRGB(26, 28, 42)
local INK = Color3.fromRGB(255, 255, 255)
local INK_SOFT = Color3.fromRGB(190, 196, 220)

local function resolve(value: any): any
	if type(value) == "function" then
		local ok, result = pcall(value)
		return ok and result or ""
	end
	return value or ""
end

-- Tooltip (einer je ScreenGui) ---------------------------------------------------------------------
local tooltips: {[ScreenGui]: any} = {}

local function tooltipFor(gui: ScreenGui): any
	local existing = tooltips[gui]
	if existing and existing.frame.Parent then
		return existing
	end
	local frame = Instance.new("Frame")
	frame.Name = "EventTooltip"
	frame.Visible = false
	frame.ZIndex = 1000
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 0.04
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromOffset(TIP_WIDTH, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Active = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	padding.Parent = frame
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame

	local function label(order: number, size: number, font: Enum.Font, color: Color3): TextLabel
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.LayoutOrder = order
		text.Size = UDim2.new(1, 0, 0, 0)
		text.AutomaticSize = Enum.AutomaticSize.Y
		text.TextWrapped = true
		text.RichText = false
		text.Font = font
		text.TextSize = size
		text.TextColor3 = color
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextYAlignment = Enum.TextYAlignment.Top
		text.ZIndex = 1001
		text.Text = ""
		text.Parent = frame
		return text
	end
	local entry = {
		frame = frame,
		stroke = stroke,
		title = label(1, 21, Enum.Font.FredokaOne, INK),
		desc = label(2, 14, Enum.Font.GothamMedium, INK_SOFT),
		extra = label(3, 14, Enum.Font.GothamBold, INK),
		time = label(4, 14, Enum.Font.GothamMedium, INK_SOFT),
	}
	tooltips[gui] = entry
	return entry
end

-- Texte des Tooltips (auch bei Sprachwechsel neu gesetzt)
local function fillTooltip(tip: any, spec: any)
	tip.title.Text = tostring(resolve(spec.title))
	tip.title.TextColor3 = spec.color
	tip.desc.Text = tostring(resolve(spec.desc))
	local extra = tostring(resolve(spec.extra))
	tip.extra.Text = extra
	tip.extra.Visible = extra ~= ""
	tip.stroke.Color = spec.color
end

-- Fenster ueber das Kaestchen setzen (unten am Kaestchen verankert, waechst also nach oben und
-- ueberlappt es nie). Passt es oben nicht, kommt es darunter.
function EventChips.placeTooltip(tip: any)
	local current = tip.current
	local gui = tip.gui
	if not current or not gui or not current.button.Parent then
		return
	end
	local button = current.button
	local screen = gui.AbsoluteSize
	local position, extent = button.AbsolutePosition, button.AbsoluteSize
	local x = math.clamp(position.X + extent.X / 2 - TIP_WIDTH / 2, 8, math.max(8, screen.X - TIP_WIDTH - 8))
	local height = tip.frame.AbsoluteSize.Y
	if height > 0 and position.Y - height - 12 < 8 then
		tip.frame.AnchorPoint = Vector2.new(0, 0)
		tip.frame.Position = UDim2.fromOffset(x, position.Y + extent.Y + 10)
	else
		tip.frame.AnchorPoint = Vector2.new(0, 1)
		tip.frame.Position = UDim2.fromOffset(x, position.Y - 10)
	end
end

local function showTooltip(button: GuiObject, spec: any)
	local gui = button:FindFirstAncestorOfClass("ScreenGui")
	if not gui then
		return
	end
	local tip = tooltipFor(gui)
	fillTooltip(tip, spec)
	tip.current = {button = button, spec = spec}
	tip.gui = gui
	tip.frame.Visible = true
	EventChips.placeTooltip(tip)
end

local function hideTooltip(button: GuiObject)
	local gui = button:FindFirstAncestorOfClass("ScreenGui")
	local tip = gui and tooltips[gui]
	if tip and tip.current and tip.current.button == button then
		tip.frame.Visible = false
		tip.current = nil
	end
end

-- Restzeit im Tooltip mitlaufen lassen
RunService.Heartbeat:Connect(function()
	for _, tip in pairs(tooltips) do
		local current = tip.current
		if current and tip.frame.Visible then
			EventChips.placeTooltip(tip)
			local ends = resolve(current.spec.ends)
			if type(ends) == "number" then
				tip.time.Text = MutationData.t("mut.left", EventChips.formatTime(ends - workspace:GetServerTimeNow()))
				tip.time.Visible = true
			else
				tip.time.Visible = false
			end
		end
	end
end)

-- Sprachwechsel: geoeffnete Tooltips neu beschriften (die Kaesten selbst zeigen nur Icons und Zeiten)
Localization.onChanged(function()
	for _, tip in pairs(tooltips) do
		if tip.current and tip.frame.Visible then
			fillTooltip(tip, tip.current.spec)
		end
	end
end)

function EventChips.formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Ein Kaestchen bauen. spec:
--   icon   = Text/Emoji            color = Rahmen-/Akzentfarbe
--   title  = Text oder Funktion    desc  = Text oder Funktion    extra = Text oder Funktion (z. B. Multiplikator)
--   ends   = Zahl oder Funktion (Ende in Serverzeit, fuer Countdown im Tooltip, optional)
--   onClick = Funktion (optional)  size = Kantenlaenge (Standard CHIP_SIZE)
-- Rueckgabe: {button, setActive(bool), setBadge(text?)}
function EventChips.makeTile(parent: Instance, spec: any): any
	local size = spec.size or CHIP_SIZE
	local button = Instance.new("TextButton")
	button.Name = spec.name or "EventTile"
	button.Text = ""
	button.AutoButtonColor = false
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = PANEL
	button.BackgroundTransparency = 0.08
	button.LayoutOrder = spec.order or 0
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, math.floor(size * 0.28))
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = spec.color
	stroke.Thickness = 2
	stroke.Transparency = 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, spec.badge and 0.42 or 0.5)
	icon.Size = UDim2.fromScale(1, 0.7)
	icon.Font = Enum.Font.GothamBold
	icon.TextScaled = true
	icon.Text = spec.icon or "?"
	icon.TextColor3 = INK
	icon.Parent = button

	local badge = Instance.new("TextLabel")
	badge.BackgroundTransparency = 1
	badge.AnchorPoint = Vector2.new(0.5, 1)
	badge.Position = UDim2.new(0.5, 0, 1, -2)
	badge.Size = UDim2.new(1, -4, 0, math.max(12, math.floor(size * 0.26)))
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = math.max(10, math.floor(size * 0.22))
	badge.TextColor3 = spec.color
	badge.Text = ""
	badge.Visible = false
	badge.Parent = button

	local api = {button = button}
	local active = true

	-- on = "laeuft gerade" bzw. "ausgewaehlt": heller Rahmen und getoente Flaeche
	function api.setActive(on: boolean)
		active = on
		stroke.Transparency = on and 0 or 0.4
		stroke.Thickness = on and 3.5 or 2
		button.BackgroundColor3 = on and spec.color:Lerp(PANEL, 0.6) or PANEL
	end

	function api.setBadge(text: string?)
		badge.Text = text or ""
		badge.Visible = text ~= nil and text ~= ""
	end

	button.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), {Scale = 1.08}):Play()
		if not spec.noTooltip then
			showTooltip(button, spec)
		end
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), {Scale = 1}):Play()
		hideTooltip(button)
	end)
	button.Activated:Connect(function()
		-- Am Handy gibt es kein Hover: Antippen zeigt den Tooltip kurz
		if not spec.noTooltip and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			showTooltip(button, spec)
			task.delay(3, function()
				hideTooltip(button)
			end)
		end
		if spec.onClick then
			spec.onClick()
		end
	end)
	button.Destroying:Connect(function()
		hideTooltip(button)
	end)

	api.setActive(spec.active ~= false)
	return api
end

-- Knopf mit Emoji und Name ("👽 Glitched") statt nur Icon: fuer das Admin-Panel. Gleicher Tooltip.
-- spec wie bei makeTile, zusaetzlich: text = Funktion, die den Knopftext liefert (Emoji + Name, folgt der Sprache)
-- Rueckgabe: {button, setActive(bool), setBadge(text?), refresh()}
function EventChips.makeButton(parent: Instance, spec: any): any
	local button = Instance.new("TextButton")
	button.Name = spec.name or "EventButton"
	button.AutoButtonColor = false
	button.Text = ""
	button.AutomaticSize = Enum.AutomaticSize.X
	button.Size = UDim2.fromOffset(0, spec.height or 42)
	button.BackgroundColor3 = PANEL
	button.BackgroundTransparency = 0.08
	button.LayoutOrder = spec.order or 0
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = spec.color
	stroke.Thickness = 2
	stroke.Transparency = 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	padding.Parent = button

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 17
	label.TextColor3 = INK
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Parent = button

	local api = {button = button}
	local badgeText = ""
	local function paintText()
		local base = tostring(resolve(spec.text))
		label.Text = badgeText ~= "" and (base .. "  ·  " .. badgeText) or base
	end
	api.refresh = paintText

	function api.setActive(on: boolean)
		stroke.Transparency = on and 0 or 0.4
		stroke.Thickness = on and 3.5 or 2
		button.BackgroundColor3 = on and spec.color:Lerp(PANEL, 0.6) or PANEL
	end
	function api.setBadge(text: string?)
		local new = text or ""
		if new ~= badgeText then
			badgeText = new
			paintText()
		end
	end

	button.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), {Scale = 1.05}):Play()
		showTooltip(button, spec)
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), {Scale = 1}):Play()
		hideTooltip(button)
	end)
	button.Activated:Connect(function()
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			showTooltip(button, spec)
			task.delay(3, function()
				hideTooltip(button)
			end)
		end
		if spec.onClick then
			spec.onClick()
		end
	end)
	button.Destroying:Connect(function()
		hideTooltip(button)
	end)
	-- Sprachwechsel: Text neu setzen
	Localization.onChanged(function()
		if button.Parent then
			paintText()
		end
	end)

	api.setActive(spec.active ~= false)
	paintText()
	return api
end

-- Beschreibungstexte -----------------------------------------------------------------------------
local function mutationSpec(id: string, ends: any): any
	local mutation = MutationData.get(id)
	return {
		name = "MutationChip_" .. id,
		badge = true,
		icon = mutation.icon,
		color = mutation.color,
		order = 100 + mutation.order,
		ends = ends,
		title = function()
			return mutation.icon .. " " .. MutationData.nameOf(id)
		end,
		desc = function()
			return MutationData.descOf(id)
		end,
		extra = function()
			local settings = mutation.event
			local text = MutationData.t("mut.multiplier", string.format("%g", mutation.multiplier)) .. "\n"
				.. MutationData.t("mut.chance", settings.tick, math.floor(settings.chance * 100 + 0.5))
			if mutation.exclusive then
				text ..= "\n" .. MutationData.t("mut.exclusive")
			end
			return text
		end,
	}
end
EventChips.mutationSpec = mutationSpec

local function eventSpec(id: string, ends: any): any
	local def = EventData.get(id)
	return {
		name = "EventChip_" .. id,
		badge = true,
		icon = EVENT_ICONS[id] or "✨",
		color = def and def.color or Color3.fromRGB(255, 220, 120),
		order = (def and table.find(EventData.List, def) or 1),
		ends = ends,
		title = function()
			local key = "event." .. id .. ".name"
			return MutationData.Text[key] and MutationData.t(key) or (def and def.name or id)
		end,
		desc = function()
			local key = "event." .. id .. ".desc"
			return MutationData.Text[key] and MutationData.t(key) or (def and def.desc or "")
		end,
		extra = "",
	}
end
EventChips.eventSpec = eventSpec
EventChips.EVENT_ICONS = EVENT_ICONS

-- Laufende Mutation Events aus dem Root-Attribut lesen: {{id, ends}}
function EventChips.activeMutations(): {any}
	local list = {}
	local raw = Root:GetAttribute("MutationEvents")
	if type(raw) == "string" and raw ~= "" then
		local time = workspace:GetServerTimeNow()
		for entry in string.gmatch(raw, "[^;]+") do
			local id, ends = string.match(entry, "^([%w_]+)=([%d%.]+)$")
			local number = tonumber(ends)
			if id and number and MutationData.get(id) and number > time then
				table.insert(list, {id = id, ends = number})
			end
		end
	end
	table.sort(list, function(a: any, b: any): boolean
		return (MutationData.get(a.id) :: any).order < (MutationData.get(b.id) :: any).order
	end)
	return list
end

-- HUD -----------------------------------------------------------------------------------------------
local holder: Frame? = nil
local tiles: {[string]: any} = {}

local function refresh()
	if not holder then
		return
	end
	local wanted: {[string]: any} = {}

	local eventId = EventData.active()
	if eventId then
		local ends = Root:GetAttribute("EventEnds")
		wanted["event:" .. eventId] = eventSpec(eventId, ends)
	end
	for _, running in ipairs(EventChips.activeMutations()) do
		wanted["mutation:" .. running.id] = mutationSpec(running.id, running.ends)
	end

	for key, tile in pairs(tiles) do
		if not wanted[key] then
			tile.button:Destroy()
			tiles[key] = nil
		end
	end
	for key, spec in pairs(wanted) do
		local tile = tiles[key]
		if not tile then
			tile = EventChips.makeTile(holder, spec)
			tiles[key] = tile
		end
		tile.ends = spec.ends
	end
	holder.Visible = next(tiles) ~= nil
end

function EventChips.init()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "EventChips"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Parent = playerGui

	holder = Instance.new("Frame")
	holder.Name = "Chips"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = CHIP_ANCHOR
	holder.Position = CHIP_POSITION
	holder.Size = UDim2.fromOffset(0, CHIP_SIZE)
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Visible = false
	holder.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Parent = holder

	Root:GetAttributeChangedSignal("MutationEvents"):Connect(refresh)
	Root:GetAttributeChangedSignal("Event"):Connect(refresh)
	Root:GetAttributeChangedSignal("EventEnds"):Connect(refresh)
	refresh()

	-- Abgelaufene Kaestchen verschwinden auch ohne neue Attribute (Zeit laeuft einfach ab)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < 0.5 then
			return
		end
		elapsed = 0
		for key, tile in pairs(tiles) do
			local ends = tile.ends
			if type(ends) == "number" then
				local left = ends - workspace:GetServerTimeNow()
				tile.setBadge(EventChips.formatTime(left))
				if left <= -0.5 then
					refresh()
					break
				end
			end
		end
	end)
end

return EventChips