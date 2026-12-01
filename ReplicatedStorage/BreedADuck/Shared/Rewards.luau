--!strict
-- Einheitliches Belohnungs-Format fuer Login, Quests, VIP, Gluecksrad und Candy-Stufen.
-- reward = {coins?, gold?, ducklings?, candy?, egg?, amount?, duck?, decor?, decorAmount?, boost?, title?}
-- Vergeben wird nur auf dem Server (CurrencyService.grant), hier steht nur die Beschreibung.
local ShopData = require(script.Parent.ShopData)
local EggData = require(script.Parent.EggData)
local DuckData = require(script.Parent.DuckData)
local DecorData = require(script.Parent.DecorData)
local Format = require(script.Parent.Format)
local TitleData = require(script.Parent.TitleData)

local Localization = require(script.Parent.DisplayText)

local Rewards = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Titel erscheinen ueber dem Namen und im Chat (Liste: TitleData)
Rewards.Titles = TitleData.ById



local PetEggData = require(script.Parent.PetEggData)

local function eggName(id: string): string
	local petEgg: any = PetEggData.get(id)
	
	local duckEgg: any = EggData.duckEgg(id)
	
	local def: any = petEgg or duckEgg
	
	
	if def then
		if def.nameKey then
			local translated = Localization.t(def.nameKey)
			
			if type(translated) == "string" and translated ~= "" and translated ~= def.nameKey then
				return translated
			end
		end
		if def.name and def.name ~= "" then
			return def.name
		end
	end
	
	
end



-- Liste fuer die UI: {kind, id?, icon, text, color}
function Rewards.lines(reward: any): {any}
	local lines = {}
	if not reward then
		return lines
	end
	local currencies = ShopData.Currencies :: any
	if reward.duck then
		local def = DuckData.get(reward.duck)
		table.insert(lines, {kind = "duck", id = reward.duck, text = def and def.name or reward.duck, color = c(255, 170, 24)})
	end
	if reward.egg then
		table.insert(lines, {
			kind = "egg",
			id = reward.egg,
			icon = "egg",
			text = (reward.amount or 1) .. "x " .. eggName(reward.egg),
			color = c(255, 255, 0),
		})
	end
	if reward.decor then
		local def = DecorData.get(reward.decor)
		table.insert(lines, {kind = "decor", id = reward.decor, icon = "gift", text = (reward.decorAmount and (reward.decorAmount .. "x ") or "") .. (def and def.name or reward.decor), color = c(170, 110, 255)})
	end
	if reward.boost then
		local def = ShopData.boost(reward.boost)
		local minutes = math.floor((reward.duration or (def and def.duration) or 900) / 60)
		table.insert(lines, {kind = "boost", id = reward.boost, icon = def and def.icon or "star", text = (def and def.name or "Boost") .. " (" .. minutes .. " Min.)", color = def and def.color or c(255, 200, 60)})
	end
	for _, key in ipairs({"ducklings", "gold", "candy"}) do
		if reward[key] then
			local info = currencies[key]
			table.insert(lines, {kind = key, icon = info.icon, text = Format.commas(reward[key]) .. " " .. info.name, color = info.color})
		end
	end
	if reward.coins then
		table.insert(lines, {kind = "coins", icon = "coins", text = Format.short(reward.coins) .. " Coins", color = c(255, 204, 52)})
	end
	if reward.title then
		local title = (Rewards.Titles :: any)[reward.title]
		table.insert(lines, {kind = "title", id = reward.title, icon = "crown", text = "Titel „" .. (title and title.name or reward.title) .. "“", color = title and title.color or c(255, 200, 60)})
	end
	return lines
end

function Rewards.text(reward: any, separator: string?): string
	local parts = {}
	for _, line in ipairs(Rewards.lines(reward)) do
		table.insert(parts, line.text)
	end
	return table.concat(parts, separator or " + ")
end

return Rewards
