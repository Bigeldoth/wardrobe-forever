local _, WF = ...

local SetEditor = {}
WF.SetEditor = SetEditor

local L = WF.Localize

local function Read(value)
    if WF:IsReadable(value) then return value end
end

local ammoSlot = INVSLOT_AMMO or 0
local rangedSlot = INVSLOT_RANGED or 18
local lastSlot = INVSLOT_LAST_EQUIPPED or 19
local slotNames = {
    [ammoSlot] = AMMOSLOT, [1] = HEADSLOT, [2] = NECKSLOT, [3] = SHOULDERSLOT,
    [4] = SHIRTSLOT, [5] = CHESTSLOT, [6] = WAISTSLOT, [7] = LEGSSLOT,
    [8] = FEETSLOT, [9] = WRISTSLOT, [10] = HANDSSLOT, [15] = BACKSLOT,
    [11] = L("Bague 1", "Ring 1"), [12] = L("Bague 2", "Ring 2"),
    [13] = L("Bijou 1", "Trinket 1"), [14] = L("Bijou 2", "Trinket 2"),
    [16] = MAINHANDSLOT, [17] = SECONDARYHANDSLOT, [rangedSlot] = RANGEDSLOT, [19] = TABARDSLOT,
}

local function IsApplicableSlot(slot)
    if slot == ammoSlot then return C_PaperDollInfo.AmmoNeeded() end
    if slot == rangedSlot then return C_PaperDollInfo.IsRangedSlotShown() end
    return true
end

local function Label(frame, text, x, y, width, font)
    local label = frame:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function Button(frame, text, width, click)
    local button = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
    button:SetSize(width, 25)
    button:SetText(text)
    button:SetScript("OnClick", click)
    return button
end

local function HideTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function CreateSlotRow(frame, slot)
    local row = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    row.wardrobeSetPreview = true
    row:SetSize(23, 23)
    row:SetHitRectInsets(0, -180, 0, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(19, 19)
    row.icon:SetPoint("LEFT", row, "RIGHT", 2, 0)
    row.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    row.slotName = slotNames[slot] or L("Emplacement %d", "Slot %d"):format(slot)
    Label(row, row.slotName, 49, -5, 147)
    row:SetScript("OnClick", function()
        frame.failure = nil
        SetEditor:Refresh()
    end)
    row:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        if owner.link then GameTooltip:SetHyperlink(owner.link) else GameTooltip:SetText(owner.slotName) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", HideTooltip)
    row:SetScript("OnHide", HideTooltip)
    return row
end

local function GetName(frame)
    return frame.nameInput:GetText():match("^%s*(.-)%s*$")
end

local function CreationBlocked(name)
    if WF:IsInCombat() then return L("Création indisponible en combat.", "Sets cannot be created in combat.") end
    if Read(C_EquipmentSet.CanUseEquipmentSets()) ~= true then
        return L("Le jeu ne permet pas de créer un ensemble actuellement.", "The game does not allow set creation right now.")
    end
    if name ~= "" and Read(C_EquipmentSet.GetEquipmentSetID(name)) ~= nil then
        return L("Ce nom est déjà utilisé par un ensemble.", "A set already uses this name.")
    end
    local count = Read(C_EquipmentSet.GetNumEquipmentSets())
    if MAX_EQUIPMENT_SETS_PER_PLAYER and count and count >= MAX_EQUIPMENT_SETS_PER_PLAYER then
        return L("Vous avez atteint la limite d’ensembles Blizzard.", "You have reached Blizzard’s equipment set limit.")
    end
end

function SetEditor:Refresh()
    local frame = self.frame
    if not frame or not frame:IsVisible() then return end

    local visibleCount, selectedCount = 0, 0
    for slot = ammoSlot, lastSlot do
        local row = frame.rows[slot]
        local itemID = IsApplicableSlot(slot) and Read(GetInventoryItemID("player", slot))
        if itemID then
            local link = Read(GetInventoryItemLink("player", slot))
            if row.itemID ~= itemID or (row.link and link and row.link ~= link) then row:SetChecked(false) end
            row.itemID, row.link = itemID, link
            row.icon:SetTexture(Read(GetInventoryItemTexture("player", slot)) or 134400)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 20 + 213 * (visibleCount % 2), -150 - 24 * math.floor(visibleCount / 2))
            row:Show()
            visibleCount = visibleCount + 1
            if row:GetChecked() then selectedCount = selectedCount + 1 end
        else
            row:SetChecked(false)
            row.itemID, row.link = nil, nil
            row:Hide()
        end
    end

    local name = GetName(frame)
    local reason = CreationBlocked(name)
    if not reason and visibleCount == 0 then reason = L("Aucune pièce actuellement équipée.", "No items currently equipped.") end
    local selection = ""
    if selectedCount == 1 then
        selection = L("1 pièce sélectionnée", "1 item selected")
    elseif selectedCount > 1 then
        selection = L("%d pièces sélectionnées", "%d items selected"):format(selectedCount)
    end
    frame.status:SetText(frame.failure or reason or selection)
    frame.save:SetEnabled(not reason and not frame.pending and name ~= "" and selectedCount > 0)
end

local function SetIgnored(slot, ignored)
    if ignored then
        C_EquipmentSet.IgnoreSlotForSave(slot)
    else
        C_EquipmentSet.UnignoreSlotForSave(slot)
    end
end

local function CreateWithMask(name, icon, selected, previous)
    for slot, ignored in pairs(previous) do
        local ignoreForNewSet = not selected[slot]
        if ignored ~= ignoreForNewSet then SetIgnored(slot, ignoreForNewSet) end
    end
    C_EquipmentSet.CreateEquipmentSet(name, icon)
end

local function Save(frame)
    SetEditor:Refresh()
    if not frame:IsVisible() or not frame.save:IsEnabled() then return end

    local name = GetName(frame)
    local failed = L("Le jeu n’a pas confirmé la création de l’ensemble.", "The game did not confirm set creation.")
    local selected, previous, icon = {}, {}, nil
    for slot = ammoSlot, lastSlot do
        local row = frame.rows[slot]
        if IsApplicableSlot(slot) then
            local ignored = Read(C_EquipmentSet.IsSlotIgnoredForSave(slot))
            if type(ignored) ~= "boolean" then
                frame.failure = failed
                SetEditor:Refresh()
                return
            end
            previous[slot] = ignored
            if row:GetChecked() then
                selected[slot] = true
                icon = icon or Read(GetInventoryItemTexture("player", slot))
            end
        end
    end

    frame.pending = true
    local invoked = pcall(CreateWithMask, name, icon and tostring(icon), selected, previous)
    for slot, ignored in pairs(previous) do
        if Read(C_EquipmentSet.IsSlotIgnoredForSave(slot)) ~= ignored then SetIgnored(slot, ignored) end
    end

    local function ConfirmCreation()
        frame.pending = nil
        local id = Read(C_EquipmentSet.GetEquipmentSetID(name))
        if type(id) == "number" and WF:GetSet(id) then
            frame:Hide()
            WF:SetSelectedSet(id)
        else
            frame.failure = failed
            SetEditor:Refresh()
        end
    end

    if invoked and Read(C_EquipmentSet.GetEquipmentSetID(name)) == nil then
        SetEditor:Refresh()
        C_Timer.After(0, ConfirmCreation)
    else
        ConfirmCreation()
    end
end

local function Build(parent)
    local frame = CreateFrame("Frame", "WardrobeForeverSetEditor", parent, "PortraitFrameTemplate")
    frame:SetSize(460, 466)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetTitle(L("Créer un ensemble", "Create an equipment set"))
    frame:SetPortraitToAsset(WF.icon)
    frame:Hide()

    Label(frame, L("Nom de l’ensemble", "Set name"), 22, -58, 416, "GameFontNormal")
    local input = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    input:SetSize(405, 24)
    input:SetPoint("TOPLEFT", 28, -78)
    input:SetAutoFocus(false)
    input:SetMaxLetters(16)
    input:SetScript("OnTextChanged", function()
        frame.failure = nil
        SetEditor:Refresh()
    end)
    input:SetScript("OnEnterPressed", function() Save(frame) end)
    input:SetScript("OnEscapePressed", function() frame:Hide() end)
    frame.nameInput = input

    Label(frame, L("Cochez les pièces équipées à enregistrer. Les autres emplacements seront ignorés.",
        "Check the equipped pieces to save. All other slots will be ignored."), 22, -114, 416)
    frame.rows = {}
    for slot = ammoSlot, lastSlot do
        frame.rows[slot] = CreateSlotRow(frame, slot)
    end

    frame.status = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.status:SetPoint("BOTTOMLEFT", 22, 47)
    frame.status:SetWidth(416)
    frame.status:SetJustifyH("LEFT")
    local cancel = Button(frame, L("Annuler", "Cancel"), 100, function() frame:Hide() end)
    cancel:SetPoint("BOTTOMRIGHT", -147, 15)
    frame.save = Button(frame, L("Créer", "Create"), 117, function() Save(frame) end)
    frame.save:SetPoint("BOTTOMRIGHT", -22, 15)
    frame:SetScript("OnHide", function(owner)
        owner.nameInput:ClearFocus()
        if owner:IsShown() then owner:Hide() end
    end)
    return frame
end

function SetEditor:Open(parent)
    parent = parent or UIParent
    if not self.frame then self.frame = Build(parent) end
    local frame = self.frame
    if frame:IsVisible() then return end

    frame:SetParent(parent)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", parent, "CENTER")
    frame.failure = nil
    frame.nameInput:SetText("")
    for _, row in pairs(frame.rows) do row:SetChecked(false) end
    frame:Show()
    self:Refresh()
    frame.nameInput:SetFocus()
end
