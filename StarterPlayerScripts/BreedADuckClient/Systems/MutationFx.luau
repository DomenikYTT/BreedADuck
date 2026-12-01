--!nonstrict
-- Client-Teil der Mutationen:
--   * Fx "mutation"      -> Cutscene abspielen (nur beim Besitzer, ueberspringbar, nacheinander in einer Warteschlange)
--   * Fx "mutationEvent" -> kleine Meldung, wenn ein Mutation Event startet oder endet
-- Die Cutscenes selbst stehen in Build.MutationBuilder.
--
-- Start: MutationFx.init() einmal im Client-Hauptscript aufrufen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Remotes = Root:WaitForChild("Remotes")
local MutationData = require(Root.Shared:WaitForChild("MutationData"))
local MutationBuilder = require(Root.Build:WaitForChild("MutationBuilder"))

local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.Fx)

local MutationFx = {}

local queue: {any} = {}
local running = false

local function hud(): any
	local ok, module = pcall(function()
		return require(script.Parent.Parent.UI.Hud)
	end)
	return ok and module or nil
end

local function notify(text: string, style: string?)
	local Hud = hud()
	if Hud and Hud.notify then
		pcall(Hud.notify, text, style or "gold")
	end
end

-- Ist gerade etwas anderes los (Schluepf-Szene, Fenster offen ...)? Dann warten wir kurz.
local function otherSceneBusy(): boolean
	local ok, EventWorld = pcall(function()
		return require(script.Parent.EventWorld)
	end)
	if ok and EventWorld and EventWorld.isBusy then
		local busyOk, busy = pcall(EventWorld.isBusy)
		return busyOk and busy == true
	end
	return false
end

-- Gehoert die Kamera gerade einer anderen Szene (Schluepf-Szene, Intro, Kamerafahrt)?
local function cameraTaken(): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable and not MutationBuilder.isPlaying()
end

local function processQueue()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local item = table.remove(queue, 1)
			-- warten, bis keine andere Szene laeuft (hoechstens 45 s, dann trotzdem abspielen).
			-- Cutscenes laufen strikt nacheinander: nie zwei gleichzeitig, nie waehrend einer fremden Kamerafahrt.
			local waited = 0
			while (MutationBuilder.isPlaying() or otherSceneBusy() or cameraTaken()) and waited < 45 do
				task.wait(0.4)
				waited += 0.4
			end
			local finished = false
			local started, err = pcall(MutationBuilder.playCutscene, item.added, {
				duckId = item.duck,
				before = item.before,
				after = item.after,
				shiny = item.shiny,
				Fx = Fx,
				Sfx = Sfx,
				onDone = function()
					finished = true
				end,
			})
			if not started then
				warn("[Mutation] Cutscene fehlgeschlagen: " .. tostring(err))
				finished = true
			end
			local guard = 0
			while not finished and guard < 180 do
				task.wait(0.2)
				guard += 0.2
			end
			notify(MutationData.t("mut.gotOne", MutationData.nameOf(item.added)), "gold")
			task.wait(0.4)
		end
		running = false
	end)
end

function MutationFx.init()
	Remotes:WaitForChild("Fx").OnClientEvent:Connect(function(kind: string, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "mutation" then
			if type(payload.added) == "string" and MutationData.get(payload.added) and type(payload.duck) == "string" then
				table.insert(queue, {
					added = payload.added,
					duck = payload.duck,
					before = MutationData.normalize(payload.before),
					after = MutationData.normalize(payload.after),
					shiny = payload.shiny == true,
				})
				processQueue()
			end
		elseif kind == "mutationEvent" then
			local mutation = MutationData.get(payload.id)
			if not mutation then
				return
			end
			if payload.action == "start" then
				notify(MutationData.t("mut.started", mutation.icon .. " " .. MutationData.nameOf(mutation.id)), "gold")
				Sfx.play("event", 1, 0.6)
			elseif payload.action == "stop" or payload.action == "end" then
				notify(MutationData.t("mut.stopped", mutation.icon .. " " .. MutationData.nameOf(mutation.id)), "info")
			end
		end
	end)
end

return MutationFx