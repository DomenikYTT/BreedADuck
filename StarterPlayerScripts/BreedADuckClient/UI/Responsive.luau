--!strict
-- Zentrales Responsive-System fuer alle GUIs von Breed a Duck.
-- * Erkennt das Geraet (Smartphone, Tablet, PC/Laptop, Konsole) und berechnet daraus EINEN
--   einheitlichen UI-Massstab (Referenz 1400 x 780).
-- * Jede mit Kit.scaled(...) angemeldete Flaeche bekommt diesen Massstab. Fenster mit fester Groesse
--   werden zusaetzlich so weit verkleinert, dass sie vollstaendig in den sichtbaren Bereich passen
--   (nichts wird abgeschnitten).
-- * Responsive.changed feuert bei jeder Aenderung (Fenstergroesse, Drehen, Eingabegeraet), damit
--   Layouts wie die HUD-Spalten (UI.HudLayout) neu angeordnet werden koennen.
-- Zum Testen: Responsive.simulate(Vector2.new(844, 390), "phone") / Responsive.simulate(nil)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Responsive = {}

Responsive.REFERENCE = Vector2.new(1400, 780)

Responsive.REFERENCE_PORTRAIT = Vector2.new(800, 1400)

-- Grenzen des Massstabs je Geraet: kleine Bildschirme duerfen kleiner werden, Konsolen (TV) groesser
Responsive.LIMITS = {
	phone = {min = 0.4, max = 0.78, margin = 8},
	tablet = {min = 0.55, max = 1.0, margin = 12},
	desktop = {min = 0.5, max = 1.2, margin = 12},
	console = {min = 0.8, max = 1.45, margin = 24}, -- TV-Sicherheitsrand
}

-- Individuelle Profile fuer Handys und iPads/Tablets (nach kurzer Bildschirmseite in Roblox-Punkten)
--   short = kuerzeste Seite, Beispiele in Klammern
--   collapse = was beim Start eingeklappt ist (Spieler kann es jederzeit aufklappen)
Responsive.PROFILES = {
	{id = "phone_small", device = "phone", maxShort = 379, min = 0.4, max = 0.58, margin = 6, -- iPhone SE / mini, kleine Androids (360-375)
		collapse = {Leaderboard = true, SideButtons = false}},
	{id = "phone", device = "phone", maxShort = 419, min = 0.44, max = 0.66, margin = 8, -- iPhone 12-16, Pixel (390-412)
		collapse = {Leaderboard = true}},
	{id = "phone_large", device = "phone", maxShort = 599, min = 0.48, max = 0.74, margin = 10, -- iPhone Plus/Pro Max, grosse Androids (428-480)
		collapse = {Leaderboard = true}},
	{id = "tablet_small", device = "tablet", maxShort = 799, min = 0.58, max = 0.85, margin = 12, -- iPad mini, 7-8"-Tablets (600-768)
		collapse = {}},
	{id = "tablet", device = "tablet", maxShort = 999, min = 0.66, max = 0.98, margin = 14, -- iPad / iPad Air / Pro 11" (810-834)
		collapse = {}},
	{id = "tablet_large", device = "tablet", maxShort = math.huge, min = 0.78, max = 1.1, margin = 16, -- iPad Pro 12.9" (1024)
		collapse = {}},
}
Responsive.PROFILE_DESKTOP = {id = "desktop", device = "desktop", min = 0.5, max = 1.2, margin = 12, collapse = {}}
Responsive.PROFILE_CONSOLE = {id = "console", device = "console", min = 0.8, max = 1.45, margin = 24, collapse = {}}

Responsive.userScale = 1 -- Einstellung "UI-Groesse" des Spielers

local changedEvent = Instance.new("BindableEvent")
Responsive.changed = changedEvent.Event

local simulated: {size: Vector2, device: string}? = nil
local entries: {any} = {}
local queued = false

function Responsive.viewport(): Vector2
	if simulated then
		return simulated.size
	end
	local camera = workspace.CurrentCamera
	return camera and camera.ViewportSize or Responsive.REFERENCE
end

-- Oberer Bereich, den die Roblox-Leiste belegt (die HUD-GUIs ignorieren den Inset)
function Responsive.topInset(): number
	if simulated then
		return 58
	end
	local inset = GuiService:GetGuiInset()
	return inset.Y
end

function Responsive.device(): string
	if simulated then
		return simulated.device
	end
	if GuiService:IsTenFootInterface() then
		return "console"
	end
	local size = Responsive.viewport()
	local short = math.min(size.X, size.Y)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	if touchOnly then
		return short < 600 and "phone" or "tablet"
	end
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled then
		return "console"
	end
	-- sehr kleine Fenster (z. B. Studio-Geraeteemulation) wie ein Smartphone behandeln
	if short < 480 then
		return "phone"
	end
	return "desktop"
end

function Responsive.isPortrait(): boolean
	local size = Responsive.viewport()
	return size.Y > size.X
end

-- Genaues Profil (Handy klein/normal/gross, Tablet klein/normal/gross, PC, Konsole)
function Responsive.profile(): any
	local device = Responsive.device()
	if device == "console" then
		return Responsive.PROFILE_CONSOLE
	elseif device == "desktop" then
		return Responsive.PROFILE_DESKTOP
	end
	local size = Responsive.viewport()
	local short = math.min(size.X, size.Y)
	for _, profile in ipairs(Responsive.PROFILES) do
		if profile.device == device and short <= profile.maxShort then
			return profile
		end
	end
	-- Handy-Erkennung, aber grosse Flaeche (oder umgekehrt): passendes Profil nach Groesse waehlen
	for _, profile in ipairs(Responsive.PROFILES) do
		if short <= profile.maxShort then
			return profile
		end
	end
	return Responsive.PROFILE_DESKTOP
end

function Responsive.limits(): any
	return Responsive.profile()
end

function Responsive.margin(): number
	return Responsive.limits().margin
end

-- Einheitlicher Massstab fuer alle GUIs
function Responsive.scale(): number
	local size = Responsive.viewport()
	local limits = Responsive.limits()
	-- Hochformat (Handy/iPad hochkant) wird gegen eine hohe Referenz gemessen
	local reference = (size.Y > size.X) and Responsive.REFERENCE_PORTRAIT or Responsive.REFERENCE
	local base = math.min(size.X / reference.X, size.Y / reference.Y)
	return math.clamp(base, limits.min, limits.max) * Responsive.userScale
end

-- Sichtbarer Bereich (ohne Roblox-Leiste und Rand), in GUI-Pixeln
function Responsive.available(): Vector2
	local size = Responsive.viewport()
	local margin = Responsive.margin()
	return Vector2.new(size.X - margin * 2, size.Y - Responsive.topInset() - margin * 2)
end

-- Massstab fuer eine Flaeche mit Grundgroesse base (unskaliert), die vollstaendig sichtbar sein muss
function Responsive.fitScale(base: Vector2, reserve: Vector2?): number
	local scale = Responsive.scale()
	if base.X <= 0 or base.Y <= 0 then
		return scale
	end
	local available = Responsive.available() - (reserve or Vector2.zero)
	local fit = math.min(available.X / base.X, available.Y / base.Y)
	return math.max(0.25, math.min(scale, fit))
end

local function fixedSize(frame: Instance): Vector2?
	if not frame:IsA("GuiObject") then
		return nil
	end
	local gui = frame :: GuiObject
	if gui.AutomaticSize ~= Enum.AutomaticSize.None then
		return nil
	end
	local size = gui.Size
	if size.X.Scale ~= 0 or size.Y.Scale ~= 0 or size.X.Offset <= 0 or size.Y.Offset <= 0 then
		return nil
	end
	return Vector2.new(size.X.Offset, size.Y.Offset)
end

local function apply(entry: any)
	local uiScale: UIScale = entry.uiScale
	local value
	if entry.fit == false then
		value = Responsive.scale()
	else
		local base = entry.fitSize or fixedSize(entry.frame)
		value = base and Responsive.fitScale(base, entry.reserve) or Responsive.scale()
	end
	value *= entry.multiplier or 1
	if math.abs(uiScale.Scale - value) > 0.0005 then
		uiScale.Scale = value
	end
end

function Responsive.update()
	queued = false
	for index = #entries, 1, -1 do
		local entry = entries[index]
		if entry.uiScale.Parent then
			apply(entry)
		else
			table.remove(entries, index)
		end
	end
	changedEvent:Fire(Responsive.info())
end

local function queue()
	if queued then
		return
	end
	queued = true
	task.defer(Responsive.update)
end
Responsive.queue = queue

-- Meldet einen UIScale an. opts:
--   fit = false        -> nur der einheitliche Massstab (z. B. Leisten mit eigener Anordnung)
--   fitSize = Vector2  -> Grundgroesse inkl. ueberstehender Teile (Titel-Banner, Schliessen-Knopf ...)
--   reserve = Vector2  -> zusaetzlich frei zu haltender Platz
--   multiplier = number
function Responsive.bind(uiScale: UIScale, frame: Instance, opts: any?): UIScale
	local o = opts or {}
	local entry = {uiScale = uiScale, frame = frame, fit = o.fit, fitSize = o.fitSize, reserve = o.reserve, multiplier = o.multiplier}
	table.insert(entries, entry)
	apply(entry)
	if frame:IsA("GuiObject") and o.fit ~= false and not o.fitSize then
		-- feste Groesse kann sich spaeter aendern (z. B. Fenster werden umgebaut)
		(frame :: GuiObject):GetPropertyChangedSignal("Size"):Connect(function()
			if uiScale.Parent then
				apply(entry)
			end
		end)
	end
	return uiScale
end

function Responsive.setOptions(uiScale: UIScale, opts: any)
	for _, entry in ipairs(entries) do
		if entry.uiScale == uiScale then
			for key, value in pairs(opts) do
				entry[key] = value
			end
			apply(entry)
		end
	end
end

function Responsive.info(): any
	return {
		device = Responsive.device(),
		profile = Responsive.profile().id,
		viewport = Responsive.viewport(),
		scale = Responsive.scale(),
		margin = Responsive.margin(),
		topInset = Responsive.topInset(),
		portrait = Responsive.isPortrait(),
		touch = UserInputService.TouchEnabled,
	}
end

-- Nur zum Testen: Bildschirmgroesse und Geraet vortaeuschen (nil = echte Werte)
function Responsive.simulate(size: Vector2?, device: string?)
	simulated = size and {size = size, device = device or "desktop"} or nil
	Responsive.update()
end

local function watchCamera(camera: Camera?)
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(queue)
	end
end
watchCamera(workspace.CurrentCamera)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	watchCamera(workspace.CurrentCamera)
	queue()
end)
UserInputService.LastInputTypeChanged:Connect(queue)
pcall(function()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(queue)
end)

return Responsive
