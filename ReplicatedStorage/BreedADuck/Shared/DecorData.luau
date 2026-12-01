--!strict
-- Kaufbare Deko-Objekte fuer das Grundstueck. Das Aussehen entsteht im DecorBuilder.
local DecorData = {}

DecorData.List = {
	{id = "flowerbed", name = "Blumenbeet", price = 195, radius = 3, desc = "Bunte Blüten für jede Ecke."},
	{id = "haybale", name = "Heuballen", price = 390, radius = 2.5, desc = "Perfekt für ein Nickerchen."},
	{id = "bench", name = "Parkbank", price = 1040, radius = 4, desc = "Für alle, die ihren Enten zusehen wollen."},
	{id = "lantern", name = "Laterne", price = 1950, radius = 2, desc = "Warmes Licht für laue Abende."},
	{id = "mushroomring", name = "Pilzkreis", price = 3900, radius = 3.5, desc = "Angeblich wohnen darin Feen."},
	{id = "fountain", name = "Springbrunnen", price = 15600, radius = 5, desc = "Plätschert beruhigend vor sich hin."},
	{id = "windmill", name = "Windmühle", price = 52000, radius = 5, desc = "Dreht sich gemütlich im Wind."},
	{id = "duckstatue", name = "Entenstatue", price = 195000, radius = 4, desc = "Ein Denkmal für deine erste Ente."},
	{id = "balloon", name = "Heißluftballon", price = 1300000, radius = 6, desc = "Ein Ausflugsziel über deinem Grundstück."},
	{id = "goldstatue", name = "Goldene Statue", price = 13000000, radius = 4, desc = "Beweist allen: Du hast es geschafft."},
}

-- Premium-Deko: wird im Shop gekauft (Candy oder Ducklings) bzw. gewonnen, landet im
-- Deko-Inventar (data.decorOwned) und wird von dort aufgestellt. Wegnehmen legt sie zurueck.
DecorData.Premium = {
	-- Candy (Event-Shop)
	{id = "lollipop", name = "Riesen-Lutscher", currency = "candy", price = 25, radius = 2.5, desc = "Ein Lutscher, größer als jede Ente."},
	{id = "candycane", name = "Zuckerstangen-Bogen", currency = "candy", price = 40, radius = 4, desc = "Rot-weiß gestreift und herrlich süß."},
	{id = "cupcake", name = "Riesen-Cupcake", currency = "candy", price = 60, radius = 3, desc = "Mit Sahnehaube und Kirsche obendrauf."},
	{id = "gummybear", name = "Gummibär-Statue", currency = "candy", price = 90, radius = 3, desc = "Wackelt ein bisschen, wenn man vorbeigeht."},
	{id = "gingerhouse", name = "Lebkuchenhaus", currency = "candy", price = 150, radius = 5, desc = "Mit Zuckerguss-Dach. Bitte nicht anknabbern."},
	{id = "candytree", name = "Lollipop-Baum", currency = "reward", price = 0, radius = 3.5, desc = "Seltene Deko aus dem Glücksrad."},
	-- Limitiert (Ducklings, woechentlich wechselnd)
	{id = "crystalduck", name = "Kristall-Ente", currency = "ducklings", price = 250, radius = 4, limited = true, desc = "Eine Statue aus blauem Ducklings-Kristall."},
	{id = "rainbowarch", name = "Regenbogen-Bogen", currency = "ducklings", price = 300, radius = 5, limited = true, desc = "Ein Tor in allen Farben."},
	{id = "goldfountain", name = "Goldener Brunnen", currency = "ducklings", price = 450, radius = 5, limited = true, desc = "Plätschert in reinem Gold."},
	{id = "starlamp", name = "Sternenlampe", currency = "ducklings", price = 180, radius = 2, limited = true, desc = "Leuchtet wie ein kleiner Stern."},
	{id = "duckcastle", name = "Entenschloss", currency = "ducklings", price = 600, radius = 6, limited = true, desc = "Ein Schloss mit Türmen für deine Enten."},
	{id = "cloudbench", name = "Wolkenbank", currency = "ducklings", price = 220, radius = 4, limited = true, desc = "Sitzen wie auf Wolken."},
}

local byId: any = {}
for order, decor: any in ipairs(DecorData.List) do
	decor.order = order
	byId[decor.id] = decor
end
for order, decor: any in ipairs(DecorData.Premium) do
	decor.order = 100 + order
	decor.premium = true
	byId[decor.id] = decor
end
DecorData.ById = byId

function DecorData.get(id: string): any
	return (DecorData.ById :: any)[id]
end

return DecorData
