-- Taegliche Quests (Gruen und Gelb): vier Aufgaben pro Tag mit Fortschritt, Belohnung und
-- Abholen-Knopf, dazu ein Tages-Bonus. Neue Quests jeden Tag um 00:00 UTC (Countdown).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local QuestData = require(Shared.QuestData)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local QuestPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb

function QuestPanel.init()
	local panel = Panels.create("Quests", "Tägliche Quests", C.quest)
	local content = panel.content

	local header = Kit.frame({Size = UDim2.new(1, 0, 0, 44), Parent = content})
	local summary = Kit.title({Text = "", TextSize = 22, FontFace = Theme.Font.Display, TextColor3 = rgb(40, 130, 60), Size = UDim2.new(0.5, 0, 1, 0), Parent = header})
	local reset = Kit.title({
		Text = "", TextSize = 16, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = header,
	})
	local list = Kit.frame({Name = "List", Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 340), Parent = content})
	Kit.list(list, false, 8)
	local bonus = Kit.new("Frame", {Name = "Bonus", BackgroundColor3 = UI.White, Position = UDim2.fromOffset(0, 398), Size = UDim2.new(1, 0, 0, 90), Parent = content})
	Kit.corner(bonus, 18)
	ShopKit.gradient(bonus, {rgb(255, 240, 150), C.questYellow, rgb(255, 190, 40)}, 90)
	Kit.stroke(bonus, rgb(220, 150, 20), 2.5, 0)
	Kit.icon("gift", {Size = UDim2.fromOffset(78, 78), Position = UDim2.fromOffset(8, 6), Parent = bonus})
	local bonusTitle = Kit.title({Text = "Tages-Bonus: alle Quests geschafft", TextSize = 20, Position = UDim2.fromOffset(94, 8), Size = UDim2.new(1, -300, 0, 26), Parent = bonus})
	ShopKit.rewardChips(bonus, QuestData.Bonus, {Height = 34, TextSize = 15, Position = UDim2.fromOffset(94, 42), Size = UDim2.new(1, -300, 0, 34)})
	local bonusButton = Kit.button({
		Name = "ClaimBonus", Text = "Abholen", Color = C.quest, TextSize = 20, Size = UDim2.fromOffset(190, 60),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Parent = bonus,
		OnClick = function()
			Store.call("ClaimQuestBonus")
		end,
	})

	local rows = {}
	local builtDay: number? = nil

	local function build()
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		rows = {}
		local quests = Store.data.quests
		builtDay = quests and quests.day
		for index, quest in ipairs(quests and quests.list or {}) do
			local def = QuestData.get(quest.kind)
			local row = Kit.card({Name = "Quest" .. index, Size = UDim2.new(1, 0, 0, 78), LayoutOrder = index, Parent = list}, 18)
			ShopKit.gradient(row, {UI.White, rgb(236, 250, 226)}, 90)
			local tile = Kit.new("Frame", {BackgroundColor3 = UI.White, Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(64, 64), Parent = row})
			Kit.corner(tile, 14)
			ShopKit.gradient(tile, {rgb(170, 236, 150), C.quest}, 90)
			Kit.icon(def and def.icon or "quest", {Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -4), Parent = tile})
			Kit.title({Text = QuestData.text(quest), TextSize = 19, Position = UDim2.fromOffset(84, 6), Size = UDim2.new(1, -520, 0, 26), Parent = row})
			local bar = Kit.bar({Size = UDim2.new(1, -620, 0, 14), Position = UDim2.fromOffset(84, 40), Color = C.questYellow, Parent = row})
			local count = Kit.title({Text = "", TextSize = 15, TextColor3 = UI.InkSoft, Position = UDim2.new(1, -530, 0, 34), Size = UDim2.fromOffset(90, 26), TextXAlignment = Enum.TextXAlignment.Right, Parent = row})
			ShopKit.rewardChips(row, quest.reward, {Height = 32, TextSize = 14, Position = UDim2.new(1, -428, 0.5, -16), Size = UDim2.fromOffset(250, 32)})
			local button = Kit.button({
				Name = "Claim" .. index, Text = "Abholen", Color = C.questYellow, TextSize = 18, Size = UDim2.fromOffset(160, 54),
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = row,
				OnClick = function()
					Store.call("ClaimQuest", index)
				end,
			})
			rows[index] = {bar = bar, count = count, button = button, card = row}
		end
	end

	local function refresh()
		local data = Store.data
		local quests = data.quests
		if not quests then
			return
		end
		if builtDay ~= quests.day or #rows ~= #quests.list then
			build()
		end
		local done, claimedAll = 0, #quests.list > 0
		for index, quest in ipairs(quests.list) do
			local row = rows[index]
			if row then
				local finished = quest.progress >= quest.goal
				row.bar.set(quest.progress / quest.goal)
				row.count.Text = Format.commas(quest.progress) .. " / " .. Format.commas(quest.goal)
				if quest.claimed then
					row.button.setText("✓ Abgeholt")
					row.button.setColor(rgb(150, 210, 150))
				elseif finished then
					row.button.setText("Abholen!")
					row.button.setColor(C.questYellow)
					row.button.setEnabled(true)
				else
					row.button.setText("Läuft …")
					row.button.setEnabled(false)
				end
				if finished then
					done += 1
				end
			end
			claimedAll = claimedAll and quest.claimed
		end
		summary.Text = done .. " / " .. #quests.list .. " Quests geschafft"
		local now = os.time()
		reset.Text = "Neue Quests in " .. ShopKit.time((Formulas.dailyDay(now) + 1) * 86400 - now)
		if quests.bonus then
			bonusButton.setText("✓ Abgeholt")
			bonusButton.setColor(rgb(150, 210, 150))
		else
			bonusButton.setText(claimedAll and "Abholen!" or "Noch offen")
			bonusButton.setColor(C.quest)
			bonusButton.setEnabled(claimedAll)
		end
		bonusTitle.Text = Formulas.hasPass(data, "autocollect") and "Tages-Bonus (AutoCollect holt Quests für dich ab)" or "Tages-Bonus: alle Quests geschafft"
	end

	panel.onOpen = function()
		build()
		refresh()
	end
	Store.on("quests", function()
		if Panels.isOpen("Quests") then
			refresh()
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= 1 then
			elapsed = 0
			if Panels.isOpen("Quests") then
				refresh()
			end
		end
	end)
end

return QuestPanel
