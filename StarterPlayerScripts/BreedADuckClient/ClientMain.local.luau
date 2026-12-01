-- Einstiegspunkt des Clients: laedt den Spielstand, baut die UI und verbindet alle Systeme.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Remotes = Root:WaitForChild("Remotes")
local Shared = Root:WaitForChild("Shared")
local EggData = require(Shared.EggData)
local UpgradeData = require(Shared.UpgradeData)
local BiomeData = require(Shared.BiomeData)
local ProgressData = require(Shared.ProgressData)
local Formulas = require(Shared.Formulas)
local EventData = require(Shared:WaitForChild("EventData"))
local DuckData = require(Shared.DuckData)
local Rarities = require(Shared.Rarities)
local Format = require(Shared.Format)
local Localization = require(Shared.DisplayText)




local Systems = script.Parent:WaitForChild("Systems")
local UI = script.Parent:WaitForChild("UI")
local Store = require(Systems:WaitForChild("Store"))
local Sfx = require(Systems:WaitForChild("Sfx"))
local Fx = require(Systems:WaitForChild("Fx"))
local PlotView = require(Systems:WaitForChild("PlotView"))
local Placement = require(Systems:WaitForChild("Placement"))
local Kit = require(UI:WaitForChild("Kit"))
local Panels = require(UI:WaitForChild("Panels"))
local Hud = require(UI:WaitForChild("Hud"))
local HatchScene = require(Systems:WaitForChild("HatchScene"))
local NpcSystem = require(Systems:WaitForChild("NpcSystem"))
local WorldFx = require(Systems:WaitForChild("WorldFx"))
local PromptUI = require(UI:WaitForChild("PromptUI"))
local AdminClient = require(Systems:WaitForChild("AdminClient"))
local Companion = require(Systems:WaitForChild("Companion"))
local Intro = require(Systems:WaitForChild("Intro"):WaitForChild("Cutscene"))
local Monetization = require(Systems:WaitForChild("Monetization"))
local CandyWorld = require(Systems:WaitForChild("CandyWorld"))
local VipClient = require(Systems:WaitForChild("VipClient"))
local PetCrack = require(Systems:WaitForChild("PetCrack"))
local Stock = require(Systems:WaitForChild("Stock"))
-- Mutationen: Cutscenes (Systems.MutationFx) und kleine Event-Kaestchen (UI.EventChips)
local MutationFx = require(Systems:WaitForChild("MutationFx"))
local MutationWorld = require(Systems:WaitForChild("MutationWorld"))
local EventChips = require(UI:WaitForChild("EventChips"))

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Color = Kit.Color

local function coreOff(kind: Enum.CoreGuiType)
	local ok = false
	repeat
		ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(kind, false)
		end)
		if not ok then
			task.wait(0.2)
		end
	until ok
end
task.spawn(coreOff, Enum.CoreGuiType.Backpack)

-- Eigener Intro-Server: Hier laeuft nur die Schlacht, danach geht es per Teleport zurueck.
-- (runBattle kehrt nur zurueck, wenn der Server das Spiel ausnahmsweise hier startet.)
require(Systems:WaitForChild("DisplayLanguage"))()
if Intro.isBattleServer() then
	Intro.runBattle()
end

Store.init()
Localization.setLanguage(Store.data.settings and Store.data.settings.language)
Monetization.init()

local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local function screenGui(name: string, order: number): ScreenGui
	return Kit.new("ScreenGui", {
		Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui,
	})
end

local mainGui = screenGui("BreedADuckUI", 10)
local effectsGui = screenGui("BreedADuckFxUI", 12)

Panels.gui = mainGui
Hud.init(mainGui, effectsGui)
Store.notify = Hud.notify

Hud.teleport = function(target: string)
	local cover = Kit.new("Frame", {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60, Parent = effectsGui})
	TweenService:Create(cover, TweenInfo.new(0.18), {BackgroundTransparency = 0}):Play()
	task.wait(0.2)
	Store.call("Teleport", target)
	task.wait(0.12)
	local fade = TweenService:Create(cover, TweenInfo.new(0.3), {BackgroundTransparency = 1})
	fade.Completed:Once(function()
		cover:Destroy()
	end)
	fade:Play()
end

PlotView.init()
PlotView.holdNewDucks = function()
	return 90
end

PlotView.onEggCollected = function(position: Vector3, def: any)
	Fx.burst(position, def.glow or def.base, 12)
	Fx.coinBurst(position, 2)
	Sfx.play("coin", 0.95 + math.random() * 0.25, 0.7)
	local bonus = Formulas.collectBonus(def.id, Store.data)
	Fx.floatText(position + Vector3.new(0, 2, 0), "+" .. Format.short(bonus), Color3.fromRGB(255, 226, 90), 26)
	local screen = Hud.screenPosition(position)
	if screen then
		Hud.flyCoins(screen, 3)
	end
end

MutationFx.init()
MutationWorld.init() -- UFOs, Blitze, Schneesturm, Tacoregen waehrend Mutation Events
EventChips.init()


require(UI:WaitForChild("EggShopPanel")).init()
require(UI:WaitForChild("UpgradePanel")).init()
require(UI:WaitForChild("InventoryPanel")).init()
require(UI:WaitForChild("DucksPanel")).init()
require(UI:WaitForChild("PlotPanel")).init()
require(UI:WaitForChild("CollectionPanel")).init()
require(UI:WaitForChild("ProgressPanels")).init()
require(UI:WaitForChild("AdminPanel")).init()
-- Shop-Update: Haupt-Shop, VIP, Ducklings, Quests, Candy-Event und HUD-Erweiterungen
require(UI:WaitForChild("ShopPanel")).init()
require(UI:WaitForChild("VipPanel")).init()
require(UI:WaitForChild("DucklingsPanel")).init()
require(UI:WaitForChild("QuestPanel")).init()
require(UI:WaitForChild("TitlePanel")).init()
-- Major Update: Pets (Inventar, Pet-Laden) als eigenes Sammelsystem
require(UI:WaitForChild("PetPanel")).init()
require(UI:WaitForChild("PetShopPanel")).init()
local PetSlotsPanel = require(UI:WaitForChild("PetSlotsPanel"))
PetSlotsPanel.init()
-- Brutplatz-Design (Sockel, Farbe, Effekt, Deko)
local IncubatorPanel = require(UI:WaitForChild("IncubatorPanel"))
IncubatorPanel.init()
require(UI:WaitForChild("CandyPanels")).init(mainGui)
require(UI:WaitForChild("HudExtras")).init(mainGui)
-- Responsive: HUD-Spalten an jede Bildschirmgroesse anpassen (UI.Responsive / UI.HudLayout)
require(UI:WaitForChild("HudLayout")).attach(mainGui)

HatchScene.hud = mainGui
HatchScene.init()
PromptUI.init()
NpcSystem.init()
WorldFx.init()
AdminClient.init()
Companion.init()
CandyWorld.init()
VipClient.init()
require(Systems:WaitForChild("PetFollow")).init()
Stock.init()
require(Systems:WaitForChild("IncubatorMarkers")).init()
-- Event-Welten: der Hub verwandelt sich je Event (Systems.EventWorld)
local EventWorld = require(Systems:WaitForChild("EventWorld"))
local TitleScreen = require(UI:WaitForChild("TitleScreen"))
-- Grafikstufe "Hoch" aus dem Titelbildschirm (Spiegelungen, Sonnenstrahlen ...)
pcall(require(Systems:WaitForChild("GraphicsQuality")).apply)
EventWorld.isBusy = function(): boolean
	return Panels.isOpen() or Placement.isActive() or PetCrack.isBusy() or PlotView.clickEnabled == false or TitleScreen.isOpen()
end
EventWorld.bannerHolder = mainGui:FindFirstChild("Banners")
EventWorld.notify = Hud.notify
EventWorld.banner = Hud.banner
EventWorld.init()
Intro.configure({
	setHudVisible = function(visible: boolean)
		mainGui.Enabled = visible
		effectsGui.Enabled = visible
	end,
	plotView = PlotView, sfx = Sfx, store = Store, companion = Companion, hud = Hud,
})

-- Bedienleiste beim Platzieren ------------------------------------------------------------------
local placementBar: Frame? = nil
Placement.closePanels = Panels.close
Placement.onChanged = function(active: any)
	if placementBar then
		placementBar:Destroy()
		placementBar = nil
	end
	Hud.setActionsVisible(active == nil)
	if not active then
		return
	end
	local brick = Kit.brick({
		Name = "PlacementBar", Color = Color.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -26),
		Size = UDim2.fromOffset(620, 130), Radius = 20, Lip = 6, Studs = 7, Parent = mainGui,
	})
	local bar = brick.Instance
	Kit.scaled(bar)
	local heading = Kit.title({
		Text = active.label .. " platzieren", TextSize = 22, FontFace = Kit.Theme.Font.Display, TextColor3 = Color.White,
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 34), Parent = brick.Body,
	})
	Kit.stroke(heading, brick.Palette.deep, 2.5, 0)
	local sheet = Kit.new("Frame", {
		BackgroundColor3 = brick.Palette.paper, Position = UDim2.fromOffset(8, 38), Size = UDim2.new(1, -16, 1, -46), Parent = brick.Body,
	})
	Kit.corner(sheet, 15)
	local row = Kit.frame({Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 66), Parent = sheet})
	Kit.list(row, true, 10, Enum.HorizontalAlignment.Center)
	Kit.button({
		Name = "ConfirmPlace", Text = "Platzieren", Color = Color.Green, Size = UDim2.fromOffset(190, 62), LayoutOrder = 1, Parent = row,
		OnClick = function()
			Placement.confirm()
		end,
	})
	if active.kind == "decor" then
		Kit.button({
			Name = "RotatePlace", Text = "Drehen (R)", Color = Color.Blue, Size = UDim2.fromOffset(170, 62), LayoutOrder = 2, Parent = row,
			OnClick = function()
				Placement.rotate()
			end,
		})
	end
	Kit.button({
		Name = "CancelPlace", Text = "Abbrechen", Color = Color.Red, Size = UDim2.fromOffset(170, 62), LayoutOrder = 3, Parent = row,
		OnClick = function()
			Placement.cancel()
		end,
	})
	placementBar = bar
end

-- Server-Ereignisse --------------------------------------------------------------------------------
local handlers = {}

function handlers.collected(payload: any)
	if payload.coins > 0 then
		Hud.coinPopup(payload.coins)
	end
end

function handlers.sold(payload: any)
	NpcSystem.react("sold", payload)
	Hud.coinPopup(payload.coins, true)
	Sfx.play("sell", 1, 0.9)
	Sfx.ui("cash")
	local viewport = Camera.ViewportSize
	Hud.flyCoins(Vector2.new(viewport.X / 2, viewport.Y * 0.8), math.clamp(4 + payload.count, 6, 16))
end

function handlers.bought(payload: any)
	NpcSystem.react("bought", payload)
	local egg = EggData.hatch(payload.egg)
	Sfx.ui("buy")
	Hud.notify(payload.amount .. "x " .. egg.name .. " liegt in deinem Inventar!", "success")
end

function handlers.upgraded(payload: any)
	NpcSystem.react("upgraded", payload)
	Sfx.ui("upgrade")
	Hud.notify(UpgradeData.get(payload.id).name .. ": Stufe " .. payload.level, "success")
end

function handlers.plotUpgraded(payload: any)
	Sfx.play("rare", 1, 0.8)
	Sfx.ui("claim")
	Hud.notify("Dein Hof ist jetzt Stufe " .. payload.level .. "!", "gold")
end

function handlers.biomeUnlocked(payload: any)
	Sfx.play("rare", 1.1, 0.8)
	Hud.notify("Neues Biom freigeschaltet: " .. BiomeData.get(payload.id).name, "gold")
end

local achievementsById: any = ProgressData.AchievementsById

function handlers.achievement(payload: any)
	local achievement = achievementsById[payload.id]
	Sfx.ui("claim")
	Hud.notify("Erfolg: " .. achievement.name .. "  (+" .. Format.short(achievement.reward) .. " Coins)", "gold")
end

function handlers.daily(payload: any)
	NpcSystem.react("daily", payload)
	Sfx.ui("claim")
	if payload.coins then
		Hud.coinPopup(payload.coins, true)
	end
	if payload.egg then
		Hud.notify((payload.amount or 1) .. "x " .. EggData.hatch(payload.egg).name .. " erhalten!", "gold")
	end
end

function handlers.bred(payload: any)
	Sfx.play("sparkle", 1.2, 0.9)
	Hud.notify(EggData.hatch(payload.egg).name .. " liegt in deinem Inventar!", "success")
end

function handlers.hatched(payload: any)
	HatchScene.enqueue(payload)
end

-- Pets ------------------------------------------------------------------------------------------
function handlers.petEggBought(payload: any)
	local egg = EggData.hatch(payload.egg)
	Sfx.ui("buy")
	NpcSystem.react("petBought", payload)
	if egg and not PetCrack.silentBuy() then
		Hud.notify(payload.amount .. "x " .. egg.name .. " liegt im Pet-Inventar!", "success")
	end
end

-- Neuer Pet-Platz (Gold-Kauf oder Gamepass): feiern und das beste Pet ist schon ausgeruestet
function handlers.petSlot(payload: any)
	Hud.notify("Pet-Platz " .. tostring(payload.index) .. " freigeschaltet! Jetzt " .. tostring(payload.slots) .. " Pets gleichzeitig.", "success")
	if Panels.isOpen("PetSlots") then
		PetSlotsPanel.celebrate(payload.index)
	else
		Sfx.play("rare", 1.1, 0.9)
		Sfx.ui("upgrade")
	end
end

-- Egg-Stock: ein Admin hat den Bestand aufgefuellt
function handlers.restock(_payload: any)
	Stock.refilled()
end

-- Brutplatz-Design: neues Teil gekauft
function handlers.incubatorItem(payload: any)
	IncubatorPanel.celebrate(payload.kind, payload.id)
end

-- Ein anderer Spieler hat ein sehr seltenes Pet gefunden: Sternenregen ueber ihm
function handlers.globalPet(payload: any)
	local other = game:GetService("Players"):GetPlayerByUserId(payload.userId or 0)
	local root = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
	local rarity = Rarities.get(payload.rarity)
	if root and other ~= game:GetService("Players").LocalPlayer then
		Fx.starBurst(root.Position + Vector3.new(0, 6, 0), rarity.color, payload.rarity)
	end
end

-- Server-Events --------------------------------------------------------------------------------
-- Das Event wird nicht mehr als grosses Banner gezeigt, sondern als kleines Kaestchen (UI.EventChips,
-- liest die Attribute Event/EventEnds selbst). Hier bleibt nur die Welt-Optik.
local function showEvent()
	local def = EventData.get(EventData.active())
	if not def then
		WorldFx.setEvent(nil)
		return
	end
	if def.id == "candy" then
		-- Candy-Event: eigenes Banner (CandyPanels) und eigene Welt-Optik (CandyWorld)
		WorldFx.setEvent(def.id, def.color, true)
		return
	end
	WorldFx.setEvent(def.id, def.color)
end

function handlers.event(payload: any)
	local def = EventData.get(payload.id)
	if payload.id ~= "candy" then
		Sfx.play("event", 1, 1)
	end
	Sfx.play("sparkle", 0.9, 0.8)
	NpcSystem.react("event")
	local character = LocalPlayer.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if rootPart and def then
		Fx.starBurst(rootPart.Position + Vector3.new(0, 8, 0), def.color, "Legendary")
	end
	task.wait(0.1)
	showEvent()
end

function handlers.eventEnded(_payload: any)
	showEvent()
end

function handlers.globalHatch(payload: any)
	local rarity = Rarities.get(payload.rarity)
	local duck = DuckData.get(payload.duck)
	if not duck then
		return
	end
	if payload.userId ~= LocalPlayer.UserId then
		Hud.banner(string.upper(rarity.label) .. "!", payload.player .. " hat " .. duck.name .. " ausgebrütet", rarity.color, 6)
		Sfx.play("sparkle", 1.2, 0.7)
	end
	local plot = workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("Plot" .. tostring(payload.plot))
	local cf = plot and plot:GetAttribute("PlotCFrame")
	if cf then
		local position = cf * Vector3.new(payload.x or 0, 0, payload.z or 0)
		Fx.fountain(position + Vector3.new(0, 2, 0), rarity.color, 3.5, 90)
		Fx.starBurst(position + Vector3.new(0, 10, 0), rarity.color, payload.rarity)
	end
	NpcSystem.react("rare")
end

Remotes.Fx.OnClientEvent:Connect(function(kind: string, payload: any)
	local handler = handlers[kind]
	if handler then
		handler(payload)
	end
end)
Remotes.Notify.OnClientEvent:Connect(Hud.notify)

-- Staende und Schilder in der Welt -----------------------------------------------------------------
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	local action = prompt:GetAttribute("Action")
	if type(action) ~= "string" then
		return
	end
	if action == "sell" then
		Store.call("SellAtStand", prompt)
	elseif action:sub(1, 5) == "open:" then
		-- "open:Panel" oder "open:Panel:Argument" (z. B. "open:EggShop:pet_vip")
		local id, argument = string.match(action, "^open:([^:]+):?(.*)$")
		if not id then
			return
		end
		if id == "EggShop" and argument ~= "" then
			local egg = EggData.hatch(argument)
			if egg and egg.pet then
				-- Pet Eggs haben einen eigenen Laden
				Panels.open("PetShop", argument)
			else
				Panels.open(id, {tab = "coins", egg = argument})
			end
		else
			Panels.open(id, argument ~= "" and argument or nil)
		end
	end
end)

-- Begruessung -------------------------------------------------------------------------------------
local function welcome()
	local offline = Store.data.offline
	if offline then
		task.delay(1.5, function()
			Hud.notify("Willkommen zurück! Deine Enten haben " .. Format.short(offline.coins) .. " Coins verdient.", "gold")
			Hud.coinPopup(offline.coins, true)
		end)
	end
	if not Store.data.persistent then
		task.delay(2.5, function()
			Hud.notify("Studio-Test: Speichern ist erst nach dem Veröffentlichen aktiv.", "info")
		end)
	end
	task.delay(2, showEvent)
	-- 7-Tage-Login: ist heute eine Belohnung offen, geht das Fenster von selbst auf
	task.delay(3.5, function()
		if Formulas.dailyAvailable(Store.data, os.time()) and not Panels.isOpen() and not Placement.isActive() then
			Panels.open("Daily")
		end
	end)
end

-- Kamerafahrt aus der Luft auf den eigenen Hof
local function arrivalFlight()
	local view = PlotView.mine()
	local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	local rootPart = character:WaitForChild("HumanoidRootPart", 5)
	if not view or not rootPart then
		return
	end
	task.wait(0.5)
	local target = rootPart.CFrame * CFrame.new(0, 7, 15)
	local goal = CFrame.lookAt(target.Position, rootPart.Position + Vector3.new(0, 2, 0))
	Camera.CameraType = Enum.CameraType.Scriptable
	Camera.CFrame = CFrame.lookAt(view.cf * Vector3.new(0, 70, 95), view.cf.Position)
	local fly = TweenService:Create(Camera, TweenInfo.new(2.2, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {CFrame = goal})
	fly.Completed:Once(function()
		Camera.CameraType = Enum.CameraType.Custom
	end)
	fly:Play()
end

-- Neue Spieler (und Rueckkehrer vom Intro-Server) sehen zuerst das Intro. Der Kino-Deckel liegt,
-- bevor der Ladebildschirm verschwindet; Musik und Begruessung folgen nach dem Intro.
local introMode = Intro.pending()
-- Titelbildschirm (UI.TitleScreen): wartet auf "Spielen" und endet unter einem schwarzen Deckel
local showTitle = TitleScreen.shouldShow(introMode)
if showTitle then
	TitleScreen.run({hide = {mainGui, effectsGui}})
end
if introMode then
	Intro.prepare(introMode)
	Intro.hooks.onFinished = welcome
	LocalPlayer:SetAttribute("BreedADuckReady", true)
	task.spawn(Intro.play, introMode)
else
	Sfx.startMusic()
	welcome()
	LocalPlayer:SetAttribute("BreedADuckReady", true)
	task.spawn(arrivalFlight)
end
if showTitle then
	-- Intro: dessen Kino-Deckel liegt schon; sonst sieht man die Kamerafahrt auf den Hof
	TitleScreen.reveal(if introMode then 0.3 else 0.9)
end