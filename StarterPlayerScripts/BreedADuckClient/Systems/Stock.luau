-- Egg-Stock auf dem Client: Restbestand je Ei (Bestand der Runde minus eigene Kaeufe), Countdown
-- bis zum Nachschub und die Anzeigen in der Welt (Bestandstafel am Eier-Laden, Schilder an den
-- Pet-Ei-Sockeln). Ob ein Kauf klappt, entscheidet nur der Server (StockService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Shared")
local StockData = require(Shared.StockData)

local Store = require(script.Parent.Store)
local Sfx = require(script.Parent.Sfx)

local Stock = {}

local GREEN = Color3.fromRGB(40, 150, 70)
local ORANGE = Color3.fromRGB(235, 130, 20)
local RED = Color3.fromRGB(225, 50, 60)
local GRAY = Color3.fromRGB(150, 140, 130)
local WHITE = Color3.new(1, 1, 1)

local listeners: {() -> ()} = {}

function Stock.now(): number
	return workspace:GetServerTimeNow()
end

function Stock.cycle(): number
	return StockData.cycleAt(Stock.now())
end

-- (uebrig, Bestand der Runde) fuer diesen Spieler; nil = unbegrenzt
function Stock.left(eggId: string): (number?, number?)
	if not Store.data then
		return nil, nil
	end
	return StockData.left(Store.data, eggId, Stock.cycle())
end

function Stock.secondsLeft(): number
	return math.max(0, StockData.endsAt(Stock.cycle()) - Stock.now())
end

-- Countdown bis zum Nachschub, z. B. "3:07"
function Stock.timer(): string
	local seconds = math.ceil(Stock.secondsLeft())
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Kurztext fuer Karten und Schilder: "x12", "AUSVERKAUFT", "Diesmal nicht da" oder nil (unbegrenzt)
function Stock.label(eggId: string): (string?, Color3?, boolean)
	local left, max = Stock.left(eggId)
	if left == nil then
		return nil, nil, false
	end
	if max == 0 then
		return "Diesmal nicht da", GRAY, true
	end
	if left <= 0 then
		return "AUSVERKAUFT", RED, true
	end
	return "x" .. left, left <= 2 and ORANGE or GREEN, false
end

-- Panels melden sich hier an: Aufruf bei Nachschub und nach eigenen Kaeufen
function Stock.onChanged(callback: () -> ())
	table.insert(listeners, callback)
end

local function fire()
	for _, callback in ipairs(listeners) do
		task.spawn(callback)
	end
end

-- Welt-Anzeigen ------------------------------------------------------------------------------
local function hub(): Instance?
	local world = workspace:FindFirstChild("World")
	return world and world:FindFirstChild("Hub")
end

local function boardGui(): Instance?
	local h = hub()
	local shop = h and h:FindFirstChild("EggShop")
	local board = shop and shop:FindFirstChild("StockBoard")
	local face = board and board:FindFirstChild("Board")
	return face and face:FindFirstChild("StockGui")
end

local function petStands(): {Instance}
	local h = hub()
	local shop = h and h:FindFirstChild("PetShop")
	local list = {}
	if shop then
		for _, child in ipairs(shop:GetChildren()) do
			if child:GetAttribute("Egg") then
				table.insert(list, child)
			end
		end
	end
	return list
end

local function paintWorld()
	local gui = boardGui()
	if gui then
		-- Neue Tafel (18.11.2026): Rows/Timer liegen in BoardRoot bzw. Footer, darum rekursiv suchen.
		-- Alle Texte werden von DisplayLanguage automatisch uebersetzt.
		local rows = gui:FindFirstChild("Rows", true)
		for _, eggId in ipairs(StockData.BoardOrder) do
			local row = rows and rows:FindFirstChild("Row_" .. eggId)
			local count = row and row:FindFirstChild("Count") :: TextLabel?
			if count then
				local text, color = Stock.label(eggId)
				count.Text = text or "∞"
				count.TextColor3 = color or GREEN
			end
		end
		local timer = gui:FindFirstChild("Timer", true) :: TextLabel?
		if timer then
			timer.Text = "⏱ Nachschub in " .. Stock.timer()
		end
	end
	for _, stand in ipairs(petStands()) do
		local anchor = stand:FindFirstChild("InfoAnchor")
		local info = anchor and anchor:FindFirstChild("EggInfo")
		local label = info and info:FindFirstChild("Stock") :: TextLabel?
		if label then
			local text, color, empty = Stock.label(stand:GetAttribute("Egg"))
			if text == nil then
				label.Text = ""
			elseif empty then
				label.Text = text .. " · " .. Stock.timer()
			else
				label.Text = "Auf Lager: " .. text:sub(2)
			end
			label.TextColor3 = (empty and color) or WHITE
		end
	end
end

-- Nachschub-Effekt: Funken an den Ei-Sockeln und an der Tafel (nur in der Naehe sichtbar)
local sparkles: {[Instance]: ParticleEmitter} = {}
local function sparkleAt(part: BasePart, color: Color3)
	local emitter = sparkles[part]
	if not emitter or not emitter.Parent then
		local attachment = Instance.new("Attachment")
		attachment.Name = "StockSparkle"
		attachment.Parent = part
		emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(color, WHITE)
		emitter.LightEmission = 0.8
		emitter.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0)})
		emitter.Lifetime = NumberRange.new(0.8, 1.3)
		emitter.Speed = NumberRange.new(4, 8)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -6, 0)
		emitter.Rate = 0
		emitter.Parent = attachment
		sparkles[part] = emitter
	end
	(emitter :: ParticleEmitter):Emit(16)
end

local function restockFx(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near = false
	local function consider(part: BasePart?, color: Color3)
		if part and root and (part.Position - root.Position).Magnitude < 90 then
			near = true
			sparkleAt(part, color)
		end
	end
	local gui = boardGui()
	consider(gui and gui.Parent :: BasePart?, Color3.fromRGB(255, 200, 80))
	for _, stand in ipairs(petStands()) do
		consider(stand:FindFirstChild("InfoAnchor") :: BasePart?, Color3.fromRGB(255, 140, 200))
	end
	return near
end

-- Hatte der Spieler in dieser Runde etwas ausverkauft?
local function hadSoldOut(cycle: number): boolean
	for eggId in pairs(StockData.Rules) do
		local max = StockData.amount(eggId, cycle)
		if max and max > 0 and StockData.bought(Store.data, eggId, cycle) >= max then
			return true
		end
	end
	return false
end

function Stock.refresh()
	paintWorld()
	fire()
end

-- Admin hat den Bestand aufgefuellt
function Stock.refilled()
	restockFx()
	Sfx.play("sparkle", 1.1, 0.8)
	if Store.notify then
		Store.notify("Egg-Stock aufgefüllt!", "success")
	end
	Stock.refresh()
end

function Stock.init()
	local lastCycle = Stock.cycle()
	Store.on("stockBought", function()
		Stock.refresh()
	end)
	task.spawn(function()
		while true do
			local cycle = Stock.cycle()
			if cycle ~= lastCycle then
				local waited = Store.data and hadSoldOut(lastCycle)
				lastCycle = cycle
				local near = restockFx()
				if waited and Store.notify then
					Store.notify("Nachschub! Ausverkaufte Eier sind wieder auf Lager.", "success")
					Sfx.play("chime", 1.05, 0.9)
				elseif near then
					Sfx.play("sparkle", 1.15, 0.6)
				end
				fire()
			end
			paintWorld()
			task.wait(1)
		end
	end)
end

return Stock
