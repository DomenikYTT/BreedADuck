-- Meldet, ob die Event-Musik gerade laeuft. ProgressPanels.applySettings stellt daraufhin
-- die normale Musik stumm bzw. setzt sie auf den Slider-Wert zurueck.
-- Ausserdem folgt die Lautstaerke der Event-Musik live dem Musik-Regler.

local MAX_VOLUME = 0.75




local GROUP_ID = 367397615

local RS = game:GetService("ReplicatedStorage")
local GS = game:GetService("GroupService")

local Remote = RS:WaitForChild("BreedADuck"):WaitForChild("Remotes"):WaitForChild("NotifyGroup")


Remote.OnClientEvent:Connect(function()
	print("[GroupJoinPrompt] " .. "Öffne Gruppenbeitritt.")
	
	local success, status = pcall(function()
		return game:GetService("GroupService"):PromptJoinAsync(GROUP_ID)
	end)
	
	
	if not success then
		warn("[GroupJoinPrompt] Fehler:", tostring(status))
		return
	end

	print("[GroupJoinPrompt] Ergebnis:", status.Name)

	if status == Enum.GroupMembershipStatus.Joined
		or status == Enum.GroupMembershipStatus.AlreadyMember then

		print("[GroupJoinPrompt] Gruppenbeitritt erfolgreich!")

	elseif status == Enum.GroupMembershipStatus.JoinRequestPending then
		print("[GroupJoinPrompt] Beitrittsanfrage ausstehend.")

	else
		print("[GroupJoinPrompt] Kein Beitritt erfolgt.")
	end
	
	
end)






local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local Systems = script.Parent:WaitForChild("Systems") -- Pfad ggf. anpassen
local Store = require(Systems:WaitForChild("Store"))

local player = Players.LocalPlayer
local eventMusic = SoundService:WaitForChild("BreedADuckAdminAudio"):WaitForChild("EventMusic")

-- Warten, bis der Spielstand vom Server geladen ist (Store.data ist vorher nil)
while not Store.data do
	task.wait(0.2)
end

-- Laeuft die Event-Musik? Das Attribut wertet ProgressPanels.applySettings aus
local function sync()
	player:SetAttribute("EventMusicActive", eventMusic.Playing or nil)
end

eventMusic:GetPropertyChangedSignal("Playing"):Connect(sync)
eventMusic.Ended:Connect(sync)
eventMusic.Stopped:Connect(sync)
eventMusic.Played:Connect(sync)
sync() -- falls schon beim Beitritt ein Lied laeuft

-- Lautstaerke der Event-Musik = Musik-Regler (immer frisch aus Store.data lesen)
local function applyVolume()
	local settings = Store.data.settings
	local volume = settings and settings.event_music
	if type(volume) == "number" then
		eventMusic.Volume = volume * MAX_VOLUME
	end
end

-- Server schickt neue Settings (z. B. Admin-Reset)
Store.on("settings", applyVolume)

-- Der Regler im Optionen-Menue aendert die Tabelle direkt und feuert kein Event,
-- darum zusaetzlich alle 0.2 s auf eine Aenderung pruefen
local last: number? = nil
task.spawn(function()
	while true do
		local settings = Store.data.settings
		local volume = settings and settings.event_music
		if volume ~= last then
			last = volume
			applyVolume()
		end
		task.wait(0.2)
	end
end)

applyVolume()