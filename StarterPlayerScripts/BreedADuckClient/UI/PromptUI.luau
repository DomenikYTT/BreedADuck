-- Eigene Interaktions-Blasen (ProximityPrompt Style = Custom) im Designsystem:
-- Glas-Pille mit Tastenkappe, Objekt- und Aktionstext. Antippbar auf Touch-Geraeten.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Parent.Systems.Sfx)
local Theme = Kit.Theme
local UI = Theme.UI

local PromptUI = {}

local KEY_TEXT = {
	[Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B", [Enum.KeyCode.ButtonY] = "Y",
}

local function keyLabel(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return KEY_TEXT[prompt.GamepadKeyCode] or "X"
	end
	local name = prompt.KeyboardKeyCode.Name
	return #name <= 2 and name or name:sub(1, 1)
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, parent: Instance)
	local adornee = prompt.Parent
	if not (adornee and (adornee:IsA("BasePart") or adornee:IsA("Attachment") or adornee:IsA("Model"))) then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Prompt"
	billboard.Adornee = adornee
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	billboard.Size = UDim2.fromOffset(260, 66)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	billboard.Active = true
	billboard.Parent = parent

	local button = Kit.new("TextButton", {
		AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Glass, BackgroundTransparency = 0.12,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 54),
		AutomaticSize = Enum.AutomaticSize.X, Parent = billboard,
	})
	Kit.corner(button, 18)
	Kit.stroke(button, UI.White, 1.2, 0.8)
	Kit.pad(button, 0, 18, 0, 8)
	Kit.list(button, true, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local cap = Kit.new("Frame", {BackgroundColor3 = UI.White, Size = UDim2.fromOffset(38, 38), LayoutOrder = 1, Parent = button})
	Kit.corner(cap, 11)
	local capLip = Kit.new("UIStroke", {Color = UI.Lip, Thickness = 2, Parent = cap})
	Kit.title({Text = keyLabel(prompt, inputType), TextSize = 20, FontFace = Theme.Font.Display, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = cap})
	local ring = Kit.new("Frame", {BackgroundColor3 = UI.Primary, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), Parent = cap})
	Kit.corner(ring, 11)
	local texts = Kit.frame({Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Parent = button})
	Kit.title({Text = prompt.ObjectText, TextSize = 13, FontFace = Theme.Font.Bold, TextColor3 = UI.Primary, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), Parent = texts})
	Kit.title({Text = prompt.ActionText, TextSize = 18, TextColor3 = UI.White, AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(0, 18), Size = UDim2.fromOffset(0, 24), Parent = texts})

	local scale = Kit.new("UIScale", {Scale = 0.6, Parent = button})
	TweenService:Create(scale, Theme.Motion.Pop, {Scale = 1}):Play()

	local connections = {}
	table.insert(connections, button.Activated:Connect(function()
		prompt:InputHoldBegin()
		task.wait()
		prompt:InputHoldEnd()
	end))
	table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function()
		ring.Size = UDim2.fromScale(1, 0)
		TweenService:Create(ring, TweenInfo.new(math.max(prompt.HoldDuration, 0.05)), {Size = UDim2.fromScale(1, 1)}):Play()
	end))
	table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function()
		ring.Size = UDim2.fromScale(1, 0)
	end))
	table.insert(connections, prompt.Triggered:Connect(function()
		Sfx.play("pop", 1.4, 0.4)
		scale.Scale = 1.12
		TweenService:Create(scale, Theme.Motion.Pop, {Scale = 1}):Play()
		capLip.Color = UI.Primary
		task.delay(0.2, function()
			capLip.Color = UI.Lip
		end)
	end))
	local hidden
	hidden = prompt.PromptHidden:Connect(function()
		for _, c in ipairs(connections) do
			c:Disconnect()
		end
		hidden:Disconnect()
		local out = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0.5})
		out.Completed:Once(function()
			billboard:Destroy()
		end)
		out:Play()
	end)
end

-- Verkaufsstand und Hof-Menue (Attribut OwnerOnly) stehen vor dem Tor am Weg. Ihre Prompts
-- sieht nur, wem das Grundstueck gehoert, Besucher laufen einfach vorbei.
local function watchOwnerPrompts()
	local plots = workspace:WaitForChild("Plots", 60)
	if not plots then
		return
	end
	local userId = Players.LocalPlayer.UserId
	local function plotOf(item: Instance): Instance?
		local node = item.Parent
		while node and node.Parent ~= plots do
			node = node.Parent
		end
		return node
	end
	local function refresh(prompt: ProximityPrompt)
		if prompt.Parent and prompt:GetAttribute("OwnerOnly") then
			local plot = plotOf(prompt)
			prompt.Enabled = plot ~= nil and plot:GetAttribute("OwnerId") == userId
		end
	end
	local function refreshPlot(plot: Instance)
		for _, item in ipairs(plot:GetDescendants()) do
			if item:IsA("ProximityPrompt") then
				refresh(item)
			end
		end
	end
	local function hook(plot: Instance)
		plot:GetAttributeChangedSignal("OwnerId"):Connect(function()
			refreshPlot(plot)
		end)
		refreshPlot(plot)
	end
	plots.DescendantAdded:Connect(function(item: Instance)
		if item:IsA("ProximityPrompt") then
			task.defer(refresh, item)
		end
	end)
	plots.ChildAdded:Connect(hook)
	for _, plot in ipairs(plots:GetChildren()) do
		hook(plot)
	end
end

function PromptUI.init()
	task.spawn(watchOwnerPrompts)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local folder = Instance.new("Folder")
	folder.Name = "BreedADuckPrompts"
	folder.Parent = playerGui
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			build(prompt, inputType, folder)
		end
	end)
end

return PromptUI
