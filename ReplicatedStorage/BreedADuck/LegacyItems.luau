local LegacyItems = {}


--[[ 

Alte Enten-Ids, die es nicht mehr gibt (hier eintragen, mehr ist nicht noetig: Spielstaende, Entdeckt-Liste
und DuckData.get lesen diese Tabelle). Besitzer bekommen stattdessen die angegebene Ente.
Pro Eintrag:
duck      = Id der Ente, durch die ersetzt wird (Pflicht)
mutations = Liste von Mutationen, z. B. {"glitched", "frozen"} (optional)
shiny     = true -> die Ente wird Shiny (false setzt sie ausdruecklich auf nicht-Shiny) (optional)
perfect   = true -> die Ente bekommt die maximale Qualitaet (Config.QUALITY_MAX) (optional)
Beispiel: old_duck = {duck = "relaxio", mutations = {"glitched"}, shiny = true, perfect = true}

]]--
local LEGACY_DUCKS = {
	glitched_relaxio = {duck = "relaxio", mutations = {"glitched"}},
}

--[[

Alte Ernte-Eier (Korb) -> Ei der Ente + Mutation. Eier haben nur Mutationen:
egg = Basis-Ei (Pflicht), mutations = Liste (optional)

]]--
local LEGACY_EGGS = {
	glitched_galaxy = {egg = "sky", mutations = {"glitched"}},
}




function LegacyItems.getLegacyEggs()
	return LEGACY_EGGS
end

function LegacyItems.getLegacyDucks()
	return LEGACY_DUCKS
end







return LegacyItems