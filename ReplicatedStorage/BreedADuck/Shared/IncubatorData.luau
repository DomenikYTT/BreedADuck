--!strict
-- Brutplatz-Design: Sockel (Skins), Leuchtfarbe, Effekt und Deko. Gilt fuer alle Brutplaetze
-- eines Spielers und ist fuer alle sichtbar (Plot-Attribut "IncStyle").
--   data.incubatorStyle = {skin, color, effect, decor}   (Auswahl)
--   data.incubatorOwned = {["skin:nest"] = true, ...}    (gekauft)
-- Freischaltung: price/currency (kaufen), vipOnly (gratis fuer VIP), unlock = {stat, value} (exklusiv,
-- gratis sobald der Erfolg erreicht ist). Geprueft wird nur auf dem Server (IncubatorService).
local IncubatorData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

IncubatorData.Kinds = {"skin", "color", "effect", "decor"}
IncubatorData.KindLabels = {skin = "Sockel", color = "Farbe", effect = "Effekt", decor = "Deko"}

IncubatorData.Default = {skin = "stone", color = "gold", effect = "sparkle", decor = "none"}

IncubatorData.Items = {
	skin = {
		{id = "stone", name = "Steinsockel", rarity = "Common", desc = "Der Klassiker: Steinkranz mit leuchtenden Runen."},
		{id = "nest", name = "Strohnest", rarity = "Common", price = 19500, currency = "coins", desc = "Kuschelig weiches Stroh auf Holzbohlen."},
		{id = "flower", name = "Blumenbeet", rarity = "Uncommon", price = 195000, currency = "coins", desc = "Ein bunter Blumenkranz auf saftigem Gras."},
		{id = "ice", name = "Eisthron", rarity = "Rare", price = 1560, currency = "gold", desc = "Kühle Kristalle, die im Licht funkeln."},
		{id = "lava", name = "Vulkan", rarity = "Epic", price = 6500, currency = "gold", desc = "Glühende Lava hält das Ei schön warm."},
		{id = "candy", name = "Zuckerland", rarity = "Epic", price = 60, currency = "candy", desc = "Zuckerstangen und Gummidrops – aus dem Candy-Event."},
		{id = "gold", name = "Goldaltar", rarity = "Legendary", price = 23400, currency = "gold", desc = "Purer Luxus aus gestapelten Goldbarren."},
		{id = "royal", name = "Königsthron", rarity = "Legendary", vipOnly = true, desc = "Exklusiv für VIPs: Samtkissen und Kronjuwelen."},
		{id = "cosmic", name = "Sternenportal", rarity = "Mythic", price = 250, currency = "ducklings", desc = "Ein schwebendes Portal aus Sternenstaub."},
		{id = "shadow", name = "Schatten-Altar", rarity = "Secret", unlock = {stat = "secretHatched", value = 1, text = "Brüte eine Secret-Ente aus"}, desc = "Exklusiv: nur für alle, die eine Secret-Ente ausgebrütet haben."},
	},
	color = {
		{id = "gold", name = "Sonnengold", rarity = "Common", color = c(255, 196, 60)},
		{id = "rose", name = "Rosa", rarity = "Common", color = c(255, 110, 175)},
		{id = "sky", name = "Himmelblau", rarity = "Common", color = c(80, 190, 255)},
		{id = "mint", name = "Minze", rarity = "Common", color = c(70, 220, 150)},
		{id = "violet", name = "Veilchen", rarity = "Common", color = c(170, 110, 255)},
		{id = "ember", name = "Glut", rarity = "Common", color = c(255, 120, 50)},
		{id = "snow", name = "Schneeweiß", rarity = "Common", color = c(235, 242, 255)},
		{id = "rainbow", name = "Regenbogen", rarity = "Legendary", price = 3900, currency = "gold", color = c(255, 90, 90), rainbow = true, desc = "Die Farbe wechselt fließend durch alle Farben."},
	},
	effect = {
		{id = "sparkle", name = "Sternenfunkeln", rarity = "Common", desc = "Kleine Sterne steigen auf."},
		{id = "fireflies", name = "Glühwürmchen", rarity = "Uncommon", price = 52000, currency = "coins", desc = "Leuchtpunkte schwirren um das Ei."},
		{id = "bubbles", name = "Seifenblasen", rarity = "Rare", price = 156000, currency = "coins", desc = "Schimmernde Blasen schweben nach oben."},
		{id = "frost", name = "Frostglitzer", rarity = "Rare", price = 1170, currency = "gold", desc = "Funkelnde Eiskristalle rieseln herab."},
		{id = "flames", name = "Flammen", rarity = "Epic", price = 3250, currency = "gold", desc = "Kleine Flammen tanzen um den Sockel."},
		{id = "shadow", name = "Schattennebel", rarity = "Epic", price = 7800, currency = "gold", desc = "Geheimnisvoller Nebel wabert hervor."},
		{id = "vortex", name = "Magiestrudel", rarity = "Mythic", price = 180, currency = "ducklings", desc = "Ein magischer Wirbel dreht sich um das Ei."},
		{id = "rainbow", name = "Regenbogenfunken", rarity = "Mythic", unlock = {stat = "mythicHatched", value = 1, text = "Brüte eine Mythic-Ente aus"}, desc = "Exklusiv: Funken in allen Farben des Regenbogens."},
	},
	decor = {
		{id = "none", name = "Ohne Deko", rarity = "Common", desc = "Schlicht und schön."},
		{id = "flowers", name = "Blümchen", rarity = "Common", price = 13000, currency = "coins", desc = "Drei kleine Blumen am Rand."},
		{id = "mushrooms", name = "Glückspilze", rarity = "Uncommon", price = 65000, currency = "coins", desc = "Rot-weiße Pilze bringen Glück."},
		{id = "candles", name = "Kerzen", rarity = "Rare", price = 780, currency = "gold", desc = "Warme Kerzen mit flackernder Flamme."},
		{id = "crystals", name = "Kristalle", rarity = "Epic", price = 2600, currency = "gold", desc = "Leuchtende Kristalle in deiner Farbe."},
		{id = "crown", name = "Schwebende Krone", rarity = "Legendary", price = 15600, currency = "gold", desc = "Eine kleine Krone schwebt über dem Ei."},
		{id = "ducklings", name = "Mini-Entchen", rarity = "Mythic", price = 100, currency = "ducklings", desc = "Zwei Badeentchen halten Wache."},
	},
}

local byKey: {[string]: any} = {}
for kind, list in pairs(IncubatorData.Items) do
	for order, item in ipairs(list) do
		item.kind = kind
		item.order = order
		byKey[kind .. ":" .. item.id] = item
	end
end

function IncubatorData.get(kind: string, id: any): any
	if type(kind) ~= "string" or type(id) ~= "string" then
		return nil
	end
	return byKey[kind .. ":" .. id]
end

function IncubatorData.key(kind: string, id: string): string
	return kind .. ":" .. id
end

-- Gratis fuer alle (kein Preis, nicht VIP-, nicht Erfolgs-gebunden)
function IncubatorData.isFree(item: any): boolean
	return not item.price and not item.vipOnly and not item.unlock
end

-- Darf der Spieler das benutzen? (true) oder warum nicht (false, Grund, kaufbar?)
function IncubatorData.access(data: any, item: any, isVip: boolean): (boolean, string?, boolean)
	if IncubatorData.isFree(item) then
		return true, nil, false
	end
	if type(data.incubatorOwned) == "table" and data.incubatorOwned[IncubatorData.key(item.kind, item.id)] then
		return true, nil, false
	end
	if item.vipOnly then
		if isVip then
			return true, nil, false
		end
		return false, "Nur für VIP", false
	end
	if item.unlock then
		local stats = data.stats or {}
		if (tonumber(stats[item.unlock.stat]) or 0) >= item.unlock.value then
			return true, nil, false
		end
		return false, item.unlock.text, false
	end
	return false, nil, true
end

-- Aktuelle Auswahl (mit Standardwerten fuer fehlende oder ungueltige Eintraege)
function IncubatorData.style(data: any): {skin: string, color: string, effect: string, decor: string}
	local style = type(data) == "table" and data.incubatorStyle or nil
	local result = table.clone(IncubatorData.Default)
	if type(style) == "table" then
		for _, kind in ipairs(IncubatorData.Kinds) do
			if IncubatorData.get(kind, style[kind]) then
				result[kind] = style[kind]
			end
		end
	end
	return result :: any
end

-- Plot-Attribut: "skin,color,effect,decor"
function IncubatorData.encode(style: any): string
	return table.concat({style.skin, style.color, style.effect, style.decor}, ",")
end

function IncubatorData.decode(text: any): {skin: string, color: string, effect: string, decor: string}
	local result = table.clone(IncubatorData.Default)
	if type(text) == "string" then
		local parts = string.split(text, ",")
		for index, kind in ipairs(IncubatorData.Kinds) do
			if parts[index] and IncubatorData.get(kind, parts[index]) then
				result[kind] = parts[index]
			end
		end
	end
	return result :: any
end

function IncubatorData.colorOf(style: any): (Color3, boolean)
	local item = IncubatorData.get("color", style.color) or IncubatorData.get("color", "gold")
	return item.color, item.rainbow == true
end

return IncubatorData
