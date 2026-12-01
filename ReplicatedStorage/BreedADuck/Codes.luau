
--!strict
-- Alle einloesbaren Codes und deren Belohnungen.


-- TYPES: "Currency", "Item"
-- Items: "EGG", "PET_EGG", "PET", "Coins", "Gold", "ducklings", "Candy", "BOOST"
-- Amount: Number of the currency
-- Name: name of the Item.
-- Expiration: "31/12/2026" or "-1" (never)

-- Duration: Boost Duration (Only Boost) Item.


-- if Amount not set defaults to 1
-- if duration defaults to 5 minutes




local Codes = {
	["RELEASE"] = { 
		Name = "RELEASE", 
		ExpirationDate = "31/12/2026", 
		Rewards = {
			{ Type = "Currency", Item = "Coins", Amount = 1000, },
			{ Type = "Currency", Item = "ducklings", Amount = 50, },
			{ Type = "Item", Item = "EGG", Name = "ocean", Amount = 2, },
		}
	},
	["WELCOME"] = {
		Name = "WELCOME",
		ExpirationDate = "01/02/2027",

		Rewards = {
			{ Type = "Item", Item = "PET", Name = "penguin", Amount = 1, },
		}
	},
	["SECRET26"] = {
		Name = "SECRET26",
		ExpirationDate = "31/12/2026",
		Rewards = {
			{ Type = "Item", Item = "EGG", Name = "ocean", Amount = 2, },
			{ Type = "Currency", Item = "ducklings", Amount = 15, },
		}
	},
	["CHI-LOGIA"] = {
		Name = "CHI-LOGIA",
		ExpirationDate = "25/11/2026",
		Rewards = {
			{ Type = "Item", Item = "EGG", Name = "ocean", Amount = 3, }
		}
	},
	["BOOST0815"] = {
		Name = "BOOST0815",
		ExpirationDate = "-1",
		Rewards = {
			{ Type = "Item", Item = "BOOST", Name = "coins2x", Amount = 1, Duration = 300 },
			{ Type = "Item", Item = "BOOST", Name = "luck", Amount = 1, Duration = 300 },
		}
	},
}

return Codes
