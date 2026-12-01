-- Startet alle Systeme des Shop-Updates in der richtigen Reihenfolge.
-- Uebersicht (alle in ServerScriptService.BreedADuckServer):
--   CurrencyService     Gold, Ducklings, Candy, Boosts, Belohnungen vergeben
--   MonetizationService Gamepasses, Ducklings-Pakete (ProcessReceipt), Richtlinien
--   ShopService         Pet Eggs, Boosts, Limited, Event-Shop, Premium, QuickSell, Lucky Breeding
--   QuestService        Taegliche Quests
--   CandyService        Candy-Event: Candy-Regen, Candy Duck, Gluecksrad, Belohnungsstufen
--   TitleService        Titel (Owner, Developer, Tester, VIP, Candy-Legende), SetTitle
--   VipService          VIP-Namensschild, VIP-Geschenke, VIP-Lounge
--   PetService          Pets: Pet Eggs kaufen und mit Goldbarren knacken, Inventar, Ausruesten, Boni
--   EventHubService     Event-Welten: Sammel-Objekte im Hub, Belohnungen, Event-Ei als Sammel-Ziel
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressData = require(ReplicatedStorage.BreedADuck.Shared.ProgressData)
local UpgradeData = require(ReplicatedStorage.BreedADuck.Shared.UpgradeData)
local Format = require(ReplicatedStorage.BreedADuck.Shared.Format)
local Session = require(script.Parent.Session)

local GameService = require(script.Parent.GameService)
local CurrencyService = require(script.Parent.CurrencyService)
local MonetizationService = require(script.Parent.MonetizationService)
local ShopService = require(script.Parent.ShopService)
local QuestService = require(script.Parent.QuestService)
local CandyService = require(script.Parent.CandyService)
local TitleService = require(script.Parent.TitleService)
local VipService = require(script.Parent.VipService)
local LeaderboardService = require(script.Parent.LeaderBoardService)
local PetService = require(script.Parent.PetService)
local StockService = require(script.Parent.StockService)
local IncubatorService = require(script.Parent.IncubatorService)
local EventHubService = require(script.Parent.EventHubService)

local CodesService = require(script.Parent:WaitForChild("CodesService"))

local Features = {}

function Features.init()
	CurrencyService.init()
	LeaderboardService.init()
	MonetizationService.init()
	ShopService.init()
	PetService.init()
	StockService.init()
	IncubatorService.init()
	EventHubService.init()
	QuestService.init()
	CandyService.init()
	TitleService.init()
	VipService.init()
	CodesService.init()

	-- Werkstatt-Auto-Sammler entfernt: gekaufte Stufen einmalig als Coins zurueckgeben.
	-- Automatisch einsammeln gibt es jetzt nur noch mit dem AutoCollect-Gamepass.
	GameService.on("sessionStart", function(session: any)
		local upgrades = session.data.upgrades
		local level = type(upgrades) == "table" and upgrades.auto or nil
		if level == nil then
			return
		end
		upgrades.auto = nil
		Session.touch(session, "upgrades")
		if type(level) == "number" and level > 0 then
			local refund = UpgradeData.legacyRefund("auto", level)
			if refund > 0 then
				GameService.addCoins(session, refund)
				task.delay(6, function()
					Session.notify(session, "Der Auto-Sammler ist jetzt Teil des AutoCollect-Gamepasses. Du hast "
						.. Format.short(refund) .. " Coins zurückbekommen.", "gold")
				end)
			end
		end
	end)

	-- 7-Tage-Login: Zusatz-Belohnung (Gold, Ducklings, Pet Eggs, Sunny Duck) zu Coins und Eiern
	GameService.on("dailyClaimed", function(session: any, index: number)
		local extra = ProgressData.DailyExtra[index]
		if extra then
			CurrencyService.grant(session, extra, "daily")
		end
	end)
end

return Features
