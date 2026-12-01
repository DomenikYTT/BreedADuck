local News = {}

function News.getKey(kind: string, vers: string)
	local titleKey = "news." .. kind .. "." .. vers .. ".title"
	local textKey = "news." .. kind .. "." .. vers .. ".text"
	return titleKey, textKey
end

local NewsList = {
	{
		kind = "update", date = "18.11.2026 7:00 PM", version = "1.0.0",
	},
	{
		kind = "update", date = "16.11.2026 11:59 PM", version = "0.6.1",
	},
	{
		kind = "update", date = "15.11.2026 5:30 PM", version = "0.6.0",
	},
	{
		kind = "update", date = "12.11.2026 01:45 PM", version = "0.5.1",
	},
	{
		kind = "patch", date = "11.11.2026 07:30 AM", version = "0.5.0",
	},
	{
		kind = "update", date = "10.11.2026", version = "0.4.9",
	},
	{
		kind = "update", date = "09.11.2026", version = "0.4.8",
	},
	{
		kind = "update", date = "08.11.2026", version = "0.4.7",
	},
	{
		kind = "event", date = "07.11.2026", version = "0.4.6",
	},
	{
		kind = "update", date = "07.11.2026", version = "0.4.5",
	},
	{
		kind = "update", date = "07.11.2026", version = "0.4.4",
	},
	{
		kind = "patch", date = "07.11.2026", version = "0.4.3",
	},
	{
		kind = "patch", date = "07.11.2026", version = "0.4.2",
	},
}

function News.get()
	return NewsList
end

return News