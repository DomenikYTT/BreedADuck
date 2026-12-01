-- Startet regelmaessig Server-Events. Der Zustand liegt als Attribut an ReplicatedStorage.BreedADuck,
-- damit Formeln auf Server und Client denselben Bonus sehen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Root = ReplicatedStorage.BreedADuck
local EventData = require(Root.Shared.EventData)

local EventService = {}

local rng = Random.new()
local lastId: string? = nil
local running = false

local function now(): number
	return workspace:GetServerTimeNow()
end

function EventService.setWorldHour(hour: number)
	Root:SetAttribute("DayCycleEpoch", now() - (hour % 24) * EventData.CYCLE_SECONDS / 24)
end

local function eventDelay(first: boolean): number
	local interval = rng:NextNumber(EventData.INTERVAL_MIN, EventData.INTERVAL_MAX)
	return interval * (first and 0.5 or 1) / (1 + EventData.EVENT_RATE_BONUS)
end

function EventService.start(id: string?, endsAt: number?)
	local event = EventData.get(id)
	if not event then
		-- Gewichtete Auswahl (z. B. das Candy-Event kommt oefter), nie zweimal dasselbe
		local pool, total = {}, 0
		for _, e in ipairs(EventData.List) do
			if e.id ~= lastId then
				table.insert(pool, e)
				total += e.weight or 1
			end
		end
		local roll = rng:NextNumber() * total
		event = pool[#pool]
		for _, e in ipairs(pool) do
			roll -= e.weight or 1
			if roll <= 0 then
				event = e
				break
			end
		end
	end
	lastId = event.id
	local ends = endsAt or now() + EventData.duration(event.id)
	Root:SetAttribute("Event", event.id)
	Root:SetAttribute("EventEnds", ends)
	Root:SetAttribute("NextEvent", ends + eventDelay(false))
	Root.Remotes.Fx:FireAllClients("event", {id = event.id, ends = ends})
	Root.Remotes.Notify:FireAllClients("Server-Event: " .. event.name .. "! " .. event.desc, "gold")
end

function EventService.stop()
	if Root:GetAttribute("Event") then
		Root:SetAttribute("Event", nil)
		Root:SetAttribute("EventEnds", nil)
		Root.Remotes.Fx:FireAllClients("eventEnded", {})
	end
end

function EventService.init()
	if running then
		return
	end
	running = true
	EventService.setWorldHour(game:GetService("Lighting").ClockTime)
	Root:SetAttribute("NextEvent", now() + eventDelay(true))
	-- Studio-Test: Events per BindableEvent ausloesen (ServerStorage.BreedDebugEvent:Fire("goldrush"))
	local debug = ServerStorage:FindFirstChild("BreedDebugEvent")
	if not debug then
		debug = Instance.new("BindableEvent")
		debug.Name = "BreedDebugEvent"
		debug.Parent = ServerStorage
	end
	debug.Event:Connect(function(id: string?)
		if id == "stop" then
			EventService.stop()
		else
			EventService.start(id)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ends = Root:GetAttribute("EventEnds")
			if ends and now() >= ends then
				EventService.stop()
			end
			local nextAt = Root:GetAttribute("NextEvent")
			if not Root:GetAttribute("Event") and nextAt and now() >= nextAt then
				EventService.start()
			end
		end
	end)
end

return EventService
