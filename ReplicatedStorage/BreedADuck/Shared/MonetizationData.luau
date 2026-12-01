--!strict
-- Robux-Artikel: Gamepasses (einmal kaufen, fuer immer behalten) und Developer Products
-- (wiederholbar, hier: Ducklings-Pakete).
--
-- id    = Asset-ID aus dem Creator Dashboard (Monetization > Passes / Developer Products).
--         0 heisst: noch nicht angelegt. Der Shop zeigt dann "Bald verfuegbar" und verkauft nichts.
-- image = Icon-Bild des Passes/Produkts (angelegt am 06.11.2026 per Open Cloud; Pet-Slot 3/4 am 07.11.2026).
-- price = nur die Anzeige, solange der Live-Preis noch laedt. Der echte Preis kommt ueber
--        MarketplaceService:GetProductInfo, Preisaenderungen im Dashboard gelten also sofort.
local MonetizationData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

MonetizationData.Passes = {
	{
		key = "vip", id = 2075870494, image = 96814987304719, price = 499, name = "VIP", icon = "pass_vip", color = c(255, 196, 48),
		short = "Goldener Name, VIP-Tag, tägliche Geschenke, VIP-Ente, VIP-Eier und die VIP-Lounge.",
		desc = "Dauerhafter VIP-Status: goldener Name, VIP-Name-Tag und Chat-Tag, tägliche VIP-Belohnungen, exklusive VIP-Ente und VIP-Eier, +25 % Gold, Zugang zur VIP-Lounge und VIP-Geschenke.",
	},
	{
		key = "quicksell", id = 2076026485, image = 118855740294910, price = 199, name = "QuickSell", icon = "pass_quicksell", color = c(255, 146, 60),
		short = "Verkaufe ausgewählte Enten mit einem Klick – oder ganz automatisch.",
		desc = "Mehrere Enten auf einmal verkaufen und Auto-Verkauf für Common-, Uncommon- und Rare-Enten einstellen. Viel schneller als einzeln.",
	},
	{
		key = "pocketmarket", id = 2075200101, image = 133448903949274, price = 99, name = "Pocket Egg Market", icon = "pass_pocketmarket", color = c(252, 164, 63),
		short = "Verkaufe Eier direkt aus deinem Korb, egal wo du bist.",
		desc = "Der mobile Eiermarkt schaltet den Verkauf über HUD und Inventar frei. An den Verkaufsständen kannst du jederzeit kostenlos verkaufen.",
	},
	{
		key = "autocollect", id = 2076104491, image = 75873227498317, price = 199, name = "AutoCollect", icon = "pass_autocollect", color = c(48, 184, 214),
		short = "Sammelt Eier, Gold, Candy und Quest-Belohnungen automatisch ein.",
		desc = "Jede Sekunde werden alle Eier auf deinem Hof eingesammelt (mit Gold), Candy im Event aufgehoben und fertige Quests abgeholt.",
	},
	{
		key = "gold2x", id = 2075828512, image = 77159088864146, price = 299, name = "2x Gold", icon = "pass_gold2x", badge = "2×", color = c(255, 204, 52),
		short = "Doppelte Gold-Einnahmen – für immer.",
		desc = "Alles Gold aus Eiern, Verkäufen und Spielzeit zählt doppelt. Stapelt sich mit VIP und dem 2x-Gold-Boost.",
	},
	{
		key = "lucky", id = 2075858503, image = 128259751222378, price = 249, name = "Lucky Breeding", icon = "pass_lucky", color = c(88, 200, 110),
		short = "Höhere Chance auf seltene Enten beim Schlüpfen und Züchten.",
		desc = "Bei jedem Schlupf würfelt ein Ei mit 35 % Chance ein zweites Mal – die seltenere Ente gewinnt. Gilt auch für Love Eggs aus der Zucht.",
	},
	{
		key = "slots", id = 2074712511, image = 114976689567221, price = 149, name = "Extra Duck Slots", icon = "pass_slots", badge = "+5", color = c(150, 104, 236),
		short = "+5 Enten-Plätze auf dem Hof und +1 Brutplatz.",
		desc = "Dein Hof bekommt dauerhaft 5 zusätzliche Plätze für Enten und einen zusätzlichen Brutplatz.",
	},
	-- Pet-Plaetze 3 und 4 (Platz 2 gibt es fuer Gold im Fenster "Pet-Plätze")
	{
		key = "petslot3", id = 2075301204, image = 103562018484893, price = 99, name = "Pet-Slot 3", icon = "pass_petslot3", badge = "#3", color = c(255, 120, 170), petSlot = 3,
		short = "Schaltet den 3. Pet-Platz frei: ein Pet mehr ausrüsten.",
		desc = "Dauerhaft ein zusätzlicher Ausrüst-Platz für Pets. Jedes ausgerüstete Pet gibt seinen Bonus (Coins, Gold, Candy, Brutzeit oder Glück).",
	},
	{
		key = "petslot4", id = 2074557208, image = 75830020053986, price = 149, name = "Pet-Slot 4", icon = "pass_petslot4", badge = "#4", color = c(196, 96, 255), petSlot = 4,
		short = "Schaltet den 4. Pet-Platz frei: das Maximum an Pet-Boni.",
		desc = "Dauerhaft der vierte und letzte Ausrüst-Platz für Pets. Mit allen vier Plätzen holst du das Maximum aus deinen Pet-Boni.",
	},
}

-- Ducklings-Pakete (Developer Products). amount = Ducklings pro Kauf.
MonetizationData.Products = {
	{key = "ducklings100", id = 3728801237, image = 112987797472231, price = 49, amount = 100, name = "100 Ducklings"},
	{key = "ducklings250", id = 3728801266, image = 128761746358685, price = 99, amount = 250, name = "250 Ducklings", tag = "Beliebt"},
	{key = "ducklings500", id = 3728801278, image = 97421965746772, price = 179, amount = 500, name = "500 Ducklings"},
	{key = "ducklings1000", id = 3728801304, image = 120760122824584, price = 329, amount = 1000, name = "1.000 Ducklings", tag = "Bester Wert"},
	{key = "ducklings2500", id = 3728801317, image = 100257445115487, price = 749, amount = 2500, name = "2.500 Ducklings", tag = "Riesenpaket"},
}

local passByKey: any, passById: any, productByKey: any, productById: any = {}, {}, {}, {}
for order, pass: any in ipairs(MonetizationData.Passes) do
	pass.order = order
	passByKey[pass.key] = pass
	if pass.id > 0 then
		passById[pass.id] = pass
	end
end
for order, product: any in ipairs(MonetizationData.Products) do
	product.order = order
	productByKey[product.key] = product
	if product.id > 0 then
		productById[product.id] = product
	end
end

function MonetizationData.pass(key: string): any
	return passByKey[key]
end

function MonetizationData.passById(id: number): any
	return passById[id]
end

function MonetizationData.product(key: string): any
	return productByKey[key]
end

function MonetizationData.productById(id: number): any
	return productById[id]
end

return MonetizationData
