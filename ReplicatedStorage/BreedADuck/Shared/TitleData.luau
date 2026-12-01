--!strict
-- Titel: stehen ueber dem Namen (Namensschild) und vor jeder Chat-Nachricht.
--   owner        nur der Besitzer des Spiels, automatisch (OWNER_IDS)
--   developer    vergibt das Team im Admin-Panel
--   tester       vergibt das Team im Admin-Panel
--   vip          kommt mit dem VIP-Gamepass
--   candylegend  50 Candy-Enten im Candy-Event
-- Besitz: data.titles[id] = true, getragen wird data.title ("" = keiner).
local TitleData = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local RankData = require(script.Parent.RankData)

local function getIdsOf(rankname: string)
	local ranksIDs = {}

	for userId, member in pairs(RankData.Members) do
		if member.Rank == rankname then
			ranksIDs[tonumber(userId)] = true
		end
	end

	return ranksIDs
end



TitleData.OWNER_IDS = getIdsOf("Owner")

TitleData.CO_OWNER_IDS = getIdsOf("Co_Owner")





TitleData.List = {
	{
		id = "owner", name = "Owner", emoji = "👑", icon = "crown", staff = true, grantable = false,
		color = c(255, 64, 72), color2 = c(255, 196, 48), deep = c(120, 10, 20),
		desc = "Der Besitzer von Breed a Duck.", how = "Nur für den Besitzer des Spiels",
	},
	{
		id = "co_owner", name = "Co-Owner", emoji = "👑", icon = "crown", staff = true, grantable = false,
		color = c(255, 66, 66), color2 = c(250, 27, 27), deep = c(145, 19, 19),
		desc = "Die Mitbesitzer von Breed A Duck", how = "Nur für Die Mitbesitzer des Spiels.",
	},
	{
		id = "developer", name = "Developer", emoji = "🛠️", icon = "gear", staff = true, grantable = false,
		color = c(56, 132, 255), color2 = c(96, 226, 255), deep = c(10, 40, 120),
		desc = "Baut mit an Breed a Duck.", how = "Vom Team vergeben",
	},
	{
		id = "admin", name = "Admin", emoji = "👮", icon = "staff", staff = true, grantable = false,
		color = c(225, 36, 242), color2 = c(252, 63, 243), deep = c(80, 10, 73),
		desc = "Bannt Cheater & Weiteres", how = "Vom Team vergeben",
	},
	{
		id = "moderator", name = "Moderator", emoji = "🚓", icon = "staff", staff = true, grantable = false,
		color = c(14, 127, 227), color2 = c(92, 197, 246), deep = c(10, 57, 80),
		desc = "Bannt Cheater", how = "Vom Team vergeben",
	},
	{
		id = "tester", name = "Tester", emoji = "🧪", icon = "quest", staff = true, grantable = false,
		color = c(30, 186, 106), color2 = c(186, 246, 92), deep = c(10, 80, 40),
		desc = "Testet neue Inhalte vor allen anderen.", how = "Vom Team vergeben",
	},
	{
		id = "vip", name = "VIP", emoji = "💎", icon = "vipduck", grantable = true,
		color = c(132, 70, 236), color2 = c(255, 200, 60), deep = c(50, 16, 110),
		desc = "Besitzt den VIP-Gamepass.", how = "Mit dem VIP-Gamepass",
	},
	{
		id = "candylegend", name = "Candy-Legende", emoji = "🍭", icon = "lollipop", grantable = true,
		color = c(255, 104, 176), color2 = c(170, 136, 255), deep = c(120, 20, 80),
		desc = "Hat 50 Candy-Enten ausgebrütet.", how = "50 Candy-Enten im Candy-Event",
	},
}

local byId: any = {}
for order, title: any in ipairs(TitleData.List) do
	title.order = order
	byId[title.id] = title
end
TitleData.ById = byId

function TitleData.get(id: string?): any
	return id and byId[id] or nil
end

function TitleData.isOwner(userId: number): boolean
	return TitleData.OWNER_IDS[userId] ~= nil
end

-- Farbverlauf fuer Chips und Namen
function TitleData.gradient(title: any): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, title.color),
		ColorSequenceKeypoint.new(0.55, title.color:Lerp(title.color2, 0.5)),
		ColorSequenceKeypoint.new(1, title.color2),
	})
end

return TitleData
