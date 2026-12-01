-- Upgrade Shop: alle globalen Verbesserungen plus die Grundstueck-Erweiterung.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Config = require(Root.Shared.Config)
local UpgradeData = require(Root.Shared.UpgradeData)
local Formulas = require(Root.Shared.Formulas)
local Format = require(Root.Shared.Format)

local Store = require(script.Parent.Parent.Systems.Store)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)

local UpgradePanel = {}

local Color = Kit.Color

local function makeRow(parent: Instance, order: number, icon: string, name: string, description: string, onBuy: () -> ()): any
	local row = Kit.card({Name = "Row", Size = UDim2.new(1, -10, 0, 84), LayoutOrder = order, Parent = parent})
	local badge = Kit.new("Frame", {
		BackgroundColor3 = Color.CardAlt, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(64, 64), Parent = row,
	})
	Kit.corner(badge, 14)
	Kit.icon(icon, {Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -4), Parent = badge})
	Kit.title({Text = name, TextSize = 21, Position = UDim2.fromOffset(86, 6), Size = UDim2.new(1, -300, 0, 26), Parent = row})
	Kit.text({Text = description, TextSize = 14, TextColor3 = Color.Muted, Position = UDim2.fromOffset(86, 31), Size = UDim2.new(1, -300, 0, 20), Parent = row})
	local bar = Kit.bar({Size = UDim2.new(1, -394, 0, 10), Position = UDim2.fromOffset(86, 60), Color = Color.Teal, Parent = row})
	local levelText = Kit.title({
		Text = "", TextSize = 16, TextColor3 = Color.Muted, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -214, 0, 53), Size = UDim2.fromOffset(84, 22),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = row,
	})
	local button = Kit.button({
		Name = "Buy", Text = "", Color = Color.Yellow, TextSize = 19, Size = UDim2.fromOffset(180, 54),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Parent = row,
		OnClick = onBuy,
	})
	return {bar = bar, levelText = levelText, button = button}
end

function UpgradePanel.init()
	local panel = Panels.create("UpgradeShop", "Werkstatt", Color.Teal)
	local list = Kit.new("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 7, ScrollBarImageColor3 = Color.Muted, Parent = panel.content,
	})
	Kit.pad(list, 3, 0, 3, 3)
	Kit.list(list, false, 8)

	local rows = {}
	local plotRow = makeRow(list, 0, "tree", "Mehr Platz auf dem Grundstück", "Größerer Hof: mehr Enten, mehr Brutplätze, neue Eier.", function()
		Store.call("UpgradePlot")
	end)
	for order, upgrade in ipairs(UpgradeData.List) do
		rows[upgrade.id] = makeRow(list, order, upgrade.icon3d or "star", upgrade.name, upgrade.desc, function()
			Store.call("BuyUpgrade", upgrade.id)
		end)
	end

	local function refresh()
		local data = Store.data
		for _, upgrade in ipairs(UpgradeData.List) do
			local row = rows[upgrade.id]
			local level = Formulas.level(data, upgrade.id)
			row.bar.set(level / upgrade.max)
			row.levelText.Text = level .. " / " .. upgrade.max
			if level >= upgrade.max then
				row.button.setText("MAX")
				row.button.setEnabled(false)
			else
				local cost = Formulas.upgradeCost(upgrade.id, level)
				row.button.setText(Format.short(cost) .. " Coins")
				row.button.setEnabled(data.coins >= cost)
			end
		end
		local levels = #Config.PlotLevels
		plotRow.bar.set(data.plotLevel / levels)
		plotRow.levelText.Text = data.plotLevel .. " / " .. levels
		local nextLevel = Config.PlotLevels[data.plotLevel + 1]
		if nextLevel then
			plotRow.button.setText(Format.short(nextLevel.price) .. " Coins")
			plotRow.button.setEnabled(data.coins >= nextLevel.price)
		else
			plotRow.button.setText("MAX")
			plotRow.button.setEnabled(false)
		end
	end

	panel.onOpen = refresh
	Store.on("*", function()
		if Panels.isOpen("UpgradeShop") then
			refresh()
		end
	end)
end

return UpgradePanel
