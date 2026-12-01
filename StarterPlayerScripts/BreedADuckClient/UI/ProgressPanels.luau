
-- ProgressPanels.lua


-- Erfolge, Tagesbonus und Einstellungen.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local ProgressData = require(Root.Shared.ProgressData)
local EggData = require(Root.Shared.EggData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)
local Localization = require(Root.Shared.DisplayText)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Fx = require(Systems.Fx)
local PlotView = require(Systems.PlotView)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local ProgressPanels = {}

local Color = Kit.Color




-- Grafik stufen (Niedirg: Ohne Patikel/Schatten, Mittel: Normal, Hoch, alles + Ultra)

local QUALITY = {
	{id = "low",  particles = false, shadows = false, outlines = false, ultra = false},
	{id = "mid",  particles = true,  shadows = true,  outlines = true,  ultra = false},
	{id = "high", particles = true,  shadows = true,  outlines = true,  ultra = true},
}


local function currentQuality(): string
	local s = Store.data.settings
	if s.particles == false then
		return "low"
	elseif s.ultra == true then
		return "high"
	end
	return "mid"
end

-- Settings-Oberflächen (Spiel-Panel und Titelbild) melden sich hier an, um bei Änderungen zu aktualisieren
local settingsListeners: {any} = {}
local settingChangedHandler: ((string, any) -> ())? = nil

local function notifySettingsChanged(key: string, value: any)
	for index = #settingsListeners, 1, -1 do
		local entry = settingsListeners[index]
		if entry.frame.Parent then
			entry.fn()
		else
			table.remove(settingsListeners, index)
		end
	end
	if settingChangedHandler then
		pcall(settingChangedHandler, key, value)
	end
end




-- Beschriftungen, die bei einem Sprachwechsel sofort neu gesetzt werden.
local localizedLabels: {any} = {}

local function registerLocalizedLabel(label: TextLabel, key: string): TextLabel
	table.insert(localizedLabels, {
		label = label,
		key = key,
	})

	return label
end

local function localizedTitle(parent: Instance, key: string, props: any): TextLabel
	local merged: any = {}

	for name, value in pairs(props or {}) do
		merged[name] = value
	end

	merged.Text = Localization.t(key)

	return registerLocalizedLabel(Kit.title(merged), key)
end

local function refreshLocalizedLabels()
	for index = #localizedLabels, 1, -1 do
		local entry = localizedLabels[index]

		if entry.label.Parent then
			entry.label.Text = Localization.t(entry.key)
		else
			table.remove(localizedLabels, index)
		end
	end
end

-- Erfolge -------------------------------------------------------------------------------
local function initAchievements()
	local panel = Panels.create("Achievements", Localization.t("achievements.title"), Color.Red)
	local summary = Kit.title({
		Text = "",
		TextSize = 21,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = panel.content,
	})

	local list = Kit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 1, -36),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 7,
		ScrollBarImageColor3 = Color.Muted,
		Parent = panel.content,
	})

	Kit.pad(list, 3)
	Kit.grid(list, Vector2.new(408, 92), 10)

	local rows = {}

	for order, achievement in ipairs(ProgressData.Achievements) do
		local row = Kit.card({
			Name = achievement.id,
			LayoutOrder = order,
			Parent = list,
		})

		local medal = Kit.new("Frame", {
			BackgroundColor3 = Color.CardAlt,
			Position = UDim2.fromOffset(10, 14),
			Size = UDim2.fromOffset(62, 62),
			Parent = row,
		})

		Kit.corner(medal, 14)

		Kit.icon("trophy", {
			Size = UDim2.new(1, 6, 1, 6),
			Position = UDim2.fromOffset(-3, -4),
			Parent = medal,
		}).Name = "Icon"

		local nameLabel = Kit.title({
			Text = Localization.t(achievement.nameKey),
			TextSize = 19,
			Position = UDim2.fromOffset(82, 6),
			Size = UDim2.new(1, -92, 0, 24),
			Parent = row,
		})

		local descLabel = Kit.text({
			Text = Localization.t(achievement.descKey),
			TextSize = 13,
			TextColor3 = Color.Muted,
			Position = UDim2.fromOffset(82, 29),
			Size = UDim2.new(1, -92, 0, 18),
			Parent = row,
		})

		local bar = Kit.bar({
			Size = UDim2.new(1, -196, 0, 10),
			Position = UDim2.fromOffset(82, 57),
			Color = Color.Yellow,
			Parent = row,
		})

		local state = Kit.title({
			Text = "",
			TextSize = 15,
			TextColor3 = Color.Orange,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 50),
			Size = UDim2.fromOffset(100, 24),
			Parent = row,
		})

		rows[achievement.id] = {
			medal = medal,
			bar = bar,
			state = state,
			card = row,
			nameLabel = nameLabel,
			descLabel = descLabel,
		}
	end

	local function refresh()
		local data = Store.data
		local done = 0

		for _, achievement in ipairs(ProgressData.Achievements) do
			local row = rows[achievement.id]
			
			row.nameLabel.Text = Localization.t(achievement.nameKey)
			row.descLabel.Text = Localization.t(achievement.descKey)
			
			
			local finished = data.achievements[achievement.id] == true
			local value = data.stats[achievement.stat] or 0

			row.bar.set(finished and 1 or value / achievement.goal)
			row.medal.Icon.ImageTransparency = finished and 0 or 0.65
			row.card.BackgroundColor3 = finished
				and Color3.fromRGB(255, 246, 214)
				or Color.Card

			row.state.Text = finished
				and Localization.t("achievements.done")
				or ("+" .. Format.short(achievement.reward))

			if finished then
				done += 1
			end
		end

		summary.Text = Localization.t(
			"achievements.summary",
			done,
			#ProgressData.Achievements
		)
	end

	panel.onOpen = refresh

	Localization.onChanged(function()
		if Panels.isOpen("Achievements") then
			refresh()
		end
	end)

	Store.on("achievements", function()
		if Panels.isOpen("Achievements") then
			refresh()
		end
	end)
end








-- Tagesbonus ------------------------------------------------------------------------------
local function eggName(id: string): string
	local egg: any = EggData.hatch(id)

	if egg and egg.nameKey then
		local translated = Localization.t(egg.nameKey)

		if translated ~= "" and translated ~= egg.nameKey then
			return translated
		end
	end

	return EggData.fallbackName(id)
end

local function rewardText(reward: any): string
	local text = Format.short(reward.coins or 0) .. " " .. Localization.t("daily.reward.coins")

	if reward.egg then
		text ..= " + " .. eggName(reward.egg)
	end

	return text
end

local function initDaily()
	local panel = Panels.create("Daily", Localization.t("daily.title"), Color.Pink)
	local content = panel.content

	local description = Kit.text({
		Text = Localization.t("daily.desc"),
		TextSize = 17,
		TextColor3 = Color.Muted,
		Size = UDim2.new(1, 0, 0, 50),
		Parent = content,
	})

	registerLocalizedLabel(description, "daily.desc")

	local grid = Kit.frame({
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.new(1, 0, 0, 300),
		Parent = content,
	})

	Kit.grid(grid, Vector2.new(112, 290), 9)

	local tiles = {}

	for day = 1, #ProgressData.Daily do
		local tile = Kit.card({
			Name = "Day" .. day,
			LayoutOrder = day,
			Parent = grid,
		})

		local dayLabel = Kit.title({
			Text = Localization.t("daily.day", day),
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 12),
			Size = UDim2.new(1, 0, 0, 26),
			Parent = tile,
		})

		local chest = Kit.icon("gift", {
			Position = UDim2.new(0.5, -40, 0, 46),
			Size = UDim2.fromOffset(80, 80),
			Parent = tile,
		})

		local reward = Kit.title({
			Text = "",
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = true,
			Position = UDim2.fromOffset(6, 136),
			Size = UDim2.new(1, -12, 0, 90),
			Parent = tile,
		})

		local state = Kit.title({
			Text = "",
			TextSize = 15,
			TextColor3 = Color.Green,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 4, 1, -38),
			Size = UDim2.new(1, -8, 0, 30),
			Parent = tile,
		})

		tiles[day] = {
			tile = tile,
			dayLabel = dayLabel,
			chest = chest,
			reward = reward,
			state = state,
			stroke = tile:FindFirstChildOfClass("UIStroke"),
		}
	end

	local claim = Kit.button({
		Name = "Claim",
		Text = Localization.t("daily.claim"),
		Color = Color.Yellow,
		TextSize = 22,
		Size = UDim2.fromOffset(360, 58),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Parent = content,

		OnClick = function()
			Store.call("ClaimDaily")
		end,
	})

	local function refresh()
		local data = Store.data
		local now = os.time()
		local available = Formulas.dailyAvailable(data, now)
		local current = Formulas.nextDailyIndex(data, now)

		for day, tile in ipairs(tiles) do
			tile.dayLabel.Text = Localization.t("daily.day", day)
			tile.reward.Text = rewardText(Formulas.dailyReward(day, data.plotLevel))

			local claimed = day < current or (day == current and not available)

			tile.state.Text = claimed
				and Localization.t("daily.claimed")
				or (day == current and Localization.t("daily.today") or "")

			tile.chest.ImageTransparency = claimed and 0.65 or 0
			tile.stroke.Color = day == current and available and Color.Pink or Color.Line
			tile.stroke.Thickness = day == current and available and 4 or 2
		end

		claim.setEnabled(available)

		if available then
			claim.setText(Localization.t("daily.claim"))
		else
			local nextDay = (Formulas.dailyDay(now) + 1) * 86400
			claim.setText(Localization.t("daily.returnIn", Format.time(nextDay - now)))
		end
	end

	panel.onOpen = refresh

	Localization.onChanged(function()
		if Panels.isOpen("Daily") then
			refresh()
		end
	end)

	Store.on("daily", function()
		if Panels.isOpen("Daily") then
			refresh()
		end
	end)

	local elapsed = 0

	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime

		if elapsed >= 1 then
			elapsed = 0

			if Panels.isOpen("Daily") then
				refresh()
			end
		end
	end)
end

-- Einstellungen -----------------------------------------------------------------------------
local function applySettings()
	local settings = Store.data.settings

	Localization.setLanguage(settings.language)

	Sfx.setVolumes(settings.music, settings.sfx, settings.event_music)
	Fx.particles = settings.particles
	PlotView.setLabels(settings.duckLabels)
	PlotView.setOutlines(settings.outlines ~= false)

	Lighting.GlobalShadows = settings.shadows
	Kit.userScale = settings.uiScale
	Kit.updateScale()

	for _, descendant in ipairs(workspace:WaitForChild("Plots"):GetDescendants()) do
		if descendant:IsA("ParticleEmitter") and descendant.Name == "Ambient" then
			descendant.Enabled = settings.particles
		end
	end

	local ok, GraphicsQuality = pcall(require, Systems:FindFirstChild("GraphicsQuality"))
	if ok and GraphicsQuality and GraphicsQuality.apply then
		pcall(GraphicsQuality.apply)
	end
end

local function saveSetting(key: string, value: any)
	Store.data.settings[key] = value

	applySettings()

	local response = Store.call("SetSetting", key, value)

	print("[Settings]", key, value, response and response.ok)

	notifySettingsChanged(key, value)
end

-- Schrift passt sich der Box an: mehrzeilig, aber nie groesser als maxSize und nie kleiner als minSize
local function fitText(label: TextLabel, maxSize: number, minSize: number?)
	label.TextScaled = true
	label.TextWrapped = true

	local constraint = label:FindFirstChildOfClass("UITextSizeConstraint")
		or Instance.new("UITextSizeConstraint")

	constraint.MaxTextSize = maxSize
	constraint.MinTextSize = minSize or 10
	constraint.Parent = label
end

local function slider(
	parent: Instance,
	order: number,
	labelKey: string,
	key: string,
	minimum: number,
	maximum: number
)
	local row = Kit.card({
		Name = "Slider_" .. key,
		Size = UDim2.new(1, 0, 0, 74),
		LayoutOrder = order,
		Parent = parent,
	})

	localizedTitle(row, labelKey, {
		TextSize = 20,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.fromOffset(190, 74),
		Parent = row,
	})

	local track = Kit.new("TextButton", {
		Name = "Track",
		AutoButtonColor = false,
		BackgroundColor3 = Color.Line,
		Text = "",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 210, 0.5, 0),
		Size = UDim2.new(1, -310, 0, 18),
		Parent = row,
	})

	Kit.round(track)

	local fill = Kit.new("Frame", {
		BackgroundColor3 = Color.Indigo,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	})

	Kit.round(fill)

	local knob = Kit.new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 2,
		Parent = track,
	})

	Kit.round(knob)
	Kit.stroke(knob, Color.Line, 2)

	local valueLabel = Kit.title({
		Text = "",
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(74, 30),
		Parent = row,
	})

	local function show(value: number)
		local t = (value - minimum) / (maximum - minimum)

		fill.Size = UDim2.fromScale(t, 1)
		knob.Position = UDim2.fromScale(t, 0.5)
		valueLabel.Text = math.floor(value * 100 + 0.5) .. " %"
	end

	local dragging = false
	local lastValue: number? = nil

	local function update(x: number)
		local t = math.clamp(
			(x - track.AbsolutePosition.X) / track.AbsoluteSize.X,
			0,
			1
		)

		local value = math.floor(
			(minimum + (maximum - minimum) * t) * 20 + 0.5
		) / 20

		if value ~= lastValue then
			lastValue = value
			Sfx.ui("tick", (value - minimum) / (maximum - minimum))
		end

		show(value)

		return value
	end

	track.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then

			dragging = true
			update(input.Position.X)
		end
	end)

	local moved = UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
			) then

			update(input.Position.X)
		end
	end)

	local ended = UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
			) then

			dragging = false
			saveSetting(key, update(input.Position.X))
		end
	end)
	
	
	row.Destroying:Connect(function()
		moved:Disconnect()
		ended:Disconnect()
	end)

	
	return function()
		show(Store.data.settings[key])
	end
end

local function toggle(parent: Instance, order: number, labelKey: string, key: string)
	local row = Kit.card({
		Name = "Toggle_" .. key,
		Size = UDim2.new(1, 0, 0, 64),
		LayoutOrder = order,
		Parent = parent,
	})

	local title = localizedTitle(row, labelKey, {
		TextSize = 19,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -130, 1, 0),
		Parent = row,
	})

	fitText(title, 19, 11)

	local switch = Kit.new("TextButton", {
		Name = "Switch",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = Color.Gray,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.fromOffset(58, 32),
		Parent = row,
	})

	Kit.round(switch)

	local knob = Kit.new("Frame", {
		BackgroundColor3 = Color.White,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		Parent = switch,
	})

	Kit.round(knob)

	local function refresh()
		local enabled = Store.data.settings[key] ~= false
		local info = Kit.Theme.Motion.Hover

		game:GetService("TweenService"):Create(
			switch,
			info,
			{BackgroundColor3 = enabled and Color.Green or Color.Gray}
		):Play()

		game:GetService("TweenService"):Create(
			knob,
			info,
			{
				Position = enabled
					and UDim2.new(1, -29, 0.5, 0)
					or UDim2.new(0, 3, 0.5, 0),
			}
		):Play()
	end

	switch.Activated:Connect(function()
		local value = not (Store.data.settings[key] ~= false)

		Sfx.ui("toggle", value)
		saveSetting(key, value)
		refresh()
	end)

	return refresh
end

local function buildSettings(content: Instance, opts: any?)
	local options = opts or {}
	local watchButton -- vor dem if, damit refreshWatch ihn kennt

	local scroll = Kit.new("ScrollingFrame", {
		Name = "SettingsScroll",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -42),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color.Muted,
		ScrollBarImageTransparency = 0.25,
		Parent = content,
	})

	Kit.pad(scroll, 0, 10, 0, 0)
	Kit.list(scroll, false, 8)

	-- Sprache
	local languageCard = Kit.card({
		Name = "Language",
		Size = UDim2.new(1, 0, 0, 74),
		LayoutOrder = 1,
		Parent = scroll,
	})

	localizedTitle(languageCard, "settings.language", {
		TextSize = 20,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.fromOffset(132, 74),
		Parent = languageCard,
	})

	local languageRow = Kit.frame({
		Name = "Languages",
		Position = UDim2.fromOffset(148, 0),
		Size = UDim2.new(1, -164, 1, 0),
		Parent = languageCard,
	})

	Kit.list(languageRow, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local function flag(parent: Instance, code: string)
		local holder = Kit.new("Frame", {
			Name = "Flag_" .. code,
			BackgroundColor3 = Color3.fromRGB(238, 238, 238),
			Position = UDim2.fromOffset(8, 15),
			Size = UDim2.fromOffset(24, 16),
			ClipsDescendants = true,
			Parent = parent,
		})

		Kit.corner(holder, 3)

		local function bar(color: Color3, position: UDim2, size: UDim2, rotation: number?, anchor: Vector2?)
			Kit.new("Frame", {
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				Position = position,
				Size = size,
				Rotation = rotation or 0,
				AnchorPoint = anchor or Vector2.new(0, 0),
				Parent = holder,
			})
		end

		if code == "de" then
			bar(Color3.fromRGB(24, 24, 24), UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1 / 3, 0))
			bar(Color3.fromRGB(221, 0, 0), UDim2.new(0, 0, 1 / 3, 0), UDim2.new(1, 0, 1 / 3, 0))
			bar(Color3.fromRGB(255, 206, 0), UDim2.new(0, 0, 2 / 3, 0), UDim2.new(1, 0, 1 / 3, 0))
		elseif code == "es" then
			bar(Color3.fromRGB(198, 11, 30), UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0.25, 0))
			bar(Color3.fromRGB(255, 196, 0), UDim2.new(0, 0, 0.25, 0), UDim2.new(1, 0, 0.5, 0))
			bar(Color3.fromRGB(198, 11, 30), UDim2.new(0, 0, 0.75, 0), UDim2.new(1, 0, 0.25, 0))
		elseif code == "it" then
			bar(Color3.fromRGB(0, 146, 70), UDim2.fromOffset(0, 0), UDim2.new(1 / 3, 0, 1, 0))
			bar(Color3.new(1, 1, 1), UDim2.new(1 / 3, 0, 0, 0), UDim2.new(1 / 3, 0, 1, 0))
			bar(Color3.fromRGB(206, 43, 55), UDim2.new(2 / 3, 0, 0, 0), UDim2.new(1 / 3, 0, 1, 0))
		elseif code == "fr" then
			bar(Color3.fromRGB(0, 35, 149), UDim2.fromOffset(0, 0), UDim2.new(1 / 3, 0, 1, 0))
			bar(Color3.new(1, 1, 1), UDim2.new(1 / 3, 0, 0, 0), UDim2.new(1 / 3, 0, 1, 0))
			bar(Color3.fromRGB(237, 41, 57), UDim2.new(2 / 3, 0, 0, 0), UDim2.new(1 / 3, 0, 1, 0))
		else
			-- English: vereinfachter Union Jack
			bar(Color3.fromRGB(1, 33, 105), UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))

			local center = Vector2.new(0.5, 0.5)

			bar(Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.5), UDim2.new(1.6, 0, 0.34, 0), 45, center)
			bar(Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.5), UDim2.new(1.6, 0, 0.34, 0), -45, center)
			bar(Color3.fromRGB(200, 16, 46), UDim2.fromScale(0.5, 0.5), UDim2.new(1.6, 0, 0.16, 0), 45, center)
			bar(Color3.fromRGB(200, 16, 46), UDim2.fromScale(0.5, 0.5), UDim2.new(1.6, 0, 0.16, 0), -45, center)
			bar(Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.5), UDim2.new(0.42, 0, 1, 0), 0, center)
			bar(Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.5), UDim2.new(1, 0, 0.42, 0), 0, center)
			bar(Color3.fromRGB(200, 16, 46), UDim2.fromScale(0.5, 0.5), UDim2.new(0.24, 0, 1, 0), 0, center)
			bar(Color3.fromRGB(200, 16, 46), UDim2.fromScale(0.5, 0.5), UDim2.new(1, 0, 0.24, 0), 0, center)
		end
	end

	-- Sprachcodes und Anzeigenamen direkt aus den Sprachmodulen laden.
	local languageButtons = {}

	local function getLanguageInfo(languageCode: string)
		local languageData = Localization.getLanguageData
			and Localization.getLanguageData(languageCode)

		local languageName = languageData and languageData.name

		if type(languageName) ~= "string" or languageName == "" then
			languageName = languageCode
		end

		return languageName
	end

	local function getFlagCode(languageCode: string): string
		return string.sub(languageCode, 1, 2)
	end

	local function refreshLanguage()
		local current = Localization.getLanguage()

		for code, entry in pairs(languageButtons) do
			local active = code == current

			entry.button.BackgroundColor3 = active and Color.Indigo or Color.CardAlt
			entry.stroke.Color = active and Kit.Theme.darken(Color.Indigo, 0.35) or Color.Line
			entry.stroke.Thickness = active and 2.5 or 1.6
			entry.label.TextColor3 = active and Color.White or Color.Ink
		end
	end

	for order, languageCode in ipairs(Localization.getLanguages()) do
		local languageName = getLanguageInfo(languageCode)

		local button = Kit.new("TextButton", {
			Name = "Language_" .. languageCode,
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = Color.CardAlt,
			Size = UDim2.fromOffset(128, 46),
			LayoutOrder = order,
			Parent = languageRow,
		})

		Kit.corner(button, 12)

		local stroke = Kit.stroke(button, Color.Line, 1.6)

		flag(button, getFlagCode(languageCode))

		local label = Kit.title({
			Text = languageName,
			TextSize = 14,
			FontFace = Kit.Theme.Font.Bold,
			TextColor3 = Color.Ink,
			Position = UDim2.fromOffset(34, 0),
			Size = UDim2.new(1, -38, 1, 0),
			Parent = button,
		})

		Kit.interactive(button, 1.05, {click = false})


		button.Activated:Connect(function()

			if Localization.getLanguage() == languageCode then
				return
			end

			Sfx.ui("toggle", true)

			saveSetting("language", languageCode)

			refreshLanguage()

			if Store.notify then
				Store.notify(
					Localization.t("settings.languageChanged", languageName),
					"success"
				)
			end
		end)


		languageButtons[languageCode] = {
			button = button,
			stroke = stroke,
			label = label,
		}
	end

	--[[
	
	SLIDERS
	
	]]

	local sliders = Kit.frame({
		Name = "Sliders",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = scroll,
	})

	Kit.list(sliders, false, 8)

	local refreshers = {
		slider(sliders, 1, "settings.music", "music", 0, 1),
		slider(sliders, 2, "settings.event-music", "event_music", 0, 1),
		slider(sliders, 3, "settings.sfx", "sfx", 0, 1),
		slider(sliders, 4, "settings.uiScale", "uiScale", 0.8, 1.2),
	}
	
	
	--[[		Grafike Slider		]]--
	
	local qualityCard = Kit.card({
		Name = "Quality",
		Size = UDim2.new(1, 0, 0, 176),
		LayoutOrder = 3,
		Parent = scroll,
	})
	
	localizedTitle(qualityCard, "title.settings.graphics", {
		TextSize = 20,
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -32, 0, 28),
		Parent = qualityCard,
	})
	
	local qualityRow = Kit.frame({
		Position = UDim2.fromOffset(16, 44),
		Size = UDim2.new(1, -32, 0, 54),
		Parent = qualityCard
	})
	
	Kit.list(qualityRow, true, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	
	local qualityNote = Kit.text({
		Text = "",
		TextSize = 15,
		TextWrapped = true,
		TextColor3 = Color.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(16, 104),
		Size = UDim2.new(1, -32, 0, 64),
		Parent = qualityCard
	})
	
	
	local qualityButtons = {}
	
	local function refreshQuality()
		local active = currentQuality()
		
		for _, entry in ipairs(QUALITY) do
			local button = qualityButtons[entry.id]
			
			button.setText(Localization.t("title.settings.quality." .. entry.id))
			button.setColor(
				entry.id == active and (entry.id == "high" and Color.Orange or Color.Indigo) or Color.CardAlt
			)
			
			if entry.id == active then
				qualityNote.Text = Localization.t("title.settings.quality." .. entry.id .. ".description")
				qualityNote.TextColor3 = entry.id == "high" and Color3.fromRGB(214, 98, 20) or Color.Muted
			end
		end
	end
	
	local function setQuality(id: string)
		for _, q in ipairs(QUALITY) do
			if q.id == id then
				local s = Store.data.settings
				s.particles, s.shadows, s.outlines, s.ultra, s.quality = q.particles, q.shadows, q.outlines, q.ultra, q.id
				
				applySettings()
				
				task.spawn(function()
					for key, value in pairs({
						particles = q.particles, shadows = q.shadows, outlines = q.outlines, ultra = q.ultra, quality = q.id
						}) do
						pcall(Store.call, "SetSetting", key, value)
					end
				end)
				break
			end
		end
		
		for _, refresh in ipairs(refreshers) do
			refresh()
		end
	end
	
	
	for order, q in ipairs(QUALITY) do
		qualityButtons[q.id] = Kit.button({
			Text = Localization.t("title.settings.quality." .. q.id),
			Color = Color.CardAlt,
			TextSize = 20,
			Size = UDim2.new(1 / 3, -6, 0, 50),
			LayoutOrder = order,
			Parent = qualityRow,
			OnClick = function()
				setQuality(q.id)
			end,
		})
	end
	
	table.insert(refreshers, refreshQuality)
	table.insert(settingsListeners, {frame = qualityCard, fn = refreshQuality})
	
	
	
	

	--[[
	
	TOGGLES
	
	]]

	local toggles = Kit.frame({
		Name = "Toggles",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = scroll,
	})

	local toggleGrid = Instance.new("UIGridLayout")
	toggleGrid.CellSize = UDim2.new(0.5, -4, 0, 64)
	toggleGrid.CellPadding = UDim2.fromOffset(8, 8)
	toggleGrid.SortOrder = Enum.SortOrder.LayoutOrder
	toggleGrid.Parent = toggles

	for order, entry in ipairs({
		{"settings.hatchCam", "hatchCam"},
		{"settings.particles", "particles"},
		{"settings.shadows", "shadows"},
		{"settings.duckLabels", "duckLabels"},
		{"settings.outlines", "outlines"},
		}) do
		table.insert(refreshers, toggle(toggles, order, entry[1], entry[2]))
	end

	-- Das Intro "The Fall of the Ducks" noch einmal ansehen.
	if not options.hideIntro then
		local introCard = Kit.card({
			Name = "IntroReplay",
			Size = UDim2.new(1, 0, 0, 64),
			LayoutOrder = 10,
			Parent = toggles,
		})

		local introTitle = localizedTitle(introCard, "settings.intro", {
			TextSize = 19,
			Position = UDim2.fromOffset(16, 0),
			Size = UDim2.new(1, -150, 1, 0),
			Parent = introCard,
		})

		fitText(introTitle, 19, 11)

		watchButton = Kit.button({
			Name = "IntroReplayButton",
			Text = Localization.t("settings.watch"),
			Color = Color.Indigo,
			TextSize = 19,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(124, 44),
			Parent = introCard,

			OnClick = function()
				Panels.close()

				local remote = Root:WaitForChild("Remotes"):FindFirstChild("Intro")

				if remote then
					remote:FireServer("replay")
				end
			end,
		})

		local watchText = introCard:FindFirstChild("IntroReplayButton")

		if watchText then
			local textObject = watchText:IsA("TextButton") and watchText
				or watchText:FindFirstChildWhichIsA("TextLabel", true)
				or watchText:FindFirstChildWhichIsA("TextButton", true)

			if textObject then
				fitText(textObject, 19, 10)
			end
		end
	end
	
	

	--[[
		CODE EINLÖSEN
	]]

	local codeCard = Kit.card({
		Name = "RedeemCode",
		Size = UDim2.new(1, 0, 0, 112),
		LayoutOrder = 4,
		Parent = scroll,
	})

	local codeTitle = localizedTitle(codeCard, "codes.title", {
		TextSize = 20,
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.new(1, -32, 0, 28),
		Parent = codeCard,
	})

	local codeInput = Kit.new("TextBox", {
		Name = "CodeInput",
		BackgroundColor3 = Color.CardAlt,
		TextColor3 = Color.Ink,
		PlaceholderColor3 = Color.Muted,
		PlaceholderText = Localization.t("codes.placeholder"),
		Text = "",
		TextSize = 18,
		FontFace = Kit.Theme.Font.Bold,
		ClearTextOnFocus = false,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.new(1, -164, 0, 48),
		Parent = codeCard,
	})

	Kit.corner(codeInput, 12)
	Kit.stroke(codeInput, Color.Line, 1.5)

	local redeeming = false
	local redeemButton: any = nil

	redeemButton = Kit.button({
		Name = "RedeemButton",
		Text = Localization.t("codes.redeem"),
		Color = Color.Green,
		TextSize = 17,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 46),
		Size = UDim2.fromOffset(132, 48),
		Parent = codeCard,

		OnClick = function()
			if redeeming then
				return
			end

			local code = string.upper(
				string.gsub(codeInput.Text, "^%s*(.-)%s*$", "%1")
			)

			if code == "" then
				return
			end

			redeeming = true
			redeemButton.setEnabled(false)

			local success, response = pcall(
				Store.call,
				"RedeemCode",
				code
			)

			redeemButton.setEnabled(true)
			redeeming = false

			if not success then
				Store.notify(
					Localization.t("codes.failed"),
					"error"
				)
				warn("[CODES] Fehler beim Einlösen:", response)
				return
			end

			if response and response.ok then
				codeInput.Text = ""

				Store.notify(
					response.message or Localization.t("codes.success"),
					"success"
				)
			else
				Store.notify(
					response and response.message
						or Localization.t("codes.failed"),
					"error"
				)
			end
		end,
	})

	local function refreshCodes()
		codeTitle.Text = Localization.t("codes.title")
		codeInput.PlaceholderText = Localization.t("codes.placeholder")
		redeemButton.setText(Localization.t("codes.redeem"))
	end

	table.insert(refreshers, refreshCodes)

	
	

	local status = Kit.text({
		Text = "",
		TextSize = 15,
		TextColor3 = Color.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 38),
		Parent = content,
	})

	local function refreshStatus()
		status.Text = Localization.t(
			Store.data.persistent and "settings.saved" or "settings.notSaved"
		)
	end

	local function refreshWatch()
		if watchButton then
			watchButton.setText(Localization.t("settings.watch"))
		end
	end

	table.insert(refreshers, refreshLanguage)
	table.insert(refreshers, refreshWatch)

	Localization.onChanged(function()
		if not content:IsDescendantOf(game) then
			return
		end 
		refreshLocalizedLabels()
		refreshStatus()
		refreshLanguage()
		refreshWatch()
	end)
	
	local function refreshAll()
		for _, refresh in ipairs(refreshers) do
			refresh()
		end
		refreshStatus()
	end
	
	return refreshAll
end

local settingsBuilt = false

local function initSettings()
	if settingsBuilt then
		return
	end
	settingsBuilt = true

	local panel = Panels.create("Settings", Localization.t("settings.title"), Color.Indigo)
	panel.onOpen = buildSettings(panel.content)
end




function ProgressPanels.init()
	initAchievements()

	-- Tagesbonus ist jetzt der 7-Tage-Login mit sieben Karten (LoginPanel).
	-- initDaily bleibt als Rueckfall.
	local ok, err = pcall(function()
		require(script.Parent.LoginPanel).init()
	end)

	if not ok then
		warn("[BreedADuck] Login-Fenster: " .. tostring(err))
		initDaily()
	end

	initSettings()
	applySettings()
end

ProgressPanels.applySettings = applySettings
ProgressPanels.buildSettings = buildSettings

-- Optionaler Callback (key, value), z. B. vom Titelbild. nil = abmelden.
function ProgressPanels.setSettingChangedHandler(handler: ((string, any) -> ())?)
	settingChangedHandler = handler
end



function ProgressPanels.openSettings(): boolean
	if not Panels.gui then
		warn("[ProgressPanels] Panels.gui ist nil")
		return false
	end

	initSettings() -- erzeugt das Panel beim ersten Aufruf (nur einmal)

	if not Panels.gui:FindFirstChild("Panel_Settings") then
		warn("[ProgressPanels] Panel_Settings wurde nicht erzeugt")
		return false
	end

	Panels.open("Settings")
	return Panels.isOpen("Settings")
end


function ProgressPanels.isSettingsOpen(): boolean
	return Panels.isOpen("Settings")
end

function ProgressPanels.closeSettings()
	if Panels.isOpen("Settings") then
		Panels.close()
	end
end

return ProgressPanels
