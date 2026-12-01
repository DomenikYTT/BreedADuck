-- Sammlung: alle Enten nach Seltenheit, unentdeckte nur als Silhouette.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Rarities = require(Root.Shared.Rarities)
local DuckData = require(Root.Shared.DuckData)
local EggData = require(Root.Shared.EggData)
local Format = require(Root.Shared.Format)

local Store = require(script.Parent.Parent.Systems.Store)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local CollectionPanel = {}

local Color = Kit.Color

-- Wo laesst sich eine Ente finden? Liefert die Eier mit Chance (Coin-Eier, Pet Eggs,
-- Belohnungs-Eier) und bei exklusiven Enten zuerst die Quelle (Event, VIP, Shop, Login).
local function sources(duckId: string): {string}
	local lines = {}
	local def = DuckData.get(duckId)
	if def and def.exclusive and def.source then
		table.insert(lines, "★ Exklusiv: " .. def.source)
	end
	for _, eggId in ipairs(EggData.InventoryOrder) do
		local egg = EggData.hatch(eggId)
		if egg and not egg.love then
			for _, entry in ipairs(egg.drops) do
				if entry.ducks and table.find(entry.ducks, duckId) then
					table.insert(lines, egg.name .. ": " .. Format.percent(entry.chance / #entry.ducks))
				end
			end
		end
	end
	return lines
end

function CollectionPanel.init()
	local panel = Panels.create("Collection", "Sammlung", Color.Purple)
	local content = panel.content

	local progressText = Kit.title({Text = "", TextSize = 21, Size = UDim2.fromOffset(300, 28), Parent = content})
	local progressBar = Kit.bar({Size = UDim2.fromOffset(250, 14), Position = UDim2.fromOffset(300, 8), Color = Color.Pink, Parent = content})

	local list = Kit.new("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 36), Size = UDim2.fromOffset(560, 454), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 7, ScrollBarImageColor3 = Color.Muted, Parent = content,
	})
	Kit.list(list, false, 6)

	local detail = Kit.card({Name = "Detail", Position = UDim2.fromOffset(572, 0), Size = UDim2.fromOffset(276, 490), Parent = content}, 18)
	local built = false

	local function showDetail(duckId: string)
		detail:ClearAllChildren()
		Kit.corner(detail, 18)
		Kit.stroke(detail, Color.Line, 2)
		Kit.pad(detail, 12)
		local def = DuckData.get(duckId)
		local rarity = Rarities.get(def.rarity)
		local found = Store.data.discovered[duckId]
		Kit.duckView(duckId, {Size = UDim2.new(1, 0, 0, 160), silhouette = not found, Parent = detail})
		Kit.title({
			Text = found and def.name or "???", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 162), Size = UDim2.new(1, 0, 0, 30), Parent = detail,
		})
		Kit.title({
			Text = rarity.label, TextSize = 17, TextColor3 = rarity.dark, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 192), Size = UDim2.new(1, 0, 0, 22), Parent = detail,
		})
		Kit.text({
			Text = found and def.desc or "Noch nicht entdeckt.", TextSize = 14, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 216), Size = UDim2.new(1, 0, 0, 56), Parent = detail,
		})
		local info = found and ("Schon " .. found.n .. "x gehabt" .. (found.shiny and "  •  Shiny!" or "")) or ""
		Kit.title({Text = info, TextSize = 16, TextColor3 = Color.Orange, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 274), Size = UDim2.new(1, 0, 0, 22), Parent = detail})
		Kit.title({Text = "Schlüpft aus", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 300), Size = UDim2.new(1, 0, 0, 22), Parent = detail})
		local lines = sources(duckId)
		Kit.text({
			Text = #lines > 0 and table.concat(lines, "\n") or "Nur aus Love Eggs", TextSize = 14, TextColor3 = Color.Muted, TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(0, 324), Size = UDim2.new(1, 0, 1, -324), Parent = detail,
		})
	end

	local function build()
		built = true
		list:ClearAllChildren()
		Kit.list(list, false, 6)
		local data = Store.data
		for order, rarityName in ipairs(Rarities.Order) do
			local rarity = Rarities.get(rarityName)
			local ids = DuckData.Collection[rarityName] or {}
			if #ids == 0 then
				continue
			end
			Kit.title({Text = rarity.label, TextSize = 21, TextColor3 = rarity.dark, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = order * 2 - 1, Parent = list})
			local rows = math.ceil(#ids / 4)
			local section = Kit.frame({Size = UDim2.new(1, -10, 0, rows * 120), LayoutOrder = order * 2, Parent = list})
			Kit.grid(section, Vector2.new(130, 112), 8)
			for index, duckId in ipairs(ids) do
				local found = data.discovered[duckId]
				local card = Kit.new("TextButton", {
					Name = "Entry_" .. duckId, AutoButtonColor = false, BackgroundColor3 = found and Color.Card or Color3.fromRGB(226, 216, 200), Text = "", LayoutOrder = index, Parent = section,
				})
				Kit.corner(card, 12)
				Kit.stroke(card, found and rarity.color or Color.Line, 2.5)
				Kit.interactive(card)
				Kit.duckView(duckId, {Size = UDim2.new(1, -8, 0, 84), Position = UDim2.fromOffset(4, 2), silhouette = not found, Parent = card})
				Kit.title({
					Text = found and DuckData.get(duckId).name or "???", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
					Position = UDim2.fromOffset(4, 88), Size = UDim2.new(1, -8, 0, 20), Parent = card,
				})
				if found and found.shiny then
					Kit.new("TextLabel", {
						BackgroundTransparency = 1, Text = "✨", TextSize = 17, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 2), Size = UDim2.fromOffset(20, 20), ZIndex = 3, Parent = card,
					})
				end
				if DuckData.get(duckId).exclusive then
					local tag = Kit.new("TextLabel", {
						BackgroundColor3 = Color3.fromRGB(255, 196, 48), Text = "★", TextColor3 = Color3.fromRGB(110, 60, 0), TextSize = 14,
						Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(20, 20), ZIndex = 3, Parent = card,
					})
					Kit.round(tag)
				end
				card.Activated:Connect(function()
					showDetail(duckId)
				end)
			end
		end
	end

	local function refreshProgress()
		local found = 0
		for _ in pairs(Store.data.discovered) do
			found += 1
		end
		progressText.Text = found .. " / " .. #DuckData.List .. " entdeckt"
		progressBar.set(found / #DuckData.List)
	end

	panel.onOpen = function()
		if not built then
			build()
			showDetail(DuckData.List[1].id)
		end
		refreshProgress()
	end
	Store.on("discovered", function()
		built = false
		if Panels.isOpen("Collection") then
			build()
			refreshProgress()
		end
	end)
end

return CollectionPanel
