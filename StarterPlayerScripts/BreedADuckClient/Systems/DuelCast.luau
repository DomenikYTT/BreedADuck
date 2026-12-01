local PartKit=require(game.ReplicatedStorage.BreedADuck.Build.PartKit)
local VFX=require(script.Parent.MoonDuelVFX)
local V3,CF,Angles,rad,rgb=Vector3.new,CFrame.new,CFrame.Angles,math.rad,Color3.fromRGB
local GOLD = rgb(255, 206, 92)
local GOLD_HOT = rgb(255, 242, 196)
local VIOLET = rgb(168, 84, 255)
local VIOLET_HOT = rgb(234, 204, 255)
local function seq(...: number): NumberSequence
	local values = {...}
	local points = {}
	for i, value in ipairs(values) do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / math.max(1, #values - 1), value))
	end
	if #points == 1 then
		return NumberSequence.new(values[1])
	end
	return NumberSequence.new(points)
end
local STAR_DUCK = {
	id = "duel_star", name = "Sternen-Ente", rarity = "Legendary", size = 1.35,
	look = {
		body = rgb(250, 248, 255), belly = rgb(234, 236, 255), head = rgb(250, 248, 255), wing = rgb(255, 210, 104),
		beak = rgb(255, 166, 46), feet = rgb(255, 166, 46),
		hat = "crest", hatColor = rgb(255, 204, 70),
		cape = rgb(46, 64, 168), collar = rgb(255, 212, 96),
		sparkle = rgb(255, 236, 160), glow = rgb(255, 214, 140),
	},
}
local SHADOW_DUCK = {
	id = "duel_shadow", name = "Schatten-Ente", rarity = "Secret", size = 1.35,
	look = {
		body = rgb(76, 64, 104), belly = rgb(100, 82, 140), head = rgb(76, 64, 104), wing = rgb(62, 50, 88),
		beak = rgb(140, 92, 255), feet = rgb(140, 92, 255),
		hat = "horns", hatColor = rgb(176, 96, 255),
		eyes = rgb(206, 120, 255), brows = true, browColor = rgb(96, 44, 160), noCheeks = true,
		cape = rgb(80, 24, 128), collar = rgb(54, 46, 80),
		aura = "void", glow = rgb(160, 84, 255),
	},
}

local function buildSword(ctx: any, kind: string, duck: any, scale: number?): any
	local s = duck.rig.size * (scale or 1)
	local star = kind == "star"
	local model = Instance.new("Model")
	model.Name = if star then "StarBlade" else "ShadowBlade"
	model.Parent = ctx.set
	local list, offsets = {}, {}
	local function add(size: Vector3, offset: CFrame, color: Color3, material: string): BasePart
		local part = PartKit.base(size * s, color, material)
		part.Parent = model
		table.insert(list, part)
		table.insert(offsets, offset.Rotation + offset.Position * s)
		return part
	end
	-- Klingen aus Blender: Klinge, Leuchtkante, Parierstange, Griff mit Wicklung, Knauf
	local prefix = if star then "Star" else "Shadow"
	if VFX.has(prefix .. "Blade") then
		local edge = if star then GOLD else VIOLET
		local specs = {
			{"Blade", if star then rgb(255, 240, 200) else rgb(34, 24, 58), Enum.Material.Metal},
			{"Edge", if star then GOLD_HOT else VIOLET, Enum.Material.Neon},
			{"Guard", if star then rgb(255, 196, 64) else rgb(64, 46, 104), Enum.Material.Metal},
			{"Grip", if star then rgb(46, 64, 168) else rgb(26, 22, 40), Enum.Material.Fabric},
			{"Pommel", edge, Enum.Material.Neon},
		}
		local blade
		for _, spec in ipairs(specs) do
			local part, base, off = VFX.mesh(prefix .. spec[1], spec[2], spec[3], model)
			if part then
				part.Size = base * s
				if spec[1] == "Blade" then
					part.Reflectance = if star then 0.25 else 0.1
					blade = part
				end
				table.insert(list, part)
				table.insert(offsets, CF(off * s))
			end
		end
		local tip = 5.5
		local a0 = Instance.new("Attachment")
		a0.Position = V3(0, -2.0 * s, 0)
		a0.Parent = blade
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, 2.4 * s, 0)
		a1.Parent = blade
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.18
		trail.MinLength = 0.02
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Texture = VFX.texture("streak")
		trail.TextureMode = Enum.TextureMode.Stretch
		trail.Color = ColorSequence.new(if star then GOLD_HOT else VIOLET_HOT, edge)
		trail.Transparency = seq(0, 1)
		trail.Parent = blade
		local light = Instance.new("PointLight")
		light.Color = edge
		light.Range = 10
		light.Brightness = 0.45
		light.Shadows = false
		light.Parent = blade
		return {
			kind = kind, duck = duck, model = model, parts = list, offsets = offsets, cframes = table.create(#list, CFrame.identity),
			blade = blade, light = light, trail = trail, color = edge, hot = if star then GOLD_HOT else VIOLET_HOT,
			pose = {pitch = rad(-55), yaw = rad(-15), roll = 0}, length = tip * s, anim = nil,
		}
	end
	local length = 4.4
	local bladeColor = if star then GOLD_HOT else rgb(36, 24, 60)
	local edgeColor = if star then GOLD else VIOLET
	local guardColor = if star then rgb(255, 196, 64) else rgb(72, 52, 112)
	local gripColor = if star then rgb(46, 64, 168) else rgb(26, 22, 40)
	add(V3(0.24, 1.0, 0.24), CF(0, -0.2, 0), gripColor, "SmoothPlastic")
	add(V3(0.38, 0.38, 0.38), CF(0, -0.78, 0) * Angles(rad(45), 0, rad(45)), guardColor, "Metal")
	add(V3(1.36, 0.22, 0.36), CF(0, 0.38, 0), guardColor, "Metal")
	add(V3(0.3, 0.3, 0.3), CF(0, 0.38, -0.2) * Angles(0, 0, rad(45)), edgeColor, "Neon")
	local blade = add(V3(0.16, length, 0.42), CF(0, 0.5 + length / 2, 0), bladeColor, if star then "Neon" else "SmoothPlastic")
	if not star then
		add(V3(0.1, length, 0.1), CF(0, 0.5 + length / 2, -0.24), edgeColor, "Neon")
		add(V3(0.1, length, 0.1), CF(0, 0.5 + length / 2, 0.24), edgeColor, "Neon")
	end
	add(V3(0.16, 0.42, 0.42), CF(0, 0.5 + length, 0) * Angles(rad(45), 0, 0), bladeColor, if star then "Neon" else "SmoothPlastic")
	-- Leuchtspur der Klinge (beim Schlagen ein Bogen aus Licht)
	local a0 = Instance.new("Attachment")
	a0.Position = V3(0, (-length / 2 + 0.4) * s, 0)
	a0.Parent = blade
	local a1 = Instance.new("Attachment")
	a1.Position = V3(0, (length / 2 + 0.3) * s, 0)
	a1.Parent = blade
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.16
	trail.MinLength = 0.02
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(if star then GOLD_HOT else VIOLET_HOT, edgeColor)
	trail.Transparency = seq(0.05, 1)
	trail.Parent = blade
	local light = Instance.new("PointLight")
	light.Color = edgeColor
	light.Range = 9
	light.Brightness = 0.3
	light.Shadows = false
	light.Parent = blade
	return {
		kind = kind, duck = duck, model = model, parts = list, offsets = offsets, cframes = table.create(#list, CFrame.identity),
		blade = blade, light = light, trail = trail, color = edgeColor, hot = if star then GOLD_HOT else VIOLET_HOT,
		pose = {pitch = rad(-55), yaw = rad(-15), roll = 0}, length = (0.5 + length + 0.3) * s, anim = nil,
	}
end
local function swordFrame(sword: any): CFrame
	local rig = sword.duck.rig
	local s = rig.size * rig.scale
	local body = rig.nodes[2]
	local wing = rig.nodes[6]
	local grip = (wing * CF(0.35 * s, -0.95 * s, -0.55 * s)).Position
	local p = sword.pose
	local frame = CF(grip) * body.Rotation * Angles(0, p.yaw, 0) * Angles(p.pitch, 0, p.roll)
	if sword.contact and (sword.contactWeight or 0) > 0 then
		local delta = sword.contact - grip
		if delta.Magnitude > 0.01 then
			local up = delta.Unit
			local right = V3(0, 1, 0):Cross(up)
			if right.Magnitude < 0.01 then right = V3(0, 0, 1):Cross(up) end
			frame = frame:Lerp(CFrame.fromMatrix(grip, right.Unit, up), sword.contactWeight)
		end
	end
	return frame
end
local function placeSwords(ctx: any)
	for _, sword in ipairs(ctx.swords) do
		if sword.model.Parent and not sword.duck.dead then
			local frame = swordFrame(sword)
			for i, offset in ipairs(sword.offsets) do
				sword.cframes[i] = frame * offset
			end
			workspace:BulkMoveTo(sword.parts, sword.cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end
return {star=STAR_DUCK,shadow=SHADOW_DUCK,buildSword=buildSword,swordFrame=swordFrame,placeSwords=placeSwords}