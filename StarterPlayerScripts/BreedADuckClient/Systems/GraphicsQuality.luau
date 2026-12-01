--!strict
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Store = require(script.Parent.Store)
local GraphicsQuality = {}
local depth: DepthOfFieldEffect? = nil
local high = false
local elapsed = 0

function GraphicsQuality.isUltra(): boolean
	local data = Store.data
	return data ~= nil and data.settings ~= nil and data.settings.ultra == true
end

local function updateDistance(dt: number)
	local camera = workspace.CurrentCamera
	local effect = depth
	if not camera or not effect then return end
	effect.Enabled = camera.CameraType ~= Enum.CameraType.Scriptable
	if not effect.Enabled then return end
	elapsed += dt
	if elapsed < 0.15 then return end
	local zoom = (camera.Focus.Position-camera.CFrame.Position).Magnitude
	local distance = math.clamp(zoom + 34, 42, 145)
	effect.FocusDistance += (distance-effect.FocusDistance)*(1-math.exp(-elapsed*4))
	effect.InFocusRadius = high and 78 or 105
	elapsed = 0
end

function GraphicsQuality.apply()
	high = GraphicsQuality.isUltra()
	Lighting.EnvironmentDiffuseScale = high and .82 or .62
	Lighting.EnvironmentSpecularScale = high and .64 or .39
	Lighting.ShadowSoftness = high and .2 or .28
	if not depth then
		local effect = Instance.new("DepthOfFieldEffect")
		effect.Name = "WorldDistanceFocus"
		effect.NearIntensity = 0
		effect.FocusDistance = 60
		effect.Parent = Lighting
		depth = effect
		RunService.RenderStepped:Connect(updateDistance)
	end
	local effect = depth :: DepthOfFieldEffect
	effect.FarIntensity = high and .27 or .12
	updateDistance(.16)
end
return GraphicsQuality