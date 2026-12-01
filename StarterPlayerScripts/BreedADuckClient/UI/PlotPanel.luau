-- Grundstueck-Menue: Erweiterung, Biome, Deko und Zaunfarbe.
-- Im Deko-Tab stehen oben die gekaufte/gewonnene Premium-Deko (data.decorOwned) zum Aufstellen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Config = require(Root.Shared.Config)
local BiomeData = require(Root.Shared.BiomeData)
local DecorData = require(Root.Shared.DecorData)
local EggData = require(Root.Shared.EggData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Placement = require(Systems.Placement)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local PlotPanel = {}

local Color = Kit.Color

local function count(map: any): number
	local total = 0
	for _ in pairs(map) do
		total += 1
	end
	return total
end

local function statTile(parent: Instance, order: number, label: string, value: string, nextValue: string?)
	local tile = Kit.card({Size = UDim2.fromOffset(200, 112), LayoutOrder = order, Parent = parent})
	Kit.text({Text = label, TextSize = 15, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 8), Size = UDim2.new(1, -12, 0, 20), Parent = tile})
	Kit.title({Text = value, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 28), Size = UDim2.new(1, -12, 0, 44), Parent = tile})
	if nextValue then
		Kit.title({Text = "Nächste Stufe: " .. nextValue, TextSize = 15, TextColor3 = Color.Green, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 78), Size = UDim2.new(1, -12, 0, 22), Parent = tile})
	end
end

function PlotPanel.init()
	local panel = Panels.create("Plot", "Mein Hof", Color.Green)
	local content = panel.content
	local tab = "overview"
	local body = Kit.frame({Name = "Body", Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), Parent = content})

	local renderers = {}

	function renderers.overview()
		local data = Store.data
		local info = Formulas.plotLevelInfo(data)
		local nextInfo = Config.PlotLevels[data.plotLevel + 1]
		local biome = BiomeData.get(data.biome)
		Kit.title({Text = "Hof-Stufe " .. data.plotLevel .. " von " .. #Config.PlotLevels, TextSize = 28, Size = UDim2.new(1, 0, 0, 38), Parent = body})
		Kit.text({
			Text = "Biom: " .. biome.name .. (biome.bonus > 0 and ("  (+" .. math.floor(biome.bonus * 100) .. " % Eierwert)") or ""),
			TextSize = 17, TextColor3 = Color.Muted, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 24), Parent = body,
		})
		local tiles = Kit.frame({Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 116), Parent = body})
		Kit.list(tiles, true, 16)
		local size = info.half * 2
		statTile(tiles, 1, "Fläche", size .. " x " .. size, nextInfo and (nextInfo.half * 2 .. " x " .. nextInfo.half * 2))
		statTile(tiles, 2, "Enten", Formulas.placedCount(data) .. " / " .. Formulas.capacity(data), nextInfo and ("+" .. nextInfo.capacity - info.capacity))
		statTile(tiles, 3, "Brutplätze", count(data.incubating) .. " / " .. Formulas.hatchSlots(data), nextInfo and ("+" .. nextInfo.hatchSlots - info.hatchSlots))
		statTile(tiles, 4, "Teich", "Ø " .. info.pond * 2, nextInfo and ("Ø " .. nextInfo.pond * 2))
		if nextInfo then
			local unlocks = {}
			for _, id in ipairs(EggData.HatchOrder) do
				if EggData.hatch(id).unlockLevel == data.plotLevel + 1 then
					table.insert(unlocks, EggData.hatch(id).name)
				end
			end
			if #unlocks > 0 then
				Kit.title({
					Text = "Schaltet frei: " .. table.concat(unlocks, ", "), TextSize = 20, TextColor3 = Color.Orange, TextXAlignment = Enum.TextXAlignment.Center,
					Position = UDim2.fromOffset(0, 206), Size = UDim2.new(1, 0, 0, 30), Parent = body,
				})
			end
			local button = Kit.button({
				Name = "Expand", Text = "Hof erweitern:  " .. Format.short(nextInfo.price) .. " Coins", Color = Color.Green, TextSize = 25, Size = UDim2.fromOffset(460, 76),
				AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 252), Parent = body,
				OnClick = function()
					Store.call("UpgradePlot")
				end,
			})
			button.setEnabled(data.coins >= nextInfo.price)
		else
			Kit.title({Text = "Dein Hof hat die maximale Größe. Respekt!", TextSize = 24, TextColor3 = Color.Green, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 240), Size = UDim2.new(1, 0, 0, 40), Parent = body})
		end
		-- Brutplatz-Design: Sockel, Farbe, Effekt und Deko
		Kit.button({
			Name = "IncubatorDesign", Text = "🎨 Brutplätze gestalten", Color = Color3.fromRGB(150, 110, 255), TextSize = 20, Size = UDim2.fromOffset(340, 56),
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 348), Parent = body,
			OnClick = function()
				Panels.open("Incubator")
			end,
		})
	end

	function renderers.biomes()
		local data = Store.data
		Kit.grid(body, Vector2.new(274, 208), 13)
		for order, biome in ipairs(BiomeData.List) do
			local card = Kit.card({Name = "Biome_" .. biome.id, LayoutOrder = order, Parent = body})
			local swatch = Kit.new("Frame", {BackgroundColor3 = biome.color, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 62), Parent = card})
			Kit.corner(swatch, 10)
			Kit.title({Text = biome.name, TextSize = 22, TextColor3 = Kit.contrast(biome.color), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = swatch})
			Kit.text({Text = biome.desc, TextSize = 14, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 74), Size = UDim2.new(1, -20, 0, 38), Parent = card})
			Kit.title({
				Text = biome.bonus > 0 and ("+" .. math.floor(biome.bonus * 100) .. " % Eierwert") or "Kein Bonus", TextSize = 17, TextColor3 = biome.bonus > 0 and Color.Green or Color.Muted,
				TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 112), Size = UDim2.new(1, -20, 0, 24), Parent = card,
			})
			local owned = data.biomes[biome.id]
			local active = data.biome == biome.id
			local button = Kit.button({
				Name = "Use_" .. biome.id, Text = active and "Aktiv" or owned and "Auswählen" or (Format.short(biome.price) .. " Coins"),
				Color = owned and Color.Blue or Color.Green, TextSize = 19, Size = UDim2.new(1, -24, 0, 54), Position = UDim2.new(0, 12, 1, -64), Parent = card,
				OnClick = function()
					if active then
						return
					end
					Store.call(owned and "SetBiome" or "BuyBiome", biome.id)
				end,
			})
			if active then
				button.setColor(Color.Gray)
			elseif not owned then
				button.setEnabled(data.coins >= biome.price)
			end
		end
	end

	function renderers.decor()
		local data = Store.data
		local shop = Kit.new("ScrollingFrame", {
			BackgroundTransparency = 1, Size = UDim2.fromOffset(590, 436), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 7, ScrollBarImageColor3 = Color.Muted, Parent = body,
		})
		Kit.pad(shop, 3)
		Kit.grid(shop, Vector2.new(278, 104), 10)
		-- Premium-Deko im Inventar (Shop, Event-Shop, Gluecksrad): kostenlos aufstellen
		local ownedIndex = 0
		for _, decor in ipairs(DecorData.Premium) do
			local amount = (data.decorOwned or {})[decor.id] or 0
			if amount > 0 then
				ownedIndex += 1
				local card = Kit.card({Name = "Owned_" .. decor.id, LayoutOrder = -100 + ownedIndex, Parent = shop})
				card.BackgroundColor3 = Color3.fromRGB(246, 236, 255)
				Kit.stroke(card, Color3.fromRGB(176, 120, 255), 2.5)
				Kit.title({Text = "★ " .. decor.name, TextSize = 19, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -80, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card})
				Kit.title({
					Text = "x" .. amount, TextSize = 20, TextColor3 = Color3.fromRGB(120, 60, 200), TextXAlignment = Enum.TextXAlignment.Right,
					AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(60, 26), Parent = card,
				})
				Kit.text({Text = "In deinem Deko-Inventar", TextSize = 13, TextColor3 = Color.Muted, Position = UDim2.fromOffset(12, 31), Size = UDim2.new(1, -24, 0, 18), Parent = card})
				Kit.button({
					Name = "PlaceOwned_" .. decor.id, Text = "Aufstellen", Color = Color.Purple, TextSize = 18, Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -52), Parent = card,
					OnClick = function()
						Placement.startOwnedDecor(decor.id)
					end,
				})
			end
		end
		for order, decor in ipairs(DecorData.List) do
			local card = Kit.card({Name = "Decor_" .. decor.id, LayoutOrder = order, Parent = shop})
			Kit.title({Text = decor.name, TextSize = 19, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 26), Parent = card})
			Kit.text({Text = decor.desc, TextSize = 13, TextColor3 = Color.Muted, Position = UDim2.fromOffset(12, 31), Size = UDim2.new(1, -24, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = card})
			local button = Kit.button({
				Name = "Buy_" .. decor.id, Text = Format.short(decor.price) .. " Coins", Color = Color.Green, TextSize = 18, Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -52), Parent = card,
				OnClick = function()
					Placement.startDecor(decor.id)
				end,
			})
			button.setEnabled(data.coins >= decor.price)
		end

		local placed = Kit.card({Position = UDim2.fromOffset(600, 0), Size = UDim2.fromOffset(248, 436), Parent = body})
		Kit.title({Text = "Aufgestellt: " .. count(data.decor) .. " / " .. Config.MAX_DECOR, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 28), Parent = placed})
		local list = Kit.new("ScrollingFrame", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 38), Size = UDim2.new(1, -12, 1, -46), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 5, ScrollBarImageColor3 = Color.Muted, Parent = placed,
		})
		Kit.list(list, false, 5)
		for uid, item in pairs(data.decor) do
			local def = DecorData.get(item.id)
			if def then
				local row = Kit.new("Frame", {BackgroundColor3 = Color.CardAlt, Size = UDim2.new(1, -8, 0, 48), Parent = list})
				Kit.corner(row, 10)
				Kit.title({Text = def.name, TextSize = 15, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -92, 1, 0), TextWrapped = true, Parent = row})
				Kit.button({
					Name = "Remove_" .. uid, Text = "Weg", Color = Color.Red, TextSize = 15, Size = UDim2.fromOffset(72, 38), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0), Parent = row,
					OnClick = function()
						Store.call("RemoveDecor", uid)
					end,
				})
			end
		end
	end

	function renderers.fence()
		local data = Store.data
		Kit.title({Text = "Wähle eine Farbe für Zaun und Tor", TextSize = 22, Size = UDim2.new(1, 0, 0, 36), Parent = body})
		local grid = Kit.frame({Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 380), Parent = body})
		Kit.grid(grid, Vector2.new(202, 180), 12)
		for index, entry in ipairs(Config.FenceColors) do
			local active = data.fence == index
			local button = Kit.new("TextButton", {
				Name = "Fence_" .. index, AutoButtonColor = false, BackgroundColor3 = entry.color, Text = "", LayoutOrder = index, Parent = grid,
			})
			Kit.corner(button, 16)
			Kit.stroke(button, active and Color.Yellow or Color.Line, active and 4 or 2)
			Kit.interactive(button)
			Kit.title({Text = entry.name, TextSize = 22, TextColor3 = Kit.contrast(entry.color), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = button})
			button.Activated:Connect(function()
				Store.call("SetFence", index)
			end)
		end
	end

	local function render()
		body:ClearAllChildren()
		renderers[tab]()
	end

	local selectTab = Panels.tabs(content, {{"overview", "Übersicht", 160}, {"biomes", "Biome", 140}, {"decor", "Deko", 140}, {"fence", "Zaun", 140}}, Color.Green, function(id: string)
		tab = id
		render()
	end)

	panel.onOpen = function(target: string?)
		selectTab(target or tab)
	end
	for _, key in ipairs({"plotLevel", "biome", "biomes", "fence", "decor", "decorOwned", "coins", "upgrades"}) do
		Store.on(key, function()
			if Panels.isOpen("Plot") then
				render()
			end
		end)
	end
end

return PlotPanel
