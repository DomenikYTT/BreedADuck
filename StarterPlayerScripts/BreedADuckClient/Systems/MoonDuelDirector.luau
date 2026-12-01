-- Studio-only animation director. F6 toggles the panel; nothing is created in live servers.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Director = {}
function Director.attach()
	if not RunService:IsStudio() then return end
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui")
	if pg:FindFirstChild("MoonDuelDirector") then return end
	local function make(class, props, parent)
		local v = Instance.new(class)
		for k, x in pairs(props) do v[k] = x end
		v.Parent = parent
		return v
	end
	local gui = make("ScreenGui", {Name = "MoonDuelDirector", ResetOnSpawn = false, DisplayOrder = 250, IgnoreGuiInset = true}, pg)
	local panel = make("Frame", {Name = "Panel", Position = UDim2.fromOffset(18, 130), Size = UDim2.fromOffset(300, 278), BackgroundColor3 = Color3.fromRGB(14, 17, 29), BackgroundTransparency = 0.06, BorderSizePixel = 0, Visible = false}, gui)
	make("UICorner", {CornerRadius = UDim.new(0, 12)}, panel)
	make("UIStroke", {Color = Color3.fromRGB(112, 100, 153), Transparency = 0.25}, panel)
	make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(272, 24), Text = "MOON DUEL  /  DIRECTOR", TextColor3 = Color3.fromRGB(244, 221, 167), Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, panel)
	local status = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 36), Size = UDim2.fromOffset(272, 22), TextColor3 = Color3.fromRGB(180, 188, 213), Font = Enum.Font.Code, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left}, panel)
	local function button(text, x, y, width, callback)
		local b = make("TextButton", {Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, 32), BackgroundColor3 = Color3.fromRGB(37, 42, 63), BorderSizePixel = 0, TextColor3 = Color3.fromRGB(232, 234, 249), Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = true}, panel)
		make("UICorner", {CornerRadius = UDim.new(0, 6)}, b)
		b.Activated:Connect(callback)
		return b
	end
	local restarting = false
	local function replay(at)
		if restarting then return end
		restarting = true
		task.spawn(function()
			player:SetAttribute("IntroFreeze", nil)
			if player:GetAttribute("MoonDuel") then
				player:SetAttribute("DuelSkip", true)
				local deadline = os.clock() + 8
				while player:GetAttribute("MoonDuel") and os.clock() < deadline do task.wait(0.1) end
			end
			if not player:GetAttribute("MoonDuel") then
				player:SetAttribute("DuelFreezeAt", at)
				player:SetAttribute("DuelPlay", true)
			end
			restarting = false
		end)
	end
	button("Replay", 14, 68, 84, function() replay(nil) end)
	local pause = button("Pause", 108, 68, 84, function()
		if player:GetAttribute("MoonDuel") then player:SetAttribute("IntroFreeze", not player:GetAttribute("IntroFreeze")) end
	end)
	local slow
	slow = button("Speed 1x", 202, 68, 84, function()
		local speed = if player:GetAttribute("DuelPreviewSpeed") == 0.35 then 1 else 0.35
		player:SetAttribute("DuelPreviewSpeed", speed)
		slow.Text = if speed == 1 then "Speed 1x" else "Speed .35x"
	end)
	make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 112), Size = UDim2.fromOffset(272, 20), Text = "REPLAY & HOLD AT SHOT", TextColor3 = Color3.fromRGB(147, 158, 186), Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left}, panel)
	for i, shot in ipairs({{"Air clash", 4.75}, {"Melee", 7.2}, {"Shadow rain", 13.5}, {"Meteor slam", 16.3}, {"Beam duel", 18.8}, {"Moon landing", 24.4}}) do
		local target = shot[2]
		button(shot[1], 14 + ((i - 1) % 2) * 140, 139 + math.floor((i - 1) / 2) * 38, 132, function() replay(target) end)
	end
	make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 254), Size = UDim2.fromOffset(272, 16), Text = "F6 panel  |  Space skips the cinematic", TextColor3 = Color3.fromRGB(143, 153, 178), Font = Enum.Font.Gotham, TextSize = 10}, panel)
	local function refresh()
		local active = player:GetAttribute("MoonDuel")
		local frozen = player:GetAttribute("IntroFreeze")
		status.Text = string.format("%s  /  %.1fs", if not active then "READY" elseif frozen then "PAUSED" else "PLAYING", player:GetAttribute("DuelSceneTime") or 0)
		pause.Text = if frozen then "Resume" else "Pause"
	end
	for _, a in ipairs({"MoonDuel", "DuelSceneTime", "IntroFreeze"}) do player:GetAttributeChangedSignal(a):Connect(refresh) end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F6 then panel.Visible = not panel.Visible end
	end)
	refresh()
end
return Director