--------------------------
-- Nicht Aktuell, jetzt --
-- in Translations      --
-- Findbar.             --
--------------------------

-- VERALTET


-- ALTER CODE
--[[
local Localization = {}

Localization.DefaultLanguage = "en"

Localization.Languages = {
	{ code = "de", name = "Deutsch", short = "DE" },
	{ code = "en", name = "English", short = "EN" },
	{ code = "es", name = "Español", short = "ES" },
	{ code = "it", name = "Italiano", short = "IT" },
	{ code = "fr", name = "Français", short = "FR" },
}

local supported: {[string]: boolean} = {}
for _, entry in ipairs(Localization.Languages) do
	supported[entry.code] = true
end

local translations: {[string]: {[string]: string}} = {
	de = {
		["achievements.done"] = "Geschafft!",
		["achievements.summary"] = "{1} von {2} Erfolgen geschafft",

		["confirm.cancel"] = "Abbrechen",
		["confirm.title"] = "Bist du sicher?",

		["daily.claim"] = "Abholen",
		["daily.claimed"] = "Abgeholt",
		["daily.day"] = "Tag {1}",
		["daily.desc"] = "Hol dir jeden Tag deine Belohnung. Bleibt die Serie bestehen, wird sie immer besser. Coins wachsen mit deiner Hof-Stufe.",
		["daily.claimDay"] = "Tag {1} abholen!",
		["daily.exclusive"] = "Exklusiv",
		["daily.returnIn"] = "Wieder da in {1}",
		["daily.streakMany"] = "Serie: {1} Tage – bis morgen!",
		["daily.streakOne"] = "Serie: 1 Tag – bis morgen!",
		["daily.todayLine"] = "Heute: Tag {1} von 7",
		["daily.welcome"] = "Komm jeden Tag vorbei! Bleibt die Serie bestehen, wird es immer besser – an Tag 7 wartet die exklusive Sunny Duck.",
		["daily.today"] = "Heute",

		["hud.basket"] = "Korb {1} · {2}",
		["hud.basketEmpty"] = "Korb leer",
		["hud.collectAll"] = "Alle einsammeln",
		["hud.collectCount"] = "{1} einsammeln",
		["hud.sell"] = "Verkaufen",
	["hud.tutorialLocked"] = "Schließe zuerst das Tutorial ab!",
	["hud.dailyReady"] = "Tagesbonus liegt am Marktplatz bereit!",
		["hud.sellAmount"] = "Verkaufen  +{1}",

		["label.eggShopTitle"] = "EIER-LADEN",
		["label.eggShopSub"] = "Brut-Eier für deine Zucht",
		["label.achievementsTitle"] = "ERFOLGE",
		["label.achievementsSub"] = "Meilensteine & Belohnungen",
		["label.petShopTitle"] = "PET-LADEN",
		["label.petShopSub"] = "Pets mit Boni – knack Eier mit Goldbarren!",
		["label.workshopTitle"] = "WERKSTATT",
		["label.workshopSub"] = "Upgrades für deinen Hof",
		["label.dailyTitle"] = "TAGESBONUS",
		["label.dailySub"] = "Jeden Tag ein Geschenk",
		["label.collectionTitle"] = "SAMMLUNG",
		["label.collectionSub"] = "Alle Enten entdecken",
		["label.marketTitle"] = "EIER-MARKT",
		["label.marketSub"] = "Eier verkaufen",
	["label.premiumTitle"] = "PREMIUM-SHOP",
	["label.premiumSub"] = "Boosts, Pässe & mehr",
		["label.marketBanner"] = "FRISCHE EIER\nzum Bestpreis!",
		["label.vipLounge"] = "👑 VIP-LOUNGE",
		["label.sell"] = "VERKAUFEN",
		["label.farmMenu"] = "HOF-MENÜ",
		["label.farmMenuSub"] = "Upgrades · Biome · Deko",
		["label.freePlot"] = "FREIES GRUNDSTÜCK",
		["label.freePlotSub"] = "Wartet auf neue Züchter",
		["label.npcPetShop"] = "Pet-Laden",
		["label.npcWorkshop"] = "Werkstatt",
		["label.npcEggShop"] = "Eier-Laden",
		["label.npcStarEvents"] = "Sternen-Events",
		["label.npcDaily"] = "Tagesbonus",
		["label.npcMuseum"] = "Museum",
		["label.npcWelcome"] = "Willkommen",
		["label.npcHallOfFame"] = "Ruhmeshalle",
		["label.npcEggMarket"] = "Eier-Markt",
		["label.npcPaul"] = "Postbote Paul",
		["label.npcGerda"] = "Bürgermeisterin Gerda",
		["label.npcKurt"] = "Opa Kurt",
		["label.topGold"] = "Top Gold",
		["label.topDucklings"] = "Top Ducklings",
		["label.topCoins"] = "Top Coins",
		["label.topLive"] = "TOP 100 • LIVE",
		["label.farmOf"] = "{1}s Hof",
		["label.goldPrice"] = "💰 {1} Gold",
		["label.petEgg"] = "{1} Pet-Ei",
		["label.rarity.Common"] = "Gewöhnliches",
		["label.rarity.Uncommon"] = "Ungewöhnliches",
		["label.rarity.Rare"] = "Seltenes",
		["label.rarity.Epic"] = "Episches",
		["label.rarity.Legendary"] = "Legendäres",

		["nav.Achievements"] = "Erfolge",
		["nav.CandyEvent"] = "Candy-Event",
		["nav.CandyProgress"] = "Candy-Belohnungen",
		["nav.Collection"] = "Sammlung",
		["nav.Daily"] = "Bonus",
		["nav.Ducks"] = "Enten",
		["nav.Pets"] = "Pets",
		["nav.Ducklings"] = "Küken",
		["nav.EggShop"] = "Eier-Shop",
		["nav.Inventory"] = "Eier",
		["nav.LuckyWheel"] = "Glücksrad",
		["nav.Plot"] = "Hof",
		["nav.Quests"] = "Quests",
		["nav.Settings"] = "Optionen",
		["nav.Shop"] = "Shop",
		["nav.Titles"] = "Titel",
		["nav.UpgradeShop"] = "Werkstatt",
		["nav.Vip"] = "VIP",

		["objective.buyEgg"] = "Geh zum Eier-Laden am Marktplatz und kaufe dein erstes Basic Egg",
		["objective.buyUpgrade"] = "Geh zur Werkstatt am Marktplatz und kaufe dein erstes Upgrade",
		["objective.collect"] = "Deine Ente legt gleich ein Ei – lauf hin oder tippe es an",
		["objective.expand"] = "Spare auf die erste Hof-Erweiterung",
		["objective.hatching"] = "Dein Ei wird ausgebrütet – gleich schlüpft eine Ente",
		["objective.place"] = "Öffne „Eier“ und setze dein Ei auf den Hof",
		["objective.sell"] = "Verkaufe deine Eier mit „Verkaufen“",
		["objective.marketSell"] = "Verkaufe deine Eier am Eier-Markt oder an deinem Hofstand",

		["panel.Achievements"] = "Ruhmeshalle",
		["panel.Admin"] = "Admin-Panel",
		["panel.CandyEvent"] = "Candy-Event",
		["panel.CandyProgress"] = "Candy-Belohnungen",
		["panel.Collection"] = "Sammlung",
		["panel.Daily"] = "Tägliche Belohnung",
		["panel.Ducks"] = "Meine Enten",
		["panel.Ducklings"] = "Ducklings-Shop",
		["panel.EggShop"] = "Eier-Laden",
		["panel.Inventory"] = "Eier-Korb",
		["panel.LuckyWheel"] = "Glücksrad",
		["panel.Plot"] = "Mein Hof",
		["panel.Quests"] = "Tägliche Quests",
		["panel.Settings"] = "Optionen",
		["panel.Shop"] = "Shop",
		["panel.Titles"] = "Titel",
		["panel.UpgradeShop"] = "Werkstatt",
		["panel.Vip"] = "VIP",

		["settings.duckLabels"] = "Entennamen",
		["settings.hatchCam"] = "Hatch-Kinofilm",
		["settings.intro"] = "Intro-Film",
		["settings.language"] = "Sprache",
		["settings.languageChanged"] = "Sprache geändert: {1}",
		["settings.music"] = "Musik",
		["settings.notSaved"] = "Speichern ist hier nicht aktiv (Test in Studio ohne veröffentlichten Ort).",
		["settings.outlines"] = "Comic-Umrisse",
		["settings.particles"] = "Partikel",
		["settings.saved"] = "Dein Fortschritt wird automatisch gespeichert.",
		["settings.sfx"] = "Effekte",
		["settings.shadows"] = "Schatten",
		["settings.uiScale"] = "UI-Größe",
		["settings.watch"] = "Ansehen",
		["settings.no_quack"] = "Stumme Alle Enten",
		["settings.event-music"] = "Event Musik",

		["travel.hub"] = "Markt",
		["travel.plot"] = "Mein Hof",
	},

	en = {
		["achievements.done"] = "Done!",
		["achievements.summary"] = "{1} of {2} achievements completed",

		["confirm.cancel"] = "Cancel",
		["confirm.title"] = "Are you sure?",

		["daily.claim"] = "Claim",
		["daily.claimed"] = "Claimed",
		["daily.day"] = "Day {1}",
		["daily.desc"] = "Claim your reward every day. Keep the streak going and it gets better and better. Coins grow with your farm level.",
		["daily.claimDay"] = "Claim Day {1}!",
		["daily.exclusive"] = "Exclusive",
		["daily.returnIn"] = "Back in {1}",
		["daily.streakMany"] = "Streak: {1} days – see you tomorrow!",
		["daily.streakOne"] = "Streak: 1 day – see you tomorrow!",
		["daily.todayLine"] = "Today: Day {1} of 7",
		["daily.welcome"] = "Come back every day! Keep the streak going and it gets better and better – an exclusive Sunny Duck awaits on day 7.",
		["daily.today"] = "Today",

		["hud.basket"] = "Basket {1} · {2}",
		["hud.basketEmpty"] = "Basket empty",
		["hud.collectAll"] = "Collect All",
		["hud.collectCount"] = "Collect {1}",
		["hud.sell"] = "Sell",
		["hud.sellAmount"] = "Sell  +{1}",

		["label.eggShopTitle"] = "EGG SHOP",
		["label.eggShopSub"] = "Hatching eggs for your breeding",
		["label.achievementsTitle"] = "ACHIEVEMENTS",
		["label.achievementsSub"] = "Milestones & rewards",
		["label.petShopTitle"] = "PET SHOP",
		["label.petShopSub"] = "Pets with bonuses – crack eggs with gold bars!",
		["label.workshopTitle"] = "WORKSHOP",
		["label.workshopSub"] = "Upgrades for your farm",
		["label.dailyTitle"] = "DAILY BONUS",
		["label.dailySub"] = "A gift every day",
		["label.collectionTitle"] = "COLLECTION",
		["label.collectionSub"] = "Discover all ducks",
		["label.marketTitle"] = "EGG MARKET",
		["label.marketSub"] = "Sell eggs",
		["label.marketBanner"] = "FRESH EGGS\nat the best price!",
		["label.vipLounge"] = "👑 VIP LOUNGE",
		["label.sell"] = "SELL",
		["label.farmMenu"] = "FARM MENU",
		["label.farmMenuSub"] = "Upgrades · Biomes · Decor",
		["label.freePlot"] = "FREE PLOT",
		["label.freePlotSub"] = "Waiting for new breeders",
		["label.npcPetShop"] = "Pet Shop",
		["label.npcWorkshop"] = "Workshop",
		["label.npcEggShop"] = "Egg Shop",
		["label.npcStarEvents"] = "Star Events",
		["label.npcDaily"] = "Daily Bonus",
		["label.npcMuseum"] = "Museum",
		["label.npcWelcome"] = "Welcome",
		["label.npcHallOfFame"] = "Hall of Fame",
		["label.npcEggMarket"] = "Egg Market",
		["label.npcPaul"] = "Postman Paul",
		["label.npcGerda"] = "Mayor Gerda",
		["label.npcKurt"] = "Grandpa Kurt",
		["label.topGold"] = "Top Gold",
		["label.topDucklings"] = "Top Ducklings",
		["label.topCoins"] = "Top Coins",
		["label.topLive"] = "TOP 100 • LIVE",
		["label.farmOf"] = "{1}'s Farm",
		["label.goldPrice"] = "💰 {1} Gold",
		["label.petEgg"] = "{1} Pet Egg",
		["label.rarity.Common"] = "Common",
		["label.rarity.Uncommon"] = "Uncommon",
		["label.rarity.Rare"] = "Rare",
		["label.rarity.Epic"] = "Epic",
		["label.rarity.Legendary"] = "Legendary",

		["nav.Achievements"] = "Achievements",
		["nav.CandyEvent"] = "Candy Event",
		["nav.CandyProgress"] = "Candy Rewards",
		["nav.Collection"] = "Collection",
		["nav.Daily"] = "Bonus",
		["nav.Ducks"] = "Ducks",
		["nav.Pets"] = "Pets",
		["nav.Ducklings"] = "Ducklings",
		["nav.EggShop"] = "Egg Shop",
		["nav.Inventory"] = "Eggs",
		["nav.LuckyWheel"] = "Lucky Wheel",
		["nav.Plot"] = "Farm",
		["nav.Quests"] = "Quests",
		["nav.Settings"] = "Settings",
		["nav.Shop"] = "Shop",
		["nav.Titles"] = "Titles",
		["nav.UpgradeShop"] = "Workshop",
		["nav.Vip"] = "VIP",

		["objective.buyEgg"] = "Buy your first Basic Egg in the shop",
		["objective.buyUpgrade"] = "Buy your first upgrade in the Workshop",
		["objective.collect"] = "Your duck is about to lay an egg – walk over or tap it",
		["objective.expand"] = "Save up for your first farm expansion",
		["objective.hatching"] = "Your egg is hatching – a duck will appear soon",
		["objective.place"] = "Open “Eggs” and place your egg on the farm",
		["objective.sell"] = "Sell your eggs with “Sell”",
		["objective.marketSell"] = "Sell your eggs at the market or your farm stand.",

		["panel.Achievements"] = "Hall of Fame",
		["panel.Admin"] = "Admin Panel",
		["panel.CandyEvent"] = "Candy Event",
		["panel.CandyProgress"] = "Candy Rewards",
		["panel.Collection"] = "Collection",
		["panel.Daily"] = "Daily Reward",
		["panel.Ducks"] = "My Ducks",
		["panel.Ducklings"] = "Ducklings Shop",
		["panel.EggShop"] = "Egg Shop",
		["panel.Inventory"] = "Egg Basket",
		["panel.LuckyWheel"] = "Lucky Wheel",
		["panel.Plot"] = "My Farm",
		["panel.Quests"] = "Daily Quests",
		["panel.Settings"] = "Settings",
		["panel.Shop"] = "Shop",
		["panel.Titles"] = "Titles",
		["panel.UpgradeShop"] = "Workshop",
		["panel.Vip"] = "VIP",

		["settings.duckLabels"] = "Duck Names",
		["settings.hatchCam"] = "Hatch Cinematic",
		["settings.intro"] = "Intro Movie",
		["settings.language"] = "Language",
		["settings.languageChanged"] = "Language changed to {1}.",
		["settings.music"] = "Music",
		["settings.notSaved"] = "Saving is disabled here (Studio test without a published place).",
		["settings.outlines"] = "Comic Outlines",
		["settings.particles"] = "Particles",
		["settings.saved"] = "Your progress is saved automatically.",
		["settings.sfx"] = "Effects",
		["settings.shadows"] = "Shadows",
		["settings.uiScale"] = "UI Size",
		["settings.watch"] = "Watch",
		["settings.no_quack"] = "Mute All Ducks",
		["settings.event-music"] = "Event Music",

		["travel.hub"] = "Market",
		["travel.plot"] = "My Farm",
	},

	es = {
		["achievements.done"] = "¡Hecho!",
		["achievements.summary"] = "{1} de {2} logros completados",

		["confirm.cancel"] = "Cancelar",
		["confirm.title"] = "¿Estás seguro?",

		["daily.claim"] = "Reclamar",
		["daily.claimed"] = "Reclamado",
		["daily.day"] = "Día {1}",
		["daily.desc"] = "Recoge tu recompensa cada día. Mantén la racha y será cada vez mejor. Las monedas crecen con el nivel de tu granja.",
		["daily.claimDay"] = "¡Reclamar día {1}!",
		["daily.exclusive"] = "Exclusivo",
		["daily.returnIn"] = "Vuelve en {1}",
		["daily.streakMany"] = "Racha: {1} días – ¡hasta mañana!",
		["daily.streakOne"] = "Racha: 1 día – ¡hasta mañana!",
		["daily.todayLine"] = "Hoy: día {1} de 7",
		["daily.welcome"] = "¡Vuelve cada día! Mantén la racha y será cada vez mejor: en el día 7 te espera el exclusivo Sunny Duck.",
		["daily.today"] = "Hoy",

		["hud.basket"] = "Cesta {1} · {2}",
		["hud.basketEmpty"] = "Cesta vacía",
		["hud.collectAll"] = "Recoger todo",
		["hud.collectCount"] = "Recoger {1}",
		["hud.sell"] = "Vender",
		["hud.sellAmount"] = "Vender  +{1}",

		["label.eggShopTitle"] = "TIENDA DE HUEVOS",
		["label.eggShopSub"] = "Huevos de incubación para tu cría",
		["label.achievementsTitle"] = "LOGROS",
		["label.achievementsSub"] = "Hitos y recompensas",
		["label.petShopTitle"] = "TIENDA DE MASCOTAS",
		["label.petShopSub"] = "¡Mascotas con bonos: abre huevos con lingotes de oro!",
		["label.workshopTitle"] = "TALLER",
		["label.workshopSub"] = "Mejoras para tu granja",
		["label.dailyTitle"] = "BONO DIARIO",
		["label.dailySub"] = "Un regalo cada día",
		["label.collectionTitle"] = "COLECCIÓN",
		["label.collectionSub"] = "Descubre todos los patos",
		["label.marketTitle"] = "MERCADO DE HUEVOS",
		["label.marketSub"] = "Vender huevos",
		["label.marketBanner"] = "HUEVOS FRESCOS\n¡al mejor precio!",
		["label.vipLounge"] = "👑 SALA VIP",
		["label.sell"] = "VENDER",
		["label.farmMenu"] = "MENÚ DE LA GRANJA",
		["label.farmMenuSub"] = "Mejoras · Biomas · Decoración",
		["label.freePlot"] = "PARCELA LIBRE",
		["label.freePlotSub"] = "Esperando nuevos criadores",
		["label.npcPetShop"] = "Tienda de mascotas",
		["label.npcWorkshop"] = "Taller",
		["label.npcEggShop"] = "Tienda de huevos",
		["label.npcStarEvents"] = "Eventos de estrellas",
		["label.npcDaily"] = "Bono diario",
		["label.npcMuseum"] = "Museo",
		["label.npcWelcome"] = "Bienvenido",
		["label.npcHallOfFame"] = "Salón de la Fama",
		["label.npcEggMarket"] = "Mercado de huevos",
		["label.npcPaul"] = "Paul el cartero",
		["label.npcGerda"] = "Alcaldesa Gerda",
		["label.npcKurt"] = "Abuelo Kurt",
		["label.topGold"] = "Mejor oro",
		["label.topDucklings"] = "Top patitos",
		["label.topCoins"] = "Top monedas",
		["label.topLive"] = "TOP 100 • EN VIVO",
		["label.farmOf"] = "Granja de {1}",
		["label.goldPrice"] = "💰 {1} de oro",
		["label.petEgg"] = "Huevo de mascota {1}",
		["label.rarity.Common"] = "común",
		["label.rarity.Uncommon"] = "poco común",
		["label.rarity.Rare"] = "raro",
		["label.rarity.Epic"] = "épico",
		["label.rarity.Legendary"] = "legendario",

		["nav.Achievements"] = "Logros",
		["nav.CandyEvent"] = "Evento de caramelos",
		["nav.CandyProgress"] = "Recompensas de caramelos",
		["nav.Collection"] = "Colección",
		["nav.Daily"] = "Bono",
		["nav.Ducks"] = "Patos",
		["nav.Pets"] = "Mascotas",
		["nav.Ducklings"] = "Patitos",
		["nav.EggShop"] = "Tienda de huevos",
		["nav.Inventory"] = "Huevos",
		["nav.LuckyWheel"] = "Ruleta de la suerte",
		["nav.Plot"] = "Granja",
		["nav.Quests"] = "Misiones",
		["nav.Settings"] = "Ajustes",
		["nav.Shop"] = "Tienda",
		["nav.Titles"] = "Títulos",
		["nav.UpgradeShop"] = "Taller",
		["nav.Vip"] = "VIP",

		["objective.buyEgg"] = "Compra tu primer Basic Egg en la tienda",
		["objective.buyUpgrade"] = "Compra tu primera mejora en el Taller",
		["objective.collect"] = "Tu pato está a punto de poner un huevo: acércate o tócalo",
		["objective.expand"] = "Ahorra para tu primera ampliación de granja",
		["objective.hatching"] = "Tu huevo se está incubando: pronto nacerá un pato",
		["objective.place"] = "Abre «Huevos» y coloca tu huevo en la granja",
		["objective.sell"] = "Vende tus huevos con «Vender»",
		["objective.marketSell"] = "Vende tus huevos en el mercado o en el puesto de tu granja.",

		["panel.Achievements"] = "Salón de la Fama",
		["panel.Admin"] = "Panel de admin",
		["panel.CandyEvent"] = "Evento de caramelos",
		["panel.CandyProgress"] = "Recompensas de caramelos",
		["panel.Collection"] = "Colección",
		["panel.Daily"] = "Recompensa diaria",
		["panel.Ducks"] = "Mis patos",
		["panel.Ducklings"] = "Tienda de patitos",
		["panel.EggShop"] = "Tienda de huevos",
		["panel.Inventory"] = "Cesta de huevos",
		["panel.LuckyWheel"] = "Ruleta de la suerte",
		["panel.Plot"] = "Mi granja",
		["panel.Quests"] = "Misiones diarias",
		["panel.Settings"] = "Ajustes",
		["panel.Shop"] = "Tienda",
		["panel.Titles"] = "Títulos",
		["panel.UpgradeShop"] = "Taller",
		["panel.Vip"] = "VIP",

		["settings.duckLabels"] = "Nombres de patos",
		["settings.hatchCam"] = "Cinemática de eclosión",
		["settings.intro"] = "Película de intro",
		["settings.language"] = "Idioma",
		["settings.languageChanged"] = "Idioma cambiado a {1}.",
		["settings.music"] = "Música",
		["settings.notSaved"] = "Guardar no está activo aquí (prueba en Studio sin un lugar publicado).",
		["settings.outlines"] = "Contornos cómic",
		["settings.particles"] = "Partículas",
		["settings.saved"] = "Tu progreso se guarda automáticamente.",
		["settings.sfx"] = "Efectos",
		["settings.shadows"] = "Sombras",
		["settings.uiScale"] = "Tamaño de interfaz",
		["settings.watch"] = "Ver",
		["settings.no_quack"] = "Silenciar todos los patos",
		["settings.event-music"] = "música para eventos",

		["travel.hub"] = "Mercado",
		["travel.plot"] = "Mi granja",
	},

	it = {
		["achievements.done"] = "Fatto!",
		["achievements.summary"] = "{1} di {2} obiettivi completati",

		["confirm.cancel"] = "Annulla",
		["confirm.title"] = "Sei sicuro?",

		["daily.claim"] = "Ritira",
		["daily.claimed"] = "Ritirato",
		["daily.day"] = "Giorno {1}",
		["daily.desc"] = "Ritira la tua ricompensa ogni giorno. Mantieni la serie e diventerà sempre migliore. Le monete crescono con il livello della fattoria.",
		["daily.claimDay"] = "Ritira il giorno {1}!",
		["daily.exclusive"] = "Esclusivo",
		["daily.returnIn"] = "Di nuovo tra {1}",
		["daily.streakMany"] = "Serie: {1} giorni – a domani!",
		["daily.streakOne"] = "Serie: 1 giorno – a domani!",
		["daily.todayLine"] = "Oggi: giorno {1} di 7",
		["daily.welcome"] = "Torna ogni giorno! Mantieni la serie e diventerà sempre migliore: al giorno 7 ti aspetta l'esclusiva Sunny Duck.",
		["daily.today"] = "Oggi",

		["hud.basket"] = "Cesto {1} · {2}",
		["hud.basketEmpty"] = "Cesto vuoto",
		["hud.collectAll"] = "Raccogli tutto",
		["hud.collectCount"] = "Raccogli {1}",
		["hud.sell"] = "Vendi",
		["hud.sellAmount"] = "Vendi  +{1}",

		["label.eggShopTitle"] = "NEGOZIO DI UOVA",
		["label.eggShopSub"] = "Uova da cova per il tuo allevamento",
		["label.achievementsTitle"] = "OBIETTIVI",
		["label.achievementsSub"] = "Traguardi e ricompense",
		["label.petShopTitle"] = "NEGOZIO DI PET",
		["label.petShopSub"] = "Pet con bonus: schiudi le uova con lingotti d'oro!",
		["label.workshopTitle"] = "OFFICINA",
		["label.workshopSub"] = "Potenziamenti per la tua fattoria",
		["label.dailyTitle"] = "BONUS GIORNALIERO",
		["label.dailySub"] = "Un regalo ogni giorno",
		["label.collectionTitle"] = "COLLEZIONE",
		["label.collectionSub"] = "Scopri tutte le anatre",
		["label.marketTitle"] = "MERCATO DELLE UOVA",
		["label.marketSub"] = "Vendi uova",
		["label.marketBanner"] = "UOVA FRESCHE\nal miglior prezzo!",
		["label.vipLounge"] = "👑 LOUNGE VIP",
		["label.sell"] = "VENDI",
		["label.farmMenu"] = "MENU DELLA FATTORIA",
		["label.farmMenuSub"] = "Potenziamenti · Biomi · Decorazioni",
		["label.freePlot"] = "TERRENO LIBERO",
		["label.freePlotSub"] = "In attesa di nuovi allevatori",
		["label.npcPetShop"] = "Negozio di pet",
		["label.npcWorkshop"] = "Officina",
		["label.npcEggShop"] = "Negozio di uova",
		["label.npcStarEvents"] = "Eventi stellari",
		["label.npcDaily"] = "Bonus giornaliero",
		["label.npcMuseum"] = "Museo",
		["label.npcWelcome"] = "Benvenuto",
		["label.npcHallOfFame"] = "Albo d'oro",
		["label.npcEggMarket"] = "Mercato delle uova",
		["label.npcPaul"] = "Paul il postino",
		["label.npcGerda"] = "Sindaca Gerda",
		["label.npcKurt"] = "Nonno Kurt",
		["label.topGold"] = "Top oro",
		["label.topDucklings"] = "Top paperotti",
		["label.topCoins"] = "Top monete",
		["label.topLive"] = "TOP 100 • LIVE",
		["label.farmOf"] = "Fattoria di {1}",
		["label.goldPrice"] = "💰 {1} oro",
		["label.petEgg"] = "Uovo pet {1}",
		["label.rarity.Common"] = "comune",
		["label.rarity.Uncommon"] = "non comune",
		["label.rarity.Rare"] = "raro",
		["label.rarity.Epic"] = "epico",
		["label.rarity.Legendary"] = "leggendario",

		["nav.Achievements"] = "Obiettivi",
		["nav.CandyEvent"] = "Evento caramelle",
		["nav.CandyProgress"] = "Ricompense caramelle",
		["nav.Collection"] = "Collezione",
		["nav.Daily"] = "Bonus",
		["nav.Ducks"] = "Anatre",
		["nav.Pets"] = "Animali",
		["nav.Ducklings"] = "Paperi",
		["nav.EggShop"] = "Negozio di uova",
		["nav.Inventory"] = "Uova",
		["nav.LuckyWheel"] = "Ruota della fortuna",
		["nav.Plot"] = "Fattoria",
		["nav.Quests"] = "Missioni",
		["nav.Settings"] = "Impostazioni",
		["nav.Shop"] = "Negozio",
		["nav.Titles"] = "Titoli",
		["nav.UpgradeShop"] = "Officina",
		["nav.Vip"] = "VIP",

		["objective.buyEgg"] = "Compra il tuo primo Basic Egg nel negozio",
		["objective.buyUpgrade"] = "Compra il tuo primo potenziamento nell'Officina",
		["objective.collect"] = "La tua anatra sta per deporre un uovo: avvicinati o toccalo",
		["objective.expand"] = "Risparmia per il primo ampliamento della fattoria",
		["objective.hatching"] = "Il tuo uovo si sta schiudendo: presto nascerà un'anatra",
		["objective.place"] = "Apri «Uova» e metti l'uovo nella fattoria",
		["objective.sell"] = "Vendi le tue uova con «Vendi»",
		["objective.marketSell"] = "Vendi le uova al mercato o alla bancarella della tua fattoria.",

		["panel.Achievements"] = "Albo d'oro",
		["panel.Admin"] = "Pannello admin",
		["panel.CandyEvent"] = "Evento caramelle",
		["panel.CandyProgress"] = "Ricompense caramelle",
		["panel.Collection"] = "Collezione",
		["panel.Daily"] = "Ricompensa giornaliera",
		["panel.Ducks"] = "Le mie anatre",
		["panel.Ducklings"] = "Negozio di paperi",
		["panel.EggShop"] = "Negozio di uova",
		["panel.Inventory"] = "Cesto delle uova",
		["panel.LuckyWheel"] = "Ruota della fortuna",
		["panel.Plot"] = "La mia fattoria",
		["panel.Quests"] = "Missioni giornaliere",
		["panel.Settings"] = "Impostazioni",
		["panel.Shop"] = "Negozio",
		["panel.Titles"] = "Titoli",
		["panel.UpgradeShop"] = "Officina",
		["panel.Vip"] = "VIP",

		["settings.duckLabels"] = "Nomi delle anatre",
		["settings.hatchCam"] = "Filmato di schiusa",
		["settings.intro"] = "Filmato introduttivo",
		["settings.language"] = "Lingua",
		["settings.languageChanged"] = "Lingua cambiata in {1}.",
		["settings.music"] = "Musica",
		["settings.notSaved"] = "Il salvataggio non è attivo qui (test in Studio senza luogo pubblicato).",
		["settings.outlines"] = "Contorni fumetto",
		["settings.particles"] = "Particelle",
		["settings.saved"] = "I tuoi progressi vengono salvati automaticamente.",
		["settings.sfx"] = "Effetti",
		["settings.shadows"] = "Ombre",
		["settings.uiScale"] = "Dimensione UI",
		["settings.watch"] = "Guarda",
		["settings.no_quack"] = "Silenzia tutte le anatre",
		["settings.event-music"] = "musica per eventi",

		["travel.hub"] = "Mercato",
		["travel.plot"] = "La mia fattoria",
	},

	fr = {
		["achievements.done"] = "Terminé !",
		["achievements.summary"] = "{1} sur {2} succès terminés",

		["confirm.cancel"] = "Annuler",
		["confirm.title"] = "Es-tu sûr ?",

		["daily.claim"] = "Récupérer",
		["daily.claimed"] = "Récupéré",
		["daily.day"] = "Jour {1}",
		["daily.desc"] = "Récupère ta récompense chaque jour. Garde ta série et elle s'améliore de plus en plus. Les pièces augmentent avec le niveau de ta ferme.",
		["daily.claimDay"] = "Récupérer le jour {1} !",
		["daily.exclusive"] = "Exclusif",
		["daily.returnIn"] = "De retour dans {1}",
		["daily.streakMany"] = "Série : {1} jours – à demain !",
		["daily.streakOne"] = "Série : 1 jour – à demain !",
		["daily.todayLine"] = "Aujourd'hui : jour {1} sur 7",
		["daily.welcome"] = "Reviens chaque jour ! Garde ta série et elle s'améliore de plus en plus – une Sunny Duck exclusive t'attend au jour 7.",
		["daily.today"] = "Aujourd'hui",

		["hud.basket"] = "Panier {1} · {2}",
		["hud.basketEmpty"] = "Panier vide",
		["hud.collectAll"] = "Tout ramasser",
		["hud.collectCount"] = "Ramasser {1}",
		["hud.sell"] = "Vendre",
		["hud.sellAmount"] = "Vendre  +{1}",

		["label.eggShopTitle"] = "BOUTIQUE D'ŒUFS",
		["label.eggShopSub"] = "Œufs à couver pour ton élevage",
		["label.achievementsTitle"] = "SUCCÈS",
		["label.achievementsSub"] = "Étapes et récompenses",
		["label.petShopTitle"] = "BOUTIQUE DE FAMILIERS",
		["label.petShopSub"] = "Des familiers avec bonus : ouvre des œufs avec des lingots d'or !",
		["label.workshopTitle"] = "ATELIER",
		["label.workshopSub"] = "Améliorations pour ta ferme",
		["label.dailyTitle"] = "BONUS QUOTIDIEN",
		["label.dailySub"] = "Un cadeau chaque jour",
		["label.collectionTitle"] = "COLLECTION",
		["label.collectionSub"] = "Découvre tous les canards",
		["label.marketTitle"] = "MARCHÉ AUX ŒUFS",
		["label.marketSub"] = "Vendre des œufs",
		["label.marketBanner"] = "ŒUFS FRAIS\nau meilleur prix !",
		["label.vipLounge"] = "👑 SALON VIP",
		["label.sell"] = "VENDRE",
		["label.farmMenu"] = "MENU DE LA FERME",
		["label.farmMenuSub"] = "Améliorations · Biomes · Décor",
		["label.freePlot"] = "TERRAIN LIBRE",
		["label.freePlotSub"] = "En attente de nouveaux éleveurs",
		["label.npcPetShop"] = "Boutique de familiers",
		["label.npcWorkshop"] = "Atelier",
		["label.npcEggShop"] = "Boutique d'œufs",
		["label.npcStarEvents"] = "Événements d'étoiles",
		["label.npcDaily"] = "Bonus quotidien",
		["label.npcMuseum"] = "Musée",
		["label.npcWelcome"] = "Bienvenue",
		["label.npcHallOfFame"] = "Panthéon",
		["label.npcEggMarket"] = "Marché aux œufs",
		["label.npcPaul"] = "Paul le facteur",
		["label.npcGerda"] = "Maire Gerda",
		["label.npcKurt"] = "Papy Kurt",
		["label.topGold"] = "Top or",
		["label.topDucklings"] = "Top canetons",
		["label.topCoins"] = "Top pièces",
		["label.topLive"] = "TOP 100 • EN DIRECT",
		["label.farmOf"] = "Ferme de {1}",
		["label.goldPrice"] = "💰 {1} or",
		["label.petEgg"] = "Œuf de familier {1}",
		["label.rarity.Common"] = "commun",
		["label.rarity.Uncommon"] = "peu commun",
		["label.rarity.Rare"] = "rare",
		["label.rarity.Epic"] = "épique",
		["label.rarity.Legendary"] = "légendaire",

		["nav.Achievements"] = "Succès",
		["nav.CandyEvent"] = "Événement bonbons",
		["nav.CandyProgress"] = "Récompenses bonbons",
		["nav.Collection"] = "Collection",
		["nav.Daily"] = "Bonus",
		["nav.Ducks"] = "Canards",
		["nav.Pets"] = "Animaux",
		["nav.Ducklings"] = "Canetons",
		["nav.EggShop"] = "Boutique d'œufs",
		["nav.Inventory"] = "Œufs",
		["nav.LuckyWheel"] = "Roue de la chance",
		["nav.Plot"] = "Ferme",
		["nav.Quests"] = "Quêtes",
		["nav.Settings"] = "Options",
		["nav.Shop"] = "Boutique",
		["nav.Titles"] = "Titres",
		["nav.UpgradeShop"] = "Atelier",
		["nav.Vip"] = "VIP",

		["objective.buyEgg"] = "Achète ton premier Basic Egg dans la boutique",
		["objective.buyUpgrade"] = "Achète ta première amélioration à l'Atelier",
		["objective.collect"] = "Ton canard va pondre un œuf : approche-toi ou touche-le",
		["objective.expand"] = "Économise pour ta première extension de ferme",
		["objective.hatching"] = "Ton œuf couve : un canard va bientôt naître",
		["objective.place"] = "Ouvre « Œufs » et place ton œuf dans la ferme",
		["objective.sell"] = "Vends tes œufs avec « Vendre »",
		["objective.marketSell"] = "Vends tes œufs au marché ou au stand de ta ferme.",

		["panel.Achievements"] = "Panthéon",
		["panel.Admin"] = "Panneau admin",
		["panel.CandyEvent"] = "Événement bonbons",
		["panel.CandyProgress"] = "Récompenses bonbons",
		["panel.Collection"] = "Collection",
		["panel.Daily"] = "Récompense quotidienne",
		["panel.Ducks"] = "Mes canards",
		["panel.Ducklings"] = "Boutique de canetons",
		["panel.EggShop"] = "Boutique d'œufs",
		["panel.Inventory"] = "Panier d'œufs",
		["panel.LuckyWheel"] = "Roue de la chance",
		["panel.Plot"] = "Ma ferme",
		["panel.Quests"] = "Quêtes quotidiennes",
		["panel.Settings"] = "Options",
		["panel.Shop"] = "Boutique",
		["panel.Titles"] = "Titres",
		["panel.UpgradeShop"] = "Atelier",
		["panel.Vip"] = "VIP",

		["settings.duckLabels"] = "Noms des canards",
		["settings.hatchCam"] = "Cinématique d'éclosion",
		["settings.intro"] = "Film d'intro",
		["settings.language"] = "Langue",
		["settings.languageChanged"] = "Langue changée en {1}.",
		["settings.music"] = "Musique",
		["settings.notSaved"] = "La sauvegarde est désactivée ici (test Studio sans lieu publié).",
		["settings.outlines"] = "Contours BD",
		["settings.particles"] = "Particules",
		["settings.saved"] = "Ta progression est sauvegardée automatiquement.",
		["settings.sfx"] = "Effets",
		["settings.shadows"] = "Ombres",
		["settings.uiScale"] = "Taille de l'interface",
		["settings.watch"] = "Regarder",
		["settings.no_quack"] = "Couper le son de tous les canards",
		["settings.event-music"] = "musique pour événement",

		["travel.hub"] = "Marché",
		["travel.plot"] = "Ma ferme",
	},
}

-- ============================================================
-- Katalog der Anzeige-Texte (ehemals DisplayCatalog).
-- Zeilen-Format wie vorher: {Quelle, DE, EN, ES, IT, FR}.
-- Die Seiten liegen als page01..pageNN direkt unter diesem Modul.
-- Zugriff: Localization.Catalog[lang][quelle] oder Localization.get(quelle, lang).
-- ============================================================
local rowSlots: {[string]: number} = { de = 2, en = 3, es = 4, it = 5, fr = 6 }
local catalog: {[string]: {[string]: string}} = {}
-- Sprach-Module (de, en, es, it, fr) im Catalog-Ordner: Quelle -> Uebersetzung.
local catalogFolder = script:FindFirstChild("Catalog")
if catalogFolder then
	for _, langModule in ipairs(catalogFolder:GetChildren()) do
		if langModule:IsA("ModuleScript") and langModule.Name ~= "Seed" then
			local lang = langModule.Name
			catalog[lang] = catalog[lang] or {}
			for source, text in pairs(require(langModule)) do
				catalog[lang][source] = text
			end
		end
	end
	-- Gerettete Uebersetzungsreihen (Seed) im alten Zeilen-Format einfliessen lassen.
	local seed = catalogFolder:FindFirstChild("Seed")
	if seed and seed:IsA("ModuleScript") then
		local seedSlots: {[string]: number} = { de = 2, en = 3, es = 4, it = 5, fr = 6 }
		for _, row in ipairs(require(seed)) do
			local source = row[1]
			for lang, slot in pairs(seedSlots) do
				local value = row[slot]
				if value ~= nil and value ~= "" then
					catalog[lang] = catalog[lang] or {}
					if catalog[lang][source] == nil then
						catalog[lang][source] = value
					end
				end
			end
		end
	end
end
for _, page in ipairs(script:GetChildren()) do
	if page:IsA("ModuleScript") and page.Name:match("^page%d+$") then
		for _, row in ipairs(require(page)) do
			local source = row[1]
			for lang, slot in pairs(rowSlots) do
				local value = row[slot]
				if value ~= nil and value ~= "" then
					catalog[lang] = catalog[lang] or {}
					catalog[lang][source] = value
				end
				end
		end
	end
end
-- Fehlende Schluessel in die Schluessel-Uebersetzungen einfliessen lassen.
for lang, pack in pairs(catalog) do
	local target = translations[lang]
	if target then
		for source, text in pairs(pack) do
			if target[source] == nil then
					target[source] = text
			end
		end
	end
end

Localization.Catalog = catalog
Localization.__loaderVersion = "v2-catalogfolder"

Localization.language = Localization.DefaultLanguage
local listeners: {[any]: (string) -> ()} = {}

function Localization.isSupported(code: any): boolean
	return type(code) == "string" and supported[code] == true
end

function Localization.normalize(code: any): string
	if Localization.isSupported(code) then
		return code
	end
	return Localization
-- Catalog-Loader erneut aktiviert (Cache-Invalidierung).DefaultLanguage
end

function Localization.getLanguage(): string
	return Localization.language
end

function Localization.languageName(code: any): string
	local normalized = Localization.normalize(code)
	for _, entry in ipairs(Localization.Languages) do
		if entry.code == normalized then
			return entry.name
		end
	end
	return normalized
end

local function fill(text: string, ...: any): string
	local args = table.pack(...)
	if args.n == 0 then
		return text
	end
	return (text:gsub("{(%d+)}", function(index: string): string
		local value = args[tonumber(index) or 0]
		if value == nil then
			return "{" .. index .. "}"
		end
		return tostring(value)
	end))
end

-- Liefert den Text oder nil, wenn der Schluessel fehlt (praktisch fuer Fallbacks).
function Localization.get(key: string, language: string?): string?
	local pack = translations[language or Localization.language]
	local text = pack and pack[key]
	if text == nil then
		local fallback = translations[Localization.DefaultLanguage]
		text = fallback and fallback[key]
	end
	return text
end

-- Uebersetzter Text. Platzhalter {1}, {2} ... werden mit den Argumenten gefuellt.
local formattedLabels = {}
local recentLabels = {}
local nextLabel = 1
function Localization.t(key: string, ...: any): string
	local text = Localization.get(key)
	if text == nil then
		return key
	end
	local value = fill(text, ...)
	if select("#", ...) > 0 and not formattedLabels[value] then
		local expired = recentLabels[nextLabel]
		if expired then formattedLabels[expired] = nil end
		recentLabels[nextLabel] = value
		nextLabel = nextLabel % 1024 + 1
		formattedLabels[value] = {key=key, args=table.pack(...)}
	end
	return value
end

-- Resolve already-rendered keyed labels when another screen reuses them.
local renderedKeys = {}
for _, pack in pairs(translations) do
	for key, value in pairs(pack) do
		if not value:find("{", 1, true) and (catalog.de or {})[key] == nil then
			renderedKeys[value] = key
		end
	end
end

function Localization.fromLabel(value: string): string?
	local formatted = formattedLabels[value]
	if formatted then
		return fill(Localization.get(formatted.key) or value, table.unpack(formatted.args,1,formatted.args.n))
	end
	local key = renderedKeys[value]
	return if key then Localization.get(key) else nil
end

-- Setzt die Sprache und informiert alle angemeldeten Oberflaechen.
function Localization.setLanguage(code: any): string
	local normalized = Localization.normalize(code)
	if normalized == Localization.language then
		return normalized
	end
	Localization.language = normalized
	for _, callback in pairs(listeners) do
		local ok, err = pcall(callback, normalized)
		if not ok then
			warn("[BreedADuck] Sprachwechsel: " .. tostring(err))
		end
	end
	return normalized
end

-- Meldet eine Funktion fuer Sprachwechsel an. Rueckgabe: Abmelde-Funktion.
function Localization.onChanged(callback: (string) -> ()): () -> ()
	local token = {}
	listeners[token] = callback
	return function()
		listeners[token] = nil
	end
end

-- Findet zu einem deutschen Label-Text (z. B. "ERFOLGE") den Schluessel "label.achievementsTitle".
local labelKeys: {[string]: string}? = nil
function Localization.labelKey(germanText: string): string?
	if not labelKeys then
		local map: {[string]: string} = {}
		for key, text in pairs(translations.de) do
			if key:sub(1, 6) == "label." and not key:find("%.rarity%.") then
				map[text] = key
			end
		end
		labelKeys = map
	end
	return (labelKeys :: {[string]: string})[germanText]
end

return Localization]]--