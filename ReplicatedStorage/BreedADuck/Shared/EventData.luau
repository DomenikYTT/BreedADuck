--!strict
-- Server-Events: wechseln regelmaessig und gelten fuer alle Spieler auf dem Server.
local EventData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

EventData.List = {
	{id = "starfall", name = "Sternschnuppen-Regen", desc = "Alle Enten legen doppelt so schnell!", color = c(255, 220, 120)},
	{id = "goldrush", name = "Goldrausch", desc = "Alle Eier sind doppelt so viel wert!", color = c(255, 190, 40)},
	{id = "luckymoon", name = "Glücksmond", desc = "Brut-Eier schlüpfen mit doppeltem Glück!", color = c(176, 130, 255)},
	{id = "turbohatch", name = "Turbo-Brüten", desc = "Neue Brut-Eier schlüpfen doppelt so schnell!", color = c(80, 224, 200)},
	-- Limitiertes Candy-Event (5 Minuten): Candy-Regen, Candy Duck, Glücksrad (siehe CandyData)
	{id = "candy", name = "Candy-Event", desc = "Süßigkeiten regnen und Candy-Enten schlüpfen!", color = c(255, 120, 190), duration = 5 * 60, weight = 3},
}

EventData.ById = {}
for _, event in ipairs(EventData.List) do
	(EventData.ById :: any)[event.id] = event
end

EventData.CYCLE_SECONDS = 20 * 60
EventData.EVENT_RATE_BONUS = 0.10

function EventData.cycleHour(): number?
	local epoch = script.Parent.Parent:GetAttribute("DayCycleEpoch")
	if type(epoch) ~= "number" then return nil end
	return ((workspace:GetServerTimeNow() - epoch) * 24 / EventData.CYCLE_SECONDS) % 24
end

EventData.INTERVAL_MIN = 8 * 60
EventData.INTERVAL_MAX = 12 * 60
EventData.DURATION = 3 * 60

function EventData.get(id: string?): any
	return id and (EventData.ById :: any)[id] or nil
end

-- Dauer eines Events in Sekunden (eigene Dauer oder Standard)
function EventData.duration(id: string?): number
	local event = EventData.get(id)
	return event and event.duration or EventData.DURATION
end

-- Aktives Event (gilt auf Server und Client, weil die Attribute repliziert werden)
function EventData.active(): string?
	local root = script.Parent.Parent
	local id = root:GetAttribute("Event")
	local ends = root:GetAttribute("EventEnds")
	if type(id) == "string" and id ~= "" and type(ends) == "number" and workspace:GetServerTimeNow() < ends then
		return id
	end
	return nil
end

return EventData
