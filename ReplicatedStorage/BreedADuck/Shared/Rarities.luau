--!strict
-- Seltenheitsstufen mit Farben fuer UI und Effekte.
local Rarities = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Rarities.Order = {"Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Secret", "Exclusive"}

Rarities.Info = {
	Common = {index = 1, label = "Common", color = rgb(148, 163, 176), dark = rgb(92, 106, 118)},
	Uncommon = {index = 2, label = "Uncommon", color = rgb(84, 196, 96), dark = rgb(44, 136, 62)},
	Rare = {index = 3, label = "Rare", color = rgb(52, 148, 250), dark = rgb(26, 92, 190)},
	Epic = {index = 4, label = "Epic", color = rgb(170, 84, 250), dark = rgb(110, 44, 190)},
	Legendary = {index = 5, label = "Legendary", color = rgb(255, 170, 24), dark = rgb(206, 112, 8)},
	Mythic = {index = 6, label = "Mythic", color = rgb(255, 60, 100), dark = rgb(186, 24, 66)},
	Divine = {
		index = 7, 
		label = "Divine", 
		color = rgb(255, 255, 142), 
		dark = rgb(245, 245, 132)
	},
	Secret = {index = 8, label = "Secret", color = rgb(32, 230, 200), dark = rgb(12, 150, 150)},
	
	Exclusive = {
		index = 9,
		label = "Exclusive",
		color = rgb(140, 0, 170),
		dark = rgb(60, 0, 80)
	}
}

-- Regenbogen-Verlauf fuer Secret-Anzeigen
Rarities.SecretGradient = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 80, 120)),
	ColorSequenceKeypoint.new(0.25, rgb(255, 200, 60)),
	ColorSequenceKeypoint.new(0.5, rgb(80, 240, 150)),
	ColorSequenceKeypoint.new(0.75, rgb(70, 170, 255)),
	ColorSequenceKeypoint.new(1, rgb(200, 90, 255)),
})


Rarities.DivineGradient = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 255, 142)),
	ColorSequenceKeypoint.new(0.5, rgb(255, 255, 255)),
	ColorSequenceKeypoint.new(1, rgb(255, 255, 142)),
})

Rarities.ExclusiveGradient = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(140, 0, 170)),
	ColorSequenceKeypoint.new(0.5, rgb(60, 0, 80)),
	ColorSequenceKeypoint.new(1, rgb(140, 0, 170)),
})

function Rarities.index(name: string): number
	local info = (Rarities.Info :: any)[name]
	return info and info.index or 1
end

function Rarities.get(name: string): any
	return (Rarities.Info :: any)[name] or Rarities.Info.Common
end

return Rarities
