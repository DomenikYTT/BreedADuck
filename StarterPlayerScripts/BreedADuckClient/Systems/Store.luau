-- Client-Spiegel des Spielstands und Zugang zu den Server-Aktionen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Remotes")

local Store = {}
Store.data = nil :: any
Store.notify = nil :: ((string, string?) -> ())?

local listeners: {[string]: {[any]: (any) -> ()}} = {}

local function fire(key: string, value: any)
	local group = listeners[key]
	if group then
		for _, callback in pairs(group) do
			task.spawn(callback, value)
		end
	end
end

-- Holt den Spielstand. Wartet, bis der Server den Spieler fertig geladen hat.
function Store.init()
	while not Store.data do
		local ok, state = pcall(function()
			return Remotes.Action:InvokeServer("GetState")
		end)
		if ok and state then
			Store.data = state
		else
			task.wait(0.4)
		end
	end
	Remotes.StateUpdate.OnClientEvent:Connect(function(patch: any)
		for key, value in pairs(patch) do
			Store.data[key] = value
		end
		for key, value in pairs(patch) do
			fire(key, value)
		end
		fire("*", patch)
	end)
end

-- Horcht auf ein Datenfeld. "*" meldet jede Aenderung. Gibt eine Abmelde-Funktion zurueck.
function Store.on(key: string, callback: (any) -> ()): () -> ()
	listeners[key] = listeners[key] or {}
	local token = {}
	listeners[key][token] = callback
	return function()
		listeners[key][token] = nil
	end
end

-- Fuehrt eine Server-Aktion aus. Fehlermeldungen landen automatisch als Hinweis in der UI.
function Store.call(action: string, ...: any): any
	local ok, response = pcall(function(...)
		return Remotes.Action:InvokeServer(action, ...)
	end, ...)
	if not ok or not response then
		return {ok = false}
	end
	if response.message and Store.notify then
		Store.notify(response.message, response.ok and "success" or "error")
	end
	return response
end

return Store
