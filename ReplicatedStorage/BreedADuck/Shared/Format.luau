--!strict
-- Zahlen- und Zeitformatierung fuer die Anzeige.
local Format = {}

local SUFFIXES = {"", "K", "M", "B", "T", "Qa"}

function Format.short(value: number): string
	local sign = value < 0 and "-" or ""
	local n = math.abs(value)
	if n < 1000 then
		return sign .. tostring(math.floor(n + 0.5))
	end
	local tier = 1
	while n >= 1000 and tier < #SUFFIXES do
		n /= 1000
		tier += 1
	end
	local text
	if n >= 100 then
		text = string.format("%.0f", math.floor(n))
	elseif n >= 10 then
		text = string.format("%.1f", math.floor(n * 10) / 10)
	else
		text = string.format("%.2f", math.floor(n * 100) / 100)
	end
	-- Nachkomma-Nullen weg: "1.30" -> "1.3", "2.00" -> "2"
	if text:find("%.") then
		text = text:gsub("0+$", ""):gsub("%.$", "")
	end
	return sign .. text .. SUFFIXES[tier]
end

function Format.commas(value: number): string
	local text = tostring(math.floor(value))
	local result = text:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (result:gsub("^%.", ""):gsub("^%-%.", "-"))
end

function Format.time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s < 60 then
		return string.format("%d s", s)
	elseif s < 3600 then
		return string.format("%d:%02d", math.floor(s / 60), s % 60)
	end
	return string.format("%d h %02d min", math.floor(s / 3600), math.floor(s / 60) % 60)
end

function Format.percent(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return text:gsub("%.", ",") .. " %"
end

return Format
