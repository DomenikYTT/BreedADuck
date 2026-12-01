local AvatarPortrait = require(game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("AvatarPortrait"))
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local shared = game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared")
local language = require(shared:WaitForChild("DisplayText"))
local plots = workspace:WaitForChild("Plots")

local marker = Instance.new("BillboardGui")
marker.Name = "MyPlotMarker"
marker.Size = UDim2.fromOffset(82, 90)
marker.StudsOffsetWorldSpace = Vector3.new(0, 8.5, 0)
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.MaxDistance = 750
marker.ResetOnSpawn = false
marker.Enabled = false
marker.Parent = player:WaitForChild("PlayerGui")

local function round(ui, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = ui
end

local accent = Color3.fromRGB(255, 207, 94)
local dark = Color3.fromRGB(30, 65, 66)
local tip = Instance.new("Frame")
tip.Size = UDim2.fromOffset(12,12)
tip.Position = UDim2.fromOffset(35,72)
tip.Rotation = 45
tip.BackgroundColor3 = dark
tip.BorderSizePixel = 0
tip.Parent = marker

local portrait = Instance.new("ImageLabel")
portrait.Name = "Avatar"
portrait.Size = UDim2.fromOffset(58,58)
portrait.Position = UDim2.fromOffset(12,4)
portrait.BackgroundColor3 = Color3.fromRGB(75,144,134)
portrait.BorderSizePixel = 0
portrait.Image = AvatarPortrait.image(player.UserId)
portrait.Parent = marker
AvatarPortrait.style(portrait, 3)

local label = Instance.new("TextLabel")
label.Name = "OwnerLabel"
label.Size = UDim2.fromOffset(74,25)
label.Position = UDim2.fromOffset(4,54)
label.BackgroundColor3 = dark
label.BorderSizePixel = 0
label.TextColor3 = Color3.fromRGB(255,249,226)
label.Font = Enum.Font.GothamBold
label.TextSize = 17
label.ZIndex = 2
label.AutoLocalize = false
label.Parent = marker
round(label,10)

local function updateLanguage()
    label.Text = language.t("plot.ownerYou")
end
updateLanguage()
language.onChanged(updateLanguage)

local watched = {}
local function refresh()
    local anchor
    for plot in watched do
        if plot.Parent == plots and plot:GetAttribute("OwnerId") == player.UserId then
            local sign = plot:FindFirstChild("OwnerSign",true)
            if sign and sign:IsA("BasePart") then anchor = sign end
            break
        end
    end
    marker.Adornee = anchor
    marker.Enabled = anchor ~= nil
end

local function watch(plot)
    if watched[plot] or not (plot:IsA("Model") or plot:IsA("Folder")) then return end
    watched[plot] = {
        plot:GetAttributeChangedSignal("OwnerId"):Connect(refresh),
        plot.DescendantAdded:Connect(function(obj)
            if obj.Name == "OwnerSign" then task.defer(refresh) end
        end),
        plot.DescendantRemoving:Connect(function(obj)
            if obj == marker.Adornee then task.defer(refresh) end
        end),
    }
    refresh()
end

plots.ChildRemoved:Connect(function(plot)
    if watched[plot] then
        for _, connection in watched[plot] do connection:Disconnect() end
        watched[plot] = nil
        refresh()
    end
end)
plots.ChildAdded:Connect(watch)
for _, plot in plots:GetChildren() do watch(plot) end