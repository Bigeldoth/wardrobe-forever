local addonName, WF = ...
WF.icon = C_AddOns.GetAddOnMetadata(addonName, "IconTexture") or 132637
local Local = WF.Localize

function WF:IsReadable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Read(value)
    if WF:IsReadable(value) then
        return value
    end
    return nil
end

local function Normalize(value)
    if type(value) ~= "string" then return "" end
    return (value:match("^%s*(.-)%s*$"):lower())
end

local function MatchesName(actual, expected)
    actual = Normalize(actual)
    return actual == expected or (strcmputf8i and strcmputf8i(actual, expected) == 0)
end

local function IsTrue(func, ...)
    return type(func) == "function" and Read(func(...)) == true
end

local function ActiveGroup()
    local specs = C_SpecializationInfo
    local getter = specs and specs.GetActiveSpecGroup or GetActiveTalentGroup
    local index = getter and Read(getter())
    return type(index) == "number" and index > 0 and index or 1
end

function WF:IsInCombat()
    local lockdown = InCombatLockdown and InCombatLockdown()
    local unitCombat = UnitAffectingCombat and UnitAffectingCombat("player")
    if not self:IsReadable(lockdown) or not self:IsReadable(unitCombat) then
        return true
    end
    return lockdown or unitCombat or false
end

function WF:CanReadPlayerAuras()
    if self:IsInCombat() then return false end
    local check = C_Secrets and C_Secrets.ShouldAurasBeSecret
    local restricted = check and check()
    return self:IsReadable(restricted) and restricted ~= true
end

function WF:GetSet(id)
    if type(id) ~= "number" or not C_EquipmentSet or not C_EquipmentSet.GetEquipmentSetInfo then
        return
    end
    local name, icon, _, equipped, total, equippedCount, inInventory, missing =
        C_EquipmentSet.GetEquipmentSetInfo(id)
    if type(Read(name)) ~= "string" or name == "" then return end

    local bank = 0
    local locations = C_EquipmentSet.GetItemLocations and C_EquipmentSet.GetItemLocations(id)
    if type(Read(locations)) == "table" and EquipmentManager_GetLocationData then
        for _, position in pairs(locations) do
            if type(Read(position)) == "number" and position > 1 then
                local location = EquipmentManager_GetLocationData(position)
                if location and location.isBank then bank = bank + 1 end
            end
        end
    end
    return {
        id = id, name = name, icon = Read(icon), equipped = Read(equipped) == true,
        total = Read(total), equippedCount = Read(equippedCount), inventory = Read(inInventory),
        missing = Read(missing) or 0, bank = bank,
    }
end

function WF:GetSets()
    local sets = {}
    if not C_EquipmentSet or not C_EquipmentSet.GetEquipmentSetIDs then return sets end
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local set = self:GetSet(id)
        if set then sets[#sets + 1] = set end
    end
    table.sort(sets, function(a, b)
        local left, right = Normalize(a.name), Normalize(b.name)
        if left == right then return a.id < b.id end
        return left < right
    end)
    return sets
end

function WF:GetSpecializations()
    local active = ActiveGroup()
    local specs = C_SpecializationInfo
    local getter = specs and specs.GetCombatConfigIDForSpecGroup
    local secondary = getter and Read(getter(2))
    local groups = {
        {id = "1", name = Local("Spécialisation principale", "Primary specialization"), active = active == 1},
    }
    if (type(secondary) == "number" and secondary > 0) or active == 2 then
        groups[2] = {id = "2", name = Local("Spécialisation secondaire", "Secondary specialization"), active = active == 2}
    end
    return groups
end

function WF:Notify(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Wardrobe Forever|r  " .. message)
    end
end

function WF:Refresh()
    if self.UI then self.UI:Refresh() end
    if self.Quick then self.Quick:Refresh() end
end

function WF:SetSelectedSet(id)
    self.db.selectedSet = self:GetSet(id) and id or nil
    self:Refresh()
end

function WF:GetStatus()
    if self.statusIsSetName then return nil end
    return self.status
end

function WF:HoldCurrentContext()
    self.manualOverride = true
    self.pending = nil
    self.baseline = nil
    self.db.eventBaseline = nil
end

local function IsCasting()
    return Read(UnitCastingInfo and UnitCastingInfo("player"))
        or Read(UnitChannelInfo and UnitChannelInfo("player"))
end

local function EquipmentBlocked(set)
    if WF:IsInCombat() then
        return Local("Changement en attente de la fin du combat.", "Swap waiting for combat to end."), true
    end
    if IsTrue(UnitIsDeadOrGhost, "player") then
        return Local("Changement en attente de la résurrection.", "Swap waiting for resurrection."), true
    end
    if IsCasting() then
        return Local("Changement en attente de la fin du sort ou de la canalisation.", "Swap waiting for the cast or channel to end."), true
    end
    if WF.Bank and WF.Bank:IsBusy() then
        return Local("Changement en attente du transfert de banque.", "Swap waiting for the bank transfer."), true
    end
    if set.bank > 0 or set.missing > 0 then
        return Local("Des pièces sont en banque ou manquantes.", "Some pieces are in the bank or missing.")
    end
    if IsTrue(C_EquipmentSet.EquipmentSetContainsLockedItems, set.id) then
        return Local("Des pièces sont temporairement verrouillées.", "Some pieces are temporarily locked."), true
    end
    if C_EquipmentSet.CanUseEquipmentSets and not IsTrue(C_EquipmentSet.CanUseEquipmentSets) then
        return Local("Le gestionnaire d’équipement est indisponible.", "The Equipment Manager is unavailable.")
    end
end

local function SetStatus(message, isSetName)
    if WF.status == message and WF.statusIsSetName == isSetName then return end
    WF.status = message
    WF.statusIsSetName = isSetName
    WF:Refresh()
end

local function FinishSwap(self, equipped)
    local swap = self.swap
    self.swap = nil
    if equipped then
        SetStatus(equipped.name, true)
    else
        local message = Local("Changement incomplet. Vérifie les pièces de l’ensemble.", "Swap incomplete. Check the gear in the set.")
        if swap.automatic then self.automaticFailure = {id = swap.id, message = message} end
        SetStatus(message)
    end
end

function WF:EquipSet(id, source)
    local manual = source == "manual"
    local set = self:GetSet(id)
    if not set or not C_EquipmentSet.UseEquipmentSet then
        if manual then self:Notify(Local("Choisis un ensemble enregistré dans WoW.", "Choose a saved WoW equipment set.")) end
        return false
    end
    if self.swap then
        return false, true
    end
    local blocked, retry = EquipmentBlocked(set)
    if blocked then
        SetStatus(blocked)
        if manual then self:Notify(blocked) end
        return false, retry, blocked
    end
    if set.equipped then
        if manual then
            self:HoldCurrentContext()
            self:SetSelectedSet(id)
        end
        SetStatus(set.name, true)
        return true
    end

    local swap = {id = id, automatic = source == "automatic"}
    self.swap = swap
    local success = Read(C_EquipmentSet.UseEquipmentSet(id))
    if success ~= true then
        self.swap = nil
        local message = Local("WoW a refusé le changement. Réessaie avec Équiper.", "WoW refused the swap. Try Equip again.")
        SetStatus(message)
        if manual then self:Notify(message) end
        return false, false, message
    end
    if manual then
        self:HoldCurrentContext()
        self:SetSelectedSet(id)
    end

    C_Timer.After(2, function()
        if self.swap == swap then
            local current = self:GetSet(id)
            FinishSwap(self, current and current.equipped and current)
            self:Schedule()
        end
    end)
    return true
end

local function MatchZone(value)
    if value == "" then return false end
    local mapID = C_Map and Read(C_Map.GetBestMapForUnit("player"))
    if tonumber(value) then return tonumber(value) == mapID end
    return MatchesName(Read(GetRealZoneText()), value) or MatchesName(Read(GetZoneText()), value)
        or MatchesName(Read(GetSubZoneText()), value)
end

local instanceTypes = {
    donjon = "party", dungeon = "party", ["champ de bataille"] = "pvp",
    battleground = "pvp", ["arène"] = "arena", arene = "arena", ["scénario"] = "scenario",
}

local instanceLabels = {
    party = Local("donjon", "dungeon"),
    pvp = Local("champ de bataille", "battleground"),
    arena = Local("arène", "arena"),
    scenario = Local("scénario", "scenario"),
}

local function MatchInstance(value, pvp)
    local name, kind, _, _, _, _, _, id = GetInstanceInfo()
    kind = Read(kind)
    if not kind or kind == "none" then return false end
    if pvp then return kind == "pvp" or kind == "arena" end
    if tonumber(value) then return tonumber(value) == Read(id) end
    local label = instanceLabels[kind]
    return value == "" or (instanceTypes[value] or value) == kind
        or (label and MatchesName(label, value)) or MatchesName(Read(name), value)
end

local function MatchForm(value)
    local form = GetShapeshiftForm and Read(GetShapeshiftForm())
    if value == "" then return type(form) == "number" and form > 0 end
    local index = tonumber(value)
    if not index or type(form) ~= "number" then return false end
    if form == index then return true end
    if form > 0 and GetShapeshiftFormInfo then
        return Read(select(4, GetShapeshiftFormInfo(form))) == index
    end
    return false
end

local function ScanAura(value)
    local spellID = tonumber(value)
    local incomplete
    for _, filter in ipairs({"HELPFUL", "HARMFUL"}) do
        for index = 1, 255 do
            local aura = C_UnitAuras.GetAuraDataByIndex("player", index, filter)
            if not WF:IsReadable(aura) then
                incomplete = true
            elseif type(aura) == "table" then
                local field
                if spellID then field = aura.spellId else field = aura.name end
                if not WF:IsReadable(field) then
                    incomplete = true
                elseif (spellID and field == spellID) or (not spellID and MatchesName(field, value)) then
                    return true
                end
            else
                break
            end
        end
    end
    if incomplete then return nil end
    return false
end

local function MatchAura(value)
    if value == "" then return false end
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex or not WF:CanReadPlayerAuras() then return nil end
    local ok, matched = pcall(ScanAura, value)
    if ok then return matched end
end

local predicates = {
    underwater = function() return IsTrue(IsSubmerged, "player") end,
    swimming = function() return IsTrue(IsSwimming, "player") end,
    mounted = function() return IsTrue(IsMounted) end,
    zone = MatchZone,
    instance = MatchInstance,
    pvp = function() return MatchInstance("", true) end,
    stance = MatchForm,
    aura = MatchAura,
}

local function FindRule()
    for index, rule in ipairs(WF.db.rules) do
        if type(rule) == "table" and rule.enabled ~= false then
            local match = predicates[rule.type]
            if match then
                local matched = match(Normalize(rule.value))
                local unknownAura = rule.type == "aura" and matched == nil
                if matched or unknownAura then
                    local set = WF:GetSet(rule.setID)
                    if set then
                        if unknownAura then return nil, nil, nil, true end
                        return rule, index, set
                    end
                end
            end
        end
    end
end

local function EquippedSet(except)
    for _, set in ipairs(WF:GetSets()) do
        if set.equipped and set.id ~= except then return set end
    end
end

local function ValidBaseline(value, group)
    local set = type(value) == "table" and WF:GetSet(value.id)
    return set and set.name == value.name and value.group == group and set.id or nil
end

function WF:GetAutomaticRuleStatus()
    local state = {}
    if not self.ready then return state end

    state.rule, state.index, state.set, state.matchUnknown = FindRule()
    if not self.db.enabled then
        state.reason = Local("Règles en pause.", "Rules paused.")
        return state
    end
    if self.manualOverride then
        state.reason = Local("Pause après un changement manuel.", "Paused after a manual change.")
        return state
    end
    if state.matchUnknown and not self.swap and not self:IsInCombat() then
        state.reason = Local("Changement automatique en attente des données d’aura.", "Automatic switching is waiting for aura data.")
        return state
    end

    local group = ActiveGroup()
    local spec = self:GetSet(self.db.specs[tostring(group)])
    local specID = spec and spec.id
    local target = state.set or spec
        or self:GetSet(self.pending or ValidBaseline(self.baseline or self.db.eventBaseline, group))
    local ruleID = state.rule and state.rule.setID
    local transition = self.reevaluate or self.currentRule ~= state.rule or self.currentGroup ~= group
        or self.ruleSet ~= ruleID or self.specSet ~= specID
    state.applied = state.rule and not transition and state.set.equipped and self.pending ~= ruleID

    if self.swap then
        state.reason = Local("Changement d’équipement en cours.", "Equipment swap in progress.")
    elseif self:IsInCombat() then
        state.reason = target and (not target.equipped or self.pending == target.id)
            and Local("Changement en attente de la fin du combat.", "Swap waiting for combat to end.")
            or Local("Changements automatiques en pause pendant le combat.", "Automatic switching is paused in combat.")
    elseif target and (not target.equipped or self.pending == target.id) then
        local failure = self.automaticFailure
        if self.pending == target.id or transition then
            state.reason = EquipmentBlocked(target)
                or Local("Changement automatique en attente.", "Automatic swap pending.")
        elseif failure and failure.id == target.id then
            state.reason = failure.message
        else
            state.reason = Local("L’ensemble cible n’est pas porté.", "The target set is not equipped.")
        end
    end
    return state
end

function WF:Evaluate(force)
    if force then self.reevaluate = true end
    if not self.ready or not self.db.enabled or self:IsInCombat() then return end
    local rule, _, _, unknownAura = FindRule()
    if unknownAura then return end
    force, self.reevaluate = self.reevaluate, nil
    local group = ActiveGroup()
    local specSet = self.db.specs[tostring(group)]
    if not self:GetSet(specSet) then specSet = nil end
    local transition = force or self.currentRule ~= rule or self.currentGroup ~= group
        or (rule and self.ruleSet ~= rule.setID) or self.specSet ~= specSet
    if transition then
        self.manualOverride = nil
        self.automaticFailure = nil
        local previousRule = self.currentRule
        local desired
        if rule then
            if not previousRule and not self.baseline then
                local current = EquippedSet(rule.setID)
                self.baseline = current and {id = current.id, name = current.name, group = group}
                    or self.db.eventBaseline
            end
            self.db.eventBaseline = self.baseline
            desired = rule.setID
        else
            desired = specSet or ValidBaseline(self.baseline or self.db.eventBaseline, group)
            self.baseline = nil
            self.db.eventBaseline = nil
        end
        self.currentRule, self.currentGroup = rule, group
        self.ruleSet, self.specSet = rule and rule.setID, specSet
        self.pending = desired
        if not desired then SetStatus(nil) end
    end
    if self.pending and not self.manualOverride then
        local id = self.pending
        local _, retry, message = self:EquipSet(id, "automatic")
        if not retry then
            self.pending = nil
            if message then self.automaticFailure = {id = id, message = message} end
        end
    end
end

function WF:Schedule(delay)
    if not self.ready or self.queued then return end
    self.queued = true
    C_Timer.After(delay or 0.15, function()
        self.queued = nil
        self:Evaluate()
        self:Refresh()
    end)
end

function WF:Changed()
    if self.waterTicker then
        self.waterTicker:Cancel()
        self.waterTicker = nil
    end
    self.hasAuraRule = false
    if self.db.enabled then
        local hasWaterRule = false
        for _, rule in ipairs(self.db.rules) do
            if type(rule) == "table" and rule.enabled ~= false then
                hasWaterRule = hasWaterRule or rule.type == "underwater" or rule.type == "swimming"
                self.hasAuraRule = self.hasAuraRule or rule.type == "aura"
            end
        end
        if hasWaterRule then
            self.waterTicker = C_Timer.NewTicker(0.5, function() self:Evaluate() end)
        end
        self:Evaluate(true)
    else
        self.pending = nil
        self.automaticFailure = nil
        SetStatus(nil)
    end
    self:Refresh()
end

local function FindNamedSet(name)
    local expected = Normalize(name)
    for _, set in ipairs(WF:GetSets()) do
        if MatchesName(set.name, expected) then return set end
    end
end

local function SelectedSetID()
    if WF:GetSet(WF.db.selectedSet) then return WF.db.selectedSet end
    local worn = EquippedSet()
    return worn and worn.id or nil
end

local function Slash(argument)
    local command, value = argument:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "" then
        WF.UI:Toggle()
    elseif command == "equip" then
        local set = value ~= "" and FindNamedSet(value) or nil
        WF:EquipSet(set and set.id or (value == "" and SelectedSetID() or nil), "manual")
    elseif command == "bank" or command == "bags" then
        WF.Bank:Start(SelectedSetID(), command == "bank" and "deposit" or "withdraw")
    elseif command == "bar" then
        WF.Quick:Toggle()
    elseif command == "auto" and (value == "on" or value == "off") then
        WF.db.enabled = value == "on"
        WF:Changed()
        WF:Notify(WF.db.enabled and Local("Règles activées.", "Rules on.") or Local("Règles en pause.", "Rules paused."))
    elseif command == "apply" then
        WF:Evaluate(true)
    elseif command == "status" then
        local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
        WF:Notify((version or "?") .. " · " .. (WF.status or Local("Prêt.", "Ready.")))
    else
        local help = "/wf · /wf equip [%s] · /wf bank · /wf bags · /wf bar · /wf auto on|off · /wf apply · /wf status"
        WF:Notify(help:format(Local("nom", "name")))
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

local events = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "ACTIVE_TALENT_GROUP_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_TALENT_UPDATE", "PLAYER_MOUNT_DISPLAY_CHANGED", "UPDATE_SHAPESHIFT_FORM",
    "UNIT_AURA", "ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED",
    "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED",
    "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
}

frame:SetScript("OnEvent", function(_, event, first, second)
    if event == "ADDON_LOADED" then
        if first ~= addonName then return end
        if type(WardrobeForeverDB) ~= "table" then WardrobeForeverDB = {} end
        WF.db = WardrobeForeverDB
        if WF.db.enabled == nil then WF.db.enabled = true end
        if type(WF.db.rules) ~= "table" then WF.db.rules = {} end
        if type(WF.db.specs) ~= "table" then WF.db.specs = {} end
        if type(WF.db.compareSets) ~= "table" then WF.db.compareSets = {} end
        SLASH_WARDROBEFOREVER1 = "/wardrobeforever"
        SLASH_WARDROBEFOREVER2 = "/wf"
        SlashCmdList.WARDROBEFOREVER = Slash
        frame:UnregisterEvent(event)
        return
    end
    if event == "PLAYER_LOGIN" then
        for _, name in ipairs(events) do pcall(frame.RegisterEvent, frame, name) end
        if WF.UI and WF.UI.OnLogin then WF.UI:OnLogin() end
        if WF.Quick and WF.Quick.OnLogin then WF.Quick:OnLogin() end
        if WF.Compare then WF.Compare:OnLogin() end
        if WF.Minimap then WF.Minimap:OnLogin() end
        if WF.Guide then WF.Guide:OnLogin() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" and not WF.ready then
        WF.ready = true
        WF:Changed()
    end
    if event == "EQUIPMENT_SWAP_FINISHED" and WF.swap and Read(second) == WF.swap.id then
        local set = WF:GetSet(WF.swap.id)
        FinishSwap(WF, Read(first) == true and set)
    elseif event == "UNIT_AURA" then
        if not WF.hasAuraRule or Read(first) ~= "player" then return end
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if not WF.hasAuraRule then return end
    elseif event == "EQUIPMENT_SETS_CHANGED" and next(WF.db.compareSets) then
        local ids = C_EquipmentSet.GetEquipmentSetIDs()
        for id in pairs(WF.db.compareSets) do
            if not tContains(ids, id) then WF.db.compareSets[id] = nil end
        end
    elseif event:find("^UNIT_SPELLCAST") then
        if Read(first) ~= "player" then return end
    end
    WF:Schedule()
end)
