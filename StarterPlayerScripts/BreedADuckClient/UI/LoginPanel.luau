-- 7-Tage-Login (Fenster "Daily", oeffnet auch Postbote Paul): sieben Belohnungskarten.
-- Jeder Tag bringt die neue Belohnung (Gold, Ducklings, Pet Eggs, Sunny Duck) und
-- zusaetzlich die bisherigen Coins/Eier. Abholen und Serie laufen ueber den Server (ClaimDaily).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local ProgressData = require(Shared.ProgressData)
local EggData = require(Shared.EggData)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Rewards = require(Shared.Rewards)
local Localization = require(Shared.DisplayText)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local LoginPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb
local PINK = rgb(255, 112, 166)

local function bonusText(reward: any): string
	local parts = {}
	if reward.coins then
		table.insert(parts, "+" .. Format.short(reward.coins) .. " Coins")
	end
	if reward.egg then
		table.insert(parts, "+" .. (reward.amount or 1) .. "x " .. EggData.hatch(reward.egg).name)
	end
	return table.concat(parts, "\n")
end

function LoginPanel.init()
	local panel = Panels.create("Daily", "Tägliche Belohnung", PINK)
	local content = panel.content

	local streak = Kit.title({Text = "", TextSize = 22, FontFace = Theme.Font.Display, TextColor3 = rgb(200, 60, 120), Size = UDim2.new(1, 0, 0, 30), Parent = content})
	local welcome = Kit.text({
		Text = Localization.t("daily.welcome"),
		TextSize = 15, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 22), Parent = content,
	})
	local row = Kit.frame({Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 344), Parent = content})
	Kit.list(row, true, 10, Enum.HorizontalAlignment.Center)

	local cards = {}
	for day = 1, #ProgressData.Daily do
		local extra = ProgressData.DailyExtra[day] or {}
		local special = day == #ProgressData.Daily
		local card = Kit.new("Frame", {Name = "Day" .. day, BackgroundColor3 = UI.White, Size = UDim2.fromOffset(112, 340), LayoutOrder = day, ClipsDescendants = true, Parent = row})
		Kit.corner(card, 18)
		ShopKit.gradient(card, special and {rgb(255, 244, 180), rgb(255, 206, 80)} or {UI.White, rgb(255, 232, 242)}, 90)
		local stroke = Kit.stroke(card, special and rgb(230, 160, 20) or UI.Line, 2, 0)
		local ribbon = nil
		if special then
			ribbon = ShopKit.ribbon(card, Localization.t("daily.exclusive"), rgb(240, 60, 110))
		end
		local dayLabel = Kit.title({Text = Localization.t("daily.day", day), TextSize = 21, FontFace = Theme.Font.Display, TextColor3 = special and rgb(170, 90, 0) or rgb(200, 60, 120), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 26), Parent = card})
		local stage = Kit.frame({Position = UDim2.fromOffset(6, 38), Size = UDim2.new(1, -12, 0, 100), Parent = card})
		local view: GuiObject
		if extra.duck then
			view = Kit.duckView(extra.duck, {Parent = stage})
			ShopKit.spin(view :: ViewportFrame, 0.8)
		elseif extra.egg then
			view = Kit.eggView(EggData.hatch(extra.egg), {Parent = stage})
		elseif extra.ducklings then
			view = Kit.icon("ducklings", {Parent = stage})
		else
			view = Kit.icon("gold", {Parent = stage})
		end
		local main = Kit.title({
			Text = Rewards.text(extra, "\n"), TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(6, 144), Size = UDim2.new(1, -12, 0, 62), Parent = card,
		})
		local bonus = Kit.text({
			Text = "", TextSize = 12, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(6, 210), Size = UDim2.new(1, -12, 0, 64), Parent = card,
		})
		local state = Kit.title({Text = "", TextSize = 15, TextColor3 = UI.Success, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -10), Size = UDim2.new(1, -8, 0, 28), Parent = card})
		local check = Kit.new("Frame", {BackgroundColor3 = rgb(20, 20, 30), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = card})
		local pop = Kit.new("UIScale", {Parent = card})
		cards[day] = {card = card, stroke = stroke, view = view, main = main, bonus = bonus, state = state, dim = check, pop = pop, special = special, dayLabel = dayLabel, ribbon = ribbon}
	end

	local claim = Kit.button({
		Name = "Claim", Text = "Abholen", Color = PINK, TextSize = 24, Size = UDim2.fromOffset(380, 62), AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6), Parent = content,
		OnClick = function()
			Store.call("ClaimDaily")
		end,
	})

	local pulse = 0
	local function refresh()
		local data = Store.data
		local now = os.time()
		local available = Formulas.dailyAvailable(data, now)
		local current = Formulas.nextDailyIndex(data, now)
		local streakDays = data.daily.streak or 0
		welcome.Text = Localization.t("daily.welcome")
		streak.Text = available and Localization.t("daily.todayLine", current)
			or (streakDays == 1 and Localization.t("daily.streakOne") or Localization.t("daily.streakMany", streakDays))
		for day, entry in ipairs(cards) do
			-- graue Zusatz-Zeile (Coins/Eier) entfernt: auf den Karten steht nur die Tagesbelohnung
			entry.bonus.Text = ""
			local claimed = day < current or (day == current and not available)
			local today = day == current and available
			entry.dayLabel.Text = Localization.t("daily.day", day)
			if entry.ribbon then
				entry.ribbon.Text = Localization.t("daily.exclusive")
			end
			entry.state.Text = claimed and ("✓ " .. Localization.t("daily.claimed")) or (today and (Localization.t("daily.today") .. "!") or "")
			entry.state.TextColor3 = today and rgb(220, 50, 120) or UI.Success
			entry.dim.BackgroundTransparency = claimed and 0.55 or 1
			entry.stroke.Color = today and rgb(255, 70, 140) or (entry.special and rgb(230, 160, 20) or UI.Line)
			entry.stroke.Thickness = today and 4 or 2
			entry.pop.Scale = today and (1.03 + math.sin(pulse * 4) * 0.02) or 1
		end
		claim.setEnabled(available)
		if available then
			claim.setText(Localization.t("daily.claimDay", current))
		else
			claim.setText(Localization.t("daily.returnIn", ShopKit.time((Formulas.dailyDay(now) + 1) * 86400 - now)))
		end
	end

	panel.onOpen = refresh
	Localization.onChanged(function()
		if Panels.isOpen("Daily") then
			refresh()
		end
	end)
	Store.on("daily", function()
		if Panels.isOpen("Daily") then
			refresh()
		end
	end)
	RunService.Heartbeat:Connect(function(deltaTime: number)
		pulse += deltaTime
		if Panels.isOpen("Daily") then
			local data = Store.data
			local now = os.time()
			local current = Formulas.nextDailyIndex(data, now)
			local entry = cards[current]
			if entry and Formulas.dailyAvailable(data, now) then
				entry.pop.Scale = 1.03 + math.sin(pulse * 4) * 0.02
			end
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= 1 then
			elapsed = 0
			if Panels.isOpen("Daily") then
				refresh()
			end
		end
	end)
end

return LoginPanel
