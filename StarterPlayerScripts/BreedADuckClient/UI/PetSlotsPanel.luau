-- Pet-Plaetze (Upgrade-Fenster): wie viele Pets gleichzeitig ausgeruestet sind, folgen und Boni geben.
-- Platz 1 ist frei, Platz 2 gibt es fuer Gold, Platz 3 und 4 als Gamepass (Robux).
-- Freigeschaltet wird nur auf dem Server (Aktion BuyPetSlot bzw. Gamepass-Pruefung).
-- Oeffnen: Panels.open("PetSlots") oder Panels.open("PetSlots", 2) (hebt Platz 2 hervor)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local PetData = require(Root.Shared.PetData)
local Rarities = require(Root.Shared.Rarities)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)
local MonetizationData = require(Root.Shared.MonetizationData)
local PetBuilder = require(Root.Build.PetBuilder)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local Monetization = require(Systems.Monetization)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local PetSlotsPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color
local rgb = Color3.fromRGB
local PET_COLOR = rgb(255, 120, 170)
local GOLD_COLOR = rgb(255, 176, 30)
local ROBUX_COLOR = rgb(46, 196, 120)
local OWNED_COLOR = rgb(120, 200, 130)

local CARD_W, CARD_H = 203, 344
-- Silhouetten auf gesperrten Plaetzen (Vorgeschmack auf das naechste Pet)
local SHOWCASE = {"puppy", "kitty", "fox", "unicorn"}
local KIND_TEXT = {free = "Gratis", gold = "Gold", pass = "Robux"}
local KIND_COLOR = {free = OWNED_COLOR, gold = GOLD_COLOR, pass = ROBUX_COLOR}

local function tween(instance: Instance, info: any, goal: any): Tween
	local t = TweenService:Create(instance, typeof(info) == "number" and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) or info, goal)
	t:Play()
	return t
end

local function notify(text: string, kind: string?)
	if Store.notify then
		Store.notify(text, kind)
	end
end

local function passOf(index: number): any
	local slot = PetData.SLOTS[index]
	return slot and slot.pass and MonetizationData.pass(slot.pass)
end

local cards: {any} = {}
local refresh: () -> () = function() end

function PetSlotsPanel.init()
	local panel = Panels.create("PetSlots", "Pet-Plätze", PET_COLOR)
	local content = panel.content
	local highlight: number? = nil

	ShopKit.header(content, "Mehr Pets ausrüsten", "Jeder Platz = ein Pet mehr, das dir folgt und seinen Bonus gibt. Platz 2 gibt es für Gold, Platz 3 und 4 per Robux.", PET_COLOR)
	local row = Kit.frame({Name = "Slots", Position = UDim2.fromOffset(0, 60), Size = UDim2.fromOffset(848, CARD_H), Parent = content})
	Kit.list(row, true, 12)

	for index, slot in ipairs(PetData.SLOTS) do
		local kindColor = KIND_COLOR[slot.kind]
		local frame = Kit.card({Name = "Slot" .. index, Size = UDim2.fromOffset(CARD_W, CARD_H), LayoutOrder = index, ClipsDescendants = true, Parent = row}, 18)
		local gradient = ShopKit.gradient(frame, {UI.Card, Theme.lighten(kindColor, 0.78)}, 90)
		local stroke = Kit.stroke(frame, kindColor, 2)
		local scale = Kit.new("UIScale", {Parent = frame})
		local number = Kit.title({
			Text = index .. "/" .. #PetData.SLOTS, TextSize = 36, FontFace = Theme.Font.Display, TextColor3 = Theme.darken(kindColor, 0.3),
			TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 40), ZIndex = 2, Parent = frame,
		})
		Kit.stroke(number, UI.White, 3, 0)
		local kindChip = Kit.chip({Text = KIND_TEXT[slot.kind], Color = kindColor, TextSize = 13, Height = 22, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 48), Parent = frame})
		-- Buehne: Pet, freier Platz oder Silhouette mit Schloss
		local stage = Kit.new("Frame", {Name = "Stage", BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(14, 78), Size = UDim2.new(1, -28, 0, 150), Parent = frame})
		Kit.corner(stage, 16)
		local stageStroke = Kit.stroke(stage, UI.Line, 2)
		local plus = Kit.title({Text = "+", TextSize = 54, TextColor3 = UI.InkFaint, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Visible = false, Parent = stage})
		local lock = Kit.icon("lock", {Size = UDim2.fromOffset(84, 84), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), ZIndex = 3, Parent = stage})
		local lockScale = Kit.new("UIScale", {Parent = lock})
		local name = Kit.title({Text = "", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(8, 234), Size = UDim2.new(1, -16, 0, 22), Parent = frame})
		local info = Kit.text({Text = "", TextSize = 13, TextColor3 = UI.InkSoft, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(10, 256), Size = UDim2.new(1, -20, 0, 32), Parent = frame})
		local button = Kit.button({
			Name = "Unlock", Text = "", Color = kindColor, TextSize = 17, Size = UDim2.new(1, -20, 0, 46), Position = UDim2.new(0, 10, 1, -54), Parent = frame, Sound = "claim",
			OnClick = function(enabled: boolean)
				local data = Store.data
				if Formulas.petSlotOwned(data, index) then
					Panels.open("Pets")
				elseif slot.kind == "gold" then
					if not enabled then
						notify("Dafür brauchst du " .. Format.short(PetData.SLOT_GOLD_COST) .. " Gold.", "error")
						return
					end
					Panels.confirm("Pet-Platz 2 für " .. Format.short(PetData.SLOT_GOLD_COST) .. " Gold freischalten?", "Freischalten", function()
						Store.call("BuyPetSlot")
					end, GOLD_COLOR)
				elseif slot.kind == "pass" then
					if index > 3 and not Formulas.petSlotOwned(data, index - 1) then
						notify("Schalte zuerst Platz " .. (index - 1) .. " frei.", "info")
						return
					end
					Monetization.buyPass(slot.pass)
				end
			end,
		})
		cards[index] = {
			frame = frame, gradient = gradient, stroke = stroke, scale = scale, kindChip = kindChip, stage = stage, stageStroke = stageStroke,
			plus = plus, lock = lock, lockScale = lockScale, name = name, info = info, button = button, slot = slot, number = number,
			view = nil, rig = nil, pose = PetBuilder.newPose(), petKey = nil,
		}
	end

	-- Leiste unten: aktive Boni und Weg zu den Pets
	local strip = Kit.card({Name = "Bonuses", Position = UDim2.fromOffset(0, 414), Size = UDim2.fromOffset(848, 76), Parent = content}, 16)
	Kit.title({Text = "Aktive Pet-Boni", TextSize = 16, Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(300, 22), Parent = strip})
	local bonusRow = Kit.frame({Position = UDim2.fromOffset(14, 36), Size = UDim2.fromOffset(600, 28), Parent = strip})
	local countChip = Kit.chip({Text = "", Color = rgb(52, 48, 78), TextSize = 14, Height = 24, Position = UDim2.fromOffset(150, 7), Parent = strip})
	Kit.button({
		Name = "ToPets", Text = "Meine Pets", Color = PET_COLOR, TextSize = 18, Size = UDim2.fromOffset(196, 52),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Parent = strip,
		OnClick = function()
			Panels.open("Pets")
		end,
	})

	-- Schloss huepft ab und zu (Hinweis: hier gibt es was freizuschalten)
	local function wiggle(card: any)
		if not card.lock.Visible then
			return
		end
		card.lockScale.Scale = 1
		tween(card.lockScale, TweenInfo.new(0.14, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true), {Scale = 1.14})
		local home = UDim2.fromScale(0.5, 0.56)
		tween(card.lock, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), {Position = home + UDim2.fromOffset(4, 0)})
		task.delay(0.5, function()
			card.lock.Position = home
		end)
	end

	local function setPet(card: any, petId: string?, silhouette: boolean)
		local key = petId and ((silhouette and "s:" or "p:") .. petId) or nil
		if card.petKey == key then
			return
		end
		card.petKey = key
		if card.view then
			card.view:Destroy()
			card.view, card.rig = nil, nil
		end
		if petId and PetData.get(petId) then
			local view, rig = Kit.petView(petId, {Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), silhouette = silhouette, Parent = card.stage})
			view.ZIndex = 2
			if silhouette then
				view.ImageTransparency = 0.35
			else
				card.rig = rig
				local pop = Kit.new("UIScale", {Scale = 0.5, Parent = view})
				tween(pop, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
			end
			card.view = view
		end
	end

	refresh = function()
		local data = Store.data
		if not data then
			return
		end
		local equip = data.petEquip or {}
		local cursor = 0
		for index, card in ipairs(cards) do
			local slot = card.slot
			local owned = Formulas.petSlotOwned(data, index)
			local kindColor = KIND_COLOR[slot.kind]
			card.lock.Visible = not owned
			card.plus.Visible = false
			if owned then
				cursor += 1
				local petId = equip[cursor]
				local pet = petId and PetData.get(petId)
				setPet(card, pet and petId or nil, false)
				card.plus.Visible = pet == nil
				local rarity = pet and Rarities.get(pet.rarity)
				card.name.Text = pet and pet.name or "Freier Platz"
				card.name.TextColor3 = rarity and rarity.dark or UI.Ink
				card.info.Text = pet and PetData.bonusText(pet) or "Rüste ein Pet aus, um hier einen Bonus zu bekommen."
				card.stageStroke.Color = rarity and rarity.color or OWNED_COLOR
				card.stroke.Color = OWNED_COLOR
				card.number.TextColor3 = Theme.darken(OWNED_COLOR, 0.35)
				card.kindChip.Text = "✓ Freigeschaltet"
				card.kindChip.BackgroundColor3 = OWNED_COLOR
				card.button.setEnabled(true)
				card.button.setText(pet and "Pets verwalten" or "Pet ausrüsten")
				card.button.setColor(pet and UI.Card or PET_COLOR)
			else
				setPet(card, SHOWCASE[index], true)
				card.name.Text = "Gesperrt"
				card.name.TextColor3 = UI.InkSoft
				card.stageStroke.Color = UI.Line
				card.stroke.Color = kindColor
				card.number.TextColor3 = Theme.darken(kindColor, 0.3)
				card.kindChip.Text = KIND_TEXT[slot.kind]
				card.kindChip.BackgroundColor3 = kindColor
				if slot.kind == "gold" then
					local canPay = (data.gold or 0) >= PetData.SLOT_GOLD_COST
					card.info.Text = "+1 Pet gleichzeitig – für " .. Format.short(PetData.SLOT_GOLD_COST) .. " Gold."
					card.button.setEnabled(canPay)
					card.button.setText("Freischalten  " .. Format.short(PetData.SLOT_GOLD_COST) .. " Gold")
				else
					local pass = passOf(index)
					local needsPrevious = index > 3 and not Formulas.petSlotOwned(data, index - 1)
					card.info.Text = needsPrevious and ("Erst Platz " .. (index - 1) .. " freischalten.") or "+1 Pet gleichzeitig – für immer (Gamepass)."
					if not pass or not Monetization.available(pass.key) then
						card.button.setEnabled(false)
						card.button.setText("Bald verfügbar")
					else
						card.button.setEnabled(not needsPrevious)
						card.button.setText(Monetization.priceText(pass.key) .. "  kaufen")
					end
				end
			end
			card.stroke.Thickness = highlight == index and 4 or 2
		end
		-- Boni
		bonusRow:ClearAllChildren()
		Kit.list(bonusRow, true, 6)
		local any = false
		for order, kind in ipairs({"coins", "gold", "candy", "hatch", "luck"}) do
			local value = Formulas.petBonus(data, kind)
			if value > 0 then
				any = true
				local bonus = (PetData.Bonuses :: any)[kind]
				local chip = Kit.chip({Text = (kind == "hatch" and "−" or "+") .. math.floor(value * 100 + 0.5) .. " % " .. bonus.short, Color = bonus.color, TextSize = 16, Height = 26, LayoutOrder = order, Parent = bonusRow})
				chip.TextColor3 = Kit.chipInk(chip.BackgroundColor3)
				local border = chip:FindFirstChildOfClass("UIStroke")
				if border then
					border.Color = Theme.darken(bonus.color, 0.35)
				end
			end
		end
		if not any then
			Kit.text({Text = "Noch keine – rüste Pets aus!", TextSize = 14, TextColor3 = UI.InkSoft, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), Parent = bonusRow})
		end
		countChip.Text = "Plätze " .. Formulas.petSlots(data) .. " / " .. #PetData.SLOTS
	end

	-- Pets auf freigeschalteten Plaetzen bewegen sich (nur solange das Fenster offen ist)
	local animConnection: RBXScriptConnection? = nil
	local wiggleAt = 0
	local started = os.clock()
	local function animate()
		local t = os.clock() - started
		for index, card in ipairs(cards) do
			local rig = card.rig
			if rig and rig.model.Parent then
				local lift = PetBuilder.pose(rig, card.pose, t + index * 0.7, 0, index)
				PetBuilder.place(rig, CFrame.new(0, lift, 0) * CFrame.Angles(0, math.rad(-28) + math.sin(t * 0.8 + index) * 0.35, 0), card.pose)
			end
		end
		if t > wiggleAt then
			wiggleAt = t + 2.6
			for _, card in ipairs(cards) do
				wiggle(card)
			end
		end
	end

	panel.onOpen = function(argument: any)
		highlight = type(argument) == "number" and argument or nil
		refresh()
		for index, card in ipairs(cards) do
			card.scale.Scale = 0.7
			task.delay(0.05 * index, function()
				tween(card.scale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
			end)
		end
		if not animConnection then
			animConnection = RunService.RenderStepped:Connect(animate)
		end
	end
	panel.onClose = function()
		if animConnection then
			animConnection:Disconnect()
			animConnection = nil
		end
	end
	Store.on("*", function()
		if Panels.isOpen("PetSlots") then
			refresh()
		end
	end)
	Monetization.onPrice(function()
		if Panels.isOpen("PetSlots") then
			refresh()
		end
	end)
end

-- Platz frisch freigeschaltet: Schloss springt ab, Karte huepft, Konfetti
function PetSlotsPanel.celebrate(index: number)
	local card = cards[index]
	if not card or not Panels.isOpen("PetSlots") then
		return
	end
	local frame = card.frame
	-- fliegendes Schloss (Kopie, das echte ist schon ausgeblendet)
	local flying = Kit.icon("lock", {Size = UDim2.fromOffset(84, 84), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 78 + 84), ZIndex = 8, Parent = frame})
	tween(flying, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.new(0.5, 40, 0, -30), Rotation = 50, ImageTransparency = 1})
	task.delay(0.75, function()
		flying:Destroy()
	end)
	local flash = Kit.new("Frame", {BackgroundColor3 = UI.White, BackgroundTransparency = 0.1, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = frame})
	Kit.corner(flash, 18)
	tween(flash, 0.5, {BackgroundTransparency = 1})
	task.delay(0.55, function()
		flash:Destroy()
	end)
	local banner = Kit.outlined({
		Text = "FREI!", TextSize = 40, TextColor3 = rgb(255, 230, 90), TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.new(1, 0, 0, 48), Rotation = -8, ZIndex = 9, Parent = frame,
	}, 3)
	local bannerScale = Kit.new("UIScale", {Scale = 0.2, Parent = banner})
	tween(bannerScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
	task.delay(1.6, function()
		tween(banner, 0.35, {TextTransparency = 1})
		task.wait(0.4)
		banner:Destroy()
	end)
	card.scale.Scale = 1.14
	tween(card.scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
	ShopKit.confetti(frame, {PET_COLOR, rgb(255, 214, 60), rgb(120, 220, 255), UI.White}, 28)
	Sfx.play("rare", 1.1, 0.9)
	Sfx.ui("upgrade")
end

return PetSlotsPanel
