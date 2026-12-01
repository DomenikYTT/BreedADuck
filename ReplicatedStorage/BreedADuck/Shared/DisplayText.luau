-- DisplayText
-- Zentrale Schnittstelle für Übersetzungen. Standardsprache: Englisch (en_us).
-- Pfad: ReplicatedStorage > BreedADuck > Shared > DisplayText
--
--   DisplayText.t("hud.sell")            -> Text zum Schlüssel in der aktuellen Sprache
--   DisplayText.t("Verkaufen")           -> erkennt auch fertige Texte (in jeder Sprache)
--   DisplayText.t("Seite 2 / 5 (9 Enten)") -> erkennt Vorlagen mit {1}, {2} … aus den Sprachdateien
--
-- Neue Texte: Schlüssel in ALLE Sprachdateien unter Shared > Translations eintragen
-- (en_us zuerst). Werte mit {1}, {2} … werden automatisch als Vorlage erkannt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Shared")
local Translations = require(Shared:WaitForChild("Translations"))

local DisplayText = {}

local DEFAULT_LANGUAGE = Translations.DEFAULT_LANGUAGE or "en_us"
DisplayText.DEFAULT_LANGUAGE = DEFAULT_LANGUAGE

local currentLanguage = DEFAULT_LANGUAGE
local languageChanged = Instance.new("BindableEvent")

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

-- Großbuchstaben inkl. der wichtigsten Umlaute/Akzente (string.upper kann nur ASCII).
local UPPER_MAP = {
	["ä"] = "Ä", ["ö"] = "Ö", ["ü"] = "Ü", ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë",
	["à"] = "À", ["â"] = "Â", ["á"] = "Á", ["ç"] = "Ç", ["ñ"] = "Ñ", ["í"] = "Í", ["ì"] = "Ì",
	["î"] = "Î", ["ï"] = "Ï", ["ó"] = "Ó", ["ò"] = "Ò", ["ô"] = "Ô", ["ú"] = "Ú", ["ù"] = "Ù",
	["û"] = "Û", ["œ"] = "Œ",
}
local function upper(text: string): string
	text = string.upper(text)
	return (text:gsub("[\195\197][\128-\191]", function(ch) return UPPER_MAP[ch] or ch end))
end

local function isShouting(text: string): boolean
	local plain = text:gsub("<[^>]+>", "")
	return plain:find("%u%u") ~= nil and plain:find("%l") == nil
end

-- Lockere Form zum Vergleichen: klein, ohne Rich-Text-Tags, ohne Satzzeichen/Leerzeichen.
local function loose(text: string): string
	return (string.lower(text):gsub("<[^>]+>", ""):gsub("[%p%s]", ""))
end

local MAGIC = "[%^%$%(%)%%%.%[%]%*%+%-%?]"
local function escape(text: string): string
	return (text:gsub(MAGIC, "%%%0"))
end

-- Ersetzt Platzhalter wie {1}, {2}, {3}.
local function replaceArguments(text: string, arguments)
	return (text:gsub("{(%d+)}", function(index)
		local value = arguments[tonumber(index)]
		if value == nil then
			return "{" .. index .. "}"
		end
		return tostring(value)
	end))
end

---------------------------------------------------------------------------
-- Index über alle Sprachen (Text -> Schlüssel, Vorlagen)
---------------------------------------------------------------------------

local knownKeys -- [schluessel] = true
local exactIndex -- [Text] = schluessel
local looseIndex -- [lockerer Text] = schluessel
local templates -- sortierte Liste von Vorlagen

local function addTemplate(seen, key: string, value: string)
	if value:find("}{", 1, true) then return end -- direkt aneinander: nicht eindeutig

	local pieces, slots, literal = {}, {}, ""
	local longest = ""
	local position = 1
	while true do
		local s, e, index = value:find("{(%d+)}", position)
		local part = value:sub(position, (s or 0) - 1)
		if not s then part = value:sub(position) end
		table.insert(pieces, escape(part))
		literal ..= part
		if #part > #longest then longest = part end
		if not s then break end
		table.insert(pieces, "(.-)")
		table.insert(slots, tonumber(index))
		position = e + 1
	end

	if #slots == 0 then return end
	local _, letters = literal:gsub("%a", "")
	if letters < 3 then return end -- zu allgemein (z.B. "{1} {2}")

	local pattern = "^" .. table.concat(pieces) .. "$"
	if seen[pattern] then return end
	seen[pattern] = true

	table.insert(templates, {
		key = key,
		pattern = pattern,
		anchor = longest,
		slots = slots,
		weight = #literal,
	})
end

-- Diese Schlüsselgruppen wurden früher automatisch (maschinell) erzeugt und sind oft
-- ungenau. Per Schlüssel funktionieren sie weiter, für die Text-Erkennung werden sie
-- aber nicht benutzt (sonst käme z.B. aus "Du" ein "Duty").
local LEGACY_GROUPS = {
	["game.general"] = true, ["duck.general"] = true, ["shop.egg"] = true, ["shop.pet"] = true,
	["currency.general"] = true, ["market.general"] = true, ["farm.general"] = true,
	["inventory.general"] = true, ["player.general"] = true, ["event.candy"] = true,
	["admin.general"] = true, ["vip.general"] = true, ["quest.daily"] = true,
	["settings.general"] = true, ["ui.general"] = true, ["daily.reward"] = true,
	["achievement.general"] = true, ["travel.general"] = true,
}
local function isLegacy(key: string): boolean
	local group = key:match("^([^%.]+%.[^%.]+)")
	return group ~= nil and LEGACY_GROUPS[group] == true
end

local function buildIndex()
	if exactIndex then return end
	knownKeys, exactIndex, looseIndex, templates = {}, {}, {}, {}
	local seenPatterns = {}

	-- Standardsprache zuerst, damit sie bei Doppelungen gewinnt.
	for _, languageKey in ipairs(Translations.getLanguages()) do
		local data = Translations.getAsList(languageKey)
		if data and type(data.keys) == "table" then
			-- Sortiert, damit bei gleichen Texten immer derselbe Schlüssel gewinnt.
			local sortedKeys = {}
			for key in pairs(data.keys) do
				table.insert(sortedKeys, key)
			end
			table.sort(sortedKeys)
			for _, key in ipairs(sortedKeys) do
				local value = data.keys[key]
				knownKeys[key] = true
				if type(value) == "string" and value ~= "" and not isLegacy(key) then
					if value:find("{%d+}") then
						addTemplate(seenPatterns, key, value)
					else
						if exactIndex[value] == nil then exactIndex[value] = key end
						local l = loose(value)
						if #l >= 2 and looseIndex[l] == nil then looseIndex[l] = key end
					end
				end
			end
		end
	end

	table.sort(templates, function(a, b)
		if a.weight ~= b.weight then return a.weight > b.weight end
		return a.pattern < b.pattern
	end)
end

---------------------------------------------------------------------------
-- Übersetzen
---------------------------------------------------------------------------

local cache = {}
local cacheSize = 0

local function valueFor(key: string): string?
	local ok, result = pcall(Translations.get, currentLanguage, key)
	if ok and type(result) == "string" then
		return result
	end
	return nil
end

local translateText

-- Trennzeichen für Listen (längere zuerst).
local SEPARATORS = {"\n", "  ·  ", "  •  ", " · ", " • ", ", ", " / ", " | "}

local function translateArgument(argument: string, depth: number): string
	if argument:find("%a") then
		return translateText(argument, depth + 1) or argument
	end
	return argument
end

-- Gibt den übersetzten Text zurück oder nil, wenn nichts passt.
function translateText(text: string, depth: number): string?
	if text == "" or not text:find("%a") then return nil end
	buildIndex()

	-- 1) Schlüssel
	if knownKeys[text] then
		return valueFor(text)
	end

	-- 2) Fertiger Text (exakt oder locker)
	local key = exactIndex[text]
	local result
	if key then
		result = valueFor(key)
	else
		local l = loose(text)
		key = #l >= 2 and looseIndex[l] or nil
		if key then
			result = valueFor(key)
			if result and isShouting(text) then
				result = upper(result)
			end
		end
	end
	if result then return result end

	if depth > 2 then return nil end

	-- Mengenangabe vorne: "3x VIP Pet Egg", "x5 Forest Egg"
	local amount, rest = text:match("^(%d+x%s+)(.+)$")
	if not amount then amount, rest = text:match("^(x%d+%s+)(.+)$") end
	if amount and rest:find("%a") then
		local translated = translateText(rest, depth + 1)
		if translated then
			return amount .. translated
		end
	end

	-- 3) Vorlagen mit Platzhaltern
	for _, template in ipairs(templates) do
		if template.anchor == "" or text:find(template.anchor, 1, true) then
			local captures = table.pack(text:match(template.pattern))
			if captures[1] ~= nil then
				local value = valueFor(template.key)
				if value then
					local arguments = {}
					for i, slot in ipairs(template.slots) do
						if arguments[slot] == nil then
							arguments[slot] = translateArgument(captures[i], depth)
						end
					end
					return replaceArguments(value, arguments)
				end
			end
		end
	end

	-- 4) Zusammengesetzte Texte (nur auf oberster Ebene)
	if depth > 1 then return nil end

	-- a) Zahlen, Symbole und Emojis am Anfang/Ende abtrennen: "5 Enten", "✔ Aktiv", "VIP! 👑"
	local prefix, core, suffix = text:match("^([^%a\195\197]*)(.-)([^%a\195\197]*)$")
	if core and core ~= "" and core ~= text and core:find("%a") then
		local translated = translateText(core, depth + 1)
		if translated then
			return prefix .. translated .. suffix
		end
	end

	-- b) Klammer am Ende: "Puddle Duck (Shiny)"
	local head, inner = text:match("^(.-)%s*%((.-)%)$")
	if head and head ~= "" and inner ~= "" then
		local translatedHead = translateText(head, depth + 1) or (not head:find("%a") and head) or nil
		local translatedInner = translateText(inner, depth + 1) or (not inner:find("%a") and inner) or nil
		if translatedHead and translatedInner then
			return translatedHead .. " (" .. translatedInner .. ")"
		end
	end

	-- c) Listen und mehrzeilige Texte: "A, B, C", "A · B", "Zeile 1\nZeile 2"
	for _, separator in ipairs(SEPARATORS) do
		if text:find(separator, 1, true) then
			local parts = string.split(text, separator)
			local output, changed = {}, false
			for i, part in ipairs(parts) do
				if part:find("%a") then
					local translated = translateText(part, depth + 1)
					if not translated then
						output = nil
						break
					end
					output[i] = translated
					changed = true
				else
					output[i] = part
				end
			end
			if output and changed then
				return table.concat(output, separator)
			end
		end
	end

	return nil
end

local function translate(text: string): string
	local hit = cache[text]
	if hit ~= nil then
		return hit
	end

	local ok, result = pcall(translateText, text, 0)
	if not ok then
		warn("[DisplayText] Fehler beim Übersetzen von:", text, result)
		result = nil
	end
	result = result or text

	if cacheSize > 5000 then
		cache = {}
		cacheSize = 0
	end
	cache[text] = result
	cacheSize += 1

	return result
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

function DisplayText.getLanguageData(languageKey)
	return Translations.getAsList(languageKey)
end

local function isValidLanguage(languageKey)
	if type(languageKey) ~= "string" then
		return false
	end
	for _, language in ipairs(Translations.getLanguages()) do
		if language == languageKey then
			return true
		end
	end
	return false
end

-- Alte Sprachcodes ("de", "en", …) auf die Dateinamen abbilden.
local LEGACY = {de = "de_de", en = "en_us", ["en-us"] = "en_us", ["de-de"] = "de_de", it = "it", es = "es", fr = "fr"}

-- Sprache wechseln.
function DisplayText.setLanguage(languageKey)
	if type(languageKey) ~= "string" or languageKey == "" then
		languageKey = DEFAULT_LANGUAGE
	end

	if not isValidLanguage(languageKey) then
		local mapped = LEGACY[string.lower(languageKey)]
		if mapped and isValidLanguage(mapped) then
			languageKey = mapped
		else
			warn("[DisplayText] Unbekannte Sprache:", languageKey, "- verwende", DEFAULT_LANGUAGE)
			languageKey = DEFAULT_LANGUAGE
		end
	end

	if currentLanguage == languageKey then
		return true
	end

	currentLanguage = languageKey
	cache = {}
	cacheSize = 0
	languageChanged:Fire(currentLanguage)

	return true
end

-- Aktuelle Sprache zurückgeben.
function DisplayText.getLanguage()
	return currentLanguage
end

-- Verfügbare Sprachen zurückgeben (Standardsprache zuerst).
function DisplayText.getLanguages()
	return Translations.getLanguages()
end

-- Übersetzung abrufen. Findet nichts, kommt der Originaltext zurück.
function DisplayText.get(text, ...)
	if type(text) ~= "string" then
		return tostring(text)
	end

	local translatedText = translate(text)

	if select("#", ...) > 0 then
		return replaceArguments(translatedText, table.pack(...))
	end

	return translatedText
end

-- Nur den Schlüssel nachschlagen (ohne Text-Erkennung). nil, wenn es ihn nicht gibt.
function DisplayText.lookup(key: string): string?
	if type(key) ~= "string" then return nil end
	buildIndex()
	if not knownKeys[key] then return nil end
	return valueFor(key)
end

-- Gibt es diesen Schlüssel?
function DisplayText.has(key: string): boolean
	buildIndex()
	return knownKeys[key] == true
end

-- Render-Funktion für bestehende Aufrufe.
-- Der rich-Parameter bleibt aus Kompatibilitätsgründen erhalten.
function DisplayText.render(text, rich, ...)
	return DisplayText.get(text, ...)
end

DisplayText.Render = DisplayText.render

function DisplayText.t(text: string, ...)
	return DisplayText.get(text, ...)
end

DisplayText.translate = DisplayText.get

-- Auf Sprachänderungen reagieren.
function DisplayText.onChanged(callback)
	assert(type(callback) == "function", "[DisplayText] onChanged erwartet eine Funktion!")
	return languageChanged.Event:Connect(callback)
end

---------------------------------------------------------------------------
-- Labels fest an einen Schlüssel binden
---------------------------------------------------------------------------

local boundLabels = setmetatable({}, {__mode = "k"})

languageChanged.Event:Connect(function()
	for label, data in pairs(boundLabels) do
		if label.Parent then
			label.Text = DisplayText.get(data.key, table.unpack(data.arguments, 1, data.arguments.n))
		else
			boundLabels[label] = nil
		end
	end
end)

function DisplayText.bind(label, key, ...)
	if not label or not (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
		warn("[DisplayText] bind erwartet ein TextLabel, TextButton oder TextBox!")
		return nil
	end

	if type(key) ~= "string" then
		warn("[DisplayText] bind erwartet einen Übersetzungsschlüssel!")
		return nil
	end

	local data = {key = key, arguments = table.pack(...)}
	boundLabels[label] = data
	label.Text = DisplayText.get(key, table.unpack(data.arguments, 1, data.arguments.n))

	return function()
		boundLabels[label] = nil
	end
end

function DisplayText.unbind(label)
	boundLabels[label] = nil
end

return DisplayText
