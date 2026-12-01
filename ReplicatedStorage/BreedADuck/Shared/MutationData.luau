--!strict
-- Alle Mutationen: Name, Multiplikator, Farbe, Icon und Event-Einstellungen.
-- Aufbau wie DuckData: ein Eintrag in MutationData.List genuegt, der Rest wird unten automatisch gebaut.
--
-- Eine Ente speichert ihre Mutationen als Liste von Ids: duck.m = {"charged", "frozen"}
--   * jede Mutation hoechstens einmal pro Ente, aber mehrere verschiedene sind erlaubt
--   * Multiplikatoren werden multipliziert (Glitched x2 + Frozen x1.25 = x2.5)
--   * der Multiplikator wirkt auf alles, was die Eier der Ente geben (Coins, Gold ...)
--   * der Verkaufswert der Ente steigt nur leicht (SELL_SHARE)
-- Ernte-Eier mutierter Enten tragen die Mutationen im Schluessel: "sky@charged,frozen"
-- (siehe EggData.laidKey / EggData.laid).
local Localization = require(script.Parent.DisplayText)
local Config = require(script.Parent.Config)

local MutationData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Wie stark der Multiplikator den Verkaufswert der Ente anhebt (0.2 = 20 % des Bonus).
-- Beispiel: Gesamt x3 -> Verkaufswert x1.4
MutationData.SELL_SHARE = 0.2

-- Automatischer Zyklus: alle 15 Minuten startet auf ALLEN Servern gleichzeitig ein
-- zufaelliges normales Mutation Event (Zeitpunkt und Art ergeben sich aus der Uhrzeit).
MutationData.AUTO_INTERVAL = 15 * 60

-- Standardwerte fuer event = {duration, tick, chance}
--   duration = Dauer in Sekunden
--   tick     = alle so viele Sekunden wuerfelt jeder Spieler
--   chance   = Wahrscheinlichkeit (0-1) pro Wurf, dass eine zufaellige Ente mutiert
MutationData.DEFAULT_EVENT = {duration = 3 * 60, tick = 30, chance = 0.35}

-- exclusive = true: kommt nie im automatischen Zyklus, nur ueber das Admin-Panel.
MutationData.List = {
	{
		id = "charged", name = "Charged", multiplier = 1.5, icon = "⚡", color = c(255, 220, 70),
		event = {duration = 180, tick = 30, chance = 0.35},
		desc = "Vom Blitz getroffen. Knistert, leuchtet und legt wertvollere Eier.",
	},
	{
		id = "glitched", name = "Glitched", multiplier = 2, icon = "👽", color = c(0, 240, 200),
		event = {duration = 180, tick = 30, chance = 0.30},
		desc = "Von Aliens abgeschossen und verbuggt zurückgekehrt.",
	},
	{
		id = "frozen", name = "Frozen", multiplier = 1.25, icon = "❄️", color = c(150, 225, 255),
		event = {duration = 180, tick = 30, chance = 0.40},
		desc = "Im Schneesturm eingefroren. Eiskalt und trotzdem fleißig.",
	},
	{
		id = "taco", name = "Taco", multiplier = 2.5, icon = "🌮", color = c(255, 176, 56), exclusive = true,
		event = {duration = 180, tick = 30, chance = 0.30},
		desc = "Jede Ente bekommt ein passendes Taco-Design. Nur per Admin-Event.",
	},
}

-- Moved to ReplicatedStorage -> BreedADuck -> LegacyItems.lua
local LEGACY = require(game.ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("LegacyItems"))
MutationData.LEGACY_DUCKS = LEGACY.getLegacyDucks()
MutationData.LEGACY_EGGS = LEGACY.getLegacyEggs()

local byId: any = {}
local order: any = {}
for index, mutation: any in ipairs(MutationData.List) do
	mutation.order = index
	mutation.event = mutation.event or MutationData.DEFAULT_EVENT
	byId[mutation.id] = mutation
	order[mutation.id] = index
end
MutationData.ById = byId

-- Ids, die im automatischen Zyklus vorkommen duerfen
MutationData.NaturalIds = {} :: {string}
for _, mutation: any in ipairs(MutationData.List) do
	if not mutation.exclusive then
		table.insert(MutationData.NaturalIds, mutation.id)
	end
end

function MutationData.get(id: any): any
	return type(id) == "string" and (byId :: any)[id] or nil
end

-- Gueltige, einmalige Ids in fester Reihenfolge. Gibt immer eine neue Liste zurueck.
function MutationData.normalize(list: any): {string}
	local seen: {[string]: boolean} = {}
	local result: {string} = {}
	if type(list) == "table" then
		for _, id in ipairs(list) do
			if type(id) == "string" and byId[id] and not seen[id] then
				seen[id] = true
				table.insert(result, id)
			end
		end
	end
	table.sort(result, function(a: string, b: string): boolean
		return order[a] < order[b]
	end)
	return result
end

function MutationData.has(list: any, id: string): boolean
	return type(list) == "table" and table.find(list, id) ~= nil
end

-- Fuegt Mutationen zusammen (ohne Doppelte)
function MutationData.merge(a: any, b: any): {string}
	local combined = {}
	for _, id in ipairs(type(a) == "table" and a or {}) do
		table.insert(combined, id)
	end
	for _, id in ipairs(type(b) == "table" and b or {}) do
		table.insert(combined, id)
	end
	return MutationData.normalize(combined)
end

-- Gesamt-Multiplikator (1 ohne Mutationen)
function MutationData.multiplier(list: any): number
	local total = 1
	for _, id in ipairs(MutationData.normalize(list)) do
		total *= (byId[id] :: any).multiplier
	end
	return total
end

-- Faktor fuer den Verkaufswert der Ente
function MutationData.sellFactor(list: any): number
	return 1 + (MutationData.multiplier(list) - 1) * MutationData.SELL_SHARE
end

-- "charged,frozen" <-> {"charged", "frozen"} (fuer Eier-Schluessel und Attribute)
function MutationData.key(list: any): string
	return table.concat(MutationData.normalize(list), ",")
end

function MutationData.parse(text: any): {string}
	if type(text) ~= "string" or text == "" then
		return {}
	end
	return MutationData.normalize(string.split(text, ","))
end

-- Nur die Icons: "⚡❄️"
function MutationData.icons(list: any): string
	local text = ""
	for _, id in ipairs(MutationData.normalize(list)) do
		text ..= (byId[id] :: any).icon
	end
	return text
end

-- Alte Spielstaende (glitched_relaxio, Glitched-Galaxy-Eier) auf das Mutationssystem umstellen.
-- Der DataService ruft das nach dem Laden auf. Rueckgabe: wurde etwas veraendert?
function MutationData.migrateData(data: any): boolean
	if type(data) ~= "table" then
		return false
	end
	local changed = false

	if type(data.ducks) == "table" then
		for _, duck in pairs(data.ducks) do
			if type(duck) == "table" then
				local legacy = (MutationData.LEGACY_DUCKS :: any)[duck.id]
				if legacy then
					duck.id = legacy.duck
					duck.m = MutationData.merge(duck.m, legacy.mutations)
					if legacy.shiny ~= nil then
						duck.s = legacy.shiny == true
					end
					if legacy.perfect == true then
						duck.q = Config.QUALITY_MAX
					end
					changed = true
				elseif duck.m ~= nil then
					local clean = MutationData.normalize(duck.m)
					duck.m = #clean > 0 and clean or nil
				end
			end
		end
	end

	if type(data.discovered) == "table" then
		for oldId, legacy in pairs(MutationData.LEGACY_DUCKS :: any) do
			local entry = data.discovered[oldId]
			if entry then
				data.discovered[legacy.duck] = data.discovered[legacy.duck] or entry
				if legacy.shiny == true then
					data.discovered[legacy.duck].shiny = true
				end
				data.discovered[oldId] = nil
				changed = true
			end
		end
		if changed and type(data.stats) == "table" then
			local total = 0
			for _ in pairs(data.discovered) do
				total += 1
			end
			data.stats.uniqueDucks = total
		end
	end

	if type(data.basket) == "table" then
		for oldId, legacy in pairs(MutationData.LEGACY_EGGS :: any) do
			local amount = data.basket[oldId]
			if amount then
				local newId = legacy.egg .. "@" .. MutationData.key(legacy.mutations)
				data.basket[newId] = (data.basket[newId] or 0) + amount
				data.basket[oldId] = nil
				changed = true
			end
		end
	end

	return changed
end

-- Texte in allen Sprachen -------------------------------------------------------------
-- Sprachschluessel wie in Shared.Translations: en_us, de_de, it, fr, es
local TEXT: {[string]: {[string]: string}} = {
	["mut.charged.name"] = {en_us = "Charged", de_de = "Charged", it = "Carico", fr = "Chargé", es = "Cargado"},
	["mut.charged.desc"] = {
		en_us = "Struck by lightning. Crackles, glows and lays more valuable eggs.",
		de_de = "Vom Blitz getroffen. Knistert, leuchtet und legt wertvollere Eier.",
		it = "Colpita da un fulmine. Scoppietta, brilla e depone uova più preziose.",
		fr = "Frappé par la foudre. Crépite, brille et pond des œufs plus précieux.",
		es = "Alcanzado por un rayo. Chisporrotea, brilla y pone huevos más valiosos.",
	},
	["mut.glitched.name"] = {en_us = "Glitched", de_de = "Glitched", it = "Glitchato", fr = "Glitché", es = "Glitcheado"},
	["mut.glitched.desc"] = {
		en_us = "Shot down by aliens and returned full of bugs.",
		de_de = "Von Aliens abgeschossen und verbuggt zurückgekehrt.",
		it = "Abbattuta dagli alieni e tornata piena di bug.",
		fr = "Abattu par des extraterrestres et revenu plein de bugs.",
		es = "Derribado por alienígenas y regresó lleno de errores.",
	},
	["mut.frozen.name"] = {en_us = "Frozen", de_de = "Frozen", it = "Congelato", fr = "Gelé", es = "Congelado"},
	["mut.frozen.desc"] = {
		en_us = "Frozen solid in a blizzard. Ice cold and still hard-working.",
		de_de = "Im Schneesturm eingefroren. Eiskalt und trotzdem fleißig.",
		it = "Congelato da una bufera di neve. Gelido ma sempre laborioso.",
		fr = "Gelé par une tempête de neige. Glacé mais toujours travailleur.",
		es = "Congelado en una ventisca. Helado, pero siempre trabajador.",
	},
	["mut.taco.name"] = {en_us = "Taco", de_de = "Taco", it = "Taco", fr = "Taco", es = "Taco"},
	["mut.taco.desc"] = {
		en_us = "Every duck gets a matching taco design. Admin event only.",
		de_de = "Jede Ente bekommt ein passendes Taco-Design. Nur per Admin-Event.",
		it = "Ogni anatra riceve un design a tema taco. Solo evento admin.",
		fr = "Chaque canard reçoit un design taco assorti. Événement admin uniquement.",
		es = "Cada pato recibe un diseño de taco a juego. Solo evento de admin.",
	},

	-- Normale Server-Events (fuer die Kaesten und Tooltips)
	["event.starfall.name"] = {en_us = "Shooting Stars", de_de = "Sternschnuppen-Regen", it = "Pioggia di stelle", fr = "Pluie d'étoiles", es = "Lluvia de estrellas"},
	["event.starfall.desc"] = {
		en_us = "All ducks lay eggs twice as fast!", de_de = "Alle Enten legen doppelt so schnell!",
		it = "Tutte le anatre depongono il doppio più in fretta!", fr = "Tous les canards pondent deux fois plus vite !",
		es = "¡Todos los patos ponen huevos el doble de rápido!",
	},
	["event.goldrush.name"] = {en_us = "Gold Rush", de_de = "Goldrausch", it = "Corsa all'oro", fr = "Ruée vers l'or", es = "Fiebre del oro"},
	["event.goldrush.desc"] = {
		en_us = "All eggs are worth double!", de_de = "Alle Eier sind doppelt so viel wert!",
		it = "Tutte le uova valgono il doppio!", fr = "Tous les œufs valent le double !", es = "¡Todos los huevos valen el doble!",
	},
	["event.luckymoon.name"] = {en_us = "Lucky Moon", de_de = "Glücksmond", it = "Luna fortunata", fr = "Lune chanceuse", es = "Luna de la suerte"},
	["event.luckymoon.desc"] = {
		en_us = "Hatching eggs get double luck!", de_de = "Brut-Eier schlüpfen mit doppeltem Glück!",
		it = "Le uova in cova schiudono con fortuna doppia!", fr = "Les œufs en couveuse éclosent avec une chance double !",
		es = "¡Los huevos en incubación eclosionan con doble suerte!",
	},
	["event.turbohatch.name"] = {en_us = "Turbo Hatch", de_de = "Turbo-Brüten", it = "Turbo-cova", fr = "Turbo-couvaison", es = "Turbo-incubación"},
	["event.turbohatch.desc"] = {
		en_us = "New hatching eggs hatch twice as fast!", de_de = "Neue Brut-Eier schlüpfen doppelt so schnell!",
		it = "Le nuove uova schiudono il doppio più in fretta!", fr = "Les nouveaux œufs éclosent deux fois plus vite !",
		es = "¡Los huevos nuevos eclosionan el doble de rápido!",
	},
	["event.candy.name"] = {en_us = "Candy Event", de_de = "Candy-Event", it = "Evento Candy", fr = "Événement Candy", es = "Evento Candy"},
	["event.candy.desc"] = {
		en_us = "Sweets rain down and Candy Ducks hatch!", de_de = "Süßigkeiten regnen und Candy-Enten schlüpfen!",
		it = "Piovono dolci e nascono le anatre Candy!", fr = "Il pleut des bonbons et les canards Candy éclosent !",
		es = "¡Llueven dulces y nacen los patos Candy!",
	},

	["event.stop.name"] = {en_us = "Stop event", de_de = "Event stoppen", it = "Ferma evento", fr = "Arrêter l'événement", es = "Detener evento"},
	["event.stop.desc"] = {
		en_us = "Ends the running event right away.", de_de = "Beendet das laufende Event sofort.",
		it = "Termina subito l'evento in corso.", fr = "Termine immédiatement l'événement en cours.", es = "Termina el evento en curso de inmediato.",
	},

	-- Oberflaeche
	["mut.events"] = {en_us = "Mutation Events", de_de = "Mutation Events", it = "Eventi di mutazione", fr = "Événements de mutation", es = "Eventos de mutación"},
	["mut.events.sub"] = {
		en_us = "Click to start, click an active one to stop it",
		de_de = "Klick startet, Klick auf ein aktives Event beendet es",
		it = "Clic per avviare, clic su uno attivo per fermarlo",
		fr = "Clic pour démarrer, clic sur un actif pour l'arrêter",
		es = "Clic para iniciar, clic en uno activo para detenerlo",
	},
	["mut.stopAll"] = {en_us = "Stop all", de_de = "Alle stoppen", it = "Ferma tutti", fr = "Tout arrêter", es = "Detener todos"},
	["mut.exclusive"] = {en_us = "Exclusive (admin only)", de_de = "Exklusiv (nur Admin)", it = "Esclusivo (solo admin)", fr = "Exclusif (admin uniquement)", es = "Exclusivo (solo admin)"},
	["mut.multiplier"] = {
		en_us = "×{1} on everything the eggs give", de_de = "×{1} auf alles, was die Eier geben",
		it = "×{1} su tutto ciò che danno le uova", fr = "×{1} sur tout ce que donnent les œufs",
		es = "×{1} en todo lo que dan los huevos",
	},
	["mut.chance"] = {
		en_us = "Every {1}s a {2}% chance for a random duck", de_de = "Alle {1} s mit {2} % Chance auf eine zufällige Ente",
		it = "Ogni {1} s, {2}% di probabilità per un'anatra casuale", fr = "Toutes les {1} s, {2} % de chance pour un canard au hasard",
		es = "Cada {1} s, {2} % de probabilidad para un pato al azar",
	},
	["mut.left"] = {en_us = "{1} left", de_de = "noch {1}", it = "ancora {1}", fr = "encore {1}", es = "quedan {1}"},
	["mut.giveMutations"] = {
		en_us = "Mutations (stack, each once)", de_de = "Mutationen (stapelbar, je einmal)",
		it = "Mutazioni (cumulabili, una volta)", fr = "Mutations (cumulables, une fois)", es = "Mutaciones (acumulables, una vez)",
	},
	["mut.skip"] = {en_us = "Skip", de_de = "Überspringen", it = "Salta", fr = "Passer", es = "Saltar"},
	["mut.started"] = {en_us = "Mutation event started: {1}", de_de = "Mutation Event gestartet: {1}", it = "Evento di mutazione avviato: {1}", fr = "Événement de mutation lancé : {1}", es = "Evento de mutación iniciado: {1}"},
	["mut.stopped"] = {en_us = "Mutation event ended: {1}", de_de = "Mutation Event beendet: {1}", it = "Evento di mutazione terminato: {1}", fr = "Événement de mutation terminé : {1}", es = "Evento de mutación terminado: {1}"},
	["mut.gotOne"] = {en_us = "Your duck mutated: {1}!", de_de = "Deine Ente ist mutiert: {1}!", it = "La tua anatra è mutata: {1}!", fr = "Ton canard a muté : {1} !", es = "¡Tu pato mutó: {1}!"},
	["mut.cs.glitched.1"] = {en_us = "Something is approaching …", de_de = "Da nähert sich etwas …", it = "Qualcosa si avvicina …", fr = "Quelque chose approche …", es = "Algo se acerca …"},
	["mut.cs.glitched.2"] = {en_us = "ALIENS!", de_de = "ALIENS!", it = "ALIENI!", fr = "EXTRATERRESTRES !", es = "¡ALIENÍGENAS!"},
	["mut.cs.glitched.3"] = {en_us = "GLITCHED!", de_de = "GLITCHED!", it = "GLITCHATA!", fr = "GLITCHÉ !", es = "¡GLITCHEADO!"},
	["mut.cs.charged.1"] = {en_us = "A storm is gathering …", de_de = "Ein Gewitter zieht auf …", it = "Si sta formando un temporale …", fr = "Un orage se prépare …", es = "Se acerca una tormenta …"},
	["mut.cs.charged.2"] = {en_us = "THUNDER!", de_de = "DONNER!", it = "TUONO!", fr = "TONNERRE !", es = "¡TRUENO!"},
	["mut.cs.charged.3"] = {en_us = "CHARGED!", de_de = "CHARGED!", it = "CARICA!", fr = "CHARGÉ !", es = "¡CARGADO!"},
	["mut.cs.frozen.1"] = {en_us = "It's getting cold …", de_de = "Es wird kalt …", it = "Fa freddo …", fr = "Il fait froid …", es = "Hace frío …"},
	["mut.cs.frozen.2"] = {en_us = "BLIZZARD!", de_de = "SCHNEESTURM!", it = "BUFERA!", fr = "TEMPÊTE DE NEIGE !", es = "¡VENTISCA!"},
	["mut.cs.frozen.3"] = {en_us = "FROZEN!", de_de = "FROZEN!", it = "CONGELATA!", fr = "GELÉ !", es = "¡CONGELADO!"},
	["mut.cs.taco.1"] = {en_us = "Is that … a smell of tacos?", de_de = "Riecht das etwa … nach Tacos?", it = "Ma è … profumo di taco?", fr = "C'est … une odeur de tacos ?", es = "¿Eso es … olor a tacos?"},
	["mut.cs.taco.2"] = {en_us = "TACO RAIN!", de_de = "TACO-REGEN!", it = "PIOGGIA DI TACO!", fr = "PLUIE DE TACOS !", es = "¡LLUVIA DE TACOS!"},
	["mut.cs.taco.3"] = {en_us = "TACO!", de_de = "TACO!", it = "TACO!", fr = "TACO !", es = "¡TACO!"},
}
MutationData.Text = TEXT

-- Uebersetzung ueber Shared.DisplayText ("Localization"): Localization.t("mut.charged.name")
-- Die Schluessel gehoeren in ALLE Sprachdateien unter Shared > Translations (fertige Zeilen liegen in
-- "Translations_Mutationen/"). Solange ein Schluessel dort noch fehlt, greift die eingebaute Tabelle TEXT oben.
function MutationData.t(key: string, ...: any): string
	if Localization.has(key) then
		return Localization.t(key, ...)
	end
	local entry = TEXT[key]
	if not entry then
		return key
	end
	local language = Localization.getLanguage()
	local text = entry[language] or entry[Localization.DEFAULT_LANGUAGE] or entry.en_us or key
	local args = table.pack(...)
	if args.n > 0 then
		text = text:gsub("{(%d+)}", function(index: string): string
			local value = args[tonumber(index) :: number]
			return value ~= nil and tostring(value) or "{" .. index .. "}"
		end)
	end
	return text
end

function MutationData.nameOf(id: string): string
	return MutationData.t("mut." .. id .. ".name")
end

function MutationData.descOf(id: string): string
	return MutationData.t("mut." .. id .. ".desc")
end

return MutationData