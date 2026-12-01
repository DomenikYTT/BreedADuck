local IslandColors = {}
local saved = {}
local connections = {}
local version = 0

local function tint(part, look, island, plots)
	if not part:IsA("BasePart") or part.Transparency >= 1 then return end
	local base = saved[part] or part.Color
	local name = part.Name
	local target, weight
	if plots and part:IsDescendantOf(plots) then
		if name == "Ground" then target, weight = look.ground[2], 0.60
		elseif name == "Water" then target, weight = look.water.Color, 0.48 end
	elseif island and part:IsDescendantOf(island) then
		local group = part.Parent
		while group and group.Parent ~= island do group = group.Parent end
		if not group then return end
		local kind = group.Name
		local index = (math.floor(part.Position.X / 40) + math.floor(part.Position.Z / 36)) % #look.ground + 1
		if kind == "Ground" then target, weight = look.ground[index], 0.86
		elseif kind == "Beach" then target, weight = look.tiles[1], 0.50
		elseif kind == "SeaParts" or name == "Water" then target, weight = look.water.Color, 0.58
		elseif kind == "Paths" or kind == "PlotCurbs" then
			if name == "Stroke" then return end
			target, weight = look.path, 0.70
		elseif kind == "Nature" or kind == "Landscape" or kind == "Horizon" then
			if name == "Foliage" or name == "Canopy studs" then
				local shade = math.floor((base.R*0.3 + base.G*0.59 + base.B*0.11)*9) % #look.leaves + 1
				target, weight = look.leaves[shade], 0.84
			elseif part:FindFirstAncestor("Hill") or part:FindFirstAncestor("Rock") or (kind == "Horizon" and part.Parent == group) then
				target, weight = look.ground[index], 0.52
			end
		end
	end
	if target then
		saved[part] = base
		part.Color = base:Lerp(target, weight)
	end
end

function IslandColors.set(look)
	version += 1
	local active = version
	for _,connection in connections do connection:Disconnect() end
	table.clear(connections)
	local list = {}
	local world = workspace:FindFirstChild("World")
	local island = world and world:FindFirstChild("Island")
	local plots = workspace:FindFirstChild("Plots")
	if look then
		for _,root in {island, plots} do
			table.insert(connections, root.DescendantAdded:Connect(function(part)
				task.defer(function()
					if version == active and part.Parent then tint(part, look, island, plots) end
				end)
			end))
			for _,part in root:GetDescendants() do
				if part:IsA("BasePart") then table.insert(list, part) end
			end
		end
	else
		for part in saved do table.insert(list, part) end
	end
	task.spawn(function()
		for i,part in list do
			if version ~= active then return end
			if look then tint(part, look, island, plots)
			else
				if part.Parent and saved[part] then part.Color = saved[part] end
				saved[part] = nil
			end
			if i % 200 == 0 then task.wait() end
		end
	end)
end
return IslandColors