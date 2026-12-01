-- TutorialGuide: zeigt neuen Spielern den Weg zum naechsten Tutorial-Ziel (Lichtband + Pfeil ueber dem Laden).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Guide = {}
local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 214, 90)
local action: string? = nil
local marker: Part? = nil
local beam: Beam? = nil
local board: BillboardGui? = nil
local screenArrow: TextLabel? = nil
local wanted = false

local function findTarget(act: string): BasePart?
	local world = workspace:FindFirstChild("World")
	local best: BasePart? = nil
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d:GetAttribute("Action") == act and d.Parent and d.Parent:IsA("BasePart") then
			-- Verkaufen gibt es auch auf dem Hof: hier zaehlt der Markt
			if act ~= "sell" or (world and d:IsDescendantOf(world)) then
				best = d.Parent :: BasePart
				break
			end
		end
	end
	return best
end

local function build()
	local p = Instance.new("Part")
	p.Name = "TutorialGuide"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	local a1 = Instance.new("Attachment")
	a1.Name = "Target"
	a1.Parent = p
	local b = Instance.new("Beam")
	b.Attachment1 = a1
	b.FaceCamera = true
	b.Width0 = 1.1
	b.Width1 = 1.1
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Color = ColorSequence.new(GOLD)
	b.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.35), NumberSequenceKeypoint.new(0.9, 0.35), NumberSequenceKeypoint.new(1, 1)})
	b.Segments = 1
	b.Enabled = false
	b.Parent = p
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromScale(5, 5)
	g.StudsOffset = Vector3.new(0, 9, 0)
	g.AlwaysOnTop = true
	g.MaxDistance = 600
	g.Enabled = false
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "▼"
	t.TextScaled = true
	t.TextColor3 = GOLD
	t.TextStrokeTransparency = 0.2
	t.TextStrokeColor3 = Color3.fromRGB(120, 70, 10)
	t.Parent = g
	g.Parent = p
	p.Parent = workspace
	marker, beam, board = p, b, g
	local sg = Instance.new("ScreenGui")
	sg.Name = "TutorialArrow"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 5
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(64, 64)
	arrow.Text = "▲"
	arrow.TextScaled = true
	arrow.TextColor3 = GOLD
	arrow.TextStrokeTransparency = 0.1
	arrow.TextStrokeColor3 = Color3.fromRGB(120, 70, 10)
	arrow.Visible = false
	arrow.Parent = sg
	sg.Parent = player:WaitForChild("PlayerGui")
	screenArrow = arrow
end

function Guide.set(act: string?)
	if act == action then
		return
	end
	action = act
	if not marker then
		build()
	end
	local target = act and findTarget(act) or nil
	if target and marker and board then
		marker.CFrame = CFrame.new(target.Position)
		wanted = true
	else
		wanted = false
		action = target and act or action
		if board then board.Enabled = false end
		if beam then beam.Enabled = false end
		if not target then
			action = act -- Ziel (noch) nicht da: beim naechsten Wechsel neu suchen
		end
	end
end

RunService.RenderStepped:Connect(function()
	local hudGui = player.PlayerGui:FindFirstChild("BreedADuckUI")
	local hudOn = hudGui ~= nil and (hudGui :: ScreenGui).Enabled
	if board then
		board.Enabled = wanted and hudOn
	end
	if not (marker and beam and board and board.Enabled) then
		if screenArrow then
			screenArrow.Visible = false
		end
		if beam then
			beam.Enabled = false
		end
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		beam.Enabled = false
		return
	end
	local a0 = root:FindFirstChild("TutorialGuideStart") :: Attachment?
	if not a0 then
		a0 = Instance.new("Attachment")
		a0.Name = "TutorialGuideStart"
		a0.Position = Vector3.new(0, -2, 0)
		a0.Parent = root
	end
	beam.Attachment0 = a0
	local far = (root.Position - marker.Position).Magnitude > 22
	beam.Enabled = far
	local camera = workspace.CurrentCamera
	if screenArrow and camera then
		local v = camera.CFrame:PointToObjectSpace(marker.Position)
		local angle = math.atan2(v.X, -v.Z)
		local view = camera.ViewportSize
		local radius = math.min(view.X, view.Y) * 0.2 + math.sin(os.clock() * 5) * 6
		screenArrow.Visible = far
		screenArrow.Rotation = math.deg(angle)
		screenArrow.Position = UDim2.fromOffset(view.X / 2 + math.sin(angle) * radius, view.Y / 2 - math.cos(angle) * radius)
	end
	board.StudsOffset = Vector3.new(0, 9 + math.sin(os.clock() * 3) * 0.8, 0)
end)

return Guide
