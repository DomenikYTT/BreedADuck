--!strict
-- Anordnung des HUD fuer jede Bildschirmgroesse (nutzt UI.Responsive) + Einklappen.
-- Linke Spalte:  Event-Anzeigen (EventStack) oben, darunter das Menue (Menu)
-- Rechte Spalte: Seiten-Knoepfe (SideButtons) zwischen Rangliste und Geldboerse (Wallet)
-- Obere Mitte:   Ziel, Tagesbonus, Belohnungen, Banner mit mitwachsenden Abstaenden
-- Jede Spalte hat eine kleine Lasche zum Ein- und Ausklappen; die Rangliste bekommt einen
-- Knopf (wichtig auf Handys/Tablets ohne Tab-Taste). Startzustand je Geraeteprofil.
-- Passt eine Spalte nicht in den freien Platz, wird sie gleichmaessig verkleinert statt zu
-- ueberlappen oder abgeschnitten zu werden.
local TweenService = game:GetService("TweenService")

local Responsive = require(script.Parent.Responsive)
local Kit = require(script.Parent.Kit)
local UI = Kit.Theme.UI

local HudLayout = {}

local SLIDE = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local TAB = Vector2.new(26, 54) -- Lasche (unskaliert)

-- Obere Mitte: Abstand zur Ziel-Anzeige (Objective) bei Massstab 1
local TOP_STACK = {
	{name = "Objective", offset = 0},
	{name = "DailyReady", offset = 41.67},
	{name = "RewardPopups", offset = 45},
	{name = "Banners", offset = 83.33},
}
local BOTTOM_STACK = {
	{name = "Toasts", offset = 63.33}, -- ueber der Aktionsleiste
}

-- eingeklappt?
local collapsed: {[string]: boolean} = {}
local userSet: {[string]: boolean} = {}
local targets: {[Instance]: UDim2} = {}

local function uiScaleOf(frame: Instance): UIScale?
	return frame:FindFirstChildOfClass("UIScale")
end

local function hasVisibleContent(frame: Instance?): boolean
	if not frame then
		return false
	end
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.Y > 1 then
			return true
		end
	end
	return false
end

local function topOf(gui: ScreenGui, frame: Instance?): number?
	if frame and frame:IsA("GuiObject") and frame.Visible and frame.AbsoluteSize.Y > 1 then
		return frame.AbsolutePosition.Y - gui.AbsolutePosition.Y
	end
	return nil
end

-- Position setzen; horizontale Spruenge (Ein-/Ausklappen) werden animiert
local function place(frame: GuiObject, position: UDim2)
	if targets[frame] == position then
		return
	end
	local old = targets[frame]
	targets[frame] = position
	local slide = old ~= nil and math.abs(old.X.Offset - position.X.Offset) > 4
	if slide then
		TweenService:Create(frame, SLIDE, {Position = position}):Play()
	elseif frame.Position ~= position then
		frame.Position = position
	end
end

local function setOffsetY(frame: GuiObject?, scaleY: number, y: number)
	if not frame then
		return
	end
	place(frame, UDim2.new(frame.Position.X.Scale, frame.Position.X.Offset, scaleY, math.floor(y + 0.5)))
end

-- Spalte zwischen top und bottom einpassen. Rueckgabe: Mitte und Hoehe (GUI-Koordinaten)
local function fitColumn(gui: ScreenGui, frame: GuiObject?, top: number, bottom: number, centerOffset: number, x: UDim): (number?, number?)
	if not frame then
		return nil, nil
	end
	local uiScale = uiScaleOf(frame)
	if not uiScale or uiScale.Scale <= 0 then
		return nil, nil
	end
	local global = Responsive.scale()
	local baseHeight = frame.AbsoluteSize.Y / uiScale.Scale
	if baseHeight <= 1 then
		return nil, nil
	end
	local available = math.max(40, bottom - top)
	local scale = global
	if baseHeight * scale > available then
		scale = math.max(0.25, available / baseHeight)
	end
	Responsive.setOptions(uiScale, {fit = false, multiplier = scale / global})
	local height = baseHeight * scale
	local center = gui.AbsoluteSize.Y / 2 + centerOffset * global
	center = math.clamp(center, top + height / 2, math.max(top + height / 2, bottom - height / 2))
	if frame.AnchorPoint.Y ~= 0.5 then
		frame.AnchorPoint = Vector2.new(frame.AnchorPoint.X, 0.5)
	end
	place(frame, UDim2.new(x.Scale, x.Offset, 0, math.floor(center + 0.5)))
	return center, height
end

-- Lasche zum Ein-/Ausklappen
local function makeTab(gui: ScreenGui, name: string, onClick: () -> ()): (TextButton, TextLabel)
	local button = Kit.new("TextButton", {
		Name = "Collapse_" .. name, AutoButtonColor = false, Text = "",
		BackgroundColor3 = UI.Glass, BackgroundTransparency = 0.18,
		AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(TAB.X, TAB.Y), ZIndex = 21, Parent = gui,
	})
	Kit.corner(button, 10)
	Kit.stroke(button, UI.White, 1.5, 0.6)
	local arrow = Kit.new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "‹",
		FontFace = Kit.Theme.Font.Display, TextSize = 26, TextColor3 = UI.White, ZIndex = 22, Parent = button,
	})
	Kit.scaled(button, {fit = false})
	button.MouseEnter:Connect(function()
		button.BackgroundTransparency = 0.02
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundTransparency = 0.18
	end)
	button.Activated:Connect(onClick)
	return button, arrow
end

function HudLayout.isCollapsed(name: string): boolean
	return collapsed[name] == true
end

function HudLayout.attach(gui: ScreenGui)
	local busy = false
	local queued = false
	local tabs: {[string]: any} = {}

	local Leaderboard: any = nil
	pcall(function()
		Leaderboard = require(script.Parent.Leaderboard)
	end)

	-- Startzustand aus dem Geraeteprofil (bis der Spieler selbst klickt)
	local function applyDefaults()
		local defaults = Responsive.profile().collapse or {}
		for _, name in ipairs({"Menu", "SideButtons", "EventStack"}) do
			if not userSet[name] then
				collapsed[name] = defaults[name] == true
			end
		end
	end
	applyDefaults()

	local layout: () -> ()
	local function queue()
		if queued then
			return
		end
		queued = true
		task.defer(function()
			layout()
		end)
	end
	HudLayout.refresh = queue

	local function toggle(name: string)
		userSet[name] = true
		collapsed[name] = not collapsed[name]
		queue()
	end
	HudLayout.toggle = toggle

	for _, name in ipairs({"Menu", "SideButtons", "EventStack"}) do
		local button, arrow = makeTab(gui, name, function()
			toggle(name)
		end)
		tabs[name] = {button = button, arrow = arrow}
	end
	-- Ranglisten-Knopf
	local boardButton, boardArrow = makeTab(gui, "Leaderboard", function()
		if Leaderboard and Leaderboard.toggle then
			Leaderboard.toggle()
		end
	end)
	boardButton.AnchorPoint = Vector2.new(1, 0)
	boardButton.Size = UDim2.fromOffset(TAB.Y, TAB.X + 6)
	boardArrow.Text = "🏆"
	boardArrow.TextSize = 18

	local function placeTab(name: string, x: number, y: number, arrow: string, visible: boolean)
		local tab = tabs[name]
		if not tab then
			return
		end
		tab.button.Visible = visible
		tab.arrow.Text = arrow
		place(tab.button, UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5)))
	end

	layout = function()
		queued = false
		if busy or not gui.Parent then
			return
		end
		busy = true
		local margin = Responsive.margin()
		local device = Responsive.device()
		local touchLayout = device == "phone" or device == "tablet"
		local leftEdge, rightEdge = 12, 10
		if touchLayout then
			local padding = device == "phone" and 2 or 4
			local safe = game:GetService("GuiService"):GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
			leftEdge = math.max(0, safe.Min.X - gui.AbsolutePosition.X) + padding
			rightEdge = math.max(0, gui.AbsolutePosition.X + gui.AbsoluteSize.X - safe.Max.X) + padding
		end
		local scale = Responsive.scale()
		local top = Responsive.topInset() + margin
		local height = gui.AbsoluteSize.Y
		local width = gui.AbsoluteSize.X
		local y0 = Responsive.topInset() + 8
		local tabW = TAB.X * scale
		local gap = 4

		-- Obere Mitte
		local centerItems = {}
		for _, item in ipairs(TOP_STACK) do
			local frame = gui:FindFirstChild(item.name) :: GuiObject?
			if frame then
				local y = y0 + item.offset * scale
				setOffsetY(frame, 0, y)
				table.insert(centerItems, {frame = frame, y = y})
			end
		end
		for _, item in ipairs(BOTTOM_STACK) do
			setOffsetY(gui:FindFirstChild(item.name) :: GuiObject?, 1, -(margin + 4 + item.offset * scale))
		end

		-- Event-Anzeigen oben links
		local stack = gui:FindFirstChild("EventStack") :: GuiObject?
		local stackBottom: number? = nil
		local stackHas = stack ~= nil and hasVisibleContent(stack)
		if stack and stackHas then
			local stackWidth, stackHeight = 0, 0
			local topAbs = stack.AbsolutePosition.Y
			local leftAbs = stack.AbsolutePosition.X
			for _, child in ipairs(stack:GetChildren()) do
				if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.Y > 1 then
					stackWidth = math.max(stackWidth, child.AbsolutePosition.X - leftAbs + child.AbsoluteSize.X)
					stackHeight = math.max(stackHeight, child.AbsolutePosition.Y - topAbs + child.AbsoluteSize.Y)
				end
			end
			local y = y0
			local stackLeft, stackRight = 12, 12 + stackWidth + gap + tabW
			for _, item in ipairs(centerItems) do
				local frame = item.frame
				local visible = frame.Visible and frame.AbsoluteSize.Y > 1
				if visible and (frame.Name == "Banners" or frame.Name == "RewardPopups") then
					visible = hasVisibleContent(frame)
				end
				if visible then
					local left = width / 2 - frame.AbsoluteSize.X / 2
					local right = width / 2 + frame.AbsoluteSize.X / 2
					if left < stackRight + margin and right > stackLeft - margin then
						y = math.max(y, item.y + frame.AbsoluteSize.Y + margin)
					end
				end
			end
			local folded = collapsed.EventStack
			local x = folded and -(stackWidth + 24) or leftEdge
			place(stack, UDim2.new(0, x, 0, math.floor(y + 0.5)))
			placeTab("EventStack", folded and leftEdge or (leftEdge + stackWidth + gap), y + math.min(stackHeight, TAB.Y * scale) / 2, folded and "›" or "‹", true)
			stackBottom = folded and (y + TAB.Y * scale) or (y + stackHeight)
		else
			placeTab("EventStack", 0, 0, "‹", false)
		end

		-- Linke Spalte: Menue
		local menu = gui:FindFirstChild("Menu") :: GuiObject?
		if menu then
			local leftTop = stackBottom and (stackBottom + margin) or top
			local folded = collapsed.Menu
			local menuWidth = menu.AbsoluteSize.X
			local center = fitColumn(gui, menu, leftTop, height - margin, 14, UDim.new(0, folded and -(menuWidth + 24) or leftEdge))
			if center then
				placeTab("Menu", folded and leftEdge or (leftEdge + menu.AbsoluteSize.X + gap), center, folded and "›" or "‹", menu.Visible)
			end
		end

		-- Rangliste-Knopf und rechte Spalte
		local rightTop = top
		local playerGui = gui.Parent
		local board = playerGui and playerGui:FindFirstChild("LeaderboardGui")
		local boardFrame = board and board:FindFirstChild("Leaderboard") :: GuiObject?
		local boardShown = Leaderboard and Leaderboard.isShown and Leaderboard.isShown() or false
		local boardLeft = width - margin
		if boardFrame and (board :: ScreenGui).Enabled and boardShown then
			local left = boardFrame.AbsolutePosition.X - gui.AbsolutePosition.X
			if left < width - 4 then
				boardLeft = left
				rightTop = math.max(rightTop, boardFrame.AbsolutePosition.Y - gui.AbsolutePosition.Y + boardFrame.AbsoluteSize.Y + margin)
			end
		end
		boardButton.Visible = boardFrame ~= nil and (board :: ScreenGui).Enabled and gui.Enabled
		boardArrow.Text = boardShown and "🏆›" or "🏆"
		local boardTop = Responsive.topInset() + 8
		place(boardButton, UDim2.fromOffset(math.floor((boardShown and boardLeft - gap or width - margin) + 0.5), boardTop))
		if not boardShown then
			rightTop = math.max(rightTop, boardTop + (TAB.X + 6) * scale + margin)
		end

		local side = gui:FindFirstChild("SideButtons") :: GuiObject?
		local wallet = gui:FindFirstChild("Wallet") :: GuiObject?
		-- Handy/Tablet: Coins & Co. sitzen direkt neben dem Verkaufen-Knopf (Aktionsleiste unten).
		-- Ist rechts daneben kein Platz (Hochformat), stehen sie mittig direkt darueber.
		if wallet then
			wallet:SetAttribute("LayoutManaged", touchLayout)
			if touchLayout then
				local actions = gui:FindFirstChild("Actions") :: GuiObject?
				local actionsWidth = actions and actions.AbsoluteSize.X or 0
				local actionsHeight = actions and actions.AbsoluteSize.Y or 0
				local actionsBottom = actions and -actions.Position.Y.Offset or 16
				local walletWidth = wallet.AbsoluteSize.X
				local fitsBeside = width / 2 + actionsWidth / 2 + gap * 2 + walletWidth <= width - margin
				local anchor, position
				if fitsBeside then
					anchor = Vector2.new(0, 1)
					position = UDim2.new(0.5, math.floor(actionsWidth / 2 + gap * 2), 1, -actionsBottom)
				else
					-- mittig ueber der Leiste: frei vom Springen-Knopf unten rechts
					anchor = Vector2.new(0.5, 1)
					position = UDim2.new(0.5, 0, 1, -math.floor(actionsBottom + actionsHeight + gap * 2))
				end
				if wallet.AnchorPoint ~= anchor then
					wallet.AnchorPoint = anchor
				end
				if wallet.Position ~= position then
					wallet.Position = position
				end
				-- Hinweise (Toasts) bleiben ueber der Geldboerse, wenn sie ueber der Leiste steht
				local toasts = gui:FindFirstChild("Toasts") :: GuiObject?
				if toasts and not fitsBeside then
					local walletTopY = height - (actionsBottom + actionsHeight + gap * 2) - wallet.AbsoluteSize.Y
					setOffsetY(toasts, 1, -(height - walletTopY + gap * 2))
				end
			elseif wallet.AnchorPoint ~= Vector2.new(1, 1) then
				wallet.AnchorPoint = Vector2.new(1, 1)
				wallet.Position = UDim2.new(1, -12, 1, -12)
			end
		end
		if side then
			local folded = collapsed.SideButtons
			local sideWidth = side.AbsoluteSize.X
			local columnBottom: number
			if touchLayout then
				-- Platz fuer den Springen-Knopf unten rechts frei lassen
				columnBottom = height - (height <= 500 and 92 or 138)
			else
				local walletTop = topOf(gui, wallet)
				columnBottom = (walletTop and walletTop - margin) or (height - margin)
			end
			local center = fitColumn(gui, side, rightTop, columnBottom, 30, UDim.new(1, folded and (sideWidth + 24) or -rightEdge))
			if center then
				placeTab("SideButtons", folded and (width - rightEdge - tabW) or (width - rightEdge - side.AbsoluteSize.X - gap - tabW), center, folded and "‹" or "›", side.Visible)
			end
		end
		busy = false
	end

	Responsive.changed:Connect(function()
		applyDefaults()
		queue()
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
	gui:GetPropertyChangedSignal("Enabled"):Connect(queue)

	local function watch(frame: Instance?)
		if frame and frame:IsA("GuiObject") then
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
			frame:GetPropertyChangedSignal("Visible"):Connect(queue)
		end
	end
	for _, name in ipairs({"Menu", "SideButtons", "Wallet", "Objective", "DailyReady", "Actions"}) do
		watch(gui:FindFirstChild(name))
	end
	local wallet = gui:FindFirstChild("Wallet")
	if wallet and wallet:IsA("GuiObject") then
		wallet:GetPropertyChangedSignal("AbsolutePosition"):Connect(queue)
	end
	for _, name in ipairs({"Banners", "RewardPopups", "EventStack"}) do
		local holder = gui:FindFirstChild(name)
		if holder then
			for _, child in ipairs(holder:GetChildren()) do
				watch(child)
			end
			holder.ChildAdded:Connect(function(child)
				watch(child)
				queue()
			end)
			holder.ChildRemoved:Connect(queue)
		end
	end
	task.spawn(function()
		local playerGui = gui.Parent
		local board = playerGui and playerGui:WaitForChild("LeaderboardGui", 30)
		local frame = board and board:WaitForChild("Leaderboard", 10)
		if frame and frame:IsA("GuiObject") then
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
		end
		if Leaderboard and Leaderboard.changed then
			Leaderboard.changed:Connect(function()
				task.delay(0.4, queue) -- nach dem Reinfahren neu anordnen
				queue()
			end)
		end
		queue()
	end)
	queue()
end

return HudLayout
