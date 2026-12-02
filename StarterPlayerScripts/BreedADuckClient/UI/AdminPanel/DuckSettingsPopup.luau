
-- DuckSettingsPopup.luau
-- Duck-Einstellungen fuer das Admin-Panel.
-- Das Popup wird rechts neben dem Admin-Panel eingeblendet.

local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Kit)
local EventChips = require(script.Parent.Parent.EventChips)

local DuckSettingsPopup = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color

local MutationData = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("BreedADuck")
		:WaitForChild("Shared")
		:WaitForChild("MutationData")
)

-- =========================================================
-- STANDARDWERTE: Hier kannst du die Defaults konfigurieren.
-- =========================================================

local DEFAULTS = {
	shiny = false,
	perfect = false,
	showEggAnimation = true,
	mutationCutscene = false,

	mutations = {},
}

local COLORS = {
	enabled = Color.Green,
	disabled = Color.Red,
	panel = Color3.fromRGB(255, 255, 255),
	border = Color3.fromRGB(190, 190, 205),
}

local POPUP_WIDTH = 300
local POPUP_HEIGHT = 430

local function copyDefaults()
	local result = {
		shiny = DEFAULTS.shiny,
		perfect = DEFAULTS.perfect,
		showEggAnimation = DEFAULTS.showEggAnimation,
		mutationCutscene = DEFAULTS.mutationCutscene,
		mutations = {},
	}

	for _, id in ipairs(DEFAULTS.mutations) do
		result.mutations[id] = true
	end

	return result
end

function DuckSettingsPopup.create(content, duckCard, preview, onChanged)
	local values = copyDefaults()
	local mutationTiles = {}

	local popupOpen = false
	local popupPosition = UDim2.fromOffset(0, 0)

	local function changed()
		if onChanged then
			onChanged()
		end
	end

	-- -----------------------------------------------------
	-- Duck Settings Button
	-- -----------------------------------------------------

	local settingsButton = Kit.new("TextButton", {
		Name = "DuckSettings",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = Color.Indigo,
		Position = UDim2.fromOffset(0, 172),
		Size = UDim2.new(1, 0, 0, 38),
		Parent = preview,
	})

	Kit.corner(settingsButton, 12)
	Kit.stroke(settingsButton, Theme.darken(Color.Indigo, 0.45), 2)

	local settingsLabel = Kit.title({
		Text = "Duck Settings ⚙",
		TextSize = 16,
		TextColor3 = UI.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = settingsButton,
	})

	Kit.interactive(settingsButton, 1.04)

	-- -----------------------------------------------------
	-- Popup
	-- -----------------------------------------------------

	local popup = Kit.new("Frame", {
		Name = "DuckSettingsPopup",
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(POPUP_WIDTH, POPUP_HEIGHT),
		Position = UDim2.fromOffset(0, 0),
		Visible = false,
		ZIndex = 30,
		Parent = content,
	})

	Kit.corner(popup, 16)
	Kit.stroke(popup, COLORS.border, 2)

	local popupScale = Kit.new("UIScale", {
		Scale = 1,
		Parent = popup,
	})

	local function updatePopupPosition()
		local contentPosition = content.AbsolutePosition
		local duckPosition = duckCard.AbsolutePosition
		local duckSize = duckCard.AbsoluteSize

		local x = duckPosition.X + duckSize.X + 12 - contentPosition.X
		local y = duckPosition.Y + 42 - contentPosition.Y

		popupPosition = UDim2.fromOffset(x, y)

		if not popupOpen then
			popup.Position = popupPosition + UDim2.fromOffset(-24, 0)
		end
	end

	duckCard:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePopupPosition)
	duckCard:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePopupPosition)
	content:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePopupPosition)

	updatePopupPosition()

	-- -----------------------------------------------------
	-- Popup Header
	-- -----------------------------------------------------

	local header = Kit.title({
		Text = "Duck Settings",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 30),
		ZIndex = 31,
		Parent = popup,
	})

	local closeButton = Kit.new("TextButton", {
		Name = "CloseDuckSettings",
		AutoButtonColor = false,
		Text = "X",
		FontFace = Theme.Font.Bold,
		TextSize = 16,
		TextColor3 = UI.White,
		BackgroundColor3 = Color.Red,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(28, 28),
		ZIndex = 32,
		Parent = popup,
	})

	Kit.corner(closeButton, 8)

	-- -----------------------------------------------------
	-- Settings Heading
	-- -----------------------------------------------------

	Kit.title({
		Text = "Settings",
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 48),
		Size = UDim2.new(1, -20, 0, 24),
		ZIndex = 31,
		Parent = popup,
	})

	local settingsList = Kit.frame({
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 78),
		Size = UDim2.new(1, -24, 0, 160),
		ZIndex = 31,
		Parent = popup,
	})

	Kit.list(settingsList, false, 5)

	-- -----------------------------------------------------
	-- Toggle Buttons
	-- -----------------------------------------------------

	local toggleButtons = {}

	local function createToggle(key, labelText, color)
		local button = Kit.new("TextButton", {
			Name = "DuckSetting_" .. key,
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = UI.Sunk,
			Size = UDim2.new(1, 0, 0, 34),
			ZIndex = 32,
			Parent = settingsList,
		})

		Kit.corner(button, 9)

		local label = Kit.title({
			Text = "",
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 33,
			Parent = button,
		})

		local stroke = Kit.stroke(
			button,
			Theme.darken(color, 0.45),
			1.5,
			0.2
		)

		local function paint()
			local enabled = values[key] == true

			label.Text = labelText .. (enabled and " ✅" or " ❌")
			button.BackgroundColor3 = enabled and color or Color.Red
			label.TextColor3 = UI.White
			stroke.Enabled = true
		end

		button.Activated:Connect(function()
			values[key] = not values[key]
			paint()
			changed()
		end)

		toggleButtons[key] = {
			paint = paint,
			button = button,
		}

		paint()
	end

	createToggle("shiny", "Shiny", Color.Pink)
	createToggle("perfect", "Perfekt", Color.Orange)
	createToggle("showEggAnimation", "Show Egg Animation", Color.Indigo)
	createToggle("mutationCutscene", "Mutation Cutscene", Color.Purple)

	-- -----------------------------------------------------
	-- Mutations Heading
	-- -----------------------------------------------------

	Kit.title({
		Text = "Mutations",
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 246),
		Size = UDim2.new(1, -20, 0, 24),
		ZIndex = 31,
		Parent = popup,
	})

	local mutationScroll = Kit.new("ScrollingFrame", {
		Name = "DuckMutationList",
		BackgroundColor3 = UI.Sunk,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 276),
		Size = UDim2.new(1, -24, 0, 140),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = UI.InkSoft,
		ZIndex = 31,
		Parent = popup,
	})

	Kit.corner(mutationScroll, 10)
	Kit.pad(mutationScroll, 6, 6, 6, 6)

	local mutationRow = Kit.frame({
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 40),
		ZIndex = 32,
		Parent = mutationScroll,
	})

	local mutationLayout = Instance.new("UIListLayout")
	mutationLayout.FillDirection = Enum.FillDirection.Horizontal
	mutationLayout.Wraps = true
	mutationLayout.Padding = UDim.new(0, 6)
	mutationLayout.SortOrder = Enum.SortOrder.LayoutOrder
	mutationLayout.Parent = mutationRow

	local function updateMutationCanvas()
		task.defer(function()
			mutationRow.Size = UDim2.new(
				1,
				0,
				0,
				mutationLayout.AbsoluteContentSize.Y
			)
		end)
	end

	mutationLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(
		updateMutationCanvas
	)

	for order, mutation in ipairs(MutationData.List) do
		local id = mutation.id

		local spec = EventChips.mutationSpec(id, nil)
		spec.name = "GiveMutation_" .. id
		spec.badge = false
		spec.size = 42
		spec.active = values.mutations[id] == true
		spec.noTooltip = true

		local tile

		spec.onClick = function()
			values.mutations[id] = not values.mutations[id]

			if tile then
				tile.setActive(values.mutations[id] == true)
			end

			changed()
		end

		tile = EventChips.makeTile(mutationRow, spec)
		mutationTiles[id] = tile
		tile.setActive(values.mutations[id] == true)

		if tile.button then
			tile.button.LayoutOrder = order
		end
	end

	updateMutationCanvas()

	-- -----------------------------------------------------
	-- Open / Close Animation
	-- -----------------------------------------------------

	local function openPopup()
		updatePopupPosition()

		popupOpen = true
		popup.Visible = true
		popup.Position = popupPosition + UDim2.fromOffset(-24, 0)
		popupScale.Scale = 0.96

		TweenService:Create(
			popup,
			TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{Position = popupPosition}
		):Play()

		TweenService:Create(
			popupScale,
			TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{Scale = 1}
		):Play()
	end

	local function closePopup()
		popupOpen = false

		local tween = TweenService:Create(
			popup,
			TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{Position = popupPosition + UDim2.fromOffset(-24, 0)}
		)

		tween.Completed:Once(function()
			if not popupOpen then
				popup.Visible = false
			end
		end)

		tween:Play()
	end

	settingsButton.Activated:Connect(function()
		if popupOpen then
			closePopup()
		else
			openPopup()
		end
	end)

	closeButton.Activated:Connect(closePopup)

	-- -----------------------------------------------------
	-- Reset auf konfigurierbare Defaults
	-- -----------------------------------------------------

	local function reset()
		values = copyDefaults()

		for key, api in pairs(toggleButtons) do
			api.paint()
		end

		for id, tile in pairs(mutationTiles) do
			tile.setActive(values.mutations[id] == true)
		end

		changed()
	end

	-- -----------------------------------------------------
	-- Public API
	-- -----------------------------------------------------

	local api = {}

	function api.get()
		return {
			shiny = values.shiny,
			perfect = values.perfect,
			show = values.showEggAnimation,
			cutscene = values.mutationCutscene,
			mutations = api.getMutations(),
		}
	end

	function api.getMutations()
		local selected = {}

		for id, enabled in pairs(values.mutations) do
			if enabled then
				table.insert(selected, id)
			end
		end

		return MutationData.normalize(selected)
	end

	function api.reset()
		reset()
	end

	function api.isOpen()
		return popupOpen
	end

	function api.open()
		openPopup()
	end

	function api.close()
		closePopup()
	end

	return api
end

return DuckSettingsPopup
