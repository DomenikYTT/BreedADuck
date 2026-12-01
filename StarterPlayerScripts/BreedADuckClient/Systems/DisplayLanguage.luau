local Players = game:GetService("Players")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("BreedADuck"):WaitForChild("Shared")
-- Übersetzt automatisch alle Texte in der PlayerGui, im Workspace (Schilder, Billboards,
-- ProximityPrompts) und im Rucksack. Erkannt werden Schlüssel, fertige Texte in jeder
-- Sprache und Vorlagen mit {1}, {2} … (siehe Shared > DisplayText).
-- Ausnahme: Objekte mit dem Attribut "VerbatimText" = true bleiben unverändert.
local Localization = require(shared.DisplayText)
local DisplayText = require(shared.DisplayText)
-- ScreenGuis, die nicht übersetzt werden sollen (fremde Systeme).
local SKIP_GUIS = {Freecam = true, Chat = true, BubbleChat = true, TouchGui = true}
local bindings = {}
local started = false

local function render(binding)
	local obj = binding.object
	local value = DisplayText.render(binding.source, binding.rich and obj.RichText)
	binding.output = value
	if obj[binding.property] ~= value then obj[binding.property] = value end
end

local function bind(obj, property, rich)
	local binding = {object=obj,property=property,rich=rich,source=obj[property]}
	local list = bindings[obj]
	if not list then list = {} bindings[obj] = list end
	table.insert(list,binding)
	binding.connection = obj:GetPropertyChangedSignal(property):Connect(function()
		local value = obj[property]
		if value ~= binding.output then
			binding.source = value
			render(binding)
		end
	end)
	render(binding)
end

local function watch(obj)
	if bindings[obj] or obj.Name == "PlayerAnnouncement" or obj:GetAttribute("VerbatimText") then return end
	if obj:IsA("TextBox") then
		obj.AutoLocalize = false
		bind(obj,"PlaceholderText",false)
	elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
		obj.AutoLocalize = false
		bind(obj,"Text",true)
	elseif obj:IsA("ProximityPrompt") and obj.Style ~= Enum.ProximityPromptStyle.Custom then
		obj.AutoLocalize = false
		bind(obj,"ActionText",false)
		bind(obj,"ObjectText",false)
	elseif obj:IsA("Tool") then
		bind(obj,"ToolTip",false)
	end
end

local function unwatch(obj)
	local list = bindings[obj]
	if list then
		for _, binding in list do binding.connection:Disconnect() end
		bindings[obj] = nil
	end
end
local function track(root,gameGui)
	local function added(obj)
		if gameGui then
			if not (obj:IsA("GuiObject") or obj:IsA("Tool")) then return end
			local top = obj
			while top.Parent and top.Parent ~= root do top = top.Parent end
			if SKIP_GUIS[top.Name] or top:GetAttribute("VerbatimText") then return end
		end
		watch(obj)
	end
	root.DescendantAdded:Connect(added)
	root.DescendantRemoving:Connect(unwatch)
	for _,obj in root:GetDescendants() do added(obj) end
end
return function()
	if started then return end
	started = true
	local player = Players.LocalPlayer
	track(player:WaitForChild("PlayerGui"),true)
	track(workspace,false)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then track(backpack,false) end
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then track(child,false) end
	end)
	Localization.onChanged(function()
		for _, list in bindings do
			for _, binding in list do render(binding) end
		end
	end)
end