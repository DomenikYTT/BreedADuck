-- Egg-Stock auf dem Server: prueft jeden Ei-Kauf gegen den Bestand der aktuellen Runde und bucht
-- ihn auf das Kontingent des Spielers (data.stockBought). Der Bestand selbst kommt aus
-- Shared.StockData und ist ueberall gleich; der Client zeigt nur an, entschieden wird hier.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.BreedADuck.Shared
local StockData = require(Shared.StockData)
local EggData = require(Shared.EggData)
local Format = require(Shared.Format)

local Session = require(script.Parent.Session)
local GameService = require(script.Parent.GameService)
local PetService = require(script.Parent.PetService)

local StockService = {}

function StockService.cycle(): number
	return StockData.cycleAt(workspace:GetServerTimeNow())
end

local function secondsLeft(cycle: number): number
	return math.max(0, math.ceil(StockData.endsAt(cycle) - workspace:GetServerTimeNow()))
end

-- Kontingent der aktuellen Runde (alte Runden werden dabei verworfen)
local function ledger(data: any, cycle: number): any
	local bought = data.stockBought
	if type(bought) ~= "table" or bought.cycle ~= cycle or type(bought.eggs) ~= "table" then
		bought = {cycle = cycle, eggs = {}}
		data.stockBought = bought
	end
	return bought
end

-- Vor dem Bezahlen: reicht der Bestand fuer diesen Kauf?
function StockService.check(session: any, eggId: string, amount: number): (boolean, string?)
	local cycle = StockService.cycle()
	local left, max = StockData.left(session.data, eggId, cycle)
	if left == nil then
		return true
	end
	local egg = EggData.hatch(eggId)
	local name = egg and egg.name or eggId
	if max == 0 then
		return false, name .. " ist diesmal nicht im Angebot. Vielleicht beim nächsten Nachschub in " .. Format.time(secondsLeft(cycle)) .. "!"
	end
	if left <= 0 then
		return false, name .. " ist ausverkauft. Nachschub in " .. Format.time(secondsLeft(cycle)) .. "."
	end
	if amount > left then
		return false, "Nur noch " .. left .. "x " .. name .. " auf Lager."
	end
	return true
end

-- Nach dem Bezahlen: Kauf vom Kontingent abziehen
function StockService.commit(session: any, eggId: string, amount: number)
	local cycle = StockService.cycle()
	if not StockData.limited(eggId) then
		return
	end
	local bought = ledger(session.data, cycle)
	bought.eggs[eggId] = (bought.eggs[eggId] or 0) + amount
	Session.touch(session, "stockBought")
end

-- Admin: Kontingent eines Spielers sofort auffuellen
function StockService.refill(session: any)
	session.data.stockBought = {cycle = StockService.cycle(), eggs = {}}
	Session.touch(session, "stockBought")
end

function StockService.init()
	GameService.stockCheck = StockService.check
	GameService.stockCommit = StockService.commit
	PetService.stockCheck = StockService.check
	PetService.stockCommit = StockService.commit
	-- Rundennummer fuer alle sichtbar (Client rechnet selbst mit der Server-Zeit, das ist nur Info)
	task.spawn(function()
		while true do
			local cycle = StockService.cycle()
			workspace:SetAttribute("StockCycle", cycle)
			task.wait(math.clamp(StockData.endsAt(cycle) - workspace:GetServerTimeNow(), 0.5, StockData.CYCLE) + 0.05)
		end
	end)
end

return StockService
