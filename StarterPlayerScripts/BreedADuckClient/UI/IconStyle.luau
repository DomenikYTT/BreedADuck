-- Einheitlicher Icon-Stil ("Sticker-Look") fuer ALLE 3D-Vorschauen in ViewportFrames.
-- Alle Werte kommen aus Shared.StyleGuide.Icon – dort aendern, nicht hier.
--
-- So funktioniert die Kontur: Von jedem Teil gibt es eine dunkle, leicht aufgeblaehte Kopie, die
-- weiter hinten auf derselben Sichtlinie steht. Von vorne sieht sie genau gleich gross aus wie das
-- Original plus Rand, wird aber vom Original verdeckt – uebrig bleibt eine saubere Kontur. Eine
-- zweite Kopie, etwas nach unten versetzt, ergibt die dickere Unterkante.
--
-- Benutzt von: Icons.view, Kit (eggView, duckView, petView ...), ShopKit.modelView.
-- Eigene Viewports: IconStyle.apply(frame) aufrufen, sobald der Frame erstellt ist.
-- Animierte Modelle (Teile bewegen sich im Viewport): IconStyle.apply(frame, {live = true}).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StyleGuide = require(ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("StyleGuide"))
local S = StyleGuide.Icon

local IconStyle = {}

local HULL = "_IconHull"
local OUTLINE_DEPTH = 2 -- Kopien stehen doppelt so weit weg (immer hinter dem Original)
local BASE_DEPTH = 3.4
local FACES = {"TopSurface", "BottomSurface", "LeftSurface", "RightSurface", "FrontSurface", "BackSurface"}

local entries: {[ViewportFrame]: any} = {}
local pending: {any} = {}

local function grade(color: Color3): Color3
	if S.saturation == 1 and S.brightness == 1 then
		return color
	end
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, math.clamp(s * S.saturation, 0, 1), math.clamp(v * S.brightness, 0, 1))
end

-- Oberflaeche eines Teils im Icon-Stil (einmal je Teil)
local function restyle(part: BasePart)
	if part:GetAttribute("IconStyled") then
		return
	end
	part:SetAttribute("IconStyled", true)
	if not S.studs then
		for _, face in ipairs(FACES) do
			(part :: any)[face] = Enum.SurfaceType.Smooth
		end
	end
	if part.Material == Enum.Material.Plastic then
		part.Material = (Enum.Material :: any)[S.material]
	end
	part.Color = grade(part.Color)
end

function IconStyle.restyleModel(model: Instance)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			restyle(d)
		end
	end
	if model:IsA("BasePart") then
		restyle(model)
	end
end

local function makeCopy(src: BasePart, color: Color3): (BasePart?, DataModelMesh?)
	if src.Transparency > 0.6 then
		return nil, nil
	end
	local ok, copy = pcall(function()
		return src:Clone()
	end)
	if not ok or not copy then
		return nil, nil
	end
	for _, child in ipairs(copy:GetChildren()) do
		if not child:IsA("DataModelMesh") then
			child:Destroy()
		end
	end
	copy.Color = color
	copy.Material = Enum.Material.Neon -- Neon = flache Farbe ohne Schattierung
	copy.Transparency = 0
	copy.Reflectance = 0
	copy.CastShadow = false
	for _, face in ipairs(FACES) do
		(copy :: any)[face] = Enum.SurfaceType.Smooth
	end
	if copy:IsA("MeshPart") then
		copy.TextureID = ""
	elseif copy:IsA("UnionOperation") then
		copy.UsePartColor = true
	end
	local mesh = copy:FindFirstChildWhichIsA("DataModelMesh")
	if mesh and mesh:IsA("FileMesh") then
		mesh.TextureId = ""
		if mesh:IsA("SpecialMesh") then
			mesh.VertexColor = Vector3.one
		end
	end
	copy:SetAttribute("IconStyled", true)
	return copy, mesh
end

local function isHull(inst: Instance, frame: ViewportFrame): boolean
	local hull = frame:FindFirstChild(HULL)
	return hull ~= nil and (inst == hull or inst:IsDescendantOf(hull))
end

local function sources(frame: ViewportFrame): {BasePart}
	local list = {}
	for _, child in ipairs(frame:GetChildren()) do
		if child.Name ~= HULL then
			if child:IsA("BasePart") then
				table.insert(list, child)
			end
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") then
					table.insert(list, d)
				end
			end
		end
	end
	return list
end

local function clearHull(entry: any)
	if entry.hull then
		entry.hull:Destroy()
		entry.hull = nil
	end
	entry.pairs = {}
end

local function build(entry: any)
	local frame: ViewportFrame = entry.frame
	clearHull(entry)
	entry.built = true
	entry.lastCam = nil
	local parts = sources(frame)
	for _, part in ipairs(parts) do
		restyle(part)
	end
	if not entry.outline or #parts == 0 or #parts > S.maxParts then
		return
	end
	local hull = Instance.new("Folder")
	hull.Name = HULL
	for _, src in ipairs(parts) do
		local pair: any = {src = src, srcMesh = src:FindFirstChildWhichIsA("DataModelMesh")}
		if S.outline.enabled then
			pair.out, pair.outMesh = makeCopy(src, S.outline.color)
			if pair.out then
				pair.out.Parent = hull
			end
		end
		if S.base.enabled then
			pair.base, pair.baseMesh = makeCopy(src, S.base.color)
			if pair.base then
				pair.base.Parent = hull
			end
		end
		if pair.out or pair.base then
			table.insert(entry.pairs, pair)
		end
	end
	hull.Parent = frame
	entry.hull = hull
end

local function px(rule: any, size: number): number
	return math.clamp(size * rule.perSize, rule.minPx, rule.maxPx)
end

local function placeCopy(copy: BasePart, mesh: DataModelMesh?, src: BasePart, srcMesh: DataModelMesh?, camPos: Vector3, k: number, grow: number, shift: Vector3)
	local cf = src.CFrame
	local pos = camPos + (cf.Position + shift - camPos) * k
	copy.CFrame = CFrame.new(pos) * cf.Rotation
	local size = src.Size
	local inflated = size + Vector3.one * (grow * 2)
	copy.Size = inflated * k
	if mesh and srcMesh then
		mesh.Offset = srcMesh.Offset * k
		if mesh:IsA("FileMesh") and (mesh :: any).MeshType == Enum.MeshType.FileMesh then
			-- Dateimesh: Groesse kommt nur aus Scale
			local f = Vector3.new(inflated.X / math.max(size.X, 0.01), inflated.Y / math.max(size.Y, 0.01), inflated.Z / math.max(size.Z, 0.01))
			mesh.Scale = srcMesh.Scale * f * k
		else
			mesh.Scale = srcMesh.Scale
		end
	end
end

local function layout(entry: any)
	local frame: ViewportFrame = entry.frame
	local camera = frame.CurrentCamera
	if not camera or #entry.pairs == 0 then
		return
	end
	local height = frame.AbsoluteSize.Y
	if height < 4 then
		return
	end
	local camCF = camera.CFrame
	local center = entry.center
	if not center or entry.live then
		local sum, n = Vector3.zero, 0
		for _, pair in ipairs(entry.pairs) do
			sum += pair.src.Position
			n += 1
		end
		center = n > 0 and sum / n or Vector3.zero
		entry.center = center
	end
	local dist = math.max((center - camCF.Position).Magnitude, 0.1)
	local worldPerPx = 2 * dist * math.tan(math.rad(camera.FieldOfView / 2)) / height
	local size = math.min(frame.AbsoluteSize.X, height)
	local outlineW = px(S.outline, size) * worldPerPx
	local baseW = outlineW
	local drop = -camCF.UpVector * (px(S.base, size) * worldPerPx)
	local camPos = camCF.Position
	for _, pair in ipairs(entry.pairs) do
		if pair.src.Parent then
			if pair.out then
				placeCopy(pair.out, pair.outMesh, pair.src, pair.srcMesh, camPos, OUTLINE_DEPTH, outlineW, Vector3.zero)
			end
			if pair.base then
				placeCopy(pair.base, pair.baseMesh, pair.src, pair.srcMesh, camPos, BASE_DEPTH, baseW, drop)
			end
		end
	end
end

local function onScreen(gui: Instance): boolean
	local node: Instance? = gui
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

local function forget(frame: ViewportFrame)
	local entry = entries[frame]
	if not entry then
		return
	end
	for _, c in ipairs(entry.connections) do
		c:Disconnect()
	end
	entries[frame] = nil
end

-- Bringt einen ViewportFrame in den Icon-Stil. Mehrfacher Aufruf ist harmlos.
-- opts.live: Teile bewegen sich (Kontur folgt jedes Bild)
-- opts.outline = false: nur Licht/Material, keine Kontur
-- opts.keepLight: eigenes Licht des Frames behalten
function IconStyle.apply(frame: ViewportFrame, opts: any?): ViewportFrame
	local o = opts or {}
	local existing = entries[frame]
	if existing then
		existing.live = existing.live or o.live == true
		return frame
	end
	if not o.keepLight then
		frame.Ambient = S.ambient
		frame.LightColor = S.light
		frame.LightDirection = S.lightDirection
	end
	local entry: any = {frame = frame, pairs = {}, live = o.live == true, outline = o.outline ~= false, built = false, connections = {}}
	entries[frame] = entry
	local function dirty()
		entry.built = false
		entry.center = nil
		if not table.find(pending, entry) then
			table.insert(pending, entry)
		end
	end
	table.insert(entry.connections, frame.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and not isHull(d, frame) then
			dirty()
		end
	end))
	table.insert(entry.connections, frame.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") and entry.built and not isHull(d, frame) then
			dirty()
		end
	end))
	table.insert(entry.connections, frame.Destroying:Connect(function()
		forget(frame)
	end))
	dirty()
	return frame
end

-- Baut die Kontur eines Frames neu (z. B. nach eigenen Aenderungen am Modell)
function IconStyle.refresh(frame: ViewportFrame)
	local entry = entries[frame]
	if entry then
		entry.built = false
		if not table.find(pending, entry) then
			table.insert(pending, entry)
		end
	end
end

local checkTimer = 0
RunService.RenderStepped:Connect(function(dt: number)
	-- 1) Konturen bauen, sobald ein Icon sichtbar ist (verteilt auf mehrere Bilder)
	checkTimer += dt
	if checkTimer >= 0.15 and #pending > 0 then
		checkTimer = 0
		local budget = S.buildsPerFrame
		local i = 1
		while i <= #pending and budget > 0 do
			local entry = pending[i]
			local frame = entry.frame
			if not entries[frame] or entry.built then
				table.remove(pending, i)
			elseif onScreen(frame) and frame.AbsoluteSize.Y > 4 then
				table.remove(pending, i)
				build(entry)
				layout(entry)
				entry.lastCam = frame.CurrentCamera and frame.CurrentCamera.CFrame
				entry.lastSize = frame.AbsoluteSize
				budget -= 1
			else
				i += 1
			end
		end
	end
	-- 2) Kontur nachfuehren, wenn sich Kamera, Groesse oder (live) das Modell bewegt
	for frame, entry in pairs(entries) do
		if entry.built and #entry.pairs > 0 then
			local camera = frame.CurrentCamera
			local cam = camera and camera.CFrame
			local size = frame.AbsoluteSize
			if entry.live or cam ~= entry.lastCam or size ~= entry.lastSize then
				entry.lastCam = cam
				entry.lastSize = size
				layout(entry)
			end
		end
	end
end)

return IconStyle
