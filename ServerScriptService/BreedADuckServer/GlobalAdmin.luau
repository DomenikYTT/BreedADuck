-- Cross-server transport for the global admin actions.
local MessagingService = game:GetService("MessagingService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Root = game.ReplicatedStorage.BreedADuck
local EventData = require(Root.Shared.EventData)
local EventService = require(script.Parent.EventService)
local topic = "BreedADuck.Admin.v1" .. (RunService:IsStudio() and ".Studio" or "")
local seen = {}
local lastTime, lastId = 0, ""
local GlobalAdmin = {}
local extraHandler = nil

-- Rate-Limit gegen "Too many publish requests"
local BUCKET_MAX = 6          -- so viele Nachrichten sofort hintereinander
local REFILL_PER_SECOND = 1   -- danach dauerhaft 1 pro Sekunde
local FAIL_BACKOFF = 10       -- Sekunden Pause, wenn Roblox trotzdem ablehnt
local bucket = BUCKET_MAX
local bucketAt = os.clock()
local backoffUntil = 0
local lastWarn = 0

local function takeToken(): boolean
	local now = os.clock()
	if now < backoffUntil then
		return false
	end
	bucket = math.min(BUCKET_MAX, bucket + (now - bucketAt) * REFILL_PER_SECOND)
	bucketAt = now
	if bucket < 1 then
		return false
	end
	bucket -= 1
	return true
end

function GlobalAdmin.setHandler(callback)
	extraHandler = callback
end

local function apply(message)
	local now = workspace:GetServerTimeNow()
	if type(message) ~= "table" or type(message.key) ~= "string" or type(message.at) ~= "number"
		or math.abs(now - message.at) > 120 then return end
	for key, expires in seen do
		if now >= expires then seen[key] = nil end
	end
	if seen[message.key] then return end
	if message.action == "announce" then
		if type(message.text) ~= "string" or type(message.from) ~= "string" then return end
		seen[message.key] = now + 125
		Root.Remotes.Fx:FireAllClients("adminAnnounce", {text = message.text, from = message.from})
	elseif message.action == "event" then
		if message.id ~= "stop" and (type(message.id) ~= "string" or not EventData.get(message.id)) then return end
		if message.at < lastTime or (message.at == lastTime and message.key <= lastId) then return end
		lastTime, lastId = message.at, message.key
		seen[message.key] = now + 125
		local ends = message.id ~= "stop" and message.at + EventData.duration(message.id)
		if ends and ends <= now then return end
		EventService.stop()
		if ends then EventService.start(message.id, ends) end
	elseif message.action == "coinRain" or message.action == "fun" or message.action == "time"
		or message.action == "music" or message.action == "adminCommand" then
		if not extraHandler then return end
		seen[message.key] = now + 125
		extraHandler(message)
	end
end

function GlobalAdmin.init()
	task.spawn(function()
		local delaySeconds = 2
		while true do
			local ok, connection = pcall(function()
				return MessagingService:SubscribeAsync(topic, function(envelope)
					apply(envelope.Data)
				end)
			end)
			if ok then return end
			warn("[GlobalAdmin] SubscribeAsync: " .. tostring(connection))
			task.wait(delaySeconds)
			delaySeconds = math.min(delaySeconds * 2, 60)
		end
	end)
end

function GlobalAdmin.send(message)
	if not takeToken() then
		return false, "Bitte kurz warten, Global-Befehle sind begrenzt."
	end
	message.key = HttpService:GenerateGUID(false)
	message.at = workspace:GetServerTimeNow()
	if #HttpService:JSONEncode(message) > 980 then
		return false, "Bitte kürze die Durchsage."
	end
	local ok, err = pcall(MessagingService.PublishAsync, MessagingService, topic, message)
	if not ok then
		backoffUntil = os.clock() + FAIL_BACKOFF
		if os.clock() - lastWarn > 30 then
			lastWarn = os.clock()
			warn("[GlobalAdmin] PublishAsync: " .. tostring(err))
		end
		return false, "Globaler Versand ist gerade überlastet. Bitte in ein paar Sekunden erneut versuchen."
	end
	apply(message)
	return true, "An die laufenden Server gesendet."
end

return GlobalAdmin