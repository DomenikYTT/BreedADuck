-- Einstiegspunkt des Servers: verbindet Spieler, Spielschleife und Speichern.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.BreedADuck.Shared.Config)
local DataService = require(script.Parent.DataService)
local Session = require(script.Parent.Session)
local PlotService = require(script.Parent.PlotService)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local IntroService = require(script.Parent.IntroService)
local MutationService = require(script.Parent.MutationService)

local TICK_SECONDS = 0.25

-- Kein automatischer Coin-Bonus fuer den Besitzer mehr: Coins gibt es bei Bedarf ueber das Admin-Panel.

PlotService.init()
require(script.Parent.EventService).init()
require(script.Parent.AdminService).init()
IntroService.init()
MutationService.init()
-- Shop-Update: Waehrungen, Gamepasses, VIP, Quests, Candy-Event (siehe Features)
require(script.Parent.Features).init()

local function moveToPlot(player: Player)
	local session = Session.get(player)
	local character = player.Character
	if session and session.plot and character then
		character:WaitForChild("HumanoidRootPart", 5)
		character:PivotTo(PlotService.spawnCFrame(session))
		IntroService.onCharacter(player, character)
	end
end

-- Normaler Spielstart: Spielstand laden, Hof zuweisen, Spielfigur ans Hoftor.
-- introMode erzwingt einen Intro-Modus (z. B. "landing", wenn der Rueck-Teleport scheitert).
local function startNormal(player: Player, introMode: string?)
	local data = DataService.load(player)
	if not player:IsDescendantOf(Players) then
		if data then
			DataService.save(player, true)
			DataService.remove(player)
		end
		return
	end
	if not data then
		player:Kick("Dein Spielstand konnte nicht sicher geladen werden. Bitte versuche es gleich noch einmal.")
		return
	end

	-- Intro: Neue Spieler sehen die Schlacht zuerst auf ihrem eigenen Einzelspieler-Server
	local mode = IntroService.modeFor(player, data, introMode)
	if mode == "redirect" then
		if IntroService.redirect(player, data) then
			return
		end
		mode = "full"
	end
	if not player:IsDescendantOf(Players) then
		return
	end

	local session = Session.create(player, data)
	IntroService.begin(player, session, mode)

	if not PlotService.claim(session) then
		DataService.save(player, true)
		DataService.remove(player)
		Session.remove(player)
		player:Kick("Dieser Server ist voll: alle Grundstücke sind vergeben. Bitte tritt einem anderen Server bei.")
		return
	end
	GameService.startSession(session)
	session.ready = true

	player.CharacterAdded:Connect(function()
		moveToPlot(player)
	end)
	moveToPlot(player)
end
IntroService.startNormal = startNormal

local function onPlayerAdded(player: Player)
	-- Auf dem eigenen Intro-Server laeuft nur die Schlacht (kein Spielstand, kein Hof)
	if IntroService.handleJoin(player) then
		return
	end
	startNormal(player)
end

local function onPlayerRemoving(player: Player)
	Actions.forget(player)
	IntroService.forget(player)
	local session = Session.get(player)
	if session then
		DataService.save(player, true)
		PlotService.release(session)
		Session.remove(player)
		DataService.remove(player)
	elseif DataService.get(player) then
		-- z. B. auf den Intro-Server weitergeleitet: Spielstand sofort freigeben
		DataService.save(player, true)
		DataService.remove(player)
	end
end

ReplicatedStorage.BreedADuck.Remotes.Action.OnServerInvoke = Actions.onInvoke
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

local accumulated = 0
RunService.Heartbeat:Connect(function(deltaTime: number)
	accumulated += deltaTime
	if accumulated >= TICK_SECONDS then
		accumulated = 0
		GameService.tick()
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.AUTOSAVE_SECONDS)
		for player, session in pairs(Session.all()) do
			if session.ready then
				task.spawn(DataService.save, player)
			end
		end
	end
end)

game:BindToClose(function()
	DataService.saveAllAndRelease()
end)

if RunService:IsStudio() then
	require(script.Parent.DebugBridge).init()
end
