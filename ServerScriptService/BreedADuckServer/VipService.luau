-- VIP-System: Namensschild (goldener Name, VIP-Tag, Titel), VIP-Attribut fuer den Chat-Tag,
-- Willkommensgeschenk, taegliches VIP-Geschenk und die VIP-Lounge am Marktplatz.
-- VIP-Status kommt ausschliesslich vom MonetizationService (Gamepass-Pruefung).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage.BreedADuck
local Shared = Root.Shared
local VipData = require(Shared.VipData)
local EggData = require(Shared.EggData)
local TitleData = require(Shared.TitleData)
local Formulas = require(Shared.Formulas)
local Theme = require(Shared.Theme)
local PartKit = require(Root.Build.PartKit)
local DecorBuilder = require(Root.Build.DecorBuilder)
local EggBuilder = require(Root.Build.EggBuilder)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)
local MonetizationService = require(script.Parent.MonetizationService)
local TitleService = require(script.Parent.TitleService)

local VipService = {}

local V = Vector3.new
local CF = CFrame.new
local C = VipData.Colors

local function isVip(session: any): boolean
	return Formulas.isVip(session.data)
end

-- Namensschild ueber dem Kopf ----------------------------------------------------------------
-- color2: zweite Farbe fuer einen Verlauf (Titel). Der Verlauf schimmert im Client (Tag "BreedTitleShimmer").
-- Der Verlauf sitzt auf dem Rahmen, der Text ist ein eigenes Kind: ein UIGradient auf einem
-- TextLabel wuerde auch die Schrift einfaerben (dann waere roter Text auf rotem Grund unsichtbar).
local function chip(parent: Instance, order: number, text: string, color: Color3, textColor: Color3, color2: Color3?)
	local frame = Instance.new("Frame")
	frame.Name = color2 and "TitleChip" or "Chip"
	frame.BackgroundColor3 = color2 and Color3.new(1, 1, 1) or color
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.Size = UDim2.fromOffset(0, 22)
	frame.LayoutOrder = order
	frame.BorderSizePixel = 0
	if color2 then
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color),
			ColorSequenceKeypoint.new(0.5, color2),
			ColorSequenceKeypoint.new(1, color),
		})
		gradient.Parent = frame
		CollectionService:AddTag(gradient, "BreedTitleShimmer")
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = frame
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = Theme.darken(color, 0.45)
	border.Thickness = 1.5
	border.Parent = frame

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.Text = text
	label.TextColor3 = textColor
	label.FontFace = Theme.Font.Display
	label.TextSize = 15
	label.Parent = frame
	if color2 then
		-- weisse Schrift mit dunklem Rand: auf jedem Verlauf gut lesbar
		local outline = Instance.new("UIStroke")
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		outline.Color = Theme.darken(color, 0.55)
		outline.Thickness = 1.4
		outline.Parent = label
	end
	frame.Parent = parent
	return frame
end

function VipService.refreshTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local session = Session.get(player)
	if not head or not session then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local old = head:FindFirstChild("BreedNameTag")
	if old then
		old:Destroy()
	end
	local vip = isVip(session)
	local gui = Instance.new("BillboardGui")
	gui.Name = "BreedNameTag"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(260, 64)
	gui.StudsOffset = V(0, 2.7, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = gui

	local titleId = session.data.title
	local title = type(titleId) == "string" and titleId ~= "" and session.data.titles[titleId] and TitleData.get(titleId) or nil
	local showVip = vip and not (title and title.id == "vip")
	if showVip or title then
		local row = Instance.new("Frame")
		row.Name = "Chips"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 22)
		row.LayoutOrder = 1
		local rowList = Instance.new("UIListLayout")
		rowList.FillDirection = Enum.FillDirection.Horizontal
		rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rowList.SortOrder = Enum.SortOrder.LayoutOrder
		rowList.Padding = UDim.new(0, 4)
		rowList.Parent = row
		if title then
			chip(row, 1, title.emoji .. " " .. title.name, title.color, Color3.new(1, 1, 1), title.color2)
		end
		if showVip then
			chip(row, 2, "💎 VIP", C.gold, C.black)
		end
		row.Parent = gui
	end

	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 30)
	name.LayoutOrder = 2
	name.Text = player.DisplayName
	name.FontFace = Theme.Font.Display
	name.TextSize = 24
	name.TextColor3 = Color3.new(1, 1, 1)
	-- Team-Titel faerben den Namen in ihren Farben, VIP in Gold
	local staff = title and title.staff
	local stroke = Instance.new("UIStroke")
	stroke.Color = staff and title.deep or (vip and Color3.fromRGB(110, 60, 0) or Color3.fromRGB(34, 36, 56))
	stroke.Thickness = 2
	stroke.Transparency = 0.15
	stroke.Parent = name
	if staff then
		local gradient = Instance.new("UIGradient")
		gradient.Color = TitleData.gradient(title)
		gradient.Rotation = 90
		gradient.Parent = name
	elseif vip then
		local gradient = Instance.new("UIGradient")
		gradient.Color = VipData.NameGradient
		gradient.Rotation = 90
		gradient.Parent = name
	end
	name.Parent = gui
	gui.Parent = head
end

local function applyVip(session: any)
	session.player:SetAttribute("VIP", isVip(session))
	VipService.refreshTag(session.player)
end

-- VIP-Lounge -----------------------------------------------------------------------------------
local lounge: Model? = nil

local function prompt(parent: Instance, objectText: string, actionText: string, action: string)
	local p = Instance.new("ProximityPrompt")
	p.ObjectText = objectText
	p.ActionText = actionText
	p.HoldDuration = 0
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p.Style = Enum.ProximityPromptStyle.Custom
	p:SetAttribute("Action", action)
	p.Parent = parent
	return p
end

local function buildLounge(): Model
	local model = Instance.new("Model")
	model.Name = "VipLounge"
	local center = VipData.LOUNGE_CENTER
	local half = VipData.LOUNGE_HALF
	local floorY = center.Y + 0.6
	local brick, tile, glow = PartKit.brick, PartKit.tile, PartKit.glow
	local metal = {material = "Metal", studs = "none"}

	-- Boden mit Goldrand
	PartKit.plate(model, V(half * 2, 0.6, half * 2), CF(center.X, center.Y + 0.3, center.Z), C.violetDeep, {collide = true})
	for _, side in ipairs({-1, 1}) do
		tile(model, V(half * 2, 0.08, 1.2), CF(center.X, floorY + 0.04, center.Z + side * (half - 0.6)), C.gold, metal)
		tile(model, V(1.2, 0.08, half * 2), CF(center.X + side * (half - 0.6), floorY + 0.04, center.Z), C.gold, metal)
	end
	-- Teppich vom Tor zum Brunnen
	tile(model, V(16, 0.08, 6), CF(center.X - half + 8, floorY + 0.05, center.Z), Color3.fromRGB(170, 30, 60))
	for _, side in ipairs({-1, 1}) do
		tile(model, V(16, 0.1, 0.5), CF(center.X - half + 8, floorY + 0.06, center.Z + side * 3), C.gold, metal)
	end

	-- Mauern: niedrige violette Mauer mit Goldkante, dazu goldene Pfosten und eine unsichtbare Sperre
	local gap = 4.5
	local walls = {
		{V(half * 2, 0, 1.2), V(0, 0, half)},
		{V(half * 2, 0, 1.2), V(0, 0, -half)},
		{V(1.2, 0, half * 2), V(half, 0, 0)},
		{V(1.2, 0, half - gap), V(-half, 0, (half + gap) / 2)},
		{V(1.2, 0, half - gap), V(-half, 0, -(half + gap) / 2)},
	}
	for _, wall in ipairs(walls) do
		local size, offset = wall[1], wall[2]
		local position = V(center.X + offset.X, floorY + 1, center.Z + offset.Z)
		brick(model, V(size.X, 2, size.Z), CF(position), C.violet, {collide = true, studs = "sides"})
		tile(model, V(size.X + 0.3, 0.4, size.Z + 0.3), CF(position + V(0, 1.2, 0)), C.gold, metal)
		local barrier = PartKit.base(V(size.X, 14, size.Z), C.gold)
		barrier.Name = "Barrier"
		barrier.Transparency = 1
		barrier.CanCollide = true
		barrier.CFrame = CF(position + V(0, 7, 0))
		barrier.Parent = model
	end
	for _, x in ipairs({-half, -half / 2, 0, half / 2, half}) do
		for _, z in ipairs({-half, half}) do
			tile(model, V(0.9, 5, 0.9), CF(center.X + x, floorY + 2.5, center.Z + z), C.gold, metal)
			glow(model, V(0.7, 0.7, 0.7), CF(center.X + x, floorY + 5.4, center.Z + z) * CFrame.Angles(math.rad(45), 0, math.rad(45)), C.goldLight)
		end
	end

	-- Tor mit Schild und goldenem Kraftfeld (nur VIPs gehen hindurch)
	local gateX = center.X - half
	for _, side in ipairs({-1, 1}) do
		brick(model, V(1.8, 10, 1.8), CF(gateX, floorY + 5, center.Z + side * (gap + 0.6)), C.gold, {collide = true, material = "Metal", studs = "none"})
		glow(model, V(1, 1, 1), CF(gateX, floorY + 10.6, center.Z + side * (gap + 0.6)) * CFrame.Angles(math.rad(45), 0, math.rad(45)), C.goldLight)
	end
	brick(model, V(1.8, 1.4, gap * 2 + 3), CF(gateX, floorY + 10.7, center.Z), C.gold, {collide = true, material = "Metal", studs = "none"})
	local sign = brick(model, V(0.5, 2.6, 9.5), CF(gateX - 0.4, floorY + 12.8, center.Z), C.black, {studs = "none"})
	sign.Name = "Sign"
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Left
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "👑 VIP-LOUNGE"
	label.FontFace = Theme.Font.Display
	label.TextScaled = true
	label.TextColor3 = C.gold
	local labelPad = Instance.new("UIPadding")
	labelPad.PaddingTop = UDim.new(0.12, 0)
	labelPad.PaddingBottom = UDim.new(0.12, 0)
	labelPad.Parent = label
	label.Parent = surface
	surface.Parent = sign

	local door = PartKit.base(V(0.6, 9.4, gap * 2 + 0.2), C.gold, "ForceField")
	door.Name = "VipDoor"
	door.CanCollide = true
	door.CFrame = CF(gateX, floorY + 4.7, center.Z)
	door.Parent = model
	prompt(door, "VIP-Lounge", "Nur für VIPs", "open:Vip")

	-- Ausstattung
	local fountain = DecorBuilder.item("goldfountain")
	if fountain then
		fountain:PivotTo(CF(center.X + 2, floorY, center.Z))
		fountain.Parent = model
	end
	for _, z in ipairs({-15, 15}) do
		local statue = DecorBuilder.item("goldstatue")
		if statue then
			statue:PivotTo(CF(center.X - 10, floorY, center.Z + z) * CFrame.Angles(0, math.rad(z > 0 and -90 or -90), 0))
			statue.Parent = model
		end
	end
	for _, x in ipairs({-half + 3, half - 3}) do
		for _, z in ipairs({-half + 3, half - 3}) do
			local lamp = DecorBuilder.item("starlamp")
			if lamp then
				lamp:PivotTo(CF(center.X + x, floorY, center.Z + z))
				lamp.Parent = model
			end
		end
	end

	-- Thron
	local throneX = center.X + half - 4
	brick(model, V(5, 2, 5), CF(throneX, floorY + 1, center.Z), C.violet, {collide = true})
	brick(model, V(1.2, 8, 5.4), CF(throneX + 2.6, floorY + 4, center.Z), C.violet, {collide = true})
	for _, side in ipairs({-1, 1}) do
		brick(model, V(4.4, 1.2, 1), CF(throneX, floorY + 2.6, center.Z + side * 2.7), C.gold, {material = "Metal", studs = "none"})
	end
	tile(model, V(1.3, 0.6, 5.6), CF(throneX + 2.6, floorY + 8.3, center.Z), C.gold, metal)
	for _, z in ipairs({-2, 0, 2}) do
		tile(model, V(1, 1.2, 0.8), CF(throneX + 2.6, floorY + 9.2, center.Z + z), C.gold, metal)
		glow(model, V(0.5, 0.5, 0.5), CF(throneX + 2.6, floorY + 10, center.Z + z), Color3.fromRGB(255, 70, 110))
	end

	-- Geschenk-Truhe (taegliches VIP-Geschenk) und VIP-Ei auf einem Sockel
	local chest = brick(model, V(3.2, 2.4, 3.2), CF(center.X + 10, floorY + 1.2, center.Z - 12), C.violet, {collide = true})
	brick(model, V(3.5, 0.7, 3.5), CF(center.X + 10, floorY + 2.75, center.Z - 12), Theme.lighten(C.violet, 0.15))
	tile(model, V(0.6, 3.2, 3.6), CF(center.X + 10, floorY + 1.6, center.Z - 12), C.gold, metal)
	tile(model, V(3.6, 3.2, 0.6), CF(center.X + 10, floorY + 1.6, center.Z - 12), C.gold, metal)
	prompt(chest, "VIP-Geschenk", "Täglich abholen", "open:Vip")
	local pedestal = PartKit.round(model, 2.4, 3.4, CF(center.X + 10, floorY + 1.2, center.Z + 12), C.gold, {collide = true, material = "Metal"})
	local egg = EggBuilder.build(EggData.hatch("pet_vip"), {scale = 1.4})
	egg.model:PivotTo(CF(center.X + 10, floorY + 2.4, center.Z + 12) * CFrame.Angles(0, math.rad(90), 0))
	egg.model.Parent = model
	prompt(pedestal, "VIP Egg", "Ansehen", "open:EggShop:pet_vip")

	-- Goldglitzer ueber der Lounge
	local sky = PartKit.base(V(half * 2, 1, half * 2), C.gold)
	sky.Name = "Sparkles"
	sky.Transparency = 1
	sky.CFrame = CF(center.X, floorY + 14, center.Z)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = Theme.Star.Texture
	emitter.Color = ColorSequence.new(C.goldLight, C.gold)
	emitter.LightEmission = 0.8
	emitter.Rate = 10
	emitter.Lifetime = NumberRange.new(2.5, 4)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 0)})
	emitter.Parent = sky
	sky.Parent = model

	model.WorldPivot = CF(center)
	return model
end

-- Nicht-VIPs, die in der Lounge stehen (z. B. hineingesprungen), vor das Tor setzen
local warned: {[Player]: number} = {}
local function guardLounge()
	local center = VipData.LOUNGE_CENTER
	local outside = CFrame.lookAt(V(center.X - VipData.LOUNGE_HALF - 5, center.Y + 3, center.Z), V(center.X - 60, center.Y + 3, center.Z))
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rootPart and VipData.inLounge(rootPart.Position) then
			local session = Session.get(player)
			if not session or not isVip(session) then
				character:PivotTo(outside)
				if session and os.clock() - (warned[player] or 0) > 4 then
					warned[player] = os.clock()
					Session.notify(session, "Die VIP-Lounge ist nur für VIPs.", "info")
				end
			end
		end
	end
end

function VipService.init()
	local hub = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Hub")
	lounge = hub and hub:FindFirstChild("VipLounge") or nil
	if not lounge then
		lounge = buildLounge()
		;(lounge :: Model).Parent = hub or workspace
	end

	MonetizationService.onPassChanged(function(session: any, key: string, owned: boolean, fromPurchase: boolean)
		if key ~= VipData.PASS then
			return
		end
		applyVip(session)
		if owned and not session.data.vip.welcome then
			session.data.vip.welcome = true
			Session.touch(session, "vip")
			CurrencyService.grant(session, VipData.Welcome, "vipWelcome")
		end
		if owned and fromPurchase then
			Session.broadcast(session.player.DisplayName .. " ist jetzt VIP! 👑", "gold")
		end
	end)
	CurrencyService.onTitle = function(session: any)
		TitleService.refresh(session)
	end
	TitleService.onChanged = function(session: any)
		VipService.refreshTag(session.player)
	end
	GameService.on("sessionStart", function(session: any)
		task.defer(applyVip, session)
	end)

	Actions.register("ClaimVipDaily", function(session: any)
		if not isVip(session) then
			return Actions.result(false, "Das tägliche VIP-Geschenk gibt es nur für VIPs.")
		end
		local day = Formulas.dailyDay(os.time())
		local vip = session.data.vip
		if (vip.lastDaily or 0) >= day then
			return Actions.result(false, "Dein VIP-Geschenk für heute hast du schon abgeholt.")
		end
		vip.lastDaily = day
		Session.touch(session, "vip")
		CurrencyService.grant(session, VipData.Daily, "vipDaily")
		return Actions.result(true)
	end)

	Actions.register("VipTeleport", function(session: any)
		if not isVip(session) then
			return Actions.result(false, "Die VIP-Lounge ist nur für VIPs.")
		end
		local character = session.player.Character
		if not character then
			return Actions.result(false)
		end
		local center = VipData.LOUNGE_CENTER
		character:PivotTo(CFrame.lookAt(center + V(-12, 4, 0), center + V(10, 4, 0)))
		return Actions.result(true)
	end)

	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			character:WaitForChild("Head", 10)
			task.wait(0.2)
			VipService.refreshTag(player)
		end)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		warned[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			guardLounge()
		end
	end)
end

return VipService
