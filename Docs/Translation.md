# Translation System integration:


first, we need to require our script:
local Localization = require(game.ReplicatedStorage:WaitForChild("BreedADuck"):WaitForChild("Shared"):WaitForChild("DisplayText"))

now, we need to get the Translation via an Translationkey

Localization.t("KEY")

we need to refresh it on change when it is a GUI:

local function refreshLocalization()
    -- code here for refresh.
end


and now we need to register the updater:

EXAMPLEGUI.init()
    Localization.onChanged:Connect(refreshLocalization)
end

-- this is only examples, not real code, this is an example how it should be registered, you find the Translation Files under ReplicatedStorage.Shared.Translations/ there are all language files named like "en_us", de_de, it, fr, es