--!strict
-- Designsystem "Kloetzchen-Teich": die einzige Quelle fuer Farben, Schrift, Abstaende,
-- Bewegung und Welt-Paletten. UI, Welt und Effekte lesen alle von hier.
local Theme = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
Theme.rgb = rgb

-- UI-Farben: jede Farbe hat genau eine Bedeutung ---------------------------------
Theme.UI = {
	Ink = rgb(27, 52, 56), -- Haupttext und dunkle Flaechen
	InkSoft = rgb(73, 96, 98), -- Sekundaertext
	InkFaint = rgb(109, 125, 124), -- Platzhalter, Hinweise
	Paper = rgb(255, 251, 242), -- Panel-Grund
	Card = rgb(255, 255, 255), -- Karten
	Sunk = rgb(234, 238, 229), -- vertiefte Flaechen, Leisten
	Line = rgb(205, 217, 201), -- Trennlinien, Kartenkante
	Lip = rgb(214, 202, 180), -- Unterkante (Klotz-Tiefe) heller Elemente
	Glass = rgb(25, 55, 60), -- HUD-Glas
	Primary = rgb(255, 199, 44), -- Entengelb: Hauptaktion
	PrimaryLip = rgb(222, 140, 18),
	Accent = rgb(61, 184, 174), -- Teichblau: Navigation, Info
	AccentLip = rgb(26, 124, 162),
	Success = rgb(88, 200, 110), -- Bestaetigen, Gewinn
	SuccessLip = rgb(46, 144, 78),
	Danger = rgb(242, 92, 98), -- Verkaufen von Enten, Schliessen, Fehler
	DangerLip = rgb(178, 50, 66),
	Disabled = rgb(204, 198, 188),
	DisabledLip = rgb(164, 158, 148),
	Coin = rgb(255, 204, 52),
	CoinDeep = rgb(214, 136, 18),
	White = rgb(255, 255, 255),
}

-- Typografie: eine Familie, klare Stufen -------------------------------------------
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
Theme.Font = {
	-- Titel, Knoepfe und Zahlen: rund und frech (Fredoka One), Fliesstext bleibt gut lesbar (Builder Sans)
	Display = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	Title = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	Bold = Font.new(FAMILY, Enum.FontWeight.Bold),
	Body = Font.new(FAMILY, Enum.FontWeight.SemiBold),
	Regular = Font.new(FAMILY, Enum.FontWeight.Medium),
}
Theme.TextSize = {Micro = 12, Small = 14, Body = 16, Lead = 18, H3 = 20, H2 = 26, H1 = 34, Hero = 48}

-- Abstaende (4er-Raster) und Radien ------------------------------------------------
Theme.Space = {XS = 4, S = 8, M = 12, L = 16, XL = 24, XXL = 32}
Theme.Radius = {Chip = 8, Button = 12, Card = 16, Panel = 22, Pill = 999}
Theme.Lip = {Button = 4, Card = 3, Panel = 6}

-- Bewegung --------------------------------------------------------------------------
Theme.Motion = {
	Hover = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Press = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Pop = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	Slide = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Fade = TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
	Spring = TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out, 0, false, 0),
}

-- Welt-Paletten (Ton-in-Ton, wie in den Referenzen) ----------------------------------
Theme.World = {
	Grass = {rgb(104, 184, 76), rgb(126, 202, 90), rgb(84, 160, 66), rgb(66, 138, 60)},
	Leaf = {rgb(96, 186, 80), rgb(132, 210, 96), rgb(70, 156, 72), rgb(52, 128, 66)},
	Autumn = {rgb(244, 150, 60), rgb(236, 112, 52), rgb(252, 196, 84), rgb(206, 84, 52)},
	Path = {rgb(232, 206, 154), rgb(244, 224, 182), rgb(210, 178, 122), rgb(188, 152, 102)},
	Stone = {rgb(186, 190, 200), rgb(212, 216, 224), rgb(150, 156, 170), rgb(118, 124, 140)},
	Wood = {rgb(178, 118, 66), rgb(206, 150, 92), rgb(140, 92, 52), rgb(108, 70, 42)},
	Sand = {rgb(242, 220, 160), rgb(250, 234, 190), rgb(224, 196, 134)},
	Water = rgb(70, 186, 226),
	WaterDeep = rgb(40, 132, 188),
	Cream = rgb(255, 246, 224),
	RoofRed = {rgb(226, 86, 72), rgb(244, 120, 96), rgb(186, 60, 56)},
	RoofTeal = {rgb(54, 176, 176), rgb(92, 204, 196), rgb(36, 132, 140)},
	Gold = rgb(255, 196, 48),
	Ink = rgb(30, 28, 40),
}

-- Signatur-Effekt: Sterne ------------------------------------------------------------
Theme.Star = {
	Texture = "rbxasset://textures/particles/sparkles_main.dds",
	Shockwave = "rbxasset://textures/particles/explosion01_shockwave.dds",
	Glow = "rbxasset://textures/particles/explosion01_core.dds",
	Colors = {rgb(255, 236, 140), rgb(255, 255, 255), rgb(255, 196, 80)},
}

-- Seltenheits-Stile: wie gross ein Ereignis inszeniert wird
Theme.RarityFx = {
	Common = {stars = 12, rings = 0, shake = 0, rays = false},
	Uncommon = {stars = 20, rings = 1, shake = 0.05, rays = false},
	Rare = {stars = 34, rings = 1, shake = 0.1, rays = false},
	Epic = {stars = 56, rings = 2, shake = 0.18, rays = true},
	Legendary = {stars = 90, rings = 3, shake = 0.3, rays = true},
	Mythic = {stars = 130, rings = 3, shake = 0.4, rays = true},
	Secret = {stars = 180, rings = 4, shake = 0.5, rays = true},
}

function Theme.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function Theme.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

return Theme
