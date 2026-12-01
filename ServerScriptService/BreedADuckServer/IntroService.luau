-- Serverseitige Steuerung des Intros "The Fall of the Ducks".
--  * Neue Spieler ziehen nach dem Laden auf einen eigenen, reservierten Einzelspieler-Server um
--    (TeleportData intro = "battle"). Dort laeuft nur die Schlacht, ohne Spielstand und ohne Hof.
--  * Danach geht es zurueck auf den urspruenglichen Server (sonst auf einen freien) mit
--    TeleportData intro = "landing". Die Spielfigur steht vor dem eigenen Hoftor und wird
--    festgehalten, bis die Landung vorbei ist ("done") - spaetestens nach HOLD_SECONDS.
--  * In Studio (keine Teleports) oder wenn ein Teleport scheitert, laeuft alles auf einem
--    Server ("full"). "replay" spielt das Intro aus den Optionen erneut ab, ohne Serverwechsel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Root = ReplicatedStorage.BreedADuck
local StoryData = require(Root.Shared.StoryData)
local Session = require(script.Parent.Session)
local PlotService = require(script.Parent.PlotService)

local IntroService = {}
IntroService.ENABLED = true
IntroService.startNormal = nil :: ((Player, string?) -> ())?

local HOLD_SECONDS = 240
local BATTLE_SECONDS = 180
local REPLAY_COOLDOWN = 20
-- Parkplatz der echten Spielfigur auf dem Schlacht-Server (unter der Arena des Clients)
local PARK = CFrame.new(0, 220, 6000)

local remote: RemoteEvent
local battle: {[Player]: any} = {}
local holds: {[Player]: any} = {}
local redirecting: {[Player]: any} = {}
local lastReplay: {[Player]: number} = {}

local function joinData(player: Player): any
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	local teleportData = ok and data and data.TeleportData
	return if type(teleportData) == "table" then teleportData else nil
end

local function isReservedServer(): boolean
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

-- Studio-Test des Schlacht-Servers: Attribut IntroTestBattle = true am Workspace setzen
local function testBattle(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("IntroTestBattle") == true
end

local function canTeleport(): boolean
	return not RunService:IsStudio() and game.PlaceId ~= 0
end

local function feetHeight(character: Model, root: BasePart): number
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then
		return humanoid.HipHeight + root.Size.Y / 2
	end
	return root.Size.Y * 1.5
end

-- Spielfigur genau auf den Boden stellen und festhalten
local function holdCharacter(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not root or not holds[player] then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {character}
	params.RespectCanCollide = true
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
	if hit then
		character:PivotTo(CFrame.new(hit.Position + Vector3.new(0, feetHeight(character, root), 0)) * root.CFrame.Rotation)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
end

function IntroService.release(player: Player)
	holds[player] = nil
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
	end
end

-- Intro vorbei: Fortschritt merken, Puddle begleitet ab jetzt, Spielfigur frei
function IntroService.finish(player: Player)
	IntroService.release(player)
	local session = Session.get(player)
	if session then
		local story = session.data.story
		if type(story) ~= "table" then
			story = {}
			session.data.story = story
		end
		story.intro = true
		story.companion = true
		session.intro = nil
		Session.touch(session, "story")
	end
	player:SetAttribute("Companion", if StoryData.COMPANION_FOLLOWS then StoryData.COMPANION else nil)
	player:SetAttribute("IntroState", "done")
end

-- Hauptserver ------------------------------------------------------------------------------------
-- Ergebnis: nil (kein Intro), "redirect", "landing", "arrive" oder ein erzwungener Modus
function IntroService.modeFor(player: Player, data: any, forced: string?): string?
	if forced then
		return forced
	end
	local teleportData = joinData(player)
	if teleportData and teleportData.intro == "landing" then
		return if teleportData.skipped then "arrive" else "landing"
	end
	if not IntroService.ENABLED then
		return nil
	end
	local story = data.story
	if type(story) == "table" and story.intro then
		return nil
	end
	return "redirect"
end

-- Schickt den Spieler auf seinen eigenen Schlacht-Server. true = Teleport laeuft.
function IntroService.redirect(player: Player, data: any): boolean
	if not canTeleport() then
		return false
	end
	local state = {failed = false}
	redirecting[player] = state
	player:SetAttribute("IntroState", "redirect")
	task.wait(0.8) -- der Client legt in dieser Zeit seinen Kino-Uebergang
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({intro = "battle", returnJob = game.JobId, settings = data.settings})
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, {player}, options)
	end)
	if not ok then
		warn("[BreedADuck] Intro-Server nicht erreichbar: " .. tostring(err))
		redirecting[player] = nil
		player:SetAttribute("IntroState", nil)
		return false
	end
	local deadline = os.clock() + 20
	while player.Parent and not state.failed and os.clock() < deadline do
		task.wait(0.25)
	end
	redirecting[player] = nil
	if not player.Parent then
		return true
	end
	player:SetAttribute("IntroState", nil)
	return false
end

-- Wird vor session.ready aufgerufen: merkt den Modus fuer den Client (Store.data.intro)
function IntroService.begin(player: Player, session: any, mode: string?)
	session.intro = mode
	local data = session.data
	if type(data.story) ~= "table" then
		data.story = {intro = false, companion = false}
	end
	if mode == "landing" or mode == "arrive" then
		data.story.intro = true
	end
	if mode == "full" or mode == "landing" or mode == "arrive" then
		data.story.companion = true
	end
	if mode == "full" or mode == "landing" then
		holds[player] = {mode = mode, started = os.clock()}
		player:SetAttribute("IntroState", mode)
	elseif mode == "arrive" then
		player:SetAttribute("IntroState", "done")
	end
	if data.story.companion and StoryData.COMPANION_FOLLOWS then
		player:SetAttribute("Companion", StoryData.COMPANION)
	end
end

-- Nach jedem Platzieren am Hof (Spawn, Respawn) die Spielfigur festhalten, solange das Intro laeuft
function IntroService.onCharacter(player: Player, character: Model)
	if holds[player] then
		task.spawn(holdCharacter, player, character)
	end
end

local function replay(player: Player)
	local session = Session.get(player)
	if not session or not session.ready or holds[player] or battle[player] then
		return
	end
	local now = os.clock()
	if lastReplay[player] and now - lastReplay[player] < REPLAY_COOLDOWN then
		return
	end
	lastReplay[player] = now
	holds[player] = {mode = "replay", started = now}
	session.intro = "replay"
	player:SetAttribute("IntroState", "replay")
	local character = player.Character
	if character and session.plot then
		character:PivotTo(PlotService.spawnCFrame(session))
		task.spawn(holdCharacter, player, character)
	end
	remote:FireClient(player, "start", "replay")
end

-- Schlacht-Server --------------------------------------------------------------------------------
-- true, wenn dieser Spieler hier nur die Schlacht sieht (kein Spielstand, kein Hof)
function IntroService.handleJoin(player: Player): boolean
	local teleportData = joinData(player)
	local isBattle = (teleportData ~= nil and teleportData.intro == "battle" and isReservedServer()) or testBattle()
	if not isBattle then
		return false
	end
	local state = {returnJob = teleportData and teleportData.returnJob, tries = 0}
	battle[player] = state
	player:SetAttribute("IntroState", "battle")
	local function park(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if root and battle[player] == state then
			character:PivotTo(PARK)
			root.Anchored = true
		end
	end
	state.connection = player.CharacterAdded:Connect(park)
	if player.Character then
		task.spawn(park, player.Character)
	end
	task.delay(BATTLE_SECONDS, function()
		if battle[player] == state and player.Parent then
			IntroService.returnToGame(player, true)
		end
	end)
	return true
end

-- Notloesung: Das Spiel startet auf diesem Server (Teleport unmoeglich oder gescheitert)
local function fallback(player: Player)
	local state = battle[player]
	if not state or state.fallback then
		return
	end
	state.fallback = true
	if state.connection then
		state.connection:Disconnect()
	end
	battle[player] = nil
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
	end
	player:SetAttribute("IntroState", "landing")
	if IntroService.startNormal then
		task.spawn(IntroService.startNormal, player, if state.skipped then "arrive" else "landing")
	end
end

local function attempt(player: Player, state: any, useJob: boolean): boolean
	local options = Instance.new("TeleportOptions")
	if useJob and type(state.returnJob) == "string" and state.returnJob ~= "" then
		options.ServerInstanceId = state.returnJob
	end
	options:SetTeleportData({intro = "landing", skipped = state.skipped == true})
	state.tries += 1
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, {player}, options)
	end)
	if not ok then
		warn("[BreedADuck] Rueckkehr ins Spiel fehlgeschlagen: " .. tostring(err))
	end
	return ok
end

function IntroService.returnToGame(player: Player, skipped: boolean?)
	local state = battle[player]
	if not state or state.returning then
		return
	end
	state.returning = true
	state.skipped = skipped == true
	player:SetAttribute("IntroState", "returning")
	if not canTeleport() then
		fallback(player)
		return
	end
	if not attempt(player, state, true) and not attempt(player, state, false) then
		fallback(player)
	end
end

local function onTeleportFailed(player: Player, result: Enum.TeleportResult, message: string)
	local pending = redirecting[player]
	if pending then
		pending.failed = true
		return
	end
	local state = battle[player]
	if not state or not state.returning then
		return
	end
	warn("[BreedADuck] Teleport gescheitert (" .. tostring(result) .. "): " .. tostring(message))
	if state.tries >= 4 then
		fallback(player)
		return
	end
	task.wait(1.5)
	if player.Parent and battle[player] == state and not attempt(player, state, false) then
		fallback(player)
	end
end

-- Anfragen vom Client ----------------------------------------------------------------------------
local function onEvent(player: Player, action: any)
	if type(action) ~= "string" then
		return
	end
	if action == "portal" or action == "skip" then
		if battle[player] then
			IntroService.returnToGame(player, action == "skip")
		elseif holds[player] then
			IntroService.finish(player)
		end
	elseif action == "done" then
		if holds[player] then
			IntroService.finish(player)
		end
	elseif action == "replay" then
		replay(player)
	end
end

function IntroService.forget(player: Player)
	battle[player] = nil
	holds[player] = nil
	redirecting[player] = nil
	lastReplay[player] = nil
end

function IntroService.init()
	remote = Root.Remotes:FindFirstChild("Intro") :: RemoteEvent
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "Intro"
		remote.Parent = Root.Remotes
	end
	remote.OnServerEvent:Connect(onEvent)
	TeleportService.TeleportInitFailed:Connect(onTeleportFailed)
	-- Sicherheitsnetz: niemand bleibt laenger als HOLD_SECONDS festgehalten
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for player, entry in pairs(holds) do
				if now - entry.started > HOLD_SECONDS then
					IntroService.finish(player)
				end
			end
		end
	end)
end

return IntroService
