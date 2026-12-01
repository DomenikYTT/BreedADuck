--!strict
-- Zeigt nur die eigenen Candys auf dem Boden: fremde Pickups werdeb lokal entfernt.

local Players = game:GetService("Players")


local localPl = Players.LocalPlayer :: Player

local localId = localPl.UserId
local folder = workspace:WaitForChild("CandyDrops")

local function filter(model: Instance)
	if model:GetAttribute("Owner") ~= localId then
		model:Destroy()
	end
end


folder.ChildAdded:Connect(filter)
for _, model in ipairs(folder:GetChildren()) do
	filter(model)
end