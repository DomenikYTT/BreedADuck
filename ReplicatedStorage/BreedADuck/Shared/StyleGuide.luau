--[[
=====================================================================================================
  STIL-LEITFADEN UND ZUSAMMENHAENGE – Breed a Duck
=====================================================================================================

  GRUNDREGEL: Jede Sache hat genau EINE Quelle.
  Wer etwas aendert, aendert die Quelle. Alles, was davon abhaengt, zieht automatisch nach.
  Nie Farben, Preise, Namen, Icons oder Modelle an einer zweiten Stelle nachbauen oder abschreiben.

  Beispiel Deko: Ein neues Deko-Objekt braucht nur
    1. einen Eintrag in Shared.DecorData (Name, Preis, Waehrung, Radius)
    2. ein Modell in Build.DecorBuilder (Items[id])
  Daraus entstehen automatisch: das Objekt auf dem Hof (PlotBuilder/PlotView/Placement),
  die Vorschau im Shop, im Plot-Menue, im Limitiert-Bereich und in den Belohnungen.
  Wer das Modell im DecorBuilder umbaut, aendert damit ALLE diese Stellen gleichzeitig.

  Beispiel Icons: Alle 3D-Icons und Vorschauen (Icons, Eier, Enten, Pets, Deko) laufen durch
  UI.IconStyle und nutzen die Werte unten in StyleGuide.Icon. Eine Zahl hier aendert den Look
  JEDES Icons im Spiel (Kontur, Licht, Material, Noppen, Farbsaettigung).

  PRUEFEN nach jeder groesseren Aenderung (Studio-Befehlsleiste):
      require(game.ServerStorage.BreedADuckTools.StyleCheck).run()
  Der Check meldet fehlende Modelle/Icons, kaputte Verweise zwischen den Daten und zeigt,
  welche Skripte von einer Quelle abhaengen:
      require(game.ServerStorage.BreedADuckTools.StyleCheck).who("DecorData")

  Die Landkarte unten (StyleGuide.Links) beschreibt, was zusammengehoert. Wer ein neues System
  baut, traegt es dort ein, damit der Naechste weiss, was er mitaendern muss.
=====================================================================================================
]]

local StyleGuide = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Icon-Stil ("Sticker-Look"): glatte Spielzeug-Oberflaechen, weiches Studiolicht, dunkle Kontur
-- mit etwas dickerer Unterkante. Gilt fuer alle Kit.icon / eggView / duckView / petView / modelView.
StyleGuide.Icon = {
	-- Oberflaeche der Modelle in Icons (die Welt behaelt ihre Noppen)
	studs = false, -- true = Noppen auch in Icons
	material = "SmoothPlastic", -- ersetzt nur "Plastic"; Neon, Metall, Glas usw. bleiben
	saturation = 1.14, -- 1 = Originalfarben
	brightness = 1.05,

	-- Licht im Icon
	ambient = rgb(206, 204, 224),
	light = rgb(255, 250, 238),
	lightDirection = Vector3.new(-0.4, -0.9, 0.75),

	-- Kontur: Dicke in Pixeln = Icon-Groesse * perSize, begrenzt auf minPx..maxPx
	outline = {enabled = true, color = rgb(36, 28, 62), perSize = 0.03, minPx = 1.2, maxPx = 3},
	-- Unterkante: Kontur nach unten verlaengert (wirkt wie ein dicker Sticker)
	base = {enabled = true, color = rgb(24, 18, 44), perSize = 0.012, minPx = 0.6, maxPx = 1.4},

	-- Leistungsgrenzen
	buildsPerFrame = 6, -- so viele Icons bekommen pro Bild ihre Kontur (verteilt die Last)
	maxParts = 400, -- groessere Modelle bekommen keine Kontur
}

-- Landkarte der Zusammenhaenge -----------------------------------------------------------------
-- source  = die eine Quelle der Daten (hier aendern)
-- builder = baut daraus 3D-Modelle (Welt UND Vorschauen nutzen denselben Builder)
-- world   = baut/zeigt es in der Welt
-- ui      = zeigt es in Fenstern
-- server  = prueft Kaeufe/Belohnungen
-- note    = worauf man achten muss
StyleGuide.Links = {
	Decor = {
		source = "ReplicatedStorage.BreedADuck.Shared.DecorData",
		builder = "ReplicatedStorage.BreedADuck.Build.DecorBuilder (Items[id])",
		world = {"ServerScriptService.BreedADuckServer.PlotBuilder", "PlotService", "Client.Systems.PlotView", "Client.Systems.Placement"},
		ui = {"UI.ShopKit.decorView", "UI.ShopPanel (Limitiert, Event)", "UI.PlotPanel", "UI.AdminPanel"},
		server = {"ShopService", "CurrencyService", "GameService", "Shared.Rewards"},
		note = "Neue Deko: DecorData + DecorBuilder. Limitierte Deko zusaetzlich in ShopData.LimitedPool, Event-Deko in ShopData.EventShop.",
	},
	Eggs = {
		source = "Shared.EggData (Huehner-/Enten-Eier), Shared.PetEggData (Pet-Eier)",
		builder = "Build.EggBuilder",
		world = {"PlotBuilder", "Client.Systems.PlotView", "Client.Systems.HatchScene", "Client.Systems.PetCrack", "Client.Systems.IncubatorMarkers"},
		ui = {"UI.Kit.eggView", "UI.EggShopPanel", "UI.PetShopPanel", "UI.ShopPanel (Pet Eggs)", "UI.InventoryPanel", "UI.IncubatorPanel"},
		server = {"GameService", "ShopService", "PetService", "StockService"},
		note = "Farben/Muster eines Eis nur in EggData/PetEggData aendern – Welt, Brutanimation und alle Karten folgen.",
	},
	Ducks = {
		source = "Shared.DuckData",
		builder = "Build.DuckBuilder",
		world = {"Client.Systems.PlotView", "Client.Systems.HatchScene", "Client.Systems.Companion", "Intro.Actors"},
		ui = {"UI.Kit.duckView", "UI.DucksPanel", "UI.CollectionPanel", "UI.EggShopPanel"},
		server = {"GameService", "CurrencyService", "CandyService"},
		note = "Neue Ente: DuckData-Eintrag; Aussehen kommt aus DuckBuilder anhand der Daten.",
	},
	Pets = {
		source = "Shared.PetData, Shared.PetEggData",
		builder = "Build.PetBuilder",
		world = {"Client.Systems.PetFollow", "Client.Systems.PetCrack"},
		ui = {"UI.PetPanel", "UI.PetShopPanel", "UI.PetSlotsPanel", "UI.ShopPanel (Pet Eggs)"},
		server = {"PetService", "CurrencyService"},
		note = "Pet-Boni nur in PetData.Bonuses aendern; Texte kommen ueber PetData.bonusText.",
	},
	Icons = {
		source = "Shared.IconImages (in Blender gerenderte Bilder, Vorrang) > UI.IconsShop (cat_*, pass_*, boost_*) > UI.Icons (BUILDERS) + Stil in StyleGuide.Icon",
		builder = "Blender: Downloads/BreedADuck_Blender/HubStar/ShopIcons.blend (Bilder); UI.IconStyle (Kontur, Licht, Material der 3D-Icons)",
		world = {},
		ui = {"Kit.icon(name) ueberall", "Shared-Daten mit icon = \"name\" (ShopData, MonetizationData, VipData, ...)"},
		server = {},
		note = "Icon-Namen in Daten muessen in UI.Icons oder UI.IconsShop existieren – sonst erscheint der Stern. Neuer Gamepass/Boost = eigenes Icon in IconsShop + icon/badge in den Daten. StyleCheck findet fehlende.",
	},
	Shop = {
		source = "Shared.ShopData (Boosts, Limitiert, Event), Shared.MonetizationData (Gamepasses, Robux-Pakete)",
		builder = "–",
		world = {"BreedADuckTools.StudShops (Laeden im Hub)"},
		ui = {"UI.ShopPanel", "UI.ShopKit", "UI.DucklingsPanel", "UI.HudExtras"},
		server = {"ShopService", "MonetizationService", "CurrencyService"},
		note = "Preise nur in den Daten aendern. Gamepass-/Produkt-IDs muessen zu den echten Roblox-IDs passen.",
	},
	Look = {
		source = "Shared.Theme (Farben, Schriften, Animationen) + StyleGuide.Icon",
		builder = "UI.Kit (Knoepfe, Karten, Muster), UI.ShopKit, UI.Panels",
		world = {"Build.PartKit (Noppen-Bausteine)", "BreedADuckTools.StudKit"},
		ui = {"alle Fenster"},
		server = {},
		note = "Neue Fenster immer mit Kit/Panels bauen statt eigener Frames – dann wirken Stil-Aenderungen ueberall.",
	},
}

return StyleGuide
