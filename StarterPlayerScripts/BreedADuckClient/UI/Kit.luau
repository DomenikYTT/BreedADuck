-- UI-Baukasten (Redesign 2026-11: dicke Konturen, Streifen, Glitzer) im Designsystem "Kloetzchen-Teich" (Shared/Theme).
-- Gleiche Schnittstelle wie zuvor, damit alle Panels den neuen Stil automatisch erhalten.
-- Signatur: farbige Klotz-Rahmen mit Noppen, glaenzende Klotz-Knoepfe mit dunkler Unterkante,
-- eine Schriftfamilie, jede Farbe mit Bedeutung, jede Beruehrung mit Klang.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Theme = require(Root.Shared.Theme)
local DuckBuilder = require(Root.Build.DuckBuilder)
local EggBuilder = require(Root.Build.EggBuilder)
local Sfx = require(script.Parent.Parent.Systems.Sfx)

local Kit = {}
Kit.Theme = Theme
Kit.FontFace = Theme.Font
local UI = Theme.UI

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Kompatible Farbnamen, neu belegt mit der Palette
Kit.Color = {
	Panel = UI.Paper,
	Card = UI.Card,
	CardAlt = UI.Sunk,
	Line = UI.Line,
	Ink = UI.Ink,
	Muted = UI.InkSoft,
	Yellow = UI.Primary,
	Orange = rgb(255, 146, 60),
	Green = UI.Success,
	Red = UI.Danger,
	Blue = UI.Accent,
	Purple = rgb(150, 104, 236),
	Pink = rgb(255, 112, 166),
	Teal = rgb(36, 178, 160),
	Indigo = rgb(108, 118, 226),
	Gray = UI.Disabled,
	Outline = UI.Ink,
	Glass = UI.Glass,
	White = UI.White,
}

Kit.Font = Enum.Font.BuilderSansExtraBold
Kit.Body = Theme.Font.Body

local scales: {UIScale} = {}
Kit.userScale = 1

-- Muster und Glitzer (Redesign) ----------------------------------------------------
Kit.TEX = {
	Stripes = "rbxassetid://111662009901485",
	Dots = "rbxassetid://134383047794959",
	Studs = "rbxassetid://87981433653287",
	Banner = "rbxassetid://77153280762564",
	BannerLine = "rbxassetid://72678196204350",
	BannerStripes = "rbxassetid://121941977291395",
	Sparkle = "rbxassetid://83039926758945",
	Glow = "rbxassetid://118469634154588",
}

-- Kachelmuster ueber einer Flaeche. o: tile, transparency, color, radius, fade {von, bis}, rotation, Size, Position, AnchorPoint
function Kit.pattern(parent: GuiObject, kind: string, o: any?): ImageLabel
	local opts = o or {}
	local img = Kit.new("ImageLabel", {
		Name = "Pattern" .. kind, BackgroundTransparency = 1, Image = Kit.TEX[kind], ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(opts.tile or 32, opts.tile or 32), ImageTransparency = opts.transparency or 0.85,
		ImageColor3 = opts.color or Color3.new(1, 1, 1), Size = opts.Size or UDim2.fromScale(1, 1),
		Position = opts.Position, AnchorPoint = opts.AnchorPoint, ZIndex = parent.ZIndex, Parent = parent,
	})
	if opts.radius then
		Kit.corner(img, opts.radius)
	end
	if opts.fade then
		Kit.new("UIGradient", {Transparency = NumberSequence.new(opts.fade[1], opts.fade[2]), Rotation = opts.rotation or 0, Parent = img})
	end
	return img
end

-- Funkelnder Stern: pulsiert und dreht sich endlos
function Kit.sparkle(parent: GuiObject, position: UDim2, size: number, delay: number?, z: number?): ImageLabel
	local s = Kit.new("ImageLabel", {
		Name = "Sparkle", BackgroundTransparency = 1, Image = Kit.TEX.Sparkle, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position, Size = UDim2.fromOffset(size, size), ZIndex = z or parent.ZIndex, Parent = parent,
	})
	local scale = Kit.new("UIScale", {Parent = s})
	local d = delay or 0
	TweenService:Create(scale, TweenInfo.new(0.85 + d * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, d), {Scale = 0.35}):Play()
	TweenService:Create(s, TweenInfo.new(3 + d, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), {Rotation = 360}):Play()
	return s
end

function Kit.new(class: string, props: any?, children: {Instance}?): any
	local instance = Instance.new(class)
	local parent = nil
	for key, value in pairs(props or {}) do
		if key == "Parent" then
			parent = value
		else
			instance[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	if instance:IsA("GuiObject") and (props or {}).BorderSizePixel == nil then
		instance.BorderSizePixel = 0
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function Kit.corner(parent: Instance, radius: number?): UICorner
	return Kit.new("UICorner", {CornerRadius = UDim.new(0, radius or 14), Parent = parent})
end

function Kit.round(parent: Instance): UICorner
	return Kit.new("UICorner", {CornerRadius = UDim.new(1, 0), Parent = parent})
end

function Kit.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	return Kit.new("UIStroke", {
		Color = color or UI.Line, Thickness = thickness or 2, Transparency = transparency or 0,
		ApplyStrokeMode = parent:IsA("TextLabel") and Enum.ApplyStrokeMode.Contextual or Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Kit.pad(parent: Instance, top: number, right: number?, bottom: number?, left: number?): UIPadding
	return Kit.new("UIPadding", {
		PaddingTop = UDim.new(0, top), PaddingRight = UDim.new(0, right or top),
		PaddingBottom = UDim.new(0, bottom or top), PaddingLeft = UDim.new(0, left or right or top),
		Parent = parent,
	})
end

function Kit.list(parent: Instance, horizontal: boolean?, gap: number?, align: Enum.HorizontalAlignment?, valign: Enum.VerticalAlignment?): UIListLayout
	return Kit.new("UIListLayout", {
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 8), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

function Kit.grid(parent: Instance, cell: Vector2, gap: number?): UIGridLayout
	return Kit.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(cell.X, cell.Y), CellPadding = UDim2.fromOffset(gap or 10, gap or 10),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = parent,
	})
end

function Kit.frame(props: any?): Frame
	local merged = {BackgroundTransparency = 1}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	return Kit.new("Frame", merged)
end

-- Farbfamilie zu einer Grundfarbe: hell (Oberkante), dunkel, tief (Klotz-Unterkante),
-- und leicht getoente Papier-, Mulden- und Linienfarben fuer Inhalte.
function Kit.palette(color: Color3): any
	return {
		base = color,
		light = Theme.lighten(color, 0.24),
		dark = Theme.darken(color, 0.1),
		deep = Theme.darken(color, 0.4),
		tint = Theme.lighten(color, 0.8),
		paper = UI.Paper:Lerp(color, 0.07),
		sunk = UI.Sunk:Lerp(color, 0.16),
		line = UI.Line:Lerp(color, 0.32),
	}
end

-- Weisse Karte mit warmer Kante
function Kit.card(props: any?, radius: number?): Frame
	local merged = {BackgroundColor3 = UI.Card}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	local card = Kit.new("Frame", merged)
	Kit.corner(card, radius or 16)
	Kit.stroke(card, UI.Line, 1.5)
	return card
end

-- Dunkles HUD-Glas
function Kit.glass(props: any?, radius: number?): Frame
	local merged = {BackgroundColor3 = UI.Glass, BackgroundTransparency = 0.12}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	local frame = Kit.new("Frame", merged)
	Kit.corner(frame, radius or 14)
	local rim = Kit.stroke(frame, Color3.new(1, 1, 1), 1.7, 0.18)
	Kit.new("UIGradient", {Color = ColorSequence.new(rgb(148, 202, 184), rgb(39, 79, 83)), Rotation = 65, Parent = rim})
	return frame
end

-- Fliesstext
function Kit.text(props: any): TextLabel
	local merged: any = {
		BackgroundTransparency = 1, FontFace = Theme.Font.Body, TextColor3 = UI.Ink, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = true,
	}
	for key, value in pairs(props) do
		merged[key] = value
	end
	return Kit.new("TextLabel", merged)
end

-- Ueberschrift
function Kit.title(props: any): TextLabel
	local merged: any = {
		BackgroundTransparency = 1, FontFace = Theme.Font.Title, TextColor3 = UI.Ink, TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
	}
	for key, value in pairs(props) do
		merged[key] = value
	end
	if merged.Font then
		merged.Font = nil
		merged.FontFace = Theme.Font.Title
	end
	return Kit.new("TextLabel", merged)
end

-- Heller Text mit weicher Kante (fuer farbige Flaechen und ueber der Welt)
function Kit.outlined(props: any, thickness: number?): TextLabel
	local merged: any = {TextColor3 = UI.White}
	for key, value in pairs(props) do
		merged[key] = value
	end
	local label = Kit.title(merged)
	Kit.stroke(label, UI.Ink, math.max(1.5, (thickness or 2) * 0.9), 0)
	return label
end

-- Glanzkante: weisser Schimmer in der oberen Haelfte einer Flaeche
function Kit.gloss(parent: Instance, radius: number?, strength: number?): Frame
	local gloss = Kit.new("Frame", {
		Name = "Gloss", BackgroundColor3 = UI.White, BackgroundTransparency = 1 - (strength or 0.34),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.new(1, -10, 0.44, -2),
		ZIndex = (parent :: any).ZIndex, Parent = parent,
	})
	Kit.corner(gloss, math.max(4, (radius or 12) - 4))
	Kit.new("UIGradient", {Transparency = NumberSequence.new(0.05, 0.9), Rotation = 90, Parent = gloss})
	return gloss
end

-- Hover- und Klick-Reaktion mit Klang.
-- options: hover = false (stumm), note = Ton der Tonleiter, click = Klangname oder false
function Kit.interactive(button: GuiButton, hoverScale: number?, options: any?)
	local opts = options or {}
	local scale = Kit.new("UIScale", {Parent = button})
	local target = hoverScale or 1.03
	local hovering = false
	local function to(value: number, info: TweenInfo?)
		TweenService:Create(scale, info or Theme.Motion.Hover, {Scale = value}):Play()
	end
	button.MouseEnter:Connect(function()
		hovering = true
		to(target)
		if opts.hover ~= false then
			Sfx.ui("hover", opts.note)
		end
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		to(1)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.94, Theme.Motion.Press)
	end)
	button.MouseButton1Up:Connect(function()
		to(hovering and target or 1, Theme.Motion.Pop)
	end)
	if opts.click ~= false then
		button.Activated:Connect(function()
			Sfx.ui(opts.click or "select")
		end)
	end
	return scale
end

local function luminance(color: Color3): number
	return 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
end

function Kit.contrast(color: Color3): Color3
	return luminance(color) > 0.68 and UI.Ink or UI.White
end

-- Schrift fuer Mengen-Chips: immer reines Weiss, ohne Kontur
Kit.CHIP_WHITE = Color3.new(1, 1, 1)
function Kit.chipInk(_color: Color3?): Color3
	return Kit.CHIP_WHITE
end

local SHEEN = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.38, 1), NumberSequenceKeypoint.new(0.5, 0.55),
	NumberSequenceKeypoint.new(0.62, 1), NumberSequenceKeypoint.new(1, 1),
})

-- Klotz-Knopf: glaenzende Flaeche mit dunkler Unterkante, sinkt beim Druecken ein,
-- beim Darueberfahren laeuft ein Lichtstreif darueber.
-- Rueckgabe: {Instance, Label, Face, setText, setColor, setEnabled}
function Kit.button(props: any): any
	local color: Color3 = props.Color or UI.Success
	local radius = props.Radius or 12
	local lipHeight = Theme.Lip.Button
	local z = props.ZIndex
	local root = Kit.new("TextButton", {
		Name = props.Name or "Button",
		AutoButtonColor = false, BackgroundTransparency = 1, Text = "",
		Size = props.Size or UDim2.fromOffset(160, 48),
		Position = props.Position, AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder, ZIndex = z, Parent = props.Parent,
	})
	local lip = Kit.new("Frame", {
		Name = "Lip", BackgroundColor3 = Theme.darken(color, 0.32), Size = UDim2.new(1, 0, 1, 0), ZIndex = z, Parent = root,
	})
	Kit.corner(lip, radius)
	local outline = Kit.stroke(lip, Theme.darken(color, 0.56), 2)
	local face = Kit.new("Frame", {
		Name = "Face", BackgroundColor3 = color, Size = UDim2.new(1, 0, 1, -lipHeight), ZIndex = z, Parent = root,
	})
	Kit.corner(face, radius)
	Kit.new("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(226, 226, 226)), Rotation = 90, Parent = face,
	})
	Kit.pattern(face, "Stripes", {tile = 28, transparency = 0.93, radius = radius})
	local gloss = Kit.gloss(face, radius, 0.18)
	local sheen = Kit.new("Frame", {Name = "Sheen", BackgroundColor3 = UI.White, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = face})
	Kit.corner(sheen, radius)
	local sheenGradient = Kit.new("UIGradient", {Transparency = SHEEN, Rotation = 20, Offset = Vector2.new(-1, 0), Parent = sheen})

	local textSize = math.floor((props.TextSize or 20) * 0.9)
	local label = Kit.title({
		Name = "Label", Text = props.Text or "", TextSize = textSize, Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, TextColor3 = Kit.contrast(color),
		ZIndex = z, Parent = face,
	})
	Kit.pad(label, 0, 8, 0, 8)
	local labelStroke = Kit.stroke(label, Theme.darken(color, 0.62), 1.5, 0.1)
	labelStroke.Enabled = Kit.contrast(color) == UI.White
	Kit.interactive(root, nil, {click = false})

	local enabled = true
	local current = color
	local api: any = {Instance = root, Label = label, Face = face}
	local function press(down: boolean)
		TweenService:Create(face, Theme.Motion.Press, {Position = UDim2.fromOffset(0, down and lipHeight - 1 or 0)}):Play()
	end
	root.MouseButton1Down:Connect(function()
		press(true)
	end)
	root.MouseButton1Up:Connect(function()
		press(false)
	end)
	root.MouseEnter:Connect(function()
		TweenService:Create(face, Theme.Motion.Hover, {BackgroundColor3 = Theme.lighten(current, 0.08)}):Play()
		if enabled then
			sheenGradient.Offset = Vector2.new(-1, 0)
			TweenService:Create(sheenGradient, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Offset = Vector2.new(1, 0)}):Play()
		end
	end)
	root.MouseLeave:Connect(function()
		press(false)
		TweenService:Create(face, Theme.Motion.Hover, {BackgroundColor3 = current}):Play()
	end)
	root.Activated:Connect(function()
		Sfx.ui(enabled and (props.Sound or "press") or "error")
		if props.OnClick then
			props.OnClick(enabled)
		end
	end)

	function api.setText(text: string)
		label.Text = text
	end
	function api.setColor(newColor: Color3)
		current = newColor
		face.BackgroundColor3 = newColor
		lip.BackgroundColor3 = Theme.darken(newColor, 0.32)
		outline.Color = Theme.darken(newColor, 0.62)
		local textColor = enabled and Kit.contrast(newColor) or UI.InkSoft
		label.TextColor3 = textColor
		labelStroke.Color = Theme.darken(newColor, 0.6)
		labelStroke.Enabled = textColor == UI.White
		gloss.BackgroundTransparency = enabled and 0.7 or 0.84
	end
	-- Deaktivierte Knoepfe bleiben klickbar, damit die Meldung zeigt, was fehlt
	function api.setEnabled(value: boolean)
		enabled = value
		api.setColor(value and color or UI.Disabled)
	end
	return api
end

-- Farbiger Klotz (Fenster, Dialoge, Leisten): Bodenschatten, dunkle Unterkante, Verlauf von hell
-- nach dunkel, helle Kante und Noppen auf der Oberseite wie bei einem Spielstein.
-- Rueckgabe: {Instance, Body, Palette, Studs = {UIScale}}
function Kit.brick(props: any): any
	local color: Color3 = props.Color or UI.Accent
	local pal = Kit.palette(color)
	local radius = props.Radius or 22
	local lipHeight = props.Lip or 7
	local z = props.ZIndex
	local edge = Theme.darken(color, 0.62)
	local holder = Kit.new("Frame", {
		Name = props.Name or "Brick", BackgroundTransparency = 1, Size = props.Size, Position = props.Position,
		AnchorPoint = props.AnchorPoint, LayoutOrder = props.LayoutOrder, ZIndex = z, Parent = props.Parent,
	})
	local shadow = Kit.new("Frame", {
		Name = "Shadow", BackgroundColor3 = UI.Ink, BackgroundTransparency = 0.62, Position = UDim2.fromOffset(0, lipHeight + 8),
		Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder,
	})
	Kit.corner(shadow, radius + 2)
	local lip = Kit.new("Frame", {
		Name = "Lip", BackgroundColor3 = pal.deep, Position = UDim2.fromOffset(0, lipHeight), Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder,
	})
	Kit.corner(lip, radius)
	Kit.stroke(lip, edge, 4)
	local body = Kit.new("Frame", {Name = "Body", BackgroundColor3 = UI.White, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder})
	Kit.corner(body, radius)
	Kit.new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, pal.light), ColorSequenceKeypoint.new(0.16, color), ColorSequenceKeypoint.new(1, pal.dark),
		}),
		Rotation = 90, Parent = body,
	})
	Kit.stroke(body, edge, 4)
	-- Muster: feine Punkte ueberall, Streifen in zwei Ecken (wie ein Sammelkarten-Rahmen)
	Kit.pattern(body, "Dots", {tile = 18, transparency = 0.92, radius = radius})
	Kit.pattern(body, "Stripes", {Size = UDim2.fromOffset(170, 110), Position = UDim2.fromOffset(6, 6), tile = 44, transparency = 0.78, radius = math.max(6, radius - 6), fade = {0, 1}, rotation = 35})
	Kit.pattern(body, "Stripes", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -6), Size = UDim2.fromOffset(170, 110), tile = 44, transparency = 0.78, radius = math.max(6, radius - 6), fade = {1, 0}, rotation = 35})
	local rim = Kit.new("Frame", {Name = "Rim", BackgroundTransparency = 1, Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), ZIndex = z, Parent = body})
	Kit.corner(rim, math.max(6, radius - 5))
	Kit.stroke(rim, Theme.lighten(color, 0.55), 2.5, 0.2)
	return {Instance = holder, Body = body, Lip = lip, Palette = pal, Studs = {}}
end

-- Muenze: Gold mit Stern (Signatur)
function Kit.coin(size: number, props: any?): Frame
	local merged: any = {BackgroundColor3 = UI.Coin, Size = UDim2.fromOffset(size, size)}
	for key, value in pairs(props or {}) do
		merged[key] = value
	end
	local coin = Kit.new("Frame", merged)
	Kit.round(coin)
	Kit.stroke(coin, UI.CoinDeep, math.max(1.5, size * 0.08))
	Kit.new("UIGradient", {
		Color = ColorSequence.new(rgb(255, 236, 150), rgb(255, 178, 30)), Rotation = 50, Parent = coin,
	})
	local inner = Kit.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.68, 0.68),
		BackgroundTransparency = 1, Parent = coin,
	})
	Kit.round(inner)
	Kit.stroke(inner, UI.CoinDeep, math.max(1, size * 0.045), 0.45)
	Kit.new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = Theme.Font.Display, Text = "★",
		TextColor3 = UI.CoinDeep, TextSize = size * 0.5, Parent = coin,
	})
	return coin
end

-- Fortschrittsbalken mit Glanz. Rueckgabe: {Instance, set(0..1)}
function Kit.bar(props: any): any
	local back = Kit.new("Frame", {
		BackgroundColor3 = props.Back or UI.Sunk, Size = props.Size, Position = props.Position,
		AnchorPoint = props.AnchorPoint, LayoutOrder = props.LayoutOrder, Parent = props.Parent,
	})
	Kit.round(back)
	Kit.stroke(back, UI.Ink, 2.5, 0.1)
	local fill = Kit.new("Frame", {BackgroundColor3 = props.Color or UI.Success, Size = UDim2.fromScale(0, 1), Parent = back})
	Kit.round(fill)
	Kit.pattern(fill, "Stripes", {tile = 22, transparency = 0.8, radius = 999})
	Kit.new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.45, rgb(250, 250, 250)), ColorSequenceKeypoint.new(1, rgb(206, 206, 206)),
		}),
		Rotation = 90, Parent = fill,
	})
	local shine = Kit.new("Frame", {
		BackgroundColor3 = UI.White, BackgroundTransparency = 0.6, Position = UDim2.new(0, 3, 0, 1), Size = UDim2.new(1, -6, 0.38, 0),
		Visible = false, Parent = fill,
	})
	Kit.round(shine)
	return {
		Instance = back,
		Fill = fill,
		set = function(value: number)
			fill.Size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
			shine.Visible = value > 0.04
		end,
	}
end

-- Kleines Etikett (Seltenheit, Status)
-- Mindestgroesse fuer Chips (Mengen, Preise, Boni muessen gut lesbar sein)
Kit.CHIP_MIN_TEXT = 15

function Kit.chip(props: any): TextLabel
	local color = props.Color or UI.Accent
	local textSize = math.max(props.TextSize or 15, Kit.CHIP_MIN_TEXT)
	local height = math.max(props.Height or 24, textSize + 9)
	local ink = Kit.chipInk(color)
	local chip = Kit.new("TextLabel", {
		Name = props.Name or "Chip", BackgroundColor3 = color, Text = props.Text or "", FontFace = Theme.Font.Title,
		TextSize = textSize, TextColor3 = ink, AutomaticSize = Enum.AutomaticSize.X,

		Size = UDim2.fromOffset(0, height), Position = props.Position, AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder, ZIndex = props.ZIndex, Parent = props.Parent,
	})
	Kit.corner(chip, 8)
	Kit.pad(chip, 0, 9, 0, 9)
	Kit.stroke(chip, Theme.darken(color, 0.55), 2)
	return chip
end

-- Responsive Skalierung -----------------------------------------------------------
-- Alle GUIs laufen ueber das zentrale System UI.Responsive (Geraeteerkennung, einheitlicher
-- Massstab, Fenster passen immer vollstaendig auf den Bildschirm).
local Responsive = require(script.Parent.Responsive)
Kit.Responsive = Responsive

-- opts siehe Responsive.bind (fit, fitSize, reserve, multiplier)
function Kit.scaled(frame: Instance, opts: any?): UIScale
	local scale = Kit.new("UIScale", {Parent = frame})
	table.insert(scales, scale)
	Responsive.userScale = Kit.userScale
	Responsive.bind(scale, frame, opts)
	return scale
end

function Kit.currentScale(): number
	Responsive.userScale = Kit.userScale
	return Responsive.scale()
end

function Kit.updateScale()
	Responsive.userScale = Kit.userScale
	Responsive.update()
end

-- 3D-Vorschauen -----------------------------------------------------------------------
local function viewport(props: any, petLighting: boolean?): (ViewportFrame, Camera)
	local frame = Kit.new("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = rgb(200, 200, 212), LightColor = rgb(255, 250, 236),
		LightDirection = Vector3.new(-0.5, -1, 0.7),
		Size = props.Size or UDim2.fromScale(1, 1), Position = props.Position, AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder, ZIndex = props.ZIndex, Parent = props.Parent,
	})
	local camera = Instance.new("Camera")
	camera.FieldOfView = 26
	camera.Parent = frame
	frame.CurrentCamera = camera
	-- Einheitlicher Icon-Stil (Kontur, Licht, Material): siehe UI.IconStyle / Shared.StyleGuide
	require(script.Parent.IconStyle).apply(frame, {outline = not petLighting})
	if petLighting then
		frame.Ambient = rgb(235, 237, 241)
		frame.LightColor = rgb(90, 86, 80)
		frame.LightDirection = Vector3.new(-0.4, -0.7, -1)
	end
	return frame, camera
end

-- Ente als 3D-Icon. props.silhouette zeigt nur den Umriss.
function Kit.duckView(duckId: string, props: any): ViewportFrame
	local frame, camera = viewport(props)
	local rig = DuckBuilder.build(duckId, {icon = true, shiny = props.shiny, mutations = props.mutations})
	DuckBuilder.place(rig, CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(props.yaw or -28), 0))
	if props.silhouette then
		DuckBuilder.silhouette(rig)
		frame.Ambient = Color3.new(0, 0, 0)
		frame.LightColor = Color3.new(0, 0, 0)
	end
	rig.model.Parent = frame
	local size: number = rig.size
	local center = Vector3.new(0, 2.4 * size, 0)
	camera.CFrame = CFrame.lookAt(center + Vector3.new(0, 3 * size, -17 * size), center)
	return frame
end

-- Pet als 3D-Icon. props.silhouette = nur Umriss (Pet-Index), props.yaw = Drehung.
-- Rueckgabe: ViewportFrame, Rig, Kamera (fuer animierte Vorschauen mit PetBuilder.pose)
function Kit.petView(petId: string, props: any): (ViewportFrame, any, Camera)
	local PetBuilder = require(Root.Build.PetBuilder)
	local frame, camera = viewport(props, true)
	local rig = PetBuilder.build(petId, {icon = true, scale = 1})
	local pose = PetBuilder.newPose()
	local lift = PetBuilder.pose(rig, pose, props.t or 0.35, 0, 0)
	PetBuilder.place(rig, CFrame.new(0, lift, 0) * CFrame.Angles(0, math.rad(props.yaw or -30), 0), pose)
	if props.silhouette then
		PetBuilder.silhouette(rig)
		frame.Ambient = Color3.new(0, 0, 0)
		frame.LightColor = Color3.new(0, 0, 0)
	end
	rig.model.Parent = frame
	local cf, size = rig.model:GetBoundingBox()
	local extent = math.max(size.X, size.Y, size.Z * 0.85)
	camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, extent * 0.32, -extent * (props.distance or 2.7)), cf.Position)
	rig.viewCenter = cf.Position
	rig.viewExtent = extent
	return frame, rig, camera
end

-- Ei als 3D-Icon
function Kit.eggView(def: any, props: any): ViewportFrame
	local frame, camera = viewport(props)
	local built = EggBuilder.build(def, {icon = true})
	built.model.Parent = frame
	camera.CFrame = CFrame.lookAt(Vector3.new(1.8, 3.2, -8.4), Vector3.new(0, 1.15, 0))
	return frame
end

-- Kloetzchen-Icon (siehe Icons-Modul)
function Kit.icon(kind: string, props: any): ViewportFrame
	local Icons = require(script.Parent.Icons)
	return Icons.view(kind, props)
end

function Kit.isTouch(): boolean
	return game:GetService("UserInputService").TouchEnabled
end

Kit.LocalPlayer = Players.LocalPlayer

return Kit
