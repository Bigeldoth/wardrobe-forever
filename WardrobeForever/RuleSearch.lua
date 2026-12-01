local _, WF = ...
local L = WF.Localize
local Search = {}
WF.RuleSearch = Search

local maxResults, maxMaps, maxAuras, maxForms = 8, 900, 48, 32
local auraFilters = { "HELPFUL", "HARMFUL" }
local noForm = L("Aucune forme active", "No active form")
local restrictedAuras = L("Les auras ne sont pas accessibles ici. Saisis un nom exact ou un ID de sort.",
    "Current auras are unavailable here. Enter an exact name or spell ID.")
local utf8Character = "[\194-\244][\128-\191]*"
local utf8Bounds = "()[\1-\127\194-\244][\128-\191]*()"
local foldedCharacters = { ["’"] = "'" }
local mapCatalogs, mapRoots, mapNames, spellNames = {}, {}, {}, {}

for plain, variants in pairs({
    a = "ÀÁÂÃÄÅàáâãäå", ae = "Ææ", c = "Çç", e = "ÈÉÊËèéêë",
    i = "ÌÍÎÏìíîï", n = "Ññ", o = "ÒÓÔÕÖØòóôõöø", oe = "Œœ",
    ss = "ẞß", u = "ÙÚÛÜùúûü", y = "ÝŸýÿ",
}) do
    for character in variants:gmatch(utf8Character) do
        foldedCharacters[character] = plain
    end
end
local lowercaseRussian = ("абвгдеежзийклмнопрстуфхцчшщъыьэюя"):gmatch(utf8Character)
for character in ("АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"):gmatch(utf8Character) do
    foldedCharacters[character] = lowercaseRussian()
end
foldedCharacters["ё"] = "е"

local function Read(value)
    if WF:IsReadable(value) then return value end
end

local function Fold(value)
    return (value:lower():gsub(utf8Character, foldedCharacters):match("^%s*(.-)%s*$"))
end

local function CompletionStart(name, key)
    local foldedLength = 0
    for first, following in name:gmatch(utf8Bounds) do
        local character = name:sub(first, following - 1)
        foldedLength = foldedLength + #(foldedCharacters[character] or character)
        if foldedLength >= #key then
            -- A partial ligature match cannot be highlighted at a whole-character boundary.
            if foldedLength == #key and following <= #name then return following - 1 end
            return nil
        end
    end
end

local function RuleID(value)
    local id = tonumber(value)
    if id and id >= 0 and id <= 2147483647 and id == math.floor(id) then return id end
end

local function AddOption(list, name, value, icon)
    if type(name) ~= "string" or name == "" or value == nil then return end
    local key = Fold(name)
    list[#list + 1] = { label = name, key = key, value = tostring(value), icon = icon }
end

local function AppendOptions(list, options)
    for _, option in ipairs(options) do
        list[#list + 1] = option
    end
end

local function MapInfo(mapID)
    local info = C_Map and Read(C_Map.GetMapInfo(mapID))
    if type(info) == "table" then return info end
end

local function SpellInfo(query)
    local info = C_Spell and Read(C_Spell.GetSpellInfo(query))
    if type(info) == "table" then return Read(info.name), Read(info.iconID) end
end

function Search:GetLabel(kind, rawValue)
    local id = RuleID(rawValue)
    if not id then return end
    if kind == "instance" and WF.InstanceCatalog then
        return WF.InstanceCatalog:GetName(id)
    end
    if kind == "zone" then
        if mapNames[id] == nil then
            local info = MapInfo(id)
            mapNames[id] = info and Read(info.name) or false
        end
        return mapNames[id] or nil
    end
    if kind == "stance" then
        if id == 0 then return noForm end
        if id <= maxForms then return end
    end
    if kind == "aura" or kind == "stance" then
        if spellNames[id] == nil then spellNames[id] = SpellInfo(id) or false end
        return spellNames[id] or nil
    end
end

local function MapCatalog(mapID)
    if not mapID or not C_Map.GetMapChildrenInfo or not Enum or not Enum.UIMapType then return end
    local root = mapRoots[mapID]
    if not root then
        root = mapID
        for _ = 1, 8 do
            local info = MapInfo(root)
            local parent = info and Read(info.parentMapID)
            if type(parent) ~= "number" or parent <= 0 or parent == root then break end
            root = parent
        end
        mapRoots[mapID] = root
    end
    if mapCatalogs[root] then return mapCatalogs[root] end

    local catalog = {}
    for _, kind in ipairs({ Enum.UIMapType.Zone, Enum.UIMapType.Micro }) do
        local maps = Read(C_Map.GetMapChildrenInfo(root, kind, true))
        if type(maps) == "table" then
            for index = 1, math.min(#maps, maxMaps - #catalog) do
                local map = Read(maps[index])
                if type(map) == "table" then
                    local id, name = Read(map.mapID), Read(map.name)
                    if type(id) == "number" and type(name) == "string" and name ~= "" then
                        mapNames[id] = name
                        AddOption(catalog, name, id)
                    end
                end
            end
        end
    end
    table.sort(catalog, function(left, right) return left.key < right.key end)
    mapCatalogs[root] = catalog
    return catalog
end

local function ZoneOptions(query)
    local list = {}
    local id = RuleID(query)
    if id then
        if id > 0 then AddOption(list, Search:GetLabel("zone", id), id) end
        return list
    end

    local mapID = C_Map and Read(C_Map.GetBestMapForUnit("player"))
    if type(mapID) ~= "number" then mapID = nil end
    local area = Read(GetSubZoneText())
    local zone = Read(GetRealZoneText())
    local display = Read(GetZoneText())
    AddOption(list, area, area)
    AddOption(list, zone, zone)
    AddOption(list, display, display)
    if #list == 0 and mapID then
        AddOption(list, Search:GetLabel("zone", mapID), mapID)
    end
    if query ~= "" and C_Map then
        local fallback = C_Map.GetFallbackWorldMapID and Read(C_Map.GetFallbackWorldMapID())
        local catalog = MapCatalog(type(fallback) == "number" and fallback or mapID)
        if catalog then AppendOptions(list, catalog) end
    end
    return list
end

local function InstanceOptions()
    local list = {}
    if WF.InstanceCatalog then
        for _, instance in ipairs(WF.InstanceCatalog:GetOptions()) do
            AddOption(list, instance.name, instance.value, instance.icon)
        end
    end
    return list
end

local function FormOptions()
    local list = {}
    AddOption(list, noForm, 0)
    local count = GetNumShapeshiftForms and Read(GetNumShapeshiftForms())
    if type(count) ~= "number" or not GetShapeshiftFormInfo then return list end
    for index = 1, math.min(count, maxForms) do
        local icon, _, _, spellID = GetShapeshiftFormInfo(index)
        spellID = Read(spellID)
        if type(spellID) == "number" and spellID > 0 then
            AddOption(list, Search:GetLabel("stance", spellID), spellID, Read(icon))
        end
    end
    return list
end

local auraOptions, auraScanTime, auraScanRestricted
local function CurrentAuras()
    local now = GetTime()
    if auraScanTime and now - auraScanTime < 1 then return auraOptions, auraScanRestricted end
    auraOptions, auraScanTime, auraScanRestricted = {}, now, false
    if not C_UnitAuras or not C_UnitAuras.GetUnitAuras then return auraOptions, true end
    for _, filter in ipairs(auraFilters) do
        local ok, auras = pcall(C_UnitAuras.GetUnitAuras, "player", filter, maxAuras)
        if not ok or not WF:IsReadable(auras) then
            auraScanRestricted = true
        elseif type(auras) == "table" then
            for index = 1, maxAuras do
                local aura = auras[index]
                if WF:IsReadable(aura) then
                    if aura == nil then break end
                    if type(aura) == "table" then
                        local name, id = Read(aura.name), Read(aura.spellId)
                        if type(id) == "number" and id > 0 and type(name) == "string" and name ~= "" then
                            spellNames[id] = name
                            AddOption(auraOptions, name, id, Read(aura.icon))
                        end
                    end
                end
            end
        end
    end
    return auraOptions, auraScanRestricted
end

local function AuraOptions(query)
    local list = {}
    local restricted = not WF:CanReadPlayerAuras()
    if restricted then
        auraOptions, auraScanTime = nil, nil
    else
        local current
        current, restricted = CurrentAuras()
        AppendOptions(list, current)
    end
    if query ~= "" and WF.AuraCatalog then
        for _, aura in ipairs(WF.AuraCatalog:GetOptions(query, Fold)) do
            AddOption(list, aura.name, aura.id or aura.name, aura.icon)
        end
    end
    if query ~= "" then
        local id = RuleID(query)
        local name, icon
        if not id or id > 0 then name, icon = SpellInfo(id or query) end
        if type(name) == "string" and name ~= "" then
            local key = Fold(name)
            if id or key == Fold(query) then
                local alreadyListed = false
                for _, option in ipairs(list) do
                    if option.key == key then
                        alreadyListed = not id or option.value == tostring(id)
                        if alreadyListed then break end
                    end
                end
                if not alreadyListed then AddOption(list, name, id or name, icon) end
            end
        end
    end
    return list, restricted and restrictedAuras or nil
end

local providers = { zone = ZoneOptions, instance = InstanceOptions, stance = FormOptions, aura = AuraOptions }

function Search:GetResults(kind, query)
    local provider = providers[kind]
    if not provider then return {} end
    local rawQuery = type(query) == "string" and query or ""
    query = rawQuery:match("^%s*(.-)%s*$")
    local key = Fold(query)
    local offerCompletion = query ~= "" and rawQuery == query and not tonumber(query)
    local options, note = provider(query)
    local ranks, firstValueByName, ambiguousNames = { {}, {}, {} }, {}, {}
    for _, option in ipairs(options) do
        local rank
        if key == "" or option.key == key or option.value == key then
            rank = 1
        else
            local start = option.key:find(key, 1, true)
            if start then rank = start == 1 and 2 or 3 end
        end
        if rank then
            local bucket = ranks[rank]
            bucket[#bucket + 1] = option
            local previousValue = firstValueByName[option.key]
            if previousValue and previousValue ~= option.value then
                ambiguousNames[option.key] = true
            end
            firstValueByName[option.key] = previousValue or option.value
        end
    end

    local matches, seen = {}, {}
    for rank, bucket in ipairs(ranks) do
        for _, option in ipairs(bucket) do
            if not seen[option.value] then
                seen[option.value] = true
                local label = option.label
                if ambiguousNames[option.key] and tonumber(option.value) then
                    label = label .. " · " .. option.value
                end
                matches[#matches + 1] = {
                    label = label, name = option.label, value = option.value, icon = option.icon,
                    ambiguousName = ambiguousNames[option.key],
                    completionStart = offerCompletion and rank == 2 and CompletionStart(option.label, key) or nil,
                }
                if #matches == maxResults then return matches, note end
            end
        end
    end
    return matches, note
end
