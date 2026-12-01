--!strict
-- VIP: Vorteile, Geschenke und die VIP-Lounge am Marktplatz.
-- VIP wird ueber den Gamepass "vip" (MonetizationData) freigeschaltet und bei jedem
-- Beitritt ueber MarketplaceService geprueft.
local VipData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

VipData.PASS = "vip"
VipData.GOLD_BONUS = 0.25 -- +25 % auf verdientes Gold

-- Farbwelt: Gold, Violett, Schwarz
VipData.Colors = {
	gold = c(255, 200, 50),
	goldLight = c(255, 236, 150),
	goldDeep = c(196, 120, 10),
	violet = c(124, 58, 220),
	violetDeep = c(64, 26, 120),
	black = c(20, 16, 30),
}

VipData.NameGradient = ColorSequence.new({
	ColorSequenceKeypoint.new(0, c(255, 236, 150)),
	ColorSequenceKeypoint.new(0.5, c(255, 196, 40)),
	ColorSequenceKeypoint.new(1, c(255, 236, 150)),
})

VipData.Perks = {
	{icon = "crown", title = "VIP-Name-Tag", desc = "Eine goldene VIP-Krone über deinem Kopf."},
	{icon = "star", title = "Goldener Name", desc = "Dein Name leuchtet für alle in Gold."},
	{icon = "chat", title = "VIP-Chat-Tag", desc = "[VIP] vor jeder deiner Chat-Nachrichten."},
	{icon = "gift", title = "Tägliches VIP-Geschenk", desc = "200 Gold und 10 Ducklings – jeden Tag."},
	{icon = "vipduck", title = "Exklusive VIP-Ente", desc = "Die VIP Duck gibt es nur für VIPs."},
	{icon = "vipegg", title = "VIP-Eier", desc = "VIP Egg mit Chance auf die VIP Duck."},
	{icon = "gold", title = "+25 % Gold", desc = "Mehr Gold aus Eiern, Verkäufen und Spielzeit."},
	{icon = "house", title = "VIP-Lounge", desc = "Exklusiver Bereich hinter der Werkstatt."},
	{icon = "ducklings", title = "Willkommensgeschenk", desc = "VIP Duck, 3 VIP Eggs und 100 Ducklings."},
}

VipData.Daily = {gold = 200, ducklings = 10}
VipData.Welcome = {duck = "vipduck", egg = "pet_vip", amount = 3, ducklings = 100, title = "vip"}

-- Lounge: oestlich der Werkstatt, Eingang im Westen
VipData.LOUNGE_CENTER = Vector3.new(192, 2, 0)
VipData.LOUNGE_HALF = 22

function VipData.inLounge(position: Vector3): boolean
	local offset = position - VipData.LOUNGE_CENTER
	return math.abs(offset.X) < VipData.LOUNGE_HALF - 0.5 and math.abs(offset.Z) < VipData.LOUNGE_HALF - 0.5 and offset.Y < 30
end

return VipData
