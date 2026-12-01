-- Mehrere globale Leaderboards (Top 100), je eines pro Waehrung.
-- Waehrungen: "coins", "gold", "ducklings", "candy"

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local Format = require(Shared.Format)

local Session = require(script.Parent.Session)
local CurrencyService = require(script.Parent.CurrencyService)

local LeaderboardService = {}

-- TextPlus und Custom Fonts
local TextPlus = require(Shared:WaitForChild("Text"))
local fonts = require(Shared:WaitForChild("FontData"))

local TEXT_FONT = Font.fromEnum(Enum.Font.GothamBold)
local EMOJI_FONT = "BreedADuckEmojis"

--------------------------------------------------------------------------------
-- HIER stellst du Groessen & Positionen ein
-- (alle *_TEXT_SIZE = Schriftgroesse, *_SIZE = Groesse der Box, *_POS = Position)
--------------------------------------------------------------------------------

-- HEADER --
local HEADER_HEIGHT = 90

local TITLE_ICON_SIZE = UDim2.fromScale(1, 1)        -- Box des Icons im Badge
local TITLE_ICON_TEXT_SIZE = 36                      -- Basis-Schriftgroesse des Icons
local TITLE_ICON_SCALE = 1                           -- Scaler: 1 = Basisgroesse, 1.5 = 50 % groesser, 0.8 = kleiner
local ICON_BADGE_SIZE = UDim2.fromOffset(64, 64)
local ICON_BADGE_POS = UDim2.fromOffset(16, 13)

local TITLE_SIZE = UDim2.new(1, -110, 0, 40)
local TITLE_POS = UDim2.fromOffset(92, 6)
local TITLE_TEXT_SIZE = 36                          -- Basis-Schriftgroesse (fest)
local TITLE_SCALE = 1                                -- Scaler

local SUBTITLE_SIZE = UDim2.new(1, -110, 0, 22)
local SUBTITLE_POS = UDim2.fromOffset(94, 52)
local SUBTITLE_TEXT_SIZE = 20                       -- Basis-Schriftgroesse (fest)
local SUBTITLE_SCALE = 1                             -- Scaler

-- ZEILEN --
local ROW_HEIGHT = 70
local ROW_GAP = 8
local LIST_PAD_LEFT = 14
local LIST_PAD_RIGHT = 4
local LIST_PAD_TOP = 10
local LIST_PAD_BOTTOM = 10

-- RANG --
local RANK_BADGE_SIZE = UDim2.fromOffset(64, 54)
local RANK_BADGE_POS = UDim2.fromOffset(12, 8)       -- (ROW_HEIGHT - 54) / 2 = 8 -> mittig
local RANK_BADGE_CORNER = 12
local RANK_BADGE_CORNER_TOP = 27                     -- Platz 1-3 (rund)

local RANK_SIZE = UDim2.new(1, -8, 1, -6)         -- Box des Rang-Labels im Badge (Rand = Abstand zum Badge-Rand)
local RANK_POS = UDim2.fromOffset(4, 3)
local RANK_MEDAL_TEXT_SIZE = 34                      -- Medaillen-Emoji (Platz 1-3), feste Groesse
local RANK_MEDAL_SCALE = 1                           -- Scaler

-- Rangnummer (ab Platz 4): FESTE Groesse = Basis * Scaler * Ziffern-Faktor
local RANK_NUMBER_TEXT_SIZE = 30                     -- Basis-Schriftgroesse
local RANK_NUMBER_SCALE = 1                          -- Scaler: hier kannst du die Rangzahlen insgesamt vergroessern/verkleinern
local RANK_DIGIT_SCALE = {                           -- Faktor je Anzahl Ziffern (3-stellig etwas kleiner, damit "100" ins Badge passt)
	[1] = 1,    -- 4-9
	[2] = 1,    -- 10-99
	[3] = 0.75, -- 100
}

-- Kleinste Schriftgroesse, auf die normale Texte (Name, Wert, Rang, Titel) schrumpfen duerfen
local MIN_TEXT_SIZE = 8

-- NAME + WERT (alle Zeilen bekommen EINE einheitliche Schriftgroesse) --
-- Das Script berechnet nach dem Laden die groesste Groesse, bei der der laengste Name,
-- die groesste Zahl und das Waehrungs-Icon gleichzeitig in die Zeile passen.
local TEXT_MAX_SIZE = 48            -- Obergrenze der Schriftgroesse
local TEXT_MIN_SIZE = 10            -- Untergrenze
local ROW_TEXT_VPAD = 14            -- Schrift darf max. (ROW_HEIGHT - ROW_TEXT_VPAD) gross sein
local NAME_X = 88                   -- Abstand des Namens von links (hinter dem Rang-Badge)
local NAME_VALUE_GAP = 16           -- Mindestabstand zwischen Name und Wert/Icon
local VALUE_ICON_GAP = 10           -- Abstand zwischen Waehrungs-Emoji und Zahl
local VALUE_ICON_WIDTH_RATIO = 1.1  -- Breite der Emoji-Box = Schriftgroesse * Faktor
local ROW_RIGHT_PAD = 24            -- Abstand der Zahl zum rechten Rand (Scrollbar-Platz)
local TEXT_FIT_SLACK = 1.06         -- Sicherheitsabstand bei der Textmessung (1.06 = 6 %)

local PIXELS_PER_STUD = 50

-- HIER stellst du deine Boards ein ------------------------------------------

local BOARDS = {
	{
		part = "Leaderboard-Coins",
		currency = "coins",
		title = "Top Coins",
		icon = "🏆",
		iconIsEmoji = true,
		valueIcon = "$",
		valueIconIsEmoji = false,
		color = Color3.fromRGB(255, 196, 60),
		color2 = Color3.fromRGB(255, 128, 0),
		scrollColor = Color3.fromRGB(255, 196, 60),
	},
	{
		part = "Leaderboard-Gold",
		currency = "gold",
		title = "Top Gold",
		icon = "$",
		iconIsEmoji = false,
		valueIcon = "$",
		valueIconIsEmoji = false,
		color = Color3.fromRGB(255, 224, 90),
		color2 = Color3.fromRGB(214, 158, 0),
		scrollColor = Color3.fromRGB(255, 224, 90),
	},
	{
		part = "Leaderboard-Ducks",
		currency = "ducklings",
		title = "Top Ducklings",
		icon = "🦆",
		iconIsEmoji = true,
		valueIcon = "🦆",
		valueIconIsEmoji = true,
		color = Color3.fromRGB(255, 220, 80),
		color2 = Color3.fromRGB(90, 200, 120),
		scrollColor = Color3.fromRGB(120, 220, 140),
	},
}


local UPDATE_INTERVAL = 30
local TOP_COUNT = 100
local MAX_STORED = 2 ^ 53
local MAX_DISTANCE = 99999999999
local SCROLL_TRACK_COLOR = Color3.fromRGB(10, 12, 22)

local ROW_EVEN = Color3.fromRGB(30, 35, 55)
local ROW_ODD = Color3.fromRGB(36, 42, 66)
local ROW_TOP1 = Color3.fromRGB(58, 47, 20)
local ROW_TOP2 = Color3.fromRGB(44, 50, 66)
local ROW_TOP3 = Color3.fromRGB(52, 40, 30)
local TEXT_COLOR = Color3.fromRGB(240, 245, 255)

local RANK_COLORS = {
	Color3.fromRGB(255, 200, 50),
	Color3.fromRGB(205, 215, 235),
	Color3.fromRGB(220, 140, 70),
}

--------------------------------------------------------------------------------

local nameCache: {[number]: string} = {}

local function getName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end

	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	nameCache[userId] = ok and name or ("Spieler " .. userId)

	return nameCache[userId]
end

local function readValue(player: Player, currency: string): number?
	local session = Session.get(player)

	if not session then
		return nil
	end

	local value = CurrencyService.balance(session, currency)

	if type(value) ~= "number" or value ~= value then
		return nil
	end

	return math.clamp(math.floor(value), 0, MAX_STORED)
end

-- Kleine UI-Helfer -----------------------------------------------------------

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent

	return corner
end

local function addStroke(parent: GuiObject, color: Color3, thickness: number, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent

	return stroke
end

local function addGradient(parent: GuiObject, color: ColorSequence, rotation: number?, transparency: NumberSequence?)
	local gradient = Instance.new("UIGradient")
	gradient.Color = color
	gradient.Rotation = rotation or 0

	if transparency then
		gradient.Transparency = transparency
	end

	gradient.Parent = parent

	return gradient
end

-- TextPlus Label -------------------------------------------------------------

local function addLabel(
	parent: GuiObject,
	name: string,
	text: string,
	size: UDim2,
	position: UDim2,
	font: any,
	color: Color3,
	alignment: Enum.TextXAlignment?,
	textSize: number?,
	yAlignment: Enum.TextYAlignment?,
	transparency: number?,
	fixedSize: boolean?
): GuiObject

	-- Normale Schrift (Font-Objekt): echtes TextLabel mit TextScaled.
	-- textSize ist hier die MAXIMALE Groesse; der Text schrumpft selbst, damit er nie ueber die Box hinausragt.
	if typeof(font) == "Font" then
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Size = size
		label.Position = position
		label.FontFace = font
		label.Text = text
		label.TextColor3 = color
		label.TextTransparency = transparency or 0
		label.TextScaled = not fixedSize
		label.TextWrapped = false
		label.TextXAlignment = alignment or Enum.TextXAlignment.Left
		label.TextYAlignment = yAlignment or Enum.TextYAlignment.Center
		label.Interactable = false
		label.Parent = parent

		if fixedSize then
			-- feste Schriftgroesse (einheitlich fuer alle Zeilen)
			label.TextSize = textSize or 20
			if (alignment or Enum.TextXAlignment.Left) == Enum.TextXAlignment.Left then
				label.TextTruncate = Enum.TextTruncate.AtEnd
			end
		else
			local constraint = Instance.new("UITextSizeConstraint")
			constraint.MaxTextSize = textSize or 20
			constraint.MinTextSize = MIN_TEXT_SIZE
			constraint.Parent = label
		end

		return label
	end

	local container = Instance.new("Frame")
	container.Name = name
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.Size = size
	container.Position = position
	container.ClipsDescendants = true
	container.Interactable = false -- Maus/Scroll-Eingaben gehen durch den Text hindurch
	container.Parent = parent

	TextPlus.Create(container, text, {
		Font = font,
		Size = textSize or 20,
		Color = color,
		Transparency = transparency or 0,
		XAlignment = alignment and alignment.Name or "Left",
		YAlignment = yAlignment and yAlignment.Name or "Center",
	})

	return container
end


-- Emojis: TextPlus mit eigener Emoji-Schrift, sonst normales TextLabel als Fallback
local USE_TEXTPLUS_EMOJIS = true

local function addEmoji(
	parent: GuiObject,
	name: string,
	emoji: string,
	size: UDim2,
	position: UDim2,
	textSize: number
): GuiObject
	if USE_TEXTPLUS_EMOJIS and EMOJI_FONT then
		return addLabel(parent, name, emoji, size, position, EMOJI_FONT, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, textSize)
	end

	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = size
	label.Position = position
	label.Font = Enum.Font.GothamBold
	label.Text = emoji
	label.TextSize = textSize
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Interactable = false
	label.Parent = parent
	return label
end

-- ---------------------------------------------------------------------------

-- Breite des Boards in Pixeln (abhaengig von der Face des SurfaceGuis)
local function boardPixelWidth(part: BasePart, face: Enum.NormalId): number
	local studs = part.Size.X

	if face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		studs = part.Size.Z
	end

	return studs * PIXELS_PER_STUD
end

local function buildBoard(config: any): ScrollingFrame?
	local part = workspace:FindFirstChild(config.part)

	if not part or not part:IsA("BasePart") then
		warn("[Leaderboard] Part '" .. config.part .. "' fehlt im Workspace.")
		return nil
	end

	local accent = config.color or Color3.fromRGB(255, 200, 50)
	local accent2 = config.color2 or accent

	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardGui"
	gui.Face = config.face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = MAX_DISTANCE
	gui.Active = true
	gui.LightInfluence = 0.2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Name = "BoardRoot"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(1, 1, 1)
	bg.BorderSizePixel = 0
	bg.ClipsDescendants = true
	bg.Parent = gui

	addCorner(bg, 22)

	addGradient(bg, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 18, 30)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 18, 52)),
	}), 90)

	addStroke(bg, accent, 3, 0.25)

	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundTransparency = 1
	glow.Interactable = false -- darf die Scroll-Eingabe nicht blockieren
	glow.Parent = bg

	addCorner(glow, 20)
	addStroke(glow, accent, 10, 0.88)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	header.BackgroundColor3 = accent
	header.BorderSizePixel = 0
	header.ClipsDescendants = true
	header.Parent = bg

	addGradient(header, ColorSequence.new({
		ColorSequenceKeypoint.new(0, accent),
		ColorSequenceKeypoint.new(0.55, accent2),
		ColorSequenceKeypoint.new(1, accent),
	}), 0)

	local shine = Instance.new("Frame")
	shine.Name = "HeaderShine"
	shine.Size = UDim2.new(0.45, 0, 1, 0)
	shine.Position = UDim2.new(-0.6, 0, 0, 0)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.Rotation = 18
	shine.Parent = header

	addGradient(shine, ColorSequence.new(Color3.new(1, 1, 1)), 0, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	}))

	-- Icon
	local iconBadge = Instance.new("Frame")
	iconBadge.Name = "IconBadge"
	iconBadge.Size = ICON_BADGE_SIZE
	iconBadge.Position = ICON_BADGE_POS
	iconBadge.BackgroundColor3 = Color3.fromRGB(25, 22, 12)
	iconBadge.BackgroundTransparency = 0.15
	iconBadge.BorderSizePixel = 0
	iconBadge.Parent = header

	addCorner(iconBadge, 18)
	addStroke(iconBadge, Color3.new(1, 1, 1), 2, 0.45)

	if config.iconIsEmoji then
		addEmoji(iconBadge, "Icon", config.icon or "🏆", TITLE_ICON_SIZE, UDim2.fromScale(0, 0), math.floor(TITLE_ICON_TEXT_SIZE * TITLE_ICON_SCALE))
	else
		addLabel(
			iconBadge,
			"Icon",
			config.icon or "🏆",
			TITLE_ICON_SIZE,
			UDim2.fromScale(0, 0),
			TEXT_FONT,
			Color3.new(1, 1, 1),
			Enum.TextXAlignment.Center,
			math.floor(TITLE_ICON_TEXT_SIZE * TITLE_ICON_SCALE),
			nil,
			nil,
			true
		)
	end

	-- Titel: immer normale Schrift
	addLabel(
		header,
		"Title",
		config.title or "Leaderboard",
		TITLE_SIZE,
		TITLE_POS,
		TEXT_FONT,
		Color3.fromRGB(38, 28, 0),
		Enum.TextXAlignment.Left,
		math.floor(TITLE_TEXT_SIZE * TITLE_SCALE),
		Enum.TextYAlignment.Bottom,
		nil,
		true
	)

	-- Untertitel: immer normale Schrift
	addLabel(
		header,
		"Subtitle",
		config.subtitle or "TOP 100 • LIVE",
		SUBTITLE_SIZE,
		SUBTITLE_POS,
		TEXT_FONT,
		Color3.fromRGB(38, 28, 0),
		Enum.TextXAlignment.Left,
		math.floor(SUBTITLE_TEXT_SIZE * SUBTITLE_SCALE),
		Enum.TextYAlignment.Center,
		0.25,
		true
	)

	local liveDot = Instance.new("Frame")
	liveDot.Name = "LiveDot"
	liveDot.Size = UDim2.fromOffset(8, 8)
	liveDot.Position = UDim2.new(1, -34, 0, 16)
	liveDot.BackgroundColor3 = Color3.fromRGB(70, 240, 120)
	liveDot.BorderSizePixel = 0
	liveDot.Parent = header

	addCorner(liveDot, 4)
	addStroke(liveDot, Color3.new(1, 1, 1), 1, 0.6)

	local track = Instance.new("Frame")
	track.Name = "ScrollTrack"
	track.Position = UDim2.new(1, -14, 0, HEADER_HEIGHT)
	track.Size = UDim2.new(0, 14, 1, -HEADER_HEIGHT)
	track.BackgroundColor3 = SCROLL_TRACK_COLOR
	track.BorderSizePixel = 0
	track.Interactable = false
	track.Parent = bg

	addCorner(track, 7)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(0, HEADER_HEIGHT)
	list.Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Active = true
	list.ScrollingEnabled = true
	list.ElasticBehavior = Enum.ElasticBehavior.Never
	list.ScrollBarThickness = 10
	list.ScrollBarImageColor3 = config.scrollColor or accent
	list.ScrollBarImageTransparency = 0.1
	list.VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Right
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	-- Canvas wird in render() fest berechnet (zuverlaessiger als AutomaticCanvasSize auf SurfaceGuis)
	list.AutomaticCanvasSize = Enum.AutomaticSize.None
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.Parent = bg

	-- Breite einer Zeile in Pixeln (fuer die einheitliche Schriftgroesse in render())
	local rowWidth = boardPixelWidth(part, gui.Face) - LIST_PAD_LEFT - LIST_PAD_RIGHT - 4
	list:SetAttribute("RowWidth", rowWidth)

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, LIST_PAD_LEFT)
	padding.PaddingRight = UDim.new(0, LIST_PAD_RIGHT)
	padding.PaddingTop = UDim.new(0, LIST_PAD_TOP)
	padding.PaddingBottom = UDim.new(0, LIST_PAD_BOTTOM)
	padding.Parent = list

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	return list
end

local function render(list: ScrollingFrame, entries: {{key: string, value: number}}, config: any)
	-- Namen zuerst holen (werden gecacht), erst dann die alte Liste ersetzen
	for _, entry in ipairs(entries) do
		local userId = tonumber(entry.key)

		if userId then
			getName(userId)
		end
	end

	-- Scrollposition merken, damit die Liste beim Aktualisieren nicht nach oben springt
	local oldCanvasPosition = list.CanvasPosition

	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local accent = config.color or Color3.fromRGB(255, 200, 50)
	local medals = {"🥇", "🥈", "🥉"}
	local rowCount = 0

	-- Einheitliche Schriftgroesse fuer Name + Wert (+ Emoji) berechnen -------------
	local REF_SIZE = 50
	local hasIcon = (config.valueIcon ~= nil) and (config.valueIconIsEmoji == true)
	local rowWidth = list:GetAttribute("RowWidth") or 600

	local function measure(text: string): number
		local ok, size = pcall(TextService.GetTextSize, TextService, text, REF_SIZE, Enum.Font.GothamBold, Vector2.new(10000, 10000))
		return ok and size.X or (#text * REF_SIZE * 0.65)
	end

	local function valueDisplay(entry): string
		local text = Format.short(entry.value)

		if config.valueIcon and not config.valueIconIsEmoji then
			text = config.valueIcon .. " " .. text
		end

		return text
	end

	local nameRef, valueRef = 0, 0

	for _, entry in ipairs(entries) do
		local userId = tonumber(entry.key)

		if userId then
			nameRef = math.max(nameRef, measure(entry.name or getName(userId)))
			valueRef = math.max(valueRef, measure(valueDisplay(entry)))
		end
	end

	-- Breite ist linear zur Schriftgroesse -> direkt nach der Groesse aufloesen
	local fixedWidth = NAME_X + NAME_VALUE_GAP + ROW_RIGHT_PAD + (hasIcon and VALUE_ICON_GAP or 0)
	local widthPerSize = ((nameRef + valueRef) / REF_SIZE) * TEXT_FIT_SLACK + (hasIcon and VALUE_ICON_WIDTH_RATIO or 0)
	local fitSize = widthPerSize > 0 and (rowWidth - fixedWidth) / widthPerSize or TEXT_MAX_SIZE
	local maxByHeight = ROW_HEIGHT - ROW_TEXT_VPAD

	local textSize = math.floor(math.clamp(fitSize, TEXT_MIN_SIZE, math.max(TEXT_MIN_SIZE, math.min(TEXT_MAX_SIZE, maxByHeight))))

	local valueBoxW = math.ceil(valueRef / REF_SIZE * textSize * TEXT_FIT_SLACK) + 2
	local iconBoxW = math.ceil(textSize * VALUE_ICON_WIDTH_RATIO)
	local valueBlockW = ROW_RIGHT_PAD + valueBoxW + (hasIcon and (VALUE_ICON_GAP + iconBoxW) or 0)

	local nameBoxSize = UDim2.new(1, -(NAME_X + NAME_VALUE_GAP + valueBlockW), 1, 0)
	local nameBoxPos = UDim2.fromOffset(NAME_X, 0)
	local valueBoxSize = UDim2.new(0, valueBoxW, 1, 0)
	local valueBoxPos = UDim2.new(1, -(ROW_RIGHT_PAD + valueBoxW), 0, 0)
	local iconBoxSize = UDim2.new(0, iconBoxW, 1, 0)
	local iconBoxPos = UDim2.new(1, -(ROW_RIGHT_PAD + valueBoxW + VALUE_ICON_GAP + iconBoxW), 0, 0)

	for rank, entry in ipairs(entries) do
		local userId = tonumber(entry.key)

		if userId then
			rowCount += 1

			local isTop = rank <= 3
			local rankColor = RANK_COLORS[rank] or Color3.fromRGB(45, 55, 85)

			local rowColor: Color3

			if rank == 1 then
				rowColor = ROW_TOP1
			elseif rank == 2 then
				rowColor = ROW_TOP2
			elseif rank == 3 then
				rowColor = ROW_TOP3
			elseif rank % 2 == 0 then
				rowColor = ROW_EVEN
			else
				rowColor = ROW_ODD
			end

			local row = Instance.new("Frame")
			row.Name = "Rank_" .. rank
			row.LayoutOrder = rank
			row.Size = UDim2.new(1, -4, 0, ROW_HEIGHT)
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.BorderSizePixel = 0
			row.Interactable = false
			row.Parent = list
			row:SetAttribute("Rank", rank)

			addCorner(row, 14)

			addGradient(row, ColorSequence.new({
				ColorSequenceKeypoint.new(0, rowColor:Lerp(Color3.new(1, 1, 1), 0.06)),
				ColorSequenceKeypoint.new(0.55, rowColor),
				ColorSequenceKeypoint.new(1, rowColor:Lerp(Color3.new(0, 0, 0), 0.1)),
			}), 0)

			if isTop then
				addStroke(row, rankColor, 2, 0.05)
			else
				addStroke(row, Color3.fromRGB(90, 100, 130), 1, 0.75)
			end

			local bar = Instance.new("Frame")
			bar.Name = "AccentBar"
			bar.Size = UDim2.new(0, 5, 1, -18)
			bar.Position = UDim2.fromOffset(0, 9)
			bar.BackgroundColor3 = isTop and rankColor or accent
			bar.BackgroundTransparency = isTop and 0 or 0.45
			bar.BorderSizePixel = 0
			bar.Interactable = false
			bar.Parent = row

			addCorner(bar, 3)

			local badge = Instance.new("Frame")
			badge.Name = "RankBadge"
			badge.Size = RANK_BADGE_SIZE
			badge.Position = RANK_BADGE_POS
			badge.BorderSizePixel = 0
			badge.Interactable = false
			badge.Parent = row

			addCorner(badge, isTop and RANK_BADGE_CORNER_TOP or RANK_BADGE_CORNER)

			if isTop then
				badge.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
				addStroke(badge, rankColor, 2, 0.05)

				-- Medaillen: Emoji-Font
				addEmoji(badge, "RankLabel", medals[rank], RANK_SIZE, RANK_POS, math.floor(RANK_MEDAL_TEXT_SIZE * RANK_MEDAL_SCALE))
			else
				badge.BackgroundColor3 = Color3.fromRGB(42, 50, 76)

				-- Rangnummer: feste Groesse (Basis * Scaler * Ziffern-Faktor)
				local digits = math.clamp(#tostring(rank), 1, 3)
				local rankTextSize = math.max(1, math.floor(RANK_NUMBER_TEXT_SIZE * RANK_NUMBER_SCALE * (RANK_DIGIT_SCALE[digits] or 1)))
				addLabel(
					badge,
					"RankLabel",
					tostring(rank),
					RANK_SIZE,
					RANK_POS,
					TEXT_FONT,
					Color3.fromRGB(190, 200, 225),
					Enum.TextXAlignment.Center,
					rankTextSize,
					nil,
					nil,
					true
				)
			end

			-- Spielernamen: einheitliche Schriftgroesse
			addLabel(
				row,
				"NameLabel",
				entry.name or getName(userId),
				nameBoxSize,
				nameBoxPos,
				TEXT_FONT,
				TEXT_COLOR,
				Enum.TextXAlignment.Left,
				textSize,
				nil,
				nil,
				true
			)

			-- Waehrungsanzeige: gleiche Groesse wie der Name
			if hasIcon then
				addEmoji(row, "ValueIcon", config.valueIcon, iconBoxSize, iconBoxPos, textSize)
			end

			addLabel(
				row,
				"ValueLabel",
				valueDisplay(entry),
				valueBoxSize,
				valueBoxPos,
				TEXT_FONT,
				config.valueColor or accent,
				Enum.TextXAlignment.Right,
				textSize,
				nil,
				nil,
				true
			)
		end
	end

	-- Canvas fest berechnen -> Liste ist bis zum letzten Eintrag scrollbar
	local contentHeight = LIST_PAD_TOP
		+ LIST_PAD_BOTTOM
		+ rowCount * ROW_HEIGHT
		+ math.max(rowCount - 1, 0) * ROW_GAP

	list.CanvasSize = UDim2.fromOffset(0, contentHeight)

	local maxScroll = math.max(contentHeight - list.AbsoluteWindowSize.Y, 0)
	list.CanvasPosition = Vector2.new(0, math.min(oldCanvasPosition.Y, maxScroll))
end

-- Ein Board starten: eigener Store, eigene Schleife -------------------------

local function startBoard(config: any, index: number)
	local store = DataStoreService:GetOrderedDataStore("Leaderboard_" .. config.currency .. "_v1")
	local list = buildBoard(config)
	local lastSaved: {[number]: number} = {}

	local function save(player: Player)
		local value = readValue(player, config.currency)

		if not value or lastSaved[player.UserId] == value then
			return
		end

		local ok, err = pcall(store.SetAsync, store, tostring(player.UserId), value)

		if ok then
			lastSaved[player.UserId] = value
		else
			warn("[Leaderboard/" .. config.currency .. "] Speichern fehlgeschlagen:", err)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		lastSaved[player.UserId] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			save(player)
		end
	end)

	task.spawn(function()
		task.wait(index * 5)

		while true do
			-- erst speichern (nacheinander), dann laden
			for _, player in ipairs(Players:GetPlayers()) do
				save(player)
			end

			if list then
				local ok, pages = pcall(store.GetSortedAsync, store, false, TOP_COUNT)

				if ok then
					render(list, pages:GetCurrentPage(), config)
				else
					warn("[Leaderboard/" .. config.currency .. "] Laden fehlgeschlagen:", pages)
				end
			end

			task.wait(UPDATE_INTERVAL)
		end
	end)
end

function LeaderboardService.init()
	for index, config in ipairs(BOARDS) do
		startBoard(config, index - 1)
	end
end

-- Fuer Vorschauen/Test: baut ein Board ohne DataStore und rendert Beispielzeilen.

function LeaderboardService.preview(partName: string, entries: {{key: string, value: number}}?)
	local config

	for _, board in ipairs(BOARDS) do
		if board.part == partName then
			config = board
			break
		end
	end

	if not config then
		return nil
	end

	local list = buildBoard(config)

	if list and entries then
		render(list, entries, config)
	end

	return list
end

return LeaderboardService