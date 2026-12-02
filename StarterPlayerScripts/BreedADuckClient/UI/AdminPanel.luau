local AvatarPortrait = require(game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("AvatarPortrait"))
-- Admin-Panel (nur fuer Admins sichtbar): links das Ziel waehlen (Global, Server oder ein einzelner Spieler),
-- rechts oben Tabs: Waehrung, Items, Paid, Inventar, Titel, Moderation, Steuern, Abuse.
-- Der Server prueft jede Aktion selbst (AdminService) - dieses Panel ist nur die Fernbedienung.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local Remotes = Root:WaitForChild("Remotes")
local EggData = require(Root.Shared.EggData)
local DuckData = require(Root.Shared.DuckData)
local Rarities = require(Root.Shared.Rarities)
local EventData = require(Root.Shared.EventData)
local Format = require(Root.Shared.Format)
local MonetizationData = require(Root.Shared.MonetizationData)
local TitleData = require(Root.Shared.TitleData)
local DecorData = require(Root.Shared.DecorData)
local PetData = require(Root.Shared.PetData)
local PetEggData = require(Root.Shared.PetEggData)

local Localization = require(Root.Shared:WaitForChild("DisplayText"))
local MutationData = require(Root.Shared:WaitForChild("MutationData"))

local Sfx = require(script.Parent.Parent.Systems.Sfx)
local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local Hud = require(script.Parent.Hud)
local ShopKit = require(script.Parent.ShopKit)
local TitlePanel = require(script.Parent.TitlePanel)
local EventChips = require(script.Parent.EventChips)

local AdminPanel = {}

local Theme = Kit.Theme
local UI = Theme.UI
local Color = Kit.Color
local LocalPlayer = Players.LocalPlayer

local ADMIN_COLOR = Color3.fromRGB(58, 54, 88)
local GOLD = UI.Primary
local SLATE = Color3.fromRGB(120, 132, 160)
local PAGE_POS = UDim2.fromOffset(244, 54)
local PAGE_SIZE = UDim2.fromOffset(604, 436)
local SUFFIX = {k = 1e3, m = 1e6, b = 1e9, t = 1e12, q = 1e15}
local EVENT_LABELS = {starfall = "Sterne", goldrush = "Goldrausch", luckymoon = "Glücksmond", turbohatch = "Turbo-Brut", candy = "Candy"}

-- state.target: "me" | "all" (= dieser Server) | "global" (= alle Server) | UserId eines Spielers
local state = {
	target = "me" :: any,
	players = {} :: {any},
	moderation = {} :: {any},
	event = nil :: string?,
	allFlags = {fly = false, noclip = false, freeze = false},
	inspect = nil :: any,
	perms = {} :: {[string]: boolean},
	manualId = nil :: any,
	permsInfo = nil :: any,
	priority = 0,
}
local listeners: {() -> ()} = {}




local inspectListeners: {() -> ()} = {}

local isOfflineTarget: () -> boolean = function(): boolean
	return false
end


local refreshPerms: (boolean?) -> () = function() end

local OFFLINE_NOTICE = {
	coins = true, currency = true, egg = true, duck = true, pet = true, setEgg = true,
	setDecor = true, pass = true, unlock = true, title = true, equipTitle = true, 
	removeDuck = true, reset = true,
}



local remote: RemoteFunction? = nil
-- Wird in build() gesetzt, damit auch dynamisch erzeugte Inventar-Knoepfe aktualisiert werden.
local applyPermissionVisibility: (() -> ())? = nil

local function hasPermission(permission: string): boolean
	return state.perms[permission] == true
end

local function hasAnyPermission(permissions: {string}): boolean
	for _, permission in ipairs(permissions) do
		if hasPermission(permission) then
			return true
		end
	end
	return false
end

-- Clientseitige Vorpruefung fuer die Zielauswahl. Der Server prueft dieselbe
-- Hierarchie unabhaengig und bleibt immer die entscheidende Instanz.
local function canModerateTargetInfo(info: any, action: string?): boolean
	if not info then
		return true -- Offline-/manuelle Ziele werden abschliessend serverseitig geprueft.
	end
	if info.userId == LocalPlayer.UserId or info.protected == true then
		return false
	end

	local targetPriority = tonumber(info.priority) or 0
	if (tonumber(state.priority) or 0) > targetPriority then
		return true
	end

	if action == "kick" then
		return hasPermission("moderation.kick.bypass")
	elseif action == "ban" then
		return hasPermission("moderation.ban.bypass")
	end
	return false
end

-- Server-Aufruf: Meldung als Toast, Erfolg mit Klang (sound = false: der Empfaenger-Effekt klingt schon)
local function call(command: string, args: any?, options: any?): any
	local opts = options or {}


	if not opts.quiet and OFFLINE_NOTICE[command] and isOfflineTarget() then
		Hud.notify("Spieler ist nicht auf diesem Server - wird bearbeitet (kann bis zu 25 sekunden dauern.)", "info")
	end


	remote = remote or Remotes:WaitForChild("Admin", 10) :: RemoteFunction?
	if not remote then
		return nil
	end
	local ok, response = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(command, args or {})
	end)
	if not ok or type(response) ~= "table" then
		if not opts.quiet then
			Hud.notify("Admin-Befehl fehlgeschlagen.", "error")
		end
		return nil
	end
	if not opts.quiet then
		if response.message then
			Hud.notify(response.message, response.ok and "success" or "error")
		end
		if response.ok and opts.sound ~= false then
			Sfx.ui(opts.sound or "upgrade")
		end
	end
	return response
end

-- Gruppen-Ziele: "all" = dieser Server, "global" = alle Server
local function isGroup(): boolean
	return state.target == "all" or state.target == "global"
end

local function isGlobal(): boolean
	return state.target == "global"
end


local function isPlayer(): boolean
	local target = state.target

	if target == "all" or target == "global" then
		return false
	end
	return true
end


-- Befehl an das gewaehlte Ziel: im Global-Modus wandert er per globalGrant zu allen Servern,
-- sonst geht er normal an den Server (Einzelspieler, "me" oder "all").
local function act(command: string, args: any?, options: any?): any
	if state.target == "global" then
		local copy = table.clone(args or {})
		copy.target = nil
		return call("globalGrant", {command = command, args = copy}, options)
	end
	return call(command, args, options)
end

local function notifyListeners()
	for _, callback in ipairs(listeners) do
		task.spawn(callback)
	end
end

local function infoFor(userId: number): any
	for _, entry in ipairs(state.players) do
		if entry.userId == userId then
			return entry
		end
	end
	return nil
end

local function targetArg(): any
	if state.target == "me" then
		return LocalPlayer.UserId
	end
	if state.target == "global" then
		return "all"
	end
	return state.target
end

isOfflineTarget = function(): boolean
	local target = state.target
	return type(target) == "number" and target ~= LocalPlayer.UserId and infoFor(target) == nil
end

local function targetInfo(): any
	if isGroup() then
		return nil
	end
	local id = state.target == "me" and LocalPlayer.UserId or state.target
	local info = infoFor(id)
	if info then
		return info
	end
	-- Offline-Spieler: Waehrungen und Name kommen aus dem gelesenen Spielstand
	local seen = state.inspect
	if seen and seen.userId == id then
		return seen
	end
	return nil
end

local function targetName(): string
	if state.target == "global" then
		return "Alle Server"
	end
	if state.target == "all" then
		return "Alle Spieler (Server)"
	end
	local info = targetInfo()
	if state.target == "me" then
		return "Du" .. (info and (" (" .. info.display .. ")") or "")
	end
	return info and info.display or "?"
end

local refreshing = false
local function refreshInfo()
	if refreshing then
		return
	end
	refreshing = true
	local response = call("info", nil, {quiet = true})
	refreshing = false
	if response and response.ok then
		state.players = response.players or {}
		state.event = response.event
		state.moderation = response.moderation or {}
		state.priority = tonumber(response.priority) or 0
		-- AdminService.commands.info liefert diese Map bereits aus RankData.AllPermissions.
		state.perms = type(response.perms) == "table" and response.perms or {}
		if applyPermissionVisibility then
			applyPermissionVisibility()
		end
		if not isGroup() and state.target ~= "me" and state.target ~= state.manualId and not infoFor(state.target) then
			state.target = "me"
		end
		notifyListeners()
	end
end

-- "1M", "2,5B", "1.000.000" -> Zahl
local function parseAmount(text: string): number?
	local cleaned = (text:lower():gsub("%s", ""))
	local digits, suffix = cleaned:match("^([%d%.,]+)(%a?)$")
	if not digits then
		return nil
	end
	local multiplier = 1
	if suffix ~= "" then
		multiplier = SUFFIX[suffix]
		if not multiplier then
			return nil
		end
		digits = (digits:gsub(",", "."))
	else
		digits = (digits:gsub("[%.,]", ""))
	end
	local value = tonumber(digits)
	if not value then
		return nil
	end
	return math.floor(value * multiplier + 0.5)
end

-- Bausteine ---------------------------------------------------------------------------------
local function section(parent: Instance, order: number, title: string, height: number, subtitle: string?, titleColor: Color3?): Frame
	local card = Kit.card({Size = UDim2.new(1, -4, 0, height), LayoutOrder = order, Parent = parent}, 16)
	Kit.title({Text = title, TextSize = 18, TextColor3 = titleColor or UI.Ink, Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 24), Parent = card})
	if subtitle then
		Kit.text({
			Text = subtitle, TextSize = 12, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 13), Size = UDim2.new(0.6, 0, 0, 18), Parent = card,
		})
	end
	return card
end

local function scrollPage(content: Instance, name: string): ScrollingFrame
	local page = Kit.new("ScrollingFrame", {
		Name = name, BackgroundTransparency = 1, Position = PAGE_POS, Size = PAGE_SIZE, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = UI.InkSoft,
		Visible = false, Parent = content,
	})
	Kit.pad(page, 0, 8, 8, 0)
	Kit.list(page, false, 12)
	return page
end

-- Kleiner Ein/Aus-Knopf (Pille)
local function pill(parent: Instance, text: string, color: Color3, size: UDim2, initial: boolean): any
	local on = initial
	local button = Kit.new("TextButton", {AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Sunk, Size = size, Parent = parent})
	Kit.corner(button, 12)
	local label = Kit.title({Text = text, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = button})
	local stroke = Kit.stroke(label, Theme.darken(color, 0.45), 1.4, 0.3)
	local function paint()
		TweenService:Create(button, Theme.Motion.Hover, {BackgroundColor3 = on and color or UI.Sunk}):Play()
		label.TextColor3 = on and UI.White or UI.InkSoft
		stroke.Enabled = on
	end
	Kit.interactive(button, 1.04, {click = false})
	button.Activated:Connect(function()
		on = not on
		Sfx.ui("toggle", on)
		paint()
	end)
	paint()
	return {
		get = function(): boolean
			return on
		end,
	}
end

-- Zielauswahl (links): Global, Server, dann alle Spieler dieses Servers ------------------------
local function buildTargets(content: Frame, pal: any)
	local card = Kit.card({Name = "Targets", Size = UDim2.fromOffset(232, 490), Parent = content}, 18)
	Kit.title({Text = "Ziel", TextSize = 19, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 24), Parent = card})
	Kit.text({Text = "Wen treffen die Befehle?", TextSize = 12, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(14, 31), Size = UDim2.new(1, -28, 0, 16), Parent = card})
	local search=Kit.new("TextBox",{Name="PlayerSearch",Text="",PlaceholderText="Name oder User-ID",ClearTextOnFocus=false,
		FontFace=Theme.Font.Bold,TextSize=14,TextColor3=UI.Ink,BackgroundColor3=UI.Sunk,Position=UDim2.fromOffset(10,52),
		Size=UDim2.new(1,-20,0,32),Parent=card})
	Kit.corner(search,8)
	local list = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 90), Size = UDim2.new(1, -12, 1, -96),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
		ScrollBarImageColor3 = UI.InkSoft, Parent = card,
	})
	Kit.pad(list, 2, 6, 6, 2)
	Kit.list(list, false, 6)
	local entries: {[any]: any} = {}
	local shown = ""

	-- User-ID aus dem Suchfeld (nur mit Recht target.user) oder die zuletzt gewaehlte ID.
	-- Nil, wenn der Spieler ohnehin auf diesem Server ist.
	local function manualTarget(): number?
		if not hasPermission("target.user") then
			return nil
		end
		local typed = search.Text:match("^%s*(%d+)%s*$")
		local typedId = typed and #typed >= 5 and tonumber(typed) or nil
		local id = typedId or state.manualId
		if not id or id == LocalPlayer.UserId or infoFor(id) then
			return nil
		end
		return id
	end

	local function entry(order: number, key: any, userId: number?)
		local button = Kit.new("TextButton", {
			Name = "Target_" .. tostring(key), AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Card,
			Size = UDim2.new(1, 0, 0, 56), LayoutOrder = order, Parent = list,
		})
		Kit.corner(button, 12)
		local stroke = Kit.stroke(button, UI.Line, 2)
		local avatar = Kit.new("ImageLabel", {
			BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(40, 40),
			Image = AvatarPortrait.image(userId),
			Parent = button,
		})
		AvatarPortrait.style(avatar, 2)
		if key == "all" or key == "global" then
			Kit.icon("star", {Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -4), Parent = avatar})
		end
		local title = Kit.title({
			Text = "", TextSize = 15, Position = UDim2.fromOffset(56, 8), Size = UDim2.new(1, -80, 0, 20),
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = button,
		})
		local sub = Kit.text({
			Text = "", TextSize = 12, TextColor3 = UI.InkSoft, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(56, 28), Size = UDim2.new(1, -62, 0, 18), Parent = button,
		})
		local crown = Kit.icon("crown", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(22, 22), Parent = button})
		crown.Visible = false
		Kit.interactive(button, 1.02)
		button.Activated:Connect(function()
			state.target = key
			-- Spieler, der nicht auf diesem Server ist: ID merken, damit die Auswahl bleibt
			if type(key) == "number" and key ~= LocalPlayer.UserId and not infoFor(key) then
				state.manualId = key
			end
			notifyListeners()
		end)
		entries[key] = {button = button, stroke = stroke, title = title, sub = sub, crown = crown}
	end

	local function sync()
		local others = {}
		local total = 0
		for _, info in ipairs(state.players) do
			total += info.coins
			if info.userId ~= LocalPlayer.UserId then
				table.insert(others, info)
			end
		end
		table.sort(others, function(a: any, b: any): boolean
			return a.display:lower() < b.display:lower()
		end)
		local manualId = manualTarget()
		local keys = {"global", "all", "me"}
		if manualId then
			table.insert(keys, "u" .. manualId)
		end
		for _, info in ipairs(others) do
			table.insert(keys, tostring(info.userId))
		end
		local signature = table.concat(keys, ",")
		if signature ~= shown then
			shown = signature
			for _, old in pairs(entries) do
				old.button:Destroy()
			end
			table.clear(entries)
			entry(1, "global", nil)
			entry(2, "all", nil)
			entry(3, "me", LocalPlayer.UserId)
			if manualId then
				entry(4, manualId, manualId)
			end
			for index, info in ipairs(others) do
				entry(index + 4, info.userId, info.userId)
			end
		end
		local me = infoFor(LocalPlayer.UserId)
		for key, item in pairs(entries) do
			local query=search.Text:lower()
			local special = key == "global" or key == "all"
			local isManual = type(key) == "number" and key == manualId
			local candidate=if key=="me" then me elseif not special and not isManual then infoFor(key) else nil
			item.button.Visible=special or isManual or query=="" or (candidate~=nil and (candidate.name:lower():find(query,1,true)~=nil or candidate.display:lower():find(query,1,true)~=nil or tostring(candidate.userId):find(query,1,true)~=nil))
			local selected = state.target == key
			item.stroke.Color = selected and GOLD or UI.Line
			item.stroke.Thickness = selected and 3 or 2
			item.button.BackgroundColor3 = selected and pal.tint or UI.Card
			if key == "global" then
				item.title.Text = "Global"
				item.sub.Text = "alle Server · nur Online-Spieler"
			elseif key == "all" then
				item.title.Text = "Server"
				item.sub.Text = #state.players .. " online · " .. Format.short(total) .. " Coins"
			elseif key == "me" then
				item.title.Text = "Ich" .. (me and (" · " .. me.display) or "")
				item.sub.Text = me and (Format.short(me.coins) .. " Coins · " .. me.ducks .. " Enten") or "…"
				item.crown.Visible = true
			else
				local info = infoFor(key)
				if info then
					item.title.Text = info.display
					item.sub.Text = "@" .. info.name .. " · " .. Format.short(info.coins) .. " Coins"
					item.crown.Visible = info.admin == true
				elseif isManual then
					local seen = state.inspect
					item.title.Text = (seen and seen.userId == key and seen.display) or ("ID " .. tostring(key))
					item.sub.Text = "per ID · offline / anderer Server"
				end
			end
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(sync)
	-- Enter im Suchfeld waehlt die eingegebene User-ID direkt aus
	search.FocusLost:Connect(function(enterPressed: boolean)
		if not enterPressed then
			return
		end
		local id = manualTarget()
		if id then
			state.target = id
			state.manualId = id
			notifyListeners()
		end
	end)
	table.insert(listeners, sync)
end

-- Waehrungen (Coins, Gold, Ducklings, Candy) -------------------------------------------------
local CURRENCIES = {
	{id = "coins", label = "Coins", icon = "coins", color = UI.Primary, presets = {"1K", "100K", "1M", "100M", "1B", "1T"}},
	{id = "gold", label = "Gold", icon = "gold", color = Color3.fromRGB(255, 176, 30), presets = {"100", "1K", "10K", "100K", "1M", "10M"}},
	{id = "ducklings", label = "Ducklings", icon = "ducklings", color = Color3.fromRGB(70, 140, 255), presets = {"10", "100", "500", "1K", "5K", "10K"}},
	{id = "candy", label = "Candy", icon = "candy", color = Color3.fromRGB(255, 110, 186), presets = {"10", "50", "100", "500", "1K", "10K"}},
}

local function buildCoins(content: Frame): Frame
	local page = Kit.frame({Name = "CoinsPage", Position = PAGE_POS, Size = PAGE_SIZE, Parent = content})
	local currency = CURRENCIES[1]
	local head = Kit.card({Size = UDim2.new(1, 0, 0, 96), Parent = page}, 16)
	local iconSlot = Kit.frame({Position = UDim2.fromOffset(10, 4), Size = UDim2.fromOffset(88, 88), Parent = head})
	local who = Kit.text({Text = "", TextSize = 14, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(110, 14), Size = UDim2.new(1, -124, 0, 18), Parent = head})
	local value = Kit.title({
		Text = "", TextSize = 34, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(110, 34), Size = UDim2.new(1, -124, 0, 46),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = head,
	})
	local selector = Kit.frame({Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 42), Parent = page})
	Kit.list(selector, true, 8)
	local selectorButtons = {}

	local box = Kit.card({Position = UDim2.fromOffset(0, 154), Size = UDim2.new(1, 0, 0, 152), Parent = page}, 16)
	Kit.title({Text = "Betrag", TextSize = 17, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(200, 22), Parent = box})
	local preview = Kit.text({
		Text = "", TextSize = 14, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 11), Size = UDim2.fromOffset(340, 20), Parent = box,
	})
	local field = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -32, 0, 56), Parent = box})
	Kit.corner(field, 12)
	local fieldStroke = Kit.stroke(field, UI.Line, 2)
	local input = Kit.new("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0),
		FontFace = Theme.Font.Display, TextSize = 30, TextColor3 = UI.Ink, TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "z. B. 1M, 250K oder 5B", PlaceholderColor3 = UI.InkFaint, Text = "1M", ClearTextOnFocus = false,
		Parent = field,
	})
	local function updatePreview()
		local amount = parseAmount(input.Text)
		preview.Text = amount and ("= " .. Format.commas(amount) .. " " .. currency.label) or "Ungültige Eingabe"
		preview.TextColor3 = amount and UI.InkSoft or UI.Danger
	end
	input:GetPropertyChangedSignal("Text"):Connect(updatePreview)
	input.Focused:Connect(function()
		fieldStroke.Color = GOLD
		fieldStroke.Thickness = 3
	end)
	input.FocusLost:Connect(function()
		fieldStroke.Color = UI.Line
		fieldStroke.Thickness = 2
	end)
	local chips = Kit.frame({Position = UDim2.fromOffset(16, 102), Size = UDim2.new(1, -32, 0, 40), Parent = box})
	Kit.list(chips, true, 8)
	local presetButtons = {}
	for order = 1, 6 do
		presetButtons[order] = Kit.button({
			Name = "Preset" .. order, Text = currency.presets[order], Color = GOLD, TextSize = 17, Size = UDim2.fromOffset(84, 40),
			LayoutOrder = order, Parent = chips, Sound = "select",
			OnClick = function()
				input.Text = currency.presets[order]
			end,
		})
	end

	local function run(mode: string)
		local amount = parseAmount(input.Text)
		if not amount then
			Hud.notify("Gib einen gültigen Betrag ein, z. B. 1M.", "error")
			return
		end
		act("currency", {target = targetArg(), currency = currency.id, mode = mode, amount = amount}, {sound = mode == "give" and false or "upgrade"})
		task.delay(0.15, refreshInfo)
	end
	local row = Kit.frame({Position = UDim2.fromOffset(0, 316), Size = UDim2.new(1, 0, 0, 64), Parent = page})
	Kit.list(row, true, 12)
	for order, spec in ipairs({{"give", "Geben", Color.Green}, {"take", "Abziehen", Color.Red}, {"set", "Setzen", Color.Blue}}) do
		Kit.button({
			Name = "Coins_" .. spec[1], Text = spec[2], Color = spec[3], TextSize = 24, Size = UDim2.fromOffset(193, 62),
			LayoutOrder = order, Parent = row,
			OnClick = function()
				run(spec[1])
			end,
		})
	end
	Kit.text({
		Text = "Tipp: „Server“ beschenkt alle Spieler hier, „Global“ alle Spieler auf allen Servern (nur wer gerade online ist). Abziehen geht nie unter 0.",
		TextSize = 13, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(4, 388), Size = UDim2.new(1, -8, 0, 40), Parent = page,
	})

	local function refreshValue()
		who.Text = "Ziel: " .. targetName()
		local key = currency.id
		if state.target == "global" then
			value.Text = "Alle Server"
		elseif state.target == "all" then
			local total = 0
			for _, info in ipairs(state.players) do
				total += info[key] or 0
			end
			value.Text = Format.commas(total) .. " " .. currency.label .. " zusammen"
		else
			local info = targetInfo()
			value.Text = info and (Format.commas(info[key] or 0) .. " " .. currency.label) or "–"
		end
	end

	local function selectCurrency(entry: any)
		currency = entry
		for id, api in pairs(selectorButtons) do
			api.setColor(id == entry.id and entry.color or UI.Card)
		end
		iconSlot:ClearAllChildren()
		local pop = Kit.new("UIScale", {Scale = 0.55, Parent = iconSlot})
		Kit.icon(entry.icon, {Size = UDim2.fromScale(1, 1), Parent = iconSlot})
		TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
		for order, api in ipairs(presetButtons) do
			api.setText(entry.presets[order])
			api.setColor(entry.color)
		end
		input.Text = entry.presets[3]
		updatePreview()
		refreshValue()
	end
	for order, entry in ipairs(CURRENCIES) do
		selectorButtons[entry.id] = Kit.button({
			Name = "Currency_" .. entry.id, Text = entry.label, Color = UI.Card, TextSize = 17, Size = UDim2.fromOffset(145, 40),
			LayoutOrder = order, Parent = selector, Sound = "select",
			OnClick = function()
				selectCurrency(entry)
			end,
		})
	end
	selectCurrency(CURRENCIES[1])
	table.insert(listeners, refreshValue)
	table.insert(inspectListeners, refreshValue)
	return page
end


local function getEggDisplayName(id: string): string
	local petEgg = PetEggData.get(id)

	if petEgg then
		return Localization.t(PetEggData.getName(petEgg))
	end

	local egg = EggData.hatch(id)
	local name = egg and egg.name or id

	return name:gsub(" Egg", ""):gsub("^Love %((.-)%)$", "♥ %1")
end


-- Items ---------------------------------------------------------------------------------------
local function buildItems(content: Frame): ScrollingFrame
	local page = scrollPage(content, "ItemsPage")

	-- Brut-Eier
	local eggCard = section(page, 1, "Eier geben", 228, "alle Arten: Brut-Eier, Love Eggs, Pet Eggs")
	local eggRow = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 120), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 6,
		ScrollBarImageColor3 = UI.InkSoft, Parent = eggCard,
	})
	Kit.list(eggRow, true, 8)
	local selectedEgg = "basic"
	local eggStrokes = {}
	local function paintEggs()
		for id, stroke in pairs(eggStrokes) do
			stroke.Color = id == selectedEgg and GOLD or UI.Line
			stroke.Thickness = id == selectedEgg and 3 or 2
		end
	end
	-- erst die Brut- und Love-Eier, danach alle Pet Eggs (auch Event-, VIP- und Belohnungs-Eier)
	local giveOrder = table.clone(EggData.InventoryOrder)
	for _, id in ipairs(PetEggData.AllOrder) do
		table.insert(giveOrder, id)
	end
	for order, id in ipairs(giveOrder) do
		local petEgg = PetEggData.get(id)
		local def = petEgg or EggData.hatch(id)
		local button = Kit.new("TextButton", {
			Name = "Egg_" .. id, AutoButtonColor = false, Text = "", BackgroundColor3 = def.pet and Color3.fromRGB(255, 236, 244) or UI.Sunk,
			Size = UDim2.fromOffset(86, 108), LayoutOrder = order, Parent = eggRow,
		})
		Kit.corner(button, 14)
		eggStrokes[id] = Kit.stroke(button, UI.Line, 2)
		Kit.eggView(def, {Size = UDim2.new(1, -8, 0, 78), Position = UDim2.fromOffset(4, 4), Parent = button})
		if def.pet then
			Kit.chip({Text = "PET", Color = Color3.fromRGB(255, 120, 170), TextSize = 10, Height = 15, Position = UDim2.fromOffset(4, 4), ZIndex = 3, Parent = button})
		end
		local eggLabel = Kit.title({
			Text = getEggDisplayName(id), TextSize = 13, TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(2, 82), Size = UDim2.new(1, -4, 0, 20), Parent = button,
		})
		Kit.new("UITextSizeConstraint", {MaxTextSize = 13, MinTextSize = 8, Parent = eggLabel})
		Kit.interactive(button, 1.05)
		button.Activated:Connect(function()
			selectedEgg = id
			paintEggs()
		end)
	end
	paintEggs()
	local amountRow = Kit.frame({Position = UDim2.fromOffset(16, 170), Size = UDim2.new(1, -32, 0, 46), Parent = eggCard})
	Kit.title({Text = "Anzahl", TextSize = 16, Size = UDim2.fromOffset(70, 44), Parent = amountRow})
	local eggAmount = 5
	local amountButtons = {}
	local function paintAmounts()
		for amount, api in pairs(amountButtons) do
			api.setColor(amount == eggAmount and Color.Orange or UI.Card)
		end
	end
	for index, amount in ipairs({1, 5, 25, 100}) do
		amountButtons[amount] = Kit.button({
			Text = tostring(amount), Color = UI.Card, TextSize = 17, Size = UDim2.fromOffset(62, 42),
			Position = UDim2.fromOffset(74 + (index - 1) * 70, 1), Parent = amountRow, Sound = "select",
			OnClick = function()
				eggAmount = amount
				paintAmounts()
			end,
		})
	end
	paintAmounts()
	Kit.button({
		Name = "GiveEggs", Text = "Eier geben", Color = Color.Orange, TextSize = 19, Size = UDim2.fromOffset(170, 46),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Parent = amountRow,
		OnClick = function()
			act("egg", {target = targetArg(), egg = selectedEgg, amount = eggAmount}, {sound = false})
		end,
	})

	-- Enten
	local duckCard = section(page, 2, "Ente geben", 362)
	local listFrame = Kit.new("ScrollingFrame", {
		BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 42), Size = UDim2.fromOffset(300, 304),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5,
		ScrollBarImageColor3 = UI.InkSoft, Parent = duckCard,
	})
	Kit.corner(listFrame, 12)
	Kit.pad(listFrame, 8, 10, 8, 8)
	Kit.list(listFrame, false, 6)
	local selectedDuck = DuckData.ByRarity.Common[1]
	local chips = {}
	local preview = Kit.frame({Position = UDim2.fromOffset(330, 42), Size = UDim2.new(1, -346, 0, 304), Parent = duckCard})
	local viewHolder = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, 0, 0, 122), Parent = preview})
	Kit.corner(viewHolder, 12)
	local viewSlot = Kit.frame({Size = UDim2.fromScale(1, 1), Parent = viewHolder})
	local duckName = Kit.title({
		Text = "", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 126),
		Size = UDim2.new(1, 0, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = preview,
	})
	local duckRarity = Kit.title({Text = "", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 149), Size = UDim2.new(1, 0, 0, 18), Parent = preview})
	local toggles = Kit.frame({Position = UDim2.fromOffset(0, 172), Size = UDim2.new(1, 0, 0, 34), Parent = preview})
	Kit.list(toggles, true, 6)
	local shiny = pill(toggles, "Shiny", Color.Pink, UDim2.fromOffset(72, 34), false)
	local perfect = pill(toggles, "Perfekt", Color.Orange, UDim2.fromOffset(80, 34), false)
	local show = pill(toggles, "Show", Color.Indigo, UDim2.fromOffset(72, 34), true)

	-- Mutationen: mehrere gleichzeitig waehlbar (jede nur einmal), die Multiplikatoren stapeln sich
	local chosenMutations: {[string]: boolean} = {}
	local function chosenList(): {string}
		local list = {}
		for id, on in pairs(chosenMutations) do
			if on then
				table.insert(list, id)
			end
		end
		return MutationData.normalize(list)
	end
	local mutationRow = Kit.frame({Position = UDim2.fromOffset(0, 212), Size = UDim2.new(1, 0, 0, 34), Parent = preview})
	do
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Parent = mutationRow
	end
	local paintDucksRef: (() -> ())? = nil
	for _, mutation in ipairs(MutationData.List) do
		local id = mutation.id
		local spec = EventChips.mutationSpec(id, nil)
		spec.name = "GiveMutation_" .. id
		spec.badge = false
		spec.size = 34
		spec.active = false
		local tile
		spec.onClick = function()
			chosenMutations[id] = not chosenMutations[id]
			tile.setActive(chosenMutations[id] == true)
			if paintDucksRef then
				paintDucksRef()
			end
		end
		spec.noTooltip = true -- im Panel keine Tooltips
		tile = EventChips.makeTile(mutationRow, spec)
	end
	local cutscene = pill(mutationRow, "Cutscene", Color.Purple, UDim2.fromOffset(84, 34), false)

	local function paintDucks()
		for id, chip in pairs(chips) do
			local active = id == selectedDuck
			chip.button.BackgroundColor3 = active and chip.color or UI.Card
			chip.label.TextColor3 = active and Kit.contrast(chip.color) or chip.dark
		end
		local def = DuckData.get(selectedDuck)
		local rarity = Rarities.get(def.rarity)
		viewSlot:ClearAllChildren()
		Kit.duckView(selectedDuck, {Parent = viewSlot, mutations = chosenList()})
		duckName.Text = MutationData.icons(chosenList()) .. (#chosenList() > 0 and " " or "") .. def.name
		duckRarity.Text = rarity.label
		duckRarity.TextColor3 = rarity.dark
	end
	for order, rarityName in ipairs(Rarities.Order) do
		local rarity = Rarities.get(rarityName)
		-- Collection enthaelt auch die exklusiven Enten (Candy, VIP, Sapphire, Sunny ...)
		local ids = DuckData.Collection[rarityName] or {}
		Kit.title({Text = rarity.label, TextSize = 14, TextColor3 = rarity.dark, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = order * 2 - 1, Parent = listFrame})
		local grid = Kit.frame({Size = UDim2.new(1, 0, 0, math.ceil(#ids / 2) * 38), LayoutOrder = order * 2, Parent = listFrame})
		Kit.grid(grid, Vector2.new(134, 32), 6)
		for index, duckId in ipairs(ids) do
			local def = DuckData.get(duckId)
			local button = Kit.new("TextButton", {
				Name = "Duck_" .. duckId, AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Card, LayoutOrder = index, Parent = grid,
			})
			Kit.corner(button, 9)
			Kit.stroke(button, rarity.color, 1.6, 0.35)
			local label = Kit.title({
				Text = def.name, TextSize = 13, TextColor3 = rarity.dark, TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), Parent = button,
			})
			Kit.interactive(button, 1.04)
			button.Activated:Connect(function()
				selectedDuck = duckId
				paintDucks()
			end)
			chips[duckId] = {button = button, label = label, color = rarity.color, dark = rarity.dark}
		end
	end
	paintDucksRef = paintDucks
	paintDucks()
	Kit.button({
		Name = "GiveDuck", Text = "Ente geben", Color = GOLD, TextSize = 19, Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 254), Parent = preview,
		OnClick = function()
			local withShow = show.get()
			act("duck", {
				target = targetArg(), duck = selectedDuck, shiny = shiny.get(), perfect = perfect.get(), show = withShow,
				mutations = chosenList(), cutscene = cutscene.get(),
			}, {sound = false})
			if withShow and (state.target == "me" or isGroup()) then
				Panels.close()
			end
		end,
	})

	-- Pets
	local petCard = section(page, 3, "Pet geben", 318, "landet im Pet-Inventar, freie Plätze werden ausgerüstet")
	local petList = Kit.new("ScrollingFrame", {
		Name = "PetList", BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 42), Size = UDim2.fromOffset(300, 262),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5,
		ScrollBarImageColor3 = UI.InkSoft, Parent = petCard,
	})
	Kit.corner(petList, 12)
	Kit.pad(petList, 8, 10, 8, 8)
	Kit.list(petList, false, 6)
	local selectedPet = PetData.ByRarity.Common[1]
	local petChips = {}
	local petPreview = Kit.frame({Position = UDim2.fromOffset(330, 42), Size = UDim2.new(1, -346, 0, 262), Parent = petCard})
	local petViewHolder = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, 0, 0, 122), Parent = petPreview})
	Kit.corner(petViewHolder, 12)
	local petViewSlot = Kit.frame({Size = UDim2.fromScale(1, 1), Parent = petViewHolder})
	local petName = Kit.title({
		Text = "", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 126),
		Size = UDim2.new(1, 0, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = petPreview,
	})
	local petInfo = Kit.title({Text = "", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 149), Size = UDim2.new(1, 0, 0, 18), Parent = petPreview})
	local petAmountRow = Kit.frame({Position = UDim2.fromOffset(0, 172), Size = UDim2.new(1, 0, 0, 34), Parent = petPreview})
	Kit.list(petAmountRow, true, 6)
	local petAmount = 1
	local petAmountButtons = {}
	local function paintPetAmounts()
		for amount, api in pairs(petAmountButtons) do
			api.setColor(amount == petAmount and Color.Pink or UI.Card)
		end
	end
	for index, amount in ipairs({1, 3, 10}) do
		petAmountButtons[amount] = Kit.button({
			Text = "x" .. amount, Color = UI.Card, TextSize = 15, Size = UDim2.fromOffset(62, 34), LayoutOrder = index,
			Parent = petAmountRow, Sound = "select",
			OnClick = function()
				petAmount = amount
				paintPetAmounts()
			end,
		})
	end
	paintPetAmounts()
	local function paintPets()
		for id, chip in pairs(petChips) do
			local active = id == selectedPet
			chip.button.BackgroundColor3 = active and chip.color or UI.Card
			chip.label.TextColor3 = active and Kit.contrast(chip.color) or chip.dark
		end
		local pet = PetData.get(selectedPet)
		local rarity = Rarities.get(pet.rarity)
		petViewSlot:ClearAllChildren()
		ShopKit.spin(Kit.petView(pet.id, {Size = UDim2.fromScale(1, 1), Parent = petViewSlot}), 0.6)
		petName.Text = pet.name
		petInfo.Text = rarity.label .. " · " .. PetData.bonusText(pet)
		petInfo.TextColor3 = rarity.dark
	end
	for order, rarityName in ipairs(Rarities.Order) do
		local rarity = Rarities.get(rarityName)
		local pets = PetData.ByRarity[rarityName] or {}
		if #pets > 0 then
			Kit.title({Text = rarity.label, TextSize = 14, TextColor3 = rarity.dark, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = order * 2 - 1, Parent = petList})
			local grid = Kit.frame({Size = UDim2.new(1, 0, 0, math.ceil(#pets / 2) * 38), LayoutOrder = order * 2, Parent = petList})
			Kit.grid(grid, Vector2.new(134, 32), 6)
			for index, petId in ipairs(pets) do
				local pet = PetData.get(petId)
				local button = Kit.new("TextButton", {
					Name = "Pet_" .. pet.id, AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Card, LayoutOrder = index, Parent = grid,
				})
				Kit.corner(button, 9)
				Kit.stroke(button, rarity.color, 1.6, 0.35)
				local label = Kit.title({
					Text = pet.name, TextSize = 13, TextColor3 = rarity.dark, TextXAlignment = Enum.TextXAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), Parent = button,
				})
				Kit.interactive(button, 1.04)
				button.Activated:Connect(function()
					selectedPet = pet.id
					paintPets()
				end)
				petChips[pet.id] = {button = button, label = label, color = rarity.color, dark = rarity.dark}
			end
		end
	end
	paintPets()
	Kit.button({
		Name = "GivePet", Text = "Pet geben", Color = Color.Pink, TextSize = 19, Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 212), Parent = petPreview,
		OnClick = function()
			act("pet", {target = targetArg(), pet = selectedPet, delta = petAmount}, {sound = false})
			task.delay(0.25, refreshInfo)
		end,
	})
	table.insert(listeners, function()
		eggCard.Visible = hasPermission("items.egg")
		duckCard.Visible = hasPermission("items.duck")
		petCard.Visible = hasPermission("items.pet")
	end)

	return page
end

-- Steuern -------------------------------------------------------------------------------------
local function buildControl(content: Frame): Frame
	local page = Kit.frame({Name = "ControlPage", Position = PAGE_POS, Size = PAGE_SIZE, Visible = false, Parent = content})
	Kit.list(page, false, 10)

	local switches = Kit.frame({Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 1, Parent = page})
	Kit.list(switches, true, 11)
	local switchPaint = {}

	local switchCards = {}

	for order, spec in ipairs({
		{"fly", "Fliegen", Color.Blue}, 
		{"noclip", "Noclip", Color.Purple}, 
		{"freeze", "Einfrieren", Color.Teal}
		}) do
		local card = Kit.card({Size = UDim2.fromOffset(194, 64), LayoutOrder = order, Parent = switches}, 14)
		Kit.title({Text = spec[2], TextSize = 17, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -90, 1, 0), Parent = card})
		local switch = Kit.new("TextButton", {
			Name = "Switch_" .. spec[1], AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Disabled,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(58, 32), Parent = card,
		})
		Kit.round(switch)
		local knob = Kit.new("Frame", {BackgroundColor3 = UI.White, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(26, 26), Parent = switch})
		Kit.round(knob)
		switchCards[spec[1]] = card
		local on = false
		local function paint(value: boolean)
			on = value
			TweenService:Create(switch, Theme.Motion.Hover, {BackgroundColor3 = value and spec[3] or UI.Disabled}):Play()
			TweenService:Create(knob, Theme.Motion.Hover, {Position = value and UDim2.new(1, -29, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)}):Play()
		end
		switch.Activated:Connect(function()
			local value = not on
			Sfx.ui("toggle", value)
			paint(value)
			if isGroup() then
				state.allFlags[spec[1]] = value
			end
			act("toggle", {target = targetArg(), kind = spec[1], on = value}, {sound = false})
			task.delay(0.2, refreshInfo)
		end)
		switchPaint[spec[1]] = paint
	end

	local rows = {}
	local rowCards = {}
	local function chipRow(order: number, label: string, kind: string, presets: {any})
		local card = Kit.card({Size = UDim2.new(1, 0, 0, 58), LayoutOrder = order, Parent = page}, 14)
		card.Visible = hasPermission("control." .. kind)
		rowCards[kind] = card
		Kit.title({Text = label, TextSize = 17, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(100, 58), Parent = card})
		local row = Kit.frame({Position = UDim2.fromOffset(118, 8), Size = UDim2.new(1, -130, 0, 42), Parent = card})
		Kit.list(row, true, 8)
		local buttons = {}
		local function paint(value: number)
			for preset, api in pairs(buttons) do
				api.setColor(math.abs(preset - value) < 0.001 and Color.Indigo or UI.Card)
			end
		end
		for index, preset in ipairs(presets) do
			buttons[preset[1]] = Kit.button({
				Text = preset[2], Color = UI.Card, TextSize = 16, Size = UDim2.fromOffset(108, 42), LayoutOrder = index, Parent = row, Sound = "select",
				OnClick = function()
					paint(preset[1])
					act("stat", {target = targetArg(), kind = kind, value = preset[1]}, {sound = false})
					task.delay(0.2, refreshInfo)
				end,
			})
		end
		rows[kind] = paint
	end
	chipRow(2, "Tempo", "speed", {{1, "Normal"}, {2, "2x"}, {4, "4x"}, {9, "Blitz"}})
	chipRow(3, "Sprung", "jump", {{1, "Normal"}, {3, "Hoch"}, {8, "Mond"}})
	chipRow(4, "Größe", "size", {{0.5, "Mini"}, {1, "Normal"}, {2, "Groß"}, {4, "Riese"}})

	local actions = Kit.frame({Size = UDim2.new(1, 0, 0, 110), LayoutOrder = 5, Parent = page})
	Kit.grid(actions, Vector2.new(144, 50), 9)
	local function action(order: number, text: string, color: Color3, onClick: () -> ())
		Kit.button({Name = "Action" .. order, Text = text, Color = color, TextSize = 16, LayoutOrder = order, Parent = actions, OnClick = onClick})
	end
	local function move(where: string): () -> ()
		return function()
			if isGlobal() and (where == "bring" or where == "goto") then
				Hud.notify("Herholen und Hinbeamen gehen nicht für alle Server.", "error")
				return
			end
			act("move", {target = targetArg(), where = where})
		end
	end
	action(1, "Herholen", Color.Blue, move("bring"))
	action(2, "Hinbeamen", Color.Teal, move("goto"))
	action(3, "Zum Hof", Color.Green, move("plot"))
	action(4, "Zum Markt", Color.Orange, move("hub"))
	action(5, "Respawn", Color.Indigo, move("respawn"))
	action(6, "Hochschleudern", Color.Pink, move("launch"))
	action(7, "Alles normal", SLATE, function()
		state.allFlags = {fly = false, noclip = false, freeze = false}
		act("normal", {target = targetArg()})
		task.delay(0.2, refreshInfo)
	end)
	table.insert(listeners, function()
		switches.Visible = hasAnyPermission({"control.fly", "control.noclip", "control.freeze"})
		for kind, card in pairs(switchCards) do
			card.Visible = hasPermission("control." .. kind)
		end
		for kind, card in pairs(rowCards) do
			card.Visible = hasPermission("control." .. kind)
		end
		actions.Visible = hasAnyPermission({
			"control.bring", "control.goto", "control.plot", "control.hub",
			"control.respawn", "control.launch", "control.normal",
		})
		if isGroup() then
			for kind, paint in pairs(switchPaint) do
				paint(state.allFlags[kind] == true)
			end
			for _, paint in pairs(rows) do
				paint(-1)
			end
			return
		end
		local info = targetInfo()
		if info then
			switchPaint.fly(info.fly == true)
			switchPaint.noclip(info.noclip == true)
			switchPaint.freeze(info.frozen == true)
			rows.speed(info.speed or 1)
			rows.jump(info.jump or 1)
			rows.size(info.size or 1)
		end
	end)
	return page
end

-- Abuse: Events, Regen, Party, Durchsage, Tageszeit, Musik ----------------------------------
-- Ziel "Global" schickt alles an alle Server, jedes andere Ziel trifft nur diesen Server.
local function buildAbuse(content: Frame): ScrollingFrame
	local page = scrollPage(content, "AbusePage")
	local scope = Kit.title({
		Text = "", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -4, 0, 24),
		LayoutOrder = 0, Parent = page,
	})


	-- Events: kleine abgerundete Kaesten mit Icon. Name und Beschreibung erscheinen erst beim Drueberfahren.
	local events = section(page, 1, "Events", 150)
	local running = Kit.text({
		Text = "", TextSize = 13, TextColor3 = UI.InkSoft, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 13), Size = UDim2.new(0.6, 0, 0, 18), Parent = events,
	})

	local function tileRow(parent: Instance, y: number): Frame
		local row = Instance.new("Frame")
		row.Name = "TileRow"
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(16, y)
		row.Size = UDim2.new(1, -32, 0, 0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.Parent = parent
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Wraps = true
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = row
		return row
	end

	-- Farbiger Knopf (wie die anderen Admin-Knoepfe): "Emoji Name" in der Farbe des Events, ohne Tooltip.
	-- Laufende Events sind heller und mit ▶ markiert, dahinter steht die Restzeit.
	local colorButtonCount = 0
	local function colorButton(parent: Instance, spec: any): any
		colorButtonCount += 1
		local active, badge = false, ""
		local api
		local function paint()
			local base = tostring(spec.text())
			local text = (active and "▶ " or "") .. base .. (badge ~= "" and ("  " .. badge) or "")
			api.setText(text)
			api.Instance.Size = UDim2.fromOffset(math.clamp(36 + (utf8.len(text) or #text) * 10, 120, 340), 44)
			api.setColor(active and Theme.lighten(spec.color, 0.14) or spec.color)
		end
		api = Kit.button({
			Name = spec.name, Text = "", TextSize = 18, Color = spec.color, Size = UDim2.fromOffset(120, 44),
			LayoutOrder = spec.order or 0, Parent = parent,
			OnClick = function()
				if spec.onClick then
					spec.onClick()
				end
			end,
		})
		Panels.registerLanguageRefresh("AdminEventButton" .. colorButtonCount, paint)
		paint()
		return {
			button = api.Instance,
			setActive = function(on: boolean)
				if on ~= active then
					active = on
					paint()
				end
			end,
			setBadge = function(text: string?)
				local new = text or ""
				if new ~= badge then
					badge = new
					paint()
				end
			end,
		}
	end

	local eventRow = tileRow(events, 46)
	local eventTiles: {[string]: any} = {}
	for order, event in ipairs(EventData.List) do
		local spec = EventChips.eventSpec(event.id, nil)
		spec.name = "Event_" .. event.id -- Name bleibt: die Berechtigungspruefung unten kennt ihn
		spec.order = order
		spec.active = false
		-- Knopftext: Emoji + Name aus der Uebersetzung, z. B. "⭐ Sternschnuppen-Regen"
		spec.text = function()
			return (EventChips.EVENT_ICONS[event.id] or "✨") .. " " .. tostring(spec.title())
		end
		spec.onClick = function()
			call(isGlobal() and "globalEvent" or "event", {id = event.id})
			task.delay(0.3, refreshInfo)
		end
		eventTiles[event.id] = colorButton(eventRow, spec)
	end
	colorButton(eventRow, {
		name = "EventStop", icon = "⏹", color = Color.Red, order = 99, active = false,
		text = function() return "⏹ " .. MutationData.t("event.stop.name") end,
		title = function() return MutationData.t("event.stop.name") end,
		desc = function() return MutationData.t("event.stop.desc") end,
		extra = "",
		onClick = function()
			call(isGlobal() and "globalEvent" or "event", {id = "stop"})
			task.delay(0.3, refreshInfo)
		end,
	})

	-- Mutation Events: alle Mutationen, mehrere koennen gleichzeitig laufen. Klick startet, Klick auf ein
	-- laufendes Event beendet es. Exklusive Mutationen (z. B. Taco) gibt es nur hier.
	local mutEvents = section(page, 2, MutationData.t("mut.events"), 150, MutationData.t("mut.events.sub"))
	-- Titel und Untertitel der Karte folgen der Sprache (Localization.onChanged ueber Panels)
	local mutTitle, mutSubtitle
	for _, child in ipairs(mutEvents:GetChildren()) do
		if child:IsA("TextLabel") then
			if child.Text == MutationData.t("mut.events") then
				mutTitle = child
			elseif child.Text == MutationData.t("mut.events.sub") then
				mutSubtitle = child
			end
		end
	end
	Panels.registerLanguageRefresh("AdminMutationEvents", function()
		if mutTitle then
			mutTitle.Text = MutationData.t("mut.events")
		end
		if mutSubtitle then
			mutSubtitle.Text = MutationData.t("mut.events.sub")
		end
	end)
	local mutRow = tileRow(mutEvents, 46)
	local mutTiles: {[string]: any} = {}
	local function mutationEnds(id: string): number?
		for _, running in ipairs(EventChips.activeMutations()) do
			if running.id == id then
				return running.ends
			end
		end
		return nil
	end
	for _, mutation in ipairs(MutationData.List) do
		local id = mutation.id
		local spec = EventChips.mutationSpec(id, function()
			return mutationEnds(id)
		end)
		spec.name = "MEvent_" .. id
		spec.active = false
		-- Knopftext: Emoji + Name aus der Uebersetzung, z. B. "👽 Glitched"
		spec.text = function()
			return mutation.icon .. " " .. MutationData.nameOf(id)
		end
		spec.onClick = function()
			local on = mutationEnds(id) ~= nil
			call(isGlobal() and "globalMutationEvent" or "mutationEvent", {id = id, mode = on and "stop" or "start"})
		end
		mutTiles[id] = colorButton(mutRow, spec)
	end
	colorButton(mutRow, {
		name = "MEventStopAll", icon = "⏹", color = Color.Red, order = 99, active = false,
		text = function() return "⏹ " .. MutationData.t("mut.stopAll") end,
		title = function() return MutationData.t("mut.stopAll") end,
		desc = function() return MutationData.t("event.stop.desc") end,
		extra = "",
		onClick = function()
			call(isGlobal() and "globalMutationEvent" or "mutationEvent", {mode = "stopAll"})
		end,
	})

	local function paintEventTiles()
		local activeEvent = Root:GetAttribute("Event")
		local endsAt = Root:GetAttribute("EventEnds")
		local live = type(activeEvent) == "string" and type(endsAt) == "number" and endsAt > workspace:GetServerTimeNow()
		for id, tile in pairs(eventTiles) do
			tile.setActive(live and id == activeEvent)
		end
		local def = live and EventData.get(activeEvent) or nil
		running.Text = def and ("▶ " .. def.name) or ""
		for id, tile in pairs(mutTiles) do
			local ends = mutationEnds(id)
			tile.setActive(ends ~= nil)
			tile.setBadge(ends and EventChips.formatTime(ends - workspace:GetServerTimeNow()) or nil)
		end
	end
	Root:GetAttributeChangedSignal("MutationEvents"):Connect(paintEventTiles)
	Root:GetAttributeChangedSignal("Event"):Connect(paintEventTiles)
	Root:GetAttributeChangedSignal("EventEnds"):Connect(paintEventTiles)
	task.spawn(function()
		while page.Parent do
			task.wait(0.5)
			if page.Visible then
				pcall(paintEventTiles)
			end
		end
	end)
	paintEventTiles()

	-- Regen, Party, alle zu mir
	local abuse = section(page, 3, "Admin Abuse", 168)
	local rainRow = Kit.frame({Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 50), Parent = abuse})
	Kit.list(rainRow, true, 8)
	local rainAmount = 1e6
	local rainButtons = {}
	local function paintRain()
		for amount, api in pairs(rainButtons) do
			api.setColor(amount == rainAmount and GOLD or UI.Card)
		end
	end
	for order, preset in ipairs({{1e5, "100K"}, {1e6, "1M"}, {1e9, "1B"}}) do
		rainButtons[preset[1]] = Kit.button({
			Text = preset[2], Color = UI.Card, TextSize = 16, Size = UDim2.fromOffset(76, 48), LayoutOrder = order, Parent = rainRow, Sound = "select",
			OnClick = function()
				rainAmount = preset[1]
				paintRain()
			end,
		})
	end
	paintRain()
	Kit.button({
		Name = "CoinRain", Text = "Coin-Regen für alle", Color = GOLD, TextSize = 18, Size = UDim2.fromOffset(300, 48), LayoutOrder = 4, Parent = rainRow,
		OnClick = function()
			call(isGlobal() and "globalCoinRain" or "coinRain", {amount = rainAmount}, {sound = false})
		end,
	})
	local funRow = Kit.frame({Position = UDim2.fromOffset(16, 106), Size = UDim2.new(1, -32, 0, 50), Parent = abuse})
	Kit.list(funRow, true, 8)
	Kit.button({
		Name = "DuckRain", Text = "Enten-Regen", Color = Color.Orange, TextSize = 18, Size = UDim2.fromOffset(180, 48), LayoutOrder = 1, Parent = funRow,
		OnClick = function()
			call(isGlobal() and "globalFun" or "fun", {kind = "duckRain"}, {sound = false})
		end,
	})
	Kit.button({
		Name = "Party", Text = "Party (30 s)", Color = Color.Pink, TextSize = 18, Size = UDim2.fromOffset(180, 48), LayoutOrder = 2, Parent = funRow,
		OnClick = function()
			call(isGlobal() and "globalFun" or "fun", {kind = "party"}, {sound = false})
		end,
	})
	Kit.button({
		Name = "BringAll", Text = "Alle zu mir", Color = Color.Blue, TextSize = 18, Size = UDim2.fromOffset(180, 48), LayoutOrder = 3, Parent = funRow,
		OnClick = function()
			if isGlobal() then
				Hud.notify("„Alle zu mir“ geht nur auf deinem Server.", "error")
				return
			end
			call("move", {target = "all", where = "bring"})
		end,
	})

	-- Durchsage
	local announce = section(page, 4, "Durchsage", 112, "erscheint bei allen als Banner")
	local field = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -200, 0, 50), Parent = announce})
	Kit.corner(field, 12)
	Kit.stroke(field, UI.Line, 2)
	local box = Kit.new("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
		FontFace = Theme.Font.Bold, TextSize = 17, TextColor3 = UI.Ink, TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "Nachricht an alle Spieler …", PlaceholderColor3 = UI.InkFaint, Text = "", ClearTextOnFocus = false,
		ClipsDescendants = true, Parent = field,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local length = utf8.len(box.Text)
		if length and length > 160 then
			box.Text = box.Text:sub(1, (utf8.offset(box.Text, 161) or 161) - 1)
		end
	end)
	Kit.button({
		Name = "Announce", Text = "Senden", Color = Color.Indigo, TextSize = 19, Size = UDim2.fromOffset(168, 50),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 46), Parent = announce,
		OnClick = function()
			if not box.Text:match("%S") then
				Hud.notify("Schreib zuerst eine Nachricht.", "error")
				return
			end
			local response = call(isGlobal() and "globalAnnounce" or "announce", {text = box.Text}, {sound = false})
			if response and response.ok then
				box.Text = ""
			end
		end,
	})

	-- Tageszeit
	local timeCard = section(page, 5, "Tageszeit", 82)
	local timeRow = Kit.frame({Position = UDim2.fromOffset(140, 16), Size = UDim2.new(1, -156, 0, 50), Parent = timeCard})
	Kit.list(timeRow, true, 8)
	for order, spec in ipairs({{"morning", "Morgen", Color.Orange}, {"day", "Tag", GOLD}, {"evening", "Abend", Color.Pink}, {"night", "Nacht", Color.Indigo}}) do
		Kit.button({
			Name = "Time_" .. spec[1], Text = spec[2], Color = spec[3], TextSize = 17, Size = UDim2.fromOffset(98, 48), LayoutOrder = order, Parent = timeRow,
			OnClick = function()
				call(isGlobal() and "globalTime" or "time", {preset = spec[1]})
			end,
		})
	end

	-- Musik: Sound-ID eingeben, Play oder Stop (immer nur ein Lied)
	local music = section(page, 6, "Musik", 118, "immer nur ein Lied gleichzeitig")
	local idField = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -336, 0, 50), Parent = music})
	Kit.corner(idField, 12)
	Kit.stroke(idField, UI.Line, 2)
	local idBox = Kit.new("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
		FontFace = Theme.Font.Bold, TextSize = 17, TextColor3 = UI.Ink, TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "Sound-ID eingeben …", PlaceholderColor3 = UI.InkFaint, Text = "", ClearTextOnFocus = false,
		ClipsDescendants = true, Parent = idField,
	})
	local musicRow = Kit.frame({AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 46), Size = UDim2.fromOffset(296, 50), Parent = music})
	Kit.list(musicRow, true, 8)
	Kit.button({
		Name = "MusicPlay", Text = "Play", Color = Color.Green, TextSize = 19, Size = UDim2.fromOffset(144, 50), LayoutOrder = 1, Parent = musicRow,
		OnClick = function()
			local digits = idBox.Text:match("%d+")
			if not digits then
				Hud.notify("Gib eine gültige Sound-ID ein.", "error")
				return
			end
			call(isGlobal() and "globalMusic" or "music", {action = "play", id = "rbxassetid://" .. digits}, {sound = false})
		end,
	})
	Kit.button({
		Name = "MusicStop", Text = "Stop", Color = Color.Red, TextSize = 19, Size = UDim2.fromOffset(144, 50), LayoutOrder = 2, Parent = musicRow,
		OnClick = function()
			call(isGlobal() and "globalMusic" or "music", {action = "stop"}, {sound = false})
		end,
	})

	table.insert(listeners, function()
		local single = isPlayer()

		scope.Visible = single

		if not single then
			scope.Text = ""
		else
			scope.Text = "Admin Abuse ist nur für den Server und Global erlaubt."
			scope.TextColor3 = UI.InkSoft
		end

		local n = not single

		events.Visible = n and hasPermission("abuse.event")
		mutEvents.Visible = n and hasPermission("abuse.event")
		abuse.Visible = n and hasAnyPermission({"abuse.coinRain", "abuse.duckRain", "abuse.party", "abuse.bringAll"})
		rainRow.Visible = hasPermission("abuse.coinRain")
		funRow.Visible = hasAnyPermission({"abuse.duckRain", "abuse.party", "abuse.bringAll"})
		announce.Visible = n and hasPermission("abuse.announce")
		timeCard.Visible = n and hasPermission("abuse.time")
		music.Visible = n and hasPermission("abuse.music")



	end)
	return page
end

-- Inventar und Titel eines Spielers --------------------------------------------------------------
local inspectListeners: {() -> ()} = {}
local inspecting = false
local inspectAgain = false
local function refreshInspect()
	if isGroup() then
		state.inspect = nil
	elseif inspecting then
		-- laeuft schon: danach direkt noch einmal laden (z. B. weil das Ziel gewechselt wurde)
		inspectAgain = true
		return
	else
		inspecting = true
		repeat
			inspectAgain = false
			local response = (not isGroup()) and call("inspect", {target = targetArg()}, {quiet = true}) or nil
			state.inspect = (response and response.ok) and response or nil
		until not inspectAgain
		inspecting = false
	end
	for _, callback in ipairs(inspectListeners) do
		task.spawn(function()
			callback()
			-- Erst nach dem Erzeugen dynamischer Inventar-Knoepfe filtern.
			if applyPermissionVisibility then
				applyPermissionVisibility()
			end
		end)
	end
	if applyPermissionVisibility then
		applyPermissionVisibility()
	end
end

-- Inventar-Daten des aktuell gewaehlten Spielers (nil, solange sie noch laden)
local function inspected(): any
	local info = state.inspect
	if info and not isGroup() and info.userId == targetArg() then
		return info
	end
	return nil
end

-- Knopf mit Sicherheitsabfrage: erster Klick zeigt "Sicher?", der zweite fuehrt aus
local function confirmButton(props: any, onConfirm: () -> ()): any
	local armed = 0
	local api
	api = Kit.button({
		Name = props.Name, Text = props.Text, Color = props.Color, TextSize = props.TextSize or 14, Size = props.Size,
		Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, Sound = "select",
		OnClick = function()
			if armed > 0 and os.clock() - armed < 2.5 then
				armed = 0
				onConfirm()
				return
			end
			armed = os.clock()
			local stamp = armed
			api.setText("Sicher?")
			api.setColor(Color3.fromRGB(150, 20, 40))
			task.delay(2.5, function()
				if armed == stamp then
					armed = 0
					if api.Instance.Parent then
						api.setText(props.Text)
						api.setColor(props.Color)
					end
				end
			end)
		end,
	})
	return api
end

local RARITY_RANK = {}
for index, name in ipairs(Rarities.Order) do
	RARITY_RANK[name] = index
end

-- Paid: Gamepass-Vorteile (nicht der echte Gamepass) ---------------------------------------------
local function buildPaid(content: Frame): ScrollingFrame
	local page = scrollPage(content, "PaidPage")
	local PASS_ROW_HEIGHT = 52 -- 44 Knopfhoehe + 8 Abstand
	local PASS_COLUMNS = 3
	local PASS_VISIBLE_ROWS = 6
	local passRows = math.max(1, math.ceil(#MonetizationData.Passes / PASS_COLUMNS))
	local passViewHeight = math.min(passRows, PASS_VISIBLE_ROWS) * PASS_ROW_HEIGHT
	local passCard = section(page, 1, "Gamepass-Vorteile", 98 + passViewHeight, "gibt nur die Vorteile, nicht den echten Gamepass")

	-- Gruppen-Ziel (Server/Global): erst Geben oder Zurücknehmen wählen, dann den Pass anklicken
	local giveMode = "give"
	local modeButtons = {}
	local modeRow = Kit.frame({Position = UDim2.fromOffset(16, 42), Size = UDim2.fromOffset(300, 38), Parent = passCard})
	Kit.list(modeRow, true, 8)
	local function paintMode()
		for key, api in pairs(modeButtons) do
			api.setColor(key == giveMode and (key == "give" and Color.Green or Color.Red) or UI.Card)
		end
	end
	for index, spec in ipairs({{"give", "Geben"}, {"take", "Zurücknehmen"}}) do
		modeButtons[spec[1]] = Kit.button({
			Name = "PassMode_" .. spec[1], Text = spec[2], Color = UI.Card, TextSize = 15, Size = UDim2.fromOffset(146, 38),
			LayoutOrder = index, Parent = modeRow, Sound = "select",
			OnClick = function()
				giveMode = spec[1]
				paintMode()
			end,
		})
	end
	paintMode()

	-- Einzelspieler: Spieler-Ansicht (der Ersteller besitzt alle Gamepasses automatisch, hier blendest du sie zum Testen aus)
	local previewButton = Kit.button({
		Name = "PassPreview", Text = "👤 Als normaler Spieler testen: AUS", Color = UI.Card, TextSize = 14,
		Position = UDim2.fromOffset(16, 42), Size = UDim2.fromOffset(300, 38), Parent = passCard,
		OnClick = function()
			local info = inspected()
			if not info then
				return
			end
			call("passPreview", {target = targetArg(), on = not info.passPreview}, {sound = "toggle"})
			task.delay(0.6, refreshInspect)
			task.delay(2.5, refreshInspect)
		end,
	})
	local note = Kit.text({
		Text = "", TextSize = 12, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(328, 42), Size = UDim2.new(1, -344, 0, 38), Parent = passCard,
	})

	local passGrid = Kit.new("ScrollingFrame", {
		Name = "PassScroll", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 88),
		Size = UDim2.new(1, -32, 0, passViewHeight), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5, ScrollBarImageColor3 = UI.InkSoft, Parent = passCard,
	})
	Kit.pad(passGrid, 0, 8, 4, 0)
	Kit.grid(passGrid, Vector2.new(180, 44), 8)
	local passButtons = {}
	for order, pass in ipairs(MonetizationData.Passes) do
		passButtons[pass.key] = Kit.button({
			Name = "Pass_" .. pass.key, Text = pass.name, Color = UI.Card, TextSize = 14, LayoutOrder = order, Parent = passGrid,
			OnClick = function()
				if isGroup() then
					local giving = giveMode == "give"
					act("pass", {target = targetArg(), key = pass.key, on = giving}, {sound = giving and "claim" or "toggle"})
					return
				end
				local info = inspected()
				local entry = info and info.passes and info.passes[pass.key]
				if not entry then
					return
				end
				if entry.owned and not entry.granted then
					Hud.notify(pass.name .. " ist echt gekauft – das bleibt so.", "info")
					return
				end
				call("pass", {target = targetArg(), key = pass.key, on = not entry.granted}, {sound = entry.granted and "toggle" or "claim"})
				task.delay(0.25, refreshInspect)
			end,
		})
	end

	-- Freischalten
	local unlockCard = section(page, 4, "Freischalten", 242, "für das gewählte Ziel")
	local grid = Kit.frame({Position = UDim2.fromOffset(16, 44), Size = UDim2.new(1, -32, 0, 184), Parent = unlockCard})
	Kit.grid(grid, Vector2.new(176, 54), 10)
	for order, spec in ipairs({
		{"upgrades", "Upgrades max", Color.Teal}, {"plot", "Hof max", Color.Green}, {"biomes", "Alle Biome", Color.Blue},
		{"collection", "Sammlung voll", Color.Purple}, {"hatch", "Brut sofort fertig", Color.Orange}, {"all", "Alles!", GOLD},
		}) do
		Kit.button({
			Name = "Unlock_" .. spec[1], Text = spec[2], Color = spec[3], TextSize = 17, LayoutOrder = order, Parent = grid,
			OnClick = function()
				act("unlock", {target = targetArg(), what = spec[1]})
				task.delay(0.2, refreshInfo)
			end,
		})
	end
	Kit.button({
		Name = "Restock", Text = "Egg-Stock auffüllen", Color = Color.Pink, TextSize = 16, LayoutOrder = 7, Parent = grid,
		OnClick = function()
			act("restock", {target = targetArg()})
		end,
	})

	local function render()
		local group = isGroup()
		modeRow.Visible = group
		previewButton.Instance.Visible = not group and hasPermission("paid.preview")
		if group then
			note.Text = isGlobal() and "Trifft alle Spieler auf allen Servern (nur wer gerade online ist)." or "Trifft alle Spieler auf diesem Server."
			for key, api in pairs(passButtons) do
				api.setText(MonetizationData.pass(key).name)
				api.setColor(UI.Card)
			end
			return
		end
		note.Text = "Ersteller besitzen alle Gamepasses automatisch. Hier blendest du sie zum Testen aus (nur diese Sitzung)."
		local info = inspected()
		if not info then
			return
		end
		previewButton.setText(info.passPreview and "👤 Als normaler Spieler testen: AN" or "👤 Als normaler Spieler testen: AUS")
		previewButton.setColor(info.passPreview and Color.Orange or UI.Card)
		for key, api in pairs(passButtons) do
			local pass = MonetizationData.pass(key)
			local entry = info.passes and info.passes[key]
			if entry and entry.owned and not entry.granted then
				api.setText("✓ " .. pass.name)
				api.setColor(Color.Green)
			elseif entry and entry.granted then
				api.setText("🎁 " .. pass.name)
				api.setColor(Color.Purple)
			else
				api.setText(pass.name)
				api.setColor(UI.Card)
			end
		end
	end
	table.insert(inspectListeners, render)
	table.insert(listeners, function()
		passCard.Visible = hasAnyPermission({"paid.give", "paid.take", "paid.preview"})
		unlockCard.Visible = hasAnyPermission({"items.unlock", "items.restock"})
	end)
	render()
	return page
end

-- Inventar: Enten, Pets, Eier, Premium-Deko eines Spielers ---------------------------------------
local function buildInventory(content: Frame): ScrollingFrame
	local page = scrollPage(content, "InventoryPage")
	local hint = Kit.title({
		Text = "", TextSize = 18, TextColor3 = UI.InkSoft, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -4, 0, 120), LayoutOrder = 0, Parent = page,
	})

	-- Kopf: Spieler und Waehrungen
	local head = Kit.card({Size = UDim2.new(1, -4, 0, 112), LayoutOrder = 1, Parent = page}, 16)
	ShopKit.gradient(head, {Color3.fromRGB(246, 242, 255), UI.White}, 90)
	local avatar = Kit.new("ImageLabel", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(84, 84), Parent = head})
	AvatarPortrait.style(avatar, 2)
	local nameLabel = Kit.title({
		Text = "", TextSize = 22, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(112, 10), Size = UDim2.new(1, -126, 0, 28),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = head,
	})
	local subLabel = Kit.text({
		Text = "", TextSize = 13, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(112, 38), Size = UDim2.new(1, -126, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = head,
	})
	local moneyRow = Kit.frame({Position = UDim2.fromOffset(112, 64), Size = UDim2.new(1, -126, 0, 34), Parent = head})
	Kit.list(moneyRow, true, 6)
	local money = {}
	for order, entry in ipairs(CURRENCIES) do
		local pillFrame = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.fromOffset(110, 34), LayoutOrder = order, Parent = moneyRow})
		Kit.corner(pillFrame, 12)
		Kit.icon(entry.icon, {Size = UDim2.fromOffset(34, 34), Parent = pillFrame})
		money[entry.id] = Kit.title({
			Text = "0", TextSize = 15, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = pillFrame,
		})
	end

	-- Enten
	local duckCard = section(page, 2, "Enten", 320)
	local duckHeading = duckCard:FindFirstChildOfClass("TextLabel")
	local duckList = Kit.new("ScrollingFrame", {
		BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 1, -56), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = UI.InkSoft, Parent = duckCard,
	})
	Kit.corner(duckList, 12)
	Kit.pad(duckList, 6, 10, 6, 6)
	Kit.list(duckList, false, 4)

	local function duckRow(order: number, duck: any, last: boolean)
		local def = DuckData.get(duck.id)
		local rarity = Rarities.get(def and def.rarity or "Common")
		local row = Kit.new("Frame", {BackgroundColor3 = UI.Card, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = order, Parent = duckList})
		Kit.corner(row, 9)
		local stripe = Kit.new("Frame", {BackgroundColor3 = rarity.color, Size = UDim2.new(0, 6, 1, 0), Parent = row})
		Kit.corner(stripe, 3)
		Kit.title({
			Text = (duck.s and "✨ " or "") .. MutationData.icons(duck.m) .. (duck.m and #duck.m > 0 and " " or "") .. (def and def.name or duck.id), TextSize = 14, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.5, -14, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
		})
		Kit.text({
			Text = rarity.label .. " · " .. (duck.p and "auf dem Hof" or "im Inventar"), TextSize = 12, TextColor3 = rarity.dark,
			Position = UDim2.new(0.5, 4, 0, 0), Size = UDim2.new(0.5, -120, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
		})
		if last then
			-- Die letzte Ente bleibt immer (sonst legt niemand mehr Eier)
			local keep = Kit.button({
				Name = "Remove", Text = "Letzte Ente", Color = Color.Gray, TextSize = 13, Size = UDim2.fromOffset(100, 28),
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Parent = row,
				OnClick = function()
					Hud.notify("Die letzte Ente kann nicht entfernt werden.", "info")
				end,
			})
			keep.setEnabled(false)
		else
			confirmButton({
				Name = "Remove", Text = "Entfernen", Color = Color.Red, TextSize = 13, Size = UDim2.fromOffset(100, 28),
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Parent = row,
			}, function()
				row.BackgroundColor3 = Color3.fromRGB(255, 226, 226)
				TweenService:Create(row, TweenInfo.new(0.25), {BackgroundTransparency = 0.6}):Play()
				call("removeDuck", {target = targetArg(), uid = duck.uid}, {sound = "toggle"})
				task.delay(0.2, refreshInspect)
			end)
		end
	end

	-- Pets, Eier und Premium-Deko: Anzahl mit +/- aendern
	local petCard = section(page, 3, "Pets im Inventar", 96, "✔ = ausgerüstet")
	local petHeading = petCard:FindFirstChildOfClass("TextLabel")
	local petList = Kit.frame({Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = petCard})
	Kit.list(petList, false, 4)
	local eggCard = section(page, 4, "Eier im Inventar", 96, "Brut-Eier, Love Eggs und Pet Eggs")
	local eggList = Kit.frame({Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = eggCard})
	Kit.list(eggList, false, 4)
	local decorCard = section(page, 5, "Premium-Deko im Inventar", 96)
	local decorList = Kit.frame({Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = decorCard})
	Kit.list(decorList, false, 4)

	local function countRow(list: Instance, order: number, name: string, amount: number, permissionSuffix: string, onDelta: (number?) -> ())
		local row = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = order, Parent = list})
		Kit.corner(row, 9)
		Kit.title({Text = name, TextSize = 14, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -330, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row})
		Kit.title({
			Text = "x" .. Format.commas(amount), TextSize = 16, TextColor3 = Color.Orange, TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -234, 0, 0), Size = UDim2.fromOffset(84, 36), Parent = row,
		})
		local buttons = Kit.frame({AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(222, 28), Parent = row})
		Kit.list(buttons, true, 4, Enum.HorizontalAlignment.Right)
		for index, spec in ipairs({{"−1", -1, UI.Card}, {"+1", 1, Color.Green}, {"+10", 10, Color.Green}, {"Alle weg", nil, Color.Red}}) do
			Kit.button({
				Name = "InventoryEdit_" .. permissionSuffix,
				Text = spec[1], Color = spec[3], TextSize = 13, Size = UDim2.fromOffset(index == 4 and 74 or 44, 28), LayoutOrder = index,
				Parent = buttons, Sound = "select",
				OnClick = function()
					onDelta(spec[2])
				end,
			})
		end
	end

	local function emptyRow(list: Instance, text: string)
		Kit.text({Text = text, TextSize = 13, TextColor3 = UI.InkSoft, Size = UDim2.new(1, 0, 0, 30), Parent = list})
	end

	local duckSignature, eggSignature, decorSignature, petSignature = "", "", "", ""
	local function clear(list: Instance)
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function render()
		local info = inspected()
		hint.Visible = info == nil
		hint.Text = isGroup() and "Wähle links einen einzelnen Spieler, um sein Inventar zu sehen." or "Lade Inventar …"
		local canViewInventory = hasPermission("inventory.view")
		head.Visible = info ~= nil and (canViewInventory
			or hasPermission("inventory.removeDuck")
			or hasPermission("inventory.editPets")
			or hasPermission("inventory.editEggs")
			or hasPermission("inventory.editDecor"))
		duckCard.Visible = info ~= nil and (canViewInventory or hasPermission("inventory.removeDuck"))
		petCard.Visible = info ~= nil and (canViewInventory or hasPermission("inventory.editPets"))
		eggCard.Visible = info ~= nil and (canViewInventory or hasPermission("inventory.editEggs"))
		decorCard.Visible = info ~= nil and (canViewInventory or hasPermission("inventory.editDecor"))
		if not info then
			duckSignature, eggSignature, decorSignature, petSignature = "", "", "", ""
			return
		end
		local petCount = 0
		for _, amount in pairs(info.pets or {}) do
			petCount += amount
		end
		local title = TitleData.get(info.title)
		avatar.Image = AvatarPortrait.image(info.userId)
		nameLabel.Text = info.display .. (title and ("  " .. title.emoji .. " " .. title.name) or "")
		subLabel.Text = "@" .. info.name .. " · Hof-Stufe " .. info.plotLevel .. " · " .. #info.ducks .. " Enten · " .. petCount .. " Pets · " .. info.incubating .. " im Brutkasten"
		for _, entry in ipairs(CURRENCIES) do
			money[entry.id].Text = Format.short(info[entry.id] or 0)
		end

		-- Enten nach Seltenheit (selten zuerst), dann Name
		table.sort(info.ducks, function(a: any, b: any): boolean
			local da, db = DuckData.get(a.id), DuckData.get(b.id)
			local ra, rb = RARITY_RANK[da and da.rarity or ""] or 0, RARITY_RANK[db and db.rarity or ""] or 0
			if ra ~= rb then
				return ra > rb
			end
			return (da and da.name or a.id) < (db and db.name or b.id)
		end)
		local parts = {}
		for _, duck in ipairs(info.ducks) do
			table.insert(parts, duck.uid .. (duck.p and "p" or "") .. (duck.s and "s" or "") .. MutationData.key(duck.m))
		end
		local signature = info.userId .. ":" .. table.concat(parts, ",")
		if signature ~= duckSignature then
			duckSignature = signature
			clear(duckList)
			for order, duck in ipairs(info.ducks) do
				duckRow(order, duck, #info.ducks <= 1)
			end
			-- Karte waechst mit der Zahl der Enten (bis 6 Zeilen, danach scrollt die Liste)
			duckCard.Size = UDim2.new(1, -4, 0, 68 + math.clamp(#info.ducks, 1, 6) * 40)
		end
		if duckHeading then
			duckHeading.Text = "Enten (" .. #info.ducks .. ")"
		end

		-- Pets (selten zuerst), ausgeruestete mit Haken
		local equipped = {}
		for _, petId in ipairs(info.petEquip or {}) do
			equipped[petId] = (equipped[petId] or 0) + 1
		end
		local petIds = {}
		for petId, amount in pairs(info.pets or {}) do
			if PetData.get(petId) and amount > 0 then
				table.insert(petIds, petId)
			end
		end
		table.sort(petIds, function(a: string, b: string): boolean
			local pa, pb = PetData.get(a), PetData.get(b)
			local ra, rb = RARITY_RANK[pa.rarity] or 0, RARITY_RANK[pb.rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return pa.name < pb.name
		end)
		local petParts = {}
		for _, petId in ipairs(petIds) do
			table.insert(petParts, petId .. "=" .. info.pets[petId] .. "/" .. (equipped[petId] or 0))
		end
		signature = info.userId .. ":" .. table.concat(petParts, ",")
		if signature ~= petSignature then
			petSignature = signature
			clear(petList)
			for order, petId in ipairs(petIds) do
				local pet = PetData.get(petId)
				local rarity = Rarities.get(pet.rarity)
				local mark = (equipped[petId] or 0) > 0 and "✔ " or ""
				countRow(petList, order, mark .. pet.name .. "  ·  " .. rarity.label, info.pets[petId], "pets", function(delta: number?)
					call("pet", {target = targetArg(), pet = petId, delta = delta, amount = delta == nil and 0 or nil}, {quiet = true})
					task.delay(0.12, refreshInspect)
				end)
			end
			if #petIds == 0 then
				emptyRow(petList, "Keine Pets. Pets gibst du im Tab „Items“.")
			end
			petCard.Size = UDim2.new(1, -4, 0, 56 + math.max(1, #petIds) * 40)
		end
		if petHeading then
			petHeading.Text = "Pets im Inventar (" .. petCount .. ")"
		end

		-- Eier (Brut- und Love-Eier aus info.eggs, Pet Eggs aus info.petEggs)
		local eggOrder = table.clone(EggData.InventoryOrder)
		for _, id in ipairs(PetEggData.AllOrder) do
			table.insert(eggOrder, id)
		end
		local function eggAmountOf(id: string): number
			if PetEggData.get(id) then
				return (info.petEggs or {})[id] or 0
			end
			return info.eggs[id] or 0
		end
		local eggParts, eggRows = {}, 0
		for _, id in ipairs(eggOrder) do
			if eggAmountOf(id) > 0 then
				table.insert(eggParts, id .. "=" .. eggAmountOf(id))
			end
		end
		signature = info.userId .. ":" .. table.concat(eggParts, ",")
		if signature ~= eggSignature then
			eggSignature = signature
			clear(eggList)
			for _, id in ipairs(eggOrder) do
				local amount = eggAmountOf(id)
				if amount > 0 then
					eggRows += 1
					countRow(eggList, eggRows, getEggDisplayName(id), amount, "eggs", function(delta: number?)
						call("setEgg", {target = targetArg(), egg = id, delta = delta, amount = delta == nil and 0 or nil}, {quiet = true})
						task.delay(0.12, refreshInspect)
					end)
				end
			end
			if eggRows == 0 then
				emptyRow(eggList, "Keine Eier im Inventar. Eier gibst du im Tab „Items“.")
			end
			eggCard.Size = UDim2.new(1, -4, 0, 56 + math.max(1, eggRows) * 40)
		end

		-- Premium-Deko
		local decorParts, decorRows = {}, 0
		for id, amount in pairs(info.decor) do
			table.insert(decorParts, id .. "=" .. amount)
		end
		table.sort(decorParts)
		signature = info.userId .. ":" .. table.concat(decorParts, ",")
		if signature ~= decorSignature then
			decorSignature = signature
			clear(decorList)
			for _, def in ipairs(DecorData.Premium) do
				local amount = info.decor[def.id] or 0
				if amount > 0 then
					decorRows += 1
					countRow(decorList, decorRows, def.name, amount, "decor", function(delta: number?)
						call("setDecor", {target = targetArg(), decor = def.id, delta = delta, amount = delta == nil and 0 or nil}, {quiet = true})
						task.delay(0.12, refreshInspect)
					end)
				end
			end
			if decorRows == 0 then
				emptyRow(decorList, "Keine Premium-Deko im Inventar.")
			end
			decorCard.Size = UDim2.new(1, -4, 0, 56 + math.max(1, decorRows) * 40)
		end
	end
	table.insert(inspectListeners, render)
	render()
	return page
end

-- Titel (nur einzelne Spieler) ------------------------------------------------------------------
local function buildTitles(content: Frame): ScrollingFrame
	local page = scrollPage(content, "TitlesPage")
	local hint = Kit.title({
		Text = "", TextSize = 18, TextColor3 = UI.InkSoft, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -4, 0, 120), LayoutOrder = 0, Parent = page,
	})
	local head = Kit.card({Size = UDim2.new(1, -4, 0, 96), LayoutOrder = 1, ClipsDescendants = true, Parent = page}, 16)
	ShopKit.gradient(head, {Color3.fromRGB(255, 246, 230), UI.White}, 90)
	ShopKit.sparkles(head, {Color3.fromRGB(255, 214, 90), Color3.fromRGB(255, 140, 190), Color3.fromRGB(130, 200, 255)}, 10)
	local avatar = Kit.new("ImageLabel", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(68, 68), Parent = head})
	AvatarPortrait.style(avatar, 2)
	local nameLabel = Kit.title({Text = "", TextSize = 20, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(96, 12), Size = UDim2.new(1, -270, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = head})
	local chipSlot = Kit.frame({Position = UDim2.fromOffset(96, 46), Size = UDim2.fromOffset(260, 34), Parent = head})
	local shimmers: {[UIGradient]: number} = {}
	Kit.button({
		Name = "Unequip", Text = "Titel ablegen", Color = Color.Gray, TextSize = 15, Size = UDim2.fromOffset(150, 44),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Parent = head,
		OnClick = function()
			call("equipTitle", {target = targetArg(), id = ""}, {sound = "toggle"})
			task.delay(0.2, refreshInspect)
		end,
	})

	local rows = {}
	for order, def in ipairs(TitleData.List) do
		local card = Kit.card({Size = UDim2.new(1, -4, 0, 78), LayoutOrder = order + 1, ClipsDescendants = true, Parent = page}, 16)
		local scale = Kit.new("UIScale", {Parent = card})
		local stripe = Kit.new("Frame", {BackgroundColor3 = UI.White, BorderSizePixel = 0, Size = UDim2.new(0, 10, 1, 0), Parent = card})
		Kit.new("UIGradient", {Color = ColorSequence.new(def.color, def.color2), Rotation = 90, Parent = stripe})
		local _, gradient = TitlePanel.chip(card, def, {Height = 34, Position = UDim2.fromOffset(24, 10)})
		shimmers[gradient] = order * 0.4
		local status = Kit.text({
			Text = "", TextSize = 12, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(24, 50), Size = UDim2.new(1, -310, 0, 18),
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
		})
		local toggle = Kit.button({
			Name = "Toggle_" .. def.id, Text = "Vergeben", Color = Color.Green, TextSize = 15, Size = UDim2.fromOffset(124, 44),
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -150, 0.5, 0), Parent = card,
			OnClick = function()
				local info = inspected()
				if not info or not def.grantable then
					return
				end
				local has = info.titles and info.titles[def.id] == true
				local response = call("title", {target = targetArg(), id = def.id, on = not has}, {sound = has and "toggle" or false})
				if response and response.ok and not has then
					ShopKit.confetti(content, {def.color, def.color2, UI.White}, 44)
					Sfx.ui("claim")
					scale.Scale = 1.06
					TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
				end
				task.delay(0.2, refreshInspect)
			end,
		})
		local equip = Kit.button({
			Name = "Equip_" .. def.id, Text = "Ausrüsten", Color = def.color, TextSize = 15, Size = UDim2.fromOffset(124, 44),
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Parent = card,
			OnClick = function()
				local info = inspected()
				if not info or not (info.titles and info.titles[def.id]) or info.title == def.id then
					return
				end
				call("equipTitle", {target = targetArg(), id = def.id}, {sound = "claim"})
				task.delay(0.2, refreshInspect)
			end,
		})
		rows[def.id] = {status = status, toggle = toggle, equip = equip}
	end

	local shownChip = "?"
	local function render()
		local info = inspected()
		hint.Visible = info == nil
		hint.Text = isGroup() and "Titel gibt es nur für einzelne Spieler. Wähle links einen Spieler." or "Lade Titel …"
		head.Visible = info ~= nil
		for _, def in ipairs(TitleData.List) do
			local row = rows[def.id]
			row.status.Parent.Visible = info ~= nil
		end
		if not info then
			return
		end
		local current = TitleData.get(info.title)
		avatar.Image = AvatarPortrait.image(info.userId)
		nameLabel.Text = info.display .. "  ·  @" .. info.name
		local chipKey = info.userId .. ":" .. (info.title or "")
		if chipKey ~= shownChip then
			shownChip = chipKey
			for gradient in pairs(shimmers) do
				if gradient.Parent and gradient.Parent.Parent == chipSlot then
					shimmers[gradient] = nil
				end
			end
			chipSlot:ClearAllChildren()
			if current then
				local chipFrame, gradient = TitlePanel.chip(chipSlot, current, {Height = 34})
				shimmers[gradient] = 0
				local pop = Kit.new("UIScale", {Scale = 1.5, Parent = chipFrame})
				TweenService:Create(pop, TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()
			else
				Kit.text({Text = "trägt keinen Titel", TextSize = 15, TextColor3 = UI.InkSoft, Size = UDim2.fromScale(1, 1), Parent = chipSlot})
			end
		end
		for _, def in ipairs(TitleData.List) do
			local row = rows[def.id]
			local has = info.titles and info.titles[def.id] == true
			local wearing = info.title == def.id and has
			row.status.Text = has and (wearing and "✓ Trägt diesen Titel" or "✓ Hat diesen Titel") or ("Noch nicht · " .. def.how)
			row.status.TextColor3 = has and UI.Success or UI.InkSoft
			-- setEnabled faerbt den Knopf zurueck, darum zuerst aktivieren und dann umfaerben
			if not def.grantable then
				row.toggle.setEnabled(false)
				row.toggle.setText("Automatisch")
			else
				row.toggle.setEnabled(true)
				row.toggle.setText(has and "Entfernen" or "Vergeben")
				row.toggle.setColor(has and Color.Red or Color.Green)
			end
			if wearing then
				row.equip.setEnabled(true)
				row.equip.setText("✓ Trägt ihn")
				row.equip.setColor(UI.Success)
			else
				row.equip.setEnabled(has)
				row.equip.setText(has and "Ausrüsten" or "Gesperrt")
			end
		end
	end
	table.insert(inspectListeners, render)
	RunService.RenderStepped:Connect(function()
		if not page.Visible then
			return
		end
		local t = os.clock()
		for gradient, phase in pairs(shimmers) do
			if gradient.Parent then
				gradient.Offset = Vector2.new(((t * 0.5 + phase) % 2) - 1, 0)
			else
				shimmers[gradient] = nil
			end
		end
	end)
	render()
	return page
end

-- Moderation (nur einzelne Spieler): verwarnen, kicken, sperren ----------------------------------
local function buildModeration(content: Frame)
	local page=scrollPage(content,"ModerationPage")

	local hint=Kit.title(
		{
			Text="Verwarnen, Kicken und Sperren gibt es nur für einzelne Spieler. Wähle links einen Spieler.",
			TextSize=18,
			TextColor3=UI.InkSoft,
			TextWrapped=true,
			TextXAlignment=Enum.TextXAlignment.Center,
			Size=UDim2.new(1,-4,0,100),
			LayoutOrder=0,
			Parent=page
		}
	)

	local card=section(page,1,"Moderation",175)

	local who=Kit.text(
		{Text="",
			TextColor3=UI.InkSoft,
			TextSize=14,
			TextXAlignment=Enum.TextXAlignment.Right,
			Position=UDim2.fromOffset(145,12),
			Size=UDim2.new(1,-162,0,22),
			Parent=card
		}
	)

	local reason=Kit.new("TextBox",{Name="Reason",Text="",PlaceholderText="Grund (max. 160 Zeichen)",ClearTextOnFocus=false,
		FontFace=Theme.Font.Bold,TextSize=16,TextColor3=UI.Ink,BackgroundColor3=UI.Sunk,
		Position=UDim2.fromOffset(16,45),Size=UDim2.new(1,-32,0,48),Parent=card})
	Kit.corner(reason,10)
	local function submit(kick)
		local id,name,message=targetArg(),targetName(),reason.Text
		local other=targetInfo()
		if type(id) ~= "number" or id == LocalPlayer.UserId
			or not canModerateTargetInfo(other, kick and "kick" or nil) then
			Hud.notify(kick
				and "Du darfst nur Spieler mit niedrigerem Rang kicken (oder brauchst moderation.kick.bypass)."
				or "Du darfst nur Spieler mit niedrigerem Rang verwarnen.", "error")
			return
		end
		local function send()
			local response=call(kick and "kick" or "warnPlayer",{target=id,reason=message})
			if response and response.ok then
				if targetArg()==id and reason.Text==message then reason.Text="" end
				task.spawn(refreshInfo)
			end
		end
		if kick then Panels.confirm(name.." wirklich aus dem Server kicken?","Kicken",send) else send() end
	end
	for i,label in {"Privat verwarnen","Kicken"} do
		Kit.button({Name=i==1 and "WarnPlayer" or "KickPlayer",Text=label,Color=i==1 and Color.Orange or Color.Red,
			Position=UDim2.new((i-1)*.5,i==1 and 16 or 4,0,105),Size=UDim2.new(.5,-20,0,48),Parent=card,OnClick=function() submit(i==2) end})
	end
	local bans = section(page,2,"Spieler sperren",210)
	local days, durationLabel = 1, "1 Tag"
	local choices = {}
	local durations = Kit.frame({Position=UDim2.fromOffset(16,42),Size=UDim2.new(1,-32,0,40),Parent=bans})
	Kit.list(durations,true,5)
	for i,option in ipairs({{1,"1 Tag"},{3,"3 Tage"},{7,"7 Tage"},{14,"14 Tage"},{30,"30 Tage"},{-1,"Permanent"}}) do
		local value,label = option[1],option[2]
		choices[value]=Kit.button({Name="Duration_"..value,Text=label,TextSize=15,LayoutOrder=i,
			Color=value==1 and Color.Indigo or UI.Card,Size=UDim2.fromOffset(value==-1 and 103 or 72,38),Parent=durations,
			OnClick=function()
				days,durationLabel=value,label
				for key,button in pairs(choices) do button.setColor(key==days and Color.Indigo or UI.Card) end
			end})
	end
	local presets=Kit.frame({Position=UDim2.fromOffset(16,90),Size=UDim2.new(1,-32,0,38),Parent=bans})
	Kit.list(presets,true,6)
	local banReason=Kit.new("TextBox",{Name="BanReason",Text="",PlaceholderText="Sperrgrund auswählen oder eingeben",ClearTextOnFocus=false,
		FontFace=Theme.Font.Bold,TextSize=15,TextColor3=UI.Ink,BackgroundColor3=UI.Sunk,
		Position=UDim2.fromOffset(16,144),Size=UDim2.new(1,-178,0,48),Parent=bans})
	Kit.corner(banReason,10)
	for i,rule in ipairs({"Cheating","Belästigung","Spam"}) do
		Kit.button({Text=rule,TextSize=14,Color=UI.Card,Size=UDim2.fromOffset(115,36),LayoutOrder=i,Parent=presets,
			OnClick=function() banReason.Text=rule end})
	end
	Kit.button({Name="BanPlayer",Text="Sperren",Color=Color.Red,TextSize=16,AnchorPoint=Vector2.new(1,0),
		Position=UDim2.new(1,-16,0,144),Size=UDim2.fromOffset(138,48),Parent=bans,OnClick=function()
			local id,name,selectedDays,message=targetArg(),targetName(),days,banReason.Text
			local other=targetInfo()
			if type(id) ~= "number" or id == LocalPlayer.UserId
				or not canModerateTargetInfo(other, "ban") then
				Hud.notify("Du darfst nur Spieler mit niedrigerem Rang bannen (oder brauchst moderation.ban.bypass).", "error")
				return
			end
			if not message:match("%S") then Hud.notify("Bitte gib einen Grund ein.","error") return end
			if (utf8.len(message) or 161)>160 then Hud.notify("Maximal 160 Zeichen.","error") return end
			Panels.confirm(name.." · "..durationLabel.."\n"..message,"Sperren",function()
				local response=call("ban",{target=id,days=selectedDays,reason=message})
				if response and response.ok then
					if targetArg()==id and banReason.Text==message then banReason.Text="" end
					task.spawn(refreshInfo)
				end
			end)
		end})

	local unbanCard = section(page, 4, "Spieler entsperren", 118, "per User-ID")
	local unbanField = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -200, 0, 50), Parent = unbanCard})
	Kit.corner(unbanField, 12)
	Kit.stroke(unbanField, UI.Line, 2)
	local unbanBox = Kit.new("TextBox", {
		Name = "UnbanId", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
		FontFace = Theme.Font.Bold, TextSize = 17, TextColor3 = UI.Ink, TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "User-ID eingeben …", PlaceholderColor3 = UI.InkFaint, Text = "", ClearTextOnFocus = false,
		ClipsDescendants = true, Parent = unbanField,
	})
	Kit.button({
		Name = "Unban", Text = "Entsperren", Color = Color.Green, TextSize = 19, Size = UDim2.fromOffset(168, 50),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 46), Parent = unbanCard,
		OnClick = function()
			local digits = unbanBox.Text:match("^%s*(%d+)%s*$")
			local id = digits and tonumber(digits)
			if not id then
				Hud.notify("Gib eine gültige User-ID ein.", "error")
				return
			end
			Panels.confirm("User-ID " .. id .. " wirklich entsperren?", "Entsperren", function()
				local response = call("unban", {userId = id})
				if response and response.ok then
					unbanBox.Text = ""
					task.spawn(refreshInfo)
				end
			end)
		end,
	})


	local history=section(page,3,"Verlauf auf diesem Server",82)
	local log=Kit.text({Text="",TextSize=14,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
		TextColor3=UI.Ink,Position=UDim2.fromOffset(16,43),Size=UDim2.new(1,-32,1,-48),Parent=history})
	local previous=state.target

	-- Gefahrenzone (nur einzelne Spieler)
	local danger = section(page, 5, "Gefahrenzone", 100, "nur einzelne Spieler", UI.Danger)
	Kit.text({
		Text = "Setzt Coins, Enten, Eier, Upgrades und Hof auf den Start zurück. Einstellungen bleiben erhalten.",
		TextSize = 13, TextColor3 = UI.InkSoft, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -240, 0, 48), Parent = danger,
	})
	Kit.button({
		Name = "Reset", Text = "Spielstand zurücksetzen", Color = Color.Red, TextSize = 16, Size = UDim2.fromOffset(206, 52),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 34), Parent = danger,
		OnClick = function()
			if isGroup() then
				Hud.notify("Zurücksetzen geht nur für einen einzelnen Spieler.", "error")
				return
			end
			Panels.confirm("Spielstand von " .. targetName() .. " wirklich komplett zurücksetzen? Das lässt sich nicht rückgängig machen.", "Zurücksetzen", function()
				call("reset", {target = targetArg()})
				task.delay(0.3, refreshInfo)
			end)
		end,
	})

	table.insert(listeners,function()
		if previous~=state.target then reason.Text="" banReason.Text="" previous=state.target end
		local single=not isGroup()
		hint.Visible = not single
		card.Visible = single and hasAnyPermission({"moderation.warn", "moderation.kick"})
		bans.Visible = single and hasPermission("moderation.ban")
		danger.Visible = single and hasPermission("moderation.reset")
		unbanCard.Visible = hasPermission("moderation.unban")
		who.Text=targetName()
		local lines={}
		for _,item in ipairs(state.moderation) do
			local action = item.kind=="ban" and (item.days==-1 and "Ban ∞" or ("Ban "..tostring(item.days).."d")) or (item.kind=="kick" and "Kick" or (item.kind=="unban" and "Unban" or "⚠"))
			table.insert(lines,string.format("%s UTC   %s   %s @%s → @%s",os.date("!%H:%M",item.at),action,item.role or "Admin",item.actor,item.target))
		end
		history.Size=UDim2.new(1,-2,0,62+math.max(1,#lines)*21)
		log.Text=#lines>0 and table.concat(lines,"\n") or "Noch keine Maßnahmen."
	end)
	return page
end

-- Perms: Raenge und einzelne Rechte eines Spielers (live, auch offline) ---------------------------
local PERM_GROUP_LABELS = {
	currency = "Währung", items = "Items", paid = "Paid", inventory = "Inventar", titles = "Titel",
	moderation = "Moderation", control = "Steuern", abuse = "Abuse", target = "Ziele",
	perms = "Perms (nicht in * enthalten)",
}

-- Ein/Aus-Schalter fuer eine Zeile
local function makeSwitch(parent: Instance, name: string, color: Color3, onToggle: (boolean) -> ()): any
	local button = Kit.new("TextButton", {
		Name = name, AutoButtonColor = false, Text = "", BackgroundColor3 = UI.Disabled,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(52, 26), Parent = parent,
	})
	Kit.round(button)
	local knob = Kit.new("Frame", {
		BackgroundColor3 = UI.White, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(20, 20), Parent = button,
	})
	Kit.round(knob)
	local on, enabled = false, true
	local api = {}
	function api.paint(value: boolean)
		on = value
		TweenService:Create(button, Theme.Motion.Hover, {BackgroundColor3 = value and color or UI.Disabled}):Play()
		TweenService:Create(knob, Theme.Motion.Hover, {Position = value and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)}):Play()
	end
	function api.setEnabled(value: boolean)
		enabled = value
		button.BackgroundTransparency = value and 0 or 0.55
		knob.BackgroundTransparency = value and 0 or 0.4
	end
	button.Activated:Connect(function()
		if not enabled then
			Hud.notify("Das darfst du bei diesem Spieler nicht ändern.", "error")
			return
		end
		local value = not on
		Sfx.ui("toggle", value)
		api.paint(value)
		onToggle(value)
	end)
	return api
end

local function buildPerms(content: Frame): ScrollingFrame
	local page = scrollPage(content, "PermsPage")
	local hint = Kit.title({
		Text = "", TextSize = 18, TextColor3 = UI.InkSoft, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -4, 0, 120), LayoutOrder = 0, Parent = page,
	})

	-- Kopf: Spieler
	local head = Kit.card({Size = UDim2.new(1, -4, 0, 100), LayoutOrder = 1, Parent = page}, 16)
	ShopKit.gradient(head, {Color3.fromRGB(240, 236, 255), UI.White}, 90)
	local avatar = Kit.new("ImageLabel", {BackgroundColor3 = UI.Sunk, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(72, 72), Parent = head})
	AvatarPortrait.style(avatar, 2)
	local nameLabel = Kit.title({
		Text = "", TextSize = 22, FontFace = Theme.Font.Display, Position = UDim2.fromOffset(100, 10), Size = UDim2.new(1, -114, 0, 28),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = head,
	})
	local subLabel = Kit.text({
		Text = "", TextSize = 13, TextColor3 = UI.InkSoft, Position = UDim2.fromOffset(100, 40), Size = UDim2.new(1, -114, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = head,
	})
	local noteLabel = Kit.text({
		Text = "", TextSize = 12, TextColor3 = UI.InkSoft, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(100, 60), Size = UDim2.new(1, -114, 0, 34), Parent = head,
	})

	local function current(): any
		local info = state.permsInfo
		if info and not isGroup() and info.userId == targetArg() then
			return info
		end
		return nil
	end

	-- Raenge
	local ranksCard = section(page, 2, "Ränge", 120, nil)
	local rankList = Kit.frame({
		Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = ranksCard,
	})
	Kit.list(rankList, false, 4)
	Kit.button({
		Name = "PermsAllRanks", Text = "Alle Ränge geben", Color = Color.Purple, TextSize = 15, Size = UDim2.fromOffset(180, 34),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 7), Parent = ranksCard,
		OnClick = function()
			local info = current()
			if not info then
				return
			end
			Panels.confirm("Alle Ränge, die du vergeben darfst, an " .. info.name .. " geben?", "Alle Ränge geben", function()
				call("permsAllRanks", {target = targetArg()})
				task.delay(0.15, function()
					refreshPerms(true)
				end)
			end)
		end,
	})

	-- Einzelne Rechte
	local permsCard = section(page, 3, "Berechtigungen", 120, "Schalter = Recht an/aus (live)")
	local permList = Kit.frame({
		Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = permsCard,
	})
	Kit.list(permList, false, 4)

	local rankRows: {[string]: any} = {}
	local permRows: {[string]: any} = {}
	local rankKey, permKey = "", ""
	local function clear(listFrame: Instance)
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function render()
		local info = current()
		hint.Visible = info == nil
		hint.Text = isGroup() and "Perms gibt es nur für einzelne Spieler. Wähle links einen Spieler oder gib eine User-ID ein." or "Lade Perms …"
		head.Visible = info ~= nil
		local canRanks = hasPermission("perms.ranks") or hasPermission("perms.all")
		local canPerms = hasPermission("perms.permissions") or hasPermission("perms.all")
		ranksCard.Visible = info ~= nil and canRanks
		permsCard.Visible = info ~= nil and canPerms
		if not info then
			rankKey, permKey = "", ""
			return
		end

		avatar.Image = AvatarPortrait.image(info.userId)
		nameLabel.Text = info.name
		subLabel.Text = "ID " .. info.userId .. (info.highest and (" · höchster Rang: " .. info.highest) or " · kein Rang")
		if info.protected then
			noteLabel.Text = "Owner/Co-Owner: Rechte sind fest im Code und können nicht geändert werden."
		elseif info.userId == game.Players.LocalPlayer.UserId then
			noteLabel.Text = "Eigener Account: Nur Extra-Permissions sind änderbar; eigene Ränge und perms.* bleiben gesperrt."
		elseif info.manageable then
			noteLabel.Text = "Du darfst diesen Spieler verwalten."
		else
			noteLabel.Text = "Dieser Spieler hat einen gleichen oder höheren Rang – du kannst nichts ändern."
		end
		local editable = info.manageable == true and info.protected ~= true
		local ranksEditable = info.rankManageable == true and info.protected ~= true

		-- Raenge: Zeilen nur neu bauen, wenn sich Spieler/Rangliste aendern, sonst Werte aktualisieren
		local rankIds = {}
		for _, rank in ipairs(info.ranks) do
			table.insert(rankIds, rank.id)
		end
		local newRankKey = info.userId .. ":" .. table.concat(rankIds, ",")
		if newRankKey ~= rankKey then
			rankKey = newRankKey
			clear(rankList)
			table.clear(rankRows)
			for order, rank in ipairs(info.ranks) do
				local row = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = order, Parent = rankList})
				Kit.corner(row, 9)
				local label = Kit.title({
					Text = "", TextSize = 15, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -150, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
				})
				local tag = Kit.text({
					Text = "", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -72, 0, 0), Size = UDim2.fromOffset(100, 38), Parent = row,
				})
				local switch = makeSwitch(row, "PermsRank_" .. rank.id, Color.Indigo, function(value: boolean)
					call("permsRank", {target = targetArg(), rank = rank.id, on = value}, {sound = false})
					task.delay(0.15, function()
						refreshPerms(true)
					end)
				end)
				rankRows[rank.id] = {label = label, tag = tag, switch = switch}
			end
			ranksCard.Size = UDim2.new(1, -4, 0, 62 + #info.ranks * 42)
		end
		for _, rank in ipairs(info.ranks) do
			local row = rankRows[rank.id]
			if row then
				row.label.Text = rank.display .. "  ·  Prio " .. rank.priority
				row.tag.Text = (editable and not rank.grantable) and "zu hoch" or ""
				row.tag.TextColor3 = UI.InkSoft
				row.switch.paint(rank.has == true)
				row.switch.setEnabled(ranksEditable and rank.grantable == true)
			end
		end

		-- Einzelne Rechte, nach Gruppen sortiert
		local newPermKey = info.userId .. ":" .. #info.perms
		if newPermKey ~= permKey then
			permKey = newPermKey
			clear(permList)
			table.clear(permRows)
			local group, order, groups, rows = nil, 0, 0, 0
			for _, perm in ipairs(info.perms) do
				local groupName = perm.id:match("^([^.]+)%.") or perm.id
				if groupName ~= group then
					group = groupName
					order += 1
					groups += 1
					Kit.title({
						Text = PERM_GROUP_LABELS[groupName] or groupName, TextSize = 14, TextColor3 = UI.InkSoft,
						Size = UDim2.new(1, 0, 0, 20), LayoutOrder = order, Parent = permList,
					})
				end
				order += 1
				rows += 1
				local row = Kit.new("Frame", {BackgroundColor3 = UI.Sunk, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = order, Parent = permList})
				Kit.corner(row, 9)
				local label = Kit.title({
					Text = perm.id, TextSize = 14, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -170, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
				})
				local tag = Kit.text({
					Text = "", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -72, 0, 0), Size = UDim2.fromOffset(100, 34), Parent = row,
				})
				local switch = makeSwitch(row, "PermsPerm_" .. perm.id, Color.Green, function(value: boolean)
					call("permsSetEnabled", {target = targetArg(), permission = perm.id, on = value}, {sound = false})
					task.delay(0.15, function()
						refreshPerms(true)
					end)
				end)
				permRows[perm.id] = {label = label, tag = tag, switch = switch}
			end
			permsCard.Size = UDim2.new(1, -4, 0, 62 + groups * 24 + rows * 38)
		end
		for _, perm in ipairs(info.perms) do
			local row = permRows[perm.id]
			if row then
				row.switch.paint(perm.on == true)
				row.switch.setEnabled(editable and perm.grantable == true)
				if perm.id:match("^perms%.") then
					row.tag.Text = "Nur intern"
					row.tag.TextColor3 = UI.InkSoft
				elseif perm.extra == true then
					row.tag.Text = "Extra"
					row.tag.TextColor3 = Color.Orange
				elseif perm.extra == false then
					row.tag.Text = "Entzogen"
					row.tag.TextColor3 = Color.Red
				elseif perm.on then
					row.tag.Text = "über Rang"
					row.tag.TextColor3 = UI.InkSoft
				else
					row.tag.Text = ""
				end
			end
		end
	end

	local busy, again = false, false
	refreshPerms = function(force: boolean?)
		if isGroup() then
			state.permsInfo = nil
		elseif busy then
			again = true
			return
		else
			busy = true
			local first = force == true
			repeat
				again = false
				local response = call("permsInfo", {target = targetArg(), refresh = first}, {quiet = true})
				first = false
				state.permsInfo = (response and response.ok) and response or nil
			until not again
			busy = false
		end
		render()
	end

	-- Beim Ziel-Wechsel sofort laden, sonst alle paar Sekunden aktualisieren
	local lastTarget: any = nil
	local tickCount = 0
	table.insert(listeners, function()
		if not page.Visible or not Panels.isOpen("Admin") then
			return
		end
		tickCount += 1
		local target = isGroup() and "group" or targetArg()
		if target ~= lastTarget then
			lastTarget = target
			refreshPerms(true)
		elseif tickCount % 3 == 0 then
			refreshPerms(false)
		end
	end)
	render()
	return page
end

-- Aufbau ---------------------------------------------------------------------------------------
local function build()
	local panel = Panels.create("Admin", "Admin-Panel", ADMIN_COLOR)
	local content = panel.content
	buildTargets(content, panel.palette)
	local pages = {
		coins = buildCoins(content),
		items = buildItems(content),
		paid = buildPaid(content),
		inventory = buildInventory(content),
		titles = buildTitles(content),
		moderation = buildModeration(content),
		control = buildControl(content),
		abuse = buildAbuse(content),
		perms = buildPerms(content),
	}
	local tabs = Kit.new("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = 3, Name = "TabHolder", Position = UDim2.fromOffset(244, 0), Size = UDim2.fromOffset(604, 50), Parent = content})
	local currentTab = "coins"
	-- Tabs, die Spielerdaten vom Server laden muessen
	local NEEDS_INSPECT = {inventory = true, titles = true, paid = true}
	local selectTab = Panels.tabs(tabs, {
		{"coins", "Währung", 88}, {"items", "Items", 65}, {"paid", "Paid", 64}, {"inventory", "Inventar", 84},
		{"titles", "Titel", 64}, {"moderation", "Moderation", 104}, {"control", "Steuern", 84}, 
		{"abuse", "Abuse", 72}, {"perms", "Perms", 72},
	}, ADMIN_COLOR, function(id: string)
		currentTab = id
		for key, page in pairs(pages) do
			page.Visible = key == id
		end
		if NEEDS_INSPECT[id] then
			task.spawn(refreshInspect)
		end
		if id == "perms" then
			task.spawn(refreshPerms, true)
		end
	end)

	-- Jede Seite und jeder Aktionsknopf wird anhand der vom Server gelieferten Rechte gefiltert.
	local TAB_LABELS = {
		coins = "Währung", items = "Items", paid = "Paid", inventory = "Inventar",
		titles = "Titel", moderation = "Moderation", control = "Steuern",
		abuse = "Abuse", perms = "Perms",
	}
	local function anyCurrencyPermission(): boolean
		return hasAnyPermission({"currency.give", "currency.take", "currency.set"})
	end
	local function anyItemPermission(): boolean
		return hasAnyPermission({
			"items.egg",
			"items.duck",
			"items.exclusive_duck",
			"items.pet",
			"items.unlock",
			"items.restock",
		})
	end
	local function anyInventoryPermission(): boolean
		return hasAnyPermission({"inventory.view", "inventory.removeDuck", "inventory.editPets", "inventory.editEggs", "inventory.editDecor"})
	end
	local function anyPaidPermission(): boolean
		return hasAnyPermission({"paid.give", "paid.take", "paid.preview"})
	end
	local function anyControlPermission(): boolean
		return hasAnyPermission({
			"control.fly", "control.noclip", "control.freeze", "control.speed", "control.jump", "control.size",
			"control.bring", "control.goto", "control.plot", "control.hub", "control.respawn",
			"control.launch", "control.normal",
		})
	end
	local function anyAbusePermission(): boolean
		return hasAnyPermission({
			"abuse.event", "abuse.coinRain", "abuse.duckRain", "abuse.party", "abuse.bringAll",
			"abuse.announce", "abuse.time", "abuse.music",
		})
	end
	local function permissionForButton(button: GuiButton): boolean?
		local name = button.Name
		if name == "Target_global" then return hasPermission("target.global") end
		if name == "Target_all" then return hasPermission("target.server") end
		if name == "Preset" or name:match("^Preset%d+$") then return anyCurrencyPermission() end
		if name:match("^Coins_give$") then return hasPermission("currency.give") end
		if name:match("^Coins_take$") then return hasPermission("currency.take") end
		if name:match("^Coins_set$") then return hasPermission("currency.set") end
		if name:match("^Currency_") then return anyCurrencyPermission() end
		if name:match("^Egg_") or name == "GiveEggs" then return hasPermission("items.egg") end


		if name:match("^Duck_") then
			local duckId = name:sub(6)
			local def = DuckData.get(duckId)

			if def and def.rarity == "Exclusive" then
				return hasPermission("items.exclusive_duck")
			end

			return hasPermission("items.duck")
		end

		if name:match("^GiveMutation_") then return hasPermission("items.duck") end

		if name == "GiveDuck" then
			return hasAnyPermission({
				"items.duck",
				"items.exclusive_duck",
			})
		end

		if name:match("^Pet_") or name == "GivePet" then return hasPermission("items.pet") end
		if name:match("^Unlock_") then return hasPermission("items.unlock") end
		if name == "Restock" then return hasPermission("items.restock") end
		if name == "PassMode_give" then return hasPermission("paid.give") end
		if name == "PassMode_take" then return hasPermission("paid.take") end
		if name == "PassPreview" then return hasPermission("paid.preview") end
		if name:match("^Pass_") then return hasAnyPermission({"paid.give", "paid.take"}) end
		if name == "Remove" then return hasPermission("inventory.removeDuck") end
		if name:match("^InventoryEdit_pets$") then return hasPermission("inventory.editPets") end
		if name:match("^InventoryEdit_eggs$") then return hasPermission("inventory.editEggs") end
		if name:match("^InventoryEdit_decor$") then return hasPermission("inventory.editDecor") end
		if name == "Unequip" or name:match("^Equip_") then return hasPermission("titles.equip") end
		if name:match("^Toggle_") then return hasPermission("titles.grant") end
		if name == "WarnPlayer" then return hasPermission("moderation.warn") end
		if name == "KickPlayer" then return hasPermission("moderation.kick") end
		if name:match("^Duration_") or name == "BanPlayer" then return hasPermission("moderation.ban") end
		if name == "Reset" then return hasPermission("moderation.reset") end
		if name:match("^Switch_") then return hasPermission("control." .. name:sub(8)) end
		if name:match("^Action%d+$") then
			local actionPermissions = {
				[1] = "control.bring", [2] = "control.goto", [3] = "control.plot",
				[4] = "control.hub", [5] = "control.respawn", [6] = "control.launch",
				[7] = "control.normal",
			}
			return hasPermission(actionPermissions[tonumber(name:match("%d+"))] or "")
		end
		if name:match("^Event_") or name == "EventStop" or name:match("^MEvent_") or name == "MEventStopAll" then return hasPermission("abuse.event") end
		if name == "CoinRain" then return hasPermission("abuse.coinRain") end
		if name == "DuckRain" then return hasPermission("abuse.duckRain") end
		if name == "Party" then return hasPermission("abuse.party") end
		if name == "BringAll" then return hasPermission("abuse.bringAll") end
		if name == "Announce" then return hasPermission("abuse.announce") end
		if name:match("^Time_") then return hasPermission("abuse.time") end
		if name == "MusicPlay" or name == "MusicStop" then return hasPermission("abuse.music") end

		if name == "Unban" then return hasPermission("moderation.unban") end
		if name:match("^PermsRank_") or name == "PermsAllRanks" then
			return hasPermission("perms.ranks") or hasPermission("perms.all")
		end
		if name:match("^PermsPerm_") then
			return hasPermission("perms.permissions") or hasPermission("perms.all")
		end

		return nil
	end

	applyPermissionVisibility = function()
		local pageAllowed = {
			coins = anyCurrencyPermission(),
			items = anyItemPermission(),
			-- Im Paid-Tab liegen auch die Freischalten-/Restock-Aktionen.
			paid = anyPaidPermission() or hasPermission("items.unlock") or hasPermission("items.restock"),
			inventory = anyInventoryPermission(),
			titles = hasAnyPermission({"titles.grant", "titles.equip"}),
			moderation = hasAnyPermission({"moderation.warn", "moderation.kick", "moderation.ban", "moderation.unban", "moderation.reset"}),
			control = anyControlPermission(),
			abuse = anyAbusePermission(),
			perms = hasAnyPermission({"perms.ranks", "perms.permissions", "perms.all"}),
		}
		for id, page in pairs(pages) do
			page.Visible = id == currentTab and pageAllowed[id] == true
		end

		-- Panels.tabs kann je nach Kit-Version die Tab-ID als Name oder den Anzeigenamen als Text verwenden.
		for _, object in ipairs(tabs:GetDescendants()) do
			if object:IsA("GuiButton") then
				local id = object.Name:lower()
				for tabId, label in pairs(TAB_LABELS) do
					if id == tabId or id == ("tab_" .. tabId) or (object:IsA("TextButton") and object.Text == label) then
						object.Visible = pageAllowed[tabId] == true
						break
					end
				end
			end
		end

		-- Aktionsknöpfe mit zugeordnetem Permission-Key ausblenden.
		for _, object in ipairs(content:GetDescendants()) do
			if object:IsA("GuiButton") then
				local allowed = permissionForButton(object)
				if allowed ~= nil then
					object.Visible = allowed
				end
			end
		end

		if not pageAllowed[currentTab] then
			local fallback = nil
			for _, id in ipairs({"coins", "items", "paid", "inventory", "titles", "moderation", "control", "abuse", "perms"}) do
				if pageAllowed[id] then
					fallback = id
					break
				end
			end
			if fallback then
				currentTab = fallback
				selectTab(fallback)
			end
		end
	end
	applyPermissionVisibility()
	-- Inventar/Titel/Paid: bei jedem Ziel-Wechsel und alle 2 Sekunden neu laden, solange der Tab offen ist
	table.insert(listeners, function()
		if Panels.isOpen("Admin") and (NEEDS_INSPECT[currentTab] or (currentTab == "coins" and isOfflineTarget())) then
			refreshInspect()
		end
	end)
	local polling = 0
	panel.onOpen = function()
		selectTab(currentTab)
		if applyPermissionVisibility then
			applyPermissionVisibility()
		end
		notifyListeners()
		polling += 1
		local token = polling
		task.spawn(function()
			while token == polling and Panels.isOpen("Admin") do
				refreshInfo()
				task.wait(2)
			end
		end)
	end
	panel.onClose = function()
		polling += 1
	end
	Hud.addMenu({id = "Admin", icon = "crown", label = "Admin", color = ADMIN_COLOR, divider = true}, 10)
end

function AdminPanel.init()
	local built = false
	local function tryBuild()
		if built or LocalPlayer:GetAttribute("BreedAdminPanel") ~= true then
			return
		end
		built = true
		local ok, err = pcall(build)
		if not ok then
			warn("[Admin] Panel konnte nicht gebaut werden: " .. tostring(err))
		end
	end
	LocalPlayer:GetAttributeChangedSignal("BreedAdminPanel"):Connect(tryBuild)
	tryBuild()
end

return AdminPanel