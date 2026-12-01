--!strict
-- Globale Upgrades. cost = base * growth^level.
local UpgradeData = {}

UpgradeData.List = {
	{id = "layspeed", name = "Schnellere Eierproduktion", icon = "🥚", icon3d = "egg", base = 319, growth = 1.8, max = 20,
		desc = "Enten legen pro Stufe 4 % schneller."},
	{id = "hatchspeed", name = "Kürzere Brutzeit", icon = "⏱️", icon3d = "clock", base = 423, growth = 1.8, max = 15,
		desc = "Brut-Eier schlüpfen pro Stufe 5 % schneller."},
	{id = "coins", name = "Höhere Coin-Belohnungen", icon = "💰", icon3d = "coins", base = 631, growth = 1.85, max = 25,
		desc = "Eier bringen pro Stufe 12 % mehr Coins."},
	{id = "capacity", name = "Mehr Enten gleichzeitig", icon = "🦆", icon3d = "duck", base = 845, growth = 2.0, max = 15,
		desc = "+1 Ente pro Stufe auf deinem Grundstück."},
	{id = "hatchslots", name = "Mehr Brutplätze", icon = "🪺", icon3d = "nest", base = 3510, growth = 3.8, max = 4,
		desc = "+1 Ei gleichzeitig ausbrüten."},
	{id = "magnet", name = "Sammel-Magnet", icon = "🧲", icon3d = "magnet", base = 527, growth = 2.3, max = 8,
		desc = "Größerer Radius beim Einsammeln von Eiern im Vorbeilaufen."},
}

-- Frueher in der Werkstatt kaufbar, jetzt Teil des AutoCollect-Gamepasses.
-- Bleibt nur fuer die Rueckerstattung alter Kaeufe stehen (siehe Features).
UpgradeData.Legacy = {
	auto = {base = 8000, growth = 6.5, max = 5},
}

function UpgradeData.legacyRefund(id: string, level: number): number
	local def = (UpgradeData.Legacy :: any)[id]
	if not def then
		return 0
	end
	local total = 0
	for step = 0, math.min(level, def.max) - 1 do
		total += math.floor(def.base * def.growth ^ step / 5 + 0.5) * 5
	end
	return total
end

UpgradeData.ById = {}
for _, upgrade in ipairs(UpgradeData.List) do
	(UpgradeData.ById :: any)[upgrade.id] = upgrade
end

function UpgradeData.get(id: string): any
	return (UpgradeData.ById :: any)[id]
end

return UpgradeData
