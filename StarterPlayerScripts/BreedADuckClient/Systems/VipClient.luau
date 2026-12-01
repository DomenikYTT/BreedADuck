-- VIP und Titel im Client: Chat-Tag ([👑 Owner], [💎 VIP] ...), schimmernde Titel-Chips ueber den
-- Koepfen und das Kraftfeld-Tor der VIP-Lounge, durch das nur VIPs gehen. VIP-Status und Titel kommen
-- vom Server (Spieler-Attribute "VIP" und "Title"); Nicht-VIPs in der Lounge setzt der Server vor das Tor.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Root = ReplicatedStorage:WaitForChild("BreedADuck")
local VipData = require(Root:WaitForChild("Shared"):WaitForChild("VipData"))
local TitleData = require(Root.Shared:WaitForChild("TitleData"))

local VipClient = {}

local LocalPlayer = Players.LocalPlayer

local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

local VIP_TAG = "<font color='" .. hex(VipData.Colors.gold) .. "'><b>[💎 VIP]</b></font> "

-- Getragener Titel als Chat-Tag, sonst VIP-Tag fuer VIPs
local function chatTag(player: Player?): string
	if not player then
		return ""
	end
	local def = TitleData.get(player:GetAttribute("Title"))
	if def then
		return "<font color='" .. hex(def.color) .. "'><b>[" .. def.emoji .. " " .. def.name .. "]</b></font> "
	end
	return player:GetAttribute("VIP") == true and VIP_TAG or ""
end

local function isVip(player: Player?): boolean
	return player ~= nil and player:GetAttribute("VIP") == true
end

local function findDoor(): BasePart?
	local world = workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("Hub")
	local lounge = hub and hub:FindFirstChild("VipLounge")
	local door = lounge and lounge:FindFirstChild("VipDoor")
	return door and door:IsA("BasePart") and door or nil
end

local function updateDoor()
	local door = findDoor()
	if door then
		local open = isVip(LocalPlayer)
		door.CanCollide = not open
		door.Transparency = open and 0.55 or 0
	end
end

function VipClient.init()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local properties = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local tag = source and chatTag(Players:GetPlayerByUserId(source.UserId)) or ""
		if tag ~= "" then
			properties.PrefixText = tag .. message.PrefixText
		end
		return properties
	end

	-- Titel-Chips ueber den Koepfen schimmern (der Server markiert ihre Verlaeufe)
	local shimmers: {[Instance]: number} = {}
	local function track(gradient: Instance)
		if gradient:IsA("UIGradient") then
			shimmers[gradient] = math.random() * 2
		end
	end
	CollectionService:GetInstanceAddedSignal("BreedTitleShimmer"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("BreedTitleShimmer"):Connect(function(gradient: Instance)
		shimmers[gradient] = nil
	end)
	for _, gradient in ipairs(CollectionService:GetTagged("BreedTitleShimmer")) do
		track(gradient)
	end
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for gradient, phase in pairs(shimmers) do
			if gradient.Parent then
				(gradient :: UIGradient).Offset = Vector2.new(((t * 0.45 + phase) % 2) - 1, 0)
			else
				shimmers[gradient] = nil
			end
		end
	end)

	LocalPlayer:GetAttributeChangedSignal("VIP"):Connect(updateDoor)
	-- Die Lounge kann (Streaming) spaeter geladen oder neu gebaut werden: regelmaessig nachziehen
	task.spawn(function()
		while true do
			updateDoor()
			task.wait(2)
		end
	end)
end

return VipClient
