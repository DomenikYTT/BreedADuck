-- VIP-Menue (Gold, Violett, Schwarz): Krone, Preis 499 Robux, alle Vorteile, taegliches
-- VIP-Geschenk, Teleport in die VIP-Lounge und das VIP Egg. Kauf ueber den Gamepass "vip".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Shared = Root:WaitForChild("Shared")
local VipData = require(Shared.VipData)
local Formulas = require(Shared.Formulas)
local Rewards = require(Shared.Rewards)

local Systems = script.Parent.Parent.Systems
local Store = require(Systems.Store)
local Monetization = require(Systems.Monetization)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local ShopKit = require(script.Parent.ShopKit)

local VipPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local C = ShopKit.Colors
local rgb = ShopKit.rgb
local GOLD_LIGHT = rgb(255, 236, 150)

function VipPanel.init()
	local panel = Panels.create("Vip", "VIP", C.vip)
	local content = panel.content

	-- Dunkle Buehne ueber dem ganzen Inhalt
	local stage = Kit.new("Frame", {Name = "Stage", BackgroundColor3 = UI.White, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = content})
	Kit.corner(stage, 18)
	ShopKit.gradient(stage, {rgb(52, 24, 98), C.vipBlack, rgb(28, 14, 50)}, 125)
	Kit.stroke(stage, C.vip, 2.5, 0.1)
	ShopKit.sparkles(stage, {C.vip, GOLD_LIGHT, rgb(190, 150, 255)}, 26)

	-- Linke Spalte: Krone, Titel, Preis und Kauf
	local left = Kit.frame({Name = "Hero", Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(300, 478), Parent = stage})
	local glow = Kit.new("Frame", {BackgroundColor3 = C.vip, BackgroundTransparency = 0.82, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.fromOffset(200, 200), Parent = left})
	Kit.round(glow)
	local crown = Kit.icon("crown", {Size = UDim2.fromOffset(230, 230), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 108), Parent = left})
	ShopKit.spin(crown, 0.8)
	local title = Kit.title({
		Text = "VIP", TextSize = 78, FontFace = Theme.Font.Display, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 80), Parent = left,
	})
	Kit.stroke(title, rgb(110, 60, 0), 3, 0)
	ShopKit.shimmer(ShopKit.gradient(title, {GOLD_LIGHT, C.vip, rgb(255, 252, 230), C.vip, GOLD_LIGHT}, 0), 0.45)
	local status = Kit.title({
		Text = "", TextSize = 19, TextColor3 = rgb(230, 220, 250), TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 292), Size = UDim2.new(1, 0, 0, 24), Parent = left,
	})
	local priceRow = Kit.frame({Position = UDim2.fromOffset(0, 320), Size = UDim2.new(1, 0, 0, 52), Parent = left})
	Kit.list(priceRow, true, 10, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	ShopKit.currencyIcon("robux", 44, {LayoutOrder = 1, Parent = priceRow})
	local price = Kit.title({
		Text = "499 Robux", TextSize = 40, FontFace = Theme.Font.Display, TextColor3 = GOLD_LIGHT,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 52), LayoutOrder = 2, Parent = priceRow,
	})
	Kit.stroke(price, rgb(90, 40, 0), 2.5, 0.1)
	local once = Kit.text({
		Text = "Einmaliger Kauf – bleibt für immer freigeschaltet.", TextSize = 14, TextColor3 = rgb(210, 196, 236),
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 372), Size = UDim2.new(1, 0, 0, 20), Parent = left,
	})
	local buy = Kit.button({
		Name = "BuyVip", Text = "VIP kaufen", Color = C.vip, TextSize = 24, Size = UDim2.new(1, -20, 0, 66), Position = UDim2.fromOffset(10, 404), Parent = left,
		OnClick = function()
			Monetization.buyPass("vip")
		end,
	})
	ShopKit.bob(buy.Instance, 0.025, 3)

	-- VIP-Aktionen (nur fuer VIPs sichtbar, ersetzen Preis und Kaufknopf)
	local actions = Kit.frame({Name = "VipActions", Position = UDim2.fromOffset(10, 318), Size = UDim2.new(1, -20, 0, 156), Visible = false, Parent = left})
	Kit.list(actions, false, 6)
	local dailyButton = Kit.button({
		Name = "VipDaily", Text = "Tägliches VIP-Geschenk", Color = C.vip, TextSize = 19, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = 1, Parent = actions,
		OnClick = function()
			Store.call("ClaimVipDaily")
		end,
	})
	Kit.button({
		Name = "VipLounge", Text = "Zur VIP-Lounge", Color = C.vipViolet, TextSize = 18, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 2, Parent = actions,
		OnClick = function()
			Panels.close()
			Store.call("VipTeleport")
		end,
	})
	Kit.button({
		Name = "VipEgg", Text = "VIP Egg ansehen", Color = rgb(70, 40, 120), TextSize = 18, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 3, Parent = actions,
		OnClick = function()
			Panels.open("EggShop", {tab = "pet", egg = "pet_vip"})
		end,
	})

	-- Rechte Spalte: Vorteile und Geschenke
	local right = Kit.frame({Name = "Perks", Position = UDim2.fromOffset(322, 12), Size = UDim2.new(1, -334, 1, -24), Parent = stage})
	Kit.title({Text = "Deine VIP-Vorteile", TextSize = 26, FontFace = Theme.Font.Display, TextColor3 = GOLD_LIGHT, Size = UDim2.new(1, 0, 0, 34), Parent = right})
	local grid = Kit.frame({Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 312), Parent = right})
	Kit.grid(grid, Vector2.new(166, 98), 8)
	local checks = {}
	for order, perk in ipairs(VipData.Perks) do
		local card = Kit.new("Frame", {Name = "Perk" .. order, BackgroundColor3 = rgb(62, 34, 108), BackgroundTransparency = 0.1, LayoutOrder = order, Parent = grid})
		Kit.corner(card, 14)
		Kit.stroke(card, C.vip, 1.5, 0.45)
		local iconHolder = Kit.new("Frame", {BackgroundColor3 = rgb(30, 16, 54), Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(44, 44), Parent = card})
		Kit.corner(iconHolder, 12)
		Kit.icon(perk.icon, {Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -4), Parent = iconHolder})
		Kit.title({Text = perk.title, TextSize = 14, TextColor3 = GOLD_LIGHT, TextWrapped = true, Position = UDim2.fromOffset(56, 4), Size = UDim2.new(1, -60, 0, 36), Parent = card})
		Kit.text({Text = perk.desc, TextSize = 12, TextColor3 = rgb(214, 204, 236), TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 0, 42), Parent = card})
		local check = Kit.new("TextLabel", {
			BackgroundColor3 = UI.Success, Text = "✓", FontFace = Theme.Font.Display, TextSize = 14, TextColor3 = UI.White,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(20, 20), Visible = false, Parent = card,
		})
		Kit.round(check)
		table.insert(checks, check)
	end

	-- Geschenke-Zeile: taegliches Geschenk und Willkommensgeschenk
	local gifts = Kit.new("Frame", {BackgroundColor3 = rgb(44, 22, 80), Position = UDim2.fromOffset(0, 362), Size = UDim2.new(1, 0, 0, 104), Parent = right})
	Kit.corner(gifts, 16)
	Kit.stroke(gifts, C.vip, 1.5, 0.3)
	Kit.title({Text = "Täglich:", TextSize = 15, TextColor3 = GOLD_LIGHT, Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(110, 22), Parent = gifts})
	ShopKit.rewardChips(gifts, VipData.Daily, {Height = 30, TextSize = 14, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 30)})
	Kit.title({Text = "Willkommen:", TextSize = 15, TextColor3 = GOLD_LIGHT, Position = UDim2.fromOffset(12, 62), Size = UDim2.fromOffset(110, 20), Parent = gifts})
	Kit.text({Text = Rewards.text(VipData.Welcome, "  ·  "), TextSize = 13, TextColor3 = UI.White, Position = UDim2.fromOffset(118, 62), Size = UDim2.new(1, -128, 0, 36), Parent = gifts})

	local function refresh()
		local data = Store.data
		local vip = Formulas.isVip(data)
		priceRow.Visible = not vip
		once.Visible = not vip
		buy.Instance.Visible = not vip
		actions.Visible = vip
		for _, check in ipairs(checks) do
			check.Visible = vip
		end
		if vip then
			status.Text = "Du bist VIP – danke!"
			local today = Formulas.dailyDay(os.time())
			local claimed = (data.vip.lastDaily or 0) >= today
			dailyButton.setEnabled(not claimed)
			dailyButton.setText(claimed and ("Neues Geschenk in " .. ShopKit.time((today + 1) * 86400 - os.time())) or "Tägliches VIP-Geschenk abholen")
		else
			status.Text = "Werde VIP und hol dir alles!"
			price.Text = Monetization.price("vip") .. " Robux"
			buy.setText(Monetization.available("vip") and ("VIP kaufen  " .. Monetization.priceText("vip")) or "Bald verfügbar")
		end
	end

	panel.onOpen = refresh
	Store.on("*", function()
		if Panels.isOpen("Vip") then
			refresh()
		end
	end)
	Monetization.onPrice(function()
		if Panels.isOpen("Vip") then
			refresh()
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= 1 then
			elapsed = 0
			if Panels.isOpen("Vip") then
				refresh()
			end
		end
	end)
	-- Krone pulsiert sanft
	task.spawn(function()
		while glow.Parent do
			local t = os.clock()
			glow.Size = UDim2.fromOffset(190 + math.sin(t * 2) * 18, 190 + math.sin(t * 2) * 18)
			glow.BackgroundTransparency = 0.8 + math.sin(t * 2) * 0.06
			RunService.RenderStepped:Wait()
		end
	end)
end

return VipPanel
