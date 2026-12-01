-- Pet-Inventar: alle gesammelten Pets (gestapelt je Art), Ausruesten, Favoriten, Freilassen,
-- Suche und Sortierung; dazu die Pet Eggs im Inventar (Knacken) und der Pet-Index.
-- Pets und Enten sind zwei getrennte Sammelsysteme.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")

local Localization = require(Shared:WaitForChild("DisplayText"))

local function T(key: string, ...)
	return Localization.t(key, ...)
end

local PetData = require(Shared.PetData)
local PetEggData = require(Shared.PetEggData)
local Rarities = require(Shared.Rarities)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local PetBuilder = require(Root.Build.PetBuilder)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Sfx = require(Systems.Sfx)
local PetCrack = require(Systems.PetCrack)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local PetPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color
local rgb = Color3.fromRGB
local PET_COLOR = rgb(255, 120, 170)


local SORTS = {
	{id = "rarity", key = "pets.sort.rarity_down"},
	{id = "rarityUp", key = "pets.sort.rarity_up"},
	{id = "bonus", key = "pets.sort.bonus"},
	{id = "count", key = "pets.sort.count"},
	{id = "name", key = "pets.sort.name"},
}

local function tween(instance: Instance, info: any, goal: any): Tween
	local t = TweenService:Create(
		instance,
		typeof(info) == "number"
			and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			or info,
		goal
	)
	t:Play()
	return t
end

local function equippedCount(data: any, petId: string): number
	local count = 0

	for _, id in ipairs(data.petEquip or {}) do
		if id == petId then
			count += 1
		end
	end

	return count
end

local function popIn(frame: GuiObject, delay: number)
	local scale = frame:FindFirstChild("Pop") :: UIScale?
		or Kit.new("UIScale", {
			Name = "Pop",
			Parent = frame,
		})

	scale.Scale = 0.6

	task.delay(delay, function()
		tween(
			scale,
			TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{Scale = 1}
		)
	end)
end

-- Karte fuer ein Pet (Inventar oder Index)
local function petCard(parent: Instance, pet: any, silhouette: boolean): any
	local rarity = Rarities.get(pet.rarity)
	local tier = Rarities.index(pet.rarity)

	local card = Kit.new("TextButton", {
		Name = "Pet_" .. pet.id,
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = UI.Card,
		ClipsDescendants = true,
		Parent = parent,
	})

	Kit.corner(card, 14)
	ShopKit.gradient(card, {UI.Card, Theme.lighten(rarity.color, 0.78)}, 90)

	local stroke = Kit.stroke(card, rarity.color, 2)
	Kit.interactive(card, 1.05)

	local view = Kit.petView(pet.id, {
		Size = UDim2.new(1, -8, 0, 92),
		Position = UDim2.fromOffset(4, 4),
		silhouette = silhouette,
		Parent = card,
	})

	local name = Kit.title({
		Text = silhouette and "???" or T(PetData.getName(pet)),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(4, 96),
		Size = UDim2.new(1, -8, 0, 20),
		Parent = card,
	})

	local chip = Kit.chip({
		Text = rarity.label,
		Color = rarity.color,
		TextSize = 11,
		Height = 17,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 118),
		Parent = card,
	})

	if tier >= 7 then
		Kit.new("UIGradient", {
			Color = Rarities.SecretGradient,
			Parent = chip,
		})

		chip.BackgroundColor3 = UI.White
	end

	local count = Kit.chip({
		Text = "",
		Color = rgb(52, 48, 78),
		TextSize = 13,
		Height = 20,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 4),
		ZIndex = 3,
		Parent = card,
	})

	local equipped = Kit.chip({
		Text = "✓",
		Color = UI.Success,
		TextSize = 13,
		Height = 20,
		Position = UDim2.fromOffset(4, 4),
		ZIndex = 3,
		Parent = card,
	})

	local star = Kit.outlined({
		Text = "★",
		TextSize = 20,
		TextColor3 = rgb(255, 214, 60),
		Position = UDim2.fromOffset(4, 26),
		Size = UDim2.fromOffset(22, 22),
		ZIndex = 3,
		Parent = card,
	}, 2)

	if tier >= 5 and not silhouette then
		ShopKit.sparkles(card, {rarity.color, UI.White}, tier >= 6 and 6 or 4, 2)
	end

	return {
		card = card,
		stroke = stroke,
		name = name,
		count = count,
		equipped = equipped,
		star = star,
		view = view,
		pet = pet,
	}
end

function PetPanel.init()
	local panel = Panels.create("Pets", T("pets.title"), PET_COLOR)
	local content = panel.content

	local tab = "pets"
	local selected: string? = nil
	local sortIndex = 1
	local query = ""

	-- Reiter ---------------------------------------------------------------------------------

	local tabHolder = Kit.frame({
		Name = "TabHolder",
		Size = UDim2.fromOffset(506, 46),
		Parent = content,
	})

	-- Werkzeugleiste (Suche, Sortierung, Limit)

	local toolbar = Kit.frame({
		Name = "Toolbar",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.fromOffset(506, 40),
		Parent = content,
	})

	local searchBox = Kit.new("Frame", {
		BackgroundColor3 = UI.Sunk,
		Size = UDim2.fromOffset(196, 38),
		Parent = toolbar,
	})

	Kit.corner(searchBox, 12)
	Kit.stroke(searchBox, UI.Line, 2)

	Kit.new("TextLabel", {
		BackgroundTransparency = 1,
		Text = "🔍",
		TextSize = 16,
		Size = UDim2.fromOffset(30, 38),
		Parent = searchBox,
	})

	local search = Kit.new("TextBox", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -36, 1, 0),
		Text = "",
		PlaceholderText = T("pets.search"),
		FontFace = Theme.Font.Bold,
		TextSize = 15,
		TextColor3 = UI.Ink,
		PlaceholderColor3 = UI.InkFaint,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = searchBox,
	})

	local sortButton = Kit.button({
		Name = "Sort",
		Text = T(SORTS[1].key),
		Color = UI.Card,
		TextSize = 15,
		Size = UDim2.fromOffset(150, 40),
		Position = UDim2.fromOffset(204, 0),
		Parent = toolbar,
		Sound = "select",

		OnClick = function()
			sortIndex = sortIndex % #SORTS + 1
			sortButton.setText(T(SORTS[sortIndex].key))
		end,
	})

	local limitChip = Kit.chip({
		Text = "",
		Color = rgb(52, 48, 78),
		TextSize = 15,
		Height = 32,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Parent = toolbar,
	})

	-- Raster -----------------------------------------------------------------------------------

	local grid = Kit.new("ScrollingFrame", {
		Name = "Grid",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 100),
		Size = UDim2.fromOffset(506, 390),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color.Muted,
		Parent = content,
	})

	Kit.pad(grid, 4, 4, 4, 4)
	Kit.grid(grid, Vector2.new(116, 142), 8)

	local empty = Kit.title({
		Text = "",
		TextSize = 18,
		TextColor3 = UI.InkSoft,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, 170),
		Size = UDim2.fromOffset(466, 80),
		Visible = false,
		Parent = content,
	})

	local emptyButton = Kit.button({
		Name = "ToShop",
		Text = T("pets.shop"),
		Color = PET_COLOR,
		TextSize = 20,
		Size = UDim2.fromOffset(220, 54),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(253, 260),
		Parent = content,

		OnClick = function()
			Panels.open("PetShop")
		end,
	})

	emptyButton.Instance.Visible = false

	-- Eier-Raster (volle Breite)

	local eggGrid = Kit.new("ScrollingFrame", {
		Name = "EggGrid",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.fromOffset(848, 436),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color.Muted,
		Visible = false,
		Parent = content,
	})

	Kit.pad(eggGrid, 4, 4, 4, 4)
	Kit.grid(eggGrid, Vector2.new(158, 214), 10)

	-- Detail-Karte rechts ------------------------------------------------------------------------

	local detail = Kit.card({
		Name = "Detail",
		Position = UDim2.fromOffset(514, 0),
		Size = UDim2.fromOffset(334, 490),
		Parent = content,
	}, 18)

	local equippedHeading = Kit.title({
		Text = T("pets.equipped"),
		TextSize = 18,
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.fromOffset(150, 24),
		Parent = detail,
	})

	local slotText = Kit.text({
		Text = "",
		TextSize = 14,
		TextColor3 = UI.InkSoft,
		Position = UDim2.fromOffset(122, 11),
		Size = UDim2.fromOffset(60, 20),
		Parent = detail,
	})

	local bestButton = Kit.button({
		Name = "Best",
		Text = T("pets.best"),
		Color = PET_COLOR,
		TextSize = 15,
		Size = UDim2.fromOffset(84, 34),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -96, 0, 4),
		Parent = detail,
		Sound = "claim",

		OnClick = function()
			Store.call("EquipBestPets")
		end,
	})

	local noneButton = Kit.button({
		Name = "None",
		Text = T("pets.clear"),
		Color = UI.Card,
		TextSize = 15,
		Size = UDim2.fromOffset(80, 34),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 4),
		Parent = detail,

		OnClick = function()
			Store.call("UnequipAllPets")
		end,
	})

	local slotRow = Kit.frame({
		Position = UDim2.fromOffset(12, 44),
		Size = UDim2.new(1, -24, 0, 70),
		Parent = detail,
	})

	Kit.list(slotRow, true, 8, Enum.HorizontalAlignment.Center)

	local slots = {}

	for index = 1, 4 do
		local slot = Kit.new("TextButton", {
			Name = "Slot" .. index,
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = UI.Sunk,
			Size = UDim2.fromOffset(68, 68),
			LayoutOrder = index,
			Parent = slotRow,
		})

		Kit.corner(slot, 14)

		local slotStroke = Kit.stroke(slot, UI.Line, 2)

		local label = Kit.title({
			Text = "+",
			TextSize = 28,
			TextColor3 = UI.InkFaint,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = slot,
		})

		local lock = Kit.icon("lock", {
			Size = UDim2.fromOffset(44, 44),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Parent = slot,
		})

		local def = PetData.SLOTS[index]

		local price = Kit.chip({
			Text = def.kind == "gold" and Format.short(def.cost)
				or (def.kind == "pass" and "R$" or ""),
			Color = def.kind == "gold" and rgb(255, 176, 30)
				or rgb(46, 196, 120),
			TextSize = 11,
			Height = 16,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -2),
			ZIndex = 3,
			Parent = slot,
		})

		Kit.interactive(slot, 1.06)

		slots[index] = {
			button = slot,
			stroke = slotStroke,
			label = label,
			lock = lock,
			price = price,
			petId = nil,
			view = nil,
		}
	end

	local bonusRow = Kit.frame({
		Position = UDim2.fromOffset(12, 117),
		Size = UDim2.new(1, -24, 0, 32),
		Parent = detail,
	})

	Kit.list(bonusRow, true, 6, Enum.HorizontalAlignment.Center)

	Kit.new("Frame", {
		BackgroundColor3 = UI.Line,
		Position = UDim2.fromOffset(14, 152),
		Size = UDim2.new(1, -28, 0, 2),
		Parent = detail,
	})

	local viewSlot = Kit.frame({
		Position = UDim2.fromOffset(12, 158),
		Size = UDim2.new(1, -24, 0, 150),
		Parent = detail,
	})

	local detailName = Kit.title({
		Text = "",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 306),
		Size = UDim2.new(1, -20, 0, 28),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = detail,
	})

	local detailChips = Kit.frame({
		Position = UDim2.fromOffset(10, 336),
		Size = UDim2.new(1, -20, 0, 24),
		Parent = detail,
	})

	Kit.list(detailChips, true, 6, Enum.HorizontalAlignment.Center)

	local detailDesc = Kit.text({
		Text = "",
		TextSize = 13,
		TextColor3 = UI.InkSoft,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(14, 364),
		Size = UDim2.new(1, -28, 0, 36),
		Parent = detail,
	})

	local detailOwned = Kit.title({
		Text = "",
		TextSize = 14,
		TextColor3 = UI.InkSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(10, 400),
		Size = UDim2.new(1, -20, 0, 20),
		Parent = detail,
	})

	local actions = Kit.frame({
		Position = UDim2.fromOffset(10, 426),
		Size = UDim2.new(1, -20, 0, 54),
		Parent = detail,
	})

	Kit.list(actions, true, 6, Enum.HorizontalAlignment.Center)

	local equipButton = Kit.button({
		Name = "Equip",
		Text = T("pets.actions.equip"),
		Color = UI.Success,
		TextSize = 17,
		Size = UDim2.fromOffset(130, 52),
		LayoutOrder = 1,
		Parent = actions,
		Sound = "claim",

		OnClick = function()
			if not selected then
				return
			end

			local data = Store.data

			if equippedCount(data, selected) > 0
				and (data.pets[selected] or 0) <= equippedCount(data, selected) then

				Store.call("UnequipPet", selected)
			else
				Store.call("EquipPet", selected)
			end
		end,
	})

	local favButton = Kit.button({
		Name = "Fav",
		Text = "☆",
		Color = UI.Card,
		TextSize = 24,
		Size = UDim2.fromOffset(56, 52),
		LayoutOrder = 2,
		Parent = actions,
		Sound = "select",

		OnClick = function()
			if selected then
				Store.call(
					"SetPetFavorite",
					selected,
					not (Store.data.petFav or {})[selected]
				)
			end
		end,
	})

	local releaseButton = Kit.button({
		Name = "Release",
		Text = T("pets.actions.release"),
		Color = Color.Red,
		TextSize = 15,
		Size = UDim2.fromOffset(112, 52),
		LayoutOrder = 3,
		Parent = actions,

		OnClick = function()
			local pet = selected and PetData.get(selected)

			if not pet then
				return
			end

			if (Store.data.petFav or {})[selected] then
				Store.call("ReleasePet", selected, 1)
				return
			end

			local gold = (PetData.RELEASE_GOLD :: any)[pet.rarity]

			Panels.confirm(
				T("pets.confirm.release", 1, T(PetData.getName(pet)), Format.short(gold)),
				T("pets.actions.release"),
				function()
					Store.call("ReleasePet", pet.id, 1)
				end,
				Color.Red
			)
		end,
	})

	-- Animierte Vorschau des gewaehlten Pets

	local previewRig: any = nil
	local previewPose = PetBuilder.newPose()
	local previewCamera: Camera? = nil
	local previewStart = os.clock()

	RunService.RenderStepped:Connect(function()
		if not previewRig
			or not Panels.isOpen("Pets")
			or not previewRig.model.Parent then
			return
		end

		local t = os.clock() - previewStart
		local lift = PetBuilder.pose(previewRig, previewPose, t, 0, 0)

		PetBuilder.place(
			previewRig,
			CFrame.new(0, lift, 0)
				* CFrame.Angles(0, math.rad(-25) + math.sin(t * 0.7) * 0.45, 0),
			previewPose
		)
	end)

	local cards: {[string]: any} = {}
	local indexCards: {[string]: any} = {}

	local function sourcesOf(petId: string): string
		local parts = {}

		for _, eggId in ipairs(PetEggData.AllOrder) do
			local egg = PetEggData.get(eggId)

			for _, drop in ipairs(egg.pets) do
				if drop.pet == petId then
					table.insert(
						parts,
						T(PetEggData.getName(egg)) .. " (" .. Format.percent(drop.chance) .. ")"
					)
				end
			end
		end

		return #parts > 0
			and (T("pets.sources.prefix") .. table.concat(parts, ", "))
			or ""
	end

	local function showDetail()
		viewSlot:ClearAllChildren()
		detailChips:ClearAllChildren()

		Kit.list(detailChips, true, 6, Enum.HorizontalAlignment.Center)

		previewRig = nil

		local pet = selected and PetData.get(selected)
		local data = Store.data

		if not pet then
			detailName.Text = tab == "index"
				and T("pets.detail.select_index")
				or T("pets.detail.select_pet")

			detailDesc.Text = tab == "index"
				and T("pets.detail.index_description")
				or T("pets.detail.pet_description")

			detailOwned.Text = ""
			actions.Visible = false
			return
		end

		local found = (data.petIndex or {})[pet.id] ~= nil
		local owned = (data.pets or {})[pet.id] or 0
		local rarity = Rarities.get(pet.rarity)
		local silhouette = tab == "index" and not found

		local frame, rig = Kit.petView(pet.id, {
			Size = UDim2.fromScale(1, 1),
			silhouette = silhouette,
			distance = 2.4,
			Parent = viewSlot,
		})

		if not silhouette then
			previewRig = rig
			previewStart = os.clock()
		end

		local pop = Kit.new("UIScale", {
			Scale = 0.7,
			Parent = frame,
		})

		tween(
			pop,
			TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{Scale = 1}
		)

		detailName.Text = silhouette and "???" or T(PetData.getName(pet))

		Kit.chip({
			Text = rarity.label,
			Color = rarity.color,
			TextSize = 13,
			Height = 22,
			LayoutOrder = 1,
			Parent = detailChips,
		})

		if not silhouette then
			local info = (PetData.Bonuses :: any)[pet.bonus.kind]
			local prefix = pet.bonus.kind == "hatch" and "−" or "+"
			local bonusLabel = prefix
				.. math.floor(pet.bonus.value * 100 + 0.5)
				.. " % "
				.. T(info.key)

			Kit.chip({
				Text = bonusLabel,
				Color = info.color,
				TextSize = 13,
				Height = 22,
				LayoutOrder = 2,
				Parent = detailChips,
			})
		end

		if tab == "index" then
			detailDesc.Text = silhouette
				and sourcesOf(pet.id)
				or (T(PetData.getDescription(pet)) .. "\n" .. sourcesOf(pet.id))

			detailOwned.Text = found
				and T("pets.detail.found", (data.petIndex[pet.id] or {}).n or 0)
				or T("pets.detail.not_found")

			actions.Visible = false
			return
		end

		detailDesc.Text = T(PetData.getDescription(pet))

		local equipped = equippedCount(data, pet.id)

		detailOwned.Text = equipped > 0
			and T("pets.detail.owned_equipped", owned, equipped)
			or T("pets.detail.owned", owned)

		actions.Visible = owned > 0

		local favorite = (data.petFav or {})[pet.id] == true

		favButton.setText(favorite and "★" or "☆")
		favButton.setColor(favorite and rgb(255, 214, 60) or UI.Card)

		local canEquipMore = owned > equipped
			and #(data.petEquip or {}) < Formulas.petSlots(data)

		if equipped > 0 and not canEquipMore then
			equipButton.setText(T("pets.actions.unequip"))
			equipButton.setColor(Color.Orange)
		else
			equipButton.setText(
				equipped > 0
					and T("pets.actions.equip_one")
					or T("pets.actions.equip")
			)

			equipButton.setColor(UI.Success)
		end

		releaseButton.setEnabled(not favorite)
	end

	local function select(petId: string)
		selected = petId

		Sfx.ui("select")

		for id, card in pairs(tab == "index" and indexCards or cards) do
			card.stroke.Thickness = id == petId and 4 or 2
		end

		showDetail()
	end

	-- Ausgeruestete Plaetze und Boni

	local function refreshSlots()
		local data = Store.data
		local slotsCount = Formulas.petSlots(data)
		local equip = data.petEquip or {}

		slotText.Text = math.min(#equip, slotsCount) .. " / " .. slotsCount

		-- Jeder Platz hat seine Art (1 frei, 2 Gold, 3/4 Gamepass).
		-- Ausgeruestete Pets fuellen die freigeschalteten Plaetze der Reihe nach.

		local cursor = 0

		for index, slot in ipairs(slots) do
			local locked = not Formulas.petSlotOwned(data, index)
			local petId = nil

			if not locked then
				cursor += 1
				petId = equip[cursor]
			end

			if slot.petId ~= petId then
				slot.petId = petId

				if slot.view then
					slot.view:Destroy()
					slot.view = nil
				end

				if petId and PetData.get(petId) then
					slot.view = Kit.petView(petId, {
						Size = UDim2.new(1, -6, 1, -6),
						Position = UDim2.fromOffset(3, 3),
						Parent = slot.button,
					})

					local pop = Kit.new("UIScale", {
						Scale = 0.5,
						Parent = slot.view,
					})

					tween(
						pop,
						TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
						{Scale = 1}
					)
				end
			end

			local pet = petId and PetData.get(petId)

			slot.label.Text = locked and "" or (pet and "" or "+")
			slot.lock.Visible = locked
			slot.price.Visible = locked

			slot.stroke.Color = pet
				and Rarities.get(pet.rarity).color
				or (locked and rgb(255, 196, 80) or UI.Line)

			slot.stroke.Thickness = (pet or locked) and 3 or 2
			slot.button.BackgroundColor3 = locked and rgb(255, 244, 220) or UI.Sunk
		end

		bonusRow:ClearAllChildren()
		Kit.list(bonusRow, true, 6, Enum.HorizontalAlignment.Center)

		local any = false

		for order, kind in ipairs({"coins", "gold", "candy", "hatch", "luck"}) do
			local value = Formulas.petBonus(data, kind)

			if value > 0 then
				any = true

				local info = (PetData.Bonuses :: any)[kind]
				local prefix = kind == "hatch" and "−" or "+"

				local chip = Kit.chip({
					Text = prefix .. math.floor(value * 100 + 0.5) .. " % " .. T(info.key),
					Color = info.color,
					TextSize = 18,
					Height = 30,
					LayoutOrder = order,
					Parent = bonusRow,
				})
				-- gut lesbar: dunkle Schrift auf hellem Grund, Rand in der Bonus-Farbe
				chip.TextColor3 = Kit.chipInk(chip.BackgroundColor3)
				local border = chip:FindFirstChildOfClass("UIStroke")
				if border then
					border.Color = Theme.darken(info.color, 0.35)
					border.Thickness = 2.5
				end
			end
		end

		if not any then
			Kit.text({
				Text = T("pets.bonus.empty"),
				TextSize = 13,
				TextColor3 = UI.InkSoft,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 22),
				Parent = bonusRow,
			})
		end

		limitChip.Text = T(
			"pets.limit",
			Formulas.petTotal(data),
			Formulas.maxPets(data)
		)
	end

	for index, slot in ipairs(slots) do
		slot.button.Activated:Connect(function()
			local data = Store.data

			if not Formulas.petSlotOwned(data, index) then
				Panels.open("PetSlots", index)
			elseif slot.petId then
				Store.call("UnequipPet", slot.petId)
				Sfx.ui("toggle")
			end
		end)
	end

	-- Meine Pets ----------------------------------------------------------------------------------

	local function sortValue(pet: any, data: any): any
		local mode = SORTS[sortIndex].id

		if mode == "rarity" then
			return -PetData.score(pet)
		elseif mode == "rarityUp" then
			return PetData.score(pet)
		elseif mode == "bonus" then
			return -pet.bonus.value
		elseif mode == "count" then
			return -((data.pets or {})[pet.id] or 0)
		elseif mode == "name" then
			return string.lower(T(PetData.getName(pet)))
		end

		return pet.order
	end

	local function refreshPets()
		local data = Store.data
		local owned = data.pets or {}
		local list = {}

		for petId, amount in pairs(owned) do
			local pet = PetData.get(petId)

			if pet and amount > 0 then
				table.insert(list, pet)

				if not cards[petId] then
					local card = petCard(grid, pet, false)
					cards[petId] = card

					card.card.Activated:Connect(function()
						select(petId)
					end)

					popIn(card.card, 0.03 * #list)
				end
			end
		end

		for petId, card in pairs(cards) do
			if (owned[petId] or 0) <= 0 then
				card.card:Destroy()
				cards[petId] = nil

				if selected == petId then
					selected = nil
				end
			end
		end

		table.sort(list, function(a: any, b: any): boolean
			local va, vb = sortValue(a, data), sortValue(b, data)

			if va == vb then
				return a.order < b.order
			end

			return va < vb
		end)

		local q = string.lower(query)

		for order, pet in ipairs(list) do
			local card = cards[pet.id]

			card.card.LayoutOrder = order
			card.name.Text = T(PetData.getName(pet))
			card.card.Visible = q == ""
				or string.find(string.lower(T(PetData.getName(pet))), q, 1, true) ~= nil

			card.count.Text = "x" .. (owned[pet.id] or 0)

			local equipped = equippedCount(data, pet.id)

			card.equipped.Visible = equipped > 0
			card.equipped.Text = equipped > 1 and ("✓" .. equipped) or "✓"
			card.star.Visible = (data.petFav or {})[pet.id] == true
		end

		empty.Visible = #list == 0
		emptyButton.Instance.Visible = #list == 0

		empty.Text = T("pets.empty")
		sortButton.setText(T(SORTS[sortIndex].key))
	end

	-- Pet-Index -----------------------------------------------------------------------------------

	local indexHeader = Kit.frame({
		Name = "IndexHeader",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.fromOffset(506, 40),
		Visible = false,
		Parent = content,
	})

	local indexText = Kit.title({
		Text = "",
		TextSize = 17,
		Size = UDim2.fromOffset(200, 40),
		Parent = indexHeader,
	})

	local indexBar = Kit.bar({
		Size = UDim2.fromOffset(290, 16),
		Position = UDim2.fromOffset(212, 12),
		Color = PET_COLOR,
		Parent = indexHeader,
	})

	local function refreshIndex()
		local data = Store.data
		local found = 0

		for order, pet in ipairs(PetData.List) do
			local known = (data.petIndex or {})[pet.id] ~= nil

			if known then
				found += 1
			end

			local card = indexCards[pet.id]

			if not card or card.known ~= known then
				if card then
					card.card:Destroy()
				end

				card = petCard(grid, pet, not known)
				card.known = known
				card.count.Visible = false
				card.equipped.Visible = false
				card.star.Visible = false
				card.card.LayoutOrder = order

				indexCards[pet.id] = card

				card.card.Activated:Connect(function()
					select(pet.id)
				end)
			end

			card.name.Text = known and T(PetData.getName(pet)) or "???"
		end

		indexText.Text = T("pets.index.progress", found, #PetData.List)
		indexBar.set(found / #PetData.List)
	end

	-- Eier --------------------------------------------------------------------------------------

	local eggCards = {}

	local function refreshEggs()
		local data = Store.data
		local owned = data.petEggs or {}
		local any = false

		for order, eggId in ipairs(PetEggData.AllOrder) do
			local amount = owned[eggId] or 0
			local card = eggCards[eggId]

			if amount > 0 then
				any = true

				if not card then
					local egg = PetEggData.get(eggId)
					local rarity = Rarities.get(egg.tier)

					local frame = Kit.card({
						Name = "Egg_" .. eggId,
						LayoutOrder = order,
						Parent = eggGrid,
					}, 16)

					ShopKit.gradient(frame, {
						UI.Card,
						Theme.lighten(rarity.color, 0.75),
					}, 90)

					Kit.stroke(frame, rarity.color, 2)

					local view = Kit.eggView(egg, {
						Size = UDim2.new(1, -16, 0, 110),
						Position = UDim2.fromOffset(8, 4),
						Parent = frame,
					})

					-- Ruhiges Schweben per Endlos-Tween
					TweenService:Create(
						view,
						TweenInfo.new(
							1.8 + (order % 3) * 0.15,
							Enum.EasingStyle.Sine,
							Enum.EasingDirection.InOut,
							-1,
							true
						),
						{Position = UDim2.fromOffset(8, 0)}
					):Play()

					local eggName = Kit.title({
						Text = T(PetEggData.getName(egg)),
						TextSize = 15,
						TextXAlignment = Enum.TextXAlignment.Center,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Position = UDim2.fromOffset(4, 114),
						Size = UDim2.new(1, -8, 0, 20),
						Parent = frame,
					})

					local count = Kit.chip({
						Text = "",
						Color = rgb(52, 48, 78),
						TextSize = 14,
						Height = 22,
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -6, 0, 6),
						ZIndex = 3,
						Parent = frame,
					})

					Kit.chip({
						Text = rarity.label,
						Color = rarity.color,
						TextSize = 11,
						Height = 17,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 136),
						Parent = frame,
					})

					local openButton = Kit.button({
						Name = "Open",
						Text = T("pets.eggs.open"),
						Color = rgb(255, 176, 30),
						TextSize = 18,
						Size = UDim2.new(1, -16, 0, 46),
						Position = UDim2.new(0, 8, 1, -54),
						Parent = frame,
						Sound = "claim",

						OnClick = function()
							PetCrack.open(eggId, "Pets")
						end,
					})

					card = {
						frame = frame,
						name = eggName,
						count = count,
						openButton = openButton,
					}

					eggCards[eggId] = card

					popIn(frame, 0.04 * order)
				end

				local egg = PetEggData.get(eggId)
				card.name.Text = T(PetEggData.getName(egg))
				card.count.Text = "x" .. amount
				card.openButton.setText(T("pets.eggs.open"))

			elseif card then
				card.frame:Destroy()
				eggCards[eggId] = nil
			end
		end

		if tab == "eggs" then
			empty.Visible = not any
			emptyButton.Instance.Visible = not any
			empty.Text = T("pets.eggs.empty")
		end
	end

	-- Reiter umschalten ---------------------------------------------------------------------------

	local function refresh()
		if not Store.data then
			return
		end

		refreshSlots()

		if tab == "pets" then
			refreshPets()
		elseif tab == "index" then
			refreshIndex()
		else
			refreshEggs()
		end

		showDetail()
	end

	local function setTab(id: string)
		tab = id
		selected = nil

		local isEggs = id == "eggs"

		grid.Visible = not isEggs
		eggGrid.Visible = isEggs
		detail.Visible = not isEggs
		toolbar.Visible = id == "pets"
		indexHeader.Visible = id == "index"

		empty.Visible = false
		emptyButton.Instance.Visible = false

		for _, card in pairs(cards) do
			card.card.Visible = id == "pets"
		end

		for _, card in pairs(indexCards) do
			card.card.Visible = id == "index"
		end

		refresh()
	end

	local function tabDefinitions()
		return {
			{"pets", T("pets.tabs.mine"), 160},
			{"eggs", T("pets.tabs.eggs"), 120},
			{"index", T("pets.tabs.index"), 150},
		}
	end

	local selectTab, updateTabLabels = Panels.tabs(
		tabHolder,
		tabDefinitions(),
		PET_COLOR,
		function(id: string)
			if id ~= tab then
				setTab(id)
			end
		end
	)

	search:GetPropertyChangedSignal("Text"):Connect(function()
		query = search.Text

		if tab == "pets" then
			refreshPets()
		end
	end)

	-- Sortier-Knopf: Liste neu ordnen
	sortButton.Instance.Activated:Connect(function()
		task.defer(refreshPets)
	end)

	panel.onOpen = function(argument: any)
		local want = (argument == "eggs" or argument == "index")
			and argument
			or "pets"

		selectTab(want)
		setTab(want)
	end

	-- Sprache aktualisieren -----------------------------------------------------------------------

	Panels.registerLanguageRefresh("PetPanel", function()
		search.PlaceholderText = T("pets.search")

		emptyButton.setText(T("pets.shop"))

		equippedHeading.Text = T("pets.equipped")
		bestButton.setText(T("pets.best"))
		noneButton.setText(T("pets.clear"))

		sortButton.setText(T(SORTS[sortIndex].key))

		updateTabLabels(tabDefinitions())

		for _, card in pairs(eggCards) do
			card.openButton.setText(T("pets.eggs.open"))
		end

		if Store.data then
			refresh()
		end
	end)

	for _, key in ipairs({
		"pets",
		"petEquip",
		"petFav",
		"petEggs",
		"petIndex",
		"passes",
		}) do
		Store.on(key, function()
			if Panels.isOpen("Pets") then
				refresh()
			end
		end)
	end
end

return PetPanel