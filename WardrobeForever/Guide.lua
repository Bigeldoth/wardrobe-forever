local _, WF = ...
local L = WF.Localize
local Guide = {}
WF.Guide = Guide

local width = 512
local pageCount = 3
local rotationPage = 3
local rotationDelay = WF.Quick.rotationDelay
local barTexture = "Interface\\AddOns\\WardrobeForever\\Media\\EquipmentBar"
local demoItems = {
    { name = L("Bijou A", "Trinket A"), texture = "Interface\\Icons\\INV_Jewelry_Talisman_01" },
    { name = L("Bijou B", "Trinket B"), texture = "Interface\\Icons\\INV_Jewelry_Talisman_02" },
    { name = L("Bijou C", "Trinket C"), texture = "Interface\\Icons\\INV_Jewelry_Talisman_03" },
}
local demoStages = {
    L("Activer le bijou A", "Use trinket A"),
    L("Attendre %d secondes", "Wait %d seconds"):format(rotationDelay),
    L("Vérifier le bijou B", "Check trinket B"),
    L("Choisir le bijou C", "Choose trinket C"),
    L("Équiper le bijou C", "Equip trinket C"),
}
local timeFormat = L("%d / %d s", "%d / %d sec")

local function Label(parent, text, x, y, labelWidth, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(labelWidth)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function Button(parent, text, buttonWidth, x, y, point, click)
    local button = CreateFrame("Button", nil, parent, "SharedButtonSmallTemplate")
    button:SetSize(buttonWidth, 25)
    button:SetPoint(point, x, y)
    button:SetText(text)
    button:SetScript("OnClick", click)
    return button
end

local function Icon(parent, texture, x, y, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetPoint("TOPLEFT", x, y)
    icon:SetTexture(texture)
    return icon
end

local function ShadedFrame(parent, x, y, frameWidth, height)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(frameWidth, height)
    frame:SetPoint("TOPLEFT", x, y)
    local fill = frame:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.06, 0.045, 0.035, 0.66)
    return frame, fill
end

local function BuildIntroduction(page)
    Label(page, L("Enregistrer et comparer tes ensembles", "Save and compare your sets"), 0, 0, width,
        "GameFontNormalLarge")

    local rows = {
        {
            icon = "Interface\\Icons\\INV_Chest_Chain_03",
            title = L("Ensembles", "Sets"),
            text = L("Dans Ensembles, enregistre les pièces que tu portes ou ouvre le gestionnaire d’équipement Blizzard.",
                "In Sets, save the pieces you wear or open Blizzard’s Equipment Manager."),
        },
        {
            icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
            title = L("Règles", "Rules"),
            text = L("Dans Règles, choisis quand équiper automatiquement chaque ensemble.",
                "In Rules, choose when to equip each set automatically."),
        },
        {
            icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
            title = L("Options", "Options"),
            text = L("Dans Options, choisis les ensembles à comparer et vois comment les infobulles changent.",
                "In Options, choose sets to compare and preview how the item tooltips change."),
        },
    }

    for index, row in ipairs(rows) do
        local card = ShadedFrame(page, 0, -40 - (index - 1) * 78, width, 69)
        Icon(card, row.icon, 12, -15, 38)
        Label(card, row.title, 64, -10, width - 78, "GameFontNormal")
        Label(card, row.text, 64, -32, width - 78)
    end
end

local function BuildBarPage(page)
    Label(page, L("Barre d’équipement", "Equipment bar"), 0, 0, width, "GameFontNormalLarge")
    local bar = page:CreateTexture(nil, "ARTWORK")
    bar:SetSize(384, 96)
    bar:SetPoint("TOP", 0, -38)
    bar:SetTexture(barTexture)
    Label(page, L("Active la barre dans Options → Barre d’équipement.",
        "Turn on the bar in Options → Equipment bar."), 0, -151, width)
    Label(page, L("Clique sur un emplacement pour trouver les objets compatibles dans tes sacs. Déplace la barre avec Maj + glisser sur l’icône Wardrobe.",
        "Click a slot to find compatible items in your bags. Shift-drag the Wardrobe icon to move the bar."), 0, -199, width)
    Label(page, L("Choisis Bijou 1 ou Bijou 2, ouvre Rotation des bijoux et ajoute les bijoux activables par ordre de priorité.",
        "Choose Trinket 1 or Trinket 2, open Trinket rotation, and add usable trinkets in priority order."), 0, -250, width)
end

local function BuildCandidate(parent, priority, item, state, y)
    local row, background = ShadedFrame(parent, 229, y, 269, 37)
    row.background = background
    Icon(row, item.texture, 4, -4, 29)
    Label(row, ("%d. %s"):format(priority, item.name), 41, -4, 215, "GameFontHighlight")
    Label(row, state, 41, -21, 215, "GameFontHighlightSmall")
    return row
end

local function SetDemoStage(demo, stage)
    if stage == demo.stage then return end
    demo.stage = stage
    demo.action:SetText(demoStages[stage])
    local equipped = stage == #demoStages
    local item = demoItems[equipped and 3 or 1]
    demo.slotIcon:SetTexture(item.texture)
    demo.slotName:SetText(item.name)
    demo.slotName:SetTextColor(1, 1, 1)
    demo.timer:SetShown(not equipped)
    demo.movingIcon:Hide()
    demo.candidates[1].background:SetColorTexture(0.34, 0.21, 0.08, stage == 3 and 0.95 or 0.25)
    demo.candidates[2].background:SetColorTexture(0.12, 0.36, 0.19, stage >= 4 and 0.95 or 0.25)
    demo.candidates[2]:SetShown(not equipped)
    if equipped then demo.slotName:SetTextColor(0.62, 0.89, 0.64) end
end

local function Animate(demo, delta)
    demo.elapsed = demo.elapsed + delta
    local time = demo.elapsed
    local timerStarts, timerEnds = 0.8, 4
    local checkEnds, moveStarts, moveEnds = 5.2, 5.65, 6.4
    local seconds = rotationDelay * math.max(0, math.min(1, (time - timerStarts) / (timerEnds - timerStarts)))
    demo.timer:SetValue(seconds)
    local wholeSeconds = math.floor(seconds)
    if demo.seconds ~= wholeSeconds then
        demo.seconds = wholeSeconds
        demo.timerText:SetText(timeFormat:format(wholeSeconds, rotationDelay))
    end
    if time < timerStarts then
        SetDemoStage(demo, 1)
    elseif time < timerEnds then
        SetDemoStage(demo, 2)
    elseif time < checkEnds then
        SetDemoStage(demo, 3)
    elseif time < moveEnds then
        SetDemoStage(demo, 4)
        if time > moveStarts then
            local progress = (time - moveStarts) / (moveEnds - moveStarts)
            local size = 29 + 11 * progress
            demo.movingIcon:ClearAllPoints()
            demo.movingIcon:SetPoint("TOPLEFT", 233 - 220 * progress, -108 + 46 * progress)
            demo.movingIcon:SetSize(size, size)
            demo.movingIcon:Show()
        end
    else
        SetDemoStage(demo, 5)
        demo:SetScript("OnUpdate", nil)
    end
end

local function PlayDemo(demo)
    demo.elapsed = 0
    demo.seconds = nil
    Animate(demo, 0)
    demo:SetScript("OnUpdate", Animate)
end

local function BuildRotationPage(page)
    Label(page, L("Rotation des bijoux", "Trinket rotation"), 0, 0, width, "GameFontNormalLarge")
    Label(page, L("Au moins %d secondes après avoir utilisé le bijou porté, Wardrobe peut le remplacer hors combat.",
        "At least %d seconds after using the equipped trinket, Wardrobe can replace it out of combat."):format(rotationDelay),
        0, -31, width)
    Label(page, L("Wardrobe choisit le premier bijou de ta liste de priorité qui est dans tes sacs et prêt à utiliser.",
        "Wardrobe picks the first trinket in your priority list that is in your bags and ready to use."), 0, -70, width)

    local demo = ShadedFrame(page, 0, -113, width, 153)
    demo.action = Label(demo, "", 13, -10, width - 26, "GameFontNormal")
    Label(demo, L("Emplacement équipé", "Equipped slot"), 13, -40, 197, "GameFontNormalSmall")
    Label(demo, L("Priorité dans tes sacs", "Priority in your bags"), 229, -40, 269, "GameFontNormalSmall")
    demo.slotIcon = Icon(demo, demoItems[1].texture, 13, -62, 40)
    demo.slotName = Label(demo, "", 65, -66, 145)
    demo.candidates = {
        BuildCandidate(demo, 1, demoItems[2], L("En cours de recharge", "Waiting for cooldown"), -61),
        BuildCandidate(demo, 2, demoItems[3], L("Prêt à utiliser", "Ready to use"), -104),
    }
    local movingLayer = CreateFrame("Frame", nil, demo)
    movingLayer:SetAllPoints(demo)
    movingLayer:SetFrameLevel(demo:GetFrameLevel() + 2)
    demo.movingIcon = Icon(movingLayer, demoItems[3].texture, 0, 0, 29)
    demo.movingIcon:Hide()
    local timer = CreateFrame("StatusBar", nil, demo)
    demo.timer = timer
    timer:SetSize(194, 19)
    timer:SetPoint("TOPLEFT", 13, -114)
    timer:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    timer:SetStatusBarColor(0.60, 0.40, 0.12)
    timer:SetMinMaxValues(0, rotationDelay)
    local timerBackground = timer:CreateTexture(nil, "BACKGROUND")
    timerBackground:SetAllPoints()
    timerBackground:SetColorTexture(0.09, 0.08, 0.06, 0.95)
    demo.timerText = timer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    demo.timerText:SetPoint("CENTER")

    Label(page, L("Animation accélérée.", "Animation runs faster than in game."), 0, -287, 312, "GameFontHighlightSmall")
    Button(page, L("Rejouer l’animation", "Replay animation"), 179, 0, -277, "TOPRIGHT", function() PlayDemo(demo) end)
    page:SetScript("OnShow", function() PlayDemo(demo) end)
    page:SetScript("OnHide", function() demo:SetScript("OnUpdate", nil) end)
end

local function DisplayPage(frame, index)
    frame.page = index
    for pageIndex, page in ipairs(frame.pages) do
        page:SetShown(index == pageIndex)
    end
    frame.previous:SetShown(index > 1)
    frame.next:SetText(index == pageCount and L("Terminer", "Done") or L("Suivant", "Next"))
    frame.progress:SetText(L("Étape %d sur %d", "Step %d of %d"):format(index, pageCount))
end

local function Build()
    local frame = CreateFrame("Frame", "WardrobeForeverGuide", UIParent, "PortraitFrameTemplate")
    frame:SetSize(560, 420)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetTitle("Wardrobe Forever · " .. L("Guide de démarrage", "Getting started"))
    frame:SetPortraitToAsset(WF.icon)
    frame:Hide()
    tinsert(UISpecialFrames, frame:GetName())

    frame.pages = {}
    local builders = { BuildIntroduction, BuildBarPage, BuildRotationPage }
    for index, build in ipairs(builders) do
        local page = CreateFrame("Frame", nil, frame)
        page:SetPoint("TOPLEFT", 24, -57)
        page:SetSize(width, 310)
        page:Hide()
        frame.pages[index] = page
        build(page)
    end

    Button(frame, L("Fermer le guide", "Close guide"), 164, 24, 15, "BOTTOMLEFT", function() frame:Hide() end)
    frame.previous = Button(frame, L("Précédent", "Previous"), 104, -126, 15, "BOTTOMRIGHT", function()
        DisplayPage(frame, frame.page - 1)
    end)
    frame.next = Button(frame, "", 94, -24, 15, "BOTTOMRIGHT", function()
        if frame.page < pageCount then
            DisplayPage(frame, frame.page + 1)
        else
            frame:Hide()
        end
    end)
    frame.progress = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    frame.progress:SetPoint("BOTTOM", -22, 23)
    frame:SetScript("OnHide", function(owner)
        if not owner:IsShown() then WF.db.guideSeen = true end
    end)
    return frame
end

function Guide:Show(section)
    if not WF.db then return end
    if not self.frame then self.frame = Build() end
    local frame = self.frame
    DisplayPage(frame, section == "rotation" and rotationPage or 1)
    frame:Show()
end

function Guide:OnLogin()
    if WF.db.guideSeen or self.loginListener then return end
    local listener = CreateFrame("Frame")
    self.loginListener = listener

    local function ShowWhenReady()
        if not WF.db.guideSeen and WF:IsInCombat() then
            listener:RegisterEvent("PLAYER_REGEN_ENABLED")
            return
        end
        listener:UnregisterAllEvents()
        listener:SetScript("OnEvent", nil)
        self.loginListener = nil
        if not WF.db.guideSeen and not (self.frame and self.frame:IsShown()) then self:Show() end
    end

    listener:SetScript("OnEvent", function(_, event)
        listener:UnregisterEvent(event)
        C_Timer.After(0, ShowWhenReady)
    end)
    if WF.ready then
        C_Timer.After(0, ShowWhenReady)
    else
        listener:RegisterEvent("PLAYER_ENTERING_WORLD")
    end
end
