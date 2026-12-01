-- Duck Inventory und Zucht: Enten ansehen, aufstellen, verkaufen und paaren.
-- Tab "QuickSell" (Gamepass): mehrere Enten auf einmal verkaufen und Auto-Verkauf einstellen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Config = require(Root.Shared.Config)
local Rarities = require(Root.Shared.Rarities)
local DuckData = require(Root.Shared.DuckData)
local EggData = require(Root.Shared.EggData)
local MutationData = require(Root.Shared.MutationData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)

local Localization = require(Root.Shared.DisplayText)


local Store = require(script.Parent.Parent.Systems.Store)
local Monetization = require(script.Parent.Parent.Systems.Monetization)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local DucksPanel = {}

local Color = Kit.Color
local PAGE_SIZE = 15
local QUICKSELL_MAX = 60
local QUICKSELL_COLOR = Color3.fromRGB(255, 146, 60)
local AUTO_SELL = {"Common", "Uncommon", "Rare"}



-- INDEX: Enten, die im Index NICHT erscheinen sollen (Duck-ID = true)
local INDEX_EXCLUDE_DUCKS: {[string]: boolean} = {
	-- glitched_relaxio = true,
	-- banned = true,
}

-- INDEX: Seltenheitsstufen, die im Index NICHT erscheinen sollen
local INDEX_EXCLUDE_RARITIES: {[string]: boolean} = {
	-- Exclusive = true,
	-- Divine = true,
	Exclusive = true,
}

-- Beschreibung: erst Übersetzungskey "duck.desc.<id>", sonst die Beschreibung aus DuckData
local function duckDescription(def: any): string
	local key = "duck.desc." .. def.id
	if Localization.has(key) then
		return Localization.t(key)
	end
	return Localization.t(def.desc or "")
end


local function isDiscovered(duckId: string): boolean
	local discovered = Store.data and Store.data.discovered
	return discovered ~= nil and discovered[duckId] ~= nil
end

-- Macht die Ente (ViewportFrame) komplett schwarz = Silhouette
local function tintBlack(root: Instance)
	local black = Color3.new(0, 0, 0)
	local function apply(object: Instance)
		if object:IsA("ViewportFrame") then
			object.ImageColor3 = black
			object.Ambient = black
			object.LightColor = black
		end
	end
	apply(root)
	for _, object in ipairs(root:GetDescendants()) do
		apply(object)
	end
end

-- Weißes "?" über der Ente
local function addQuestionMark(parent: GuiObject, size: UDim2, textSize: number)
	local label = Kit.new("TextLabel", {
		Name = "Unknown", BackgroundTransparency = 1, Text = "?", TextSize = textSize, TextColor3 = Color3.new(1, 1, 1),
		FontFace = Kit.Theme.Font.Display, Size = size, ZIndex = 6, Parent = parent,
	})
	Kit.stroke(label, Color3.fromRGB(70, 74, 90), 3)
	return label
end


local function indexDucks(query: string, sortMode: string): {any}
	local found, hidden = {}, {}
	local needle = string.lower(query)
	for _, def in ipairs(DuckData.List) do
		if not INDEX_EXCLUDE_DUCKS[def.id] and not INDEX_EXCLUDE_RARITIES[def.rarity] then
			local entry = {uid = def.id, duck = {id = def.id}, value = 0}
			if isDiscovered(def.id) then
				local match = needle == ""
					or string.find(string.lower(def.name), needle, 1, true) ~= nil
					or string.find(string.lower(Localization.t(def.name)), needle, 1, true) ~= nil
				if match then
					table.insert(found, entry)
				end
			elseif needle == "" then
				-- Nicht entdeckte Enten sind nur ohne Suchbegriff sichtbar (sonst würde die Suche Namen verraten)
				table.insert(hidden, entry)
			end
		end
	end
	table.sort(found, function(a, b)
		local da, db = DuckData.get(a.uid), DuckData.get(b.uid)
		local na, nb = string.lower(da.name), string.lower(db.name)
		if sortMode == "az" then
			return na < nb
		elseif sortMode == "za" then
			return na > nb
		end
		local ra, rb = Rarities.index(da.rarity), Rarities.index(db.rarity)
		if ra ~= rb then
			return ra < rb
		end
		return na < nb
	end)
	-- Nicht entdeckte: feste Reihenfolge aus DuckData (verrät keine Namen)
	table.sort(hidden, function(a, b)
		return DuckData.get(a.uid).order < DuckData.get(b.uid).order
	end)
	for _, entry in ipairs(hidden) do
		table.insert(found, entry)
	end
	return found
end


local function indexDucks(query: string, sortMode: string): {any}
	local found, hidden = {}, {}
	local needle = string.lower(query)
	for _, def in ipairs(DuckData.List) do
		if not INDEX_EXCLUDE_DUCKS[def.id] and not INDEX_EXCLUDE_RARITIES[def.rarity] then
			local entry = {uid = def.id, duck = {id = def.id}, value = 0}
			if isDiscovered(def.id) then
				local match = needle == ""
					or string.find(string.lower(def.name), needle, 1, true) ~= nil
					or string.find(string.lower(Localization.t(def.name)), needle, 1, true) ~= nil
				if match then
					table.insert(found, entry)
				end
			elseif needle == "" then
				-- Nicht entdeckte Enten sind nur ohne Suchbegriff sichtbar (sonst würde die Suche Namen verraten)
				table.insert(hidden, entry)
			end
		end
	end
	table.sort(found, function(a, b)
		local da, db = DuckData.get(a.uid), DuckData.get(b.uid)
		local na, nb = string.lower(da.name), string.lower(db.name)
		if sortMode == "az" then
			return na < nb
		elseif sortMode == "za" then
			return na > nb
		end
		local ra, rb = Rarities.index(da.rarity), Rarities.index(db.rarity)
		if ra ~= rb then
			return ra < rb
		end
		return na < nb
	end)
	-- Nicht entdeckte: feste Reihenfolge aus DuckData (verrät keine Namen)
	table.sort(hidden, function(a, b)
		return DuckData.get(a.uid).order < DuckData.get(b.uid).order
	end)
	for _, entry in ipairs(hidden) do
		table.insert(found, entry)
	end
	return found
end




local function sortedDucks(data: any, filter: string, ascending: boolean?): {any}
	local list = {}
	for uid, duck in pairs(data.ducks) do
		if filter == "all" or (filter == "placed" and duck.p) or (filter == "stored" and not duck.p) then
			table.insert(list, {uid = uid, duck = duck, value = Formulas.duckValue(duck)})
		end
	end
	table.sort(list, function(a, b)
		if a.value ~= b.value then
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end
		return a.uid < b.uid
	end)
	return list
end

local function stars(amount: number): string
	return string.rep("★", amount) .. string.rep("☆", 5 - amount)
end

function DucksPanel.init()
	local panel = Panels.create("Ducks", "Meine Enten", Color.Yellow)
	local content = panel.content
	local mode = "ducks"
	local filter = "all"
	local page = 1
	local selected: string? = nil
	local parentA: string? = nil
	local parentB: string? = nil
	local picked: {[string]: boolean} = {}



	local indexSelected: string? = nil
	local indexQuery = ""
	local indexSort = "rarity"	


	local function rarityOf(uid: string?): string?
		local duck = uid and Store.data.ducks[uid]
		return duck and DuckData.get(duck.id).rarity or nil
	end

	local function raritiesCompatible(a: string?, b: string?): boolean
		if not a or not b then
			return false
		end
		return math.abs(Rarities.index(a) - Rarities.index(b)) <= 1
	end


	local function canPick(uid: string): boolean
		local anchor = parentA or parentB
		if not anchor then
			return true
		end
		return raritiesCompatible(rarityOf(anchor), rarityOf(uid))
	end



	local function pickedList(): {string}
		local list = {}
		for uid in pairs(picked) do
			if Store.data.ducks[uid] then
				table.insert(list, uid)
			else
				picked[uid] = nil
			end
		end
		return list
	end

	local left = Kit.frame({Name = "Left", Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(530, 436), Parent = content})
	local right = Kit.card({Name = "Right", Position = UDim2.fromOffset(542, 54), Size = UDim2.fromOffset(306, 436), Parent = content}, 18)
	Kit.pad(right, 12)

	local filterRow = Kit.frame({Size = UDim2.new(1, 0, 0, 38), Parent = left})
	Kit.list(filterRow, true, 6)
	local grid = Kit.frame({Name = "Grid", Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 336), Parent = left})
	Kit.grid(grid, Vector2.new(98, 106), 8)
	local pager = Kit.frame({Position = UDim2.new(0, 0, 1, -44), Size = UDim2.new(1, 0, 0, 44), Parent = left})
	local pageLabel = Kit.title({
		Text = "", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(220, 40), Parent = pager,
	})

	local render: () -> ()

	Kit.button({
		Name = "PrevPage", Text = "<", Color = Color.Blue, Size = UDim2.fromOffset(70, 42), Parent = pager,
		OnClick = function()
			page = math.max(1, page - 1)
			render()
		end,
	})
	Kit.button({
		Name = "NextPage", Text = ">", Color = Color.Blue, Size = UDim2.fromOffset(70, 42), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Parent = pager,
		OnClick = function()
			page += 1
			render()
		end,
	})

	local filterButtons = {}
	for order, entry in ipairs({{"all", "Alle"}, {"placed", "Auf dem Hof"}, {"stored", "Im Inventar"}}) do
		filterButtons[entry[1]] = Kit.button({
			Name = "Filter_" .. entry[1], Text = entry[2], Color = Color.Orange, TextSize = 16, Size = UDim2.fromOffset(120, 36), LayoutOrder = order, Parent = filterRow,
			OnClick = function()
				filter = entry[1]
				page = 1
				render()
			end,
		})
	end
	Kit.button({
		Name = "AutoPlace", Text = "Beste aufstellen", Color = Color.Green, TextSize = 15, Size = UDim2.fromOffset(150, 36), LayoutOrder = 4, Parent = filterRow,
		OnClick = function()
			Store.call("AutoPlaceBest")
		end,
	})

	-- QuickSell: Schnellauswahl nach Seltenheit (nur Enten im Inventar, keine Shinys/Exklusiven)
	local quickRow = Kit.frame({Size = UDim2.new(1, 0, 0, 38), Visible = false, Parent = left})
	Kit.list(quickRow, true, 6)
	for order, rarityId in ipairs(AUTO_SELL) do
		local info = Rarities.get(rarityId)
		Kit.button({
			Name = "Pick_" .. rarityId, Text = "+ " .. info.label, Color = info.color, TextSize = 15, Size = UDim2.fromOffset(124, 36), LayoutOrder = order, Parent = quickRow,
			OnClick = function()
				local count = #pickedList()
				for _, entry in ipairs(sortedDucks(Store.data, "stored", true)) do
					local def = DuckData.get(entry.duck.id)
					if count >= QUICKSELL_MAX then
						break
					end
					if def.rarity == rarityId and not entry.duck.s and not def.exclusive and not picked[entry.uid] then
						picked[entry.uid] = true
						count += 1
					end
				end
				render()
			end,
		})
	end
	Kit.button({
		Name = "PickClear", Text = "Leeren", Color = Color.Gray, TextSize = 15, Size = UDim2.fromOffset(104, 36), LayoutOrder = 5, Parent = quickRow,
		OnClick = function()
			picked = {}
			render()
		end,
	})





	-- INDEX: Suchleiste + Sortierung
	local indexRow = Kit.frame({Size = UDim2.new(1, 0, 0, 38), Visible = false, Parent = left})
	Kit.list(indexRow, true, 6)
	local searchBox = Kit.new("TextBox", {
		Name = "Search", BackgroundColor3 = Color.CardAlt, Text = "", ClearTextOnFocus = false,
		PlaceholderText = Localization.t("ducks.index.search"), PlaceholderColor3 = Color.Muted,
		TextColor3 = Color.Text or Color3.fromRGB(40, 40, 50), TextSize = 16, FontFace = Kit.Theme.Font.Display,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(200, 36), LayoutOrder = 1, Parent = indexRow,
	})
	Kit.corner(searchBox, 10)
	Kit.stroke(searchBox, Color.Line, 2)
	Kit.pad(searchBox, 8)
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		indexQuery = searchBox.Text
		page = 1
		render()
	end)

	local indexSortButtons = {}
	for order, entry in ipairs({{"rarity", "ducks.index.sort_rarity", 120}, {"az", "ducks.index.sort_az", 80}, {"za", "ducks.index.sort_za", 80}}) do
		indexSortButtons[entry[1]] = Kit.button({
			Name = "Sort_" .. entry[1], Text = Localization.t(entry[2]), Color = Color.Orange, TextSize = 15,
			Size = UDim2.fromOffset(entry[3], 36), LayoutOrder = order + 1, Parent = indexRow,
			OnClick = function()
				indexSort = entry[1]
				page = 1
				render()
			end,
		})
	end




	local function renderDetail()
		right:ClearAllChildren()
		Kit.corner(right, 18)
		Kit.stroke(right, Color.Line, 2)
		Kit.pad(right, 12)
		local data = Store.data
		local duck = selected and data.ducks[selected]
		if not duck then
			Kit.title({
				Text = "Wähle links eine Ente aus.", TextSize = 21, TextColor3 = Color.Muted, TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = right,
			})
			return
		end
		local def = DuckData.get(duck.id)
		local rarity = Rarities.get(def.rarity)
		Kit.duckView(duck.id, {Size = UDim2.new(1, 0, 0, 150), shiny = duck.s, mutations = duck.m, Parent = right})
		Kit.title({
			Text = (duck.s and "✨ " or "") .. MutationData.icons(duck.m) .. (duck.m and #duck.m > 0 and " " or "") .. def.name, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 30), Parent = right,
		})
		Kit.title({
			Text = rarity.label .. "   " .. stars(Formulas.quality(duck)), TextSize = 17, TextColor3 = rarity.dark, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 179), Size = UDim2.new(1, 0, 0, 22), Parent = right,
		})
		local laid = EggData.laid(def.laid)
		local lines = {
			{"Wert", Format.short(Formulas.duckValue(duck)) .. " Coins"},
			{"Legt", (duck.m and #duck.m > 0) and (MutationData.icons(duck.m) .. " " .. laid.name .. " ×" .. string.format("%g", MutationData.multiplier(duck.m))) or laid.name},
			{"Tempo", "alle " .. string.format("%.1f", Formulas.layInterval(duck, data)):gsub("%.", ",") .. " s"},
			{"Einnahmen", "+" .. Format.short(Formulas.duckIncome(duck, data)) .. " / Sek."},
		}
		for index, line in ipairs(lines) do
			local y = 204 + (index - 1) * 25
			Kit.text({Text = line[1], TextSize = 15, TextColor3 = Color.Muted, Position = UDim2.fromOffset(4, y), Size = UDim2.fromOffset(100, 24), Parent = right})
			Kit.title({
				Text = line[2], TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, y), Size = UDim2.fromOffset(190, 24), Parent = right,
			})
		end
		local uid = selected :: string
		Kit.button({
			Name = "TogglePlace", Text = duck.p and "Ins Inventar" or "Auf den Hof", Color = duck.p and Color.Blue or Color.Green, TextSize = 18,
			Size = UDim2.new(0.5, -4, 0, 50), Position = UDim2.new(0, 0, 1, -50), Parent = right,
			OnClick = function()
				Store.call("SetDuckPlaced", uid, not duck.p)
			end,
		})
		Kit.button({
			Name = "SellDuck", Text = "Verkaufen", Color = Color.Red, TextSize = 18, Size = UDim2.new(0.5, -4, 0, 50),
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -50), Parent = right,
			OnClick = function()
				Panels.confirm(def.name .. " für " .. Format.short(Formulas.duckValue(duck)) .. " Coins verkaufen?", "Verkaufen", function()
					selected = nil
					Store.call("SellDuck", uid)
				end)
			end,
		})
	end

	local function renderBreed()
		right:ClearAllChildren()
		Kit.corner(right, 18)
		Kit.stroke(right, Color.Line, 2)
		Kit.pad(right, 12)
		local data = Store.data
		local duckA = parentA and data.ducks[parentA]
		local duckB = parentB and data.ducks[parentB]
		Kit.title({Text = "Zucht-Paar", TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Parent = right})

		local function slot(x: number, duck: any)
			local holder = Kit.new("Frame", {
				BackgroundColor3 = Color.CardAlt, Position = UDim2.new(x, x > 0 and 6 or 0, 0, 32), Size = UDim2.new(0.5, -6, 0, 120), Parent = right,
			})
			Kit.corner(holder, 14)
			if duck then
				Kit.duckView(duck.id, {shiny = duck.s, mutations = duck.m, Parent = holder})
			else
				Kit.title({Text = "?", TextSize = 46, TextColor3 = Color.Line, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = holder})
			end
		end
		slot(0, duckA)
		slot(0.5, duckB)

		local ready = duckA and duckB
		local compatible = ready and raritiesCompatible(DuckData.get(duckA.id).rarity, DuckData.get(duckB.id).rarity)
		local tier = nil
		if compatible then
			local higher = math.max(Rarities.index(DuckData.get(duckA.id).rarity), Rarities.index(DuckData.get(duckB.id).rarity))
			tier = math.min(higher, #Rarities.Order)
		end
		local body = Kit.frame({Position = UDim2.fromOffset(0, 160), Size = UDim2.new(1, 0, 0, 200), Parent = right})
		Kit.list(body, false, 3)
		if tier then
			local egg = EggData.hatch("love_" .. tier)
			Kit.title({Text = egg.name, TextSize = 19, TextColor3 = Color.Pink, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 26), Parent = body})
			for order, entry in ipairs(egg.drops) do
				local info = Rarities.get(entry.rarity)
				Kit.title({
					Text = info.label .. ":  " .. Format.percent(entry.chance), TextSize = 16, TextColor3 = info.dark,
					TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 21), LayoutOrder = order + 1, Parent = body,
				})
			end
			Kit.text({
				Text = "Die Eltern ruhen danach " .. math.floor(Config.BREED_COOLDOWN / 60) .. " Minuten.", TextSize = 13, TextColor3 = Color.Muted,
				TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 10, Parent = body,
			})
		else
			Kit.text({
				Text = "Wähle zwei Enten der gleichen oder einer benachbarten Seltenheit (z. B. Secret + Divine). Das Love Egg richtet sich nach dem seltensten Elternteil.",
				TextSize = 15, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 110), Parent = body,
			})
		end
		local cost = tier and Config.BREED_COST[tier] or nil
		local button = Kit.button({
			Name = "Breed", Text = cost and ("Züchten  " .. Format.short(cost)) or "Züchten", Color = Color.Pink, TextSize = 21,
			Size = UDim2.new(1, 0, 0, 56), Position = UDim2.new(0, 0, 1, -56), Parent = right,
			OnClick = function()
				if parentA and parentB and raritiesCompatible(rarityOf(parentA), rarityOf(parentB)) then
					local response = Store.call("Breed", parentA, parentB)
					if response.ok then
						parentA, parentB = nil, nil
						render()
					end
				end
			end,
		})
		button.setEnabled(cost ~= nil and data.coins >= cost)
	end

	local function renderQuickSell()
		right:ClearAllChildren()
		Kit.corner(right, 18)
		Kit.stroke(right, Color.Line, 2)
		Kit.pad(right, 12)
		local data = Store.data
		if not Monetization.owns("quicksell") then
			Kit.icon("quicksell", {Size = UDim2.new(1, 0, 0, 130), Parent = right})
			Kit.title({Text = "QuickSell", TextSize = 26, TextColor3 = QUICKSELL_COLOR, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 132), Size = UDim2.new(1, 0, 0, 32), Parent = right})
			Kit.text({
				Text = "Wähle beliebig viele Enten aus und verkaufe sie mit einem Klick. Dazu Auto-Verkauf für Common-, Uncommon- und Rare-Enten direkt nach dem Schlüpfen.",
				TextSize = 15, TextColor3 = Color.Muted, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(0, 170), Size = UDim2.new(1, 0, 0, 120), Parent = right,
			})
			Kit.button({
				Name = "BuyQuickSell", Text = "Kaufen  " .. Monetization.priceText("quicksell"), Color = Color.Green, TextSize = 20,
				Size = UDim2.new(1, 0, 0, 56), Position = UDim2.new(0, 0, 1, -56), Parent = right,
				OnClick = function()
					Monetization.buyPass("quicksell")
				end,
			})
			return
		end

		local uids = pickedList()
		local total = 0
		for _, uid in ipairs(uids) do
			total += Formulas.duckValue(data.ducks[uid])
		end
		Kit.title({Text = "Schnellverkauf", TextSize = 22, TextColor3 = QUICKSELL_COLOR, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Parent = right})
		Kit.title({
			Text = #uids .. (#uids == 1 and " Ente" or " Enten") .. " ausgewählt\nWert: " .. Format.short(total) .. " Coins",
			TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 46), Parent = right,
		})
		local sell = Kit.button({
			Name = "QuickSellNow", Text = "Alle verkaufen", Color = Color.Red, TextSize = 20, Size = UDim2.new(1, 0, 0, 52), Position = UDim2.fromOffset(0, 80), Parent = right,
			OnClick = function()
				local list = pickedList()
				if #list == 0 then
					return
				end
				Panels.confirm(#list .. (#list == 1 and " Ente" or " Enten") .. " für " .. Format.short(total) .. " Coins verkaufen?", "Verkaufen", function()
					local response = Store.call("QuickSell", list)
					if response and response.ok then
						picked = {}
					end
					render()
				end, Color.Red)
			end,
		})
		sell.setEnabled(#uids > 0)

		local line = Kit.new("Frame", {BackgroundColor3 = Color.Line, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 2), Parent = right})
		line.Name = "Divider"
		Kit.title({Text = "Auto-Verkauf nach dem Schlüpfen", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 152), Size = UDim2.new(1, 0, 0, 24), Parent = right})
		local auto = data.autoSell or {}
		for index, rarityId in ipairs(AUTO_SELL) do
			local info = Rarities.get(rarityId)
			local on = auto[rarityId] == true
			Kit.button({
				Name = "Auto_" .. rarityId, Text = info.label .. ":  " .. (on and "AN" or "AUS"), Color = on and info.color or Color.Gray, TextSize = 18,
				Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 182 + (index - 1) * 52), Parent = right,
				OnClick = function()
					Store.call("SetAutoSell", rarityId, not on)
				end,
			})
		end
		Kit.text({
			Text = "Verkauft automatisch Enten, die du schon gesammelt hast. Neue Enten, Shinys und Exklusive behältst du immer.",
			TextSize = 13, TextColor3 = Color.Muted, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 52), Parent = right,
		})
	end



	local function renderIndexDetail()
		right:ClearAllChildren()
		Kit.corner(right, 18)
		Kit.stroke(right, Color.Line, 2)
		Kit.pad(right, 12)
		local def = indexSelected and DuckData.get(indexSelected)
		if not def then
			Kit.title({
				Text = Localization.t("ducks.index.pick"), TextSize = 21, TextColor3 = Color.Muted, TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = right,
			})
			return
		end
		local found = isDiscovered(def.id)
		local rarity = Rarities.get(def.rarity)
		Kit.duckView(def.id, {Size = UDim2.new(1, 0, 0, 140), Parent = right})
		if not found then
			tintBlack(right)
			addQuestionMark(right, UDim2.new(1, 0, 0, 140), 70)
		end
		Kit.title({
			Text = found and Localization.t(def.name) or "???", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(0, 142), Size = UDim2.new(1, 0, 0, 30), Parent = right,
		})
		Kit.title({
			Text = found and Localization.t(rarity.label) or "???", TextSize = 18, TextColor3 = found and rarity.color or Color.Muted,
			TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 172), Size = UDim2.new(1, 0, 0, 24), Parent = right,
		})
		Kit.text({
			Text = found and duckDescription(def) or Localization.t("ducks.index.undiscovered"), TextSize = 15, TextColor3 = Color.Muted, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(0, 202), Size = UDim2.new(1, 0, 0, 90), Parent = right,
		})
		if not found then
			return
		end
		local laid = EggData.laid(def.laid)
		local lines = {
			{Localization.t("ducks.index.value"), Format.short(def.value) .. " Coins"},
			{Localization.t("ducks.index.lays"), laid and laid.name or "-"},
		}
		if def.exclusive and def.source then
			table.insert(lines, {Localization.t("ducks.index.source"), Localization.t(def.source)})
		end
		for index, line in ipairs(lines) do
			local y = 300 + (index - 1) * 26
			Kit.text({Text = line[1], TextSize = 15, TextColor3 = Color.Muted, Position = UDim2.fromOffset(4, y), Size = UDim2.fromOffset(100, 24), Parent = right})
			Kit.title({
				Text = line[2], TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, y), Size = UDim2.fromOffset(190, 24), Parent = right,
			})
		end
	end




	local function onCardClicked(uid: string)
		if mode == "index" then
			indexSelected = uid
		elseif mode == "quicksell" then
			if picked[uid] then
				picked[uid] = nil
			elseif Monetization.owns("quicksell") and #pickedList() < QUICKSELL_MAX then
				picked[uid] = true
			end
		elseif mode == "ducks" then
			selected = uid
		elseif parentA == uid then
			parentA = nil
		elseif parentB == uid then
			parentB = nil
		elseif not canPick(uid) then
			return
		elseif not parentA then
			parentA = uid
		else
			parentB = uid
		end
		render()
	end

	render = function()
		local data = Store.data
		local list
		if mode == "index" then
			list = indexDucks(indexQuery, indexSort)
		else
			list = sortedDucks(data, mode == "ducks" and filter or "all", mode == "quicksell")
		end
		local pages = math.max(1, math.ceil(#list / PAGE_SIZE))
		page = math.clamp(page, 1, pages)
		if mode == "index" then
			pageLabel.Text = Localization.t("ducks.index.page", page, pages, #list)
		else
			pageLabel.Text = "Seite " .. page .. " / " .. pages .. "  (" .. #list .. " Enten)"
		end

		filterRow.Visible = mode == "ducks"
		indexRow.Visible = mode == "index"
		quickRow.Visible = mode == "quicksell" and Monetization.owns("quicksell")
		for id, button in pairs(indexSortButtons) do
			button.setColor(id == indexSort and Color.Orange or Color.Gray)
		end

		for _, child in ipairs(grid:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local now = os.time()
		local anchor = mode == "breed" and (parentA or parentB) or nil
		for index = (page - 1) * PAGE_SIZE + 1, math.min(page * PAGE_SIZE, #list) do
			local entry = list[index]
			local duck = entry.duck
			local def = DuckData.get(duck.id)
			local rarity = Rarities.get(def.rarity)
			local hidden = mode == "index" and not isDiscovered(entry.uid)
			local isPicked = mode == "quicksell" and picked[entry.uid] == true
			local isChosen = isPicked or (mode == "ducks" and entry.uid == selected) or (mode == "index" and entry.uid == indexSelected) or (mode == "breed" and (entry.uid == parentA or entry.uid == parentB))
			local card = Kit.new("TextButton", {
				Name = "Duck_" .. entry.uid, AutoButtonColor = false, BackgroundColor3 = Color.Card, Text = "", LayoutOrder = index, Parent = grid,
			})
			Kit.corner(card, 12)
			Kit.stroke(card, isChosen and Color.Orange or (hidden and Color.Line or rarity.color), isChosen and 4 or 2.5)
			Kit.interactive(card, 1.06)
			Kit.duckView(duck.id, {Size = UDim2.new(1, -8, 0, 78), Position = UDim2.fromOffset(4, 2), shiny = duck.s, mutations = duck.m, Parent = card})
			Kit.title({
				Text = hidden and "???" or def.name, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(3, 82), Size = UDim2.new(1, -6, 0, 18), Parent = card,
			})
			if duck.p then
				local dot = Kit.new("Frame", {BackgroundColor3 = Color.Green, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(12, 12), ZIndex = 3, Parent = card})
				Kit.round(dot)
			end
			if duck.s then
				Kit.new("TextLabel", {
					BackgroundTransparency = 1, Text = "✨", TextSize = 17, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 2), Size = UDim2.fromOffset(20, 20), ZIndex = 3, Parent = card,
				})
			end

			if hidden then
				card.BackgroundColor3 = Color.Line -- leicht ausgegraut
				tintBlack(card)
				addQuestionMark(card, UDim2.new(1, 0, 0, 78), 44)
			end

			if mode == "breed" and (duck.b or 0) > now then
				card.BackgroundColor3 = Color.Line
			end
			if anchor and not isChosen and not canPick(entry.uid) then
				card.BackgroundColor3 = Color.Line
				for _, child in ipairs(card:GetDescendants()) do
					if child:IsA("ViewportFrame") then
						child.ImageTransparency = 0.6
					end
				end
			end
			if isPicked then
				card.BackgroundColor3 = Color3.fromRGB(255, 236, 214)
				local check = Kit.new("TextLabel", {
					BackgroundColor3 = QUICKSELL_COLOR, Text = "✓", TextColor3 = Color3.new(1, 1, 1), TextSize = 16, FontFace = Kit.Theme.Font.Display,
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(22, 22), ZIndex = 4, Parent = card,
				})
				Kit.round(check)
			end
			card.Activated:Connect(function()
				onCardClicked(entry.uid)
			end)
		end

		if mode == "ducks" then
			renderDetail()
		elseif mode == "index" then
			renderIndexDetail()
		elseif mode == "quicksell" then
			renderQuickSell()
		else
			renderBreed()
		end
	end

	local selectTab = Panels.tabs(content, {
		{"ducks", "Meine Enten", 170}, {"breed", "Zucht", 130}, {"quicksell", "QuickSell", 150},
		{"index", Localization.t("ducks.tab.index"), 120},
	}, Color.Yellow, function(id: string)
		mode = id
		page = 1
		render()
	end)
	local capacityLabel = Kit.title({
		Text = "", TextSize = 18, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(340, 42), Parent = content,
	})

	local function refreshCapacity()
		capacityLabel.Text = "Auf dem Hof: " .. Formulas.placedCount(Store.data) .. " / " .. Formulas.capacity(Store.data)
	end

	panel.onOpen = function(tab: string?)
		refreshCapacity()
		selectTab(tab or mode)
	end
	Store.on("ducks", function()
		if Panels.isOpen("Ducks") then
			refreshCapacity()
			render()
		end
	end)
	for _, key in ipairs({"autoSell", "passes"}) do
		Store.on(key, function()
			if Panels.isOpen("Ducks") and mode == "quicksell" then
				render()
			end
		end)
	end


	pcall(function()
		Store.on("discovered", function()
			if Panels.isOpen("Ducks") and mode == "index" then
				render()
			end
		end)
	end)




end

return DucksPanel
