local Translations = {}

-- Die Übersetzungen findet man als ModuleScripts unter diesem Skript,
-- benannt als z.B. "en_us", "de_de", "it", "es" oder "fr".
-- Jedes Modul gibt { name = "...", fallback = true/false/"sprache", keys = { ["schluessel"] = "Text" } } zurück.
-- Standardsprache (und Rückfall für fehlende Schlüssel) ist Englisch.

Translations.DEFAULT_LANGUAGE = "en_us"

local loaded = {}

function Translations.getLanguages()
	local languages = {}

	for _, translation in ipairs(script:GetChildren()) do
		if translation:IsA("ModuleScript") then
			table.insert(languages, translation.Name)
		end
	end

	table.sort(languages, function(a, b)
		-- Standardsprache immer zuerst, danach alphabetisch.
		if a == Translations.DEFAULT_LANGUAGE then return true end
		if b == Translations.DEFAULT_LANGUAGE then return false end
		return a < b
	end)

	return languages
end

function Translations.getAsList(languageKey: string)
	if type(languageKey) ~= "string" then
		return nil
	end

	local cached = loaded[languageKey]
	if cached ~= nil then
		return cached or nil
	end

	local translation = script:FindFirstChild(languageKey)

	if not translation or not translation:IsA("ModuleScript") then
		warn("Kein gültiges Sprach-ModuleScript für '" .. languageKey .. "' gefunden.")
		loaded[languageKey] = false
		return nil
	end

	local success, result = pcall(require, translation)

	if not success then
		warn("Fehler beim Laden der Sprache '" .. languageKey .. "':", result)
		loaded[languageKey] = false
		return nil
	end

	if type(result) ~= "table" then
		warn("Das Sprachmodul '" .. languageKey .. "' gibt keine Tabelle zurück.")
		loaded[languageKey] = false
		return nil
	end

	loaded[languageKey] = result
	return result
end

function Translations.get(languageKey: string, key: string)
	local language = Translations.getAsList(languageKey)

	if not language then
		language = Translations.getAsList(Translations.DEFAULT_LANGUAGE)
		if not language then
			return nil
		end
	end

	-- Zuerst in der ausgewählten Sprache suchen.
	local value = language.keys and language.keys[key]

	if value ~= nil then
		return value
	end

	-- Fallback-Sprache verwenden (Standard: Englisch).
	if language.fallback then
		local fallbackKey = if type(language.fallback) == "string" then language.fallback else Translations.DEFAULT_LANGUAGE

		if fallbackKey ~= languageKey then
			local fallbackLanguage = Translations.getAsList(fallbackKey)

			if fallbackLanguage and fallbackLanguage.keys then
				return fallbackLanguage.keys[key]
			end
		end
	end

	return nil
end

return Translations
