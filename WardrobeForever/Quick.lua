local _, WF = ...
local Quick = {}
WF.Quick = Quick

local T = WF.Localize

local slots = {
    {1, "HEADSLOT", "Tête", "Head"}, {2, "NECKSLOT", "Cou", "Neck"},
    {3, "SHOULDERSLOT", "Épaules", "Shoulders"}, {4, "SHIRTSLOT", "Chemise", "Shirt"},
    {5, "CHESTSLOT", "Torse", "Chest"}, {6, "WAISTSLOT", "Taille", "Waist"},
    {7, "LEGSSLOT", "Jambes", "Legs"}, {8, "FEETSLOT", "Pieds", "Feet"},
    {9, "WRISTSLOT", "Poignets", "Wrists"}, {10, "HANDSSLOT", "Mains", "Hands"},
    {11, "FINGER0SLOT", "Bague 1", "Ring 1"}, {12, "FINGER1SLOT", "Bague 2", "Ring 2"},
    {13, "TRINKET0SLOT", "Bijou 1", "Trinket 1"}, {14, "TRINKET1SLOT", "Bijou 2", "Trinket 2"},
    {15, "BACKSLOT", "Dos", "Back"}, {16, "MAINHANDSLOT", "Main droite", "Main hand"},
    {17, "SECONDARYHANDSLOT", "Main gauche", "Off hand"}, {18, "RANGEDSLOT", "À distance", "Ranged"},
    {19, "TABARDSLOT", "Tabard", "Tabard"},
}

local QUESTION_MARK = 134400
local PREVIEW_SLOTS = { 13, 14, 16, 17 }
local INTERVAL = 1
local ROTATION_DELAY = 30
Quick.rotationDelay = ROTATION_DELAY
local combatReplacement = T("Remplacements indisponibles en combat.", "Replacements are unavailable in combat.")

local function SlotName(slot)
    local info = slots[slot]
    return T(info[3], info[4])
end

local function Read(value)
    if WF:IsReadable(value) then return value end
end

local function ItemLink(slot)
    return Read(GetInventoryItemLink("player", slot))
end

local function UpdateSlotIcon(button, slot)
    local texture = GetInventoryItemTexture("player", slot)
    if not WF:IsReadable(texture) then return end
    button.icon:SetTexture(texture or button.emptyIcon)
end

local function HideItemTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function SetSlotTooltip(button, slot, showControls)
    button.wardrobeSuppressComparison = true
    button.UpdateTooltip = function(owner)
        GameTooltip_SuppressAutomaticCompareItem(GameTooltip)
        if not Read(GameTooltip:SetInventoryItem("player", slot)) then
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            GameTooltip:SetText(SlotName(slot))
        end
        if showControls then
            local link = ItemLink(slot)
            if link and C_Item.GetItemSpell and Read(C_Item.GetItemSpell(link)) then
                GameTooltip_AddNormalLine(GameTooltip, T("Clic gauche pour utiliser l’objet équipé.",
                    "Left-click to use the equipped item."), true)
            end
            GameTooltip_AddNormalLine(GameTooltip, T("Clic droit pour remplacer l’objet ou configurer cet emplacement.",
                "Right-click to replace the item or configure this slot."), true)
        end
        GameTooltip:Show()
    end
    button:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        owner:UpdateTooltip()
    end)
    button:SetScript("OnLeave", HideItemTooltip)
    button:SetScript("OnHide", HideItemTooltip)
end

local function SetEmptyIcon(button, slot)
    local _, texture = C_PaperDollInfo.GetInventorySlotInfoForInvSlot(slot)
    button.emptyIcon = Read(texture) or QUESTION_MARK
    button.icon:SetTexture(button.emptyIcon)
end

local function Blocked()
    return not WF.ready or WF:IsInCombat() or WF.swap or (WF.Bank and WF.Bank:IsBusy())
        or Read(UnitIsDeadOrGhost("player")) or Read(UnitCastingInfo("player"))
        or Read(UnitChannelInfo("player")) or Read(GetCursorInfo())
end

local function BagItems(slot)
    local items = {}
    if not GetInventoryItemsForSlot or not EquipmentManager_GetLocationData then return items end
    local locations = {}
    GetInventoryItemsForSlot(slot, locations)
    for position in pairs(locations) do
        if type(Read(position)) == "number" and position > 1 then
            local data = EquipmentManager_GetLocationData(position)
            if data and data.isBags and not data.isBank and data.bag and data.slot then
                local info = Read(C_Container.GetContainerItemInfo(data.bag, data.slot))
                if info and type(Read(info.hyperlink)) == "string" and type(Read(info.itemID)) == "number" then
                    items[#items + 1] = {position = position, data = data, link = info.hyperlink, id = info.itemID}
                end
            end
        end
    end
    table.sort(items, function(a, b) return a.position < b.position end)
    return items
end

local function EquipItem(slot, item, manual)
    if Blocked() or not EquipmentManager_EquipItemByLocation or not EquipmentManager_RunAction then
        if manual then
            WF:Notify(WF:IsInCombat() and combatReplacement
                or T("Le changement d’objet est indisponible pour le moment.", "Item swapping is temporarily unavailable."))
        end
        return false
    end
    local info = Read(C_Container.GetContainerItemInfo(item.data.bag, item.data.slot))
    if not info or Read(info.hyperlink) ~= item.link or Read(info.isLocked) ~= false
        or Read(IsInventoryItemLocked(slot)) then
        return false
    end
    local action = EquipmentManager_EquipItemByLocation(item.position, slot)
    if not action then return false end
    local called, swapped = pcall(EquipmentManager_RunAction, action)
    if Read(GetCursorInfo()) then ClearCursor() end
    if not called or not swapped then
        if manual then WF:Notify(T("WoW a refusé le changement d’objet.", "WoW refused the item swap.")) end
        return false
    end
    if manual then
        WF:HoldCurrentContext()
        WF:Refresh()
    end
    return true
end

local function GetRotation(slot)
    local rotations = WF.db.quick.rotation
    rotations[slot] = rotations[slot] or {items = {}}
    return rotations[slot]
end

local function Cooldown(itemID)
    local start, duration, enabled = C_Item.GetItemCooldown(itemID)
    start, duration, enabled = Read(start), Read(duration), Read(enabled)
    if type(start) ~= "number" or type(duration) ~= "number" or (enabled ~= true and enabled ~= 1) then return end
    return start, duration
end

local function Rotate(slot, rotation, now)
    local id = Read(GetInventoryItemID("player", slot))
    local last = Quick.seen[slot]
    local start, duration
    if id then start, duration = Cooldown(id) end
    if not start then
        Quick.seen[slot] = nil
        return
    end
    if not last or last.id ~= id then
        last = {id = id, observed = now}
        Quick.seen[slot] = last
    end
    if start < last.observed or duration <= ROTATION_DELAY or now - start < ROTATION_DELAY or now - start >= duration then return end
    if last.attempted and now - last.attempted < 5 then return end
    local candidates = BagItems(slot)
    for _, target in ipairs(rotation.items) do
        if target ~= id then
            local candidateStart, candidateDuration = Cooldown(target)
            if candidateStart and candidateStart + candidateDuration <= now then
                for _, candidate in ipairs(candidates) do
                    if candidate.id == target then
                        last.attempted = now
                        if EquipItem(slot, candidate) then return true end
                    end
                end
            end
        end
    end
end

local function UpdateTicker()
    local db = WF.db.quick
    local active = db.rotation[13] and db.rotation[13].enabled or db.rotation[14] and db.rotation[14].enabled
    if not active and Quick.ticker then
        Quick.ticker:Cancel()
        Quick.ticker = nil
        Quick.seen = {}
    end
    if active and not Quick.ticker and C_Item.GetItemCooldown then
        Quick.ticker = C_Timer.NewTicker(INTERVAL, function()
            if Blocked() or WF.pending or (WF.Bank and WF.Bank:IsOpen()) then return end
            for slot = 13, 14 do
                local rotation = db.rotation[slot]
                if rotation and rotation.enabled and Rotate(slot, rotation, GetTime()) then return end
            end
        end)
    end
end

local function BuildRotationMenu(root, slot, bagItems)
    local rotation = GetRotation(slot)
    local title = T("Rotation des bijoux", "Trinket rotation")
    local menu = root:CreateButton(title)
    menu:SetTooltip(function(tooltip)
        GameTooltip_SetTitle(tooltip, title)
        local timing = T("Au moins %d secondes après avoir utilisé le bijou porté, Wardrobe peut le remplacer hors combat.",
            "At least %d seconds after using the equipped trinket, Wardrobe can replace it out of combat.")
        GameTooltip_AddNormalLine(tooltip, timing:format(ROTATION_DELAY), true)
        GameTooltip_AddNormalLine(tooltip,
            T("Wardrobe choisit le premier bijou de ta liste de priorité qui est dans tes sacs et dont la recharge est terminée.",
                "Wardrobe picks the first trinket in your priority list that is in your bags and ready to use."), true)
    end)
    menu:CreateCheckbox(T("Rotation active", "Enable rotation"), function() return rotation.enabled end, function()
        rotation.enabled = not rotation.enabled
        Quick.seen[slot] = nil
        UpdateTicker()
    end)
    if #rotation.items > 0 then
        menu:CreateTitle(T("Priorité (clic pour retirer)", "Priority (click to remove)"))
        for index, id in ipairs(rotation.items) do
            local name = Read(C_Item.GetItemNameByID(id)) or tostring(id)
            menu:CreateButton(index .. ". " .. name, function() table.remove(rotation.items, index) end)
        end
    end
    local used = {}
    for _, id in ipairs(rotation.items) do used[id] = true end
    for _, item in ipairs(bagItems) do
        local id = item.id
        if not used[id] and C_Item.GetItemSpell and C_Item.GetItemSpell(id) then
            used[id] = true
            menu:CreateButton("+ " .. item.link, function() rotation.items[#rotation.items + 1] = id end)
        end
    end
    if WF.Guide then
        menu:CreateDivider()
        menu:CreateButton(T("Voir la démonstration de la rotation", "Watch the rotation demo"), function()
            WF.Guide:Show("rotation")
        end)
    end
end

local function OpenSlotMenu(button, slot)
    if not MenuUtil or not MenuUtil.CreateContextMenu then return end
    local inCombat = WF:IsInCombat()
    local items = inCombat and {} or BagItems(slot)
    MenuUtil.CreateContextMenu(button, function(_, root)
        root:CreateTitle(SlotName(slot))
        for _, item in ipairs(items) do
            root:CreateButton(item.link, function() EquipItem(slot, item, true) end)
        end
        if inCombat then
            root:CreateTitle(combatReplacement)
        elseif #items == 0 then
            root:CreateTitle(T("Aucun remplacement dans les sacs", "No replacement in bags"))
        end
        if slot == 13 or slot == 14 then BuildRotationMenu(root, slot, items) end
        root:CreateButton(T("Masquer cet emplacement", "Hide this slot"), function()
            WF.db.quick.slots[slot] = nil
            Quick:Refresh()
        end)
        if #items > 10 then root:SetScrollMode(270) end
    end)
end

local function OpenBarMenu(button)
    if not MenuUtil or not MenuUtil.CreateContextMenu then return end
    MenuUtil.CreateContextMenu(button, function(_, root)
        local sets = WF:GetSets()
        root:CreateTitle("Wardrobe Forever")
        for _, set in ipairs(sets) do
            root:CreateButton(set.name, function() WF:EquipSet(set.id, "manual") end)
        end
        local selector = root:CreateButton(T("Emplacements à afficher", "Visible slots"))
        selector:SetScrollMode(320)
        for slot = 1, #slots do
            local index = slot
            selector:CreateCheckbox(SlotName(index), function() return WF.db.quick.slots[index] end, function()
                WF.db.quick.slots[index] = not WF.db.quick.slots[index]
                Quick:Refresh()
            end)
        end
        root:CreateButton(T("Ouvrir les réglages", "Open settings"), function() WF.UI:Toggle() end)
        root:CreateButton(T("Masquer la barre", "Hide bar"), function() Quick:SetShown(false) end)
        if #sets > 10 then root:SetScrollMode(270) end
    end)
end

local function CreateIconButton(parent, template)
    local button = CreateFrame("Button", nil, parent, template)
    button:SetSize(34, 34)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 3, -3)
    button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
    local normal = button:GetNormalTexture()
    normal:SetSize(58, 58)
    normal:ClearAllPoints()
    normal:SetPoint("CENTER")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    return button
end

local function CreateSlotButton(parent, slot)
    local button = CreateIconButton(parent, "SecureActionButtonTemplate")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("*type1", "macro")
    button:SetAttribute("*macrotext1", ("/use %d"):format(slot))
    button:SetScript("PostClick", function(owner, mouseButton)
        if mouseButton == "RightButton" then
            HideItemTooltip(owner)
            OpenSlotMenu(owner, slot)
        end
    end)
    SetEmptyIcon(button, slot)
    SetSlotTooltip(button, slot, true)
    return button
end

function Quick:CreatePreview(parent)
    local preview = CreateFrame("Frame", nil, parent)
    preview:SetSize(384, 96)
    local art = preview:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    art:SetTexture("Interface\\AddOns\\WardrobeForever\\Media\\EquipmentBar")

    local icons = {}
    for index, slot in ipairs(PREVIEW_SLOTS) do
        local cell = CreateFrame("Frame", nil, preview)
        cell:SetSize(48, 48)
        cell:SetPoint("TOPLEFT", 97 + (index - 1) * 72, -25)
        cell:EnableMouse(true)
        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetAllPoints()
        cell.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        SetEmptyIcon(cell, slot)
        SetSlotTooltip(cell, slot, false)
        icons[slot] = cell
    end
    preview:SetScript("OnShow", function()
        for slot, icon in pairs(icons) do UpdateSlotIcon(icon, slot) end
    end)
    preview:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    preview:SetScript("OnEvent", function(owner, _, slot)
        if not WF:IsReadable(slot) then return end
        local icon = icons[slot]
        if icon and owner:IsVisible() then UpdateSlotIcon(icon, slot) end
    end)
    return preview
end

local function SaveBarPosition(bar)
    bar.moving = nil
    bar.stopMoving = nil
    bar:StopMovingOrSizing()
    local point, _, relativePoint, x, y = bar:GetPoint()
    local db = WF.db.quick
    db.point, db.relativePoint, db.x, db.y = point, relativePoint, x, y
end

local function BuildBar()
    local bar = CreateFrame("Frame", "WardrobeForeverQuickBar", UIParent)
    bar:SetHeight(34)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar.buttons = {}
    local db = WF.db.quick
    bar:SetPoint(db.point or "CENTER", UIParent, db.relativePoint or "CENTER", db.x or 0, db.y or -180)
    local main = CreateIconButton(bar)
    main:SetPoint("LEFT")
    main.icon:SetTexture(WF.icon)
    main.icon:SetTexCoord(0, 1, 0, 1)
    main:RegisterForDrag("LeftButton")
    main:SetScript("OnDragStart", function()
        if not IsShiftKeyDown() or WF:IsInCombat() then return end
        bar.moving = true
        bar:StartMoving()
    end)
    main:SetScript("OnDragStop", function()
        if not bar.moving then return end
        if WF:IsInCombat() then
            bar.stopMoving = true
        else
            SaveBarPosition(bar)
        end
    end)
    main:SetScript("OnClick", OpenBarMenu)
    main:SetScript("OnLeave", HideItemTooltip)
    main:SetScript("OnHide", HideItemTooltip)
    main:SetScript("OnEnter", function()
        GameTooltip:SetOwner(main, "ANCHOR_TOP")
        GameTooltip:SetText("Wardrobe Forever")
        GameTooltip:AddLine(T("Clic : ensembles et emplacements", "Click: sets and slots"))
        GameTooltip:AddLine(T("Maj + glisser : déplacer la barre", "Shift-drag: move the bar"))
        GameTooltip:Show()
    end)
    return bar
end

function Quick:Refresh()
    local db = WF.db and WF.db.quick
    if not db then return end
    local bar = self.bar
    if WF:IsInCombat() then
        if bar and bar:IsShown() then
            for slot, button in pairs(bar.buttons) do
                if button:IsShown() then UpdateSlotIcon(button, slot) end
            end
        end
        return
    end
    if bar and bar.stopMoving then SaveBarPosition(bar) end
    if not db.shown then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        bar = BuildBar()
        self.bar = bar
    end
    bar:Show()
    local count = 1
    for index = 1, #slots do
        local button = bar.buttons[index]
        if db.slots[index] then
            if not button then
                button = CreateSlotButton(bar, index)
                bar.buttons[index] = button
            end
            button:ClearAllPoints()
            button:SetPoint("LEFT", bar, "LEFT", 36 * count, 0)
            UpdateSlotIcon(button, index)
            button:Show()
            count = count + 1
        elseif button then
            button:Hide()
        end
    end
    bar:SetWidth(36 * count - 2)
end

function Quick:SetShown(shown)
    local db = WF.db.quick
    db.shown = shown == true
    WF:Refresh()
end

function Quick:Toggle()
    self:SetShown(not WF.db.quick.shown)
end

BINDING_HEADER_WARDROBEFOREVER = "Wardrobe Forever"
BINDING_NAME_WARDROBEFOREVER_OPEN = T("Ouvrir Wardrobe Forever", "Open Wardrobe Forever")
BINDING_NAME_WARDROBEFOREVER_EQUIP = T("Équiper l’ensemble sélectionné", "Equip selected set")
BINDING_NAME_WARDROBEFOREVER_BAR = T("Afficher la barre d’équipement", "Toggle equipment bar")

function WardrobeForever_OnBinding(action)
    if not WF.ready then return end
    if action == "open" then
        WF.UI:Toggle()
    elseif action == "equip" then
        WF:EquipSet(WF.db.selectedSet, "manual")
    else
        Quick:Toggle()
    end
end

function Quick:OnLogin()
    if type(WF.db.quick) ~= "table" then WF.db.quick = {} end
    local db = WF.db.quick
    if type(db.slots) ~= "table" then db.slots = {[13] = true, [14] = true, [16] = true, [17] = true} end
    if type(db.rotation) ~= "table" then db.rotation = {} end
    self.seen = {}
    UpdateTicker()
    self:Refresh()
end
