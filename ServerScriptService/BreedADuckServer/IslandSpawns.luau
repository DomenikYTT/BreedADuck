local Data = require(game.ReplicatedStorage.BreedADuck.Shared.EventWorldData)
local IslandSpawns = {}
local points = {}
local blocked = Data.blocked()
local world = workspace:WaitForChild("World")
local island = world:WaitForChild("Island")
local ground = island:WaitForChild("Ground")
local beach = island:WaitForChild("Beach")
local paths = island:WaitForChild("Paths")
local plaza = world:WaitForChild("Hub"):WaitForChild("Plaza")
local ray = RaycastParams.new()
ray.RespectCanCollide = true
local clear = OverlapParams.new()
clear.RespectCanCollide = true
clear.MaxParts = 1

local function surface(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 128, z), Vector3.new(0, -200, 0), ray)
	if not hit or hit.Normal.Y < 0.85 then return nil end
	local part = hit.Instance
	if not (part:IsDescendantOf(ground) or part:IsDescendantOf(paths) or part:IsDescendantOf(beach) or part:IsDescendantOf(plaza)) then return nil end
	local p = hit.Position
	for _, area in blocked do
		if Vector2.new(p.X-area.position.X,p.Z-area.position.Z).Magnitude < area.size+3 then return nil end
	end
	if #workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0,3,0)), Vector3.new(4,4.8,4), clear)>0 then return nil end
	return p
end

function IslandSpawns.build()
	local loX,hiX,loZ,hiZ = math.huge,-math.huge,math.huge,-math.huge
	for _,folder in {ground,beach} do
		for _,part in folder:GetDescendants() do
			if part:IsA("BasePart") then
				local p,r = part.Position,part.Size.Magnitude/2
				loX,hiX = math.min(loX,p.X-r),math.max(hiX,p.X+r)
				loZ,hiZ = math.min(loZ,p.Z-r),math.max(hiZ,p.Z+r)
			end
		end
	end
	local list = {}
	for x=math.floor(loX/18)*18,hiX,18 do
		for z=math.floor(loZ/18)*18,hiZ,18 do
			local p=surface(x,z)
			if p then table.insert(list,p) end
		end
	end
	points=list
	return #list
end

function IslandSpawns.pick(rng, root, active, spacing)
	if #points==0 then IslandSpawns.build() end
	if #points==0 then return nil end
	local nearby = root and rng:NextNumber()<0.5
	for attempt=1,24 do
		local x,z
		if nearby and attempt<=8 then
			local angle = rng:NextNumber(0,math.pi*2)
			local radius = rng:NextNumber(14,42)
			x,z=root.Position.X+math.cos(angle)*radius,root.Position.Z+math.sin(angle)*radius
		else
			local p=points[rng:NextInteger(1,#points)]
			x,z=p.X+rng:NextNumber(-6,6),p.Z+rng:NextNumber(-6,6)
		end
		local p=surface(x,z)
		if p then
			local free=true
			for _,drop in active or {} do
				if (drop.position-p).Magnitude < spacing then free=false break end
			end
			if free then return p end
		end
	end
	return nil
end
return IslandSpawns