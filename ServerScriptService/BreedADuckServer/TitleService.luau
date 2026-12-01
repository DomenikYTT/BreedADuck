-- Titel-System auf dem Server: Besitz (data.titles), getragener Titel (data.title) und das
-- Spieler-Attribut "Title", aus dem jeder Client Namensschild-Effekte und Chat-Tag liest.
--   Owner      nur der Besitzer (TitleData.OWNER_IDS oder Ersteller des Spiels), automatisch
--   VIP        mit dem VIP-Gamepass (auch per Admin vergebbar)
--   Developer, Tester, Candy-Legende: vergibt das Team im Admin-Panel bzw. das Candy-Event
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TitleData = require(ReplicatedStorage.BreedADuck.Shared.TitleData)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local MonetizationService = require(script.Parent.MonetizationService)

local TitleService = {}

local KeepingTitlesOnReset = {
	Owner = true,
	["Co-Owner"] = true,
	Admin = true,
	Moderator = true,
	VIP = false,
	Developer = true,
	Tester = true,
	["Candy-Legende"] = false,
}

function TitleService.getKeepingTitlesOnReset()
	return KeepingTitlesOnReset
end

-- Gibt true zurueck, wenn der Titel beim Reset bleiben soll
function TitleService.keepsOnReset(id: string): boolean
	local def = TitleData.get(id)
	if KeepingTitlesOnReset[id] == true then
		return true
	end
	if def then
		return KeepingTitlesOnReset[def.name] == true or KeepingTitlesOnReset[def.id] == true
	end
	return false
end

-- Wird vom VipService gesetzt: Namensschild neu bauen
TitleService.onChanged = nil :: ((any) -> ())?

function TitleService.isOwner(player: Player): boolean
	if TitleData.isOwner(player.UserId) then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and game.CreatorId ~= 0 and player.UserId == game.CreatorId
end

-- Attribut setzen und Namensschild auffrischen
function TitleService.refresh(session: any)
	local id = session.data.title
	local valid = type(id) == "string" and id ~= "" and session.data.titles[id] and TitleData.get(id)
	session.player:SetAttribute("Title", valid and id or nil)
	if TitleService.onChanged then
		TitleService.onChanged(session)
	end
end

function TitleService.equip(session: any, id: string)
	local data = session.data
	if id ~= "" and not (data.titles[id] and TitleData.get(id)) then
		return false
	end
	data.title = id
	Session.touch(session, "title")
	TitleService.refresh(session)
	return true
end

-- Titel vergeben. equip = sofort tragen (sonst nur, wenn gerade keiner getragen wird)
function TitleService.grant(session: any, id: string, equip: boolean?, by: string?): boolean
	local def = TitleData.get(id)
	if not def then
		return false
	end
	local data = session.data
	local isNew = not data.titles[id]
	data.titles[id] = true
	if equip or data.title == "" or data.title == nil then
		data.title = id
	end
	Session.touch(session, "titles", "title")
	if isNew then
		Session.fx(session, "titleGranted", {id = id, by = by})
	end
	TitleService.refresh(session)
	return true
end

function TitleService.revoke(session: any, id: string)
	local data = session.data
	if not data.titles[id] then
		return
	end
	data.titles[id] = nil
	if data.title == id then
		data.title = ""
	end
	Session.touch(session, "titles", "title")
	TitleService.refresh(session)
end

local RankData = require(ReplicatedStorage.BreedADuck.Shared.RankData)


-- Titel passend zum Rang vergeben (aus TitleData.List) und nicht passende Staff-Titel entfernen.
-- grantable wird hier bewusst NICHT geprueft: Raenge duerfen jeden Titel vergeben.
local function syncRankTitle(player: Player, rankName: string?)
	local session
	for _ = 1, 120 do
		session = Session.get(player)
		if session or player.Parent ~= Players then
			break
		end
		task.wait(0.5)
	end
	if not session or player.Parent ~= Players then
		return
	end
	local rank = RankData.get(rankName)
	local wanted = rank and rank.title or nil
	local owned = session.data.titles or {}

	-- Staff-Titel entfernen, die nicht zum Rang passen.
	-- "owner" bleibt unberuehrt, den regelt TitleService (OWNER_IDS / Spiel-Ersteller).
	for _, def in ipairs(TitleData.List) do
		if def.staff and def.id ~= "owner" and def.id ~= wanted and owned[def.id] then
			TitleService.revoke(session, def.id)
		end
	end

	if not wanted or wanted == "" then
		return
	end
	local def = TitleData.get(wanted)
	if not def then
		warn("[Admin] Titel '" .. tostring(wanted) .. "' von Rang " .. tostring(rankName) .. " gibt es in TitleData.List nicht.")
		return
	end

	-- Den Owner-Titel vergibt TitleService selbst, hier nicht doppelt
	if wanted == "owner" then
		return
	end

	if not (session.data.titles and session.data.titles[wanted]) then
		local current = session.data.title
		TitleService.grant(session, wanted, current == nil or current == "", rank.DisplayName)
	end
end



function TitleService.init()
	-- Titel aus Belohnungen (Candy-Legende, VIP-Willkommensgeschenk) laufen hier durch
	local CurrencyService = require(script.Parent.CurrencyService)
	CurrencyService.grantTitle = function(session: any, id: string)
		TitleService.grant(session, id, false)
	end

	GameService.on("sessionStart", function(session: any)
		task.defer(function()
			local data = session.data
			data.titles = data.titles or {}
			if TitleService.isOwner(session.player) then
				-- Owner-Titel: beim ersten Mal direkt tragen
				TitleService.grant(session, "owner", not data.titles.owner)
			elseif data.titles.owner then
				-- Den Owner-Titel gibt es nur einmal
				TitleService.revoke(session, "owner")
			end
			TitleService.refresh(session)
		end)
	end)

	-- VIP-Gamepass bringt den VIP-Titel mit (und nimmt ihn bei Verlust wieder)
	MonetizationService.onPassChanged(function(session: any, key: string, owned: boolean)
		if key ~= "vip" then
			return
		end
		if owned then
			TitleService.grant(session, "vip", false)
		else
			TitleService.revoke(session, "vip")
		end
	end)

	Actions.register("SetTitle", function(session: any, id: any)
		if type(id) ~= "string" or #id > 32 then
			return Actions.result(false)
		end
		if id ~= "" and not session.data.titles[id] then
			return Actions.result(false, "Diesen Titel hast du noch nicht.")
		end
		if not TitleService.equip(session, id) then
			return Actions.result(false)
		end
		return Actions.result(true)
	end)
end

return TitleService
