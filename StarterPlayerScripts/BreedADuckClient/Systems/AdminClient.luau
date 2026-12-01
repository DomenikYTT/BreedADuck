-- Admin-Effekte auf dem Client: Fliegen, Noclip, Geschenke, Durchsagen, Coin-Regen,
-- Party-Modus, Enten-Regen und Hochschleudern. Ausgeloest wird alles nur vom Server
-- (Attribute am eigenen Spieler bzw. Fx-Ereignisse aus dem AdminService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Remotes = Root:WaitForChild("Remotes")
local DuckData = require(Root.Shared.DuckData)
local EggData = require(Root.Shared.EggData)
local Rarities = require(Root.Shared.Rarities)
local Format = require(Root.Shared.Format)
local DuckBuilder = require(Root.Build.DuckBuilder)

local DisplayText = require(Root.Shared:WaitForChild("DisplayText"))

local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.Fx)

local AdminClient = {}

local LocalPlayer = Players.LocalPlayer
local FLY_SPEED = 70
local FLY_BOOST = 2.6

local function hud(): any
	return require(script.Parent.Parent.UI.Hud)
end

local function kit(): any
	return require(script.Parent.Parent.UI.Kit)
end

local function body(): (Model?, BasePart?, Humanoid?)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end

-- Fliegen --------------------------------------------------------------------------------
local fly = {connection = nil :: RBXScriptConnection?, parts = {} :: {Instance}}
local controls: any = nil

-- Bewegungswunsch (vor/zurueck, links/rechts) von Tastatur, Gamepad oder Touch-Stick
local function moveInput(humanoid: Humanoid): (number, number)
	if controls == nil then
		local ok, module = pcall(function()
			return require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)):GetControls()
		end)
		controls = ok and module or false
	end
	if controls then
		local vector = controls:GetMoveVector()
		return -vector.Z, vector.X
	end
	local camera = workspace.CurrentCamera
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		return 0, 0
	end
	flat = flat.Unit
	local move = humanoid.MoveDirection
	return move:Dot(flat), move:Dot(Vector3.new(-flat.Z, 0, flat.X))
end

local function stopFly()
	local wasFlying = fly.connection ~= nil
	if fly.connection then
		fly.connection:Disconnect()
		fly.connection = nil
	end
	for _, instance in ipairs(fly.parts) do
		instance:Destroy()
	end
	table.clear(fly.parts)
	local _, _, humanoid = body()
	if humanoid and wasFlying then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

local function startFly()
	stopFly()
	local _, root, humanoid = body()
	if not root or not humanoid then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "AdminFly"
	attachment.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "AdminFlyVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.MaxForce = 1e7
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "AdminFlyAlign"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e7
	align.Responsiveness = 25
	align.CFrame = root.CFrame.Rotation
	align.Parent = root
	fly.parts = {attachment, velocity, align}
	humanoid.PlatformStand = true

	local current = Vector3.zero
	fly.connection = RunService.RenderStepped:Connect(function(deltaTime: number)
		if not root.Parent or not humanoid.Parent then
			stopFly()
			return
		end
		local camera = workspace.CurrentCamera
		local look = camera.CFrame.LookVector
		local forward, right = moveInput(humanoid)
		local up = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or humanoid.Jump then
			up += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			up -= 1
		end
		local direction = look * forward + camera.CFrame.RightVector * right + Vector3.yAxis * up
		if direction.Magnitude > 1 then
			direction = direction.Unit
		end
		local speed = FLY_SPEED * (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and FLY_BOOST or 1)
		current = current:Lerp(direction * speed, math.clamp(deltaTime * 6, 0, 1))
		velocity.VectorVelocity = current
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			local tilt = -math.clamp(forward, -1, 1) * 0.3
			align.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit) * CFrame.Angles(tilt, 0, 0)
		end
	end)
end

local function refreshFly(announce: boolean)
	if LocalPlayer:GetAttribute("AdminFly") then
		startFly()
		if announce then
			hud().notify("Fliegen an: WASD steuern, Leertaste hoch, Strg/Q runter, Shift schneller.", "info")
		end
	else
		stopFly()
	end
end

-- Noclip ---------------------------------------------------------------------------------
local noclip = {connection = nil :: RBXScriptConnection?, saved = {} :: {[BasePart]: boolean}}

local function setNoclip(on: boolean)
	if noclip.connection then
		noclip.connection:Disconnect()
		noclip.connection = nil
	end
	for part, value in pairs(noclip.saved) do
		if part.Parent then
			part.CanCollide = value
		end
	end
	table.clear(noclip.saved)
	if not on then
		return
	end
	noclip.connection = RunService.Stepped:Connect(function()
		local character = LocalPlayer.Character
		if not character then
			return
		end
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				if noclip.saved[part] == nil then
					noclip.saved[part] = true
				end
				part.CanCollide = false
			end
		end
	end)
end

-- Effekte -----------------------------------------------------------------------------------
local handlers = {}

local function burstAtCharacter(color: Color3, rarity: string?)
	local _, root = body()
	if root then
		Fx.starBurst(root.Position + Vector3.new(0, 4, 0), color, rarity or "Rare")
	end
end

function handlers.adminGift(payload: any)
	local Hud = hud()
	local fromOther = payload.fromId ~= LocalPlayer.UserId
	if payload.kind == "coins" then
		Hud.coinPopup(payload.amount, true)
		local viewport = workspace.CurrentCamera.ViewportSize
		Hud.flyCoins(Vector2.new(viewport.X / 2, viewport.Y * 0.5), 14)
		Sfx.ui("claim")
		if fromOther then
			Hud.notify(payload.from .. " hat dir " .. Format.short(payload.amount) .. " Coins geschenkt!", "gold")
		end
	elseif payload.kind == "egg" then
		local egg = EggData.hatch(payload.egg)
		Sfx.ui("buy")
		burstAtCharacter(egg and egg.glow or Color3.fromRGB(255, 220, 120))
		if fromOther and egg then
			Hud.notify(payload.from .. " hat dir " .. payload.amount .. "x " .. egg.name .. " geschenkt!", "gold")
		end
	elseif payload.kind == "pet" then
		local PetData = require(game:GetService("ReplicatedStorage").BreedADuck.Shared.PetData)
		local pet = PetData.get(payload.pet)
		local rarity = pet and Rarities.get(pet.rarity)
		Sfx.ui("claim")
		burstAtCharacter(rarity and rarity.color or Color3.new(1, 1, 1), pet and pet.rarity)
		if fromOther and pet then
			Hud.notify(payload.from .. " hat dir " .. (payload.amount or 1) .. "x " .. pet.name .. " geschenkt!", "rare")
		end
	elseif payload.kind == "duck" then
		local def = DuckData.get(payload.duck)
		local rarity = def and Rarities.get(def.rarity)
		Sfx.ui("claim")
		burstAtCharacter(rarity and rarity.color or Color3.new(1, 1, 1), def and def.rarity)
		if fromOther and def then
			Hud.notify(payload.from .. " hat dir " .. def.name .. (payload.shiny and " (Shiny)" or "") .. " geschenkt!", "rare")
		end
	end
end




-- Neustart-Timer: bleibt stehen und zaehlt runter. Daten kommen als Attribute von Root.
local restartBanner: Frame? = nil
local restartTexts: {heading: TextLabel?, from: TextLabel?, body: TextLabel?} = {}
local restartToken = 0

local function formatCountdown(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

-- Absender und Grundtext getrennt: mit Key wird uebersetzt, sonst der Rohtext vom Server verwendet
local function resolveRestartFrom(): string
	local fromKey = Root:GetAttribute("RestartTimerFromKey")
	if type(fromKey) == "string" then
		return DisplayText.t(fromKey)
	end
	return tostring(Root:GetAttribute("RestartTimerFrom") or "Server")
end

local function resolveRestartText(): string
	local textKey = Root:GetAttribute("RestartTimerTextKey")
	if type(textKey) == "string" then
		return DisplayText.t(textKey)
	end
	return tostring(Root:GetAttribute("RestartTimerText") or "")
end

-- Texte im bestehenden Banner neu setzen (Sprachwechsel)
local function applyRestartTexts()
	if restartTexts.heading then
		restartTexts.heading.Text = DisplayText.t("warnings.restart")
	end
	if restartTexts.from then
		restartTexts.from.Text = resolveRestartFrom()
	end
	if restartTexts.body then
		restartTexts.body.Text = resolveRestartText()
	end
end

-- Texte im bestehenden Banner neu setzen (Sprachwechsel)
local function applyRestartTexts()
	if restartTexts.heading then
		restartTexts.heading.Text = DisplayText.t("warnings.restart")
	end
	if restartTexts.body then
		restartTexts.body.Text = resolveRestartBody()
	end
end

local function removeRestartBanner()
	restartToken += 1
	restartTexts = {}
	if restartBanner then
		local old = restartBanner
		restartBanner = nil
		old:Destroy()
	end
end

local function refreshRestartTimer(playSound: boolean)
	removeRestartBanner()
	local token = restartToken

	local endsAt = Root:GetAttribute("RestartTimerEnd")
	if type(endsAt) ~= "number" then
		return
	end

	task.spawn(function()
		local Hud, Kit = hud(), kit()
		-- Beim Join ist das HUD evtl. noch nicht da
		local gui = Hud.gui()
		for _ = 1, 60 do
			if gui or token ~= restartToken then
				break
			end
			task.wait(0.5)
			gui = Hud.gui()
		end
		if not gui or token ~= restartToken then
			return
		end

		local holder = Kit.frame({
			Name = "RestartTimer", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -120),
			Size = UDim2.fromOffset(620, 92), ZIndex = 34, Parent = gui,
		})
		restartBanner = holder
		Kit.scaled(holder)
		local brick = Kit.brick({
			Color = Color3.fromRGB(104, 50, 62), Size = UDim2.fromScale(1, 1), Radius = 20, Lip = 6, Studs = 8,
			ZIndex = 34, Parent = holder,
		})
		local pal = brick.Palette
		Kit.icon("crown", {Position = UDim2.fromOffset(14, 2), Size = UDim2.fromOffset(44, 44), Parent = brick.Body})

		-- Kopfzeile: [Icon] Ueberschrift | Absender (Mitte) | Countdown
		local heading = Kit.title({
			Name = "RestartHeading", Text = DisplayText.t("warnings.restart"), TextSize = 20,
			FontFace = Kit.Theme.Font.Display, TextColor3 = Kit.Theme.UI.Primary, TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(66, 4), Size = UDim2.fromOffset(200, 38), Parent = brick.Body,
		})
		Kit.stroke(heading, pal.deep, 2.5, 0)
		local countdown = Kit.title({
			Name = "RestartCountdown", Text = formatCountdown(endsAt - workspace:GetServerTimeNow()), TextSize = 28,
			FontFace = Kit.Theme.Font.Display, TextColor3 = Kit.Theme.UI.White, TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 4), Size = UDim2.fromOffset(120, 38),
			Parent = brick.Body,
		})
		Kit.stroke(countdown, pal.deep, 2.5, 0)
		-- Mitte: zwischen Ueberschrift (endet bei 266) und Countdown (beginnt bei Breite - 138)
		local fromLabel = Kit.title({
			Name = "RestartFrom", Text = resolveRestartFrom(), TextSize = 15, FontFace = Kit.Theme.Font.Bold,
			TextColor3 = Kit.Theme.UI.White, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(270, 4), Size = UDim2.new(1, -(270 + 142), 0, 38), Parent = brick.Body,
		})

		local sheet = Kit.new("Frame", {
			BackgroundColor3 = pal.paper, Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 1, -54), Parent = brick.Body,
		})
		Kit.corner(sheet, 14)
		local bodyLabel = Kit.title({
			Name = "RestartText", Text = resolveRestartText(), TextSize = 17, FontFace = Kit.Theme.Font.Bold,
			TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = sheet,
		})
		restartTexts = {heading = heading, from = fromLabel, body = bodyLabel}

		if playSound then
			Sfx.play("ding", 1.12, 1.2)
			task.delay(0.28, Sfx.play, "ding", 0.84, 1.2)
		end
		TweenService:Create(holder, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 8),
		}):Play()

		-- Countdown aktualisieren, bis der Banner entfernt wird
		while token == restartToken and holder.Parent do
			local remaining = endsAt - workspace:GetServerTimeNow()
			if remaining > 0 then
				countdown.Text = formatCountdown(remaining)
				countdown.TextColor3 = remaining <= 60 and Color3.fromRGB(255, 120, 120) or Kit.Theme.UI.White
			else
				countdown.Text = DisplayText.t("warnings.restartNow")
				countdown.TextColor3 = Color3.fromRGB(255, 120, 120)
			end
			task.wait(0.25)
		end
	end)
end

-- Mehrere Attribute werden im selben Frame gesetzt: nur einmal neu aufbauen
local restartRefreshQueued = false
local function queueRestartRefresh()
	if restartRefreshQueued then
		return
	end
	restartRefreshQueued = true
	task.defer(function()
		restartRefreshQueued = false
		refreshRestartTimer(true)
	end)
end




-- Durchsage: grosser Spielstein-Banner oben in der Mitte
local announcement: Frame? = nil
function handlers.adminAnnounce(payload: any)
	local Hud, Kit = hud(), kit()
	local gui = Hud.gui()
	if not gui then
		return
	end
	if announcement then
		announcement:Destroy()
	end
	local holder = Kit.frame({
		Name = "AdminAnnouncement", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -190),
		Size = UDim2.fromOffset(640, 134), ZIndex = 35, Parent = gui,
	})
	announcement = holder
	Kit.scaled(holder)
	local brick = Kit.brick({Color = Color3.fromRGB(58, 54, 88), Size = UDim2.fromScale(1, 1), Radius = 20, Lip = 6, Studs = 8, ZIndex = 35, Parent = holder})
	local pal = brick.Palette
	Kit.icon("crown", {Position = UDim2.fromOffset(14, 2), Size = UDim2.fromOffset(44, 44), Parent = brick.Body})
	local heading = Kit.title({
		Text = "DURCHSAGE", TextSize = 22, FontFace = Kit.Theme.Font.Display, TextColor3 = Kit.Theme.UI.Primary,
		Position = UDim2.fromOffset(66, 4), Size = UDim2.new(0.5, 0, 0, 38), Parent = brick.Body,
	})
	Kit.stroke(heading, pal.deep, 2.5, 0)
	Kit.title({
		Text = "von " .. tostring(payload.from), TextSize = 15, TextColor3 = Kit.Theme.UI.White, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 4), Size = UDim2.new(0.45, 0, 0, 38), Parent = brick.Body,
	})
	local sheet = Kit.new("Frame", {BackgroundColor3 = pal.paper, Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 1, -54), Parent = brick.Body})
	Kit.corner(sheet, 14)
	Kit.title({
		Name = "PlayerAnnouncement", Text = tostring(payload.text), TextSize = 21, FontFace = Kit.Theme.Font.Bold, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = sheet,
	})
	Sfx.play("ding", 1.12, 1.2)
	task.delay(0.28, Sfx.play, "ding", 0.84, 1.2)
	TweenService:Create(holder, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0.5, 0, 0, restartBanner and 108 or 74)}):Play()
	task.delay(8, function()
		if holder.Parent then
			local away = TweenService:Create(holder, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(0.5, 0, 0, -190)})
			away.Completed:Once(function()
				holder:Destroy()
			end)
			away:Play()
		end
	end)
end

-- Coin-Regen: Banner, fliegende Muenzen im HUD und echte Muenzen, die um einen herum fallen
function handlers.adminCoinRain(payload: any)
	local Hud = hud()
	Hud.banner("COIN-REGEN!", tostring(payload.from) .. " schenkt allen " .. Format.short(payload.amount) .. " Coins", Color3.fromRGB(255, 204, 52), 6)
	Hud.coinPopup(payload.amount, true)
	Sfx.ui("claim")
	local viewport = workspace.CurrentCamera.ViewportSize
	for wave = 0, 3 do
		task.delay(wave * 0.3, function()
			Hud.flyCoins(Vector2.new(viewport.X * (0.2 + wave * 0.2), viewport.Y * 0.18), 8)
		end)
	end
	local _, root = body()
	if not root then
		return
	end
	local origin = root.Position
	local random = Random.new()
	for index = 1, 46 do
		task.delay(index * 0.035, function()
			local coin = Instance.new("Part")
			coin.Name = "AdminCoin"
			coin.Shape = Enum.PartType.Cylinder
			coin.Size = Vector3.new(0.35, 2, 2)
			coin.Material = Enum.Material.Metal
			coin.Color = Color3.fromRGB(255, 204, 52)
			coin.CanTouch = false
			coin.CanQuery = false
			coin.CFrame = CFrame.new(origin + Vector3.new(random:NextNumber(-26, 26), random:NextNumber(26, 40), random:NextNumber(-26, 26)))
				* CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0)
			coin.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-8, 8), random:NextNumber(-8, 8), random:NextNumber(-8, 8))
			coin.Parent = workspace
			Debris:AddItem(coin, 4.5)
			if index % 5 == 0 then
				Sfx.play("coin", random:NextNumber(0.95, 1.35), 0.35)
			end
		end)
	end
end

-- Party-Modus: Regenbogen-Licht, Konfetti und Sternexplosionen
local party: any = nil
function handlers.adminParty(payload: any)
	if party then
		party.stop()
	end
	local Hud = hud()
	local seconds = math.clamp(payload.seconds or 30, 5, 60)
	Hud.banner("PARTY-MODUS!", tostring(payload.from) .. " schmeißt eine Party", Color3.fromRGB(255, 112, 166), 6)
	Sfx.play("event", 1, 1)
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "AdminParty"
	correction.Saturation = 0.25
	correction.Parent = Lighting
	local colors = {
		Color3.fromRGB(255, 92, 120), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 220, 120),
		Color3.fromRGB(70, 190, 255), Color3.fromRGB(170, 110, 255),
	}
	local running = true
	local started = os.clock()
	local nextBurst = 0
	local connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		correction.TintColor = Color3.fromHSV((t * 0.35) % 1, 0.32, 1)
		if t >= nextBurst then
			nextBurst = t + 1.4
			local _, root = body()
			if root then
				local color = colors[math.random(1, #colors)]
				Fx.confetti(root.Position + Vector3.new(math.random(-10, 10), 10, math.random(-10, 10)), colors, 40)
				Fx.starBurst(root.Position + Vector3.new(math.random(-14, 14), 14, math.random(-14, 14)), color, "Epic")
				Sfx.play("pop", math.random(90, 140) / 100, 0.5)
			end
		end
	end)
	local stop
	stop = function()
		if not running then
			return
		end
		running = false
		connection:Disconnect()
		local fade = TweenService:Create(correction, TweenInfo.new(1.2), {TintColor = Color3.new(1, 1, 1), Saturation = 0})
		fade.Completed:Once(function()
			correction:Destroy()
		end)
		fade:Play()
		if party and party.stop == stop then
			party = nil
		end
	end
	party = {stop = stop}
	task.delay(seconds, stop)
end

-- Enten-Regen: bunte Enten fallen vom Himmel, landen mit Quaken und verpuffen
function handlers.adminDuckRain(payload: any)
	local Hud = hud()
	Hud.banner("ES REGNET ENTEN!", "Ein Geschenk von " .. tostring(payload.from), Color3.fromRGB(255, 199, 44), 6)
	local _, root = body()
	if not root then
		return
	end
	local random = Random.new(payload.seed or os.time())
	local ids = {}
	for _, duck in ipairs(DuckData.List) do
		table.insert(ids, duck.id)
	end
	local folder = Instance.new("Folder")
	folder.Name = "AdminDuckRain"
	folder.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: {Instance} = {folder}
	if LocalPlayer.Character then
		table.insert(exclude, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = exclude
	local origin = root.Position
	for index = 1, math.clamp(payload.count or 24, 1, 40) do
		task.delay(index * 0.11, function()
			local id = ids[random:NextInteger(1, #ids)]
			local x = origin.X + random:NextNumber(-30, 30)
			local z = origin.Z + random:NextNumber(-30, 30)
			local hit = workspace:Raycast(Vector3.new(x, origin.Y + 60, z), Vector3.new(0, -140, 0), params)
			local ground = hit and hit.Position.Y or origin.Y - 3
			local yaw = random:NextNumber(0, math.pi * 2)
			local spin = random:NextNumber(-4, 4)
			local ok, rig = pcall(DuckBuilder.build, id, {})
			if not ok or not rig then
				return
			end
			rig.model.Parent = folder
			local height = 46
			local fall = 1.1
			local started = os.clock()
			local landed = false
			local connection: RBXScriptConnection
			connection = RunService.RenderStepped:Connect(function()
				local t = os.clock() - started
				local y
				if t < fall then
					y = ground + height * (1 - (t / fall) ^ 2)
				else
					if not landed then
						landed = true
						Fx.burst(Vector3.new(x, ground + 1, z), Color3.fromRGB(255, 240, 200), 8)
						if random:NextNumber() < 0.6 then
							Sfx.play("quack", random:NextNumber(0.9, 1.35), 0.55)
						end
					end
					local b = t - fall
					y = ground + math.max(0, 3 * math.sin(math.min(b / 0.45, 1) * math.pi))
					if b > 0.45 then
						connection:Disconnect()
						y = ground
					end
				end
				DuckBuilder.place(rig, CFrame.new(x, y, z) * CFrame.Angles(0, yaw + spin * math.min(t, fall), 0))
			end)
			task.delay(fall + 3.5 + random:NextNumber(0, 1), function()
				if connection.Connected then
					connection:Disconnect()
				end
				Fx.burst(Vector3.new(x, ground + 1.5, z), Color3.fromRGB(255, 255, 255), 10)
				Sfx.play("pop", random:NextNumber(1.1, 1.5), 0.4)
				rig.model:Destroy()
			end)
		end)
	end
	Debris:AddItem(folder, 12)
end

-- Hochschleudern
function handlers.adminLaunch(payload: any)
	local _, root, humanoid = body()
	if not root or not humanoid then
		return
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = Vector3.new(math.random(-30, 30), payload.power or 160, math.random(-30, 30))
	Sfx.play("swish", 0.7, 1.6)
	Fx.starBurst(root.Position, Color3.fromRGB(255, 112, 166), "Rare")
end

function AdminClient.init()
	Remotes:WaitForChild("Fx").OnClientEvent:Connect(function(kind: string, payload: any)
		local handler = handlers[kind]
		if handler then
			local ok, err = pcall(handler, payload or {})
			if not ok then
				warn("[Admin] Effekt " .. kind .. " fehlgeschlagen: " .. tostring(err))
			end
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("AdminFly"):Connect(function()
		refreshFly(true)
	end)
	LocalPlayer:GetAttributeChangedSignal("AdminNoclip"):Connect(function()
		setNoclip(LocalPlayer:GetAttribute("AdminNoclip") == true)
	end)
	LocalPlayer.CharacterAdded:Connect(function(character: Model)
		stopFly()
		character:WaitForChild("HumanoidRootPart", 5)
		character:WaitForChild("Humanoid", 5)
		task.wait(0.2)
		refreshFly(false)
	end)
	
	for _, name in ipairs({"RestartTimerEnd", "RestartTimerText", "RestartTimerFrom", "RestartTimerTextKey", "RestartTimerFromKey"}) do
		Root:GetAttributeChangedSignal(name):Connect(queueRestartRefresh)
	end
	DisplayText.onChanged(applyRestartTexts)
	refreshRestartTimer(false) -- Spieler, die mitten im Countdown joinen
	
	
	refreshFly(false)
	setNoclip(LocalPlayer:GetAttribute("AdminNoclip") == true)
end

return AdminClient
