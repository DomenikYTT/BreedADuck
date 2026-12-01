-- Bots auf dem Client: Idle-Animationen, Blickkontakt, Namensschild, Sprechblasen mit Schreibmaschinen-Effekt
-- und Reaktionen auf das Spielgeschehen (Verkauf, Kauf, seltene Schluepfe, Events).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local NpcData = require(Root.Shared.NpcData)
local Theme = require(Root.Shared.Theme)
local Sfx = require(script.Parent.Sfx)

local NpcSystem = {}

local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer
local ANIM = {
	idle = {"rbxassetid://507766666", "rbxassetid://507766951"},
	wave = "rbxassetid://507770239",
	point = "rbxassetid://507770453",
	cheer = "rbxassetid://507770677",
	laugh = "rbxassetid://507770818",
}
local GREET_RADIUS, FACE_RADIUS, CHAT_RADIUS = 16, 20, 34

local npcs: {[string]: any} = {}
local rng = Random.new()

local function pick(list: {string}?): string?
	if not list or #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeNameTag(npc: any)
	local head = npc.model:FindFirstChild("Head") :: BasePart
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(200, 46)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 48
	gui.LightInfluence = 0
	gui.Parent = npc.model
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromOffset(0, 40)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = UI.Glass
	pill.BackgroundTransparency = 0.2
	pill.Parent = gui
	corner(pill, 14)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = pill
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.FontFace = Theme.Font.Title
	name.TextSize = 16
	name.TextColor3 = UI.White
	name.Text = npc.data.name
	name.AutomaticSize = Enum.AutomaticSize.X
	name.Size = UDim2.fromOffset(0, 20)
	name.Position = UDim2.fromOffset(0, 3)
	name.Parent = pill
	local role = Instance.new("TextLabel")
	role.BackgroundTransparency = 1
	role.FontFace = Theme.Font.Bold
	role.TextSize = 12
	role.TextColor3 = npc.data.color
	role.Text = npc.data.role
	role.AutomaticSize = Enum.AutomaticSize.X
	role.Size = UDim2.fromOffset(0, 14)
	role.Position = UDim2.fromOffset(0, 22)
	role.Parent = pill
	npc.nameTag = gui
end

local function makeBubble(npc: any)
	local head = npc.model:FindFirstChild("Head") :: BasePart
	local gui = Instance.new("BillboardGui")
	gui.Name = "Speech"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(300, 140)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = npc.model
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.fromScale(0.5, 1)
	holder.Size = UDim2.fromOffset(0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.XY
	holder.Parent = gui
	local card = Instance.new("Frame")
	card.BackgroundColor3 = UI.Card
	card.Size = UDim2.fromOffset(0, 0)
	card.AutomaticSize = Enum.AutomaticSize.XY
	card.Parent = holder
	corner(card, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = npc.data.color
	stroke.Thickness = 2
	stroke.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingTop = UDim.new(0, 9)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = card
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(280, 200)
	limit.Parent = card
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.FontFace = Theme.Font.Bold
	text.TextSize = 16
	text.TextColor3 = UI.Ink
	text.TextWrapped = true
	text.AutomaticSize = Enum.AutomaticSize.XY
	text.Size = UDim2.fromOffset(0, 0)
	text.Text = ""
	text.ZIndex = 3
	text.Parent = card
	local textLimit = Instance.new("UISizeConstraint")
	textLimit.MaxSize = Vector2.new(252, 200)
	textLimit.Parent = text
	local tail = Instance.new("Frame")
	tail.BackgroundColor3 = UI.Card
	tail.Rotation = 45
	tail.Size = UDim2.fromOffset(14, 14)
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, 0)
	tail.ZIndex = 0
	tail.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	npc.bubble = {gui = gui, text = text, scale = scale}
end

local function play(npc: any, kind: string)
	local id = ANIM[kind]
	if not id or not npc.animator then
		return
	end
	local track = npc.tracks[kind]
	if not track then
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local ok, loaded = pcall(function()
			return npc.animator:LoadAnimation(anim)
		end)
		if not ok then
			return
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action
		npc.tracks[kind] = track
	end
	track:Play(0.2)
end

-- Laesst einen Bot sprechen (Schreibmaschine, danach automatisch ausblenden)
function NpcSystem.say(id: string, text: string?, anim: string?)
	local npc = npcs[id]
	if not npc or not text then
		return
	end
	npc.sayToken += 1
	local token = npc.sayToken
	local bubble = npc.bubble
	bubble.gui.Enabled = true
	if npc.nameTag then
		npc.nameTag.Enabled = false
	end
	bubble.text.MaxVisibleGraphemes = 0
	bubble.text.Text = text
	bubble.scale.Scale = 0.6
	TweenService:Create(bubble.scale, Theme.Motion.Pop, {Scale = 1}):Play()
	if anim then
		play(npc, anim)
	end
	npc.lastSpoke = os.clock()
	task.spawn(function()
		local shown = 0
		local length = utf8.len(bubble.text.ContentText) or #text
		while shown < length do
			if token ~= npc.sayToken then
				return
			end
			shown += 1
			bubble.text.MaxVisibleGraphemes = shown
			if shown % 4 == 1 and npc.near then
				Sfx.play("pop", 2.2 + rng:NextNumber(-0.15, 0.15), 0.12)
			end
			task.wait(0.022)
		end
		bubble.text.MaxVisibleGraphemes = -1
		task.wait(2.2 + length * 0.04)
		if token == npc.sayToken then
			local out = TweenService:Create(bubble.scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0.4})
			out.Completed:Once(function()
				if token == npc.sayToken then
					bubble.gui.Enabled = false
					if npc.nameTag then
						npc.nameTag.Enabled = true
					end
				end
			end)
			out:Play()
		end
	end)
end

function NpcSystem.line(id: string, key: string, anim: string?)
	local npc = npcs[id]
	if npc then
		NpcSystem.say(id, pick(npc.data[key]), anim)
	end
end

-- Naechster Bot in Reichweite (fuer Reaktionen)
function NpcSystem.nearest(radius: number): string?
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local best, bestDistance = nil, radius
	for id, npc in pairs(npcs) do
		local d = (npc.root.Position - root.Position).Magnitude
		if d < bestDistance then
			best, bestDistance = id, d
		end
	end
	return best
end

function NpcSystem.isNear(id: string, radius: number): boolean
	local npc = npcs[id]
	return npc ~= nil and npc.distance < radius
end

-- Reaktion auf Spielereignisse
function NpcSystem.react(kind: string, payload: any?)
	if kind == "sold" and NpcSystem.isNear("kurt", 30) then
		NpcSystem.line("kurt", "sold", "cheer")
	elseif kind == "bought" and NpcSystem.isNear("henni", 30) then
		NpcSystem.line("henni", "bought", "wave")
	elseif kind == "upgraded" and NpcSystem.isNear("mia", 30) then
		NpcSystem.line("mia", "upgraded", "point")
	elseif kind == "daily" and NpcSystem.isNear("paul", 30) then
		NpcSystem.line("paul", "daily", "wave")
	elseif kind == "petBought" and NpcSystem.isNear("lotti", 34) then
		NpcSystem.line("lotti", "bought", "wave")
	elseif kind == "pet" and NpcSystem.isNear("lotti", 34) then
		NpcSystem.line("lotti", "pet", "cheer")
	elseif kind == "rare" then
		local id = NpcSystem.nearest(40)
		if id then
			NpcSystem.say(id, pick(NpcData.RareHatch), "cheer")
		end
	elseif kind == "event" then
		NpcSystem.line("stella", "event", "cheer")
	end
end

local function register(model: Model)
	local id = model:GetAttribute("NpcId")
	local data = id and NpcData.ById[id]
	local root = model:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not data or not root then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and (humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid))
	local npc = {
		id = id, model = model, data = data, root = root, home = root.CFrame, homeYaw = model:GetAttribute("HomeYaw") or 0,
		animator = animator, tracks = {}, sayToken = 0, lastSpoke = 0, greetedAt = -999, near = false, distance = math.huge,
		yaw = 0, nextIdle = os.clock() + rng:NextNumber(4, 12),
	}
	npcs[id] = npc
	makeNameTag(npc)
	makeBubble(npc)
	-- Idle-Animation, leicht versetzt, damit nicht alle synchron atmen
	if animator then
		local anim = Instance.new("Animation")
		anim.AnimationId = ANIM.idle[1]
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Idle
			track:Play(0.5, 1, rng:NextNumber(0.85, 1.1))
			task.delay(rng:NextNumber(0, 2), function()
				if track.IsPlaying then
					track.TimePosition = rng:NextNumber(0, math.max(0.1, track.Length))
				end
			end)
		end
	end
end

local function angleDelta(from: number, to: number): number
	local delta = (to - from) % (math.pi * 2)
	if delta > math.pi then
		delta -= math.pi * 2
	end
	return delta
end

local accumulator = 0
local function update(dt: number)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	accumulator += dt
	local check = accumulator >= 0.15
	if check then
		accumulator = 0
	end
	for id, npc in pairs(npcs) do
		if root then
			local offset = root.Position - npc.home.Position
			npc.distance = offset.Magnitude
			npc.near = npc.distance < CHAT_RADIUS
			-- Blickkontakt (nur in einem Kegel um die Grundrichtung)
			local targetYaw = 0
			if npc.distance < FACE_RADIUS then
				local desired = math.atan2(-offset.X, -offset.Z)
				local relative = angleDelta(npc.homeYaw, desired)
				targetYaw = math.clamp(relative, -1.1, 1.1)
			end
			npc.yaw += (targetYaw - npc.yaw) * math.min(1, dt * 4)
			npc.root.CFrame = npc.home * CFrame.Angles(0, npc.yaw, 0)
			if check then
				local now = os.clock()
				if npc.distance < GREET_RADIUS and now - npc.greetedAt > 75 then
					npc.greetedAt = now
					NpcSystem.line(id, "greet", "wave")
				elseif npc.near and now >= npc.nextIdle and now - npc.lastSpoke > 9 then
					npc.nextIdle = now + rng:NextNumber(14, 26)
					NpcSystem.line(id, "idle", rng:NextNumber() < 0.4 and "point" or nil)
				end
			end
		end
	end
end

function NpcSystem.init()
	for _, model in ipairs(CollectionService:GetTagged("BreedNpc")) do
		task.spawn(register, model)
	end
	CollectionService:GetInstanceAddedSignal("BreedNpc"):Connect(function(model)
		task.spawn(register, model)
	end)
	-- Interaktion mit einem Laden: der zugehoerige Bot antwortet
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local action = prompt:GetAttribute("Action")
		if not action or not prompt:IsDescendantOf(workspace:FindFirstChild("World") or workspace) then
			return
		end
		for id, npc in pairs(npcs) do
			if npc.data.action == action then
				NpcSystem.line(id, "interact", "point")
			end
		end
	end)
	RunService.Heartbeat:Connect(update)
end

return NpcSystem
