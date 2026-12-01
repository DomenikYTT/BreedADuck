-- Ladebildschirm im Designsystem "Kloetzchen-Teich": Noppen-Muster, Logo mit Klotz-Tiefe,
-- wackelndes Ei, Fortschrittsbalken und wechselnde Tipps. Laeuft vor allen anderen Skripten,
-- deshalb ohne require (Farben/Schrift wie in Shared/Theme).
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Intro auf eigenem Server: statt des bunten Ladebildschirms ein Kino-Uebergang (schwarz vor der
-- Schlacht, weiss nach dem Portal). Das Intro legt danach seinen eigenen Deckel darueber.
local TeleportService = game:GetService("TeleportService")
do
	local ok, teleportData = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	local intro = if ok and type(teleportData) == "table" then teleportData.intro else nil
	if intro == "battle" or intro == "landing" then
		local cover = Instance.new("ScreenGui")
		cover.Name = "LoadingScreen"
		cover.IgnoreGuiInset = true
		cover.DisplayOrder = 100
		cover.ResetOnSpawn = false
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = if intro == "landing" then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
		frame.Parent = cover
		cover.Parent = LocalPlayer:WaitForChild("PlayerGui")
		local deadline = os.clock() + 90
		while not LocalPlayer:GetAttribute("BreedADuckReady") and os.clock() < deadline do
			task.wait(0.1)
		end
		task.wait(0.4)
		cover:Destroy()
		return
	end
end

local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local HEAVY = Font.new(FAMILY, Enum.FontWeight.Heavy)
local BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local INK, PRIMARY, PRIMARY_LIP, GLASS = rgb(34, 36, 56), rgb(255, 199, 44), rgb(222, 140, 18), rgb(28, 30, 48)

local TIPS = {
	-- Standardsprache Englisch; DisplayLanguage uebersetzt sie in die gespeicherte Sprache.
	"Tip: Collect eggs and sell them at the sales stand or at the market.",
	"Tip: When the star above the fountain shines, a server event is running.",
	"Tip: Two ducks can have a Love Egg together.",
	"Tip: A higher farm level unlocks new hatching eggs.",
	"Tip: Shiny ducks are extremely rare – and lay faster.",
	"Tip: Pick up your daily bonus from Paul the postman every day.",
}

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local function new(class: string, props: any): any
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	inst.Parent = props.Parent
	return inst
end
local function corner(parent: Instance, radius: UDim)
	new("UICorner", {CornerRadius = radius, Parent = parent})
end

local background = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = gui})
new("UIGradient", {Color = ColorSequence.new(rgb(96, 196, 238), rgb(132, 210, 112)), Rotation = 90, Parent = background})

-- Noppen-Muster, das langsam wandert
local studs = new("Frame", {Size = UDim2.new(1, 120, 1, 120), Position = UDim2.fromOffset(-60, -60), BackgroundTransparency = 1, Parent = background})
local GAP = 60
for row = 0, 22 do
	for col = 0, 40 do
		local dot = new("Frame", {
			Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(col * GAP + (row % 2) * GAP / 2, row * GAP),
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, Parent = studs,
		})
		corner(dot, UDim.new(1, 0))
	end
end

local center = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(720, 420), BackgroundTransparency = 1, Parent = gui})
local scale = new("UIScale", {Parent = center})
local function fit()
	local view = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(view.X / 900, view.Y / 640), 0.5, 1.3)
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- Wackelndes Ei mit Rissen, die mit dem Fortschritt wachsen
local egg = new("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 140), Size = UDim2.fromOffset(88, 110), BackgroundColor3 = rgb(255, 248, 230), Parent = center})
corner(egg, UDim.new(0.5, 0))
new("UIGradient", {Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(236, 220, 190)), Rotation = 60, Parent = egg})
new("UIStroke", {Color = INK, Thickness = 3, Transparency = 0.6, Parent = egg})
for _, spot in ipairs({{0.3, 0.35, 16}, {0.66, 0.55, 12}, {0.42, 0.72, 10}}) do
	local s = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spot[1], spot[2]), Size = UDim2.fromOffset(spot[3], spot[3]), BackgroundColor3 = rgb(255, 170, 70), Parent = egg})
	corner(s, UDim.new(0, 4))
end
local cracks = {}
for i, spec in ipairs({{0.5, 0.18, 30}, {0.42, 0.3, -35}, {0.56, 0.42, 30}}) do
	local c = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spec[1], spec[2]), Size = UDim2.fromOffset(4, 22), Rotation = spec[3], BackgroundColor3 = INK, BackgroundTransparency = 1, Parent = egg})
	cracks[i] = c
end
local shadow = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 144), Size = UDim2.fromOffset(80, 14), BackgroundColor3 = INK, BackgroundTransparency = 0.8, Parent = center})
corner(shadow, UDim.new(1, 0))

-- Logo mit Klotz-Tiefe
local function logo(text: string, y: number, size: number, color: Color3, lip: Color3)
	local depth = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y + 7), Size = UDim2.new(1, 0, 0, size + 10),
		BackgroundTransparency = 1, FontFace = HEAVY, Text = text, TextSize = size, TextColor3 = lip, Parent = center,
	})
	local face = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.new(1, 0, 0, size + 10),
		BackgroundTransparency = 1, FontFace = HEAVY, Text = text, TextSize = size, TextColor3 = color, Parent = center,
	})
	new("UIStroke", {Color = INK, Thickness = 4, Transparency = 0.15, Parent = depth})
	return face, depth
end
local title, titleDepth = logo("BREED A DUCK", 160, 86, PRIMARY, PRIMARY_LIP)
local tagline = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 262), Size = UDim2.new(1, 0, 0, 28),
	BackgroundTransparency = 1, FontFace = BOLD, Text = "Breed. Collect. Become legendary.", TextSize = 22, TextColor3 = Color3.new(1, 1, 1), Parent = center,
})
new("UIStroke", {Color = INK, Thickness = 1.5, Transparency = 0.6, Parent = tagline})

-- Fortschrittsbalken
local track = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 318), Size = UDim2.fromOffset(420, 22), BackgroundColor3 = GLASS, BackgroundTransparency = 0.35, Parent = center})
corner(track, UDim.new(1, 0))
local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = PRIMARY, Parent = track})
corner(fill, UDim.new(1, 0))
new("UIGradient", {Color = ColorSequence.new(rgb(255, 230, 120), PRIMARY), Rotation = 90, Parent = fill})
local status = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 352), Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1, FontFace = BOLD, Text = "", TextSize = 17, TextColor3 = Color3.new(1, 1, 1), Parent = center,
})
new("UIStroke", {Color = INK, Thickness = 1.2, Transparency = 0.65, Parent = status})

-- Neue Spieler werden auf ihren Intro-Server geschickt: Ladebildschirm geht in Schwarz ueber
local blackout = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50, Parent = gui})
local function onIntroState()
	local redirect = LocalPlayer:GetAttribute("IntroState") == "redirect"
	if redirect then
		local teleportGui = Instance.new("ScreenGui")
		teleportGui.Name = "BreedADuckTeleport"
		teleportGui.IgnoreGuiInset = true
		local black = Instance.new("Frame")
		black.Size = UDim2.fromScale(1, 1)
		black.BorderSizePixel = 0
		black.BackgroundColor3 = Color3.new(0, 0, 0)
		black.Parent = teleportGui
		pcall(function()
			TeleportService:SetTeleportGui(teleportGui)
		end)
	end
	TweenService:Create(blackout, TweenInfo.new(0.6, Enum.EasingStyle.Sine), {BackgroundTransparency = if redirect then 0 else 1}):Play()
end
LocalPlayer:GetAttributeChangedSignal("IntroState"):Connect(onIntroState)
onIntroState()

local started = os.clock()
local progress = 0
local ready = false
local tipIndex = math.random(1, #TIPS)
local nextTip = 0
local connection = RunService.RenderStepped:Connect(function(dt: number)
	local time = os.clock() - started
	studs.Position = UDim2.fromOffset(-60 + (time * 12) % GAP, -60 + (time * 8) % GAP)
	local goal = ready and 1 or math.min(0.92, 1 - math.exp(-time * 0.6))
	progress += (goal - progress) * math.min(1, dt * 5)
	fill.Size = UDim2.fromScale(math.max(0.04, progress), 1)
	-- Ei: Huepfen und Wackeln, Risse erscheinen
	local hop = math.abs(math.sin(time * 3.2))
	egg.Position = UDim2.new(0.5, 0, 0, 140 - hop * 18)
	egg.Rotation = math.sin(time * 6.4) * (6 + progress * 10)
	shadow.Size = UDim2.fromOffset(80 - hop * 22, 14)
	for i, c in ipairs(cracks) do
		c.BackgroundTransparency = progress > i * 0.28 and 0 or 1
	end
	title.Rotation = math.sin(time * 1.6) * 1.2
	titleDepth.Rotation = title.Rotation
	if time >= nextTip then
		nextTip = time + 3.2
		tipIndex = tipIndex % #TIPS + 1
		status.Text = TIPS[tipIndex]
	end
end)

while not LocalPlayer:GetAttribute("BreedADuckReady") do
	task.wait(0.1)
end
ready = true
task.wait(0.6)
connection:Disconnect()

local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
TweenService:Create(scale, info, {Scale = scale.Scale * 1.15}):Play()
for _, item in ipairs(gui:GetDescendants()) do
	if item:IsA("TextLabel") then
		TweenService:Create(item, info, {TextTransparency = 1}):Play()
	elseif item:IsA("UIStroke") then
		TweenService:Create(item, info, {Transparency = 1}):Play()
	elseif item:IsA("Frame") then
		TweenService:Create(item, info, {BackgroundTransparency = 1}):Play()
	end
end
task.wait(0.5)
gui:Destroy()
