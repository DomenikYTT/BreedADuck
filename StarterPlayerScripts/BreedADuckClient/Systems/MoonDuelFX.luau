-- Eclipse choreography: scene-clock driven, client-only, no uploaded assets.
local FX = {}
local TAU = math.pi * 2
local GOLD = Color3.fromRGB(255, 203, 108)
local VIOLET = Color3.fromRGB(166, 100, 255)
local WHITE = Color3.fromRGB(242, 234, 255)

local function ribbon(parent, color, count, width)
	local points, beams = {}, {}
	local gradient = ColorSequence.new(color, WHITE)
	local opacity = NumberSequence.new(0.15)
	for i = 1, count + 1 do
		local a = Instance.new("Attachment")
		a.Parent = parent
		points[i] = a
	end
	for i = 1, count do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = points[i], points[i + 1]
		b.Color = gradient
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 1.4
		b.Width0, b.Width1 = width, width
		b.Transparency = opacity
		b.Parent = parent
		beams[i] = b
	end
	return {points = points, beams = beams, width = width}
end

local function dispose(r)
	for _, b in ipairs(r.beams) do b:Destroy() end
	for _, a in ipairs(r.points) do a:Destroy() end
end

function FX.new(ctx)
	local self = {}
	local scene = ctx.scene
	-- Two complementary crescents trace an orbital eclipse around the contact point.
	function self.eclipse(center, life, radius, vertical)
		local bands = {
			ribbon(ctx.anchor, GOLD, 18, 0.18),
			ribbon(ctx.anchor, VIOLET, 18, 0.18),
		}
		local elapsed = 0
		local lastFade = -1
		local axis = if vertical then CFrame.Angles(math.rad(68), 0, math.rad(-18)) else CFrame.identity
		scene:every(function(dt)
			if not ctx.anchor.Parent then return false end
			elapsed += dt
			local t = math.clamp(elapsed / life, 0, 1)
			local fade = math.clamp(t / 0.12, 0, 1) * math.clamp((1 - t) / 0.24, 0, 1)
			local opacity = if fade ~= lastFade then NumberSequence.new(0.12 + (1 - fade) * 0.88) else nil
			lastFade = fade
			local r = radius * (0.72 + math.sin(t * math.pi) * 0.28)
			for j, band in ipairs(bands) do
				local phase = elapsed * (if j == 1 then 1.6 else -1.2) + (j - 1) * math.pi
				for i, a in ipairs(band.points) do
					local theta = phase + (i - 1) / (#band.points - 1) * math.pi * 1.45
					a.Position = center + axis:VectorToWorldSpace(Vector3.new(math.cos(theta) * r, math.sin(theta * 2 + phase) * 0.5, math.sin(theta) * r))
				end
				if opacity then
					for i, b in ipairs(band.beams) do
					local taper = math.sin(i / (#band.beams + 1) * math.pi)
					b.Width0, b.Width1 = band.width * fade * taper, band.width * fade * taper
					b.Transparency = opacity
					end
				end
			end
			if t >= 1 then for _, b in ipairs(bands) do dispose(b) end return false end
			return true
		end)
	end

	function self.afterimage(duck, color)
		local ghost = duck.model:Clone()
		ghost.Name = "EclipseAfterimage"
		local parts = {}
		for _, item in ipairs(ghost:GetDescendants()) do
			if item:IsA("BasePart") then
				item.Anchored = true
				item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
				item.CastShadow = false
				item.Color = color
				item.Material = Enum.Material.SmoothPlastic
				item.Transparency = math.max(0.72, item.Transparency)
				table.insert(parts, {part = item, base = item.Transparency})
			elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Light") then
				item:Destroy()
			end
		end
		ghost.Parent = ctx.fx
		scene:animate(0.28, function(a)
			if not ghost.Parent then return end
			for _, p in ipairs(parts) do p.part.Transparency = p.base + (1 - p.base) * a end
			if a >= 1 then ghost:Destroy() end
		end)
	end

	-- Helical filaments rise around the existing star pillar rather than hiding it in bloom.
	function self.pillar(center, life)
		local strands = {}
		for j = 1, (if ctx.fxScale < 1 then 2 else 3) do
			strands[j] = ribbon(ctx.anchor, if j == 2 then VIOLET else GOLD, 24, 0.22)
		end
		local elapsed = 0
		scene:every(function(dt)
			if not ctx.anchor.Parent then return false end
			elapsed += dt
			local t = math.clamp(elapsed / life, 0, 1)
			local fade = math.min(1, t * 10, (1 - t) * 5)
			for j, band in ipairs(strands) do
				for i, a in ipairs(band.points) do
					local u = (i - 1) / (#band.points - 1)
					local theta = u * TAU * 1.6 - elapsed * 4 + j * TAU / #strands
					local r = (10 + u * 5) * (0.8 + fade * 0.2)
					a.Position = center + Vector3.new(math.cos(theta) * r, 1 + u * 85, math.sin(theta) * r)
				end
				for _, b in ipairs(band.beams) do
					b.Width0, b.Width1 = 0.22 * fade, 0.22 * fade
				end
			end
			if t >= 1 then for _, b in ipairs(strands) do dispose(b) end return false end
			return true
		end)
	end
	function self.levitate(center, radius, life, power)
		local rocks = {}
		local count = math.floor((power > 1.5 and 18 or 10) * ctx.fxScale)
		for i = 1, count do
			local theta = i / count * TAU + ctx.rng:NextNumber(-0.15, 0.15)
			local r = radius * ctx.rng:NextNumber(0.85, 1.2)
			local size = ctx.rng:NextNumber(0.5, 1.2) * math.min(power, 1.8)
			local stone = Instance.new("Part")
			stone.Name = "LevitatingMoonStone"
			stone.Anchored = true
			stone.CanCollide, stone.CanTouch, stone.CanQuery = false, false, false
			stone.Size = Vector3.new(size * 1.3, size * 0.8, size)
			stone.Material = Enum.Material.Slate
			stone.Color = Color3.fromRGB(124, 127, 150):Lerp(Color3.fromRGB(173, 176, 193), ctx.rng:NextNumber())
			stone.CastShadow = true
			local position = center + Vector3.new(math.cos(theta) * r, -size * 0.7, math.sin(theta) * r)
			stone.Position = position
			stone.Parent = ctx.fx
			table.insert(rocks, {part = stone, theta = theta, r = r, size = size, lift = ctx.rng:NextNumber(2.3, 6) * power, spin = ctx.rng:NextNumber(-1.5, 1.5), phase = ctx.rng:NextNumber(0, TAU)})
		end
		local elapsed = 0
		scene:every(function(dt)
			if not ctx.fx.Parent then return false end
			elapsed += dt
			local t = math.clamp(elapsed / life, 0, 1)
			local rise = math.min(1, elapsed / 0.35)
			local fall = math.clamp((elapsed - (life - 0.65)) / 0.65, 0, 1)
			-- Steine direkt vor der Linse ausblenden (unter 6 Studs unsichtbar, ab 12 voll sichtbar)
			local eye = workspace.CurrentCamera.CFrame.Position
			for _, rock in ipairs(rocks) do
				local theta = rock.theta + elapsed * 0.09 * rock.spin
				local y = (-rock.size * 0.7 + rock.lift * (1 - (1 - rise) ^ 3) + math.sin(elapsed * 2 + rock.phase) * 0.25 * rise) * (1 - fall * fall)
				local spot = center + Vector3.new(math.cos(theta) * rock.r, y, math.sin(theta) * rock.r)
				rock.part.CFrame = CFrame.new(spot) * CFrame.Angles(elapsed * rock.spin * 0.3, rock.phase + elapsed * 0.4, elapsed * rock.spin * 0.22)
				rock.part.LocalTransparencyModifier = 1 - math.clamp(((spot - eye).Magnitude - 6) / 6, 0, 1)
				if t > 0.9 then rock.part.Transparency = (t - 0.9) / 0.1 end
			end
			if t >= 1 then for _, rock in ipairs(rocks) do rock.part:Destroy() end return false end
			return true
		end)
	end

	function self.lightning(center, color, power)
		local bolts = {}
		for j = 1, (if ctx.fxScale < 1 then 2 else 4) do
			local band = ribbon(ctx.anchor, color, 5, 0.08 * power)
			local direction = Vector3.new(ctx.rng:NextNumber(-1, 1), ctx.rng:NextNumber(-0.2, 1), ctx.rng:NextNumber(-1, 1)).Unit
			for i, point in ipairs(band.points) do
				local u = (i - 1) / (#band.points - 1)
				point.Position = center + direction * u * (4 + power * 3) + Vector3.new(ctx.rng:NextNumber(-0.7, 0.7), ctx.rng:NextNumber(-0.7, 0.7), ctx.rng:NextNumber(-0.7, 0.7)) * math.sin(u * math.pi)
			end
			table.insert(bolts, band)
		end
		scene:animate(0.16, function(_, t)
			local opacity = NumberSequence.new(t)
			for _, band in ipairs(bolts) do for _, beam in ipairs(band.beams) do beam.Transparency = opacity end end
			if t >= 1 then for _, band in ipairs(bolts) do dispose(band) end end
		end)
	end


	return self
end

return FX