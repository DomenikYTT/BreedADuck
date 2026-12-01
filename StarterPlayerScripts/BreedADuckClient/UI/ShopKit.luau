-- Gemeinsame Bausteine fuer Shop, VIP, Ducklings, Quests, Login und Candy-Event:
-- Waehrungs-Symbole, Preis-Zeilen, Belohnungs-Chips, 3D-Vorschauen und Animationen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local ShopData = require(Root.Shared.ShopData)
local Rewards = require(Root.Shared.Rewards)
local EggData = require(Root.Shared.EggData)
local Format = require(Root.Shared.Format)
local DecorBuilder = require(Root.Build.DecorBuilder)

local Kit = require(script.Parent.Kit)

local ShopKit = {}

local Theme = Kit.Theme
local UI = Theme.UI

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
ShopKit.rgb = rgb

-- Farbwelten der einzelnen Systeme
ShopKit.Colors = {
	shop = rgb(255, 176, 40), -- Gelb/Orange/Weiss
	shopDeep = rgb(230, 120, 20),
	vip = rgb(255, 196, 48), -- Gold/Violett/Schwarz
	vipViolet = rgb(124, 58, 220),
	vipBlack = rgb(22, 16, 34),
	ducklings = rgb(124, 70, 226), -- Violett/Gold
	ducklingsGold = rgb(255, 204, 70),
	quest = rgb(76, 190, 96), -- Gruen/Gelb
	questYellow = rgb(255, 214, 60),
	candy = rgb(255, 120, 190), -- Rosa/Lila/Hellblau
	candyLilac = rgb(176, 120, 255),
	candySky = rgb(120, 206, 255),
	pet = rgb(150, 200, 255), -- Pastell
}

-- Waehrungen -----------------------------------------------------------------------------
function ShopKit.currencyIcon(currency: string, size: number, props: any?): GuiObject
	local p = props or {}
	if currency == "coins" then
		return Kit.coin(size, {Position = p.Position, AnchorPoint = p.AnchorPoint, LayoutOrder = p.LayoutOrder, ZIndex = p.ZIndex, Parent = p.Parent})
	end
	if currency == "robux" then
		local badge = Kit.new("TextLabel", {
			BackgroundColor3 = rgb(40, 190, 90), Text = "R$", FontFace = Theme.Font.Display, TextSize = math.floor(size * 0.5), TextColor3 = UI.White,
			Size = UDim2.fromOffset(size, size), Position = p.Position, AnchorPoint = p.AnchorPoint, LayoutOrder = p.LayoutOrder, ZIndex = p.ZIndex, Parent = p.Parent,
		})
		Kit.corner(badge, math.floor(size * 0.3))
		return badge
	end
	local info = (ShopData.Currencies :: any)[currency]
	local icon = Kit.icon(info and info.icon or "star", {
		Size = UDim2.fromOffset(size, size), Position = p.Position, AnchorPoint = p.AnchorPoint, ZIndex = p.ZIndex, Parent = p.Parent,
	})
	icon.LayoutOrder = p.LayoutOrder or 0
	return icon
end

-- Symbol + Betrag in einer Zeile. Rueckgabe: Frame, Label
function ShopKit.amountRow(parent: Instance, currency: string, amount: number | string, props: any?): (Frame, TextLabel)
	local p = props or {}
	local height = p.Height or 30
	local row = Kit.frame({
		Name = p.Name or "Amount", Size = UDim2.fromOffset(0, height), AutomaticSize = Enum.AutomaticSize.X,
		Position = p.Position, AnchorPoint = p.AnchorPoint, LayoutOrder = p.LayoutOrder, ZIndex = p.ZIndex, Parent = parent,
	})
	Kit.list(row, true, p.Gap or 5, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	ShopKit.currencyIcon(currency, p.IconSize or height, {LayoutOrder = 1, ZIndex = p.ZIndex, Parent = row})
	local text = type(amount) == "number" and Format.commas(amount) or tostring(amount)
	local label = Kit.title({
		Text = text, TextSize = p.TextSize or 20, TextColor3 = p.TextColor3 or UI.Ink, FontFace = p.FontFace or Theme.Font.Display,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, height), LayoutOrder = 2, ZIndex = p.ZIndex, Parent = row,
	})
	if p.Stroke then
		Kit.stroke(label, p.Stroke, 2, 0.2)
	end
	return row, label
end

-- Zeitangaben: "2 T 18 h", "5:12:33" oder "4:59"
function ShopKit.time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 86400 then
		return string.format("%d T %d h", math.floor(s / 86400), math.floor(s / 3600) % 24)
	elseif s >= 3600 then
		return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor(s / 60) % 60, s % 60)
	end
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- 3D-Vorschauen ---------------------------------------------------------------------------
function ShopKit.modelView(model: Model, props: any): ViewportFrame
	local frame = Kit.new("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = rgb(200, 200, 212), LightColor = rgb(255, 250, 236), LightDirection = Vector3.new(-0.5, -1, 0.7),
		Size = props.Size or UDim2.fromScale(1, 1), Position = props.Position, AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder, ZIndex = props.ZIndex, Parent = props.Parent,
	})
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	camera.Parent = frame
	frame.CurrentCamera = camera
	model.Parent = frame
	local cf, size = model:GetBoundingBox()
	local radius = size.Magnitude / 2
	local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * (props.zoom or 1.05)
	local yaw = math.rad(props.yaw or -30)
	local dir = Vector3.new(math.sin(yaw), props.pitch or 0.42, -math.cos(yaw)).Unit
	camera.CFrame = CFrame.lookAt(cf.Position + dir * distance, cf.Position)
	-- Einheitlicher Icon-Stil; props.live = Teile bewegen sich im Viewport
	require(script.Parent.IconStyle).apply(frame, {live = props.live})
	return frame
end

function ShopKit.decorView(id: string, props: any): GuiObject
	local model = DecorBuilder.item(id)
	if not model then
		return Kit.icon("gift", props)
	end
	return ShopKit.modelView(model, props)
end

-- Belohnungs-Chips: Symbol + Text je Belohnungsteil
function ShopKit.rewardChips(parent: Instance, reward: any, props: any?): Frame
	local p = props or {}
	local height = p.Height or 28
	local row = Kit.frame({
		Name = "Rewards", Size = p.Size or UDim2.new(1, 0, 0, height), Position = p.Position, AnchorPoint = p.AnchorPoint,
		LayoutOrder = p.LayoutOrder, Parent = parent,
	})
	local list = Kit.list(row, not p.Vertical, p.Gap or 6, p.Align or Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	list.Wraps = p.Wrap == true
	for order, line in ipairs(Rewards.lines(reward)) do
		local chip = Kit.new("Frame", {
			BackgroundColor3 = p.ChipColor or UI.White, BackgroundTransparency = p.ChipTransparency or 0,
			Size = UDim2.fromOffset(0, height), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = row,
		})
		Kit.corner(chip, 9)
		Kit.stroke(chip, line.color, 1.5, 0.35)
		Kit.pad(chip, 0, 8, 0, 3)
		Kit.list(chip, true, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		local iconSize = height - 2
		if line.kind == "duck" then
			Kit.duckView(line.id, {Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 1, Parent = chip})
		elseif line.kind == "egg" then
			Kit.eggView(EggData.hatch(line.id), {Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 1, Parent = chip})
		elseif line.kind == "decor" then
			ShopKit.decorView(line.id, {Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 1, Parent = chip})
		elseif line.kind == "coins" then
			Kit.coin(iconSize - 6, {LayoutOrder = 1, Parent = chip})
		else
			Kit.icon(line.icon or "star", {Size = UDim2.fromOffset(iconSize, iconSize), Parent = chip}).LayoutOrder = 1
		end
		Kit.title({
			Text = line.text, TextSize = p.TextSize or 14, FontFace = Theme.Font.Bold, TextColor3 = p.TextColor3 or UI.Ink,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, height), LayoutOrder = 2, Parent = chip,
		})
	end
	return row
end

-- Farbverlauf ueber eine Flaeche
function ShopKit.gradient(target: Instance, colors: {Color3}, rotation: number?): UIGradient
	local points = {}
	for index, color in ipairs(colors) do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / math.max(1, #colors - 1), color))
	end
	return Kit.new("UIGradient", {Color = ColorSequence.new(points), Rotation = rotation or 90, Parent = target})
end

-- Laufender Glanz (z. B. goldener Text): verschiebt den Verlauf in einer Schleife
function ShopKit.shimmer(gradient: UIGradient, speed: number?)
	local rate = speed or 0.6
	task.spawn(function()
		while gradient.Parent do
			local t = (os.clock() * rate) % 2 - 1
			gradient.Offset = Vector2.new(t, 0)
			RunService.RenderStepped:Wait()
		end
	end)
end

-- Schwebende Funkel-Partikel in einer Flaeche
function ShopKit.sparkles(parent: GuiObject, colors: {Color3}, count: number, zIndex: number?)
	local layer = Kit.frame({Name = "Sparkles", Size = UDim2.fromScale(1, 1), ZIndex = zIndex, ClipsDescendants = true, Parent = parent})
	local rng = Random.new()
	local function launch(dot: Frame)
		if not dot.Parent then
			return
		end
		local x = rng:NextNumber(0.02, 0.98)
		dot.Position = UDim2.fromScale(x, 1.05)
		dot.BackgroundTransparency = 0.1
		dot.Rotation = rng:NextNumber(0, 90)
		local duration = rng:NextNumber(2.5, 5)
		local tween = TweenService:Create(dot, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(x + rng:NextNumber(-0.08, 0.08), rng:NextNumber(-0.05, 0.4)), BackgroundTransparency = 1, Rotation = dot.Rotation + 180,
		})
		tween.Completed:Once(function()
			launch(dot)
		end)
		tween:Play()
	end
	for index = 1, count do
		local size = rng:NextInteger(5, 10)
		local dot = Kit.new("Frame", {
			BackgroundColor3 = colors[(index - 1) % #colors + 1], BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size), ZIndex = zIndex, Parent = layer,
		})
		Kit.corner(dot, 2)
		task.delay(rng:NextNumber(0, 3), launch, dot)
	end
	return layer
end

-- Laesst die Kamera einer 3D-Vorschau um das Modell kreisen (dreht sich, solange sichtbar)
function ShopKit.spin(viewport: ViewportFrame, speed: number?)
	if not viewport:IsA("ViewportFrame") then
		return -- gerenderte Bild-Icons drehen sich nicht
	end
	local camera = viewport.CurrentCamera
	local model = viewport:FindFirstChildWhichIsA("Model")
	if not camera or not model then
		return
	end
	local cf = model:GetBoundingBox()
	local center = cf.Position
	local offset = camera.CFrame.Position - center
	local radius = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local height = offset.Y
	local start = math.atan2(offset.X, -offset.Z)
	task.spawn(function()
		while viewport.Parent do
			if viewport.Visible then
				local a = start + os.clock() * (speed or 0.8)
				camera.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(a) * radius, height, -math.cos(a) * radius), center)
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

-- Sanftes Wippen (Aufmerksamkeit, z. B. Shop-Knopf)
function ShopKit.bob(target: GuiObject, amount: number?, speed: number?)
	local scale = target:FindFirstChild("Bob") :: UIScale? or Kit.new("UIScale", {Name = "Bob", Parent = target})
	local phase = math.random() * math.pi
	task.spawn(function()
		while target.Parent do
			scale.Scale = 1 + math.sin(os.clock() * (speed or 3) + phase) * (amount or 0.04)
			RunService.RenderStepped:Wait()
		end
	end)
	return scale
end

-- Dunkle Sperre ueber einer Karte
function ShopKit.lock(parent: GuiObject, text: string, radius: number?): Frame
	local lock = Kit.new("Frame", {
		Name = "Lock", BackgroundColor3 = rgb(20, 18, 30), BackgroundTransparency = 0.38, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent,
	})
	Kit.corner(lock, radius or 16)
	Kit.outlined({
		Text = text, TextSize = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), ZIndex = 6, Parent = lock,
	}, 2)
	return lock
end

-- Schraeges Band in der Kartenecke ("Beliebt", "Bester Wert")
function ShopKit.ribbon(parent: GuiObject, text: string, color: Color3): TextLabel
	local ribbon = Kit.new("TextLabel", {
		Name = "Ribbon", BackgroundColor3 = color, Text = text, FontFace = Theme.Font.Display, TextSize = 13, TextColor3 = Kit.contrast(color),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -24, 0, 18), Size = UDim2.fromOffset(110, 22), Rotation = 35, ZIndex = 6, Parent = parent,
	})
	Kit.stroke(ribbon, Theme.darken(color, 0.35), 1.5, 0.2)
	return ribbon
end

-- Ueberschrift eines Bereichs mit Untertitel
function ShopKit.header(parent: Instance, title: string, subtitle: string?, color: Color3?): (TextLabel, TextLabel?)
	local heading = Kit.title({Name = "Heading", Text = title, TextSize = 24, FontFace = Theme.Font.Display, TextColor3 = color or UI.Ink, Size = UDim2.new(1, 0, 0, 30), Parent = parent})
	local sub = nil
	if subtitle then
		sub = Kit.text({Name = "Sub", Text = subtitle, TextSize = 15, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 20), Parent = parent})
	end
	return heading, sub
end

-- Konfetti in einer Flaeche (Kauf, Gewinn)
function ShopKit.confetti(parent: GuiObject, colors: {Color3}?, count: number?)
	local palette = colors or {rgb(255, 96, 150), rgb(255, 214, 60), rgb(110, 220, 120), rgb(80, 200, 255), rgb(176, 120, 255)}
	local rng = Random.new()
	for _ = 1, count or 40 do
		local piece = Kit.new("Frame", {
			BackgroundColor3 = palette[rng:NextInteger(1, #palette)], AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + rng:NextNumber(-0.05, 0.05), 0.45), Size = UDim2.fromOffset(rng:NextInteger(6, 11), rng:NextInteger(10, 16)),
			Rotation = rng:NextNumber(0, 360), ZIndex = 60, Parent = parent,
		})
		local target = UDim2.fromScale(0.5 + rng:NextNumber(-0.55, 0.55), rng:NextNumber(0.0, 1.1))
		local tween = TweenService:Create(piece, TweenInfo.new(rng:NextNumber(0.9, 1.6), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = target, Rotation = piece.Rotation + rng:NextNumber(-360, 360), BackgroundTransparency = 1,
		})
		tween.Completed:Once(function()
			piece:Destroy()
		end)
		tween:Play()
	end
end

return ShopKit
