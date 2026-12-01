local AvatarPortrait = require(game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("AvatarPortrait"))
-- Eigenes Leaderboard im Spiel-Design (ersetzt die Roblox-Spielerliste).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")





local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Format = require(Root.Shared.Format)
local Kit = require(script.Parent.Kit)

local Leaderboard = {}

local Theme = Kit.Theme
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local WIDTH = 270
local ROW_HEIGHT = 32
local MAX_ROWS = 10 -- die eigene Zeile wird immer gezeigt, auch ausserhalb der Top 10

-- Animation:

local TOP = 8
local SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)


---------------

local holder: Frame
local rowsFrame: Frame
local rows: {[Player]: any} = {}

local function statValue(player: Player, name: string): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return value and value:IsA("ValueBase") and (value :: any).Value or 0
end

local function createRow(player: Player): any
	local frame = Kit.new("Frame", {
		Name = "Row_" .. player.UserId, BackgroundColor3 = UI.White, BackgroundTransparency = 0.92,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT), Parent = rowsFrame,
	})
	Kit.corner(frame, 10)
	local stroke = Kit.stroke(frame, UI.Primary, 1.6, 1)

	local rank = Kit.title({
		Text = "", TextSize = 13, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(20, ROW_HEIGHT), Parent = frame,
	})
	local avatar = Kit.new("ImageLabel", {
		BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(24, 4), Size = UDim2.fromOffset(24, 24),
		Image = AvatarPortrait.image(player.UserId), Parent = frame,
	})
	AvatarPortrait.style(avatar, 1.5)
	local crown = Kit.icon("crown", {
		Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(-4, -8), ZIndex = 3, Parent = avatar,
	})
	crown.Visible = false

	local name = Kit.title({
		Text = player.DisplayName, TextSize = 14, TextColor3 = UI.White, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -54 - 136, 1, 0), Parent = frame,
	})
	local coins = Kit.title({
		Text = "0", TextSize = 14, TextColor3 = UI.Primary, TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -92, 0, 0), Size = UDim2.fromOffset(80, ROW_HEIGHT), Parent = frame,
	})
	local ducks = Kit.title({
		Text = "0", TextSize = 14, TextColor3 = UI.White, TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -26, 0, 0), Size = UDim2.fromOffset(44, ROW_HEIGHT), Parent = frame,
	})
	return {frame = frame, stroke = stroke, rank = rank, crown = crown, name = name, coins = coins, ducks = ducks}
end

local function update()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		table.insert(list, {player = player, coins = statValue(player, "Coins"), ducks = statValue(player, "Enten")})
	end
	table.sort(list, function(a, b)
		if a.coins ~= b.coins then
			return a.coins > b.coins
		end
		return a.player.DisplayName:lower() < b.player.DisplayName:lower()
	end)

	for player, row in pairs(rows) do
		if player.Parent ~= Players then
			row.frame:Destroy()
			rows[player] = nil
		end
	end

	for index, entry in ipairs(list) do
		local player = entry.player
		local row = rows[player]
		if not row then
			row = createRow(player)
			rows[player] = row
		end
		local mine = player == LocalPlayer
		row.frame.LayoutOrder = index
		row.frame.Visible = index <= MAX_ROWS or mine
		row.rank.Text = tostring(index)
		row.crown.Visible = index == 1
		row.name.Text = player.DisplayName
		row.coins.Text = Format.short(entry.coins)
		row.ducks.Text = Format.short(entry.ducks)
		row.stroke.Transparency = mine and 0.1 or 1
		row.frame.BackgroundTransparency = mine and 0.82 or 0.92
	end
end

function Leaderboard.init(hudGui: ScreenGui?)
	-- Roblox-Spielerliste ausschalten (kann beim Start kurz fehlschlagen, darum mehrere Versuche)
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false) then
				break
			end
			task.wait(1)
		end
	end)

	-- Eigenes ScreenGui mit hohem DisplayOrder: liegt über allen anderen HUDs
	local gui = Instance.new("ScreenGui")
	gui.Name = "LeaderboardGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

	local SHOWN_POS = UDim2.new(1, -12, 0, TOP)
	local function hiddenPos(): UDim2
		return UDim2.new(1, WIDTH * Kit.currentScale() + 24, 0, TOP)
	end

	holder = Kit.glass({
		Name = "Leaderboard", AnchorPoint = Vector2.new(1, 0),
		Position = hiddenPos(),
		Size = UDim2.fromOffset(WIDTH, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Parent = gui,
	}, 18)
	Kit.scaled(holder)
	Kit.pad(holder, 8, 8, 8, 8)
	Kit.list(holder, false, 6)

	-- Kopfzeile mit Symbolen für Coins und Enten
	local header = Kit.frame({Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 0, Parent = holder})
	Kit.title({
		Text = "Spieler", TextSize = 15, TextColor3 = UI.White,
		Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -140, 1, 0), Parent = header,
	})
	
	
	
	local function headerIcon(iconName: string, centerFromRight: number)
		local slot = Kit.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -centerFromRight, 0.5, 0),
			Size = UDim2.fromOffset(24, 24),
			Parent = header,
		})
		Kit.icon(iconName, {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			Parent = slot,
		})
	end
	headerIcon("coins", 92)
	headerIcon("duck", 26)
	
	
	
	
	
	

	rowsFrame = Kit.frame({Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = holder})
	Kit.list(rowsFrame, false, 4)

	-- Rein- und rausfahren: nur sichtbar, wenn der Spieler es will UND das restliche HUD sichtbar ist
	local wanted = true
	local function hudVisible(): boolean
		return hudGui == nil or (hudGui.Enabled and hudGui.Parent ~= nil)
	end
	local function apply(instant: boolean?)
		local visible = wanted and hudVisible()
		
		local goal = {Position = visible and SHOWN_POS or hiddenPos()}
		if instant then
			holder.Position = goal.Position
		else
			TweenService:Create(holder, SLIDE, goal):Play()
		end
	end
	
	
	
	-- Ein-/Ausklappen von aussen (Knopf im HUD, wichtig fuer Handys/Tablets ohne Tab-Taste)
	local changedEvent = Instance.new("BindableEvent")
	Leaderboard.changed = changedEvent.Event
	function Leaderboard.isShown(): boolean
		return wanted
	end
	function Leaderboard.setShown(value: boolean)
		if wanted ~= value then
			wanted = value
			apply()
			changedEvent:Fire(wanted)
		end
	end
	function Leaderboard.toggle()
		Leaderboard.setShown(not wanted)
	end
	-- Startzustand je Geraet: auf Handys eingeklappt (verdeckt sonst zu viel)
	do
		local ok, Responsive = pcall(require, script.Parent.Responsive)
		if ok and Responsive.profile().collapse.Leaderboard then
			wanted = false
		end
	end

	local function onResize()
		task.defer(apply, true)
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(onResize)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(onResize)

	-- Tab blendet das Leaderboard ein/aus (nur solange das HUD sichtbar ist)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Tab and hudVisible() then
			Leaderboard.toggle()
		end
	end)

	if hudGui then
		hudGui:GetPropertyChangedSignal("Enabled"):Connect(function()
			apply()
		end)
		hudGui:GetPropertyChangedSignal("Parent"):Connect(function()
			apply()
		end)
	end

	Players.PlayerAdded:Connect(update)
	Players.PlayerRemoving:Connect(function()
		task.defer(update)
	end)
	update()
	task.spawn(function()
		while true do
			task.wait(1)
			update()
		end
	end)

	-- Startzustand: bleibt draußen, bis das HUD sichtbar ist
	apply()
end

return Leaderboard