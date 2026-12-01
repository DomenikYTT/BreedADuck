--!strict
-- Kleine Bausteine fuer alle prozedural erzeugten Modelle.
local PartKit = {}

local MATERIALS = {
	Plastic = Enum.Material.Plastic,
	Sand = Enum.Material.Sand,
	Snow = Enum.Material.Snow,
	Foil = Enum.Material.Foil,
	ForceField = Enum.Material.ForceField,
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Metal = Enum.Material.Metal,
	Glass = Enum.Material.Glass,
	Ice = Enum.Material.Ice,
	Wood = Enum.Material.Wood,
	WoodPlanks = Enum.Material.WoodPlanks,
	Slate = Enum.Material.Slate,
	Brick = Enum.Material.Brick,
	Cobblestone = Enum.Material.Cobblestone,
	Fabric = Enum.Material.Fabric,
	Grass = Enum.Material.Grass,
	Concrete = Enum.Material.Concrete,
	Basalt = Enum.Material.Basalt,
	Marble = Enum.Material.Marble,
}

function PartKit.material(name: any): Enum.Material
	if typeof(name) == "EnumItem" then
		return name
	end
	return MATERIALS[name or "SmoothPlastic"] or Enum.Material.SmoothPlastic
end

function PartKit.base(size: Vector3, color: Color3, material: any?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.Material = PartKit.material(material)
	return part
end

-- Weiche Ellipsoid-Form. Der SpecialMesh erlaubt ungleiche Achsen.
function PartKit.ellipsoid(size: Vector3, color: Color3, material: any?): Part
	local part = PartKit.base(size, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function attach(part: BasePart, parent: Instance?, cf: CFrame?)
	if cf then
		part.CFrame = cf
	end
	if parent then
		part.Parent = parent
	end
end

function PartKit.block(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, material: any?): Part
	local part = PartKit.base(size, color, material)
	part.CastShadow = true
	attach(part, parent, cf)
	return part
end

function PartKit.ball(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, material: any?): Part
	local part = PartKit.ellipsoid(size, color, material)
	part.CastShadow = true
	attach(part, parent, cf)
	return part
end

-- Zylinder, dessen Achse entlang der Y-Achse von cf zeigt.
function PartKit.cyl(parent: Instance?, length: number, diameter: number, cf: CFrame, color: Color3, material: any?): Part
	local part = PartKit.base(Vector3.new(length, diameter, diameter), color, material)
	part.Shape = Enum.PartType.Cylinder
	part.CastShadow = true
	attach(part, parent, cf * CFrame.Angles(0, 0, math.pi / 2))
	return part
end

function PartKit.wedge(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, material: any?): WedgePart
	local part = Instance.new("WedgePart")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.Material = PartKit.material(material)
	attach(part, parent, cf)
	return part
end

-- Stabiler Abschluss: Pivot liegt nach dem Bauen im Ursprung des Modells.
function PartKit.finish(model: Model): Model
	model.WorldPivot = CFrame.identity
	return model
end

function PartKit.solid(model: Instance)
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("BasePart") then
			child.CanCollide = true
		end
	end
end

-- Noppen-Bausteine (Artstyle "Kloetzchen") -------------------------------------------
-- Noppen erscheinen nur auf Material Plastic. Kleine Details bleiben glatt.
local FACES = {"Top", "Bottom", "Left", "Right", "Front", "Back"}
local STUDS = Enum.SurfaceType.Studs
local SMOOTH = Enum.SurfaceType.Smooth

-- mode: "all" (alle Seiten), "top" (nur oben), "sides" (oben + Seiten), "none"
function PartKit.studs(part: BasePart, mode: string?)
	local m = mode or "all"
	for _, face in ipairs(FACES) do
		local on = m == "all" or (m == "top" and face == "Top") or (m == "sides" and face ~= "Bottom")
		;(part :: any)[face .. "Surface"] = on and STUDS or SMOOTH
	end
end

local function setupBrick(part: BasePart, size: Vector3, color: Color3)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Plastic
	-- Kleine Teile werfen keinen Schatten: spart Leistung, sieht kaum anders aus
	part.CastShadow = size.X * size.Y * size.Z > 0.6
end

-- Klotz mit Noppen. opts: studs ("all"/"top"/"sides"/"none"), collide, material, shadow
function PartKit.brick(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, opts: any?): Part
	local o = opts or {}
	local part = Instance.new("Part")
	setupBrick(part, size, color)
	local smallest = math.min(size.X, size.Y, size.Z)
	local mode = o.studs or (smallest < 0.75 and "top" or "all")
	if math.min(size.X, size.Z) < 0.75 and mode == "top" then
		mode = "none"
	end
	PartKit.studs(part, mode)
	if o.material then
		part.Material = PartKit.material(o.material)
	end
	if o.collide then
		part.CanCollide = true
		part.CanQuery = true
	end
	if o.shadow ~= nil then
		part.CastShadow = o.shadow
	end
	if o.transparency then
		part.Transparency = o.transparency
	end
	if o.name then
		part.Name = o.name
	end
	part.CFrame = cf
	if parent then
		part.Parent = parent
	end
	return part
end

-- Flache Platte: Noppen nur oben
function PartKit.plate(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, opts: any?): Part
	local o = table.clone(opts or {})
	o.studs = o.studs or "top"
	return PartKit.brick(parent, size, cf, color, o)
end

-- Glatte Fliese (ohne Noppen), fuer Wege, Gesichter und feine Details
function PartKit.tile(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, opts: any?): Part
	local o = table.clone(opts or {})
	o.studs = "none"
	return PartKit.brick(parent, size, cf, color, o)
end

-- Leuchtender Baustein
function PartKit.glow(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, opts: any?): Part
	local o = table.clone(opts or {})
	o.studs = "none"
	o.material = "Neon"
	o.shadow = false
	return PartKit.brick(parent, size, cf, color, o)
end

-- Runder Baustein (Zylinder, Achse entlang Y von cf), mit Noppen-Deckel
function PartKit.round(parent: Instance?, height: number, diameter: number, cf: CFrame, color: Color3, opts: any?): Part
	local o = opts or {}
	local part = Instance.new("Part")
	setupBrick(part, Vector3.new(height, diameter, diameter), color)
	part.Shape = Enum.PartType.Cylinder
	PartKit.studs(part, "none")
	if o.material then
		part.Material = PartKit.material(o.material)
	end
	if o.collide then
		part.CanCollide = true
		part.CanQuery = true
	end
	if o.transparency then
		part.Transparency = o.transparency
	end
	part.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
	if parent then
		part.Parent = parent
	end
	return part
end

-- Keil (fuer Daecher und Schraegen). Steigt von +Z (unten) nach -Z (oben) an.
function PartKit.slope(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, opts: any?): WedgePart
	local o = opts or {}
	local part = Instance.new("WedgePart")
	setupBrick(part, size, color)
	PartKit.studs(part, o.studs or "none")
	if o.material then
		part.Material = PartKit.material(o.material)
	end
	if o.collide then
		part.CanCollide = true
		part.CanQuery = true
	end
	part.CFrame = cf
	if parent then
		part.Parent = parent
	end
	return part
end

-- Haelt eine Farbe in einer Ton-in-Ton-Palette leicht variiert (deterministisch per rng)
function PartKit.tone(palette: {Color3}, rng: Random?): Color3
	local r = rng or Random.new()
	return palette[r:NextInteger(1, #palette)]
end

-- Z-Fighting-Schutz ------------------------------------------------------------------
-- Findet Flaechen, die in derselben Ebene liegen, in dieselbe Richtung zeigen und sich
-- ueberlappen (flackernde Texturen). Die kleinere Flaeche wird minimal nach aussen
-- geschoben: Das Teil waechst nur auf dieser Seite, die Gegenseite bleibt, wo sie ist.
-- Verschweisste Teile (Welds, Motoren) wachsen symmetrisch und nur einmal, damit nichts
-- verrutscht. Gleich aussehende glatte Flaechen flackern nicht sichtbar und bleiben, wie sie sind.
-- Als gleiche Ebene gilt ein Abstand unter sep/2, verschoben wird auf volle sep.
-- opts: dryRun (nur melden), sep (Mindestabstand), skip (function(part): boolean), yield
local SEPARATION = 0.025
local PLAIN = {[Enum.Material.Plastic] = true, [Enum.Material.SmoothPlastic] = true, [Enum.Material.Neon] = true}
local SURFACES = {{"LeftSurface", "RightSurface"}, {"BottomSurface", "TopSurface"}, {"FrontSurface", "BackSurface"}}

local function lookOf(part: Part): string?
	if part.Transparency ~= 0 or part.Reflectance ~= 0 or not PLAIN[part.Material] then
		return nil
	end
	if part:FindFirstChildWhichIsA("Decal") or part:FindFirstChildWhichIsA("SurfaceGui") then
		return nil
	end
	return part.Color:ToHex() .. part.Material.Name
end

local function collectFaces(root: Instance, skip: any): {any}
	local faces = {}
	local list: {Instance} = if root:IsA("BasePart") then {root} else root:GetDescendants()
	for _, item in ipairs(list) do
		if item.ClassName == "Part" and not item:FindFirstChildWhichIsA("DataModelMesh") and not (skip and skip(item)) then
			local part = item :: Part
			if part.Transparency < 0.98 then
				local cf, s = part.CFrame, part.Size
				local axes = {cf.XVector, cf.YVector, cf.ZVector}
				local half = {s.X / 2, s.Y / 2, s.Z / 2}
				local look = lookOf(part)
				local function smooth(a: number, sign: number): boolean
					return (part :: any)[SURFACES[a][if sign > 0 then 2 else 1]] == Enum.SurfaceType.Smooth
				end
				if part.Shape == Enum.PartType.Block then
					for a = 1, 3 do
						local u, v = a % 3 + 1, (a + 1) % 3 + 1
						for sign = -1, 1, 2 do
							local n = axes[a] * sign
							table.insert(faces, {
								part = part, axis = a, sign = sign, n = n, c = cf.Position + n * half[a],
								u = axes[u], v = axes[v], hu = half[u], hv = half[v], area = 4 * half[u] * half[v],
								look = look, smooth = smooth(a, sign),
							})
						end
					end
				elseif part.Shape == Enum.PartType.Cylinder then
					-- Nur die runden Deckel (Achse = lokales X), als Quadrat angenaehert
					local r = math.min(s.Y, s.Z) / 2 * 0.9
					for sign = -1, 1, 2 do
						local n = axes[1] * sign
						table.insert(faces, {
							part = part, axis = 1, sign = sign, n = n, c = cf.Position + n * half[1],
							u = axes[2], v = axes[3], hu = r, hv = r, area = 4 * r * r,
							look = look, smooth = smooth(1, sign),
						})
					end
				end
			end
		end
	end
	return faces
end

-- Ueberlappen zwei Rechtecke derselben Ebene mit echter Flaeche (nicht nur Kante an Kante)?
-- Streifen unter MIN_OVERLAP Studs sind unsichtbar und zaehlen nicht (stabil bei jeder Drehung).
local MIN_OVERLAP = 0.033
local function faceOverlap(f: any, g: any): boolean
	for _, w in ipairs({f.u, f.v, g.u, g.v}) do
		local rf = f.hu * math.abs(f.u:Dot(w)) + f.hv * math.abs(f.v:Dot(w))
		local rg = g.hu * math.abs(g.u:Dot(w)) + g.hv * math.abs(g.v:Dot(w))
		if rf + rg - math.abs((f.c - g.c):Dot(w)) < MIN_OVERLAP then
			return false
		end
	end
	return true
end

-- Haengt das Teil an einem Weld oder Motor? (GetJoints geht nur innerhalb einer Welt)
local function isJointed(part: BasePart): boolean
	if part:FindFirstAncestorWhichIsA("WorldRoot") then
		return #part:GetJoints() > 0
	end
	return part:FindFirstChildWhichIsA("JointInstance") ~= nil or part:FindFirstChildWhichIsA("WeldConstraint") ~= nil
end

-- Wachstum {-X, +X, -Y, +Y, -Z, +Z} -> Groessen-Zuwachs und lokale Verschiebung des Teils
function PartKit.growthLocal(g: {number}): (Vector3, Vector3)
	return Vector3.new(g[1] + g[2], g[3] + g[4], g[5] + g[6]), Vector3.new((g[2] - g[1]) / 2, (g[4] - g[3]) / 2, (g[6] - g[5]) / 2)
end

local function separatePass(root: Instance, o: any): ({any}, {[BasePart]: {number}})
	local sep: number = o.sep or SEPARATION
	local faces = collectFaces(root, o.skip)
	-- Nach Richtung gruppieren, dann nach Ebenen-Abstand sortieren
	local buckets: {[string]: {any}} = {}
	for index, f in ipairs(faces) do
		local n: Vector3 = f.n
		local key = string.format("%d,%d,%d", math.floor(n.X * 400 + 0.5), math.floor(n.Y * 400 + 0.5), math.floor(n.Z * 400 + 0.5))
		f.id = index
		f.d = n:Dot(f.c)
		f.r = math.sqrt(f.hu * f.hu + f.hv * f.hv)
		local bucket = buckets[key]
		if not bucket then
			bucket = {}
			buckets[key] = bucket
		end
		table.insert(bucket, f)
	end
	local report = {}
	local growth: {[BasePart]: {number}} = {}
	local work = 0
	for _, bucket in pairs(buckets) do
		table.sort(bucket, function(x, y)
			return x.d < y.d
		end)
		local i = 1
		while i <= #bucket do
			local j = i
			while j < #bucket and bucket[j + 1].d - bucket[j].d < sep * 3 do
				j += 1
			end
			if j > i then
				-- Grosse Flaechen bleiben liegen, kleinere weichen nach aussen aus
				local cluster = table.move(bucket, i, j, 1, {})
				table.sort(cluster, function(x, y)
					if x.area ~= y.area then
						return x.area > y.area
					end
					if x.d ~= y.d then
						return x.d < y.d
					end
					return x.id < y.id
				end)
				local placed = {}
				for _, f in ipairs(cluster) do
					local hits = {}
					for _, g in ipairs(placed) do
						if g.part ~= f.part and math.abs(g.final - f.d) < sep * 3 + 0.001
							and not (f.look ~= nil and f.look == g.look and f.smooth and g.smooth)
							and (f.c - g.c).Magnitude < f.r + g.r and faceOverlap(f, g) then
							table.insert(hits, g)
						end
					end
					work += #placed
					if work > 60000 then
						work = 0
						if o.yield then
							task.wait()
						end
					end
					local target = f.d
					for _ = 1, #hits + 1 do
						local moved = false
						for _, g in ipairs(hits) do
							if math.abs(target - g.final) < sep * 0.5 then
								target = g.final + sep
								moved = true
							end
						end
						if not moved then
							break
						end
					end
					f.final = target
					table.insert(placed, f)
					if target > f.d + 1e-5 then
						table.insert(report, {part = f.part, axis = f.axis, sign = f.sign, grow = target - f.d, with = hits[1] and hits[1].part})
						local g = growth[f.part]
						if not g then
							g = {0, 0, 0, 0, 0, 0}
							growth[f.part] = g
						end
						local slot = (f.axis - 1) * 2 + (if f.sign > 0 then 2 else 1)
						g[slot] = math.max(g[slot], target - f.d)
					end
				end
			end
			i = j + 1
		end
	end
	return report, growth
end

-- Gibt alle Korrekturen zurueck. Ohne dryRun wird angewendet und so lange wiederholt, bis
-- keine Ueberlappung mehr da ist (gewachsene Kanten koennen neue, schmale Streifen bilden).
function PartKit.separate(root: Instance, opts: any?): ({any}, {[BasePart]: {number}})
	local o = opts or {}
	if o.dryRun then
		return separatePass(root, o)
	end
	local reports, total = {}, {}
	local frozen: {[Instance]: boolean} = {}
	local pass = table.clone(o)
	pass.skip = function(part: Instance): boolean
		return frozen[part] == true or (o.skip ~= nil and o.skip(part))
	end
	for _ = 1, 4 do
		local report, growth = separatePass(root, pass)
		if #report == 0 then
			break
		end
		for part, g in pairs(growth) do
			if isJointed(part) then
				part.Size += Vector3.new(2 * math.max(g[1], g[2]), 2 * math.max(g[3], g[4]), 2 * math.max(g[5], g[6]))
				frozen[part] = true
			else
				local grow, shift = PartKit.growthLocal(g)
				local cf = part.CFrame
				part.Size += grow
				part.CFrame = cf * CFrame.new(shift)
			end
			local sum = total[part]
			if not sum then
				sum = {0, 0, 0, 0, 0, 0}
				total[part] = sum
			end
			for k = 1, 6 do
				sum[k] += g[k]
			end
		end
		table.move(report, 1, #report, #reports + 1, reports)
	end
	return reports, total
end

return PartKit
