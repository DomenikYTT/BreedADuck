-- Soundeffekte und Hintergrundmusik.
-- UI-Klangset "Kloetzchen": weiche Holz-Toks, Blasen-Bloops und Glockentoene aus der
-- lizenzierten Pro-Sound-Effects-Bibliothek von Roblox (frei nutzbar).
-- Sfx.ui(kind, arg) ist die einzige Stelle, an der UI-Klaenge gemischt werden.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sfx = {}

local SOUNDS = {	arrivalClash = {id = "rbxassetid://9119747138", volume = 0.78},
	arrivalPass = {id = "rbxassetid://9126229255", volume = 0.75},
	arrivalGravel = {id = "rbxassetid://9118692384", volume = 0.52},
	arrivalImpact = {id = "rbxassetid://9116329922", volume = 0.85},
	arrivalEngine = {id = "rbxassetid://9125805579", volume = 0.55},

	click = {id = "rbxassetid://110948579458469", volume = 0.6},
	coin = {id = "rbxassetid://1169806635", volume = 0.5, voices = 3},
	sell = {id = "rbxassetid://4612377122", volume = 0.6},
	pop = {id = "rbxassetid://9112872058", volume = 0.55, voices = 3},
	crack = {id = "rbxassetid://9113959343", volume = 0.9},
	quack = {id = "rbxassetid://6239232266", volume = 0.45, voices = 2},
	sparkle = {id = "rbxassetid://4612374393", volume = 0.6},
	hatch = {id = "rbxassetid://9045119921", volume = 0.6},
	rare = {id = "rbxassetid://3406813517", volume = 0.7},
	denied = {id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.25},
	event = {id = "rbxassetid://1839881844", volume = 0.55}, -- APM: Spinning Around (b), Event-Start
	-- UI-Klangset (Pro Sound Effects)
	tok = {id = "rbxassetid://9120917813", volume = 0.34, voices = 6}, -- Tempelblock, weicher Holz-Tok
	bloop = {id = "rbxassetid://9112751731", volume = 0.5, voices = 4}, -- Blasen-Bloop, hoch und niedlich
	wobble = {id = "rbxassetid://9112752910", volume = 0.4, voices = 2}, -- Comic-Bloops
	swish = {id = "rbxassetid://9126283272", volume = 0.3, voices = 3}, -- Holz-Swish
	switch = {id = "rbxassetid://9119717523", volume = 0.5, voices = 3}, -- Schalter-Klick
	ding = {id = "rbxassetid://9126073064", volume = 0.34, voices = 3}, -- Glockenton (UI)
	chime = {id = "rbxassetid://9116394545", volume = 0.48, voices = 2}, -- Funkel-Glockenspiel
	jingle = {id = "rbxassetid://9113849492", volume = 0.4, voices = 3}, -- Muenzen-Klimpern
	plop = {id = "rbxassetid://9117013833", volume = 0.4, voices = 3}, -- Plopp
}
-- Hintergrundmusik: Playlist aus der lizenzierten Roblox-Musikbibliothek (APM). Der erste Song
-- laeuft beim Start, danach zufaellig weiter (nie zweimal derselbe hintereinander).
-- Neue Songs einfach hier eintragen: {id = "rbxassetid://...", name = "..."}
local PLAYLIST = {
	{id = "rbxassetid://1839578771", name = "Charming View Ukulele"},
	{id = "rbxassetid://1848027158", name = "Mozart – Sonata facile"},
	{id = "rbxassetid://9046598930", name = "Watching the Garden Grow"},
	{id = "rbxassetid://1843596673", name = "Mozart – Eine kleine Nachtmusik"},
	{id = "rbxassetid://1848056078", name = "Mozart – Türkischer Marsch"},
	{id = "rbxassetid://121064392598285", name = "DistrokidOfficial - The Breathing Void"},
	{id = "rbxassetid://109260416655887", name = "DistrokidOfficial - Fractal Tide"},
	{id = "rbxassetid://102877643389067", name = "DistrokidOfficial - Pressure Gate"},
	{id = "rbxassetid://72604433317237", name = "DistrokidOfficial - Liquid Geometry"},
}
Sfx.Playlist = PLAYLIST

local folder = Instance.new("Folder")
folder.Name = "BreedADuckAudio"
folder.Parent = SoundService

local group = Instance.new("SoundGroup")
group.Name = "Effects"
group.Parent = folder

local pool: {[string]: {sounds: {Sound}, index: number}} = {}
local music: Sound

local function newVoice(name: string, spec: any, index: number): Sound
	local sound = Instance.new("Sound")
	sound.Name = name .. index
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.SoundGroup = group
	sound.Parent = folder
	return sound
end

music = Instance.new("Sound")
music.Name = "Music"
music.SoundId = PLAYLIST[1].id
music.Looped = false
music.Volume = 0.25
music.Parent = folder

function Sfx.play(name: string, speed: number?, volumeScale: number?)
	local spec = SOUNDS[name]
	if not spec or group.Volume <= 0 then return end
	local entry = pool[name]
	if not entry then
		entry = {sounds = {}, index = 1}
		pool[name] = entry
	end
	local voices = entry.sounds
	local slot = entry.index
	for offset = 0, #voices - 1 do
		local i = (entry.index + offset - 1) % #voices + 1
		if not voices[i].Playing then
			slot = i
			break
		end
	end
	if not voices[slot] or (voices[slot].Playing and #voices < (spec.voices or 1)) then
		slot = #voices + 1
		voices[slot] = newVoice(name, spec, slot)
	end
	local sound = voices[slot]
	entry.index = slot % #voices + 1
	sound.PlaybackSpeed = speed or 1
	sound.Volume = SOUNDS[name].volume * (volumeScale or 1)
	sound.TimePosition = 0
	sound:Play()
end

local function later(seconds: number, name: string, speed: number?, volumeScale: number?)
	task.delay(seconds, Sfx.play, name, speed, volumeScale)
end

-- Tonleiter: Pentatonik klingt in jeder Reihenfolge harmonisch
local PENTATONIC = {0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24}

function Sfx.note(index: number): number
	local steps = PENTATONIC[((index - 1) % #PENTATONIC) + 1]
	return 2 ^ (steps / 12)
end

-- Combo-Leiter: schnelle Wiederholungen steigen die Tonleiter hinauf
local ladders: {[string]: {step: number, last: number}} = {}
local function climb(name: string, window: number, top: number): number
	local ladder = ladders[name]
	if not ladder then
		ladder = {step = 0, last = 0}
		ladders[name] = ladder
	end
	local now = os.clock()
	if now - ladder.last <= window then
		ladder.step = math.min(ladder.step + 1, top)
	else
		ladder.step = 0
	end
	ladder.last = now
	return 2 ^ (PENTATONIC[ladder.step + 1] / 12)
end

local function jitter(amount: number): number
	return 1 + (math.random() * 2 - 1) * amount
end

local lastPlayed: {[string]: number} = {}
local function throttled(name: string, gap: number): boolean
	local now = os.clock()
	if now - (lastPlayed[name] or 0) < gap then
		return true
	end
	lastPlayed[name] = now
	return false
end

local UI_SOUNDS = {}

-- Maus ueber Knopf: leiser Holz-Tok (mit Notenindex als Ton der Tonleiter)
function UI_SOUNDS.hover(note: number?)
	if not UserInputService.MouseEnabled or throttled("hover", 0.045) then
		return
	end
	if note then
		Sfx.play("tok", 0.95 * Sfx.note(note), 0.85)
	else
		Sfx.play("tok", 1.32 * jitter(0.02), 0.7)
	end
end

-- Klotz-Knopf gedrueckt: Bloop, der bei schnellen Klicks die Tonleiter hinaufsteigt
function UI_SOUNDS.press()
	Sfx.play("bloop", climb("press", 0.42, 4) * jitter(0.015), 1)
	Sfx.play("tok", 0.9, 0.5)
end

-- Karte oder Eintrag ausgewaehlt
function UI_SOUNDS.select()
	Sfx.play("bloop", 1.16 * jitter(0.03), 0.75)
end

-- Fenster auf: Swish + Comic-Bloops, jedes Menue mit eigener Tonhoehe
function UI_SOUNDS.open(note: number?)
	Sfx.play("swish", 1.12, 0.9)
	later(0.04, "wobble", 0.9 + (note or 3) * 0.035, 0.9)
end

function UI_SOUNDS.close()
	Sfx.play("swish", 0.82, 0.7)
	Sfx.play("tok", 0.78, 0.75)
end

-- Reiter gewechselt
function UI_SOUNDS.tab()
	Sfx.play("switch", jitter(0.03), 0.9)
	Sfx.play("tok", 1.5, 0.45)
end

-- Schalter an/aus: an klingt hell, aus dunkel
function UI_SOUNDS.toggle(on: boolean?)
	Sfx.play("switch", on and 1.12 or 0.86, 1)
	if on then
		Sfx.play("bloop", 1.3, 0.55)
	end
end

-- Regler: feine Ticks, Tonhoehe folgt dem Wert (0..1)
function UI_SOUNDS.tick(value: number?)
	if throttled("tick", 0.03) then
		return
	end
	Sfx.play("tok", 0.85 + (value or 0.5) * 1.15, 0.6)
end

-- Kauf bestaetigt: Muenzen + Glocke, Serienkaeufe steigen an
function UI_SOUNDS.buy()
	local pitch = climb("buy", 1.4, 4)
	Sfx.play("jingle", 0.96 + (pitch - 1) * 0.3, 1)
	Sfx.play("ding", pitch, 0.85)
end

function UI_SOUNDS.upgrade()
	local pitch = climb("upgrade", 1.4, 4)
	Sfx.play("switch", 1, 0.6)
	Sfx.play("ding", 1.12 * pitch, 0.9)
	later(0.07, "sparkle", 1.2, 0.45)
end

-- Belohnung abgeholt (Tagesbonus, Erfolg)
function UI_SOUNDS.claim()
	Sfx.play("chime", 1, 1)
	Sfx.play("jingle", 1.05, 0.8)
	later(0.06, "ding", 1, 0.7)
end

-- Verkauf: Klimpern ueber dem Verkaufs-Sound
function UI_SOUNDS.cash()
	Sfx.play("jingle", jitter(0.03), 0.85)
	later(0.05, "ding", 0.9, 0.55)
end

-- Nicht moeglich: zwei dunkle Toks ("noch nicht")
function UI_SOUNDS.error()
	if throttled("error", 0.25) then
		return
	end
	Sfx.play("tok", 0.62, 1.35)
	later(0.09, "tok", 0.5, 1.35)
end

-- Hinweis eingeblendet
function UI_SOUNDS.notify()
	if throttled("notify", 0.12) then
		return
	end
	Sfx.play("plop", 1.1 * jitter(0.03), 1)
end

function Sfx.ui(kind: string, argument: any?)
	local handler = UI_SOUNDS[kind]
	if handler then
		handler(argument)
	end
end

local musicLevel = 0.25
local eventLevel = 0.275 -- Event-Musik hat einen eigenen Regler (Einstellungen: "Event-Musik")
local adminAbuseLevel = 0.3 -- Admin Abuse Music/Sounds
local eventMusic: Sound? = nil
local abuseMusic: Sound? = nil
local musicDucked = false
local trackIndex = 1

-- Ziel-Lautstaerke der normalen Musik (stumm, solange Event-Musik laeuft)
local function musicTarget(): number
	if eventMusic then
		return 0
	elseif abuseMusic then
		return 0
	end
	return musicDucked and musicLevel * 0.2 or musicLevel
end

function Sfx.setVolumes(musicVolume: number, effectsVolume: number, eventVolume: number?, abuseVolume: number?)
	musicLevel = 0.5 * musicVolume
	if type(eventVolume) == "number" then
		eventLevel = 0.55 * math.clamp(eventVolume, 0, 1)
	end
	if eventMusic then
		eventMusic.Volume = musicDucked and eventLevel * 0.2 or eventLevel
	elseif abuseMusic then
		abuseMusic.Volume = musicDucked and adminAbuseLevel * 0.2 or adminAbuseLevel
	end
	music.Volume = musicTarget()
	group.Volume = effectsVolume
end

-- Musik leiser stellen, solange eine Schlupf-Szene laeuft
function Sfx.duckMusic(ducked: boolean)
	musicDucked = ducked
	local target = eventMusic or music
	local level = eventMusic and eventLevel or musicLevel
	TweenService:Create(target, TweenInfo.new(0.6), {Volume = ducked and level * 0.2 or level}):Play()
end

-- Playlist ---------------------------------------------------------------------------------
function Sfx.currentTrack(): any
	return PLAYLIST[trackIndex]
end

Sfx.onTrack = nil :: ((any) -> ())?

local function playTrack(index: number, fade: boolean?)
	trackIndex = (index - 1) % #PLAYLIST + 1
	local track = PLAYLIST[trackIndex]
	music.SoundId = track.id
	music.TimePosition = 0
	music.Volume = fade and 0 or musicTarget()
	music:Play()
	if fade then
		TweenService:Create(music, TweenInfo.new(2.5), {Volume = musicTarget()}):Play()
	end
	if Sfx.onTrack then
		task.spawn(Sfx.onTrack, track)
	end
end

function Sfx.nextTrack()
	local nextIndex = trackIndex
	if #PLAYLIST > 1 then
		while nextIndex == trackIndex do
			nextIndex = math.random(1, #PLAYLIST)
		end
	end
	playTrack(nextIndex, true)
end

-- Musik anhalten/fortsetzen (z. B. waehrend "Intro ansehen")
local pausedByIntro = false
function Sfx.setMusicPaused(paused: boolean)
	if paused then
		if music.IsPlaying then
			music:Pause()
			pausedByIntro = true
		end
	elseif pausedByIntro then
		pausedByIntro = false
		music:Resume()
	end
end

local musicStarted = false
function Sfx.startMusic()
	if not musicStarted then
		musicStarted = true
		playTrack(1, true)
	elseif not music.IsPlaying and not pausedByIntro then
		music:Resume()
	end
end

-- Song zu Ende: naechster Song der Playlist
music.Ended:Connect(function()
	if musicStarted and not pausedByIntro then
		Sfx.nextTrack()
	end
end)

-- Event-Musik (z. B. Candy-Event): blendet ueber die normale Musik und zurueck. nil = Ende
function Sfx.setEventMusic(soundId: string?)
	if eventMusic then
		local old = eventMusic
		eventMusic = nil
		local fade = TweenService:Create(old, TweenInfo.new(1.2), {Volume = 0})
		fade.Completed:Once(function()
			old:Destroy()
		end)
		fade:Play()
	end
	if soundId then
		local sound = Instance.new("Sound")
		sound.Name = "EventMusic"
		sound.SoundId = soundId
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = folder
		sound:Play()
		eventMusic = sound
		TweenService:Create(sound, TweenInfo.new(1.5), {Volume = musicDucked and eventLevel * 0.2 or eventLevel}):Play()
		TweenService:Create(music, TweenInfo.new(1.2), {Volume = 0}):Play()
	else
		TweenService:Create(music, TweenInfo.new(1.5), {Volume = musicTarget()}):Play()
	end
end

return Sfx
