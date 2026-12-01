-- Brutplatz-Design auf dem Server: Sockel, Farbe, Effekt und Deko kaufen und auswaehlen.
-- Die Auswahl gilt fuer alle Brutplaetze des Spielers und steht im Plot-Attribut "IncStyle",
-- damit jeder Spieler auf dem Server sie sieht. Preise, VIP- und Erfolgs-Freischaltungen
-- prueft nur der Server (IncubatorData.access).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local IncubatorData = require(Shared.IncubatorData)
local Formulas = require(Shared.Formulas)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)

local IncubatorService = {}

local isId, result = Actions.isId, Actions.result

local function ensure(data: any)
	if type(data.incubatorOwned) ~= "table" then
		data.incubatorOwned = {}
	end
	data.incubatorStyle = IncubatorData.style(data)
end

-- Plot-Attribut aktualisieren (alle Clients bauen die Brutplaetze dann neu)
function IncubatorService.publish(session: any)
	if session.plot then
		session.plot:SetAttribute("IncStyle", IncubatorData.encode(IncubatorData.style(session.data)))
	end
end

local function kindOk(kind: any): boolean
	return kind == "skin" or kind == "color" or kind == "effect" or kind == "decor"
end

local function select(session: any, item: any)
	local data = session.data
	data.incubatorStyle[item.kind] = item.id
	Session.touch(session, "incubatorStyle")
	IncubatorService.publish(session)
end

-- Auswaehlen (nur was frei, gekauft, VIP-frei oder per Erfolg freigeschaltet ist)
local function setStyle(session: any, kind: any, id: any): any
	if not kindOk(kind) or not isId(id) then
		return result(false)
	end
	local item = IncubatorData.get(kind, id)
	if not item then
		return result(false, "Das gibt es nicht.")
	end
	local data = session.data
	ensure(data)
	local ok, reason = IncubatorData.access(data, item, Formulas.isVip(data))
	if not ok then
		return result(false, reason and (item.name .. ": " .. reason .. ".") or (item.name .. " musst du zuerst kaufen."))
	end
	if data.incubatorStyle[kind] == id then
		return result(true)
	end
	select(session, item)
	return result(true)
end

-- Kaufen (und gleich auswaehlen)
local function buy(session: any, kind: any, id: any): any
	if not kindOk(kind) or not isId(id) then
		return result(false)
	end
	local item = IncubatorData.get(kind, id)
	if not item then
		return result(false, "Das gibt es nicht.")
	end
	local data = session.data
	ensure(data)
	local ok, reason, buyable = IncubatorData.access(data, item, Formulas.isVip(data))
	if ok then
		select(session, item)
		return result(true)
	end
	if not buyable or not item.price or not item.currency then
		return result(false, reason and (item.name .. ": " .. reason .. ".") or (item.name .. " kann man nicht kaufen."))
	end
	local paid, message = CurrencyService.spend(session, item.currency, item.price)
	if not paid then
		return result(false, message)
	end
	data.incubatorOwned[IncubatorData.key(kind, id)] = true
	Session.touch(session, "incubatorOwned")
	select(session, item)
	Session.fx(session, "incubatorItem", {kind = kind, id = id})
	GameService.emit("incubatorItemBought", session, kind, id)
	return {ok = true, message = item.name .. " freigeschaltet!"}
end

function IncubatorService.init()
	Actions.register("SetIncubatorStyle", setStyle)
	Actions.register("BuyIncubatorItem", buy)
	GameService.on("sessionStart", function(session: any)
		ensure(session.data)
		-- Auswahl, die nicht (mehr) erlaubt ist (z. B. VIP abgelaufen), faellt auf Standard zurueck
		local isVip = Formulas.isVip(session.data)
		for _, kind in ipairs(IncubatorData.Kinds) do
			local item = IncubatorData.get(kind, session.data.incubatorStyle[kind])
			if not item or not IncubatorData.access(session.data, item, isVip) then
				session.data.incubatorStyle[kind] = IncubatorData.Default[kind]
			end
		end
		Session.touch(session, "incubatorStyle", "incubatorOwned")
		IncubatorService.publish(session)
	end)
end

return IncubatorService
