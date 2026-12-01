-- Water paths and effect geometry authored in Plaza Fountain.blend.
-- Local-only animation: 48 small parts, 30 Hz nearby, disabled with particle settings.
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Store = require(script.Parent.Systems.Store)
local assets = RS:WaitForChild("BreedADuck"):WaitForChild("FountainFxAssets")
local fountain, container
local paths = {}
local clock = 0
local function attach(model)
    if container then container:Destroy() end
    table.clear(paths)
    fountain = model
    if not model or not model:GetAttribute("BlenderAuthored") then return end
    container = Instance.new("Folder"); container.Name = "PlazaWaterEffects"
    for _, jet in model:GetChildren() do
        if jet:IsA("Folder") and jet:GetAttribute("P1") then
            local path = {p0 = jet:GetAttribute("P1"), p1 = jet:GetAttribute("P2"), p2 = jet:GetAttribute("P3"), drops = {}, offset = #paths * .173}
            for i = 1, 3 do
                local part = assets.WaterDrop:Clone();part.Transparency = .15;part.Parent = container
                table.insert(path.drops, {part = part, rotation = part.CFrame.Rotation, phase = i/3})
            end
            local ripple = assets.WaterRipple:Clone();ripple.Parent = container
            path.ripple = ripple;path.size = ripple.Size;path.rotation = ripple.CFrame.Rotation
            table.insert(paths, path)
        end
    end
end
task.spawn(function()
    while script.Parent do
        local world = workspace:FindFirstChild("World")
        local hub = world and world:FindFirstChild("Hub")
        local model = hub and hub:FindFirstChild("Fountain")
        if model ~= fountain then attach(model) end
        task.wait(1)
    end
end)
Run.Heartbeat:Connect(function(dt)
    clock += dt
    if clock < 1/30 or not fountain or not container then return end
    clock = 0
    local camera = workspace.CurrentCamera
    local settings = Store.data and Store.data.settings
    local visible = camera and (camera.CFrame.Position - fountain:GetPivot().Position).Magnitude < 140 and (not settings or settings.particles ~= false)
    container.Parent = visible and workspace or nil
    if not visible then return end
    local now = workspace:GetServerTimeNow()
    local origin = fountain:GetPivot()
    for _, path in paths do
        for _, drop in path.drops do
            local t = (now*.8 + path.offset + drop.phase)%1
            local p = (1-t)^2*path.p0 + 2*(1-t)*t*path.p1 + t^2*path.p2
            drop.part.CFrame = origin * CFrame.new(p) * drop.rotation
        end
        local t = (now*.8 + path.offset)%1
        path.ripple.Size = path.size*(.35 + t*2.1)
        path.ripple.CFrame = origin * CFrame.new(path.p2 + Vector3.new(0,.04,0)) * path.rotation
        path.ripple.Transparency = .35 + t*.65
    end
end)
script.Destroying:Connect(function() if container then container:Destroy() end end)

