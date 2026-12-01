-- Gemeinsame Lichtstimmung der Welt (Major Update): Grundwerte plus eine aktive Stimmung,
-- z. B. die Sternennacht einer Event-Welt. Szenen, die das Licht kurz uebernehmen (Schlupf-Szene,
-- Intro), melden sich mit hold() an und geben es mit release() zurueck. Danach blendet LightMood
-- auf die Stimmung, die gerade gilt - auch wenn sich das Event in der Zwischenzeit geaendert hat.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Root = game.ReplicatedStorage.BreedADuck
local EventData = require(Root.Shared.EventData)
local LightMood = {}

-- Diese Werte verwaltet LightMood (je Gruppe die Instanz im Lighting-Dienst)
local KEYS = {
	Lighting = {"ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ExposureCompensation"},
	Atmosphere = {"Density", "Color", "Decay", "Haze", "Glare"},
	Grade = {"TintColor", "Saturation", "Contrast", "Brightness"},
	Bloom = {"Intensity", "Threshold", "Size"},
	Sky = {"MoonAngularSize"},
}

local base: {[string]: {[string]: any}}? = nil
local mood: {[string]: {[string]: any}}? = nil
local holds = 0
local holdSince = 0
local HOLD_LIMIT = 45 -- Sicherheitsnetz: so lange haelt eine Szene das Licht hoechstens
local settleUntil = 0
local tweens: {Tween} = {}
local clock: NumberValue? = nil

local function instances(): {[string]: Instance?}
	return {
		Lighting = Lighting,
		Atmosphere = Lighting:FindFirstChildOfClass("Atmosphere"),
		-- die benannte Farbkorrektur der Welt (das Intro legt kurzzeitig eine eigene an)
		Grade = Lighting:FindFirstChild("ColorCorrection") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect"),
		Bloom = Lighting:FindFirstChildOfClass("BloomEffect"),
		Sky = Lighting:FindFirstChildOfClass("Sky"),
	}
end

local function capture()
	local values = {}
	for group, inst in pairs(instances()) do
		if inst then
			local entry = {}
			for _, key in ipairs(KEYS[group]) do
				entry[key] = (inst :: any)[key]
			end
			values[group] = entry
		end
	end
	base = values
end

-- Werte, die die Welt gerade haben soll (Grundwerte, ueberschrieben von der aktiven Stimmung)
function LightMood.target(): {[string]: {[string]: any}}
	if not base then
		capture()
	end
	local result = {}
	for group, values in pairs(base :: any) do
		local merged = table.clone(values)
		if group == "Lighting" then merged.ClockTime = EventData.cycleHour() or merged.ClockTime end
		local over = mood and mood[group]
		if over then
			for key, value in pairs(over) do
				if merged[key] ~= nil then
					merged[key] = value
				end
			end
		end
		result[group] = merged
	end
	return result
end

local function stopTweens()
	for _, tween in ipairs(tweens) do
		tween:Cancel()
	end
	tweens = {}
	if clock then
		clock:Destroy()
		clock = nil
	end
end

-- Uhrzeit immer vorwaerts drehen (Sonnenuntergang/-aufgang statt Zeitreise rueckwaerts)
local function tweenClock(goal: number, duration: number)
	local from = Lighting.ClockTime
	local delta = (goal - from) % 24
	if delta < 0.01 then
		return
	end
	local value = Instance.new("NumberValue")
	value.Value = from
	value.Changed:Connect(function(current: number)
		Lighting.ClockTime = current % 24
	end)
	clock = value
	local tween = TweenService:Create(value, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {Value = from + delta})
	table.insert(tweens, tween)
	tween:Play()
end

-- Blendet auf die gueltige Stimmung (solange keine Szene das Licht haelt)
function LightMood.apply(duration: number?)
	if holds > 0 then
		if os.clock() - holdSince < HOLD_LIMIT then
			return
		end
		holds = 0
	end
	stopTweens()
	local time = duration or 0
	settleUntil = os.clock() + time
	local insts = instances()
	for group, values in pairs(LightMood.target()) do
		local inst = insts[group]
		if inst then
			local props = table.clone(values)
			if group == "Lighting" then
				local goal = props.ClockTime
				props.ClockTime = nil
				if time > 0 then
					tweenClock(goal, time)
				else
					Lighting.ClockTime = goal
				end
			end
			if time > 0 then
				local tween = TweenService:Create(inst, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props)
				table.insert(tweens, tween)
				tween:Play()
			else
				for key, value in pairs(props) do
					(inst :: any)[key] = value
				end
			end
		end
	end
end

-- Neue Stimmung setzen (nil = zurueck zu den Grundwerten). Ohne aktive Stimmung werden die
-- Grundwerte vorher frisch gemerkt, damit z. B. eine Admin-Tageszeit erhalten bleibt.
function LightMood.set(newMood: {[string]: {[string]: any}}?, duration: number?)
	-- nur im Ruhezustand neu merken (nicht mitten in einer Ueberblendung)
	if not mood and holds == 0 and os.clock() >= settleUntil then
		stopTweens()
		capture()
	end
	mood = newMood
	LightMood.apply(duration)
end

function LightMood.current(): {[string]: {[string]: any}}?
	return mood
end

-- Szenen uebernehmen das Licht ...
function LightMood.hold()
	if holds == 0 then
		if not base then
			capture()
		end
		holdSince = os.clock()
	end
	holds += 1
	stopTweens()
end

-- Studio-Standbilder: angehaltene Zeit zaehlt nicht gegen das Sicherheitsnetz (HOLD_LIMIT)
function LightMood.extend(seconds: number)
	if holds > 0 then
		holdSince += seconds
	end
end

-- ... und geben es zurueck: danach gilt wieder die aktuelle Stimmung
function LightMood.release(duration: number?)
	holds = math.max(0, holds - 1)
	if holds == 0 then
		LightMood.apply(duration)
	end
end

capture()

Root:GetAttributeChangedSignal("DayCycleEpoch"):Connect(function()
	if holds == 0 and not (mood and mood.Lighting and mood.Lighting.ClockTime) then
		LightMood.apply(3)
	end
end)

game:GetService("RunService").Heartbeat:Connect(function()
	if holds > 0 or os.clock() < settleUntil or (mood and mood.Lighting and mood.Lighting.ClockTime) then return end
	local camera = workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Scriptable then return end
	local hour = EventData.cycleHour()
	if hour then Lighting.ClockTime = hour end
end)

return LightMood
