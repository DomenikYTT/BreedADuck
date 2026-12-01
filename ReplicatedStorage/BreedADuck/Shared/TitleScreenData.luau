--!strict
-- Inhalte des Titelbildschirms (UI.TitleScreen): Neuigkeiten, Credits, Gruppe. Neue Eintraege
-- einfach oben in News einfuegen (neueste zuerst). kind: "update", "event" oder "patch".
-- Texte auf Deutsch (title/text) und Englisch (titleEn/textEn); Englisch ist Standard.
local TitleScreenData = {}


local News = require(game.ReplicatedStorage.BreedADuck.News)


-- Roblox-Gruppe "Breed A Duck!" (Gruppen-Knopf im Titelbildschirm)
TitleScreenData.GROUP_ID = 367397615
TitleScreenData.GROUP_NAME = "Breed A Duck!"

TitleScreenData.VERSION = "Version 2.0 · Major Update"

TitleScreenData.News = News.get()
TitleScreenData.Kinds = {
	update = {label = "UPDATE", color = Color3.fromRGB(48, 184, 214)},
	event = {label = "EVENT", color = Color3.fromRGB(176, 110, 255)},
	patch = {label = "PATCH", color = Color3.fromRGB(88, 200, 110)},
	live = {label = "JETZT LIVE", labelEn = "LIVE NOW", color = Color3.fromRGB(242, 92, 98)},
}

TitleScreenData.Credits = {
	{role = "Idee & Entwicklung", roleEn = "Idea & Development", names = {"Thukuna (@Xatolex_Gamer)"}},
	{role = "Team & Tests", roleEn = "Team & Testing", names = {"@Domi22082010"}},
	{role = "Musik", roleEn = "Music", names = {"APM Music (Roblox-Musikbibliothek)"}, namesEn = {"APM Music (Roblox music library)"}},
	{role = "Soundeffekte", roleEn = "Sound effects", names = {"Pro Sound Effects (Roblox-Bibliothek)"}, namesEn = {"Pro Sound Effects (Roblox library)"}},
	{role = "Danke", roleEn = "Thank you", names = {"an alle Spielerinnen und Spieler und die Gruppe „Breed A Duck!“"}, namesEn = {"to all players and the \"Breed A Duck!\" group"}},
}

return TitleScreenData
