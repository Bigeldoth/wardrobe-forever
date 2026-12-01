local _, WF = ...
local Catalog = {}
WF.InstanceCatalog = Catalog

-- Physical Map IDs from the Forever 1.60.1 client. Multiple dungeon wings can
-- share a Map ID, which is the value returned by GetInstanceInfo.
local instanceMapIDs = {
    -- Original dungeons.
    33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 189, 209, 229, 230, 289, 329, 349, 389, 429,
    -- The nine Forever dungeons.
    2959, 2970, 2974, 2994, 2998, 2999, 3001, 3039, 3065,
    -- Original raids and battlegrounds.
    249, 309, 409, 469, 509, 531, 533, 30, 489, 529,
}

local names = {}
local options, knownIDs

local function InstanceID(value)
    if not WF:IsReadable(value) then return end
    local id = tonumber(value)
    if id and id > 0 and id <= 2147483647 and id == math.floor(id) then return id end
end

local function Name(value)
    if WF:IsReadable(value) and type(value) == "string" and value ~= "" then return value end
end

function Catalog:GetName(value)
    local id = InstanceID(value)
    if not id then return end
    if names[id] == nil and GetRealZoneText then
        local ok, name = pcall(GetRealZoneText, id)
        names[id] = ok and Name(name) or false
    end
    return names[id] or nil
end

function Catalog:GetOptions()
    if not options then
        options, knownIDs = {}, {}
        for _, id in ipairs(instanceMapIDs) do
            local name = self:GetName(id)
            if name then
                knownIDs[id] = true
                options[#options + 1] = { name = name, value = tostring(id) }
            end
        end
        table.sort(options, function(left, right) return left.name < right.name end)
    end

    if not GetInstanceInfo then return options end
    local name, kind, _, _, _, _, _, mapID = GetInstanceInfo()
    local id = InstanceID(mapID)
    name = Name(name)
    if not name or not WF:IsReadable(kind) or type(kind) ~= "string" or kind == "none"
        or (id and knownIDs[id]) then return options end

    if id then names[id] = name end
    local results = { { name = name, value = id and tostring(id) or name } }
    for _, option in ipairs(options) do
        results[#results + 1] = option
    end
    return results
end
