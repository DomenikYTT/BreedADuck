local ServerScriptService = game:GetService("ServerScriptService")
local AdminService = require(ServerScriptService:WaitForChild("BreedADuckServer"):WaitForChild("AdminService"))

local RestartsnAfk = {}

function RestartsnAfk.announceRestart(restartTime: DateTime, source: Enum.CloseReason, attributes: {[string]: any}?)
	print("Restart Announcer: Event Fired.")

	-- Rohtext = Fallback, Key = wird vom Client uebersetzt
	local sender, fromKey = "Server", "warnings.restartFromServer"
	if source == Enum.CloseReason.RobloxMaintenance then
		sender, fromKey = "Roblox Maintenance", "warnings.restartFromMaintenance"
	elseif source == Enum.CloseReason.DeveloperUpdate then
		sender, fromKey = "Developer Update", "warnings.restartFromUpdate"
	end

	local message = attributes and attributes.message
	local reason, reasonKey
	if type(message) == "string" and message:match("%S") then
		reason = message -- eigene Nachricht aus dem Creator Hub: nicht uebersetzbar
	elseif source == Enum.CloseReason.RobloxMaintenance then
		reason, reasonKey = "Servers are shutting down for Roblox maintenance.", "warnings.restartReasonMaintenance"
	elseif source == Enum.CloseReason.DeveloperUpdate then
		reason, reasonKey = "Restarting servers for an update.", "warnings.restartReasonUpdate"
	else
		reason, reasonKey = "Server restart scheduled.", "warnings.restartReasonUnknown"
	end

	local ok, err = pcall(AdminService.timerAnnounce, sender, {
		text = reason,
		textKey = reasonKey,
		fromKey = fromKey,
		endsAt = restartTime.UnixTimestampMillis / 1000,
	})
	if not ok then
		warn("Restart timer failed:", err)
	end
end

game.ServerRestartScheduled:Connect(function(restartTime, source, attributes)
	print("Restart Event Triggered.")
	RestartsnAfk.announceRestart(restartTime, source, attributes)
end)

return RestartsnAfk