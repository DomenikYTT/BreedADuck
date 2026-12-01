-- BEREITS ÜBERSETZT

local AvatarPortrait = require(game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("AvatarPortrait"))
-- Titel-Menue (Fenster "Titles"): alle Titel als Karten, eigene Titel ausruesten, Vorschau von
-- Namensschild und Chat-Tag. Ob man einen Titel besitzt und traegt, entscheidet der Server (SetTitle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")


local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")

local Localization = require(Shared:WaitForChild("DisplayText"))

local TitleData = require(Root:WaitForChild("Shared"):WaitForChild("TitleData"))

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local TitlePanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local rgb = ShopKit.rgb
local LocalPlayer = Players.LocalPlayer
local PANEL_COLOR = rgb(255, 140, 40)
local GREY = rgb(176, 176, 190)

local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end




local function t(key: string, ...)
	return Localization.t(key, ...)
end

-- Übersetzt einen Titel-Eintrag anhand seiner ID.
-- Beispiel: titles.items.duck_master.name
local function titleText(def: any, field: string): string
	return t("titles.items." .. def.id .. "." .. field)
end




local function chipColors(def: any, locked: boolean?): ColorSequence
	local a = locked and def.color:Lerp(GREY, 0.7) or def.color
	local b = locked and def.color2:Lerp(GREY, 0.7) or def.color2
	return ColorSequence.new({ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(0.5, b), ColorSequenceKeypoint.new(1, a)})
end

-- Titel-Chip wie ueber dem Kopf (Verlauf, Emoji, Name). Rueckgabe: chip, Verlauf
function TitlePanel.chip(parent: Instance, def: any, props: any?): (Frame, UIGradient)
	local options = props or {}
	local height = options.Height or 30
	local chip = Kit.new("Frame", {
		Name = "TitleChip", BackgroundColor3 = UI.White, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, height),
		AnchorPoint = options.AnchorPoint or Vector2.zero, Position = options.Position or UDim2.new(), LayoutOrder = options.LayoutOrder or 0,
		ZIndex = options.ZIndex or 1, Parent = parent,
	})
	Kit.corner(chip, math.floor(height * 0.36))
	Kit.pad(chip, 0, math.floor(height * 0.42), 0, math.floor(height * 0.42))
	local gradient = Kit.new("UIGradient", {Color = chipColors(def, options.Locked), Parent = chip})
	Kit.new("UIStroke", {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = UI.White, Thickness = math.max(1.5, height / 14), Transparency = 0.05, Parent = chip})
	local label = Kit.new("TextLabel", {
		BackgroundTransparency = 1, 
		
		Text = def.emoji .. " " .. titleText(def, "name"), 
		
		FontFace = Theme.Font.Display,
		TextSize = options.TextSize or math.floor(height * 0.58),
		TextColor3 = UI.White, 
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1), 
		ZIndex = options.ZIndex or 1,
		Parent = chip,
	})
	Kit.stroke(label, options.Locked and rgb(90, 90, 104) or def.deep, math.max(1.5, height / 15), 0)
	
	return chip, gradient
end

function TitlePanel.chatTag(def: any?, vip: boolean): string
	if def then
		return "<font color='" .. hex(def.color) .. "'><b>[" .. def.emoji .. " " .. titleText(def, "name") .. "]</b></font> "
	elseif vip then
		return "<font color='#FFC430'><b>[💎 VIP]</b></font> "
	end
	return ""
end

function TitlePanel.init()
	local panel = Panels.create("Titles", "Titel", PANEL_COLOR)
	local content = panel.content
	local shimmers: {[UIGradient]: number} = {}
	
	
	local activeTab = "normal"

	local normalGrid: ScrollingFrame
	local rankGrid: ScrollingFrame

	local tabDefinitions = {
		{"normal", "panel.titles.nomal", 180},
		{"rank", "panel.titles.rank", 180},
	}

	local function getLocalizedTabs()
		return {
			{"normal", Localization.t("panel.titles.nomal"), 180},
			{"rank", Localization.t("panel.titles.rank"), 180},
		}
	end

	local selectTab, updateTabLabels = Panels.tabs(content, getLocalizedTabs(), PANEL_COLOR, function(id: string)
		activeTab = id

		if normalGrid then
			normalGrid.Visible = id == "normal"
		end

		if rankGrid then
			rankGrid.Visible = id == "rank"
		end
	end)

	-- Vorschau: Namensschild und Chat ---------------------------------------------------------
	local preview = Kit.card({
		Name = "Preview",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 132),
		ClipsDescendants = true,
		Parent = content,
	}, 18)
	ShopKit.gradient(preview, {rgb(255, 248, 232), UI.White}, 90)
	ShopKit.sparkles(preview, {rgb(255, 214, 90), rgb(255, 150, 190), rgb(140, 200, 255)}, 14)
	local ring = Kit.new("Frame", {BackgroundColor3 = UI.White, Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(100, 100), Parent = preview})
	Kit.round(ring)
	local ringGradient = Kit.new("UIGradient", {Rotation = 45, Parent = ring})
	local ringScale = Kit.new("UIScale", {Parent = ring})
	local avatar = Kit.new("ImageLabel", {
		BackgroundColor3 = UI.Sunk, Image = AvatarPortrait.image(LocalPlayer.UserId),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(88, 88), Parent = ring,
	})
	AvatarPortrait.style(avatar, 2)

	local tagArea = Kit.frame({Position = UDim2.fromOffset(134, 12), Size = UDim2.fromOffset(330, 110), Parent = preview})
	local descriptionLabel = Kit.text({
		Text = t("titles.preview.description"),
		TextSize = 13,
		TextColor3 = UI.InkSoft,
		Size = UDim2.new(1, 0, 0, 18),
		Parent = tagArea,
	})
	local chipSlot = Kit.frame({Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 36), Parent = tagArea})
	local chipScale: UIScale? = nil
	local nameLabel = Kit.outlined({
		Text = LocalPlayer.DisplayName, TextSize = 32, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 40),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = tagArea,
	}, 2.5)
	nameLabel.TextColor3 = UI.White
	local nameGradient = Kit.new("UIGradient", {Rotation = 90, Enabled = false, Parent = nameLabel})

	local chat = Kit.new("Frame", {BackgroundColor3 = rgb(28, 30, 44), BackgroundTransparency = 0.08, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(340, 58), Parent = preview})
	Kit.corner(chat, 12)
	local chatLabel = Kit.text({
		Text = t("titles.preview.chat"),
		TextSize = 12,
		TextColor3 = rgb(176, 182, 210),
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -24, 0, 16),
		Parent = chat,
	})
	local chatLine = Kit.text({
		Text = "", RichText = true, TextSize = 17, TextColor3 = UI.White, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(12, 22), Size = UDim2.new(1, -24, 0, 28), Parent = chat,
	})

	local refresh: (boolean?) -> ()
	local function equip(id: string)
		local response = Store.call("SetTitle", id)
		if not response or not response.ok then
			return
		end
		local def = TitleData.get(id)
		if def then
			Sfx.ui("claim")
			for n, note in ipairs({3, 5, 7, 8}) do
				task.delay((n - 1) * 0.07, Sfx.play, "ding", Sfx.note(note), 0.8)
			end
			ShopKit.confetti(content, {def.color, def.color2, UI.White}, 50)
		else
			Sfx.ui("toggle", false)
		end
		refresh(true)
	end

	local unequip = Kit.button({
		Name = "Unequip", Text = t("titles.unequip"), Color = rgb(150, 150, 168), TextSize = 16, Size = UDim2.fromOffset(160, 40),
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Parent = preview,
		OnClick = function()
			equip("")
		end,
	})

	-- Titel-Karten ----------------------------------------------------------------------------

	local function createGrid(name: string): ScrollingFrame
		local grid = Kit.new("ScrollingFrame", {
			Name = name,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 200),
			Size = UDim2.new(1, 0, 1, -200),
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollingEnabled = true,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = UI.InkSoft,
			ScrollBarImageTransparency = 0.2,
			ClipsDescendants = true,
			Parent = content,
		})

		Kit.grid(grid, Vector2.new(272, 164), 16)

		return grid
	end

	normalGrid = createGrid("NormalTitles")
	rankGrid = createGrid("RankTitles")

	normalGrid.Visible = activeTab == "normal"
	rankGrid.Visible = activeTab == "rank"

	local cards = {}

	local normalOrder = 0
	local rankOrder = 0

	for _, def in ipairs(TitleData.List) do
		local isRankTitle = def.staff == true
		local parentGrid = isRankTitle and rankGrid or normalGrid

		if isRankTitle then
			rankOrder += 1
		else
			normalOrder += 1
		end

		local order = isRankTitle and rankOrder or normalOrder

		local card = Kit.card({
			Name = "Title_" .. def.id,
			LayoutOrder = order,
			ClipsDescendants = true,
			Parent = parentGrid,
		}, 18)

		local scale = Kit.new("UIScale", {Parent = card})
		local stroke = Kit.stroke(card, UI.Line, 2)

		local band = Kit.new("Frame", {
			Name = "Band",
			BackgroundColor3 = UI.White,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 64),
			Parent = card,
		})

		local bandGradient = Kit.new("UIGradient", {Parent = band})

		local icon = Kit.icon(def.icon, {
			Size = UDim2.fromOffset(74, 74),
			Position = UDim2.fromOffset(2, -6),
			Parent = band,
		})

		local chipHolder = Kit.frame({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 80, 0.5, 0),
			Size = UDim2.fromOffset(180, 34),
			Parent = band,
		})

		if def.staff then
			local team = Kit.new("TextLabel", {
				BackgroundColor3 = rgb(30, 30, 44),
				Text = t("titles.team"),
				FontFace = Theme.Font.Display,
				TextSize = 11,
				TextColor3 = rgb(255, 220, 110),
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 6),
				Size = UDim2.fromOffset(44, 18),
				ZIndex = 3,
				Parent = band,
			})

			Kit.corner(team, 6)
		end

		local description = Kit.text({
			Text = titleText(def, "description"),
			TextSize = 14,
			TextColor3 = UI.Ink,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(12, 70),
			Size = UDim2.new(1, -24, 0, 20),
			Parent = card,
		})

		local how = Kit.text({
			Text = "",
			TextSize = 12,
			TextColor3 = UI.InkSoft,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(12, 90),
			Size = UDim2.new(1, -24, 0, 18),
			Parent = card,
		})

		local button = Kit.button({
			Name = "Equip_" .. def.id,
			Text = "",
			Color = def.color,
			TextSize = 17,
			Size = UDim2.new(1, -24, 0, 42),
			Position = UDim2.new(0, 12, 1, -50),
			Parent = card,

			OnClick = function()
				local data = Store.data

				if data.titles and data.titles[def.id] and data.title ~= def.id then
					equip(def.id)

					scale.Scale = 1.1

					TweenService:Create(
						scale,
						TweenInfo.new(0.55, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
						{Scale = 1}
					):Play()

				elseif not (data.titles and data.titles[def.id]) then
					Sfx.ui("error")

					local origin = card.Position

					task.spawn(function()
						for i = 1, 6 do
							card.Rotation = (i % 2 == 0 and 2 or -2) * (1 - i / 7)
							task.wait(0.03)
						end

						card.Rotation = 0
						card.Position = origin
					end)
				end
			end,
		})

		cards[def.id] = {
			def = def,
			card = card,
			scale = scale,
			stroke = stroke,
			bandGradient = bandGradient,
			icon = icon,
			chipHolder = chipHolder,
			description = description,
			how = how,
			button = button,
			chipGradient = nil :: UIGradient?,
			state = "",
		}
	end

	local function setChip(entry: any, locked: boolean)
		if entry.chipGradient then
			shimmers[entry.chipGradient] = nil
		end
		entry.chipHolder:ClearAllChildren()
		local _, gradient = TitlePanel.chip(entry.chipHolder, entry.def, {Height = 34, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Locked = locked})
		entry.chipGradient = gradient
		if not locked then
			shimmers[gradient] = entry.def.order * 0.37
		end
	end

	refresh = function(pop: boolean?)
		local data = Store.data
		local owned = data.titles or {}
		local current = TitleData.get(data.title)
		if current and not owned[current.id] then
			current = nil
		end
		-- Karten
		for id, entry in pairs(cards) do
			local def = entry.def
			local has = owned[id] == true
			local wearing = current ~= nil and current.id == id
			local stateKey = has and (wearing and "wearing" or "owned") or "locked"
			if entry.state ~= stateKey then
				entry.state = stateKey
				setChip(entry, not has)
				entry.bandGradient.Color = has and ColorSequence.new(def.color, def.color2)
					or ColorSequence.new(def.color:Lerp(GREY, 0.75), def.color2:Lerp(GREY, 0.75))
			end
			entry.description.Text = titleText(def, "description")

			entry.how.Text = has
				and (wearing and t("titles.status.equipped") or t("titles.status.unlocked"))
				or ("🔒 " .. titleText(def, "how"))
			entry.stroke.Color = wearing and def.color or UI.Line
			entry.stroke.Thickness = wearing and 4 or 2
			if wearing then
				entry.button.setText(t("titles.buttons.equipped"))
				entry.button.setColor(UI.Success)
			elseif has then
				entry.button.setText(t("titles.buttons.equip"))
				entry.button.setColor(def.color)
			else
				entry.button.setText(t(def.staff and "titles.buttons.rank_locked" or "titles.buttons.locked"))
				entry.button.setColor(GREY)
			end
		end
		-- Vorschau-Chip
		for gradient in pairs(shimmers) do
			if gradient.Parent and gradient.Parent.Parent == chipSlot then
				shimmers[gradient] = nil
			end
		end
		chipSlot:ClearAllChildren()
		chipScale = nil
		if current then
			local chipFrame, gradient = TitlePanel.chip(chipSlot, current, {Height = 36})
			shimmers[gradient] = 0
			local s = Kit.new("UIScale", {Parent = chipFrame})
			chipScale = s
			if pop then
				s.Scale = 1.6
				TweenService:Create(s, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
				ringScale.Scale = 1.15
				TweenService:Create(ringScale, TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
			end
		else
			Kit.text({
				Text = t("titles.none"),
				TextSize = 16,
				TextColor3 = UI.InkSoft,
				Size = UDim2.fromScale(1, 1),
				Parent = chipSlot,
			})
		end
		local vip = LocalPlayer:GetAttribute("VIP") == true
		if current and current.staff then
			nameGradient.Color = TitleData.gradient(current)
			nameGradient.Enabled = true
		elseif vip then
			nameGradient.Color = ColorSequence.new(rgb(255, 246, 170), rgb(255, 186, 40))
			nameGradient.Enabled = true
		else
			nameGradient.Enabled = false
		end
		ringGradient.Color = current and ColorSequence.new(current.color, current.color2) or ColorSequence.new(rgb(230, 230, 236), rgb(200, 200, 214))
		chatLine.Text = TitlePanel.chatTag(current, vip)
			.. "<b>" .. LocalPlayer.DisplayName .. "</b>: "
			.. t("titles.preview.message")
		unequip.Instance.Visible = current ~= nil
	end
	
	local function refreshLanguage()
		-- Vorschau
		descriptionLabel.Text = t("titles.preview.description")
		chatLabel.Text = t("titles.preview.chat")

		-- Ablegen-Button
		unequip.setText(t("titles.unequip"))

		-- Titelkarten und ihre Chips aktualisieren
		for _, entry in pairs(cards) do
			entry.description.Text = titleText(entry.def, "description")

			-- Chips neu erstellen, damit auch die Namen aktualisiert werden.
			setChip(entry, entry.state == "locked")
		end

		-- Vorschau, Status, Buttons und Chat aktualisieren
		refresh(false)

		-- Tab-Namen aktualisieren
		updateTabLabels(getLocalizedTabs())
	end



	-- Schimmern der Chips (nur solange das Fenster offen ist)
	RunService.RenderStepped:Connect(function()
		if not panel.root.Visible then
			return
		end
		local t = os.clock()
		for gradient, phase in pairs(shimmers) do
			if gradient.Parent then
				gradient.Offset = Vector2.new(((t * 0.5 + phase) % 2) - 1, 0)
			else
				shimmers[gradient] = nil
			end
		end
		if chipScale and chipScale.Parent then
			local wave = 1 + math.sin(t * 3) * 0.025
			if math.abs(chipScale.Scale - 1) < 0.05 then
				chipScale.Scale = wave
			end
		end
	end)

	panel.onOpen = function(tab: string?)
		selectTab(tab or activeTab)
		refresh(true)

		-- Karten des aktiven Tabs nacheinander hereinploppen lassen
		for _, def in ipairs(TitleData.List) do
			local isRankTitle = def.staff == true

			if (activeTab == "rank") == isRankTitle then
				local entry = cards[def.id]

				if entry then
					entry.scale.Scale = 0.55

					task.delay(def.order * 0.05, function()
						if entry.scale.Parent and panel.root.Visible then
							TweenService:Create(
								entry.scale,
								TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
								{Scale = 1}
							):Play()
						end
					end)
				end
			end
		end
	end
	for _, key in ipairs({"title", "titles"}) do
		Store.on(key, function()
			if Panels.isOpen("Titles") then
				refresh(false)
			end
		end)
	end
	LocalPlayer:GetAttributeChangedSignal("VIP"):Connect(function()
		if Panels.isOpen("Titles") then
			refresh(false)
		end
	end)
	
	
	Panels.registerLanguageRefresh("TitlePanel", refreshLanguage)
end

return TitlePanel
