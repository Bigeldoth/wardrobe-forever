local _, WF = ...
local Catalog = {}
WF.AuraCatalog = Catalog

local maxSpellReads = 64
local spellRecordWidth = 4
local rangeRecordWidth = 12
local hashModulus = 2147483647
local characters = "[\1-\127\194-\244][\128-\191]*"
local symbols = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local digits = {}
local spells, ranges
local resolvedSpells = {}
for index = 1, #symbols do
    digits[symbols:byte(index)] = index - 1
end

local function Decode(encoded, offset, width)
    local value = 0
    for index = offset, offset + width - 1 do
        value = value * 64 + digits[encoded:byte(index)]
    end
    return value
end

local function FindRange(hash)
    local low, high = 1, #ranges / rangeRecordWidth
    while low <= high do
        local middle = math.floor((low + high) / 2)
        local offset = (middle - 1) * rangeRecordWidth + 1
        local candidate = Decode(ranges, offset, 6)
        if hash == candidate then
            return Decode(ranges, offset + 6, 3), Decode(ranges, offset + 9, 3)
        elseif hash < candidate then
            high = middle - 1
        else
            low = middle + 1
        end
    end
end

local function FindPrefix(key)
    local hash, start, count = 0
    for character in key:gmatch(characters) do
        for index = 1, #character do
            hash = (hash * 257 + character:byte(index)) % hashModulus
        end
        start, count = FindRange(hash)
        if not start or count <= maxSpellReads then break end
    end
    return start, count
end

local function ResolveSpell(index)
    local resolved = resolvedSpells[index]
    if resolved ~= nil then return resolved end

    local record = Decode(spells, (index - 1) * spellRecordWidth + 1, spellRecordWidth)
    local id = math.floor(record / 2)
    local info = C_Spell.GetSpellInfo(id)
    if not WF:IsReadable(info) or type(info) ~= "table" then
        resolvedSpells[index] = false
        return nil
    end
    local name, icon = info.name, info.iconID
    if not WF:IsReadable(name) or type(name) ~= "string" or name == "" then return nil end
    -- A shared localized name matches any rank instead of binding a rule to the representative spell.
    resolved = { name = name, id = record % 2 == 0 and id or nil, icon = WF:IsReadable(icon) and icon or nil }
    resolvedSpells[index] = resolved
    return resolved
end

function Catalog:GetOptions(query, fold)
    local data = WF.AuraCatalogData
    if type(query) ~= "string" or type(fold) ~= "function" or WF:IsInCombat() then return {} end
    local key = fold(query)
    if key == "" or tonumber(key) or not C_Spell or not C_Spell.GetSpellInfo then return {} end

    if not spells then
        if not data then return {} end
        spells = data.spells:gsub("%s", "")
        ranges = data.ranges:gsub("%s", "")
        WF.AuraCatalogData = nil
    end

    local options = {}
    local start, count = FindPrefix(key)
    if start then
        for index = start, start + math.min(count, maxSpellReads) - 1 do
            local option = ResolveSpell(index)
            if option and fold(option.name):find(key, 1, true) == 1 then
                options[#options + 1] = option
            end
        end
    end
    return options
end
