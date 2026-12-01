-- Klangbild des Intros: Musik, Atmosphaere und Effekte (Pro Sound Effects und APM Music,
-- in Roblox lizenziert und frei nutzbar) plus die Stimme des Bosses: Roblox-Sprachausgabe,
-- zweistimmig tiefer gelegt und durch Verzerrer, Chorus und Hall geschickt. Ein Analysator
-- misst die Lautstaerke der Stimme, damit sich der Schnabel passend bewegt.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = {}

local SFX = {
	metalClash = {9119747138, 0.72}, -- Pro Sound Effects: Sword Impact 202
	rockBreak = {9118692384, 0.6}, -- Pro Sound Effects: Rocks Movement 5
	boom = {9114224354, 1}, -- Earthquake Explosion 1
	bigBoom = {9114224675, 1}, -- Earthquake Explosion 5
	blast = {9126102254, 1}, -- Pro Sound Effects: Time Warp Big Explosion Blast Boom (Mond-Duell-Finale)
	sonic = {9120769331, 0.9}, -- Wind Whoosh Sonic Boom Low End Impact
	riser = {9125805579, 0.75}, -- Rising Whoosh Build Up
	swing = {9120972321, 0.75}, -- Whoosh Slicing Air
	whoosh = {9126229255, 0.8}, -- Whoosh By Fast
	zip = {9125648149, 0.8}, -- Magic Zoom Up
	roar = {9126100903, 1}, -- Thunder + Lion Roar
	roar2 = {9126100301, 1}, -- Thunder + Lion Roar
	growl = {9126100408, 0.9}, -- Thunder + Lion Growl
	thunder = {9120022060, 0.8}, -- Thunder Sharp Striking
	zap = {9120032392, 0.8}, -- Thunder Zapping
	crack = {9126069487, 0.85}, -- Synth Lightning Crack
	impact = {9116329922, 1}, -- Low Impacts (Subwoofer)
	glass = {9114589343, 0.7}, -- Glass Boom (Schild)
	bodyfall = {9113479463, 0.9}, -- Body Falls
	thud = {9113806542, 0.9}, -- Cinder Block Impact
	wings = {9120769674, 0.8}, -- Wing Flaps
	braam = {1837832135, 1}, -- APM: BRAAAMS - Fast Dive
	quack = {6239232266, 0.75},
	sparkle = {4612374393, 0.6},
	pop = {9112872058, 0.6},
	wobble = {9112752910, 0.75},
	chime = {9116394545, 0.6},
	rare = {3406813517, 0.6},
}
local LOOPS = {
	plasma = {9125742262, 0.6}, -- Plasma Trails (Portalreise)
	thunderAmb = {9120018411, 0.5}, -- fernes Donnergrollen
	drone = {9114353038, 0.6}, -- Evil Drone (Praesenz des Bosses)
	rumble = {9112824728, 0.6}, -- tiefes Grollen
	hell = {9114795303, 0.4}, -- duestere Atmosphaere
	birds = {9112831327, 0.45}, -- Vogelgezwitscher auf dem Hof
}
local MUSIC = {
	battle = {136589058650858, 0.5}, -- APM: Last Judgment
	portal = {1844640851, 0.42}, -- APM: Genvra's Dream
	farm = {1836515140, 0.42}, -- APM: Green & Pleasant Land
}

local folder: Folder?
local sfxGroup: SoundGroup
local musicGroup: SoundGroup
local pitch: PitchShiftSoundEffect
local muffle: EqualizerSoundEffect
local hall: ReverbSoundEffect
local pools: {[string]: {sounds: {Sound}, index: number}} = {}
local loops: {[string]: Sound} = {}
local tracks: {[string]: Sound} = {}
local voices: {[string]: {AudioTextToSpeech}} = {}
local voiceIn: Instance? = nil
local voiceFader: AudioFader? = nil
local voiceMeter: AudioAnalyzer? = nil
local voiceReverb: AudioReverb? = nil

-- Die Asset-Id wird erst beim Vorladen (gestaffelt) oder beim ersten Abspielen gesetzt,
-- sonst fordert der Client alle Klaenge gleichzeitig an und drosselt.
local queue: {Sound} = {}
local function sound(id: number, volume: number, group: SoundGroup, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s:SetAttribute("AssetId", "rbxassetid://" .. id)
	s.Volume = volume
	s.Looped = looped == true
	s.SoundGroup = group
	s.Parent = folder
	table.insert(queue, s)
	return s
end

local function ensure(s: Sound)
	if s.SoundId == "" then
		s.SoundId = s:GetAttribute("AssetId") :: string
	end
end

-- Reihenfolge beim Laden: was im Titel und in der ersten Szene gebraucht wird, zuerst
local PRIORITY = {"thunder", "braam", "roar", "growl", "impact", "quack", "glass", "thud", "swing", "wings", "bodyfall", "wobble", "whoosh"}

function Audio.init(settings: any?)
	if folder then
		return
	end
	local musicLevel = if settings and type(settings.music) == "number" then settings.music else 0.5
	local sfxLevel = if settings and type(settings.sfx) == "number" then settings.sfx else 0.8
	local f = Instance.new("Folder")
	f.Name = "BreedADuckIntroAudio"
	f.Parent = SoundService
	folder = f
	sfxGroup = Instance.new("SoundGroup")
	sfxGroup.Name = "IntroSfx"
	sfxGroup.Volume = sfxLevel
	sfxGroup.Parent = f
	pitch = Instance.new("PitchShiftSoundEffect")
	pitch.Octave = 1
	pitch.Enabled = false
	pitch.Parent = sfxGroup
	muffle = Instance.new("EqualizerSoundEffect")
	muffle.HighGain = 0
	muffle.MidGain = 0
	muffle.LowGain = 0
	muffle.Enabled = false
	muffle.Parent = sfxGroup
	hall = Instance.new("ReverbSoundEffect")
	hall.DecayTime = 2.6
	hall.WetLevel = -6
	hall.Enabled = false
	hall.Parent = sfxGroup
	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "IntroMusic"
	musicGroup.Volume = musicLevel * 1.4
	musicGroup.Parent = f
	for _, name in ipairs({"thunderAmb", "hell", "drone"}) do
		local s = sound(LOOPS[name][1], 0, sfxGroup, true)
		s:SetAttribute("Level", LOOPS[name][2])
		loops[name] = s
	end
	local battle = sound(MUSIC.battle[1], 0, musicGroup, false)
	battle:SetAttribute("Level", MUSIC.battle[2])
	tracks.battle = battle
	for _, name in ipairs(PRIORITY) do
		pools[name] = {sounds = {sound(SFX[name][1], SFX[name][2], sfxGroup)}, index = 1}
	end
	for name, spec in pairs(SFX) do
		if not pools[name] then
			pools[name] = {sounds = {sound(spec[1], spec[2], sfxGroup)}, index = 1}
		end
	end
	for name, spec in pairs(LOOPS) do
		if not loops[name] then
			local s = sound(spec[1], 0, sfxGroup, true)
			s:SetAttribute("Level", spec[2])
			loops[name] = s
		end
	end
	for name, spec in pairs(MUSIC) do
		if not tracks[name] then
			local s = sound(spec[1], 0, musicGroup, true)
			s:SetAttribute("Level", spec[2])
			tracks[name] = s
		end
	end
	-- The moon sequence has no voice; avoid setting up its unused audio graph.
	if settings and settings.profile == "moon" then return end
	-- Effektkette fuer die Stimme: EQ -> Verzerrer -> Chorus -> Hall -> Lautstaerke -> Ausgabe
	local ok = pcall(function()
		local eq = Instance.new("AudioEqualizer")
		eq.LowGain = 7
		eq.MidGain = 1
		eq.HighGain = -3
		eq.Parent = f
		local dist = Instance.new("AudioDistortion")
		dist.Level = 0.22
		dist.Parent = f
		local chorus = Instance.new("AudioChorus")
		chorus.Mix = 0.35
		chorus.Depth = 0.32
		chorus.Rate = 0.7
		chorus.Parent = f
		local reverb = Instance.new("AudioReverb")
		reverb.DecayTime = 3.4
		reverb.WetLevel = -4
		reverb.DryLevel = 0
		reverb.Parent = f
		local fader = Instance.new("AudioFader")
		fader.Volume = 1.6 * sfxLevel
		fader.Parent = f
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = f
		local chain = {eq, dist, chorus, reverb, fader, output}
		for i = 1, #chain - 1 do
			local wire = Instance.new("Wire")
			wire.SourceInstance = chain[i]
			wire.TargetInstance = chain[i + 1]
			wire.Parent = f
		end
		voiceIn = eq
		voiceFader = fader
		voiceReverb = reverb
		-- Lautstaerke-Messung fuer den Schnabel (direkt nach dem EQ, ohne Hallfahne)
		local analyzer = Instance.new("AudioAnalyzer")
		analyzer.Parent = f
		local meterWire = Instance.new("Wire")
		meterWire.SourceInstance = eq
		meterWire.TargetInstance = analyzer
		meterWire.Parent = f
		voiceMeter = analyzer
	end)
	if not ok then
		voiceIn = nil
	end
end

-- Laedt alle Klaenge vor (waehrend der Titelkarten)
function Audio.preload(names: {string}?)
	local pending = queue
	local owner = folder
	if names then
		pending = {}
		for _, name in ipairs(names) do
			local pool = pools[name]
			local s = (pool and pool.sounds[1]) or loops[name] or tracks[name]
			if s then table.insert(pending, s) end
		end
	end
	while folder == owner and owner and #pending > 0 do
		local chunk = {}
		for _ = 1, (if names then 2 else 3) do
			local s = table.remove(pending, 1)
			if s and s.Parent then ensure(s); table.insert(chunk, s) end
		end
		pcall(function() ContentProvider:PreloadAsync(chunk) end)
		task.wait(if names then 0.3 else 0.12)
	end
end

-- Bereitet die Saetze des Bosses vor (Sprachausgabe laedt im Hintergrund)
function Audio.prepareVoices(lines: any, voice: any)
	if not folder or not voiceIn then
		return
	end
	for key, line in pairs(lines) do
		local pair = {}
		for layer = 1, 2 do
			local ok, tts = pcall(function()
				local t = Instance.new("AudioTextToSpeech")
				t.Text = line.text
				t.VoiceId = voice.voice
				t.Pitch = if layer == 1 then voice.pitch else -12
				t.Speed = voice.speed
				t.Volume = if layer == 1 then 1 else 0.55
				t.Parent = folder
				local wire = Instance.new("Wire")
				wire.SourceInstance = t
				wire.TargetInstance = voiceIn
				wire.Parent = t
				return t
			end)
			if ok and tts then
				table.insert(pair, tts)
				task.spawn(function()
					pcall(function()
						tts:LoadAsync()
					end)
				end)
			end
		end
		voices[key] = pair
	end
end

-- Spricht einen Satz. Gibt die Dauer zurueck (nil, wenn die Sprachausgabe nicht bereit ist).
function Audio.say(key: string, echo: boolean?): number?
	local pair = voices[key]
	if not pair or #pair == 0 then
		return nil
	end
	local main = pair[1]
	if not main.IsLoaded then
		return nil
	end
	if voiceReverb then
		voiceReverb.DecayTime = if echo then 6 else 3.4
		voiceReverb.WetLevel = if echo then 2 else -4
	end
	for _, tts in ipairs(pair) do
		if tts.IsLoaded then
			pcall(function()
				tts.TimePosition = 0
				tts:Play()
			end)
		end
	end
	return main.TimeLength
end

-- Aktuelle Lautstaerke der Stimme (0..1), fuer den Schnabel
function Audio.voiceLevel(): number
	local meter = voiceMeter
	if not meter then
		return 0
	end
	local ok, level = pcall(function()
		return meter.RmsLevel
	end)
	return if ok and type(level) == "number" then level else 0
end

function Audio.play(name: string, speed: number?, volume: number?): Sound?
	local pool = pools[name]
	if not pool or not folder then
		return nil
	end
	local s: Sound? = nil
	for _, candidate in ipairs(pool.sounds) do
		if not candidate.IsPlaying then
			s = candidate
			break
		end
	end
	if not s then
		if #pool.sounds < 4 then
			local copy = pool.sounds[1]:Clone()
			copy.Parent = folder
			table.insert(pool.sounds, copy)
			s = copy
		else
			s = pool.sounds[pool.index]
			pool.index = pool.index % #pool.sounds + 1
		end
	end
	local s = s :: Sound
	ensure(s)
	s.PlaybackSpeed = speed or 1
	s.Volume = SFX[name][2] * (volume or 1)
	s.TimePosition = 0
	s:Play()
	return s
end

function Audio.later(seconds: number, name: string, speed: number?, volume: number?)
	task.delay(seconds, Audio.play, name, speed, volume)
end

-- Dauerklang ein/aus mit Blende
function Audio.loop(name: string, on: boolean, fade: number?, volume: number?, speed: number?)
	local s = loops[name]
	if not s then
		return
	end
	local level = (s:GetAttribute("Level") :: number) * (volume or 1)
	if speed then
		s.PlaybackSpeed = speed
	end
	if on and not s.IsPlaying then
		ensure(s)
		s.Volume = 0
		s:Play()
	end
	local tween = TweenService:Create(s, TweenInfo.new(fade or 1), {Volume = if on then level else 0})
	if not on then
		tween.Completed:Once(function()
			if s.Volume <= 0.001 then
				s:Stop()
			end
		end)
	end
	tween:Play()
end

-- Musik wechseln (Kreuzblende)
function Audio.music(name: string?, fade: number?, startAt: number?)
	for key, s in pairs(tracks) do
		if key == name then
			if not s.IsPlaying then
				ensure(s)
				s.Volume = 0
				s.TimePosition = startAt or 0
				s.PlaybackSpeed = 1
				s:Play()
			end
			TweenService:Create(s, TweenInfo.new(fade or 1.2), {Volume = s:GetAttribute("Level") :: number}):Play()
		elseif s.IsPlaying then
			local tween = TweenService:Create(s, TweenInfo.new(fade or 1.2), {Volume = 0})
			tween.Completed:Once(function()
				if s.Volume <= 0.001 then
					s:Stop()
				end
			end)
			tween:Play()
		end
	end
end

-- Zeitlupe: alles tiefer, dumpfer und mit Hall
function Audio.slowmo(on: boolean, amount: number?)
	if not folder then
		return
	end
	pitch.Enabled = on
	muffle.Enabled = on
	hall.Enabled = on
	pitch.Octave = if on then (amount or 0.62) else 1
	muffle.HighGain = if on then -24 else 0
	muffle.MidGain = if on then -6 else 0
	for _, s in pairs(tracks) do
		TweenService:Create(s, TweenInfo.new(0.5), {PlaybackSpeed = if on then 0.72 else 1}):Play()
	end
end

function Audio.fadeAll(duration: number)
	if not folder then
		return
	end
	TweenService:Create(sfxGroup, TweenInfo.new(duration), {Volume = 0}):Play()
	TweenService:Create(musicGroup, TweenInfo.new(duration), {Volume = 0}):Play()
	if voiceFader then
		TweenService:Create(voiceFader, TweenInfo.new(duration), {Volume = 0}):Play()
	end
end

function Audio.destroy(delay: number?)
	local f = folder
	folder = nil
	pools, loops, tracks, voices, queue = {}, {}, {}, {}, {}
	voiceIn, voiceFader, voiceMeter, voiceReverb = nil, nil, nil, nil
	if f then
		task.delay(delay or 0, function()
			f:Destroy()
		end)
	end
end

return Audio
