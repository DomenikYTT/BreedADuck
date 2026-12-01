-- Pet Eggs knacken: Das Ei erscheint gross in der Mitte, goldene Barren tauchen darauf auf.
-- Jeder Treffer (Klick oder Tippen) laesst Gold spritzen, das Ei wackeln und Risse wachsen.
-- Die Treffer zaehlt der Server (PetService): erst nach dem letzten noetigen Treffer verraet er
-- das Pet. Danach folgt die Enthuellung mit Effekten je nach Seltenheit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PetData = require(Root.Shared.PetData)
local PetEggData = require(Root.Shared.PetEggData)
local Rarities = require(Root.Shared.Rarities)
local EventData = require(Root.Shared.EventData)
local Formulas = require(Root.Shared.Formulas)
local EggBuilder = require(Root.Build.EggBuilder)
local PetBuilder = require(Root.Build.PetBuilder)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)
local UIFolder = script.Parent.Parent:WaitForChild("UI")
local Kit = require(UIFolder:WaitForChild("Kit"))
local ShopKit = require(UIFolder:WaitForChild("ShopKit"))

local Motion = require(script.HatchMotion)
local PetCrack = {}

local LocalPlayer = Players.LocalPlayer
local Theme = Kit.Theme
local UI = Theme.UI
local rgb = Color3.fromRGB

local GOLD = rgb(255, 200, 40)
local GOLD_DARK = rgb(176, 112, 8)
local GOLD_LIGHT = rgb(255, 240, 150)
local TAP_COOLDOWN = 0.085

local gui: ScreenGui? = nil
local busy = false
local shake = 0 -- Kamera-Wackeln (klingt ab)

local function tween(instance: Instance, info: any, goal: any): Tween
	local t = TweenService:Create(instance, typeof(info) == "number" and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) or info, goal)
	t:Play()
	return t
end

-- Welt-Kamera wackelt leicht mit (nach dem normalen Kamera-Update)
RunService:BindToRenderStep("BreedPetCrackShake", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	if shake > 0.001 then
		local camera = workspace.CurrentCamera
		local r = Random.new()
		camera.CFrame *= CFrame.Angles(r:NextNumber(-1, 1) * shake * 0.02, r:NextNumber(-1, 1) * shake * 0.02, r:NextNumber(-1, 1) * shake * 0.01)
		shake = math.max(0, shake - dt * 4)
	end
end)

local function getGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "BreedADuckCrack"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 60
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	return screen
end

-- Strahlenkranz hinter dem Ei (dreht sich langsam)
local function makeRays(parent: Instance, color: Color3, count: number, length: number): Frame
	local holder = Kit.new("Frame", {
		Name = "Rays", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0), Parent = parent,
	})
	-- Jeder Balken geht durch die Mitte (GUI-Elemente drehen sich um ihren Mittelpunkt)
	-- und ergibt zwei gegenueberliegende Strahlen, die nach aussen auslaufen.
	local bars = math.max(2, math.floor(count / 2))
	for i = 1, bars do
		local ray = Kit.new("Frame", {
			BackgroundColor3 = color, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(i % 2 == 0 and 76 or 48, length * 2), Rotation = (i - 1) * (180 / bars), Parent = holder,
		})
		Kit.new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.86), NumberSequenceKeypoint.new(0.5, 0.78),
				NumberSequenceKeypoint.new(0.6, 0.86), NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = ray,
		})
	end
	return holder
end

-- Goldbarren als Knopf (gross genug fuer Finger)
local function makeBar(parent: Instance, position: UDim2): (TextButton, UIScale)
	local button = Kit.new("TextButton", {
		Name = "GoldBar", AutoButtonColor = false, BackgroundTransparency = 1, Text = "", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position, Size = UDim2.fromOffset(104, 62), ZIndex = 20, Parent = parent,
	})
	local scale = Kit.new("UIScale", {Scale = 0, Parent = button})
	local lip = Kit.new("Frame", {BackgroundColor3 = GOLD_DARK, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 1, -8), ZIndex = 20, Parent = button})
	Kit.corner(lip, 10)
	local face = Kit.new("Frame", {BackgroundColor3 = GOLD, Size = UDim2.new(1, 0, 1, -8), ZIndex = 21, ClipsDescendants = true, Parent = button})
	Kit.corner(face, 10)
	Kit.new("UIGradient", {Color = ColorSequence.new(GOLD_LIGHT, rgb(255, 176, 20)), Rotation = 90, Parent = face})
	Kit.new("UIStroke", {Color = rgb(150, 92, 0), Thickness = 2.5, Parent = face})
	local bevel = Kit.new("Frame", {BackgroundColor3 = rgb(255, 250, 210), BackgroundTransparency = 0.35, Position = UDim2.new(0.12, 0, 0, 5), Size = UDim2.new(0.76, 0, 0, 10), ZIndex = 22, Parent = face})
	Kit.corner(bevel, 5)
	local shine = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 0.25, Position = UDim2.new(-0.4, 0, -0.2, 0), Size = UDim2.new(0, 16, 1.4, 0), Rotation = 20, ZIndex = 23, Parent = face})
	task.spawn(function()
		while button.Parent do
			shine.Position = UDim2.new(-0.4, 0, -0.2, 0)
			tween(shine, TweenInfo.new(0.6, Enum.EasingStyle.Sine), {Position = UDim2.new(1.2, 0, -0.2, 0)})
			task.wait(1.3)
		end
	end)
	Kit.new("TextLabel", {
		BackgroundTransparency = 1, Text = "✦", TextColor3 = UI.White, TextSize = 22, FontFace = Theme.Font.Display,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(24, 24), ZIndex = 24, Parent = button,
	})
	tween(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
	return button, scale
end

-- Goldspritzer an einer Bildschirmstelle
local function burst(parent: Instance, position: UDim2, colors: {Color3}, count: number, spread: number)
	local rng = Random.new()
	for _ = 1, count do
		local size = rng:NextInteger(6, 13)
		local piece = Kit.new("Frame", {
			BackgroundColor3 = colors[rng:NextInteger(1, #colors)], BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position, Size = UDim2.fromOffset(size, size), Rotation = rng:NextNumber(0, 360), ZIndex = 30, Parent = parent,
		})
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(spread * 0.4, spread)
		local target = position + UDim2.fromOffset(math.cos(angle) * distance, math.sin(angle) * distance - rng:NextNumber(10, 40))
		local t = tween(piece, TweenInfo.new(rng:NextNumber(0.45, 0.8), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = target, Rotation = piece.Rotation + rng:NextNumber(-200, 200), BackgroundTransparency = 1, Size = UDim2.fromOffset(2, 2),
		})
		t.Completed:Once(function()
			piece:Destroy()
		end)
	end
end

local function floatText(parent: Instance, position: UDim2, text: string, color: Color3)
	local label = Kit.outlined({
		Text = text, TextSize = 30, TextColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = position,
		Size = UDim2.fromOffset(160, 40), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 31, Parent = parent,
	}, 3)
	local t = tween(label, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = position - UDim2.fromOffset(0, 60), TextTransparency = 1})
	t.Completed:Once(function()
		label:Destroy()
	end)
end

-- Groesse eines Elements kurz anstossen
local function punch(scale: UIScale, amount: number)
	scale.Scale = 1 + amount
	tween(scale, TweenInfo.new(0.35, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1})
end

-- Enthuellung -------------------------------------------------------------------------------
local function reveal(state: any, response: any)
	local pet = PetData.get(response.pet)
	if not pet then
		return
	end
	-- Lotti im Pet-Laden freut sich mit (wenn man in der Naehe knackt)
	task.delay(1.2, function()
		pcall(function()
			require(script.Parent.NpcSystem).react("pet")
		end)
	end)
	local rarity = Rarities.get(pet.rarity)
	local tier = Rarities.index(pet.rarity)
	local overlay = state.overlay
	state.revealing = true

	-- The plinth unlocks before the last fracture travels through the shell.
	local opened = os.clock()
	local eggPivot = state.egg.model:GetPivot()
	local pieces = {}
	for _,part in state.egg.model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local localCF = eggPivot:ToObjectSpace(part.CFrame)
			local angle = math.atan2(-localCF.Z,localCF.X)
			local sector = math.floor(angle/(math.pi/3)+0.5)%6
			table.insert(pieces,{part=part,cf=localCF,curve="Shell_"..sector,alpha=part.Transparency})
		end
	end
	state.title.Visible = false
	Sfx.play("crack",0.84,0.8)
	local shellShown = false
	local eruption
	eruption = RunService.RenderStepped:Connect(function()
		if not overlay.Parent then eruption:Disconnect() return end
		local f = 52+(os.clock()-opened)*30
		Motion.pose(state.stage.iris, f)
		if f >= 58 and not shellShown then
			shellShown = true
			for _,panel in state.stage.shell do panel.Parent=state.viewport end
			Sfx.play("hatch",1.05,0.85)
		end
		if shellShown then Motion.pose(state.stage.shell,f) end
		local fade=math.clamp((f-63)/11,0,1)
		for _,piece in pieces do
			piece.part.CFrame = eggPivot * Motion.sample(piece.curve,f) * piece.cf
			piece.part.Transparency = piece.alpha+(1-piece.alpha)*fade
		end
		if f >= 73 then
			for _,panel in state.stage.shell do
				for _,p in panel:GetChildren() do p.Transparency = math.clamp((f-73)/11,0,1) end
			end
		end
		if f>=84 then
			eruption:Disconnect()
			state.egg.model:Destroy()
			for _,panel in state.stage.shell do panel:Destroy() end
		end
	end)
	table.insert(state.connections,eruption)
	for _, child in ipairs(state.barLayer:GetChildren()) do
		child:Destroy()
	end
	state.hint.Visible = false
	state.progressHolder.Visible = false
	state.cancel.Instance.Visible = false
	burst(overlay, UDim2.fromScale(0.5, 0.45), {GOLD, GOLD_LIGHT, rarity.color, UI.White}, 18, 200)
	task.wait(0.31)
	if not overlay.Parent then return end

	-- Strahlen in der Seltenheitsfarbe
	state.rays:Destroy()
	local rays = makeRays(state.center, rarity.color, tier >= 5 and 20 or 14, 900)
	state.rays = rays
	local raysScale = Kit.new("UIScale", {Scale = 0.2, Parent = rays})
	tween(raysScale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
	local secondRays = nil
	if tier >= 5 then
		secondRays = makeRays(state.center, tier >= 7 and rgb(120, 255, 230) or UI.White, 10, 700)
		secondRays.Rotation = 9
	end
	local gradient: UIGradient? = nil

	-- Pet erscheint und dreht sich
	local rig = PetBuilder.build(pet.id, {icon = true})
	rig.model.Parent = state.viewport
	local pose = PetBuilder.newPose()
	local portraitAngle = CFrame.Angles(0, math.rad(-22), 0)
	PetBuilder.place(rig, portraitAngle, pose)
	local cf, size = rig.model:GetBoundingBox()
	local extent = math.max(size.X, size.Y, size.Z * 0.85)
	local camera = state.camera
	local center = cf.Position
	tween(state.viewport,0.35,{Position=UDim2.fromOffset(350,320)})
	local startTime = os.clock()
	local finalDistance = math.max(size.X,size.Y)*0.66/math.tan(math.rad(camera.FieldOfView/2))+size.Z*0.5
	state.viewport.Ambient = Color3.fromRGB(235, 237, 241)
	state.viewport.LightColor = Color3.fromRGB(90, 86, 80)
	state.viewport.LightDirection = Vector3.new(-0.4, -0.7, -1)
	local connection
	connection = RunService.RenderStepped:Connect(function()
		if not rig.model.Parent then
			connection:Disconnect()
			return
		end
		local t = os.clock() - startTime
		local frame = 52+(os.clock()-opened)*30
		local poseCF, appearance = Motion.sample("Pet_motion",frame)
		local lift = PetBuilder.pose(rig, pose, t, 0, 0)
		local settle = math.clamp((frame-96)/18,0,1)
		local foot = poseCF.Position*(extent*0.4)+Vector3.new(0,lift,0)
		PetBuilder.place(rig,CFrame.new(foot)*poseCF.Rotation*CFrame.Angles(0,math.rad(-22)+settle*math.sin(t*0.8)*0.16,0),pose)
		local distance = finalDistance/math.max(0.52,appearance)
		camera.CFrame = CFrame.lookAt(center+Vector3.new(extent*0.1*(1-settle),extent*0.3,-distance),center)
		rays.Rotation = (t*(tier>=5 and 15 or 10))%360
		if secondRays then secondRays.Rotation = 9-t*12 end
		if gradient then
			gradient.Rotation = (t * 120) % 360
		end
	end)
	state.connections = state.connections or {}
	table.insert(state.connections, connection)

	task.wait(0.66)
	if not overlay.Parent then return end
	-- Texte
	local info = Kit.frame({Name = "Info", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -230), Size = UDim2.fromOffset(620, 220), ZIndex = 40, Parent = state.holder})
	local banner = Kit.outlined({
		Text = string.upper(rarity.label) .. "!", TextSize = tier >= 5 and 54 or 40, TextColor3 = rarity.color,
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 60), ZIndex = 41, Parent = info,
	}, 4)
	if tier >= 7 then
		banner.TextColor3 = UI.White
		gradient = Kit.new("UIGradient", {Color = Rarities.SecretGradient, Parent = banner})
	end
	local bannerScale = Kit.new("UIScale", {Scale = 1.22, Parent = banner})
	tween(bannerScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
	local name = Kit.outlined({
		Text = pet.name, TextSize = 36, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 42), ZIndex = 41, Parent = info,
	}, 3)
	name.TextTransparency = 1
	tween(name, 0.4, {TextTransparency = 0})
	local chips = Kit.frame({Position = UDim2.fromOffset(0, 106), Size = UDim2.new(1, 0, 0, 30), ZIndex = 41, Parent = info})
	Kit.list(chips, true, 8, Enum.HorizontalAlignment.Center)
	local bonusInfo = (PetData.Bonuses :: any)[pet.bonus.kind]
	Kit.chip({Text = PetData.bonusText(pet, true), Color = bonusInfo.color, TextSize = 16, Height = 30, LayoutOrder = 1, ZIndex = 42, Parent = chips})
	if response.isNew then
		local new = Kit.chip({Text = "NEU!", Color = rgb(255, 70, 110), TextSize = 16, Height = 30, LayoutOrder = 0, ZIndex = 42, Parent = chips})
		local newScale = Kit.new("UIScale", {Parent = new})
		task.spawn(function()
			while new.Parent do
				tween(newScale, TweenInfo.new(0.4, Enum.EasingStyle.Sine), {Scale = 1.12})
				task.wait(0.4)
				tween(newScale, TweenInfo.new(0.4, Enum.EasingStyle.Sine), {Scale = 1})
				task.wait(0.4)
			end
		end)
	end
	if response.equipped then
		Kit.chip({Text = "✓ Ausgerüstet", Color = UI.Success, TextSize = 16, Height = 30, LayoutOrder = 2, ZIndex = 42, Parent = chips})
	end

	-- Jubel je nach Seltenheit
	Sfx.play(tier >= 5 and "rare" or "chime", tier >= 6 and 0.9 or 1.05, 1)
	ShopKit.confetti(overlay, {rarity.color, GOLD, UI.White, rarity.dark}, 20 + tier * 10)
	if tier >= 5 then
		task.delay(0.25, function()
			ShopKit.confetti(overlay, {rarity.color, GOLD_LIGHT, UI.White}, 50)
			shake = 1.2
		end)
	end

	-- Knoepfe
	local buttons = Kit.frame({Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 58), ZIndex = 41, Parent = info})
	Kit.list(buttons, true, 14, Enum.HorizontalAlignment.Center)
	local left = Store.data and Store.data.petEggs and (Store.data.petEggs[state.eggId] or 0) or 0
	Kit.button({
		Name = "Continue", Text = "Super!", Color = UI.Success, TextSize = 22, Size = UDim2.fromOffset(200, 56), LayoutOrder = 1, ZIndex = 42, Parent = buttons,
		OnClick = function()
			PetCrack.close(state)
		end,
	})
	if left > 0 then
		Kit.button({
			Name = "Again", Text = "Nächstes öffnen (x" .. left .. ")", Color = rgb(255, 170, 40), TextSize = 20, Size = UDim2.fromOffset(260, 56), LayoutOrder = 2, ZIndex = 42, Parent = buttons,
			OnClick = function()
				local eggId = state.eggId
				local returnTo = state.returnTo
				PetCrack.close(state, true)
				task.delay(0.15, function()
					PetCrack.open(eggId, returnTo)
				end)
			end,
		})
	end
end

-- Oberflaeche aufbauen ------------------------------------------------------------------------
local function build(eggId: string, ticket: string, need: number, returnTo: string?): any
	local egg = PetEggData.get(eggId)
	local tierInfo = Rarities.get(egg.tier or "Common")
	local screen = getGui()
	screen:ClearAllChildren()
	screen.Enabled = true
	local overlay = Kit.new("Frame", {Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = screen})
	local dim = Kit.new("TextButton", {
		Name = "Dim", AutoButtonColor = false, Text = "", BackgroundColor3 = rgb(12, 10, 26), BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), Parent = overlay,
	})
	tween(dim, 0.35, {BackgroundTransparency = 0.06})
	local vignette = Kit.new("Frame", {BackgroundColor3 = tierInfo.color, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = overlay})
	Kit.new("UIGradient", {
		Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.55)}),
		Parent = vignette,
	})
	tween(vignette, 0.5, {BackgroundTransparency = 0.2})
	local center = Kit.frame({Name = "Center", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(0, 0), Parent = overlay})
	local rays = makeRays(center, egg.glow or tierInfo.color, 8, 520)

	local holder = Kit.frame({Name = "Holder", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 760), Parent = overlay})
	Kit.scaled(holder)
	local holderScale = Kit.new("UIScale", {Scale = 0.6, Parent = Kit.frame({Size = UDim2.fromScale(1, 1), Parent = holder})})
	local inner = holderScale.Parent :: Frame
	tween(holderScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})

	local title = Kit.outlined({
		Text = require(Root.Shared.DisplayText).t(egg.nameKey), TextSize = 40, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 46), ZIndex = 5, Parent = inner,
	}, 4)
	local hint = Kit.outlined({
		Text = "Tippe auf die Goldbarren, um das Ei zu knacken!", TextSize = 22, TextColor3 = GOLD_LIGHT,
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 28), ZIndex = 5, Parent = inner,
	}, 3)
	local viewport = Kit.new("ViewportFrame", {
		Name = "Egg", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 370),
		Size = UDim2.fromOffset(470, 470), Ambient = rgb(200, 200, 212), LightColor = rgb(255, 250, 236),
		LightDirection = Vector3.new(-0.5, -1, 0.7), ZIndex = 4, Parent = inner,
	})
	local camera = Instance.new("Camera")
	camera.FieldOfView = 28
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local stage = Motion.stage(viewport, egg)
	local built = EggBuilder.build(egg, {cracks = true, icon = true})
	built.model.Parent = viewport
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 1.9, -7.2), Vector3.new(0, 1.15, 0))
	local barLayer = Kit.frame({Name = "Bars", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 370), Size = UDim2.fromOffset(380, 400), ZIndex = 20, Parent = inner})

	local progressHolder = Kit.frame({Name = "Progress", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(350, 612), Size = UDim2.fromOffset(420, 70), ZIndex = 5, Parent = inner})
	local progress = Kit.bar({Size = UDim2.new(1, 0, 0, 22), Color = GOLD, Back = rgb(60, 50, 80), Parent = progressHolder})
	progress.set(0)
	local progressText = Kit.outlined({
		Text = "0 / " .. need, TextSize = 22, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 30), ZIndex = 6, Parent = progressHolder,
	}, 3)

	local state: any = {
		eggId = eggId, ticket = ticket, need = need, hits = 0, overlay = overlay, center = center, rays = rays,
		holder = inner, viewport = viewport, camera = camera, stage = stage, egg = built, barLayer = barLayer, hint = hint,
		progress = progress, progressText = progressText, progressHolder = progressHolder, title = title,
		lastTap = 0, done = false, returnTo = returnTo, connections = {}, crackStage = 0,
	}
	state.cancel = Kit.button({
		Name = "Cancel", Text = "✕", Color = rgb(90, 80, 120), TextSize = 26, Size = UDim2.fromOffset(58, 58),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), ZIndex = 45, Parent = overlay,
		OnClick = function()
			if not state.done then
				Store.call("CancelCrack", ticket)
				PetCrack.close(state)
			end
		end,
	})

	-- Ei schwebt und dreht sich leicht; Strahlen drehen sich
	local t0 = os.clock()
	local impactTime = -10
	local strength = 1
	state.setWobble = function(amount)
		impactTime, strength = os.clock(), amount
	end
	table.insert(state.connections, RunService.RenderStepped:Connect(function(dt)
		if state.revealing then return end
		local t = os.clock()-t0
		local entryFrame = math.min(21,1+t*30)
		if entryFrame<21 or not state.stageRest then
			Motion.pose(stage.iris,entryFrame)
			state.stageRest = entryFrame>=21
		end
		local frame=entryFrame
		if t>0.68 then frame=21+(t*13)%15 end
		local impact=(os.clock()-impactTime)*30
		if impact<15 then frame=36+impact end
		local cf=Motion.sample("Egg_motion",frame)
		local sway=CFrame.Angles(0,math.sin(t*0.9)*0.16,0)
		built.model:PivotTo(sway*cf)
		local push=impact<15 and math.sin(impact/15*math.pi)*strength*0.22 or 0
		camera.CFrame=CFrame.lookAt(Vector3.new(0,2.05,-7.8+push),Vector3.new(0,1.10,0))
		rays.Rotation=(rays.Rotation+dt*(6+state.hits/state.need*12))%360
	end))

	-- Goldbarren: einer nach dem anderen an neuer Stelle
	local rng = Random.new()
	local function spawnBar()
		if state.done or not overlay.Parent then
			return
		end
		local x = rng:NextNumber(0.18, 0.82)
		local y = rng:NextNumber(0.22, 0.85)
		local bar, scale = makeBar(barLayer, UDim2.fromScale(x, y))
		local bobStart = os.clock()
		local bobConnection = RunService.RenderStepped:Connect(function()
			if bar.Parent then
				bar.Rotation = math.sin((os.clock() - bobStart) * 5) * 6
			end
		end)
		bar.Destroying:Once(function()
			bobConnection:Disconnect()
		end)
		bar.Activated:Connect(function()
			local now = os.clock()
			if state.done or now - state.lastTap < TAP_COOLDOWN or bar:GetAttribute("Hit") then
				return
			end
			state.lastTap = now
			bar:SetAttribute("Hit", true)
			local position = UDim2.fromOffset(bar.AbsolutePosition.X + bar.AbsoluteSize.X / 2 - overlay.AbsolutePosition.X,
				bar.AbsolutePosition.Y + bar.AbsoluteSize.Y / 2 - overlay.AbsolutePosition.Y)
			burst(overlay, position, {GOLD, GOLD_LIGHT, rgb(255, 170, 30), UI.White}, 14, 110)
			floatText(overlay, position, "+1", GOLD_LIGHT)
			Sfx.play("jingle", 0.85 + (state.hits / state.need) * 0.7, 0.9)
			Sfx.play("tok", 1.2, 0.6)
			state.setWobble(1)
			shake = math.max(shake, 0.35)
			tween(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Scale = 0}).Completed:Once(function()
				bar:Destroy()
			end)
			task.delay(0.12, spawnBar)
			task.spawn(function()
				local response = Store.call("CrackHit", state.ticket)
				if not overlay.Parent or state.done then
					return
				end
				if not response or not response.ok then
					PetCrack.close(state)
					return
				end
				if not response.ignored then
					state.hits = response.hits or state.hits
				end
				progress.set(state.hits / state.need)
				progressText.Text = state.hits .. " / " .. state.need
				local stage = math.floor(state.hits / state.need * (#built.cracks + 1))
				if stage > state.crackStage and stage <= #built.cracks then
					state.crackStage = stage
					EggBuilder.setCracks(built, stage)
					Sfx.play("crack", 1 + stage * 0.08, 1)
					state.setWobble(2)
					shake = math.max(shake, 0.8)
				end
				if response.done then
					state.done = true
					reveal(state, response)
				end
			end)
		end)
	end
	spawnBar()
	return state
end

-- Oeffentliche API ----------------------------------------------------------------------------
-- Ein Pet Egg aus dem Inventar knacken. returnTo = Fenster, das danach wieder aufgeht.
function PetCrack.open(eggId: string, returnTo: string?)
	if busy then
		return
	end
	busy = true
	local response = Store.call("OpenPetEgg", eggId)
	if not response or not response.ok then
		busy = false
		return
	end
	local Panels = require(UIFolder:WaitForChild("Panels"))
	Panels.close()
	Sfx.play("sparkle", 1, 1)
	local ok, err = pcall(build, eggId, response.ticket, response.need, returnTo)
	if not ok then
		warn("[PetCrack] " .. tostring(err))
		Store.call("CancelCrack", response.ticket)
		busy = false
	end
end

-- Kaufen und sofort knacken
local quietUntil = 0
function PetCrack.buyAndOpen(eggId: string, returnTo: string?)
	if busy then
		return
	end
	quietUntil = os.clock() + 3
	local response = Store.call("BuyPetEgg", eggId, 1)
	if response and response.ok then
		PetCrack.open(eggId, returnTo)
	else
		quietUntil = 0
	end
end

function PetCrack.isBusy(): boolean
	return busy
end

-- Kauf-Hinweis ("liegt im Pet-Inventar") unterdruecken, wenn das Ei gleich geknackt wird
function PetCrack.silentBuy(): boolean
	return busy or os.clock() < quietUntil
end

function PetCrack.close(state: any, keepBusy: boolean?)
	for _, connection in ipairs(state.connections or {}) do
		connection:Disconnect()
	end
	state.connections = {}
	local screen = gui
	if screen then
		local overlay = state.overlay
		tween(overlay.Dim, 0.25, {BackgroundTransparency = 1})
		for _, child in ipairs(overlay:GetDescendants()) do
			if child:IsA("UIScale") then
				tween(child, 0.2, {Scale = 0})
			end
		end
		task.delay(0.25, function()
			if overlay.Parent then
				overlay:Destroy()
			end
			if screen and #screen:GetChildren() == 0 then
				screen.Enabled = false
			end
		end)
	end
	busy = false
	-- Danach zurueck ins Fenster, aus dem das Ei geoeffnet wurde (ausser es geht gleich weiter)
	if not keepBusy and state.returnTo then
		local Panels = require(UIFolder:WaitForChild("Panels"))
		task.delay(0.3, function()
			if not busy and not Panels.isOpen() then
				Panels.open(state.returnTo)
			end
		end)
	end
end

return PetCrack
