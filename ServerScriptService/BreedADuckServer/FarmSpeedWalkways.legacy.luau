-- Anchored conveyor surfaces add motion through contact and leave player controls intact.
local CollectionService = game:GetService("CollectionService")
local SPEED = 25
local function startBelt(belt)
    if not belt:IsA("BasePart") or not belt.Anchored then return end
    local arrow = belt:FindFirstChild("DirectionArrow")
    if arrow and arrow:IsA("Attachment") then
        belt.AssemblyLinearVelocity = arrow.WorldCFrame.LookVector * SPEED
    end
end
CollectionService:GetInstanceAddedSignal("FarmSpeedWalkway"):Connect(startBelt)
for _, belt in CollectionService:GetTagged("FarmSpeedWalkway") do
    startBelt(belt)
end