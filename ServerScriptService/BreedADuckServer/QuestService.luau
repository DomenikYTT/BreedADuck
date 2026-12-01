-- Taegliche Quests: Erzeugen (00:00 UTC), Fortschritt aus Spiel-Ereignissen, Abholen.
-- Fortschritt und Belohnungen entstehen nur hier; der Client zeigt nur an und fragt an.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local Rarities = require(Shared.Rarities)
local QuestData = require(Shared.QuestData)
local Formulas = require(Shared.Formulas)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local Actions = require(script.Parent.Actions)
local CurrencyService = require(script.Parent.CurrencyService)

local QuestService = {}

local function today(): number
	return Formulas.dailyDay(os.time())
end

-- Stellt sicher, dass die Quests von heute im Spielstand stehen
function QuestService.ensure(session: any): boolean
	local data = session.data
	local day = today()
	if data.quests.day == day and #data.quests.list > 0 then
		return false
	end
	data.quests = {day = day, list = QuestData.generate(day, session.player.UserId, data.plotLevel), bonus = false}
	Session.touch(session, "quests")
	return true
end

local claim: (any, number) -> (boolean, string?)

function QuestService.progress(session: any, kind: string, amount: number)
	if amount <= 0 then
		return
	end
	if QuestService.ensure(session) then
		Session.fx(session, "questsReset", {})
	end
	local changed = false
	for index, quest in ipairs(session.data.quests.list) do
		if quest.kind == kind and not quest.claimed and quest.progress < quest.goal then
			quest.progress = math.min(quest.goal, quest.progress + amount)
			changed = true
			if quest.progress >= quest.goal then
				Session.fx(session, "questDone", {index = index})
				-- AutoCollect holt fertige Quests selbst ab
				if Formulas.hasPass(session.data, "autocollect") then
					task.defer(claim, session, index)
				end
			end
		end
	end
	if changed then
		Session.touch(session, "quests")
	end
end

claim = function(session: any, index: number): (boolean, string?)
	QuestService.ensure(session)
	local quest = session.data.quests.list[index]
	if not quest then
		return false, "Diese Quest gibt es nicht mehr."
	end
	if quest.claimed then
		return false, "Diese Belohnung hast du schon abgeholt."
	end
	if quest.progress < quest.goal then
		return false, "Diese Quest ist noch nicht geschafft."
	end
	quest.claimed = true
	session.data.stats.questsDone = (session.data.stats.questsDone or 0) + 1
	Session.touch(session, "quests", "stats")
	CurrencyService.grant(session, quest.reward, "quest")
	return true
end

local function claimBonus(session: any): (boolean, string?)
	QuestService.ensure(session)
	local quests = session.data.quests
	if quests.bonus then
		return false, "Den Tages-Bonus hast du schon abgeholt."
	end
	for _, quest in ipairs(quests.list) do
		if not quest.claimed then
			return false, "Hol zuerst alle Quest-Belohnungen ab."
		end
	end
	quests.bonus = true
	Session.touch(session, "quests")
	CurrencyService.grant(session, QuestData.Bonus, "questBonus")
	return true
end

function QuestService.init()
	Actions.register("ClaimQuest", function(session: any, index: any)
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > 10 then
			return Actions.result(false)
		end
		return Actions.result(claim(session, index))
	end)
	Actions.register("ClaimQuestBonus", function(session: any)
		return Actions.result(claimBonus(session))
	end)

	GameService.on("sessionStart", function(session: any)
		QuestService.ensure(session)
	end)
	GameService.on("collected", function(session: any, count: number)
		QuestService.progress(session, "collect", count)
	end)
	GameService.on("eggsSold", function(session: any, count: number)
		QuestService.progress(session, "sellEggs", count)
	end)
	GameService.on("duckSold", function(session: any)
		QuestService.progress(session, "sellDucks", 1)
	end)
	GameService.on("hatched", function(session: any, _uid: string, _duck: any, def: any)
		QuestService.progress(session, "hatch", 1)
		if Rarities.index(def.rarity) >= 3 then
			QuestService.progress(session, "hatchRare", 1)
		end
	end)
	GameService.on("duckGranted", function(session: any)
		QuestService.progress(session, "getDucks", 1)
	end)
	GameService.on("bred", function(session: any)
		QuestService.progress(session, "breed", 1)
	end)
	GameService.on("eggsBought", function(session: any, _eggId: string, amount: number)
		QuestService.progress(session, "buyEggs", amount)
	end)
	GameService.on("playMinute", function(session: any)
		QuestService.progress(session, "play", 1)
	end)
	CurrencyService.onGoldEarned(function(session: any, amount: number)
		QuestService.progress(session, "earnGold", amount)
	end)
	-- Tageswechsel waehrend man spielt
	GameService.on("tick", function(session: any, clock: number)
		if clock - (session.questCheck or 0) >= 5 then
			session.questCheck = clock
			if QuestService.ensure(session) then
				Session.fx(session, "questsReset", {})
			end
			-- AutoCollect: auch fruehere, noch offene Belohnungen abholen
			if Formulas.hasPass(session.data, "autocollect") then
				for index, quest in ipairs(session.data.quests.list) do
					if not quest.claimed and quest.progress >= quest.goal then
						claim(session, index)
					end
				end
			end
		end
	end)
end

return QuestService
