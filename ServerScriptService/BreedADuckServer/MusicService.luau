local SoundService = game:GetService("SoundService")
local MusicService = {}

-- Server music must not index the Sfx folder, which exists only on each client.
local function getSound(): Sound
	local folder = SoundService:FindFirstChild("BreedADuckAdminAudio")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "BreedADuckAdminAudio"
		folder.Parent = SoundService
	end
	local sound = folder:FindFirstChild("EventMusic")
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "EventMusic"
		sound.Volume = 0.5
		sound.Looped = true
		sound.Parent = folder
	end
	return sound :: Sound
end


local sound = getSound()

function MusicService:PlayMusic(id: string)
	sound.SoundId = id
	sound:Play()
end

function MusicService:StopMusic()
	local folder = SoundService:FindFirstChild("BreedADuckAdminAudio")
	local sound = folder and folder:FindFirstChild("EventMusic")
	if sound and sound:IsA("Sound") then
		sound:Stop()
		sound.SoundId = ""
		sound.TimePosition = 0
	end
end

return MusicService