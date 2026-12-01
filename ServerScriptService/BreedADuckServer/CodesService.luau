
--!strict
-- Codesystem: Codes pruefen, Belohnungen vergeben und Einloesungen speichern.

local ReplicatedStorage = game:GetService("ReplicatedStorage")


local GroupService = game:GetService("GroupService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")

local Codes = require(Root:WaitForChild("Codes"))
local EggData = require(Shared:WaitForChild("EggData"))
local PetEggData = require(Shared:WaitForChild("PetEggData"))
local PetData = require(Shared:WaitForChild("PetData"))
local DuckData = require(Shared:WaitForChild("DuckData"))
local ShopData = require(Shared:WaitForChild("ShopData"))

local Session = require(script.Parent.Session)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)
local PetService = require(script.Parent.PetService)
local GameService = require(script.Parent.GameService)

local CodesService = {}

local result = Actions.result

local MAX_CODE_LENGTH = 40
local MAX_REWARD_AMOUNT = 1000000000

local CURRENCIES = {
	coins = true,
	gold = true,
	ducklings = true,
	candy = true,
}

-- Code vereinheitlichen -----------------------------------------------------

local function normalizeCode(code: string): string
	return string.upper(string.gsub(code, "^%s*(.-)%s*$", "%1"))
end

-- Ablaufdatum pruefen -------------------------------------------------------

local function isExpired(dateString: string): boolean
	-- -1 bedeuted: kein ablaufsdatum
	
	if dateString == "-1" then
		return false
	end
	
	
	local day, month, year = string.match(
		dateString,
		"^(%d%d)/(%d%d)/(%d%d%d%d)$"
	)

	if not day then
		warn("[CodesService] Ungültiges Datumsformat:", dateString)
		return true
	end

	local d = tonumber(day)
	local m = tonumber(month)
	local y = tonumber(year)

	if not d or not m or not y then
		return true
	end

	local success, expiration = pcall(function()
		local date = DateTime.fromUniversalTime(
			y, m, d, 23, 59, 59
		)

		local check = date:ToUniversalTime()

		if check.Day ~= d
			or check.Month ~= m
			or check.Year ~= y
		then
			return nil
		end

		return date.UnixTimestampMillis / 1000
	end)

	if not success or not expiration then
		warn("[CodesService] Ungültiges Ablaufdatum:", dateString)
		return true
	end

	return DateTime.now().UnixTimestampMillis / 1000 > expiration
end
-- Belohnungsmenge pruefen ---------------------------------------------------

local function getAmount(reward: any): number?
	local amount = reward.Amount

	if amount == nil then
		return 1
	end

	if type(amount) ~= "number"
		or amount ~= amount
		or amount == math.huge
		or amount == -math.huge
	then
		return nil
	end

	amount = math.floor(amount)

	if amount < 1 or amount > MAX_REWARD_AMOUNT then
		return nil
	end

	return amount
end

-- Alle Belohnungen vor der Vergabe validieren -------------------------------

local function validateReward(reward: any): boolean
	if type(reward) ~= "table" then
		return false
	end

	local amount = getAmount(reward)
	if not amount then
		return false
	end

	if reward.Type == "Currency" then
		if type(reward.Item) ~= "string" then
			return false
		end

		local currency = string.lower(reward.Item)
		return CURRENCIES[currency] == true

	elseif reward.Type == "Item" then
		if type(reward.Item) ~= "string"
			or type(reward.Name) ~= "string"
			or reward.Name == "" then
			return false
		end

		local item = string.upper(reward.Item)

		if item == "BOOST" then
			if not ShopData.boost(reward.Name) then
				return false
			end

			local duration = reward.duration

			if duration ~= nil then
				if type(duration) ~= "number"
					or duration ~= duration
					or duration == math.huge
					or duration == -math.huge
					or duration < 1 then
					return false
				end
			end

			return true

		elseif item == "EGG" then
			return EggData.hatch(reward.Name) ~= nil

		elseif item == "PET_EGG" then
			return PetEggData.get(reward.Name) ~= nil

		elseif item == "PET" then
			return PetData.get(reward.Name) ~= nil

		elseif item == "DUCK" then
			return DuckData.get(reward.Name) ~= nil
		end
	end

	return false
end

-- Belohnungen vergeben ------------------------------------------------------

local function grantReward(session: any, reward: any)
	local amount = getAmount(reward) or 1

	if reward.Type == "Currency" then
		local currency = string.lower(reward.Item)

		CurrencyService.add(
			session,
			currency,
			amount,
			"code"
		)

	elseif reward.Type == "Item" then
		local item = string.upper(reward.Item)
		local name = reward.Name

		if item == "EGG" or item == "PET_EGG" then
			CurrencyService.grant(session, {
				egg = name,
				amount = amount,
			}, "code")

		elseif item == "PET" then
			for _ = 1, amount do
				PetService.grant(session, name, "code")
			end

		elseif item == "DUCK" then
			for _ = 1, amount do
				GameService.grantDuck(session, name)
			end

		elseif item == "BOOST" then
			local duration = reward.duration or 300

			CurrencyService.addBoost(
				session,
				name,
				math.floor(duration)
			)
		end
	end
end

-- Code einloesen ------------------------------------------------------------

local GROUP_ID = 367397615


function CodesService.redeem(session: any, rawCode: string): any
	
	
	print("[CodesService] Redeem aufgerufen!")

	if session == nil then
		warn("[CodesService] Session ist nil!")
		return result(false, "Session nicht gefunden.")
	end

	if session.player == nil then
		warn("[CodesService] Player ist nil!")
		return result(false, "Spieler nicht gefunden.")
	end

	print("[CodesService] Spieler:", session.player.Name)
	print("[CodesService] Eingabe:", tostring(rawCode))
	
	
	if type(rawCode) ~= "string" then
		return result(false, "Ungültiger Code.")
	end

	if #rawCode == 0 or #rawCode > MAX_CODE_LENGTH then
		return result(false, "Ungültiger Code.")
	end

	local code = normalizeCode(rawCode)
	local definition = (Codes :: any)[code]

	if not definition then
		return result(false, "Dieser Code existiert nicht.")
	end
	
	-- Gruppenmitgliedschaft prüfen
	local player = session.player

	print("[CodesService] Gruppenabfrage:", player.Name)

	local success, isMember = pcall(function()
		return player:IsInGroupAsync(GROUP_ID)
	end)

	if not success then
		warn("[CodesService] Gruppenabfrage fehlgeschlagen:", tostring(isMember))
		return result(false, "Gruppenmitgliedschaft konnte nicht überprüft werden.")
	end

	if not isMember then
		print("[CodesService] Spieler ist kein Mitglied. Sende Join-Prompt.")

		local remotes = ReplicatedStorage
			:WaitForChild("BreedADuck")
			:WaitForChild("Remotes")

		remotes:WaitForChild("NotifyGroup"):FireClient(player)

		return result(false, "Bitte tritt unserer Gruppe bei, um den Code einzulösen.")
	end

	print("[CodesService] Gruppenmitglied bestätigt:", player.Name)
	
	

	local data = session.data

	-- Bereits eingelöste Codes pruefen.
	data.redeemedCodes = data.redeemedCodes or {}

	if data.redeemedCodes[code] then
		return result(false, "Diesen Code hast du bereits eingelöst.")
	end

	-- Ablaufdatum pruefen.
	if type(definition.ExpirationDate) ~= "string"
		or isExpired(definition.ExpirationDate)
	then
		return result(false, "Dieser Code ist abgelaufen.")
	end

	-- Belohnungsliste pruefen.
	if type(definition.Rewards) ~= "table"
		or #definition.Rewards == 0
	then
		return result(false, "Dieser Code hat keine Belohnungen.")
	end

	-- Erst alle Belohnungen validieren, bevor etwas vergeben wird.
	for _, reward in ipairs(definition.Rewards) do
		if not validateReward(reward) then
			warn("[CodesService] Ungueltige Belohnung bei Code: " .. code)
			return result(false, "Dieser Code ist momentan nicht verfügbar.")
		end
	end

	-- Code markieren.
	-- Es gibt zwischen Pruefung und Markierung keinen Yield.
	data.redeemedCodes[code] = os.time()

	Session.touch(session, "redeemedCodes")

	-- Belohnungen vergeben.
	for _, reward in ipairs(definition.Rewards) do
		grantReward(session, reward)
	end

	return Actions.result(true, "Code erfolgreich eingelöst!")
end

-- Initialisierung -----------------------------------------------------------

function CodesService.init()
	Actions.register("RedeemCode", function(session, code)
		return CodesService.redeem(session, code)
	end)
end

return CodesService
