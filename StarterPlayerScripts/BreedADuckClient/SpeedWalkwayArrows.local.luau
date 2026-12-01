local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local tag = "AnimatedWalkwayArrows"
local tracks = {}
local function add(model)
    if not model:IsA("Model") then return end
    local belt = model.Parent
    if not belt or not belt:IsA("BasePart") then return end
    -- Reconstruct the fixed origin even if a streamed model is registered again.
    local dir = belt.Name == "ToFarm" and belt.CFrame.RightVector or -belt.CFrame.RightVector
    local pos = belt.Position + belt.CFrame.UpVector * (belt.Size.Y/2 + 0.085)
    tracks[model] = CFrame.lookAt(pos, pos+dir, belt.CFrame.UpVector)
end
CollectionService:GetInstanceAddedSignal(tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(tag):Connect(function(model) tracks[model]=nil end)
for _, model in CollectionService:GetTagged(tag) do add(model) end
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
    elapsed += dt
    if elapsed < 1/30 then return end
    elapsed = 0
    local now = workspace:GetServerTimeNow()
    for model, origin in tracks do
        local spacing = model:GetAttribute("Spacing")
        local shift = (now*8)%spacing - spacing/2
        model:PivotTo(origin * CFrame.new(0,0,-shift))
    end
end)
