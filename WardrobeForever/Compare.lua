local _, WF = ...

local Compare = {}
WF.Compare = Compare

local L = WF.Localize
local unavailable = L("Objet de l’ensemble inaccessible", "Set item unavailable")
local versionUnavailable = L("Version exacte inaccessible", "Exact item unavailable")
local bankRemembered = L("Banque, dernière lecture", "Bank, last seen")
local setTitle = L("Ensemble : %s", "Set: %s")
local hiddenComparisons = L("Comparaisons masquées : %d", "Hidden comparisons: %d")

local slotsByEquipLocation = {
    INVTYPE_AMMO = { 0 },
    INVTYPE_HEAD = { 1 },
    INVTYPE_NECK = { 2 },
    INVTYPE_SHOULDER = { 3 },
    INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_2HWEAPON = { 16, 17 },
    INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_HOLDABLE = { 17 },
    INVTYPE_SHIELD = { 17 },
    INVTYPE_RANGED = { 18 },
    INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 },
    INVTYPE_RELIC = { 18 },
    INVTYPE_TABARD = { 19 },
}

local slotNames = {
    [11] = L("Bague 1", "Ring 1"),
    [12] = L("Bague 2", "Ring 2"),
    [13] = L("Bijou 1", "Trinket 1"),
    [14] = L("Bijou 2", "Trinket 2"),
    [16] = L("Main droite", "Main hand"),
    [17] = L("Main gauche", "Off hand"),
}

local function Read(value)
    if WF:IsReadable(value) then return value end
    return nil
end

local function FormatSetName(name, icon)
    if type(icon) ~= "number" or icon <= 0 then return name end
    return ("|T%d:12:12:0:0|t %s"):format(icon, name)
end

local function GetSelectedSets(selection)
    local sets = {}
    for id, checked in pairs(selection) do
        if checked == true and type(id) == "number" then
            local name, icon = C_EquipmentSet.GetEquipmentSetInfo(id)
            name, icon = Read(name), Read(icon)
            if type(name) == "string" and name ~= "" then
                sets[#sets + 1] = { id = id, label = FormatSetName(name, icon), sortName = name:lower() }
            end
        end
    end
    table.sort(sets, function(a, b)
        if a.sortName == b.sortName then return a.id < b.id end
        return a.sortName < b.sortName
    end)
    return sets
end

local function GetSetItemLocation(packed)
    if type(packed) == "number" and packed > EQUIPMENT_SET_IGNORED_SLOT then
        return EquipmentManager_GetLocationData(packed)
    end
end

local function IsEquippedLocation(location)
    return location and location.isPlayer and not location.isBank and not location.isBags
end

local function GetSetItemLink(location, expectedID)
    if not location then return end
    local id, link
    if location.isBags then
        local item = Read(C_Container.GetContainerItemInfo(location.bag, location.slot))
        if item then id, link = Read(item.itemID), Read(item.hyperlink) end
    elseif IsEquippedLocation(location) then
        id = Read(GetInventoryItemID("player", location.slot))
        link = Read(GetInventoryItemLink("player", location.slot))
    end
    if id == expectedID and type(link) == "string" and link ~= "" then return link, id end
    return nil, id
end

local function GetRememberedBankLink(saved, itemID, packed, location)
    if saved and saved.itemID == itemID and (packed == nil or packed == EQUIPMENT_SET_ITEM_MISSING
        or (location and location.isBank and saved.packed == packed)) then
        return saved.link
    end
end

local function ReadPreviewItem(itemID, exactLink, state)
    local name, baseLink, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(exactLink or itemID)
    name, baseLink, quality, icon = Read(name), Read(baseLink), Read(quality), Read(icon)
    if not name and not Compare.requestedItems[itemID] then
        Compare.requestedItems[itemID] = true
        C_Item.RequestLoadItemDataByID(itemID)
    end
    if not icon then icon = Read(C_Item.GetItemIconByID(itemID)) end
    return {
        itemID = itemID, link = exactLink or baseLink, name = name, icon = icon, quality = quality,
        state = state or (baseLink and "base" or "missing"),
    }
end

local function RememberSeenItem(snapshots, setID, slot, itemID, link)
    local items = snapshots[setID]
    if not items then
        items = {}
        snapshots[setID] = items
    end
    local saved = items[slot]
    if not saved or saved.itemID ~= itemID or saved.link ~= link then
        items[slot] = { itemID = itemID, link = link }
    end
end

function Compare:GetSetPreview(id)
    if type(id) ~= "number" or not WF.db or not WF.db.compareSeenItems then return end

    local itemIDs = Read(C_EquipmentSet.GetItemIDs(id))
    if type(itemIDs) ~= "table" then return end
    local locations = Read(C_EquipmentSet.GetItemLocations(id)) or {}
    local ignoredSlots = Read(C_EquipmentSet.GetIgnoredSlots(id)) or {}
    local snapshots = WF.db.compareSeenItems
    local savedItems = snapshots[id]
    local bankItems = not WF.Bank:IsOpen() and WF.db.compareBankItems[id]

    local slots = {}
    for slot = 0, 19 do
        local itemID, packed, ignored = itemIDs[slot], locations[slot], ignoredSlots[slot]
        if not WF:IsReadable(itemID) or not WF:IsReadable(packed) or not WF:IsReadable(ignored) then
            slots[slot] = { state = "missing" }
        elseif ignored == true or packed == EQUIPMENT_SET_IGNORED_SLOT then
            slots[slot] = { state = "ignored" }
            if savedItems then savedItems[slot] = nil end
        elseif packed == EQUIPMENT_SET_EMPTY_SLOT or type(itemID) ~= "number" or itemID <= 0 then
            slots[slot] = { state = "empty" }
            if savedItems then savedItems[slot] = nil end
        else
            local location = GetSetItemLocation(packed)
            local link = GetSetItemLink(location, itemID)
            local saved = savedItems and savedItems[slot]
            local state
            if saved and saved.itemID ~= itemID then
                savedItems[slot], saved = nil, nil
            end
            if link then
                if location.isBank then
                    state = "bank"
                else
                    state = IsEquippedLocation(location) and "equipped" or "bags"
                end
                RememberSeenItem(snapshots, id, slot, itemID, link)
            else
                if saved and (packed == nil or packed == EQUIPMENT_SET_ITEM_MISSING) then
                    link = saved.link
                else
                    link = GetRememberedBankLink(bankItems and bankItems[slot], itemID, packed, location)
                end
                if link then state = "remembered" end
            end
            slots[slot] = ReadPreviewItem(itemID, link, state)
        end
    end
    return slots
end

local function QueueInventorySnapshot()
    if Compare.inventorySnapshotQueued then return end
    Compare.inventorySnapshotQueued = true
    C_Timer.After(0, function()
        Compare.inventorySnapshotQueued = nil
        if WF:IsInCombat() then return end
        local setIDs = Read(C_EquipmentSet.GetEquipmentSetIDs())
        if type(setIDs) ~= "table" then return end

        local snapshots = WF.db.compareSeenItems
        for _, id in ipairs(setIDs) do
            local itemIDs = Read(C_EquipmentSet.GetItemIDs(id))
            local locations = Read(C_EquipmentSet.GetItemLocations(id))
            if type(itemIDs) == "table" and type(locations) == "table" then
                for slot, packed in pairs(locations) do
                    local itemID = Read(itemIDs[slot])
                    local location = GetSetItemLocation(Read(packed))
                    if type(itemID) == "number" and itemID > 0 and location and not location.isBank then
                        local link = GetSetItemLink(location, itemID)
                        if link then RememberSeenItem(snapshots, id, slot, itemID, link) end
                    end
                end
            end
        end
    end)
end

local function ReadBankSnapshot(previous)
    local bankBags = {}
    for _, bag in ipairs(WF.Bank:GetBags()) do
        local slotCount = Read(C_Container.GetContainerNumSlots(bag))
        if type(slotCount) ~= "number" or slotCount <= 0 then return end
        bankBags[bag] = true
    end
    local setIDs = Read(C_EquipmentSet.GetEquipmentSetIDs())
    if not next(bankBags) or type(setIDs) ~= "table" then return end

    local snapshot = {}
    for _, id in ipairs(setIDs) do
        local itemIDs = Read(C_EquipmentSet.GetItemIDs(id))
        local locations = Read(C_EquipmentSet.GetItemLocations(id))
        local known = previous[id]
        if type(itemIDs) == "table" and type(locations) == "table" then
            local items = {}
            for slot, packed in pairs(locations) do
                local itemID = itemIDs[slot]
                local saved = known and known[slot]
                local readable = WF:IsReadable(packed) and WF:IsReadable(itemID)
                local location = readable and GetSetItemLocation(packed)
                if not readable then
                    items[slot] = saved
                elseif type(itemID) == "number" and itemID > 0 and location and location.isBank and location.isBags
                    and bankBags[location.bag] then
                    local link, actualID = GetSetItemLink(location, itemID)
                    if link then
                        items[slot] = { itemID = itemID, packed = packed, link = link }
                        RememberSeenItem(WF.db.compareSeenItems, id, slot, itemID, link)
                    elseif actualID == itemID and saved and saved.itemID == itemID and saved.packed == packed then
                        -- The slot is still resolved, but its item link may not have loaded yet.
                        items[slot] = saved
                    end
                end
            end
            if next(items) then snapshot[id] = items end
        else
            snapshot[id] = known
        end
    end
    return snapshot
end

function Compare:QueueBankSnapshot()
    if self.bankSnapshotQueued or not WF.db or not WF.db.compareBankItems then return end
    self.bankSnapshotQueued = true
    C_Timer.After(0, function()
        self.bankSnapshotQueued = nil
        if not WF.Bank:IsOpen() or WF:IsInCombat() then return end
        local snapshot = ReadBankSnapshot(WF.db.compareBankItems)
        if snapshot then WF.db.compareBankItems = snapshot end
    end)
end

local function GetSetItems(id, slots, savedItems, hoveredLocation)
    local itemIDs = Read(C_EquipmentSet.GetItemIDs(id))
    local locations = Read(C_EquipmentSet.GetItemLocations(id))
    if type(itemIDs) ~= "table" then return end
    local ignoredSlots
    if type(locations) ~= "table" then
        if not savedItems then return end
        ignoredSlots = Read(C_EquipmentSet.GetIgnoredSlots(id))
        if type(ignoredSlots) ~= "table" then return end
        locations = {}
    end

    local items, hasEquippedItem = {}, false
    for _, slot in ipairs(slots) do
        local itemID, packed = Read(itemIDs[slot]), locations[slot]
        local ignored = ignoredSlots and ignoredSlots[slot]
        if type(itemID) == "number" and itemID > 0 and WF:IsReadable(ignored) and not ignored
            and WF:IsReadable(packed) and packed ~= EQUIPMENT_SET_EMPTY_SLOT and packed ~= EQUIPMENT_SET_IGNORED_SLOT then
            local location = GetSetItemLocation(packed)
            local link, actualID = GetSetItemLink(location, itemID)
            local equipped = IsEquippedLocation(location)
            if hoveredLocation and location and actualID == itemID
                and (location.isBags and Read(hoveredLocation:IsEqualToBagAndSlot(location.bag, location.slot))
                    or equipped and Read(hoveredLocation:IsEqualToEquipmentSlot(location.slot))) then
                return
            end
            if equipped and actualID == itemID then
                hasEquippedItem = true
            else
                local remembered = not link and GetRememberedBankLink(savedItems and savedItems[slot], itemID, packed, location)
                if remembered then link = remembered end
                local name = not link and Read(C_Item.GetItemNameByID(itemID))
                items[#items + 1] = { slot = slot, itemID = itemID, link = link, name = name, remembered = remembered }
            end
        end
    end
    return items, hasEquippedItem
end

local function AddDelta(tooltip, hoveredItem, link, offHandLink)
    if not C_TooltipComparison or not C_TooltipComparison.GetItemComparisonDelta then return end

    local offHand = offHandLink and { hyperlink = offHandLink }
    local lines = Read(C_TooltipComparison.GetItemComparisonDelta(hoveredItem, { hyperlink = link }, offHand, false))
    if type(lines) ~= "table" then return end

    local header = offHandLink and ITEM_DELTA_MULTIPLE_COMPARISON_DESCRIPTION or ITEM_DELTA_DESCRIPTION
    for _, line in ipairs(lines) do
        if type(Read(line)) == "string" then
            if header then
                tooltip:AddLine(" ")
                tooltip:AddLine(header, 1, 0.82, 0, true)
                header = nil
            end
            tooltip:AddLine(line, 1, 1, 1, true)
        end
    end
end

local function CollectCards(cards, set, items, showSlots, compareBothHands, skipDeltas)
    local paired = compareBothHands and #items == 2
    for index, item in ipairs(items) do
        local pairedLink = paired and index == 1 and items[2].link or nil
        cards[#cards + 1] = {
            setLabel = set.label, item = item, slotName = showSlots and slotNames[item.slot] or nil,
            compare = not skipDeltas and item.link ~= nil and (not paired or pairedLink ~= nil),
            pairedLink = pairedLink,
        }
    end
end

local comparisonTooltips = {}
local renderingSetLabels = {}
local hookedSources = {}
local currentComparison, pendingComparison, layoutDriver
local tooltipOutline, overflowBadge
local reconcileQueued = false
local tooltipGap = 8

local function CreateComparisonOutline()
    local outline = CreateFrame("Frame", nil, UIParent)
    outline:EnableMouse(false)

    local function AddEdge(first, last, horizontal)
        local edge = outline:CreateTexture(nil, "OVERLAY")
        edge:SetColorTexture(1, 0.82, 0.2, 1)
        edge:SetPoint(first, outline, first)
        edge:SetPoint(last, outline, last)
        if horizontal then edge:SetHeight(2)
        else edge:SetWidth(2) end
    end

    AddEdge("TOPLEFT", "TOPRIGHT", true)
    AddEdge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    AddEdge("TOPLEFT", "BOTTOMLEFT", false)
    AddEdge("TOPRIGHT", "BOTTOMRIGHT", false)
    return outline
end

local function UpdateComparisonOutline(source)
    if WF.db.compareHighlight == false then source = nil end
    if tooltipOutline and tooltipOutline.target == source then return end
    if not source then
        if tooltipOutline then
            tooltipOutline:Hide()
            tooltipOutline:ClearAllPoints()
            tooltipOutline.target = nil
        end
        return
    end

    tooltipOutline = tooltipOutline or CreateComparisonOutline()
    tooltipOutline:ClearAllPoints()
    tooltipOutline:SetAllPoints(source)
    tooltipOutline:SetFrameStrata(source:GetFrameStrata())
    tooltipOutline:SetFrameLevel(source:GetFrameLevel() + 1)
    tooltipOutline.target = source
    tooltipOutline:Show()
end

local function GetHoveredItemFrame(state)
    local owner = state.source == GameTooltip and state.owner
    if owner and owner ~= UIParent and owner ~= WorldFrame and not owner:IsForbidden()
        and owner:IsVisible() and Read(owner:IsMouseOver()) then
        return owner
    end
end

local function GetFrameBox(frame, rootScale)
    local left, bottom, width, height = frame:GetRect()
    if not Read(left) or not Read(bottom) or not Read(width) or not Read(height) then return end

    local scale = frame:GetEffectiveScale() / rootScale
    local top = (bottom + height) * scale
    local right = (left + width) * scale
    local header = frame.CompareHeader
    if header and header:IsShown() then
        top = top + header:GetHeight() * scale
        right = math.max(right, (left + header:GetWidth()) * scale)
    end
    return { left = left * scale, bottom = bottom * scale, right = right, top = top }
end

local function FindCardPosition(width, height, headerHeight, sourceBox, obstacles, viewWidth, viewHeight)
    local maxLeft = viewWidth - width - tooltipGap
    local minTop = height + tooltipGap
    local maxTop = viewHeight - tooltipGap
    if maxLeft < tooltipGap or minTop > maxTop then return end

    local best, bestScore
    local targetTop = sourceBox.top + headerHeight
    local sourceCenter = (sourceBox.left + sourceBox.right) / 2
    local function TryPosition(left, top)
        left = math.max(tooltipGap, math.min(maxLeft, left))
        top = math.max(minTop, math.min(maxTop, top))
        local right, bottom = left + width, top - height
        for _, box in ipairs(obstacles) do
            if left < box.right + tooltipGap and right > box.left - tooltipGap
                and bottom < box.top + tooltipGap and top > box.bottom - tooltipGap then
                return
            end
        end
        local score = math.abs(left + width / 2 - sourceCenter) + 2 * math.abs(top - targetTop)
        if not bestScore or score < bestScore then
            bestScore = score
            best = { left = left, right = right, bottom = bottom, top = top }
        end
    end

    for _, box in ipairs(obstacles) do
        TryPosition(box.right + tooltipGap, targetTop)
        TryPosition(box.left - tooltipGap - width, targetTop)
    end
    if best then return best end

    for _, box in ipairs(obstacles) do
        TryPosition(box.left, box.top + tooltipGap + height)
        TryPosition(box.left, box.bottom - tooltipGap)
        TryPosition(box.right - width, box.top + tooltipGap + height)
        TryPosition(box.right - width, box.bottom - tooltipGap)
    end
    return best
end

local function PositionComparisonCards(state, rootScale, sourceBox, obstacles, viewWidth, viewHeight)
    local hidden = 0
    for index = 1, #state.cards do
        local panel = comparisonTooltips[index]
        local scale = panel:GetEffectiveScale() / rootScale
        local width = math.max(panel:GetWidth(), panel.CompareHeader:GetWidth()) * scale
        local headerHeight = panel.CompareHeader:GetHeight() * scale
        local height = panel:GetHeight() * scale + headerHeight
        local box = FindCardPosition(width, height, headerHeight, sourceBox, obstacles, viewWidth, viewHeight)
        if box then
            panel:ClearAllPoints()
            panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", box.left / scale, (box.top - headerHeight) / scale)
            obstacles[#obstacles + 1] = box
        else
            hidden = hidden + 1
        end
        panel:SetAlpha(box and 1 or 0)
    end
    return hidden
end

local function HideOverflowBadge()
    if overflowBadge then overflowBadge:Hide() end
end

local function LayoutComparisonOverflow(state, rootScale, sourceBox, obstacles, viewWidth, viewHeight)
    local fixedObstacles = #obstacles
    local hidden = PositionComparisonCards(state, rootScale, sourceBox, obstacles, viewWidth, viewHeight)
    if hidden == 0 then return HideOverflowBadge() end

    if not overflowBadge then
        overflowBadge = CreateFrame("Frame", nil, UIParent, "TooltipBorderedFrameTemplate")
        overflowBadge:SetFrameStrata("TOOLTIP")
        overflowBadge:SetHeight(22)
        overflowBadge:EnableMouse(false)
        overflowBadge.label = overflowBadge:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        overflowBadge.label:SetPoint("CENTER")
    end

    local badge = overflowBadge
    local scale = badge:GetEffectiveScale() / rootScale
    -- Reserve enough space even if making room for the badge hides one more card.
    badge.label:SetText(hiddenComparisons:format(#state.cards))
    local width = (badge.label:GetStringWidth() + 16) * scale
    local height = badge:GetHeight() * scale
    local box = FindCardPosition(width, height, 0, sourceBox, obstacles, viewWidth, viewHeight)
    if not box then
        for index = #obstacles, fixedObstacles + 1, -1 do obstacles[index] = nil end
        box = FindCardPosition(width, height, 0, sourceBox, obstacles, viewWidth, viewHeight)
        if box then
            obstacles[#obstacles + 1] = box
            hidden = PositionComparisonCards(state, rootScale, sourceBox, obstacles, viewWidth, viewHeight)
        else
            local left = math.max(0, math.min(viewWidth - width, sourceBox.right - width))
            local top = sourceBox.top + tooltipGap + height
            if top > viewHeight then top = sourceBox.bottom - tooltipGap end
            box = { left = left, top = math.max(height, math.min(viewHeight, top)) }
        end
    end

    if hidden == 0 then return HideOverflowBadge() end
    badge.label:SetText(hiddenComparisons:format(hidden))
    badge:SetWidth(width / scale)
    badge:SetFrameLevel(state.source:GetFrameLevel() + 2)
    badge:ClearAllPoints()
    badge:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", box.left / scale, box.top / scale)
    badge:Show()
end

local function LayoutComparison(state)
    local owner = GetHoveredItemFrame(state)
    UpdateComparisonOutline(state.source)

    local rootScale = UIParent:GetEffectiveScale()
    local sourceBox = GetFrameBox(state.source, rootScale)
    if not sourceBox then
        state.layoutKey = nil
        for index = 1, #state.cards do comparisonTooltips[index]:SetAlpha(0) end
        HideOverflowBadge()
        return
    end

    local obstacles = { sourceBox }
    local itemBox = owner and GetFrameBox(owner, rootScale)
    if itemBox then obstacles[#obstacles + 1] = itemBox end
    for _, native in ipairs(state.source.shoppingTooltips or {}) do
        if native:IsShown() and Read(native:GetOwner()) == state.source then
            local box = GetFrameBox(native, rootScale)
            if box then obstacles[#obstacles + 1] = box end
        end
    end

    local viewWidth, viewHeight = UIParent:GetSize()
    local layout = { viewWidth, viewHeight }
    for _, box in ipairs(obstacles) do
        layout[#layout + 1] = table.concat({ box.left, box.right, box.bottom, box.top }, ":")
    end
    for index = 1, #state.cards do
        local panel = comparisonTooltips[index]
        layout[#layout + 1] = table.concat({ panel:GetWidth(), panel:GetHeight(), panel.CompareHeader:GetWidth() }, ":")
    end
    local key = table.concat(layout, "/")
    if key == state.layoutKey then return end
    state.layoutKey = key

    LayoutComparisonOverflow(state, rootScale, sourceBox, obstacles, viewWidth, viewHeight)
end

local function GetComparisonKey(state)
    local hovered = state.hovered
    local fields = { hovered.guid or hovered.hyperlink, hovered.overrideItemLevel or "" }
    for _, card in ipairs(state.cards) do
        local item = card.item
        fields[#fields + 1] = table.concat({ card.setLabel, card.slotName or "", item.itemID,
            item.link or "", item.name or "", card.pairedLink or "", card.compare and "delta" or "",
            item.remembered and "bank" or "" }, "\0")
    end
    return table.concat(fields, "\0")
end

local function SetComparisonTitle(header, title)
    local label = header.Label
    label:SetText(title)
    header:SetWidth(label:GetStringWidth() + 30)
end

local function RenderCard(state, card, index)
    local panel = comparisonTooltips[index]
    if not panel then
        panel = CreateFrame("GameTooltip", "WardrobeForeverComparisonTooltip" .. index, UIParent, "ShoppingTooltipTemplate")
        panel:SetFrameStrata("TOOLTIP")
        panel:EnableMouse(false)
        comparisonTooltips[index] = panel
    end

    panel:SetAlpha(0)
    panel:SetOwner(state.source, "ANCHOR_NONE")
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
    panel:ClearLines()

    local item = card.item
    renderingSetLabels[panel] = card.setLabel
    if item.link then
        panel:SetHyperlink(item.link)
    else
        panel:SetItemByID(item.itemID)
    end
    renderingSetLabels[panel] = nil
    if panel:NumLines() == 0 then
        panel:SetText(item.name or unavailable)
        state.awaitingItems[item.itemID] = true
        if not Compare.requestedItems[item.itemID] then
            Compare.requestedItems[item.itemID] = true
            C_Item.RequestLoadItemDataByID(item.itemID)
        end
    end
    if card.slotName then panel:AddLine(card.slotName, 0.8, 0.8, 0.8, true) end
    if item.remembered then panel:AddLine(bankRemembered, 0.8, 0.8, 0.8, true) end
    if not item.link then panel:AddLine(versionUnavailable, 0.8, 0.8, 0.8, true) end
    if card.compare then AddDelta(panel, state.hovered, item.link, card.pairedLink) end

    local header = panel.CompareHeader
    SetComparisonTitle(header, setTitle:format(card.setLabel))
    header:Show()
    panel:Show()
end

local function HideComparison()
    currentComparison = nil
    UpdateComparisonOutline()
    HideOverflowBadge()
    layoutDriver:Hide()
    for _, tooltip in ipairs(comparisonTooltips) do tooltip:Hide() end
end

local function MatchesSource(state)
    local source = state.source
    return WF.db.compareEnabled == true and not source:IsForbidden() and source:IsShown()
        and Read(source:GetOwner()) == state.owner and Read(source:GetPrimaryTooltipData()) == state.data
end

local function ReconcileComparison()
    reconcileQueued = false
    local nextState = pendingComparison
    pendingComparison = nil
    if not nextState or not MatchesSource(nextState) then
        if currentComparison and (currentComparison.cleared or not MatchesSource(currentComparison)) then HideComparison() end
        return
    end

    nextState.contentKey = GetComparisonKey(nextState)
    local previous = currentComparison
    currentComparison = nextState
    if previous and not previous.itemDataChanged and previous.source == nextState.source
        and previous.contentKey == nextState.contentKey then
        nextState.layoutKey = previous.layoutKey
        nextState.awaitingItems = previous.awaitingItems
    else
        nextState.itemDataChanged = nil
        nextState.layoutKey = nil
        nextState.awaitingItems = {}
        for index, card in ipairs(nextState.cards) do RenderCard(nextState, card, index) end
        for index = #nextState.cards + 1, #comparisonTooltips do comparisonTooltips[index]:Hide() end
    end
    LayoutComparison(nextState)
    layoutDriver:Show()
end

local function QueueReconcile()
    if reconcileQueued then return end
    reconcileQueued = true
    C_Timer.After(0, ReconcileComparison)
end

local function SourceCleared(source)
    if pendingComparison and pendingComparison.source == source then pendingComparison = nil end
    if currentComparison and currentComparison.source == source then
        -- Blizzard refreshes tooltips over bag items in place. Keep panels until the next build is known.
        currentComparison.cleared = true
        QueueReconcile()
    end
end

local function SourceHidden(source)
    if pendingComparison and pendingComparison.source == source then pendingComparison = nil end
    if currentComparison and currentComparison.source == source then HideComparison() end
end

local function OnItemDataLoaded(itemID, success)
    local state = currentComparison
    if not success or not Read(itemID) or not state or not state.awaitingItems[itemID] then return end

    state.itemDataChanged = true
    if not state.cleared and not pendingComparison then pendingComparison = state end
    QueueReconcile()
end

local function DecorateSetNames(names)
    local setIDs = Read(C_EquipmentSet.GetEquipmentSetIDs())
    if type(setIDs) ~= "table" then return end

    local sets = {}
    for _, id in ipairs(setIDs) do
        if type(Read(id)) == "number" then
            local name, icon = C_EquipmentSet.GetEquipmentSetInfo(id)
            name, icon = Read(name), Read(icon)
            if type(name) == "string" and name ~= "" then
                sets[#sets + 1] = { id = id, name = name, icon = icon }
            end
        end
    end

    local separator = (PLAYER_LIST_DELIMITER or ","):gsub("%s+$", "")
    local members, decorated = {}, {}
    local allIcons = true
    local start = 1
    while start <= #names do
        local match, after
        for _, set in ipairs(sets) do
            local name = set.name
            local stop = start + #name - 1
            if (not match or #name > #match.name) and names:sub(start, stop) == name
                and (stop == #names or names:sub(stop + 1, stop + #separator) == separator) then
                match, after = set, stop + 1
            end
        end
        if not match then return end

        members[match.id] = true
        local label = FormatSetName(match.name, match.icon)
        decorated[#decorated + 1] = label
        allIcons = allIcons and label ~= match.name
        if after > #names then break end
        start = names:find("%S", after + #separator)
        if not start then return end
        decorated[#decorated + 1] = names:sub(after, start - 1)
    end
    return members, table.concat(decorated), allIcons
end

local function GetEquipmentSetLine(line)
    if type(Read(line)) ~= "table" then return end
    local template, text = Read(EQUIPMENT_SETS), Read(line.leftText)
    if type(template) ~= "string" or type(text) ~= "string" then return end
    local first, last = template:find("%s", 1, true)
    if not first then return end
    local prefix, suffix = template:sub(1, first - 1), template:sub(last + 1)
    if #text > #prefix + #suffix and text:sub(1, #prefix) == prefix
        and text:sub(#text - #suffix + 1) == suffix then
        return text:sub(#prefix + 1, #text - #suffix), text, prefix, suffix
    end
end

local function AddEquipmentSetIcons(tooltip, data)
    local lines = Read(data.lines)
    if type(lines) ~= "table" then return end
    for _, line in ipairs(lines) do
        local names, text, prefix, suffix = GetEquipmentSetLine(line)
        if names then
            local members, decorated = DecorateSetNames(names)
            local index = Read(line.lineIndex)
            if decorated and decorated ~= names and type(index) == "number" and tooltip.GetLeftLine
                and index > 0 and index <= tooltip:NumLines() then
                local fontString = Read(tooltip:GetLeftLine(index))
                if fontString and not fontString:IsForbidden() and Read(fontString:GetText()) == text then
                    fontString:SetText(prefix .. decorated .. suffix)
                end
            end
            return members, decorated
        end
    end
end

local function AddComparison(tooltip, data, members)
    local db = WF.db
    if not db or db.compareEnabled ~= true or type(db.compareSets) ~= "table" or not next(db.compareSets) then
        SourceCleared(tooltip)
        return
    end
    local owner = Read(tooltip:GetOwner())
    if owner and owner.wardrobeSetPreview then return end
    if owner and owner.wardrobeSuppressComparison then
        SourceCleared(tooltip)
        return
    end
    if not hookedSources[tooltip] then
        tooltip:HookScript("OnHide", SourceHidden)
        tooltip:HookScript("OnTooltipCleared", SourceCleared)
        hookedSources[tooltip] = true
    end

    local guid = Read(data.guid)
    local guidLink = guid and Read(C_Item.GetItemLinkByGUID(guid))
    local link = guidLink or Read(data.hyperlink)
    if type(link) ~= "string" or link == "" then return end
    local _, _, _, equipLocation = C_Item.GetItemInfoInstant(link)
    equipLocation = Read(equipLocation)
    local slots = slotsByEquipLocation[equipLocation]
    if not slots then return end

    local hoveredItem = guidLink and { guid = guid } or { hyperlink = link }
    hoveredItem.overrideItemLevel = Read(data.overrideItemLevel)
    local hoveredLocation = guid and Read(C_Item.GetItemLocation(guid))
    local bankSnapshot = not WF.Bank:IsOpen() and db.compareBankItems
    local compareBothHands = equipLocation == "INVTYPE_2HWEAPON"
    local cards = {}
    for _, set in ipairs(GetSelectedSets(db.compareSets)) do
        if not members or not members[set.id] then
            local items, hasEquippedItem = GetSetItems(set.id, slots, bankSnapshot and bankSnapshot[set.id], hoveredLocation)
            if items then
                -- A two-handed weapon would replace both set pieces, including any hidden equipped one.
                CollectCards(cards, set, items, #slots > 1, compareBothHands, compareBothHands and hasEquippedItem)
            end
        end
    end
    if #cards == 0 then
        SourceCleared(tooltip)
        return
    end
    pendingComparison = { source = tooltip, data = data, owner = owner, hovered = hoveredItem, cards = cards }
    QueueReconcile()
end

local function AddNativeComparisonTitle(tooltip, setLabels)
    local header = tooltip.CompareHeader
    if not header or not header:IsShown() then return end
    local owner = Read(tooltip:GetOwner())
    local shopping = owner and Read(owner.shoppingTooltips)
    if type(shopping) ~= "table" or (Read(shopping[1]) ~= tooltip and Read(shopping[2]) ~= tooltip) then return end

    local title = Read(header.Label:GetText())
    if type(title) == "string" and (title == EQUIPPED or title == IF_EQUIPPED_TOGETHER) then
        SetComparisonTitle(header, title .. " · " .. setLabels)
        return true
    end
end

local function HideRedundantEquipmentSetLine(tooltip, line)
    if tooltip:IsForbidden() then return end
    local expected = renderingSetLabels[tooltip]
    local header = tooltip.CompareHeader
    if not expected and (not header or not header:IsShown()) then return end
    local names = GetEquipmentSetLine(line)
    if not names then return end

    local info = Read(tooltip:GetProcessingTooltipInfo())
    local data = info and Read(info.tooltipData)
    if type(data) ~= "table" or Read(data.type) ~= Enum.TooltipDataType.Item
        or Read(tooltip:GetPrimaryTooltipData()) ~= data then return end

    local _, setLabels, allIcons = DecorateSetNames(names)
    if not allIcons then return end
    if expected then return setLabels == expected end
    return AddNativeComparisonTitle(tooltip, setLabels)
end

local function OnItemTooltip(tooltip, data)
    if tooltip:IsForbidden() or type(Read(data)) ~= "table" or Read(tooltip:GetPrimaryTooltipData()) ~= data then return end
    local members, setLabels = AddEquipmentSetIcons(tooltip, data)
    if tooltip == GameTooltip or tooltip == ItemRefTooltip then
        AddComparison(tooltip, data, members)
    elseif setLabels then
        AddNativeComparisonTitle(tooltip, setLabels)
    end
end

function Compare:OnLogin()
    if type(WF.db.compareBankItems) ~= "table" then WF.db.compareBankItems = {} end
    if type(WF.db.compareSeenItems) ~= "table" then WF.db.compareSeenItems = {} end
    self.requestedItems = {}

    local function InvalidateSavedItems(id)
        id = Read(id)
        if type(id) == "number" then
            WF.db.compareBankItems[id] = nil
            WF.db.compareSeenItems[id] = nil
        end
    end
    hooksecurefunc(C_EquipmentSet, "SaveEquipmentSet", InvalidateSavedItems)
    hooksecurefunc(C_EquipmentSet, "DeleteEquipmentSet", InvalidateSavedItems)

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    events:SetScript("OnEvent", function(_, event, itemID, success)
        if event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
            OnItemDataLoaded(itemID, success)
        else
            QueueInventorySnapshot()
        end
    end)

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        layoutDriver = CreateFrame("Frame", nil, UIParent)
        layoutDriver:Hide()
        local elapsed = 0
        layoutDriver:SetScript("OnUpdate", function(_, seconds)
            elapsed = elapsed + seconds
            if elapsed < 0.05 then return end
            elapsed = 0
            local state = currentComparison
            if not state or state.cleared then return end
            if MatchesSource(state) then
                LayoutComparison(state)
            else
                HideComparison()
            end
        end)
        TooltipDataProcessor.AddLinePreCall(TooltipDataProcessor.AllTypes, HideRedundantEquipmentSetLine)
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
    end
end
