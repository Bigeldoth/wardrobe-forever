local _, WF = ...

local Bank = {}
WF.Bank = Bank

local L = WF.Localize
local text = {
    closed = L("Ouvrez la banque personnelle pour transférer un ensemble.", "Open your character bank to transfer a set."),
    busy = L("Un transfert est déjà en cours.", "A transfer is already in progress."),
    progress = L("Un transfert est en cours.", "A transfer is in progress."),
    confirming = L("En attente de confirmation du dépôt.", "Waiting for deposit confirmation."),
    canceled = L("Transfert annulé.", "Transfer canceled."),
    combat = L("Transfert interrompu par le combat.", "Combat interrupted the transfer."),
    combatUnavailable = L("Le transfert est indisponible pendant le combat.", "Transfers are unavailable in combat."),
    dead = L("Le transfert est indisponible quand votre personnage est mort.",
        "Transfers are unavailable while your character is dead."),
    cursor = L("Libérez le curseur pour transférer l’équipement.", "Empty your cursor to transfer equipment."),
    unknownSet = L("Sélectionnez un ensemble d’équipement.", "Select an equipment set."),
    noData = L("Les données de l’ensemble sont indisponibles. Réessayez.", "Equipment set data is unavailable. Try again."),
    noItems = L("%s. Aucun objet à transférer.", "%s. No items to transfer."),
    noDeposit = L("Aucune pièce à déposer.", "No items eligible for deposit."),
    noWithdrawal = L("Aucune pièce à retirer de la banque.", "No items in the bank to withdraw."),
    unavailable = L(" Objets introuvables ou inaccessibles : %d.", " Missing or inaccessible items: %d."),
    noBankSpace = L("Il manque de la place dans la banque personnelle.", "Your character bank needs more space."),
    noBagSpace = L("Il manque de la place dans vos sacs.", "Your bags need more space."),
    changed = L("L’emplacement d’un objet a changé. Relancez le transfert.", "An item changed location. Start the transfer again."),
    equippedDisabled = L("Le dépôt des pièces portées a été désactivé.", "Depositing equipped items was turned off."),
    locked = L("Un objet est verrouillé. Réessayez dans un instant.", "An item is locked. Try again in a moment."),
    rejected = L("Le jeu a refusé le déplacement. Vérifiez les emplacements et réessayez.",
        "The game blocked the move. Check both locations and try again."),
    deposit = L("%s. Objets déposés : %d/%d.", "%s. Items deposited: %d/%d."),
    withdraw = L("%s. Objets retirés : %d/%d.", "%s. Items withdrawn: %d/%d."),
    confirm = L("Déséquiper et déposer les pièces portées de l’ensemble %s ?", "Unequip and deposit the equipped pieces from %s?"),
}

local popupKey = "WARDROBEFOREVER_DEPOSIT_EQUIPPED"
local retryInterval = 0.12
local timeout = 3
local characterBank = Enum.BankType.Character
local interaction = Enum.PlayerInteractionType
local bankInteractions = {
    [interaction.Banker] = true,
    [interaction.CharacterBanker] = true,
    [interaction.AccountBanker] = true,
}

local function Refresh()
    if WF.UI and WF.UI.Refresh then
        WF.UI:Refresh()
    end
end

local function RefreshPanel()
    if WF.UI and WF.UI.RefreshBankTransferPanel then
        WF.UI:RefreshBankTransferPanel()
    end
end

function Bank:GetBags()
    local ids = {}
    for _, tab in ipairs(C_Bank.FetchPurchasedBankTabData(characterBank) or {}) do
        ids[#ids + 1] = tab.ID
    end
    return ids
end

local function AvailableInventoryBags()
    local ids = {}
    for bag = Enum.BagIndex.Backpack, NUM_BAG_SLOTS do
        ids[#ids + 1] = bag
    end
    return ids
end

local function BagContains(bags, bag)
    for _, id in ipairs(bags) do
        if id == bag then
            return true
        end
    end
    return false
end

local function ReadItem(bag, slot)
    local id, link, locked, location
    if bag == nil then
        id = GetInventoryItemID("player", slot)
        if not WF:IsReadable(id) or not id then return end
        link = GetInventoryItemLink("player", slot)
        locked = IsInventoryItemLocked(slot)
        location = ItemLocation:CreateFromEquipmentSlot(slot)
    else
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if not WF:IsReadable(info) or not info then return end
        id, link, locked = info.itemID, info.hyperlink, info.isLocked
        location = ItemLocation:CreateFromBagAndSlot(bag, slot)
    end
    local guid = C_Item.GetItemGUID(location)
    if not WF:IsReadable(id) or not WF:IsReadable(locked) then return end
    if not WF:IsReadable(guid) then guid = nil end
    if not WF:IsReadable(link) then link = nil end
    return { id = id, link = link, guid = guid, locked = locked }
end

local function IsSameItem(expected, current)
    if not current or current.id ~= expected.id then
        return false
    end
    if expected.guid then
        return current.guid == expected.guid
    end
    return expected.link ~= nil and current.link == expected.link
end

local function FindFreeSlot(bags, itemID)
    local itemFamily = C_Item.GetItemFamily and C_Item.GetItemFamily(itemID) or 0
    for _, bag in ipairs(bags) do
        local freeCount, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
        if freeCount and freeCount > 0 and (not bagFamily or bagFamily == 0 or bit.band(itemFamily, bagFamily) ~= 0) then
            for _, slot in ipairs(C_Container.GetContainerFreeSlots(bag) or {}) do
                if not C_Container.GetContainerItemID(bag, slot) then
                    return bag, slot
                end
            end
        end
    end
end

local function BuildTransfer(set, direction)
    local itemIDs = C_EquipmentSet.GetItemIDs(set.id)
    local locations = C_EquipmentSet.GetItemLocations(set.id)
    if not WF:IsReadable(itemIDs) or type(itemIDs) ~= "table"
        or not WF:IsReadable(locations) or type(locations) ~= "table" then return end

    local job = { name = set.name, direction = direction, entries = {}, missing = 0, moved = 0, index = 1 }
    local bankBags = Bank:GetBags()
    local playerBags = AvailableInventoryBags()
    local seen = {}
    local includeEquipped = WF.db.bankDepositEquipped == true
    job.destinations = direction == "deposit" and bankBags or playerBags

    for slot = INVSLOT_AMMO or 0, INVSLOT_LAST_EQUIPPED or 19 do
        local id = itemIDs[slot]
        local packed = locations[slot]
        if WF:IsReadable(id) and WF:IsReadable(packed) and type(id) == "number" and id > 0 and packed ~= 0 and packed ~= 1 then
            local loc = type(packed) == "number" and packed > 1 and EquipmentManager_GetLocationData(packed)
            local availableInBank = loc and loc.isBank and loc.isBags and BagContains(bankBags, loc.bag)
            local equipped = loc and loc.isPlayer and not loc.isBank and not loc.isBags
            local inPlayerBag = loc and not loc.isBank and loc.isBags and BagContains(playerBags, loc.bag)
            if not (availableInBank or equipped or inPlayerBag) then
                job.missing = job.missing + 1
            elseif direction == "deposit" and equipped and not includeEquipped then
                job.skippedEquipped = true
            elseif (direction == "deposit" and (inPlayerBag or (equipped and includeEquipped)))
                or (direction == "withdraw" and availableInBank) then
                local bag
                if not equipped then bag = loc.bag end
                local key = (bag or "worn") .. ":" .. loc.slot
                local item = ReadItem(bag, loc.slot)
                if not item or item.id ~= id or not (item.guid or item.link) then
                    job.missing = job.missing + 1
                elseif not seen[key] then
                    seen[key] = true
                    job.hasEquipped = job.hasEquipped or equipped
                    job.entries[#job.entries + 1] = { slot = loc.slot, bag = bag, item = item }
                end
            end
        end
    end

    return job
end

function Bank:IsOpen()
    local canUse = C_Bank.CanUseBank(characterBank)
    if not WF:IsReadable(canUse) or not canUse then return false end

    return (BankFrame and BankFrame:IsShown())
        or C_PlayerInteractionManager.IsInteractingWithNpcOfType(interaction.Banker)
        or C_PlayerInteractionManager.IsInteractingWithNpcOfType(interaction.CharacterBanker)
end

function Bank:IsBusy()
    return self.job ~= nil
end

local function BlockedReason(bank, inProgress)
    if not bank:IsOpen() then return text.closed end
    if WF:IsInCombat() then return inProgress and text.combat or text.combatUnavailable end
    local dead = UnitIsDeadOrGhost("player")
    if not WF:IsReadable(dead) or dead then return text.dead end
    if GetCursorInfo() then return text.cursor end
end

local function StartBlockedReason(bank)
    if bank:IsBusy() or WF.swap then return text.busy end
    return BlockedReason(bank)
end

local function PrepareTransfer(set, direction)
    if not set then return nil, text.unknownSet end
    local job = BuildTransfer(set, direction)
    if not job then return nil, text.noData end
    local first = job.entries[1]
    if not first then
        if job.skippedEquipped then return job, text.equippedDisabled end
        return job, direction == "deposit" and text.noDeposit or text.noWithdrawal
    end
    if not FindFreeSlot(job.destinations, first.item.id) then
        return job, direction == "deposit" and text.noBankSpace or text.noBagSpace
    end
    return job
end

function Bank:GetTransferCounts(set)
    local blocked = StartBlockedReason(self)
    if blocked then return nil, nil, blocked, blocked end
    local deposit, depositReason = PrepareTransfer(set, "deposit")
    local withdrawal, withdrawalReason = PrepareTransfer(set, "withdraw")
    return deposit and #deposit.entries, withdrawal and #withdrawal.entries, depositReason, withdrawalReason
end

local function TransferSummary(job, reason)
    local message
    if #job.entries == 0 then message = text.noItems:format(job.name)
    else message = text[job.direction]:format(job.name, job.moved, #job.entries) end
    if job.missing > 0 then message = message .. text.unavailable:format(job.missing) end
    if reason then message = message .. " " .. reason end
    return message
end

function Bank:GetTransferFeedback()
    local job = self.job
    if not job then return self.lastResult end
    return TransferSummary(job, job.confirming and text.confirming or text.progress)
end

local function RejectTransfer(message)
    Bank.lastResult = message
    WF:Notify(message)
    RefreshPanel()
    return false
end

function Bank:Finish(reason)
    local job = self.job
    if not job then return end

    self.job = nil
    self.lastResult = TransferSummary(job, reason)
    WF:Notify(self.lastResult)
    if job.moved > 0 and WF.Compare and self:IsOpen() then
        WF.Compare:QueueBankSnapshot()
    end
    Refresh()
    WF:Schedule()
end

function Bank:Continue(job)
    C_Timer.After(retryInterval, function()
        if self.job == job then self:Step() end
    end)
end

function Bank:Step()
    local job = self.job
    if not job or job.confirming then return end
    local blocked = BlockedReason(self, true)
    if blocked then return self:Finish(blocked) end

    local entry = job.entries[job.index]
    if job.pending then
        local pending = job.pending
        local destination = ReadItem(pending.bag, pending.slot)
        local source = ReadItem(entry.bag, entry.slot)
        if IsSameItem(entry.item, destination) and not IsSameItem(entry.item, source) then
            job.moved = job.moved + 1
            job.index = job.index + 1
            job.pending = nil
            RefreshPanel()
            return self:Continue(job)
        end
        if GetTime() - pending.started >= timeout then return self:Finish(text.rejected) end
        return self:Continue(job)
    end

    if not entry then return self:Finish() end
    if job.hasEquipped and WF.db.bankDepositEquipped ~= true then return self:Finish(text.equippedDisabled) end
    local source = ReadItem(entry.bag, entry.slot)
    if not IsSameItem(entry.item, source) then return self:Finish(text.changed) end
    if source.locked then
        job.lockedSince = job.lockedSince or GetTime()
        if GetTime() - job.lockedSince >= timeout then return self:Finish(text.locked) end
        return self:Continue(job)
    end
    job.lockedSince = nil

    local bag, slot = FindFreeSlot(job.destinations, source.id)
    if not bag then
        return self:Finish(job.direction == "deposit" and text.noBankSpace or text.noBagSpace)
    end

    -- The cursor was empty immediately before this move. Clearing it returns this item to its source.
    local picked
    if entry.bag == nil then
        picked = pcall(PickupInventoryItem, entry.slot)
    else
        picked = pcall(C_Container.PickupContainerItem, entry.bag, entry.slot)
    end
    if picked and CursorHasItem() then
        local placed = pcall(C_Container.PickupContainerItem, bag, slot)
        if placed and not GetCursorInfo() then
            job.pending = { bag = bag, slot = slot, started = GetTime() }
            return self:Continue(job)
        end
    end
    if GetCursorInfo() then
        ClearCursor()
    end
    return self:Finish(text.rejected)
end

function Bank:Start(id, direction)
    if direction ~= "deposit" and direction ~= "withdraw" then return false end
    local blocked = StartBlockedReason(self)
    if blocked then return RejectTransfer(blocked) end

    local set = WF:GetSet(id)
    local job, reason = PrepareTransfer(set, direction)
    if reason then
        if not job then return RejectTransfer(reason) end
        return RejectTransfer(TransferSummary(job, #job.entries > 0 and reason or nil))
    end

    WF.db.bankTransferSet = set.id
    self.job = job
    if job.hasEquipped then
        job.confirming = true
        if not StaticPopup_Show(popupKey, job.name, nil, job) then
            self:Finish(text.rejected)
            return false
        end
    else
        self:Step()
    end
    Refresh()
    return true
end

StaticPopupDialogs[popupKey] = {
    text = text.confirm,
    button1 = YES,
    button2 = CANCEL,
    OnAccept = function(_, job)
        if Bank.job ~= job then return end
        job.confirming = false
        RefreshPanel()
        Bank:Step()
    end,
    OnCancel = function(_, job)
        if Bank.job ~= job then return end
        Bank.job = nil
        Bank.lastResult = text.canceled
        Refresh()
        WF:Schedule()
    end,
    timeout = 0,
    whileDead = false,
    hideOnEscape = true,
}

local events = CreateFrame("Frame")
events:RegisterEvent("BANKFRAME_OPENED")
events:RegisterEvent("BANKFRAME_CLOSED")
events:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
events:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
events:RegisterEvent("BANK_TABS_CHANGED")
events:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_DEAD")
events:RegisterEvent("PLAYER_ALIVE")
events:RegisterEvent("PLAYER_UNGHOST")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("CURSOR_UPDATE")
events:SetScript("OnEvent", function(_, event, interactionType)
    local opened = event == "BANKFRAME_OPENED"
        or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and bankInteractions[interactionType])
    local closed = event == "BANKFRAME_CLOSED"
        or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and bankInteractions[interactionType])
    local itemsChanged = event == "BAG_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "EQUIPMENT_SETS_CHANGED"
        or event == "PLAYER_REGEN_ENABLED" or (event == "BANK_TABS_CHANGED" and interactionType == characterBank)
    if WF.Compare and (opened or (itemsChanged and Bank:IsOpen())) then
        WF.Compare:QueueBankSnapshot()
    end
    if opened then
        -- Blizzard may still be opening the bank when this event is dispatched.
        C_Timer.After(0, Refresh)
    elseif closed then
        Bank:Finish(text.closed)
        StaticPopup_Hide(popupKey)
        C_Timer.After(0, Refresh)
    elseif (event == "PLAYER_DEAD" or event == "PLAYER_REGEN_DISABLED") and Bank:IsBusy() then
        Bank:Finish(event == "PLAYER_DEAD" and text.dead or text.combat)
        StaticPopup_Hide(popupKey)
    elseif itemsChanged or event == "PLAYERBANKSLOTS_CHANGED" or event == "CURSOR_UPDATE"
        or event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD"
        or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        RefreshPanel()
    end
end)
