-- Weisse Ueberblendung + Hinweis beim geheimen Durchgang (siehe ServerScriptService.SecretPassage)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "SecretFade"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local flash = Instance.new("Frame")
flash.BackgroundColor3 = Color3.fromRGB(235, 225, 255)
flash.BackgroundTransparency = 1
flash.Size = UDim2.fromScale(1, 1)
flash.Parent = gui

local toast = Instance.new("TextLabel")
toast.BackgroundTransparency = 1
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0.16, 0)
toast.Size = UDim2.fromOffset(700, 60)
toast.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
toast.TextSize = 40
toast.TextColor3 = Color3.fromRGB(255, 232, 120)
toast.TextTransparency = 1
toast.Text = ""
toast.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Thickness = 3
stroke.Color = Color3.fromRGB(60, 30, 100)
stroke.Transparency = 1
stroke.Parent = toast

local function show(text: string)
	toast.Text = text
	TweenService:Create(toast, TweenInfo.new(0.3), {TextTransparency = 0}):Play()
	TweenService:Create(stroke, TweenInfo.new(0.3), {Transparency = 0}):Play()
	task.delay(3, function()
		TweenService:Create(toast, TweenInfo.new(0.6), {TextTransparency = 1}):Play()
		TweenService:Create(stroke, TweenInfo.new(0.6), {Transparency = 1}):Play()
	end)
end

player:GetAttributeChangedSignal("SecretFade"):Connect(function()
	TweenService:Create(flash, TweenInfo.new(0.22), {BackgroundTransparency = 0}):Play()
	task.wait(0.45)
	TweenService:Create(flash, TweenInfo.new(0.7), {BackgroundTransparency = 1}):Play()
	task.wait(0.1)
	if player:GetAttribute("InSecret") then
		show("Geheime Kristall-Lagune entdeckt!")
	end
end)
