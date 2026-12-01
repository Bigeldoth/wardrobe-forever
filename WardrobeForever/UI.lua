local _, WF = ...
local UI = {}
WF.UI = UI

local L = WF.Localize

local title = "Wardrobe Forever"
local windowWidth, windowHeight = 756, 542
local settingsWidth = 482
local setsTab, rulesTab = 1, 2
local tabs = {
    L("Ensembles", "Sets"),
    L("Règles", "Rules"),
    L("Options", "Options"),
}
local gearColumns = {
    {
        { 1, "HeadSlot", L("Tête", "Head") }, { 2, "NeckSlot", L("Cou", "Neck") },
        { 3, "ShoulderSlot", L("Épaules", "Shoulders") }, { 15, "BackSlot", L("Dos", "Back") },
        { 5, "ChestSlot", L("Torse", "Chest") }, { 4, "ShirtSlot", L("Chemise", "Shirt") },
        { 19, "TabardSlot", L("Tabard", "Tabard") }, { 9, "WristSlot", L("Poignets", "Wrists") },
        { 10, "HandsSlot", L("Mains", "Hands") }, { 6, "WaistSlot", L("Taille", "Waist") },
    },
    {
        { 7, "LegsSlot", L("Jambes", "Legs") }, { 8, "FeetSlot", L("Pieds", "Feet") },
        { 11, "Finger0Slot", L("Bague 1", "Ring 1") }, { 12, "Finger1Slot", L("Bague 2", "Ring 2") },
        { 13, "Trinket0Slot", L("Bijou 1", "Trinket 1") }, { 14, "Trinket1Slot", L("Bijou 2", "Trinket 2") },
        { 16, "MainHandSlot", L("Main droite", "Main hand") }, { 17, "SecondaryHandSlot", L("Main gauche", "Off hand") },
        { 18, "RangedSlot", L("À distance", "Ranged") }, { 0, "AmmoSlot", L("Munitions", "Ammo") },
    },
}
local gearStateText = {
    equipped = L("Porté", "Equipped"), bags = L("Dans les sacs", "In bags"), bank = L("En banque", "In bank"),
    remembered = L("Dernière lecture", "Last seen"), base = L("Version de base", "Base item"),
    missing = L("Données indisponibles", "Item data unavailable"), empty = L("Vide", "Empty"),
    ignored = L("Ignoré par cet ensemble", "Ignored by this set"),
}
local rulesPerPage = 4
local ruleSearchLimit = 8
local noRuleSearchResults = L("Aucune suggestion correspondante.", "No matching suggestions.")
local ruleTypes = {
    { id = "underwater", label = L("Sous l’eau", "Underwater") },
    { id = "swimming", label = L("En nageant", "Swimming") },
    { id = "zone", label = L("Zone", "Zone"), value = true, required = true, search = true },
    { id = "instance", label = L("Instance", "Instance"), value = true, search = true },
    { id = "mounted", label = L("Sur une monture", "Mounted") },
    { id = "pvp", label = L("Champ de bataille / arène", "Battleground / Arena") },
    { id = "stance", label = L("Posture ou forme", "Stance or form"), value = true, search = true },
    { id = "aura", label = L("Aura active", "Active aura"), value = true, required = true, search = true },
}
local ruleTypeByID = {}
for _, ruleType in ipairs(ruleTypes) do
    ruleTypeByID[ruleType.id] = ruleType
end

local function CanSearchRule(kind)
    return WF.RuleSearch ~= nil and ruleTypeByID[kind] and ruleTypeByID[kind].search == true
end

local function Label(parent, text, x, y, width, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function Button(parent, text, width, height, click)
    local button = CreateFrame("Button", nil, parent, "SharedButtonSmallTemplate")
    button:SetSize(width, height)
    button:SetText(text)
    button:SetScript("OnClick", click)
    return button
end

local function Checkbox(parent, text, y, width, click)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(25, 25)
    check:SetPoint("TOPLEFT", 15, y)
    check:SetHitRectInsets(0, -width - 2, 0, 0)
    check:SetScript("OnClick", click)
    Label(parent, text, 42, y - 5, width)
    return check
end

local function Dropdown(parent, width, x, y, generate)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dropdown:SetSize(width, 26)
    dropdown:SetPoint("TOPLEFT", x, y)
    dropdown:SetupMenu(generate)
    return dropdown
end

local function Tooltip(frame, heading, body)
    if frame.SetMotionScriptsWhileDisabled then
        frame:SetMotionScriptsWhileDisabled(true)
    end
    frame:HookScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        GameTooltip:SetText(heading)
        if body then
            GameTooltip:AddLine(body, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Divider(parent, y)
    local line = parent:CreateTexture(nil, "BORDER")
    line:SetAtlas("UI-Character-Info-ScrollLine")
    line:SetPoint("TOPLEFT", 14, y)
    line:SetPoint("TOPRIGHT", -14, y)
    line:SetHeight(2)
end

local function NativePane()
    return PaperDollFrame and PaperDollFrame.EquipmentManagerPane
end

local function SelectedSetID()
    return WF.db.selectedSet
end

local function FormatSetLabel(set)
    if type(set.icon) == "number" and set.icon > 0 then
        return ("|T%d:14:14:0:0|t %s"):format(set.icon, set.name)
    end
    return set.name
end

local function SelectPreviewSet(id)
    if not UI.ruleIndex and (not UI.draftSet or UI.draftSet == SelectedSetID()) then
        UI.draftSet = id
    end
    WF:SetSelectedSet(id)
end

local function SetMenu(menu, selected, select, allowNone)
    if allowNone then
        menu:CreateRadio(L("Aucun ensemble", "No set"), function() return selected() == nil end, function() select(nil) end)
    end
    local sets = WF:GetSets()
    for _, set in ipairs(sets) do
        menu:CreateRadio(set.name, function(id) return selected() == id end, select, set.id)
    end
    if #sets == 0 and not allowNone then
        menu:CreateTitle(L("Aucun ensemble enregistré", "No saved equipment sets"))
    end
    if #sets > 10 then
        menu:SetScrollMode(220)
    end
end

local function ComparisonSetMenu(_, menu)
    local sets = WF:GetSets()
    local selected = WF.db.compareSets
    for _, set in ipairs(sets) do
        menu:CreateCheckbox(set.name, function(id) return selected[id] == true end, function(id)
            if selected[id] then
                selected[id] = nil
            else
                selected[id] = true
            end
            UI:RefreshOptions()
        end, set.id)
    end
    if #sets == 0 then
        menu:CreateTitle(L("Aucun ensemble enregistré", "No saved equipment sets"))
    elseif #sets > 10 then
        menu:SetScrollMode(220)
    end
end

local function ShowEquipmentManager()
    if not CharacterFrame or not PaperDollSidebarTab2 or not ToggleCharacter then
        return
    end
    ToggleCharacter("PaperDollFrame", true)
    if CharacterFrame:IsRightPaneCollapsed() then
        CharacterFrame:SetRightPaneCollapsed(false)
    end
    local pane = NativePane()
    if pane and not pane:IsShown() then
        PaperDollSidebarTab2:Click()
    end
    UI.frame:Hide()
end

local function Transfer(id, direction)
    if id and WF.Bank then
        WF.Bank:Start(id, direction)
    end
end

local function TransferUnavailable(id)
    if id == nil then
        return L("Choisissez un ensemble à transférer.", "Choose a set to transfer.")
    elseif not WF.Bank or not WF.Bank:IsOpen() then
        return L("Ouvrez votre banque personnelle pour transférer cet ensemble.", "Open your personal bank to transfer this set.")
    elseif WF.Bank:IsBusy() then
        return L("Un transfert est en cours.", "A transfer is in progress.")
    elseif WF:IsInCombat() then
        return L("Le transfert est indisponible pendant le combat.", "Transfers are unavailable in combat.")
    end
end

local depositLabel = L("Déposer", "Deposit")
local withdrawLabel = L("Retirer", "Withdraw")

local function BuildBankTransferPanel(bankFrame)
    local tab = CreateFrame("Frame", nil, bankFrame, "LargeSideTabButtonTemplate")
    -- The first bank page starts 60 units below the top edge.
    tab:SetPoint("BOTTOMLEFT", bankFrame, "TOPRIGHT", 0, -58)
    tab:EnableMouse(true)
    tab.Icon:SetTexture(WF.icon)
    tab:SetFillToInterior(true)
    tab:SetChecked(false)
    tab.tooltipText = title
    tab:Hide()

    local panel = CreateFrame("Frame", nil, bankFrame, "TooltipBorderedFrameTemplate")
    panel.tab = tab
    panel:SetSize(224, 102)
    panel:SetPoint("TOPLEFT", tab, "TOPRIGHT", 6, 0)
    panel:SetClampedToScreen(true)
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel:Hide()

    Label(panel, title, 12, -12, 176, "GameFontNormal")
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButtonNoScripts")
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() panel:Hide() end)

    panel.setPicker = Dropdown(panel, 200, 12, -31, function(_, menu)
        SetMenu(menu, function() return panel.setID end, function(id)
            WF.db.bankTransferSet = id
            UI:RefreshBankTransferPanel()
        end)
    end)
    panel.deposit = Button(panel, depositLabel, 97, 24, function() Transfer(panel.setID, "deposit") end)
    panel.deposit:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -65)
    Tooltip(panel.deposit, L("Déposer les pièces de cet ensemble", "Deposit this set’s items"),
        L("Une confirmation s’affiche si une pièce doit être déséquipée.", "Unequipping an item requires confirmation."))
    panel.withdraw = Button(panel, withdrawLabel, 97, 24, function() Transfer(panel.setID, "withdraw") end)
    panel.withdraw:SetPoint("LEFT", panel.deposit, "RIGHT", 6, 0)
    Tooltip(panel.withdraw, L("Retirer les pièces de cet ensemble vers les sacs", "Withdraw this set’s items to your bags"))
    panel.depositReason = Label(panel, "", 12, -95, 97)
    panel.withdrawReason = Label(panel, "", 115, -95, 97)
    panel.feedback = Label(panel, "", 12, -95, 200)

    tab:SetCustomOnMouseUpHandler(function(owner, mouseButton, upInside)
        if mouseButton ~= "LeftButton" or not upInside then return end
        local tooltip = GetAppropriateTooltip()
        if tooltip:IsOwned(owner) then tooltip:Hide() end
        panel:SetShown(not panel:IsShown())
    end)
    panel:SetScript("OnShow", function()
        tab:SetChecked(true)
        UI:RefreshBankTransferPanel()
    end)
    panel:SetScript("OnHide", function() tab:SetChecked(false) end)
    bankFrame:HookScript("OnShow", function() UI:RefreshBankTransferPanel() end)
    bankFrame:HookScript("OnHide", function()
        panel:Hide()
        tab:Hide()
    end)
    hooksecurefunc(bankFrame, "SetTab", function() UI:RefreshBankTransferPanel() end)
    return panel
end

function UI:RefreshBankTransferPanel()
    local bankFrame = BankFrame
    if not WF.db or not bankFrame or not bankFrame.BankPanel or not bankFrame:IsVisible() then return end

    local panel = self.bankTransferPanel
    if not panel then
        panel = BuildBankTransferPanel(bankFrame)
        self.bankTransferPanel = panel
    end
    local bankType = bankFrame:GetActiveBankType()
    if not WF:IsReadable(bankType) or bankType ~= Enum.BankType.Character or not WF.Bank:IsOpen() then
        panel:Hide()
        panel.tab:Hide()
        return
    end
    panel.tab:Show()
    if not panel:IsShown() then return end

    local set = WF:GetSet(WF.db.bankTransferSet) or WF:GetSet(SelectedSetID()) or WF:GetSets()[1]
    panel.setID = set and set.id
    panel.setPicker:OverrideText(set and FormatSetLabel(set) or L("Aucun ensemble", "No set"))
    panel.setPicker:SetEnabled(not WF.Bank:IsBusy())
    local deposits, withdrawals, depositReason, withdrawReason = WF.Bank:GetTransferCounts(set)
    panel.deposit:SetText(deposits and ("%s (%d)"):format(depositLabel, deposits) or depositLabel)
    panel.withdraw:SetText(withdrawals and ("%s (%d)"):format(withdrawLabel, withdrawals) or withdrawLabel)
    panel.deposit:SetEnabled(depositReason == nil and deposits ~= nil and deposits > 0)
    panel.withdraw:SetEnabled(withdrawReason == nil and withdrawals ~= nil and withdrawals > 0)

    local sharedReason
    if depositReason == withdrawReason then
        if not WF.Bank:IsBusy() then sharedReason = depositReason end
        depositReason, withdrawReason = nil, nil
    end
    panel.depositReason:SetText(depositReason or "")
    panel.withdrawReason:SetText(withdrawReason or "")
    local reasonHeight = math.max(depositReason and panel.depositReason:GetStringHeight() or 0,
        withdrawReason and panel.withdrawReason:GetStringHeight() or 0)

    local feedback = WF.Bank:GetTransferFeedback()
    if sharedReason and feedback and sharedReason ~= feedback then
        feedback = sharedReason .. "\n" .. feedback
    end
    feedback = feedback or sharedReason
    local feedbackTop = 95 + reasonHeight
    if reasonHeight > 0 and feedback then feedbackTop = feedbackTop + 6 end
    panel.feedback:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -feedbackTop)
    panel.feedback:SetText(feedback or "")
    panel:SetHeight(feedbackTop + (feedback and panel.feedback:GetStringHeight() or 0) + 10)
end

local function ShowQuickMenu(owner)
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle(L("Équiper un ensemble", "Equip a set"))
        local sets = WF:GetSets()
        for _, set in ipairs(sets) do
            local choice = menu:CreateButton(set.name, function(id)
                WF:SetSelectedSet(id)
                WF:EquipSet(id, "manual")
            end, set.id)
            choice:SetEnabled(not set.equipped and not WF:IsInCombat())
        end
        if #sets == 0 then
            menu:CreateButton(L("Ouvrir le gestionnaire Blizzard", "Open Blizzard Equipment Manager"), ShowEquipmentManager)
        elseif #sets > 10 then
            menu:SetScrollMode(220)
        end
    end)
end

function UI:AttachNative()
    if self.native then
        return
    end
    local pane = NativePane()
    local host = CharacterFrame and CharacterFrame.RightPaneHost
    if not pane or not host then
        return
    end

    -- The native template assumes a Blizzard sidebar ID during OnLoad.
    local tab = CreateFrame("Button", "WardrobeForeverCharacterButton", host)
    tab:SetPoint("RIGHT", host, "TOPRIGHT", -6, -30)
    tab:SetFrameStrata("HIGH")
    tab:SetFrameLevel(host:GetFrameLevel() + 8)
    local icon = tab:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(WF.icon)
    icon:SetPoint("TOPLEFT", tab, "TOPLEFT", 4, -4)
    icon:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -4, 4)
    local border = tab:CreateTexture(nil, "BORDER")
    border:SetAtlas("UI-Character-Info-StatTab")
    border:SetAllPoints(tab)
    local highlight = tab:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAtlas("UI-Character-Info-StatTab-Selected")
    highlight:SetAllPoints(tab)
    highlight:SetAlpha(0.55)
    tab:SetHighlightTexture(highlight)

    local function RefreshTab()
        -- The native pet tab uses part of the end of the header when present.
        local size = PaperDollSidebarTab4 and PaperDollSidebarTab4:IsShown() and 26 or 36
        tab:SetSize(size, size)
        tab:SetShown(host:IsVisible() and PaperDollFrame:IsVisible())
    end
    host:HookScript("OnShow", RefreshTab)
    host:HookScript("OnHide", RefreshTab)
    PaperDollFrame:HookScript("OnShow", RefreshTab)
    PaperDollFrame:HookScript("OnHide", RefreshTab)
    if PaperDollSidebarTab4 then
        PaperDollSidebarTab4:HookScript("OnShow", RefreshTab)
        PaperDollSidebarTab4:HookScript("OnHide", RefreshTab)
    end

    tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tab:SetScript("OnClick", function(button, mouseButton)
        if mouseButton == "RightButton" then
            ShowQuickMenu(button)
        else
            UI.frame:ClearAllPoints()
            UI.frame:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", 4, 0)
            if not UI.frame:IsShown() then UI:SelectTab(setsTab) end
            local id = pane.selectedSetID
            UI:Toggle(WF:IsReadable(id) and id or nil)
        end
    end)
    Tooltip(tab, title, L("Clic gauche pour ouvrir Wardrobe. Clic droit pour équiper un ensemble.",
        "Left-click to open Wardrobe. Right-click to equip a set."))
    self.native = tab
    RefreshTab()
end

function UI:SelectRule(index)
    local rule = index and WF.db.rules[index]
    if index ~= nil and not rule then
        return
    end
    self.ruleIndex = index
    self.draftType = rule and rule.type or "underwater"
    self.draftSet = rule and rule.setID or SelectedSetID()
    self.frame.ruleSearchPopup:Hide()
    self.valueInput:ClearFocus()
    self.valueInput:SetText(rule and rule.value or "")
    self:Refresh()
end

local function RuleInputText()
    local popup = UI.frame.ruleSearchPopup
    local value = UI.valueInput:GetText()
    if popup and popup.completion and value == popup.completion.name then return popup.searchText end
    return value
end

function UI:SaveRule()
    local ruleType = ruleTypeByID[self.draftType]
    local value = RuleInputText():match("^%s*(.-)%s*$")
    if not ruleType or not WF:GetSet(self.draftSet) or (ruleType.required and value == "") then
        return
    end
    local rules = WF.db.rules
    local rule = self.ruleIndex and rules[self.ruleIndex]
    local entry = {
        type = self.draftType, setID = self.draftSet, value = ruleType.value and value or "",
        enabled = not rule or rule.enabled ~= false,
    }
    local index = self.ruleIndex or #rules + 1
    rules[index] = entry
    self.page = math.floor((index - 1) / rulesPerPage) + 1
    self:SelectRule(index)
    WF:Changed()
end

function UI:MoveRule(delta)
    local rules = WF.db.rules
    local index = self.ruleIndex
    local destination = index and index + delta
    if destination and rules[destination] then
        rules[index], rules[destination] = rules[destination], rules[index]
        self.ruleIndex = destination
        self.page = math.floor((destination - 1) / rulesPerPage) + 1
        WF:Changed()
    end
end

function UI:DeleteRule()
    local index = self.ruleIndex
    if index and WF.db.rules[index] then
        table.remove(WF.db.rules, index)
        self:SelectRule(nil)
        WF:Changed()
    end
end

local function CreateRuleRow(parent, offset)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(455, 25)
    row:SetPoint("TOPLEFT", 12, -136 - (offset - 1) * 25)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 28, 0)
    row.label = Label(row, "", 50, -6, 398, "GameFontHighlightSmall")
    row.label:SetMaxLines(1)
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(23, 23)
    row.check:SetPoint("LEFT", 3, 0)
    row.check:SetScript("OnClick", function(box)
        local rule = WF.db.rules[row.index]
        if rule then
            rule.enabled = box:GetChecked() == true
            WF:Changed()
        end
    end)
    row:SetScript("OnClick", function()
        UI:SelectRule(row.index)
    end)
    return row
end

local function DescribeRule(index, rule, set)
    local kind = ruleTypeByID[rule.type]
    local condition = kind and kind.label or rule.type
    if kind and kind.value and rule.value and rule.value ~= "" then
        local label = kind.search and WF.RuleSearch and WF.RuleSearch:GetLabel(rule.type, rule.value)
        condition = condition .. " · " .. (label or rule.value)
    end
    return ("%d. %s  →  %s"):format(index, condition, set and set.name or L("Ensemble supprimé", "Deleted set"))
end

local function RefreshRuleStatus(frame)
    local state = WF:GetAutomaticRuleStatus()
    local summary = state.matchUnknown and "" or L("Aucune règle correspondante.", "No matching rule.")
    if state.rule then
        local title = state.applied and L("Règle appliquée : %s", "Applied rule: %s")
            or L("Règle correspondante : %s", "Matching rule: %s")
        summary = title:format(DescribeRule(state.index, state.rule, state.set))
    end
    frame.matchingRule:SetText(summary)
    frame.ruleStatus:SetText(state.reason or "")
    for _, row in ipairs(frame.rows) do
        if state.index and row.index == state.index then
            if state.applied then
                row.label:SetTextColor(0.62, 0.89, 0.64)
            else
                row.label:SetTextColor(1, 0.82, 0.45)
            end
        else
            row.label:SetTextColor(1, 1, 1)
        end
    end
end

function UI:RefreshRules()
    local rules = WF.db.rules
    local frame = self.frame
    local pageCount = math.max(1, math.ceil(#rules / rulesPerPage))
    self.page = math.max(1, math.min(self.page or 1, pageCount))
    frame.noRules:SetShown(#rules == 0)
    frame.pageText:SetText(("%d / %d"):format(self.page, pageCount))
    frame.pageText:SetShown(pageCount > 1)
    frame.previous:SetShown(pageCount > 1)
    frame.next:SetShown(pageCount > 1)
    frame.previous:SetEnabled(self.page > 1)
    frame.next:SetEnabled(self.page < pageCount)

    for offset, row in ipairs(frame.rows) do
        local index = (self.page - 1) * rulesPerPage + offset
        local rule = rules[index]
        row:SetShown(rule ~= nil)
        if rule then
            local set = WF:GetSet(rule.setID)
            row.index = index
            row.icon:SetTexture(set and set.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.check:SetChecked(rule.enabled ~= false)
            row.label:SetText(DescribeRule(index, rule, set))
            if self.ruleIndex == index then
                row.background:SetColorTexture(0.70, 0.51, 0.19, 0.30)
            else
                row.background:SetColorTexture(0, 0, 0, index % 2 == 0 and 0.25 or 0.12)
            end
        end
    end
    RefreshRuleStatus(frame)

    local ruleType = ruleTypeByID[self.draftType]
    local draftSet = self.draftSet and WF:GetSet(self.draftSet)
    local value = RuleInputText():match("^%s*(.-)%s*$")
    self.valueInput:SetShown(ruleType and ruleType.value or false)
    frame.searchRule:SetShown(CanSearchRule(self.draftType) or false)
    local editing = self.ruleIndex and rules[self.ruleIndex] ~= nil
    frame.ruleEditorTitle:SetText(editing and L("Modifier la règle", "Edit rule") or L("Nouvelle règle", "New rule"))
    frame.saveRule:SetText(editing and L("Enregistrer", "Save rule") or L("Ajouter", "Add rule"))
    frame.cancelEdit:SetShown(editing == true)
    frame.saveRule:SetEnabled(ruleType ~= nil and draftSet ~= nil and (not ruleType.required or value ~= ""))
    frame.removeRule:SetEnabled(editing == true)
    frame.moveUp:SetEnabled(editing == true and self.ruleIndex > 1)
    frame.moveDown:SetEnabled(editing == true and self.ruleIndex < #rules)
    frame.kind:OverrideText(ruleType and ruleType.label or L("Condition", "Condition"))
    frame.ruleSet:OverrideText(draftSet and draftSet.name or L("Choisir un ensemble", "Choose a set"))

    if ruleType and ruleType.value then
        local hints = {
            zone = L("Zone, sous-zone ou ID de carte", "Zone, subzone or map ID"),
            instance = L("Nom, type, ID ou vide pour toutes", "Name, type, ID or blank for any"),
            stance = L("Numéro, ID de sort, 0 ou vide", "Number, spell ID, 0 or blank"),
            aura = L("Nom ou ID du sort de l’aura", "Aura name or spell ID"),
        }
        frame.valueHint:SetText(hints[self.draftType] or "")
        frame.valueHint:SetShown(value == "" and not self.valueInput:HasFocus())
    else
        frame.valueHint:Hide()
    end
end

function UI:OpenSpecMenu(menu)
    local specs = WF:GetSpecializations()
    for _, spec in ipairs(specs) do
        local text = spec.name
        if spec.active then
            text = text .. L(" (active)", " (active)")
        end
        menu:CreateRadio(text, function(id) return self.specID == id end, function(id)
            self.specID = id
            self:Refresh()
        end, tostring(spec.id))
    end
    if #specs == 0 then
        menu:CreateTitle(L("Aucune spécialisation disponible", "No specialization available"))
    end
end

function UI:RefreshSpecs()
    local choice, active
    for _, spec in ipairs(WF:GetSpecializations()) do
        if tostring(spec.id) == self.specID then
            choice = spec
        end
        if spec.active then
            active = spec
        end
    end
    choice = choice or active
    self.specID = choice and tostring(choice.id)
    local assigned = self.specID and WF.db.specs[self.specID]
    local set = assigned and WF:GetSet(assigned)
    self.frame.specialization:OverrideText(choice and choice.name or L("Spécialisation", "Specialization"))
    self.frame.specSet:OverrideText(set and set.name or L("Aucun ensemble", "No set"))
    self.frame.specSet:SetEnabled(choice ~= nil)
end

local function HideOwnedTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function ShowGearTooltip(row)
    local item = row.item
    if not item then return end

    GameTooltip:SetOwner(row, row.tooltipAnchor)
    GameTooltip:ClearLines()
    if item.link then
        GameTooltip:SetHyperlink(item.link)
    elseif item.itemID then
        GameTooltip:SetItemByID(item.itemID)
    end
    if GameTooltip:NumLines() == 0 then GameTooltip:SetText(item.name or row.slotName) end
    local detail = gearStateText[item.state]
    if item.state == "base" then
        detail = L("Version de base. Les enchantements de cet exemplaire sont inconnus.",
            "Base item. Enchantments on this copy are unknown.")
    end
    if detail then GameTooltip:AddLine(detail, 0.79, 0.79, 0.79, true) end
    GameTooltip:Show()
end

local function UpdateGearRow(row, item)
    local previous = row.item
    row.item = item
    row:SetShown(item ~= nil)
    if not item then return end

    local hasItem = item.itemID ~= nil
    local quality = hasItem and item.quality and ITEM_QUALITY_COLORS[item.quality]
    row.icon:SetTexture(item.icon or (hasItem and 134400) or row.emptyIcon)
    row.icon:SetAlpha(hasItem and 1 or 0.45)
    row.name:SetText(item.name or row.slotName)
    if quality then
        row.name:SetTextColor(quality.r, quality.g, quality.b)
        row.border:SetColorTexture(quality.r, quality.g, quality.b, 0.85)
    elseif hasItem then
        row.name:SetTextColor(0.94, 0.91, 0.83)
        row.border:SetColorTexture(0.43, 0.36, 0.26, 0.85)
    else
        row.name:SetTextColor(0.68, 0.65, 0.59)
        row.border:SetColorTexture(0.25, 0.22, 0.17, 0.8)
    end
    local detail = gearStateText[item.state]
    if hasItem and detail and item.name then detail = row.slotName .. " · " .. detail end
    row.detail:SetText(item.state ~= "ignored" and detail or "")
    if previous and GameTooltip:IsOwned(row)
        and (previous.link ~= item.link or previous.state ~= item.state or previous.name ~= item.name) then
        ShowGearTooltip(row)
    end
end

function UI:RefreshSets()
    local frame = self.frame
    local id = SelectedSetID()
    local sets = WF:GetSets()
    local set, equipped
    for _, candidate in ipairs(sets) do
        if candidate.id == id then set = candidate end
        if candidate.equipped and not equipped then equipped = candidate end
    end
    set = set or equipped or sets[1]
    if set and set.id ~= id then
        id = set.id
        WF.db.selectedSet = id
        if not self.ruleIndex and not self.draftSet then self.draftSet = id end
    end

    for index, row in ipairs(frame.setRows) do
        local choice = sets[index]
        row.set = choice
        row:SetShown(choice ~= nil)
        if choice then
            row.icon:SetTexture(choice.icon or 134400)
            row.name:SetText(choice.name)
            row.worn:SetShown(choice.equipped)
            row.name:SetWidth(choice.equipped and 94 or 123)
            row.selected:SetShown(set ~= nil and choice.id == id)
        end
    end
    frame.emptySets:SetShown(#sets == 0)
    frame.setTitle:SetText(set and set.name or L("Aucun ensemble sélectionné", "No set selected"))
    local preview = set and WF.Compare and WF.Compare:GetSetPreview(id)
    local count, itemIDs = 0, {}
    for _, row in ipairs(frame.gearRows) do
        local item = preview and preview[row.slot]
        if item and item.itemID then
            count = count + 1
            itemIDs[item.itemID] = true
        elseif row.slot == 0 and not C_PaperDollInfo.AmmoNeeded()
            or row.slot == 18 and not C_PaperDollInfo.IsRangedSlotShown() then
            item = nil
        end
        UpdateGearRow(row, item)
    end
    frame.previewItemIDs = itemIDs
    if preview then
        local pieces = count == 1 and L("1 pièce enregistrée", "1 saved item")
            or L("%d pièces enregistrées", "%d saved items"):format(count)
        if set.equipped then pieces = pieces .. " · " .. L("Ensemble porté", "Set equipped") end
        frame.setInfo:SetText(pieces)
    elseif set then
        frame.setInfo:SetText(L("Les données de cet ensemble sont momentanément indisponibles.",
            "This set’s data is temporarily unavailable."))
    else
        frame.setInfo:SetText(L("Créez un ensemble ou ouvrez le gestionnaire Blizzard.",
            "Create a set or open Blizzard’s Equipment Manager."))
    end

    local unavailable = TransferUnavailable(set and id)
    frame.newSet:SetEnabled(WF.SetEditor ~= nil)
    frame.equip:SetEnabled(set ~= nil and not set.equipped and not WF:IsInCombat())
    frame.deposit:SetEnabled(unavailable == nil)
    frame.withdraw:SetEnabled(unavailable == nil)
    frame.bankInfo:SetText(unavailable or L("Banque personnelle ouverte.", "Personal bank open."))
    if unavailable then
        frame.bankInfo:SetTextColor(0.73, 0.73, 0.73)
    else
        frame.bankInfo:SetTextColor(0.62, 0.89, 0.64)
    end
end

local function RefreshTooltipPreview(preview, count)
    local comparing = WF.db.compareEnabled == true
    local set
    if comparing and count > 0 then
        for _, candidate in ipairs(WF:GetSets()) do
            if WF.db.compareSets[candidate.id] == true then
                set = candidate
                break
            end
        end
    end

    if set and WF.db.compareHighlight ~= false then
        preview.hovered:SetBackdropBorderColor(1, 0.82, 0.2, 1)
    else
        preview.hovered:SetBackdropBorderColor(0.52, 0.46, 0.35, 1)
    end
    preview.comparison:SetShown(set ~= nil)
    preview.status:SetShown(set == nil)
    if set then
        preview.setTitle:SetText(L("Ensemble : %s", "Set: %s"):format(FormatSetLabel(set)))
    else
        preview.status:SetText(comparing and L("Choisis au moins un ensemble à comparer.", "Select at least one set to compare.")
            or L("Active la comparaison pour afficher les infobulles d’ensemble.", "Enable comparison to show set tooltips."))
    end

    preview.notes:ClearAllPoints()
    preview.notes:SetPoint("TOPLEFT", set and preview.comparison or preview.status, "BOTTOMLEFT", 0, -14)
end

function UI:RefreshOptions()
    local frame = self.frame
    frame.compareEnabled:SetChecked(WF.db.compareEnabled == true)
    frame.compareHighlight:SetChecked(WF.db.compareHighlight ~= false)
    frame.bankDepositEquipped:SetChecked(WF.db.bankDepositEquipped == true)
    frame.hideMinimapButton:SetChecked(WF.db.hideMinimapButton == true)
    local quick = WF.db.quick
    frame.quickBarShown:SetChecked(type(quick) == "table" and quick.shown == true)
    local count = 0
    for _, checked in pairs(WF.db.compareSets) do
        if checked == true then count = count + 1 end
    end
    if count == 0 then
        frame.compareCount:SetText(L("Aucun ensemble coché", "No sets selected"))
    elseif count == 1 then
        frame.compareCount:SetText(L("1 ensemble coché", "1 set selected"))
    else
        frame.compareCount:SetText(L("%d ensembles cochés", "%d sets selected"):format(count))
    end
    RefreshTooltipPreview(frame.tooltipPreview, count)
end

function UI:Refresh()
    if not WF.db then return end
    self:RefreshBankTransferPanel()
    if WF.SetEditor then WF.SetEditor:Refresh() end
    local frame = self.frame
    if not frame or not frame:IsShown() then return end

    if self.selectedTab == setsTab then
        self:RefreshSets()
    elseif self.selectedTab == rulesTab then
        frame.enabled:SetChecked(WF.db.enabled ~= false)
        self:RefreshSpecs()
        self:RefreshRules()
    else
        self:RefreshOptions()
    end
    frame.status:SetText(WF:GetStatus() or "")
end

function UI:SelectTab(index)
    if self.selectedTab == index then return end

    local frame = self.frame
    if self.selectedTab == rulesTab then
        frame.ruleSearchPopup:Hide()
        self.valueInput:ClearFocus()
    end
    self.selectedTab = index
    for page, content in ipairs(frame.wardrobePages) do
        content:SetShown(page == index)
    end
    PanelTemplates_SetTab(frame, index)
    self:Refresh()
end

local function BuildSets(frame, page)
    Label(page, L("Ensembles", "Sets"), 12, -8, 78, "GameFontNormal")
    frame.newSet = Button(page, L("Nouveau", "New"), 81, 23, function()
        if WF.SetEditor then WF.SetEditor:Open(page) end
    end)
    frame.newSet:SetPoint("TOPLEFT", 96, -3)
    frame.emptySets = Label(page, L("Aucun ensemble enregistré.", "No saved equipment sets."), 12, -49, 161, "GameFontDisableSmall")

    local railDivider = page:CreateTexture(nil, "BORDER")
    railDivider:SetColorTexture(0.7, 0.57, 0.34, 0.3)
    railDivider:SetPoint("TOPLEFT", 186, -2)
    railDivider:SetPoint("BOTTOMLEFT", 186, 6)
    railDivider:SetWidth(1)

    frame.setRows = {}
    for index = 1, MAX_EQUIPMENT_SETS_PER_PLAYER do
        local row = CreateFrame("Button", nil, page)
        row:SetSize(165, 28)
        row:SetPoint("TOPLEFT", 12, -39 - (index - 1) * 31)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.selected = row:CreateTexture(nil, "BACKGROUND")
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(0.72, 0.5, 0.18, 0.29)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 5, 0)
        row.name = Label(row, "", 32, -8, 123)
        row.name:SetMaxLines(1)
        row.worn = Label(row, L("Porté", "Worn"), 127, -8, 34, "GameFontHighlightSmall")
        row.worn:SetTextColor(0.62, 0.89, 0.64)
        row:SetScript("OnClick", function(owner)
            if owner.set then SelectPreviewSet(owner.set.id) end
        end)
        row:SetScript("OnEnter", function(owner)
            if not owner.set or not owner.name:IsTruncated() then return end
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(owner.set.name)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", HideOwnedTooltip)
        row:SetScript("OnHide", HideOwnedTooltip)
        frame.setRows[index] = row
    end

    frame.setTitle = Label(page, "", 196, -5, 329, "GameFontNormalLarge")
    frame.setTitle:SetMaxLines(1)
    frame.setInfo = Label(page, "", 196, -30, 519, "GameFontHighlightSmall")
    local native = Button(page, L("Gestionnaire Blizzard", "Blizzard Sets"), 165, 23, ShowEquipmentManager)
    native:SetPoint("TOPLEFT", 550, -3)

    frame.gearRows = {}
    for column, slots in ipairs(gearColumns) do
        for index, slot in ipairs(slots) do
            local row = CreateFrame("Button", nil, page)
            row:SetSize(251, 28)
            row:SetPoint("TOPLEFT", column == 1 and 196 or 464, -60 - (index - 1) * 31)
            row.slot, row.slotName = slot[1], slot[3]
            local _, emptyIcon = C_PaperDollInfo.GetInventorySlotInfo(slot[2])
            row.emptyIcon = emptyIcon or 134400
            row.wardrobeSetPreview = true
            row.tooltipAnchor = column == 1 and "ANCHOR_LEFT" or "ANCHOR_RIGHT"

            local background = row:CreateTexture(nil, "BACKGROUND")
            background:SetAllPoints()
            background:SetColorTexture(0.08, 0.07, 0.05, 0.52)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.border = row:CreateTexture(nil, "BORDER")
            row.border:SetSize(25, 25)
            row.border:SetPoint("LEFT", 3, 0)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(23, 23)
            row.icon:SetPoint("CENTER", row.border, "CENTER")
            row.name = Label(row, "", 35, -3, 209, "GameFontHighlightSmall")
            row.name:SetMaxLines(1)
            row.detail = Label(row, "", 35, -16, 209, "GameFontDisableSmall")
            row.detail:SetMaxLines(1)
            row:SetScript("OnEnter", ShowGearTooltip)
            row:SetScript("OnLeave", HideOwnedTooltip)
            row:SetScript("OnHide", HideOwnedTooltip)
            frame.gearRows[#frame.gearRows + 1] = row
        end
    end

    frame.equip = Button(page, L("Équiper", "Equip"), 106, 26, function() WF:EquipSet(SelectedSetID(), "manual") end)
    frame.equip:SetPoint("TOPLEFT", 196, -390)
    frame.deposit = Button(page, L("Déposer en banque", "Deposit in bank"), 192, 26, function()
        Transfer(SelectedSetID(), "deposit")
    end)
    frame.deposit:SetPoint("TOPLEFT", 310, -390)
    frame.withdraw = Button(page, L("Retirer vers les sacs", "Withdraw to bags"), 205, 26, function()
        Transfer(SelectedSetID(), "withdraw")
    end)
    frame.withdraw:SetPoint("TOPLEFT", 510, -390)
    frame.bankInfo = Label(page, "", 196, -423, 519)
end

local function ApplyRuleSearchResult(popup, result)
    if not result then return end
    popup:Hide()
    UI.valueInput:SetText(result.value)
    UI.valueInput:ClearFocus()
end

local function UpdateRuleSearch(popup, complete)
    local results, restriction = WF.RuleSearch:GetResults(UI.draftType, popup.searchText)
    local count = math.min(#results, ruleSearchLimit)
    popup.count = count
    popup.empty:SetShown(count == 0)
    if count == 0 then
        popup.empty:SetText(restriction or noRuleSearchResults)
        popup:SetHeight(math.max(52, 36 + popup.empty:GetStringHeight()))
    else
        popup:SetHeight(31 + count * 23)
    end
    for index, row in ipairs(popup.rows) do
        local result = results[index]
        row.result = result
        row:SetShown(result ~= nil)
        row:SetEnabled(result ~= nil)
        if result then
            row.icon:SetTexture(result.icon)
            row.icon:SetShown(result.icon ~= nil)
            row.label:SetText(result.label)
        end
    end

    local result = results[1]
    local query = popup.query
    if complete and result and result.completionStart
        and query:HasFocus() and not query:IsInIMECompositionMode()
        and query:GetText() == popup.searchText and query:GetCursorPosition() == #popup.searchText then
        popup.completion = result
        query:SetText(result.name)
        query:HighlightText(result.completionStart, #result.name)
        query:SetCursorPosition(result.completionStart)
    end
end

local function CancelRuleSearchTimer(popup)
    if not popup.timer then return end
    popup.timer:Cancel()
    popup.timer = nil
end

local function DiscardRuleCompletion(popup)
    local suggestion = popup.completion
    popup.completion = nil
    if suggestion and popup.query:GetText() == suggestion.name then
        popup.query:SetText(popup.searchText)
        popup.query:ClearHighlightText()
        popup.query:SetCursorPosition(#popup.searchText)
    end
end

local function OpenRuleSearch(popup)
    popup.searchText = RuleInputText()
    UpdateRuleSearch(popup)
    popup:Show()
end

local function BuildRuleSearch(page, input)
    local popup = CreateFrame("Frame", nil, page, "TooltipBorderedFrameTemplate")
    popup:SetPoint("BOTTOMLEFT", input, "TOPLEFT", 0, 7)
    popup:SetSize(345, 52)
    popup:SetFrameLevel(page:GetFrameLevel() + 10)
    popup:SetClampedToScreen(true)
    popup:SetBackdropColor(0.08, 0.07, 0.06, 0.98)
    popup:EnableMouse(true)
    popup:Hide()

    local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 1, 1)
    close:SetScript("OnClick", function() popup:Hide() end)
    Label(popup, L("Nom ou identifiant", "Name or ID"), 11, -11, 151, "GameFontNormalSmall")
    local hint = Label(popup, L("Tabulation pour compléter", "Tab to complete"), 166, -11, 148, "GameFontDisableSmall")
    hint:SetJustifyH("RIGHT")
    popup.query = input
    input:SetScript("OnEditFocusGained", function()
        UI.frame.valueHint:Hide()
        if CanSearchRule(UI.draftType) and not popup:IsShown() then OpenRuleSearch(popup) end
    end)
    input:SetScript("OnEditFocusLost", function()
        DiscardRuleCompletion(popup)
        popup.deletionKey = nil
        UI:RefreshRules()
    end)
    input:SetScript("OnTextChanged", function(box, userInput)
        if not userInput or not CanSearchRule(UI.draftType) then
            UI:RefreshRules()
            return
        end
        local suggested = popup.completion
        popup.searchText = box:GetText()
        popup.completion = nil
        UI:RefreshRules()
        if not popup:IsShown() then popup:Show() end
        CancelRuleSearchTimer(popup)
        for _, row in ipairs(popup.rows) do row:SetEnabled(false) end
        local removedSuggestion = suggested and popup.searchText == suggested.name:sub(1, suggested.completionStart)
        local complete = not popup.deletionKey and not removedSuggestion
        popup.timer = C_Timer.NewTimer(0.15, function()
            popup.timer = nil
            UpdateRuleSearch(popup, complete)
        end)
    end)
    input:SetScript("OnKeyDown", function(_, key)
        if key == "BACKSPACE" or key == "DELETE" then popup.deletionKey = key end
    end)
    input:SetScript("OnKeyUp", function(_, key)
        if popup.deletionKey == key then popup.deletionKey = nil end
    end)
    input:SetScript("OnTabPressed", function(box)
        if not popup:IsShown() or box:IsInIMECompositionMode()
            or not popup.searchText:find("%S") or tonumber(popup.searchText) then return end
        if popup.timer then
            CancelRuleSearchTimer(popup)
            UpdateRuleSearch(popup)
        end
        local result = popup.completion or popup.rows[1].result
        if not result then return end
        popup.searchText, popup.completion = result.name, nil
        box:SetText(result.name)
        box:ClearHighlightText()
        box:SetCursorPosition(#result.name)
        UpdateRuleSearch(popup)
    end)
    input:SetScript("OnEscapePressed", function(box)
        if popup:IsShown() then popup:Hide() else box:ClearFocus() end
    end)
    input:SetScript("OnEnterPressed", function(box)
        if box:IsInIMECompositionMode() then return end
        if not popup:IsShown() or not popup.searchText:find("%S") then
            UI:SaveRule()
            return
        end
        CancelRuleSearchTimer(popup)
        UpdateRuleSearch(popup)
        local result = popup.rows[1].result
        if not result then
            UI:SaveRule()
            return
        end
        local id = tonumber(popup.searchText)
        local exactID = id and id == tonumber(result.value)
        if result.ambiguousName and not exactID then return end
        if popup.count > 1 and not exactID then
            local suggested = popup.completion
            if popup.searchText ~= result.name and (not suggested or result.value ~= suggested.value) then return end
        end
        ApplyRuleSearchResult(popup, result)
    end)
    popup:SetScript("OnHide", function()
        CancelRuleSearchTimer(popup)
        DiscardRuleCompletion(popup)
        popup.deletionKey = nil
    end)

    popup.empty = Label(popup, noRuleSearchResults, 13, -28, 316, "GameFontDisableSmall")
    popup.rows = {}
    for index = 1, ruleSearchLimit do
        local row = CreateFrame("Button", nil, popup)
        row:SetSize(325, 22)
        row:SetPoint("TOPLEFT", 10, -22 - (index - 1) * 23)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 3, 0)
        row.label = Label(row, "", 24, -4, 296, "GameFontHighlightSmall")
        row.label:SetMaxLines(1)
        row:SetScript("OnClick", function() ApplyRuleSearchResult(popup, row.result) end)
        row:SetScript("OnEnter", function(owner)
            if not owner.result or not owner.label:IsTruncated() then return end
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(owner.result.label)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", HideOwnedTooltip)
        row:SetScript("OnHide", HideOwnedTooltip)
        popup.rows[index] = row
    end
    return popup
end

local function BuildRules(frame, page)
    frame.enabled = Checkbox(page, L("Activer les changements automatiques", "Enable automatic equipment switching"),
        -2, 410, function(box)
            WF.db.enabled = box:GetChecked() == true
            WF:Changed()
        end)

    Label(page, L("Ensemble par spécialisation", "Set by specialization"), 12, -38, 445, "GameFontNormal")
    frame.specialization = Dropdown(page, 206, 11, -58, function(_, menu) UI:OpenSpecMenu(menu) end)
    frame.specSet = Dropdown(page, 227, 231, -58, function(_, menu)
        if not UI.specID then return end
        local specID = UI.specID
        SetMenu(menu, function() return WF.db.specs[specID] end, function(setID)
            WF.db.specs[specID] = setID
            WF:Changed()
        end, true)
    end)
    Divider(page, -96)

    Label(page, L("Règles par priorité", "Rules by priority"), 12, -111, 445, "GameFontNormal")
    frame.noRules = Label(page, L("Aucune règle. Choisissez une condition et un ensemble ci-dessous.",
        "No rules. Choose a condition and a set below."), 16, -142, 428, "GameFontDisableSmall")
    frame.rows = {}
    for offset = 1, rulesPerPage do
        frame.rows[offset] = CreateRuleRow(page, offset)
    end
    frame.previous = Button(page, "<", 26, 23, function()
        UI.page = UI.page - 1
        UI:RefreshRules()
    end)
    frame.previous:SetPoint("TOPLEFT", 12, -243)
    frame.pageText = Label(page, "", 39, -249, 47)
    frame.pageText:SetJustifyH("CENTER")
    frame.next = Button(page, ">", 26, 23, function()
        UI.page = UI.page + 1
        UI:RefreshRules()
    end)
    frame.next:SetPoint("TOPLEFT", 86, -243)
    frame.moveUp = Button(page, L("Monter", "Move up"), 78, 23, function() UI:MoveRule(-1) end)
    frame.moveUp:SetPoint("TOPLEFT", 184, -243)
    frame.moveDown = Button(page, L("Descendre", "Move down"), 90, 23, function() UI:MoveRule(1) end)
    frame.moveDown:SetPoint("TOPLEFT", 270, -243)
    frame.removeRule = Button(page, L("Supprimer", "Delete"), 89, 23, function() UI:DeleteRule() end)
    frame.removeRule:SetPoint("TOPLEFT", 368, -243)
    Divider(page, -278)

    frame.ruleEditorTitle = Label(page, "", 12, -290, 345, "GameFontNormal")
    frame.kind = Dropdown(page, 206, 11, -310, function(_, menu)
        for _, kind in ipairs(ruleTypes) do
            menu:CreateRadio(kind.label, function(id) return UI.draftType == id end, function(id)
                if UI.draftType ~= id then
                    frame.ruleSearchPopup:Hide()
                    UI.draftType = id
                    UI.valueInput:SetText("")
                    UI:RefreshRules()
                end
            end, kind.id)
        end
    end)
    frame.ruleSet = Dropdown(page, 227, 231, -310, function(_, menu)
        SetMenu(menu, function() return UI.draftSet end, function(id)
            UI.draftSet = id
            UI:RefreshRules()
        end)
    end)
    local input = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    UI.valueInput = input
    input:SetSize(218, 24)
    input:SetPoint("TOPLEFT", 16, -346)
    input:SetAutoFocus(false)
    input:SetMaxLetters(90)
    frame.valueHint = Label(page, "", 19, -352, 210, "GameFontDisableSmall")
    local popup = BuildRuleSearch(page, input)
    frame.ruleSearchPopup = popup
    frame.searchRule = Button(page, L("Rechercher", "Search"), 96, 24, function()
        if popup:IsShown() then
            popup:Hide()
            return
        end
        OpenRuleSearch(popup)
        input:SetFocus()
        input:HighlightText()
    end)
    frame.searchRule:SetPoint("TOPLEFT", 244, -346)
    frame.cancelEdit = Button(page, L("Nouvelle", "New rule"), 91, 24, function() UI:SelectRule(nil) end)
    frame.cancelEdit:SetPoint("TOPLEFT", 366, -285)
    frame.saveRule = Button(page, L("Ajouter", "Add rule"), 108, 24, function() UI:SaveRule() end)
    frame.saveRule:SetPoint("TOPLEFT", 349, -346)

    Divider(page, -382)
    frame.matchingRule = Label(page, "", 12, -392, 445, "GameFontNormalSmall")
    frame.matchingRule:SetMaxLines(1)
    frame.ruleStatus = Label(page, "", 12, -411, 445, "GameFontHighlightSmall")
    frame.ruleStatus:SetMaxLines(2)
    local elapsed = 0
    page:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < 0.5 then return end
        elapsed = 0
        RefreshRuleStatus(frame)
    end)
end

local function BuildPreviewCard(parent, width, name, stamina)
    local card = CreateFrame("Frame", nil, parent, "TooltipBorderedFrameTemplate")
    card:SetSize(width, 65)
    card:SetBackdropColor(0.07, 0.07, 0.13, 0.98)
    local itemName = Label(card, name, 9, -9, width - 18, "GameFontHighlight")
    itemName:SetTextColor(0.34, 0.69, 1)
    Label(card, L("Torse", "Chest"), 9, -28, width - 18)
    if ITEM_MOD_STAMINA_SHORT then
        Label(card, ("+%d %s"):format(stamina, ITEM_MOD_STAMINA_SHORT), 9, -46, width - 18)
    end
    return card
end

local function BuildTooltipPreview(frame, container)
    local width = 218
    local preview = CreateFrame("Frame", nil, container)
    frame.tooltipPreview = preview
    preview:SetWidth(width)
    preview:SetPoint("TOPLEFT", container, "TOPLEFT", settingsWidth + 12, 0)
    preview:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", settingsWidth + 12, 0)
    Label(preview, L("Aperçu des infobulles", "Tooltip preview"), 0, -8, width, "GameFontNormal")

    preview.hovered = BuildPreviewCard(preview, width, L("Objet survolé", "Hovered item"), 18)
    preview.hovered:SetPoint("TOPLEFT", preview, "TOPLEFT", 0, -36)

    preview.comparison = BuildPreviewCard(preview, width, L("Pièce de l’ensemble", "Set item"), 12)
    preview.comparison:SetPoint("TOPLEFT", preview.hovered, "BOTTOMLEFT", 0, -41)
    if ITEM_MOD_STAMINA_SHORT then
        preview.comparison:SetHeight(83)
        local delta = L("Écart : +%d %s", "Difference: +%d %s"):format(6, ITEM_MOD_STAMINA_SHORT)
        local statDifference = Label(preview.comparison, delta, 9, -64, width - 18)
        statDifference:SetTextColor(0.32, 0.94, 0.47)
    end
    local header = CreateFrame("Frame", nil, preview.comparison)
    header:SetSize(width, 22)
    header:SetPoint("BOTTOMLEFT", preview.comparison, "TOPLEFT", 0, -1)
    local headerArt = header:CreateTexture(nil, "BACKGROUND")
    headerArt:SetAtlas("tooltip-compare-label")
    headerArt:SetAllPoints()
    preview.setTitle = Label(header, "", 9, -4, width - 18, "GameFontNormalSmall")
    preview.setTitle:SetMaxLines(1)

    preview.status = Label(preview, "", 0, -118, width, "GameFontHighlightSmall")
    preview.notes = CreateFrame("Frame", nil, preview)
    preview.notes:SetSize(width, 1)
    local notes = {
        L("Le cadre doré distingue l’infobulle principale quand la surbrillance est activée.",
            "A gold border marks the main tooltip when highlighting is enabled."),
        L("Les titres de comparaison affichent le nom et l’icône du set.", "Comparison headers show the set name and icon."),
        L("Les lignes d’ensembles en double sont masquées.", "Redundant equipment set lines are hidden."),
        L("La comparaison exclut les sets qui contiennent déjà l’objet.", "Comparison skips sets that already contain the item."),
    }
    local previous
    for _, note in ipairs(notes) do
        local label = Label(preview.notes, "• " .. note, 0, 0, width, "GameFontHighlightSmall")
        label:SetTextColor(0.77, 0.75, 0.69)
        if previous then
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -8)
        end
        previous = label
    end
end

local function BuildOptions(frame, container)
    BuildTooltipPreview(frame, container)
    local page = CreateFrame("Frame", nil, container)
    page:SetWidth(settingsWidth)
    page:SetPoint("TOPLEFT", container, "TOPLEFT")
    page:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT")
    Label(page, L("Infobulles", "Tooltips"), 12, -8, 445, "GameFontNormal")
    frame.compareEnabled = Checkbox(page, L("Comparer les objets aux ensembles", "Compare items with sets"),
        -27, 410, function(box)
            WF.db.compareEnabled = box:GetChecked() == true
            UI:RefreshOptions()
        end)
    frame.compareHighlight = Checkbox(page, L("Surligner l’infobulle de l’objet survolé", "Highlight the hovered item tooltip"),
        -57, 410, function(box)
            WF.db.compareHighlight = box:GetChecked() == true
            UI:RefreshOptions()
        end)
    frame.compareSets = Dropdown(page, 234, 11, -92, ComparisonSetMenu)
    frame.compareSets:OverrideText(L("Ensembles à comparer", "Sets to compare"))
    frame.compareCount = Label(page, "", 257, -99, 200, "GameFontDisableSmall")
    Label(page, L("Ouvrez la banque personnelle pour actualiser les pièces mémorisées.",
        "Open your personal bank to update remembered set items."), 12, -129, 445, "GameFontDisableSmall")
    Divider(page, -154)

    Label(page, L("Banque", "Bank"), 12, -169, 445, "GameFontNormal")
    frame.bankDepositEquipped = Checkbox(page,
        L("Autoriser le dépôt des pièces portées", "Allow depositing equipped items"),
        -187, 410, function(box)
            WF.db.bankDepositEquipped = box:GetChecked() == true
            UI:RefreshBankTransferPanel()
        end)
    Label(page, L("Une confirmation reste nécessaire pour déséquiper une pièce.",
        "Unequipping an item still requires confirmation."), 12, -222, 445, "GameFontDisableSmall")
    Divider(page, -247)

    Label(page, L("Minicarte", "Minimap"), 12, -262, 445, "GameFontNormal")
    frame.hideMinimapButton = Checkbox(page, L("Masquer le bouton de la minicarte", "Hide minimap button"),
        -280, 410, function(box)
            WF.db.hideMinimapButton = box:GetChecked() == true
            if WF.Minimap then WF.Minimap:Refresh() end
        end)
    Label(page, L("Faites glisser le bouton le long du bord de la minicarte.",
        "Drag the button along the edge of the minimap."), 12, -315, 445, "GameFontDisableSmall")
    Divider(page, -341)

    Label(page, L("Barre d’équipement", "Equipment bar"), 12, -356, 445, "GameFontNormal")
    frame.quickBarShown = Checkbox(page, L("Afficher la barre d’équipement", "Show equipment bar"),
        -375, 410, function(box)
            WF.Quick:SetShown(box:GetChecked())
        end)
    if WF.Guide then
        local guide = Button(page, L("Ouvrir le guide de démarrage", "Open the quick-start guide"), 235, 24, function()
            WF.Guide:Show()
        end)
        guide:SetPoint("TOPLEFT", 12, -414)
    end
end

function UI:Build()
    if self.frame then return end

    local frame = CreateFrame("Frame", "WardrobeForeverFrame", UIParent, "PortraitFrameTemplate")
    self.frame = frame
    self.page = 1
    self.draftType = "underwater"
    frame:SetSize(windowWidth, windowHeight)
    frame:SetPoint("TOP", UIParent, "CENTER", 0, 220)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetTitle(title)
    frame:SetPortraitToAsset(WF.icon)
    frame:Hide()
    tinsert(UISpecialFrames, frame:GetName())

    frame.Tabs = {}
    frame.minTabWidth = 128
    frame.wardrobePages = {}
    local builders = { BuildSets, BuildRules, BuildOptions }
    for index, label in ipairs(tabs) do
        local tab = CreateFrame("Button", nil, frame, "PanelTopTabButtonTemplate")
        frame.Tabs[index] = tab
        tab:SetID(index)
        tab:SetText(label)
        tab:SetScript("OnClick", function(button) UI:SelectTab(button:GetID()) end)
        if index == 1 then tab:SetPoint("TOPLEFT", 68, -34) end

        local page = CreateFrame("Frame", nil, frame)
        local sideInset = index == rulesTab and (windowWidth - settingsWidth) / 2 or 14
        page:SetPoint("TOPLEFT", sideInset, -76)
        page:SetPoint("BOTTOMRIGHT", -sideInset, 28)
        frame.wardrobePages[index] = page
        builders[index](frame, page)
    end
    PanelTemplates_SetNumTabs(frame, #tabs)
    Divider(frame, -67)

    frame.status = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    frame.status:SetPoint("BOTTOMLEFT", 26, 13)
    frame.status:SetPoint("BOTTOMRIGHT", -26, 13)
    frame.status:SetJustifyH("LEFT")
    frame.status:SetMaxLines(1)
    frame:SetScript("OnHide", function()
        frame.ruleSearchPopup:Hide()
        self.valueInput:ClearFocus()
    end)
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    frame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    frame:SetScript("OnEvent", function(_, _, itemID, success)
        if not success or not frame:IsShown() or self.selectedTab ~= setsTab or frame.refreshItemInfoQueued then return end
        if not WF:IsReadable(itemID) or not frame.previewItemIDs or not frame.previewItemIDs[itemID] then return end
        frame.refreshItemInfoQueued = true
        C_Timer.After(0, function()
            frame.refreshItemInfoQueued = nil
            if frame:IsShown() and self.selectedTab == setsTab then self:RefreshSets() end
        end)
    end)
    self:SelectTab(setsTab)
end

function UI:OnLogin()
    self:Build()
    self:AttachNative()
    if not self.native and EventUtil and EventUtil.ContinueOnAddOnLoaded then
        EventUtil.ContinueOnAddOnLoaded("Blizzard_UIPanels_Game", function() self:AttachNative() end)
    end
    if not self.native and EventRegistry then
        local event = "PaperDollFrame.VisibilityUpdated"
        EventRegistry:RegisterCallback(event, function(owner, shown)
            if shown then owner:AttachNative() end
            if owner.native then EventRegistry:UnregisterCallback(event, owner) end
        end, self)
    end
end

function UI:Show(id)
    self:Build()
    if id ~= nil then
        self:SelectTab(setsTab)
        WF:SetSelectedSet(id)
        if not self.ruleIndex then
            self.draftSet = id
        end
    elseif not self.draftSet then
        self.draftSet = SelectedSetID()
    end
    self.frame:Show()
    self:Refresh()
end

function UI:Toggle(id)
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:Show(id)
    end
end
