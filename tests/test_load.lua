_G = _G or _ENV

local function Noop() end

local function NewRegion()
    return {
        SetAllPoints = Noop,
        SetColorTexture = Noop,
        SetPoint = Noop,
        SetTexture = Noop,
        SetBlendMode = Noop,
        SetTexCoord = Noop,
        SetTextColor = Noop,
        SetText = function(self, value) self.text = value end,
        GetText = function(self) return self.text end,
        SetWidth = Noop,
        SetJustifyH = Noop,
        SetWordWrap = Noop,
        SetDesaturated = function(self, value) self.desaturated = value and true or false end,
    }
end

local createdFrames = {}
local bagItem
local eventFrame
local merchantCloseCount = 0
local function NewFrame(name)
    local frame = {
        name = name,
        scripts = {},
        hooks = {},
        attributes = {},
        shown = false,
        width = 42,
        height = 42,
    }
    function frame:RegisterEvent(event)
        self.registeredEvents = self.registeredEvents or {}
        self.registeredEvents[event] = true
    end
    function frame:SetScript(script, callback) self.scripts[script] = callback end
    function frame:HookScript(script, callback) self.hooks[script] = callback end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:GetSize() return self.width, self.height end
    function frame:SetFrameLevel(level) self.frameLevel = level end
    function frame:GetFrameLevel() return self.frameLevel or 1 end
    function frame:SetClipsChildren() end
    function frame:SetWidth(width) self.width = width end
    function frame:SetOrientation() end
    function frame:SetClampedToScreen() end
    function frame:SetMovable() end
    function frame:EnableMouse() end
    function frame:RegisterForClicks(...) self.registeredClicks = { ... } end
    function frame:RegisterForDrag() end
    function frame:Hide() self.shown = false end
    function frame:Show() self.shown = true end
    function frame:IsShown() return self.shown end
    function frame:IsVisible() return self.shown end
    function frame:SetAlpha(value) self.alpha = value end
    function frame:CreateTexture() return NewRegion() end
    function frame:CreateFontString() return NewRegion() end
    function frame:SetAttribute(key, value) self.attributes[key] = value end
    function frame:SetCooldown(start, duration) self.cooldownStart, self.cooldownDuration = start, duration end
    function frame:Clear() self.cooldownStart, self.cooldownDuration = nil, nil end
    function frame:SetText(value) self.text = value end
    function frame:SetChecked(value) self.checked = value end
    function frame:GetChecked() return self.checked end
    function frame:SetEnabled(value) self.enabled = value end
    function frame:SetMinMaxValues(low, high) self.low, self.high = low, high end
    function frame:SetValueStep(step) self.step = step end
    function frame:SetObeyStepOnDrag() end
    function frame:SetValue(value)
        self.value = value
        if self.scripts.OnValueChanged then
            self.scripts.OnValueChanged(self, value)
        end
    end
    function frame:ClearAllPoints() end
    function frame:SetAllPoints() end
    function frame:SetPoint(point, _, relativePoint, x, y)
        self.point = { point, relativePoint, x, y }
    end
    function frame:GetPoint()
        local point = self.point or { "CENTER", "CENTER", 0, -120 }
        return point[1], UIParent, point[2], point[3], point[4]
    end
    function frame:GetRect() return 100, 200, self.width, self.height end
    function frame:GetName() return self.name end
    function frame:StartMoving() end
    function frame:StopMovingOrSizing() end
    createdFrames[#createdFrames + 1] = frame
    return frame
end

UIParent = { GetRect = function() return 0, 0, 1920, 1080 end }
CreateFrame = function(_, name)
    return NewFrame(name)
end
local inCombat = false
local altDown = false
InCombatLockdown = function() return inCombat end
IsAltKeyDown = function() return altDown end
IsControlKeyDown = function() return false end
wipe = function(target) for key in pairs(target) do target[key] = nil end end
C_Timer = { After = function(_, callback) callback() end }
CloseMerchant = function()
    merchantCloseCount = merchantCloseCount + 1
    if eventFrame then
        eventFrame.scripts.OnEvent(eventFrame, "MERCHANT_CLOSED")
    end
end
C_Item = {
    GetItemInfo = function(itemID)
        if not bagItem or bagItem.itemID ~= itemID then
            return nil
        end
        return bagItem.name, "item:" .. itemID, 4, 1, 1, "Armor", "Cosmetic", 1,
            bagItem.equipLocation, bagItem.icon, 0, 4, 0
    end,
    IsUsableItem = function() return true end,
    RequestLoadItemDataByID = Noop,
}
C_Container = {
    GetContainerNumSlots = function(bag)
        return bag == 0 and bagItem and 1 or 0
    end,
    GetContainerItemInfo = function(bag, slot)
        if bag == 0 and slot == 1 and bagItem then
            return {
                itemID = bagItem.itemID,
                hyperlink = "item:" .. bagItem.itemID,
                iconFileID = bagItem.icon,
                stackCount = 1,
            }
        end
    end,
    GetContainerItemID = function(bag, slot)
        return bag == 0 and slot == 1 and bagItem and bagItem.itemID or nil
    end,
    GetContainerItemLink = function(bag, slot)
        return bag == 0 and slot == 1 and bagItem and ("item:" .. bagItem.itemID) or nil
    end,
}
C_TooltipInfo = {
    GetBagItem = function()
        return {
            lines = bagItem and {
                { leftText = "Use: Add this appearance to your Warband collection." },
            } or {},
        }
    end,
}
C_MountJournal = {}
C_ToyBox = {}
C_PetJournal = {}
local completedQuests = {}
C_QuestLog = {
    IsQuestFlaggedCompleted = function(questID)
        return completedQuests[questID] == true
    end,
}
local appearanceCollected = false
C_TransmogCollection = {
    PlayerHasTransmogByItemInfo = function()
        return appearanceCollected
    end,
}
Enum = {
    ItemClass = { Recipe = 9 },
    PlayerInteractionType = {
        TradePartner = 1,
        Merchant = 5,
        Banker = 8,
        GuildBanker = 10,
        MailInfo = 17,
        Auctioneer = 21,
        Transmogrifier = 24,
        VoidStorageBanker = 26,
        BlackMarketAuctioneer = 27,
        ScrappingMachine = 40,
        ItemInteraction = 44,
        LegendaryCrafting = 48,
        ItemUpgrade = 53,
        ForgeMaster = 66,
        CharacterBanker = 67,
        AccountBanker = 68,
    },
}
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
GameTooltip = {
    SetOwner = function(self, owner)
        self.owner = owner
        self.lines = {}
    end,
    GetOwner = function(self) return self.owner end,
    SetBagItem = function(self, bag, slot)
        self.bag = bag
        self.slot = slot
    end,
    AddLine = function(self, text)
        self.lines[#self.lines + 1] = text
    end,
    Show = Noop,
    Hide = function(self)
        self.hideCount = (self.hideCount or 0) + 1
        self.owner = nil
    end,
}
BattlePetTooltip = {
    shown = false,
    Hide = function(self)
        self.shown = false
        self.hideCount = (self.hideCount or 0) + 1
    end,
    IsShown = function(self) return self.shown end,
}
BattlePetToolTip_Hide = function()
    BattlePetTooltip:Hide()
end
local glowButton
ActionButtonSpellAlertManager = {
    ShowAlert = function(_, button)
        glowButton = button
        button.SpellActivationAlert = button.SpellActivationAlert or NewFrame("ItemFYISpellActivationAlert")
        button.SpellActivationAlert:SetSize(button.width, button.height)
    end,
    HideAlert = function() glowButton = nil end,
}
SlashCmdList = {}
local editModeLib = { framesDB = {} }
function editModeLib:RegisterFrame(frame, _, db)
    frame.system = 20
    frame.Selection = NewFrame("ItemFYIEditModeSelection")
    self.framesDB[frame.system] = db
end
function editModeLib:SetDontResize() end
function editModeLib:RegisterCoordinates() end
function editModeLib:RepositionFrame() end
LibStub = function(name)
    if name == "EditModeExpanded-1.0" then
        return editModeLib
    end
end
EditModeManagerFrame = NewFrame("EditModeManagerFrame")
EditModeManagerFrame.editModeActive = false
local openedCategory
Settings = {
    RegisterCanvasLayoutCategory = function(_, name)
        return { ID = name, GetID = function(self) return self.ID end }
    end,
    RegisterAddOnCategory = Noop,
    OpenToCategory = function(categoryID) openedCategory = categoryID end,
}

C_AddOns = { GetAddOnMetadata = function(name, field)
    assert(name == "ItemFYI" and field == "Version")
    return "9.8.7"
end }
local addon = {}
assert(loadfile("Core.lua"))("ItemFYI", addon)
assert(addon.version == "9.8.7", "runtime version must come from TOC metadata")
assert(loadfile("Rules.lua"))("ItemFYI", addon)
assert(loadfile("Detection.lua"))("ItemFYI", addon)
assert(loadfile("Inventory.lua"))("ItemFYI", addon)
assert(loadfile("UI.lua"))("ItemFYI", addon)
assert(loadfile("Skinning.lua"))("ItemFYI", addon)
assert(loadfile("EditMode.lua"))("ItemFYI", addon)
assert(loadfile("Settings.lua"))("ItemFYI", addon)

eventFrame = addon.eventFrame
assert(eventFrame and eventFrame.scripts.OnEvent, "event frame was not initialized")
assert(eventFrame.registeredEvents.MERCHANT_SHOW
    and eventFrame.registeredEvents.MERCHANT_CLOSED,
    "merchant safety events must be registered")
assert(eventFrame.registeredEvents.PLAYER_INTERACTION_MANAGER_FRAME_SHOW
    and eventFrame.registeredEvents.PLAYER_INTERACTION_MANAGER_FRAME_HIDE,
    "inventory-routing interaction events must be registered")
assert(eventFrame.registeredEvents.PLAYER_LOOT_SPEC_UPDATED
    and eventFrame.registeredEvents.QUEST_TURNED_IN
    and eventFrame.registeredEvents.UNIT_QUEST_LOG_CHANGED,
    "loot spec and quest completion events must be registered")
assert(eventFrame.registeredEvents.PLAYER_LEVEL_CHANGED
    and eventFrame.registeredEvents.SKILL_LINES_CHANGED
    and eventFrame.registeredEvents.CHAT_MSG_SKILL,
    "character eligibility events must be registered")
assert(eventFrame.registeredEvents.NEW_MOUNT_ADDED
    and eventFrame.registeredEvents.NEW_TOY_ADDED
    and eventFrame.registeredEvents.NEW_PET_ADDED
    and eventFrame.registeredEvents.COMPANION_LEARNED
    and eventFrame.registeredEvents.TRANSMOG_COLLECTION_UPDATED,
    "collection events must be registered")
assert(eventFrame.registeredEvents.GET_ITEM_INFO_RECEIVED
    and eventFrame.registeredEvents.ITEM_DATA_LOAD_RESULT,
    "item-data load events must be registered so missing bag items can refresh")
eventFrame.scripts.OnEvent(eventFrame, "ADDON_LOADED", "ItemFYI")
assert(addon.button, "secure action button was not created")
assert(addon.button.registeredClicks[1] == "AnyUp" and addon.button.registeredClicks[2] == "AnyDown",
    "secure button must register both click phases")
assert(SlashCmdList.ITEMFYI, "slash command was not registered")
assert(type(_G.ItemFYI_OnAddonCompartmentClick) == "function",
    "addon compartment click handler must be registered")
assert(addon.settingsCategory, "settings category was not registered")
assert(addon.settingsPanel.categoryChecks.curio, "settings must include a companion Curio toggle")
assert(addon.settingsPanel.categoryChecks.profession, "settings must include a profession progress item toggle")
assert(addon.settingsPanel.categoryChecks.progress, "settings must include a garrison and reputation toggle")
assert(addon.settingsPanel.categoryChecks.quest, "settings must include a quest starter toggle")
SlashCmdList.ITEMFYI("")
assert(openedCategory == "ItemFYI", "bare /ifyi should open the settings category")
openedCategory = nil
_G.ItemFYI_OnAddonCompartmentClick()
assert(openedCategory == "ItemFYI", "addon compartment click should open settings")

addon.settingsPanel.categoryChecks.container.checked = false
addon.settingsPanel.categoryChecks.container.scripts.OnClick(addon.settingsPanel.categoryChecks.container)
assert(addon.db.categories.container == false, "category checkbox should persist its value")

eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
assert(addon.editModeRegistered, "button was not registered with Edit Mode")
assert(addon.db.editModeMigration == 1, "legacy position was not migrated")
assert(addon.current == nil, "empty bags should not select a candidate")

local hoverScanGeneration = addon.scanGeneration
eventFrame.scripts.OnEvent(eventFrame, "GET_ITEM_INFO_RECEIVED", 19019, true)
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 19019, true)
assert(addon.scanGeneration == hoverScanGeneration,
    "hovering unrelated items must not rescan bags")
eventFrame.scripts.OnEvent(eventFrame, "GET_ITEM_INFO_RECEIVED", 4242, false)
assert(addon.scanGeneration == hoverScanGeneration,
    "failed item loads must not rescan bags")
addon:NotePendingItemLoad(4242)
eventFrame.scripts.OnEvent(eventFrame, "GET_ITEM_INFO_RECEIVED", 4242, false)
assert(addon.scanGeneration == hoverScanGeneration
    and addon.pendingItemLoads[4242] == true,
    "a failed requested load should wait for a later success")
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 4242, true)
assert(addon.scanGeneration == hoverScanGeneration + 1,
    "a previously requested item load should rescan bags")
assert(addon.pendingItemLoads[4242] == nil,
    "a completed item load should not keep asking for rescans")

inCombat = true
addon:ResetPosition()
assert(addon.layoutPending and addon.layoutUseSavedPosition,
    "position reset in combat should be deferred without losing reset intent")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(not addon.layoutPending, "deferred position reset should apply after combat")

inCombat = true
local combatScanGeneration = addon.scanGeneration
addon:ScheduleScan("BAG_UPDATE")
assert(addon.scanPending, "bag changes in combat should defer the scan")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(not addon.scanPending and addon.scanGeneration > combatScanGeneration,
    "leaving combat should flush the deferred bag scan without doing it on the kill frame")

EditModeManagerFrame.editModeActive = true
addon:SetCandidate(nil, 0)
assert(addon.button.shown, "button placeholder should be visible in Edit Mode")
assert(addon.button.alpha == 0.65, "Edit Mode placeholder should be visually muted")
EditModeManagerFrame.editModeActive = false
local externalTooltipOwner = {}
GameTooltip.owner = externalTooltipOwner
BattlePetTooltip.shown = true
local priorHideCount = GameTooltip.hideCount or 0
local priorPetHideCount = BattlePetTooltip.hideCount or 0
addon:SetCandidate(nil, 0)
assert(not addon.button.shown, "empty button should hide after leaving Edit Mode")
assert(GameTooltip.owner == externalTooltipOwner and (GameTooltip.hideCount or 0) == priorHideCount,
    "empty scans must not hide tooltips owned by other UI elements")
assert(BattlePetTooltip.shown and (BattlePetTooltip.hideCount or 0) == priorPetHideCount,
    "empty scans must not hide a battle-pet tooltip owned by another UI element")

GameTooltip.owner = addon.button
addon:SetCandidate(nil, 0)
assert(GameTooltip.owner == nil and GameTooltip.hideCount == priorHideCount + 1,
    "empty scans should hide ItemFYI's own tooltip")

addon:SetCandidate({
    key = "123",
    itemID = 123,
    name = "Test Container",
    icon = 1,
    count = 2,
    bag = 0,
    slot = 4,
    reason = "Openable container — click to open",
    secureMacro = "/use item:123",
}, 3)

assert(addon.button.shown, "candidate should show the button")
assert(addon.button.attributes.type1 == "macro", "left click must use a secure macro action")
assert(addon.button.attributes.macrotext1 == "/use item:123",
    "secure macro must resolve the item by ID at click time")
assert(addon.button.attributes.item1 == nil, "left click should not use the equip-aware item action")
assert(addon.button.attributes.type2 == nil, "right click must not use the item")
assert(glowButton == addon.button, "candidate should use the modern spell-alert glow")
assert(addon.button.SpellActivationAlert
    and addon.button.SpellActivationAlert.width == addon.button.width * 1.7,
    "spell-alert glow should sit just outside the icon so the stack count stays readable")
assert(addon.button.badge
    and addon.button.badge:GetFrameLevel() > addon.button.SpellActivationAlert:GetFrameLevel(),
    "stack count overlay must draw above the glow")

addon.settingsPanel.showGlow.checked = false
addon.settingsPanel.showGlow.scripts.OnClick(addon.settingsPanel.showGlow)
assert(addon.db.showGlow == false, "glow checkbox should persist its value")
assert(glowButton == nil, "disabling the glow should hide the spell-alert overlay")
addon.settingsPanel.showGlow.checked = true
addon.settingsPanel.showGlow.scripts.OnClick(addon.settingsPanel.showGlow)
assert(addon.db.showGlow == true and glowButton == addon.button,
    "enabling the glow should restore the spell-alert overlay")

-- Keybinding: Bindings.xml clicks the secure button, and the key is shown.
assert(BINDING_HEADER_ITEMFYI == "ItemFYI"
    and _G["BINDING_NAME_CLICK ItemFYIActionButton:LeftButton"] == "ItemFYI: Use current item",
    "the keybinding header and name must be defined")
local bindingsFile = assert(io.open("Bindings.xml", "r"), "Bindings.xml must exist")
local bindingsXml = bindingsFile:read("*a")
bindingsFile:close()
assert(string.find(bindingsXml, 'name="CLICK ItemFYIActionButton:LeftButton"', 1, true),
    "Bindings.xml must click the secure ItemFYI button")
assert(string.find(bindingsXml, 'category="BINDING_HEADER_ITEMFYI"', 1, true),
    "the keybinding should get its own ItemFYI section")
assert(eventFrame.registeredEvents.UPDATE_BINDINGS, "binding changes must refresh the hotkey")
assert(addon.button.hotkey.text == "", "an unbound key should leave the hotkey label empty")
GetBindingKey = function(command)
    return command == addon.USE_BINDING and "ALT-F" or nil
end
GetBindingText = function(key, abbreviated)
    return abbreviated and "A-F" or "Alt-F"
end
eventFrame.scripts.OnEvent(eventFrame, "UPDATE_BINDINGS")
assert(addon.button.hotkey.text == "A-F", "a bound key should appear abbreviated on the button")
assert(string.find(addon.settingsPanel.keybindStatus.text, "Alt-F", 1, true),
    "settings should show the bound key")
addon.button.scripts.OnEnter(addon.button)
local keyLineFound = false
for _, line in ipairs(GameTooltip.lines) do
    if line == "Left-click or press Alt-F to use" then
        keyLineFound = true
    end
end
assert(keyLineFound, "the button tooltip should mention the bound key")
addon.button.scripts.OnLeave(addon.button)

-- Settings: pet ownership filter and rescan behaviour.
local petOption = addon.settingsPanel.petUncollectedOnly
assert(petOption and petOption.checked == false, "the pet ownership filter should default off")
local petGeneration = addon.scanGeneration
petOption.checked = true
petOption.scripts.OnClick(petOption)
assert(addon.db.petUncollectedOnly == true and addon.scanGeneration > petGeneration,
    "the pet ownership filter should persist and recheck pets")
petOption.checked = false
petOption.scripts.OnClick(petOption)
addon.sessionSkipped.skippedKey = true
addon.startupScanPending = true
addon.settingsPanel.rescan.scripts.OnClick(addon.settingsPanel.rescan)
assert(next(addon.sessionSkipped) == nil, "the settings rescan should clear session skips")
assert(not addon.startupScanPending, "the settings rescan should not wait for the login delay")

local unignoreGeneration = addon.scanGeneration
SlashCmdList.ITEMFYI("unignore 424242")
assert(addon.scanGeneration == unignoreGeneration,
    "unignoring an unknown key should not claim a restore or rescan")
local printed = {}
local originalPrint = addon.Print
addon.Print = function(_, message) printed[#printed + 1] = message end
SlashCmdList.ITEMFYI("unignore")
addon.Print = originalPrint
assert(printed[1] and printed[1]:find("Usage: /ifyi unignore <key>", 1, true),
    "unignore without a key should explain its usage")

BattlePetTooltip.shown = true
addon.button.scripts.OnLeave(addon.button)
assert(not BattlePetTooltip.shown, "leaving the button must hide the battle-pet companion tooltip")

addon.button.scripts.OnEnter(addon.button)
assert(GameTooltip.bag == 0 and GameTooltip.slot == 4,
    "hovering should show the current bag item")

BattlePetTooltip.shown = true
local hideCountBeforeSwap = GameTooltip.hideCount or 0
addon:SetCandidate({
    key = "321",
    itemID = 321,
    name = "Next Container",
    icon = 2,
    count = 1,
    bag = 1,
    slot = 8,
    reason = "Openable container — click to open",
    secureMacro = "/use item:321",
}, 2)
assert(GameTooltip.owner == addon.button,
    "a candidate swap must keep ItemFYI's tooltip")
assert(GameTooltip.bag == 1 and GameTooltip.slot == 8,
    "a candidate swap while hovered must refresh the bag-item tooltip")
assert((GameTooltip.hideCount or 0) == hideCountBeforeSwap,
    "hovered swaps should rebuild the tooltip without hiding it")
local nextReasonFound = false
for _, line in ipairs(GameTooltip.lines) do
    if line == "Openable container — click to open" then
        nextReasonFound = true
    end
end
assert(nextReasonFound, "a candidate swap while hovered must refresh the reason line")
assert(not BattlePetTooltip.shown,
    "a candidate swap while hovered must hide leftover companion tooltips")

local firstCandidate = {
    key = "123",
    itemID = 123,
    name = "Test Container",
    icon = 1,
    count = 2,
    bag = 0,
    slot = 4,
    reason = "Openable container — click to open",
    secureMacro = "/use item:123",
}
addon:SetCandidate(firstCandidate, 3)

local externalHoverOwner = {}
GameTooltip.owner = externalHoverOwner
GameTooltip.bag, GameTooltip.slot = 9, 9
addon:SetCandidate({
    key = "321",
    itemID = 321,
    name = "Next Container",
    icon = 2,
    count = 1,
    bag = 1,
    slot = 8,
    reason = "Openable container — click to open",
    secureMacro = "/use item:321",
}, 1)
assert(GameTooltip.owner == externalHoverOwner
    and GameTooltip.bag == 9 and GameTooltip.slot == 9,
    "candidate swaps must not rewrite a tooltip owned by another UI element")

addon.candidates = {
    firstCandidate,
    { name = "Weathered Summons", reason = "Quest starter — click to begin", count = 1 },
    { name = "Dawncrest Satchel", reason = "Openable container — click to open", count = 4 },
}
addon:SetCandidate(firstCandidate, 3)
assert(addon.button.moreHit and addon.button.moreHit:IsShown(),
    "the +N corner should accept hover when other items are waiting")
addon.button.moreHit.scripts.OnEnter(addon.button.moreHit)
assert(GameTooltip.owner == addon.button.moreHit, "hovering +N should own the queue tooltip")
local queueText = table.concat(GameTooltip.lines, "\n")
assert(string.find(queueText, "Weathered Summons", 1, true)
    and string.find(queueText, "Dawncrest Satchel x4", 1, true)
    and string.find(queueText, "Quest starter — click to begin", 1, true),
    "hovering +N should list the other waiting items")
assert(not string.find(queueText, "Test Container", 1, true),
    "the queue tooltip should not repeat the current item")
addon.button.moreHit.scripts.OnLeave(addon.button.moreHit)
assert(GameTooltip.owner == nil, "leaving +N should hide the queue tooltip")
addon:SetCandidate(firstCandidate, 1)
assert(not addon.button.moreHit:IsShown(), "a single item should not keep the +N hover target")

addon:SetCandidate(firstCandidate, 3)
addon.button.scripts.OnEnter(addon.button)
BattlePetTooltip.shown = true
local stolenTooltipOwner = {}
GameTooltip.owner = stolenTooltipOwner
addon.button.scripts.OnLeave(addon.button)
assert(not BattlePetTooltip.shown,
    "leaving the button must hide the battle-pet tooltip even if GameTooltip already moved")
assert(GameTooltip.owner == stolenTooltipOwner,
    "leaving the button must not hide another frame's GameTooltip")

altDown = true
local merchantCountBeforeAlt = merchantCloseCount
addon.button.scripts.PreClick(addon.button, "LeftButton", true)
assert(addon.button.attributes.type1 == nil,
    "alt-click must clear the secure action before click-on-press")
assert(merchantCloseCount == merchantCountBeforeAlt,
    "alt-click must not close a merchant")
addon.button.scripts.PostClick(addon.button, "LeftButton", true)
addon.button.scripts.PostClick(addon.button, "LeftButton", false)
assert(addon.button.attributes.type1 == "macro" and addon.current and addon.current.itemID == 123,
    "releasing an alt-click must restore the action without consuming the item")
addon.button.IsMouseOver = function() return false end
addon.button.scripts.PreClick(addon.button, "LeftButton", true)
assert(addon.button.attributes.type1 == "macro" and not addon.suppressingSecureUse,
    "an Alt-modified key binding away from the button must still use the item")
addon.button.IsMouseOver = nil
altDown = false

addon.db.ignored["999"] = { name = "Ignored Gem" }
addon:RefreshSettingsPanel()
assert(string.find(addon.settingsPanel.ignoredStatus.text, "Ignored Gem", 1, true),
    "settings must list ignored item names")
local ignoredEntries = addon:GetIgnoredEntries()
assert(ignoredEntries[1] and ignoredEntries[1].key == "999" and ignoredEntries[1].name == "Ignored Gem",
    "ignored entries must keep the stored name")
addon.db.ignored["999"] = nil

addon:RefreshSettingsPanel()

addon.button.scripts.PostClick(addon.button, "LeftButton", true)
assert(addon.current and addon.current.itemID == 123,
    "mouse-down follow-up must wait for the release phase")

addon:SetCandidate({
    key = "456",
    itemID = 456,
    name = "Test Appearance",
    icon = 1,
    count = 1,
    bag = 2,
    slot = 7,
    reason = "Uncollected appearance — click to learn",
    secureMacro = "/stopmacro [combat]\n/use 2 7",
    secureBySlot = true,
}, 1)
eventFrame.scripts.OnEvent(eventFrame, "BAG_UPDATE", 2)
assert(addon.current == nil and not addon.button.shown,
    "a changed bag must invalidate a slot-targeted appearance action")

bagItem = {
    itemID = 789,
    name = "Test Warband Appearance",
    icon = 1,
    equipLocation = "INVTYPE_WEAPON",
}
addon:ScanBags("merchant safety test")
assert(addon.current and addon.current.itemID == 789 and addon.current.secureBySlot,
    "equippable appearance should be selected outside inventory-routing windows")

-- /ifyi why reports the result, each check and the live tooltip text.
local whyPrinted = {}
local printBeforeWhy = addon.Print
addon.Print = function(_, message) whyPrinted[#whyPrinted + 1] = message end
SlashCmdList.ITEMFYI("why |cffffffff|Hitem:789::::|h[Test Warband Appearance]|h|r")
SlashCmdList.ITEMFYI("why 555")
SlashCmdList.ITEMFYI("why")
addon.Print = printBeforeWhy
local whyText = table.concat(whyPrinted, "\n")
assert(whyText:find("Why: item:789 (789), bag 0 slot 1", 1, true), "why should name the item: " .. whyText)
assert(whyText:find("Result: transmog", 1, true), "why should report the category: " .. whyText)
assert(whyText:find("usable yes | red requirement no", 1, true), "why should list its checks: " .. whyText)
assert(whyText:find("Tooltip: use: add this appearance", 1, true), "why should show the tooltip: " .. whyText)
assert(whyText:find("Item 555 is not in your bags.", 1, true), "why should report a missing item")
assert(whyText:find("Usage: /ifyi why", 1, true), "why without an item should explain its usage")

-- Fail-safe item use: while a vendor or any inventory-routing window is
-- open, neither bag-slot nor item-ID actions may be armed, for mouse clicks
-- or the keybinding. ItemFYI does not close the vendor to use an item.
local function ButtonArmed()
    return addon.button.attributes.type1 ~= nil or addon.button.attributes.macrotext1 ~= nil
end

local function PressBinding(down)
    -- The binding clicks the secure button: PreClick, secure OnClick, PostClick.
    addon.button.scripts.PreClick(addon.button, "LeftButton", down)
    addon.button.scripts.PostClick(addon.button, "LeftButton", down)
end

local function ShowWindow(kind)
    if kind == "Merchant" then
        eventFrame.scripts.OnEvent(eventFrame, "MERCHANT_SHOW")
    else
        eventFrame.scripts.OnEvent(eventFrame, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
            Enum.PlayerInteractionType[kind])
    end
end

local function HideWindow(kind)
    if kind == "Merchant" then
        eventFrame.scripts.OnEvent(eventFrame, "MERCHANT_CLOSED")
    else
        eventFrame.scripts.OnEvent(eventFrame, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
            Enum.PlayerInteractionType[kind])
    end
end

local actionTypes = {
    { label = "bag-slot", equipLocation = "INVTYPE_WEAPON", macro = "/stopmacro [combat]\n/use 0 1" },
    { label = "item-ID", equipLocation = "", macro = "/use item:789" },
}
local windows = { "Merchant", "TradePartner", "Banker", "GuildBanker", "MailInfo",
    "Auctioneer", "ScrappingMachine", "VoidStorageBanker", "CharacterBanker", "AccountBanker" }

for _, actionType in ipairs(actionTypes) do
    bagItem.equipLocation = actionType.equipLocation
    addon:ScanBags("manual")
    assert(addon.current and addon.current.secureMacro == actionType.macro and ButtonArmed(),
        actionType.label .. " action should be armed with no window open")

    for _, kind in ipairs(windows) do
        local closesBefore = merchantCloseCount
        ShowWindow(kind)
        assert(addon:IsItemUseBlocked() and addon.current == nil and not ButtonArmed()
            and not addon.button.shown,
            ("%s must clear the %s action as soon as it opens"):format(kind, actionType.label))
        local generation = addon.scanGeneration
        PressBinding(true)
        PressBinding(false)
        assert(not ButtonArmed() and addon.current == nil,
            ("the keybinding must not re-arm a %s action at %s"):format(actionType.label, kind))
        assert(addon.scanGeneration == generation,
            "a key press on the empty button must not schedule an item-used rescan")
        assert(merchantCloseCount == closesBefore, "ItemFYI must not close the vendor itself")
        addon:ScanBags("BAG_UPDATE")
        assert(addon.current == nil and not ButtonArmed(),
            ("a rescan at %s must keep the %s action blocked"):format(kind, actionType.label))
        HideWindow(kind)
        assert(not addon:IsItemUseBlocked() and addon.current
            and addon.current.secureMacro == actionType.macro and ButtonArmed(),
            ("closing %s must restore the %s action"):format(kind, actionType.label))
    end
end

-- Overlapping windows: the action returns only after the last one closes,
-- and repeated open or close events neither stick nor rescan.
ShowWindow("Merchant")
ShowWindow("MailInfo")
ShowWindow("Banker")
HideWindow("Merchant")
HideWindow("Merchant")
assert(addon:IsItemUseBlocked() and addon.current == nil, "mail and bank remain open")
HideWindow("AccountBanker")
assert(addon:IsItemUseBlocked() and addon.current == nil, "the mailbox remains open")
local repeatGeneration = addon.scanGeneration
ShowWindow("MailInfo")
assert(addon.scanGeneration == repeatGeneration, "a repeated open must not rescan")
HideWindow("MailInfo")
assert(not addon:IsItemUseBlocked() and addon.current and ButtonArmed(),
    "closing the last window must restore the action")
local closeGeneration = addon.scanGeneration
HideWindow("MailInfo")
HideWindow("Merchant")
assert(addon.scanGeneration == closeGeneration and ButtonArmed(),
    "duplicate close events must be ignored")

-- Opening and closing windows refreshes the button only; it must not read
-- tooltips or rescan bags.
local tooltipReads = 0
local getBagItem = C_TooltipInfo.GetBagItem
C_TooltipInfo.GetBagItem = function(...)
    tooltipReads = tooltipReads + 1
    return getBagItem(...)
end
addon:ResetMetrics()
ShowWindow("Banker")
HideWindow("Banker")
ShowWindow("Merchant")
HideWindow("Merchant")
assert(tooltipReads == 0 and addon:GetMetrics().slotsInspected == 0,
    "interaction windows must not trigger tooltip reads or bag scans")
C_TooltipInfo.GetBagItem = getBagItem

-- The PreClick backstop strips a stale action out of combat, before the
-- secure handler of the same press runs.
ShowWindow("Merchant")
addon.button:SetAttribute("type1", "macro")
addon.button:SetAttribute("macrotext1", "/use item:789")
addon.button.scripts.PreClick(addon.button, "LeftButton", true)
assert(not ButtonArmed(), "PreClick must strip a stale action while a vendor is open")
addon.button.scripts.PostClick(addon.button, "LeftButton", true)
addon.button.scripts.PostClick(addon.button, "LeftButton", false)
assert(not ButtonArmed(), "PostClick must not restore the stripped action")
-- Alt-drag restore paths must not re-arm a blocked button either.
addon.suppressingSecureUse = true
addon.current = { secureMacro = "/use item:789" }
addon.button.scripts.PostClick(addon.button, "LeftButton", false)
assert(not ButtonArmed(), "an Alt-click release must not re-arm a blocked button")
addon.button.scripts.OnDragStop(addon.button)
assert(not ButtonArmed(), "finishing a drag must not re-arm a blocked button")
addon.current = nil
HideWindow("Merchant")
assert(ButtonArmed(), "the vendor closing must restore the action")

-- Combat: a window opened in combat cannot change the secure button. The
-- action is cleared as soon as combat ends if the window is still open.
inCombat = true
ShowWindow("Merchant")
assert(addon:IsItemUseBlocked() and addon.current and ButtonArmed(),
    "combat lockdown keeps the button unchanged")
addon.button.scripts.PreClick(addon.button, "LeftButton", true)
assert(ButtonArmed(), "PreClick must not touch the secure button in combat")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(addon.current == nil and not ButtonArmed() and not addon.button.shown,
    "leaving combat with a vendor open must clear the action immediately")
HideWindow("Merchant")
assert(addon.current and ButtonArmed(), "the vendor closing after combat must restore the action")
-- A window opened and closed within combat leaves nothing blocked afterwards.
inCombat = true
ShowWindow("Banker")
HideWindow("CharacterBanker")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(not addon:IsItemUseBlocked() and addon.current and ButtonArmed(),
    "a window opened and closed in combat must not leave the action blocked")

bagItem.equipLocation = "INVTYPE_WEAPON"
addon:ScanBags("manual")

eventFrame.scripts.OnEvent(eventFrame, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    Enum.PlayerInteractionType.Banker)
assert(addon:IsItemUseBlocked() and addon.current == nil,
    "bank interactions must suppress slot-targeted appearance actions")

eventFrame.scripts.OnEvent(eventFrame, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
    Enum.PlayerInteractionType.Banker)
assert(not addon:IsItemUseBlocked() and addon.current and addon.current.itemID == 789,
    "closing an inventory-routing interaction must restore appearance actions")

local snapshotCalls = 0
local originalGetBagItem = C_TooltipInfo.GetBagItem
C_TooltipInfo.GetBagItem = function(...)
    snapshotCalls = snapshotCalls + 1
    return originalGetBagItem(...)
end
addon:InvalidateScanCache()
addon:ScanBags("BAG_UPDATE")
local afterBagScan = snapshotCalls
addon:ScanBags("BAG_UPDATE")
assert(snapshotCalls == afterBagScan,
    "unchanged bag slots should reuse tooltip snapshots")
addon:ScanBags("PLAYER_LOOT_SPEC_UPDATED")
assert(snapshotCalls == afterBagScan,
    "loot spec changes should reuse tooltip snapshots")
addon:ScanBags("settings changed")
assert(snapshotCalls == afterBagScan,
    "filter-only scans should reuse tooltip snapshots")
appearanceCollected = true
addon:ScanBags("BAG_UPDATE")
assert(snapshotCalls == afterBagScan,
    "unchanged inventory should not refetch tooltips")
assert(addon.current and addon.current.itemID == 789,
    "an unrelated bag reconcile must not rebuild live eligibility")
addon:ScanBags("collection:transmog")
assert(snapshotCalls == afterBagScan,
    "learning an appearance should not refetch unrelated tooltips")
assert(addon.current == nil,
    "collected appearances must be dropped even when the slot snapshot is cached")
appearanceCollected = false
addon:ScanBags("login")
assert(snapshotCalls > afterBagScan, "login should refetch bag tooltips")
C_TooltipInfo.GetBagItem = originalGetBagItem

local generation = addon.scanGeneration
eventFrame.scripts.OnEvent(eventFrame, "UNIT_QUEST_LOG_CHANGED", "target")
assert(addon.scanGeneration == generation,
    "other-unit quest log changes must not scan")
eventFrame.scripts.OnEvent(eventFrame, "UNIT_QUEST_LOG_CHANGED", "player")
assert(addon.scanGeneration == generation,
    "player quest log changes must not scan unless a watched completion quest flipped")
eventFrame.scripts.OnEvent(eventFrame, "QUEST_TURNED_IN", 12345)
assert(addon.scanGeneration == generation,
    "currency-only world quest turn-ins must not rescan bags")
completedQuests[95127] = true
eventFrame.scripts.OnEvent(eventFrame, "QUEST_TURNED_IN", 95127)
assert(addon.scanGeneration > generation,
    "treatise weekly completion quests must rescan")
generation = addon.scanGeneration
completedQuests[83730] = true
eventFrame.scripts.OnEvent(eventFrame, "UNIT_QUEST_LOG_CHANGED", "player")
assert(addon.scanGeneration > generation,
    "player quest log changes must rescan when a watched completion quest flips")
generation = addon.scanGeneration
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOOT_SPEC_UPDATED")
assert(addon.scanGeneration > generation,
    "loot spec changes must rescan")

-- The settings button asks before wiping the permanent ignore list.
addon.db.ignored["998"] = { name = "Kept Gem" }
StaticPopupDialogs = {}
local shownPopup
StaticPopup_Show = function(name) shownPopup = name end
addon.settingsPanel.clearIgnored.scripts.OnClick(addon.settingsPanel.clearIgnored)
assert(shownPopup == "ITEMFYI_CLEAR_IGNORED", "clearing ignores from settings must ask first")
assert(addon.db.ignored["998"], "the ignore list must survive until the player confirms")
StaticPopupDialogs.ITEMFYI_CLEAR_IGNORED.OnAccept()
assert(next(addon.db.ignored) == nil, "confirming must clear the ignore list")
StaticPopupDialogs, StaticPopup_Show = nil, nil

-- Button cooldown sweep, combat dimming, and quiet right-click skips use
-- hand-built candidates on an otherwise empty, unblocked button.
inCombat = false
bagItem = nil
addon:ScanBags("login")
wipe(addon.itemUseBlocks)
addon.scanPending = false
local button = addon.button
local cooldown = button.cooldown
assert(cooldown and button.Cooldown == cooldown, "the button should have a standard cooldown frame")

local itemCooldowns, slotCooldowns = {}, {}
local cooldownReads = 0
local function CooldownResult(entry)
    if entry == "nothing" then
        return
    end
    if entry then
        return entry[1], entry[2], entry[3]
    end
    return 0, 0, 1
end
C_Container.GetItemCooldown = function(itemID)
    cooldownReads = cooldownReads + 1
    return CooldownResult(itemCooldowns[itemID])
end
C_Container.GetContainerItemCooldown = function(bag, slot)
    cooldownReads = cooldownReads + 1
    return CooldownResult(slotCooldowns[bag .. ":" .. slot])
end

local combatAttributeWrites = 0
local originalSetAttribute = button.SetAttribute
button.SetAttribute = function(self, key, value)
    if inCombat then
        combatAttributeWrites = combatAttributeWrites + 1
    end
    return originalSetAttribute(self, key, value)
end

local function ItemCandidate()
    return {
        key = "900", itemID = 900, name = "Reputation Token", icon = 1, count = 1,
        bag = 0, slot = 1, category = "progress", reason = "Reputation token — click to use",
        secureMacro = "/use item:900", secureBySlot = false, blockedInCombat = false,
    }
end
local function CageCandidate()
    return {
        key = "pet:5", itemID = 82800, name = "Pet Cage", icon = 1, count = 1,
        bag = 2, slot = 7, category = "pet", reason = "Uncollected battle pet — click to learn",
        secureMacro = "/stopmacro [combat]\n/use 2 7", secureBySlot = true, blockedInCombat = true,
    }
end

itemCooldowns[900] = { 100, 2, 1 }
addon:SetCandidate(ItemCandidate(), 1)
assert(cooldown.cooldownStart == 100 and cooldown.cooldownDuration == 2,
    "an item-ID action should show its item cooldown")

slotCooldowns["2:7"] = { 200, 5, 1 }
itemCooldowns[82800] = { 300, 9, 1 }
addon:SetCandidate(CageCandidate(), 1)
assert(cooldown.cooldownStart == 200 and cooldown.cooldownDuration == 5,
    "a slot-targeted action should show the targeted slot's cooldown")

for _, fixture in ipairs({
    { value = nil, message = "no cooldown" },
    { value = { 100, 2, 0 }, message = "a cooldown that has not started" },
    { value = "nothing", message = "a cooldown query that returns nothing" },
    { value = { 100, 0, 1 }, message = "a zero-length cooldown" },
}) do
    itemCooldowns[900] = fixture.value
    addon:SetCandidate(ItemCandidate(), 1)
    assert(cooldown.cooldownStart == nil, fixture.message .. " must not show an overlay")
end

itemCooldowns[900] = { 100, 2, 1 }
issecretvalue = function() return true end
addon:SetCandidate(ItemCandidate(), 1)
assert(cooldown.cooldownStart == nil, "secret cooldown values must not show an overlay")
issecretvalue = nil

itemCooldowns[900] = nil
addon:SetCandidate(ItemCandidate(), 1)
itemCooldowns[900] = { 150, 2, 1 }
eventFrame.scripts.OnEvent(eventFrame, "BAG_UPDATE_COOLDOWN")
assert(cooldown.cooldownStart == 150, "BAG_UPDATE_COOLDOWN should refresh the sweep")

addon:SetCandidate(nil, 0)
assert(cooldown.cooldownStart == nil, "an empty button must clear the sweep")
local readsBefore = cooldownReads
eventFrame.scripts.OnEvent(eventFrame, "BAG_UPDATE_COOLDOWN")
assert(cooldownReads == readsBefore, "an empty button must not read cooldowns")

EditModeManagerFrame.editModeActive = true
addon:SetCandidate(ItemCandidate(), 1)
addon:SetCandidate(nil, 0)
assert(button.shown and cooldown.cooldownStart == nil,
    "the Edit Mode placeholder must not show a sweep")
EditModeManagerFrame.editModeActive = false

-- In combat a running sweep is left alone and refreshed once combat ends.
addon:SetCandidate(ItemCandidate(), 1)
assert(cooldown.cooldownStart == 150, "the sweep should be set before combat")
inCombat = true
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_DISABLED")
itemCooldowns[900] = { 400, 2, 1 }
eventFrame.scripts.OnEvent(eventFrame, "BAG_UPDATE_COOLDOWN")
assert(cooldown.cooldownStart == 150 and addon.cooldownRefreshPending,
    "cooldown changes in combat must wait until combat ends")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(cooldown.cooldownStart == 400 and not addon.cooldownRefreshPending,
    "leaving combat should refresh a deferred sweep")

-- Dimming follows the action's combat block, not the item type.
local icon = button.icon
addon:SetCandidate(CageCandidate(), 1)
inCombat = true
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_DISABLED")
assert(icon.desaturated == true, "a slot action that stops in combat should dim in combat")
eventFrame.scripts.OnEvent(eventFrame, "BAG_UPDATE_COOLDOWN")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(icon.desaturated == false, "leaving combat should restore the icon")

local unblockedCage = CageCandidate()
unblockedCage.blockedInCombat = false
addon:SetCandidate(unblockedCage, 1)
inCombat = true
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_DISABLED")
assert(icon.desaturated == false, "dimming must follow the combat block, not the item")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")

addon:SetCandidate(ItemCandidate(), 1)
inCombat = true
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_DISABLED")
assert(icon.desaturated == false, "an item-ID action must not dim in combat")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")

icon.desaturated = true
addon:SetCandidate(ItemCandidate(), 1)
assert(icon.desaturated == false, "a new action out of combat must reset the icon")
assert(combatAttributeWrites == 0, "cooldown and dimming updates must not touch secure attributes in combat")
button.SetAttribute = originalSetAttribute

-- Right-click skips are quiet; permanent ignores and /ifyi skip still print.
local skipPrints = {}
local savedPrint = addon.Print
addon.Print = function(_, message) skipPrints[#skipPrints + 1] = message end
addon:SetCandidate(ItemCandidate(), 1)
button.scripts.PostClick(button, "RightButton", false)
assert(addon.sessionSkipped["900"] and #skipPrints == 0, "right-click skips must not print")
addon.sessionSkipped["900"] = nil
addon:SetCandidate(ItemCandidate(), 1)
SlashCmdList.ITEMFYI("skip")
assert(#skipPrints == 1 and skipPrints[1]:find("Skipped Reputation Token", 1, true),
    "/ifyi skip should still confirm the skip")
addon.sessionSkipped["900"] = nil
local savedControl = IsControlKeyDown
IsControlKeyDown = function() return true end
addon:SetCandidate(ItemCandidate(), 1)
button.scripts.PostClick(button, "RightButton", false)
IsControlKeyDown = savedControl
assert(#skipPrints == 2 and skipPrints[2]:find("/ifyi unignore 900", 1, true),
    "a permanent ignore must still print its restore key")
addon.db.ignored["900"] = nil
addon.Print = savedPrint

-- A use disarms the button until the rescan re-arms it, so spamming the
-- binding cannot use an item that is already gone or still being used.
local savedScheduleScan = addon.ScheduleScan
local scheduledReason
addon.ScheduleScan = function(_, reason) scheduledReason = reason end
addon:SetCandidate(ItemCandidate(), 1)
addon.rebuildNeeded = false
button.scripts.PostClick(button, "LeftButton", true)
assert(ButtonArmed(), "the press phase must not disarm the button")
button.scripts.PostClick(button, "LeftButton", false)
assert(not ButtonArmed(), "a use must disarm the button until the rescan")
assert(addon.rebuildNeeded and scheduledReason == "item used",
    "a use must schedule a rescan that re-arms the button")
addon.ScheduleScan = savedScheduleScan
addon:SetCandidate(ItemCandidate(), 1)
inCombat = true
button.scripts.PostClick(button, "LeftButton", false)
assert(ButtonArmed(), "a use in combat must not touch the secure button")
inCombat = false
addon:SetCandidate(nil, 0)
C_Container.GetItemCooldown, C_Container.GetContainerItemCooldown = nil, nil

print("load and secure-button smoke test passed")
