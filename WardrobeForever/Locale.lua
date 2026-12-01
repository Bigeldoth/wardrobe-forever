local _, WF = ...

local locale = GetLocale()
WF.locale = locale == "esMX" and "esES" or locale

function WF.Localize(french, english)
    if locale == "frFR" then return french end
    return (WF.translations and WF.translations[english]) or english
end
