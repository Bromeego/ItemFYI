_G = _G or _ENV

local tooltipText = ""
local tooltipLines
local itemData = {}
local itemUsable = true

C_Item = {
    GetItemInfo = function(itemID)
        -- 4242 is the unloaded-item probe used by BuildContext tests.
        if itemID == 4242 then
            return nil
        end
        local data = assert(itemData[itemID], "missing test item " .. tostring(itemID))
        return data.name, "item:" .. itemID, 1, 1, 1, data.itemType, data.itemSubType,
            1, "", data.icon or 1, 0, data.classID, data.subclassID
    end,
    GetItemInfoInstant = function() end,
    IsUsableItem = function() return itemUsable end,
    RequestLoadItemDataByID = function() end,
}

local containerQuestID
local containerQuestInfo
C_Container = {
    GetContainerItemID = function() return nil end,
    GetContainerItemLink = function(_, _, itemID) return itemID and ("item:" .. itemID) end,
    GetContainerItemQuestInfo = function()
        if containerQuestInfo ~= nil then
            return containerQuestInfo
        end
        if not containerQuestID then
            return false, nil, false
        end
        return true, containerQuestID, false
    end,
}

C_TooltipInfo = {
    GetBagItem = function()
        return { lines = tooltipLines or { { leftText = tooltipText } } }
    end,
}

C_MountJournal = {
    GetMountFromItem = function(itemID) return itemID == 101 and 9001 or nil end,
    GetMountInfoByID = function()
        return "Test Mount", 1, 1, false, true, 1, false, false, nil, false, false
    end,
}

C_ToyBox = {
    GetToyInfo = function(itemID) return itemID == 102 and "Test Toy" or nil end,
    IsToyKnown = function() return false end,
}

C_PetJournal = {
    GetNumCollectedInfo = function(speciesID)
        if speciesID == 555 then
            return 0, 1
        end
        return 0, 3
    end,
    GetPetInfoByItemID = function(itemID)
        if itemID == 271185 then
            return "Emberlyn", 1, 1, 262985, nil, nil, nil, nil, nil, nil, nil, 1, 555
        end
        return nil
    end,
}

local completedQuests = {}
local activeQuests = {}
C_QuestLog = {
    IsQuestFlaggedCompleted = function(questID)
        return completedQuests[questID] == true
    end,
    IsOnQuest = function(questID)
        return activeQuests[questID] == true
    end,
}

PlayerHasToy = function() return false end
C_TransmogCollection = {
    PlayerHasTransmogByItemInfo = function(itemID)
        return itemID == 1234
    end,
}
Enum = {
    ItemClass = { Recipe = 9, Miscellaneous = 15, Battlepet = 17 },
    ItemMiscellaneousSubclass = { CompanionPet = 2 },
    TooltipDataType = { Item = 0, BattlePet = 6, CompanionPet = 9 },
}
local fishingSkill = 200
GetProfessions = function() return nil, nil, nil, 4 end
GetProfessionInfo = function(professionIndex)
    if professionIndex == 4 then
        return "Fishing", nil, fishingSkill, 300
    end
end

local addon = {}
assert(loadfile("Rules.lua"))("ItemFYI", addon)
assert(loadfile("Detection.lua"))("ItemFYI", addon)

local function Context(itemID, fields)
    fields = fields or {}
    fields.itemID = itemID
    fields.bag = fields.bag or 0
    fields.slot = fields.slot or 1
    fields.link = fields.link or ("item:" .. itemID)
    fields.itemType = fields.itemType or "Miscellaneous"
    fields.itemSubType = fields.itemSubType or "Other"
    return fields
end

local requestedID
local originalRequest = C_Item.RequestLoadItemDataByID
C_Item.RequestLoadItemDataByID = function(itemID)
    requestedID = itemID
end
assert(addon:BuildContext(0, 1, { itemID = 4242 }) == nil,
    "unloaded items should not build a context")
assert(requestedID == 4242, "unloaded items should request item data")
assert(addon.pendingItemLoads and addon.pendingItemLoads[4242] == true,
    "unloaded items should be remembered for a later rescan")
assert(addon:ShouldRescanForLoadedItem(19019, true) == false,
    "unrelated item loads must not request a bag rescan")
assert(addon:ShouldRescanForLoadedItem(4242, false) == false
    and addon.pendingItemLoads[4242] == true,
    "a failed requested load should wait for a later success")
assert(addon:ShouldRescanForLoadedItem(4242, true) == true,
    "a previously requested item load should request a bag rescan")
C_Item.RequestLoadItemDataByID = originalRequest

addon.useScanCache = true
local snapshotCalls = 0
local originalGetBagItem = C_TooltipInfo.GetBagItem
C_TooltipInfo.GetBagItem = function(...)
    snapshotCalls = snapshotCalls + 1
    return originalGetBagItem(...)
end
tooltipText = "Use: Open the satchel."
local firstSnapshot = addon:GetTooltipSnapshot(Context(100, {
    hasLoot = true,
    bag = 1,
    slot = 2,
    stackCount = 1,
}))
local afterFirst = snapshotCalls
local secondSnapshot = addon:GetTooltipSnapshot(Context(100, {
    hasLoot = true,
    bag = 1,
    slot = 2,
    stackCount = 1,
}))
assert(snapshotCalls == afterFirst, "unchanged bag slots should reuse tooltip snapshots")
assert(firstSnapshot.text == secondSnapshot.text,
    "cached tooltip snapshots should keep the original text")
addon:GetTooltipSnapshot(Context(100, {
    hasLoot = true,
    bag = 1,
    slot = 2,
    stackCount = 2,
}))
assert(snapshotCalls > afterFirst, "stack changes should refresh the tooltip snapshot")
addon:InvalidateScanCache()
addon:GetTooltipSnapshot(Context(100, {
    hasLoot = true,
    bag = 1,
    slot = 2,
    stackCount = 2,
}))
assert(snapshotCalls > afterFirst + 1, "invalidating the scan cache should refetch tooltips")

addon:GetTooltipSnapshot(Context(200, {
    hasLoot = true,
    bag = 5,
    slot = 2,
    stackCount = 1,
}))
addon:InvalidateScanCacheForItem(100)
local afterItemInvalidate = snapshotCalls
addon:GetTooltipSnapshot(Context(100, {
    hasLoot = true,
    bag = 1,
    slot = 2,
    stackCount = 2,
}))
assert(snapshotCalls > afterItemInvalidate,
    "using an item should refresh other copies of that item ID")
addon:GetTooltipSnapshot(Context(200, {
    hasLoot = true,
    bag = 5,
    slot = 2,
    stackCount = 1,
}))
assert(snapshotCalls == afterItemInvalidate + 1,
    "invalidating one item ID should keep other slot snapshots")
C_TooltipInfo.GetBagItem = originalGetBagItem
addon.useScanCache = nil
tooltipText = ""

addon.useScanCache = true
addon:InvalidateScanCache()
local incompleteCalls = 0
C_TooltipInfo.GetBagItem = function()
    incompleteCalls = incompleteCalls + 1
    return { lines = {} }
end
local incomplete = addon:GetTooltipSnapshot(Context(140, {
    bag = 4,
    slot = 8,
    stackCount = 1,
}))
assert(incomplete.complete == false, "empty tooltip data must be marked incomplete")
local afterIncomplete = incompleteCalls
addon:GetTooltipSnapshot(Context(140, {
    bag = 4,
    slot = 8,
    stackCount = 1,
}))
assert(incompleteCalls > afterIncomplete, "incomplete tooltips must not be cached as valid")
tooltipText = "Companion Curio"
local nameOnlyCalls = incompleteCalls
C_TooltipInfo.GetBagItem = function()
    incompleteCalls = incompleteCalls + 1
    return { lines = { { leftText = tooltipText } } }
end
local nameOnly = addon:GetTooltipSnapshot(Context(113, {
    bag = 6,
    slot = 1,
    stackCount = 1,
}))
assert(nameOnly.complete == false, "name-only tooltips must wait for their Use: line")
addon:GetTooltipSnapshot(Context(113, {
    bag = 6,
    slot = 1,
    stackCount = 1,
}))
assert(incompleteCalls > nameOnlyCalls, "name-only tooltips must not be cached as valid")

-- Curios can arrive with a fully populated multi-line tooltip, except for
-- the collection Use: line. Treat that as incomplete rather than permanently
-- caching it as an inert item; the next bounded scan retry can then see it.
addon:InvalidateScanCache()
local curioContext = {
    bag = 6, slot = 2, stackCount = 1, name = "Ouroboric Curse",
    itemSubType = "Other",
}
tooltipText = "Ouroboric Curse\nCombat Curio\nRank 5/5\nSoulbound\nWhen any player's health falls below 50%..."
local curioCallsBefore = incompleteCalls
local curioPartial = addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 2, stackCount = 1, name = curioContext.name,
}))
assert(curioPartial.complete == false,
    "multi-line Curios missing their Use: line must be retried")
tooltipText = tooltipText .. "\nUse: Add this Curio to your companion's collection."
local curioComplete = addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 2, stackCount = 1, name = curioContext.name,
}))
assert(incompleteCalls == curioCallsBefore + 2 and curioComplete.complete == true,
    "Curio should be re-read once the collection action loads")
local curioCategory = addon:ClassifyItem(Context(113, {
    bag = 6, slot = 2, stackCount = 1, name = curioContext.name,
}))
assert(curioCategory == "curio", "fully loaded Ouroboric Curse should be actionable")

-- Collected Curios should not trigger additional polling.
addon:InvalidateScanCache()
tooltipText = "Ouroboric Curse\nCombat Curio\nAlready known"
local curioKnown = addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 2, stackCount = 1, name = curioContext.name,
}))
assert(curioKnown.complete == true, "known Curios should not be retried")

-- The Consumable Curio subclasses identify Curios without the English type
-- name; other consumables must not start waiting for a Curio action.
addon:InvalidateScanCache()
tooltipText = "Ouroboric Curse\nRank 5/5\nSoulbound"
assert(addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 3, name = "Ouroboric Curse", itemSubType = "Other", classID = 0, subclassID = 11,
})).complete == false, "a Combat Curio class item missing its Use: line must be retried")
addon:InvalidateScanCache()
assert(addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 4, name = "Ouroboric Curse", itemSubType = "Other", classID = 0, subclassID = 10,
})).complete == false, "a Utility Curio class item missing its Use: line must be retried")
addon:InvalidateScanCache()
tooltipText = "Healing Potion\nPotion\nRestores health."
assert(addon:GetTooltipSnapshot(Context(1113, {
    bag = 6, slot = 5, name = "Healing Potion", classID = 0, subclassID = 1,
})).complete == true, "other consumables must not wait for a Curio action")
addon:InvalidateScanCache()
tooltipText = "Ouroboric Curse\nAlready known"
assert(addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 6, name = "Ouroboric Curse", classID = 0, subclassID = 11,
})).complete == true, "a known Curio class item must not be retried")
addon:InvalidateScanCache()
tooltipText = "Ouroboric Curse\nCombat Curio\nUse: Gain a test buff."
assert(addon:GetTooltipSnapshot(Context(113, {
    bag = 6, slot = 7, name = "Ouroboric Curse", itemSubType = "Combat Curio", classID = 0, subclassID = 11,
})).complete == false, "English Curios must still wait for the collection phrase")
assert(addon:ClassifyItem(Context(113, {
    bag = 6, slot = 8, name = "Ouroboric Curse", itemSubType = "Combat Curio", classID = 0, subclassID = 11,
})) == nil, "an English Curio without the collection phrase must not be offered")

for _, fields in ipairs({
    { itemType = "Decor" },
    { itemType = "Housing Decor" },
    { itemType = "Housing", itemSubType = "Housing Decor" },
    { itemSubType = "Decoration" },
}) do
    addon:InvalidateScanCache()
    tooltipText = "Test Decor\nWarbound\nLearned."
    assert(addon:GetTooltipSnapshot(Context(278245, fields)).complete == false,
        "decor metadata must trigger retries even before the tooltip type line loads")
end
for _, fixture in ipairs({
    { text = "Housing Dye\nUsed to recolour housing decor.", itemType = "Housing", itemSubType = "Dye" },
    { text = "Crafting Reagent\nUsed to craft housing decor.", itemType = "Trade Goods" },
    { text = "Housing Decor\nUse: Add this Decor to your House Chest.\nLearned." },
    { text = "Housing Decor\nAlready known" },
}) do
    addon:InvalidateScanCache()
    tooltipText = fixture.text
    assert(addon:GetTooltipSnapshot(Context(278245, fixture)).complete == true,
        "complete decor, dyes, and decor flavour text must not trigger retries")
end
C_TooltipInfo.GetBagItem = originalGetBagItem
addon.useScanCache = nil
tooltipText = ""

local category = addon:ClassifyItem(Context(280732))
assert(category == "container", "explicit Mistcrest rule failed")

tooltipText = "Use: Gut the Shimmersiren. You monster."
category = addon:ClassifyItem(Context(238378))
assert(category == "profession", "generic single-item gutting action failed")

itemUsable = false
category = addon:ClassifyItem(Context(238378))
assert(category == nil, "an unusable single-item gutting action should remain hidden")
itemUsable = true

tooltipText = "Use: Salvage what you can from the Rimefin Tuna."
category = addon:ClassifyItem(Context(199346))
assert(category == "profession", "generic single-item salvage action failed")

tooltipText = "Use: Disenchant this item to produce Soothsayer's Dust."
category = addon:ClassifyItem(Context(72018, { itemType = "Quest" }))
assert(category == "profession", "bag-item disenchant-to-produce actions should be processed")

itemUsable = false
category = addon:ClassifyItem(Context(72018, { itemType = "Quest" }))
assert(category == nil, "an unusable disenchant-to-produce action should remain hidden")
itemUsable = true

tooltipText = "Can be disenchanted."
category = addon:ClassifyItem(Context(72019, { itemType = "Weapon", equipLocation = "INVTYPE_WEAPON" }))
assert(category == nil, "ordinary disenchantable gear must not be treated as a processing action")

local macro, secureBySlot = addon:BuildSecureUse(Context(201, {
    bag = 2,
    slot = 7,
    equipLocation = "INVTYPE_WEAPON",
}), "transmog")
assert(macro == "/stopmacro [combat]\n/use 2 7" and secureBySlot,
    "equippable appearance tokens must use their current bag slot")

macro, secureBySlot = addon:BuildSecureUse(Context(202, { bag = 3, slot = 5 }), "container")
assert(macro == "/use item:202" and not secureBySlot,
    "containers must continue resolving by item ID")

-- The combat flag must match the macro itself on every action path, so the
-- button dims exactly the actions that /stopmacro [combat] prevents.
for _, fixture in ipairs({
    { id = 82800, category = "pet", blocked = true },
    { id = 201, category = "transmog", fields = { equipLocation = "INVTYPE_WEAPON" }, blocked = true },
    { id = 203, category = "transmog", blocked = false },
    { id = 204, category = "pet", blocked = false },
    { id = 205, category = "container", blocked = false },
    { id = 206, category = "mount", blocked = false },
    { id = 207, category = "recipe", blocked = false },
    { id = 208, category = "quest", blocked = false },
}) do
    local fields = fixture.fields or {}
    fields.bag, fields.slot = 2, 7
    local fixtureMacro, _, blockedInCombat = addon:BuildSecureUse(Context(fixture.id, fields), fixture.category)
    local macroStops = string.find(fixtureMacro, "/stopmacro [combat]", 1, true) ~= nil
    assert(blockedInCombat == fixture.blocked and blockedInCombat == macroStops,
        ("%s item %d: the combat flag must match its macro"):format(fixture.category, fixture.id))
end

tooltipText = "Use: Combine 2 Fractured Sparks of Starlight with 0 Valorstones "
    .. "to create a Spark of Starlight."
category = addon:ClassifyItem(Context(231757, { stackCount = 1 }))
assert(category == nil, "a single Fractured Spark of Starlight should not be actionable")

category = addon:ClassifyItem(Context(231757, { stackCount = 2 }))
assert(category == "container", "two Fractured Sparks of Starlight should be actionable")

category = addon:ClassifyItem(Context(231757, { stackCount = 1, totalCount = 2 }))
assert(category == "container", "split Fractured Spark stacks should use their bag total")

itemUsable = false
category = addon:ClassifyItem(Context(231757, { stackCount = 2 }))
assert(category == nil, "Fractured Sparks should remain hidden when their conversion is unusable")
itemUsable = true

tooltipText = "Use: Combine 10 Bloom Baubles to create an Aquarius Bloom."
category = addon:ClassifyItem(Context(118, { stackCount = 9, totalCount = 9 }))
assert(category == nil, "a numeric stack conversion should remain hidden below its tooltip threshold")

category = addon:ClassifyItem(Context(118, { stackCount = 6, totalCount = 10 }))
assert(category == "container", "numeric stack conversions should use their whole-bag count")

itemUsable = false
category = addon:ClassifyItem(Context(118, { stackCount = 10, totalCount = 10 }))
assert(category == nil, "an unusable numeric stack conversion should remain hidden")
itemUsable = true

tooltipText = "Use: Combine the Ace through Eight to create a deck."
category = addon:ClassifyItem(Context(119, { stackCount = 8, totalCount = 8 }))
assert(category == nil, "distinct multi-part combines must not be treated as stack thresholds")

tooltipText = "Use: Combine two fragments to create a Champion Venom-Cursed item "
    .. "for your specialization."
category = addon:ClassifyItem(Context(279382, { stackCount = 1 }))
assert(category == nil, "single Venom-Cursed Fragment should not be actionable")

category = addon:ClassifyItem(Context(279382, { stackCount = 2 }))
assert(category == "container", "two Venom-Cursed Fragments should be actionable")

category = addon:ClassifyItem(Context(279382, { stackCount = 1, totalCount = 2 }))
assert(category == "container", "split Venom-Cursed Fragment stacks should use their bag total")

tooltipText = "Heroic Soul Fragment\nSoulbound\nUse: Combine three fragments to obtain a random Hero 2/6 piece of equipment. (5 Sec Cooldown)"
for _, count in ipairs({ 2, 3, 4 }) do
    category, reason = addon:ClassifyItem(Context(999902, { stackCount = count }))
    if count < 3 then
        assert(category == nil, "Heroic Soul Fragments must stay hidden below three")
    else
        assert(category == "container" and reason == "Stack of 3 ready — click to combine",
            "Heroic Soul Fragments must appear at and above three")
    end
end
category = addon:ClassifyItem(Context(999902, { stackCount = 1, totalCount = 3 }))
assert(category == "container", "Heroic Soul Fragments should use the whole-bag total")
itemUsable = false
category = addon:ClassifyItem(Context(999902, { stackCount = 3 }))
assert(category == nil, "unusable Heroic Soul Fragment conversions must stay hidden")
itemUsable = true
tooltipLines = {
    { leftText = tooltipText },
    { leftText = "Requires Level 80", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(999902, { stackCount = 3 }))
assert(category == nil, "restricted Heroic Soul Fragment conversions must stay hidden")
tooltipLines = nil

tooltipText = "Use: Combine many fragments to obtain a mystery item."
category = addon:ClassifyItem(Context(999902, { stackCount = 99 }))
assert(category == nil, "obtain wording must still require a known quantity")

tooltipText = "Combine three fragments to obtain a random piece of equipment."
category = addon:ClassifyItem(Context(999902, { stackCount = 3 }))
assert(category == nil, "obtain flavour text without a Use action must stay hidden")

tooltipText = "Use: Combine many fragments to create a mystery item."
category = addon:ClassifyItem(Context(120, { stackCount = 99, totalCount = 99 }))
assert(category == nil, "unknown combine quantities must not invent a stack threshold")

tooltipText = "Use: Combine one rune with one catalyst to create a sigil."
category = addon:ClassifyItem(Context(121, { stackCount = 1, totalCount = 1 }))
assert(category == nil, "single-item dependency recipes must not become stack conversions")

-- Multi-part named combines, e.g. Sinew Thread for Prepared Incense.
itemData[5001] = { name = "Sinew Thread" }
itemData[5002] = { name = "Bundle of Herbs" }
itemData[5003] = { name = "Bundle of Dried Cedar Twigs" }
itemData[5004] = { name = "Ceremonial Flint and Tinder" }
tooltipText = "Sinew Thread\nQuest Item\nUnique\nUse: Combine a Bundle of Herbs, a Bundle of "
    .. "Dried Cedar Twigs, Sinew Thread, and Ceremonial Flint and Tinder to create Prepared Incense."
addon.itemTotals = { [5001] = 1, [5002] = 1, [5003] = 1 }
local incenseContext = Context(5001, { name = "Sinew Thread", stackCount = 1 })
category = addon:ClassifyItem(incenseContext)
assert(category == nil, "named combines must stay hidden while a part is missing")
assert(incenseContext.dependsOnBagContents == true,
    "named combines must be rechecked when other bag items change")

addon.itemTotals[5004] = 1
incenseContext = Context(5001, { name = "Sinew Thread", stackCount = 1 })
category, reason = addon:ClassifyItem(incenseContext)
assert(category == "container" and reason == "All parts ready — click to combine",
    "named combines must appear once every part, including names with 'and', is carried")
assert(incenseContext.uniqueKey and incenseContext.uniqueKey:find("^combine:"),
    "each part of one combine should share a single action")

itemUsable = false
category = addon:ClassifyItem(Context(5001, { name = "Sinew Thread", stackCount = 1 }))
assert(category == nil, "unusable named combines must stay hidden")
itemUsable = true

tooltipText = "Use: Combine Bundle of Herbs and Sinew Thread to create Incense."
category = addon:ClassifyItem(Context(5001, { name = "Sinew Thread", stackCount = 1 }))
assert(category == "container", "two-part 'X and Y' combines should be recognised")

tooltipText = "Use: Combine a Bundle of Herbs and Bundle of Dried Cedar Twigs to create Incense."
category = addon:ClassifyItem(Context(5001, { name = "Sinew Thread", stackCount = 1 }))
assert(category == nil, "a named combine must list the item itself")
addon.itemTotals = nil

-- WoW: Forever Waylaid crates filled with any one listed bundle.
itemData[6001] = { name = "Linen Cloth" }
itemData[6002] = { name = "Light Leather" }
itemData[6003] = { name = "Linen Cloth" }
local crateText = "Waylaid Crate: Apprentice Textiles\nUse: Fill the crate with any bundle from "
    .. "the following list:\n- 40 Linen Cloth\n- 20 Light Leather\nRequires Level 10\n"
    .. "\"Drop\""
tooltipText = crateText
addon.itemTotals = { [6001] = 39, [6002] = 19 }
local crateContext = Context(6100, { name = "Waylaid Crate: Apprentice Textiles" })
category = addon:ClassifyItem(crateContext)
assert(category == nil, "a Waylaid crate must stay hidden without a full bundle")
assert(crateContext.dependsOnBagContents == true,
    "a Waylaid crate must be rechecked when other bag items change")

addon.itemTotals = { [6001] = 39, [6003] = 1 }
category, reason = addon:ClassifyItem(Context(6100, { name = "Waylaid Crate" }))
assert(category == "container" and reason == "Bundle ready — click to fill crate",
    "a Waylaid crate must count every stack of a bundle item")

addon.itemTotals = { [6002] = 20 }
category = addon:ClassifyItem(Context(6100, { name = "Waylaid Crate" }))
assert(category == "container", "any one listed bundle should fill a Waylaid crate")

itemUsable = false
category = addon:ClassifyItem(Context(6100, { name = "Waylaid Crate" }))
assert(category == nil, "an unusable Waylaid crate must stay hidden")
itemUsable = true

tooltipText = nil
tooltipLines = {
    { leftText = "Use: Fill the crate with any bundle from the following list:\n- 20 Light Leather",
        leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Level 10", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(6100, { name = "Waylaid Crate" }))
assert(category == nil, "a Waylaid crate above the player's level must stay hidden")
tooltipLines = nil
addon.itemTotals = nil

category = addon:ClassifyItem(Context(268650, { stackCount = 4 }))
assert(category == nil, "four Ascendant Voidshards should not be actionable")

category = addon:ClassifyItem(Context(268650, { stackCount = 5 }))
assert(category == "container", "five Ascendant Voidshards should be actionable")

itemUsable = false
category = addon:ClassifyItem(Context(268650, { stackCount = 5 }))
assert(category == nil, "unusable Voidshards should remain hidden")
category = addon:ClassifyItem(Context(279576, { stackCount = 4 }))
assert(category == nil, "unusable Void Vestiges should remain hidden")
itemUsable = true

category = addon:ClassifyItem(Context(279576, { stackCount = 4 }))
assert(category == "container", "four Void Vestiges should be actionable")

category = addon:ClassifyItem(Context(100, { hasLoot = true }))
assert(category == "container", "generic hasLoot container detection failed")

category = addon:ClassifyItem(Context(101))
assert(category == "mount", "mount detection failed")

local originalMountInfo = C_MountJournal.GetMountInfoByID
C_MountJournal.GetMountInfoByID = function()
    return "Test Mount", 1, 1, false, true, 1, false, false, nil, false, nil
end
local pendingMount = Context(101)
category = addon:ClassifyItem(pendingMount)
assert(category ~= "mount", "a mount whose collected state has not loaded must not show as uncollected")
assert(pendingMount.collectionDataPending == true,
    "a mount whose collected state has not loaded must ask for a retry")
C_MountJournal.GetMountInfoByID = function()
    return "Test Mount", 1, 1, false, true, 1, false, false, nil, false, true
end
local collectedMount = Context(101)
category = addon:ClassifyItem(collectedMount)
assert(category == nil and collectedMount.collectionDataPending == nil,
    "a collected mount must be neither offered nor retried")
C_MountJournal.GetMountInfoByID = originalMountInfo
local loadedMount = Context(101)
assert(addon:ClassifyItem(loadedMount) == "mount" and loadedMount.collectionDataPending == nil,
    "a loaded uncollected mount needs no retry")
local notMount = Context(102)
addon:ClassifyItem(notMount)
assert(notMount.collectionDataPending == nil, "items that are not mounts must not ask for a retry")

category = addon:ClassifyItem(Context(102))
assert(category == "toy", "toy detection failed")

category = addon:ClassifyItem(Context(103, { link = "|Hbattlepet:77:1:1:1:1:1:0:0|h[Test Pet]|h" }))
assert(category == "pet", "battle-pet detection failed")

tooltipText = "Use: Teaches you how to summon and dismiss this companion."
category = addon:ClassifyItem(Context(271185))
assert(category == "pet", "non-battle companion species lookup failed")

C_PetJournal.GetPetInfoByItemID = function() return nil end
category = addon:ClassifyItem(Context(271186))
assert(category == "pet", "companion tooltip fallback failed")

tooltipText = "Rank 2/4\nUse: Add this Curio to your companion's collection."
category = addon:ClassifyItem(Context(113))
assert(category == "curio", "companion Curio detection failed")

tooltipText = "Already known\nUse: Add this Curio to your companion's collection."
category = addon:ClassifyItem(Context(115))
assert(category == nil, "an already-known companion Curio should not be actionable")

tooltipText = "A Mislaid Curiosity may appear near you."
category = addon:ClassifyItem(Context(114))
assert(category == nil, "Curio flavour text without a collection action should not be actionable")

tooltipText = "Use: Increase Midnight Fishing skill by 100, up to a max of 300."
category = addon:ClassifyItem(Context(254875))
assert(category == "profession", "permanent profession skill item detection failed")

fishingSkill = 300
category = addon:ClassifyItem(Context(254875))
assert(category == nil, "a profession skill item should not appear at its stated cap")
fishingSkill = 200

tooltipText = "Use: Study to increase your Midnight Alchemy Knowledge by 3.\nRequires Midnight Alchemy (1)"
category = addon:ClassifyItem(Context(238539))
assert(category == "profession", "generic profession knowledge detection failed")

tooltipLines = {
    { leftText = "Use: Study to increase your Midnight Alchemy Knowledge by 3.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Midnight Alchemy (1)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(238539))
assert(category == nil, "knowledge items for an unlearned profession should not appear")
tooltipLines = nil

-- Issue #25: Blizzard's own wording on each translated client (Wowhead
-- tooltips for 246321, 228774, 224024, 198599 and 246329).
local translatedKnowledgeText = {
    deDE = "Benutzen: Studieren, um Euer Alchemiewissen von Midnight um 2 zu erhöhen.",
    deDE2 = "Benutzen: Studieren, um Euer Alchemiewissen der Dracheninseln um 3 zu erhöhen.",
    frFR = "Utilise: Vous étudiez afin d’augmenter votre connaissance de l’alchimie de Midnight de 2.",
    frFR2 = "Utilise: Vous étudiez afin d'augmenter votre connaissance de la forge de Khaz Algar de 2.",
    esES = "Uso: Estudias para aumentar 2 p. tu conocimiento de alquimia de Midnight.",
    esES2 = "Uso: Estudia para aumentar 10 p. tu conocimiento de alquimia de Khaz Algar.",
    ptBR = "Uso: Estuda para aumentar em 2 o Conhecimento de Alquimia de Midnight.",
    itIT = "Usa: Da studiare per aumentare la Conoscenza dell'Alchimia di Midnight di 2.",
    ruRU = "Использование: Изучить, повышая ваше знание алхимии Midnight на 2.",
    koKR = "사용 효과: 연구합니다. 한밤 연금술 지식이 2만큼 증가합니다.",
    zhCN = "使用:  研究以使你的至暗之夜炼金知识增加2点。",
}
for locale, useText in pairs(translatedKnowledgeText) do
    tooltipText = useText
    category = addon:ClassifyItem(Context(238539))
    assert(category == "profession", "translated profession knowledge not detected: " .. locale)

    tooltipLines = {
        { leftText = useText, leftColor = { r = 0, g = 1, b = 0 } },
        { leftText = "Requires Midnight Alchemy (1)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
    }
    category = addon:ClassifyItem(Context(238539))
    assert(category == nil, "translated knowledge for an unlearned profession appeared: " .. locale)
    tooltipLines = nil
end

tooltipText = "Use: Study to increase your Midnight Alchemy Knowledge by 1."
category = addon:ClassifyItem(Context(245755))
assert(category == "profession", "unused weekly treatise should appear")
tooltipLines = {
    { leftText = "Use: Study to increase your Midnight Alchemy Knowledge by 1.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Midnight Alchemy (25)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(245755))
assert(category == nil, "a treatise for an unmet profession requirement should not appear")
tooltipLines = nil
completedQuests[95127] = true
category = addon:ClassifyItem(Context(245755))
assert(category == nil, "a treatise already used this week should not appear")
completedQuests[95127] = nil

-- WoW: Forever skill books state their cap as "Cannot raise X skill over N"
-- and also teach the profession when a primary slot is free.
local foreverSkinningBook = "Pelt Collecting for Beginners\nSoulbound\nUnique\n"
    .. "Use: Increases your Skinning skill by 2. Cannot raise Skinning skill over 15. "
    .. "You will learn Skinning if it is not already trained and you do not already "
    .. "know two other professions.\n\"A picture book documenting how to collect animal skins.\""
tooltipText = foreverSkinningBook
category = addon:ClassifyItem(Context(117))
assert(category == "profession", "Forever skill book with a free profession slot should appear")

local defaultGetProfessions = GetProfessions
local defaultGetProfessionInfo = GetProfessionInfo
local skinningSkill = 10
GetProfessions = function() return 1, 2, nil, 4 end
GetProfessionInfo = function(professionIndex)
    if professionIndex == 1 then return "Skinning", nil, skinningSkill, 15 end
    if professionIndex == 2 then return "Mining", nil, 10, 15 end
    if professionIndex == 4 then return "Fishing", nil, fishingSkill, 300 end
end
category = addon:ClassifyItem(Context(117))
assert(category == "profession", "Forever skill book below its cap should appear")
skinningSkill = 15
category = addon:ClassifyItem(Context(117))
assert(category == nil, "Forever skill book at its cap should not appear")

GetProfessionInfo = function(professionIndex)
    if professionIndex == 1 then return "Herbalism", nil, 10, 15 end
    if professionIndex == 2 then return "Mining", nil, 10, 15 end
end
category = addon:ClassifyItem(Context(117))
assert(category == nil, "Forever skill book should not appear with two other professions known")
GetProfessions = defaultGetProfessions
GetProfessionInfo = defaultGetProfessionInfo

tooltipText = "Use: Increases Fishing skill by 25 for 10 min."
category = addon:ClassifyItem(Context(116))
assert(category == nil, "temporary profession buffs should not be actionable")

tooltipText = "Use: Gut and clean 5 Small Fat Sleeper."
category = addon:ClassifyItem(Context(111651, { stackCount = 4, totalCount = 4 }))
assert(category == nil, "Draenor fish should not appear below their cleaning threshold")
category = addon:ClassifyItem(Context(111651, { stackCount = 3, totalCount = 5 }))
assert(category == "profession", "Draenor fish should use their whole-bag cleaning threshold")

tooltipText = "Housing Decor\nUse: Add this decor to your collection."
category = addon:ClassifyItem(Context(104))
assert(category == "decor", "housing decor detection failed")

-- Screenshot regression: ownership describes copies already in housing storage,
-- not whether the bag copy can be deposited. Generic usability can be false.
tooltipText = "Frayed Amani Offering Basket\nHousing Decor\nWarbound\n"
    .. "Total Owned: 1 (Placed: 0, Storage: 1)\n"
    .. "Use: Add this Decor to your House Chest.\nLearned."
for _, usable in ipairs({ true, false }) do
    itemUsable = usable
    for _, fields in ipairs({
        { itemType = "Housing", itemSubType = "Housing Decor" },
        { itemType = "Miscellaneous", itemSubType = "Other" },
    }) do
        category = addon:ClassifyItem(Context(263321, fields))
        assert(category == "decor", "a learned House Chest deposit should appear regardless of generic usability or item type")
    end
end

tooltipLines = {
    { leftText = "Use: Add this Decor to your House Chest.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Level 80", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(263321))
assert(category == nil, "House Chest deposits must still respect unmet requirements")
tooltipLines = nil

tooltipText = "Housing Decor\nUse: Add this decor to your collection."
category = addon:ClassifyItem(Context(104))
assert(category == nil, "other decor actions should retain the generic usability guard")
tooltipText = "Housing Decor\nLearned.\nTotal Owned: 1 (Placed: 0, Storage: 1)"
category = addon:ClassifyItem(Context(263321))
assert(category == nil, "ownership and type alone must not create a decor action")
itemUsable = true

tooltipText = "Housing Decor\nUse: Add this Decor to your House Chest.\n"
    .. "Requires Midnight Blacksmithing (50)"
tooltipLines = {
    { leftText = "Housing Decor", leftColor = { r = 1, g = 1, b = 1 } },
    { leftText = "Use: Add this Decor to your House Chest.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Midnight Blacksmithing (50)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(117, { itemType = "Housing", itemSubType = "Housing Decor" }))
assert(category == nil, "housing decor with an unmet profession requirement should not appear")

tooltipLines[3].leftColor = { GetRGB = function() return 1, 1, 1 end }
category = addon:ClassifyItem(Context(117, { itemType = "Housing", itemSubType = "Housing Decor" }))
assert(category == "decor", "housing decor with a satisfied profession requirement should appear")
tooltipLines = nil

tooltipText = "Housing Dye\nUsed to recolour housing decor."
category = addon:ClassifyItem(Context(108, { itemType = "Housing", itemSubType = "Dye" }))
assert(category == nil, "non-usable housing dye should not be actionable")

tooltipText = "Use: Collect the appearances of the Test Ensemble."
category = addon:ClassifyItem(Context(105))
assert(category == "transmog", "transmog token detection failed")

category = addon:ClassifyItem(Context(1234))
assert(category == nil, "appearances already known to C_TransmogCollection should not appear")

tooltipText = "Use: Opens a portal to Dalaran."
category = addon:ClassifyItem(Context(130))
assert(category == nil, "portal open-text must not be treated as a container")

tooltipText = "Use: Open the satchel."
category = addon:ClassifyItem(Context(131))
assert(category == "container", "explicit open actions should remain containers")

tooltipText = "Handful of Treats\nSoulbound\nUse: Claim your treats.\nRequires Hallow's End"
local treatCategory, treatReason = addon:ClassifyItem(Context(37586))
assert(treatCategory == "container" and treatReason == "Hallow's End treats — click to claim",
    "Handful of Treats should be claimable")

tooltipLines = {
    { leftText = "Use: Claim your treats.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Hallow's End", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(37586))
assert(category == nil, "treats outside Hallow's End should remain hidden")
tooltipLines = nil

tooltipText = "Use: Claim your reward."
category = addon:ClassifyItem(Context(37587))
assert(category == nil, "claiming a reward is not a treat container")

tooltipText = "Tricky Treat\nUse: Dangerously sweet sugar-frosted taffy with a sinister syrup center.\nRequires Hallow's End"
category = addon:ClassifyItem(Context(33226))
assert(category == nil, "Tricky Treats are food, not containers")

tooltipText = "Loot-Filled Pumpkin\nRequires Hallow's End\n<Right Click to Open>"
local pumpkinSnapshot = addon:GetTooltipSnapshot(Context(209024, { bag = 2, slot = 3 }))
assert(pumpkinSnapshot.complete == true, "a right-click container tooltip is complete")
category = addon:ClassifyItem(Context(209024))
assert(category == "container", "loot-filled pumpkins should be openable without hasLoot")

tooltipText = "Loot-Stuffed Pumpkin\nRequires Hallow's End\n<Right Click to Open>"
category = addon:ClassifyItem(Context(149574))
assert(category == "container", "loot-stuffed pumpkins should be openable")

tooltipText = "Crudely Wrapped Gift\nUnique\n<Right Click to Open>"
category = addon:ClassifyItem(Context(34077))
assert(category == "container", "crudely wrapped gifts should be openable")

tooltipText = "Treat Bag\n\"Open your bag quickly as it will fade on logout.\"\n<Right Click to Open>"
category = addon:ClassifyItem(Context(20393))
assert(category == "container", "the old treat bag should be openable")

tooltipText = "Treat Bag\n\"Open your bag quickly as it will fade on logout.\""
category = addon:ClassifyItem(Context(20393))
assert(category == nil, "flavor text about opening is not an open action")

tooltipText = "Locked\n<Right Click to Open>"
category = addon:ClassifyItem(Context(109))
assert(category == nil, "a locked box should stay hidden even when it says to right-click")

tooltipText = "You have collected all of the transmog looks contained in this cache.\n<Right Click to Open>"
category = addon:ClassifyItem(Context(264321))
assert(category == nil, "a collected cache should stay hidden without hasLoot")

tooltipText = "Encoded Message\nSoulbound\nUse: Decode the message.\nSell Price: 35"
local encodedCategory, encodedReason = addon:ClassifyItem(Context(114002))
assert(encodedCategory == "container" and encodedReason == "Blingtron message — click to decode",
    "Blingtron encoded messages should be decoded")

tooltipText = "Encrypted Message\nSoulbound\nUse: Decrypt the message."
category = addon:ClassifyItem(Context(170060))
assert(category == "container", "Blingtron encrypted messages should be decoded")

itemUsable = false
tooltipText = "Use: Decode the message."
category = addon:ClassifyItem(Context(114002))
assert(category == nil, "an unusable encoded message should remain hidden")
itemUsable = true

-- WoW: Forever sealed writs.
local writText = "Sealed Journeyman's Writ\nItem Level 1\nRequires Level 10\n"
    .. "Use: Tear open the envelope to reveal the writ. The resulting order will be for a "
    .. "Journeyman craftsman.\n\"A pending crafting order intercepted in transit.\"\nMax Stack: 20"
tooltipText = writText
category, reason = addon:ClassifyItem(Context(262888, { name = "Sealed Journeyman's Writ" }))
assert(category == "container" and reason == "Sealed writ — click to open",
    "a sealed writ should be offered for opening")

-- IsUsableItem can report false during the login scan; the tear-open line
-- alone must still offer the writ.
itemUsable = false
category = addon:ClassifyItem(Context(262889, { name = "Sealed Expert's Writ" }))
assert(category == "container",
    "a sealed writ should be offered even when IsUsableItem reports false")
itemUsable = true

tooltipText = nil
tooltipLines = {
    { leftText = "Requires Level 10", leftColor = { r = 1, g = 0.125, b = 0.125 } },
    { leftText = "Use: Tear open the envelope to reveal the writ.", leftColor = { r = 0, g = 1, b = 0 } },
}
category = addon:ClassifyItem(Context(262888))
assert(category == nil, "a sealed writ above the player's level should remain hidden")
tooltipLines = nil

tooltipLines = {
    { leftText = "Use: Decode the message.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Level 10", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(114002))
assert(category == nil, "an encoded message with an unmet requirement should remain hidden")
tooltipLines = nil

tooltipText = "Jeweled Arakkoa Effigy\nSoulbound\nUse: Pry out the eyes of the statue."
category = addon:ClassifyItem(Context(127413))
assert(category == "container", "the Jeweled Arakkoa Effigy should be actionable")

itemUsable = false
category = addon:ClassifyItem(Context(127413))
assert(category == nil, "an unusable Jeweled Arakkoa Effigy should remain hidden")
itemUsable = true

tooltipText = "Use: Decode the messenger's cipher."
category = addon:ClassifyItem(Context(114003))
assert(category == nil, "decoding something other than the message must stay hidden")

tooltipText = "Naval Equipment\nSoulbound\nUse: Equip a ship with a Trained Shark Tank.\nCounters: Minelayer"
category = addon:ClassifyItem(Context(127892, { itemSubType = "Naval Equipment" }))
assert(category == "progress", "WoD naval equipment should be actionable")

tooltipText = "Use: Equip a ship with an Ice Cutter."
category = addon:ClassifyItem(Context(127884, { itemSubType = "Other" }))
assert(category == "progress", "naval equipment use text should be detected without the item subtype")

itemUsable = false
category = addon:ClassifyItem(Context(127884, { itemSubType = "Naval Equipment" }))
assert(category == nil, "unusable naval equipment should remain hidden")
itemUsable = true

tooltipText = "Use: Equip this cloak."
category = addon:ClassifyItem(Context(132, { itemSubType = "Cloth" }))
assert(category == nil, "ordinary equip actions must not be treated as garrison items")

tooltipText = "Use: Increases a follower's armor item level by 6."
category = addon:ClassifyItem(Context(114808))
assert(category == "progress", "garrison follower upgrades should be actionable")

tooltipText = "Use: Instantly upgrade a follower's weapon item level to 675."
category = addon:ClassifyItem(Context(120302))
assert(category == "progress", "garrison follower item-level tokens should be actionable")

tooltipText = "Use: Provides the plans needed to upgrade your Barn to Level 2."
category = addon:ClassifyItem(Context(111929))
assert(category == "progress", "garrison building blueprints should be actionable")

-- Real Draenor treasures: detect the Use: wording, not hardcoded item IDs.
tooltipText = "Pile of Frostfire Turnips\nSoulbound\nUse: Gain 25 Garrison Resources."
local garrisonCategory, garrisonReason = addon:ClassifyItem(Context(111543))
assert(garrisonCategory == "progress" and garrisonReason == "Garrison Resources — click to collect",
    "Pile of Frostfire Turnips should be offered as a Garrison Resource consumable")

tooltipText = "Icemother Milk\nSoulbound\nUse: Gain 25 Garrison Resources. (5 Sec Cooldown)"
category = addon:ClassifyItem(Context(101436))
assert(category == "progress", "Icemother Milk should be detected despite its cooldown text")

tooltipText = "Use: Gain 1,000 Garrison Resources."
category = addon:ClassifyItem(Context(135))
assert(category == "progress", "grouped Garrison Resource amounts should match the same rule")

itemUsable = false
tooltipText = "Use: Gain 25 Garrison Resources."
category = addon:ClassifyItem(Context(111543))
assert(category == nil, "unusable Garrison Resource items should stay hidden")
itemUsable = true

tooltipText = "This item once granted 25 Garrison Resources to its owner."
category = addon:ClassifyItem(Context(136))
assert(category == nil, "flavour text mentioning Garrison Resources must not trigger an FYI")

tooltipText = "Use: Gain 25 Artifact Power."
category = addon:ClassifyItem(Context(137))
assert(category == nil, "unrelated currency gain effects must not become Garrison Resource items")

-- Labyrinth rewards: match the actual Use: action, not individual IDs.
tooltipText = "Akil'zon's Swiftness\nSoulbound\nUse: Permanently gain Akil'zon's Swiftness, granting you stacking movement speed for every labyrinth chamber completed."
local labyrinthCategory, labyrinthReason = addon:ClassifyItem(Context(282424))
assert(labyrinthCategory == "progress" and labyrinthReason == "Labyrinth power — click to unlock",
    "Akil'zon's Swiftness must be recognized as an actionable Labyrinth upgrade")

tooltipText = "Nalorakk's Ferocity\nSoulbound\nUse: Permanently gain Nalorakk's Ferocity, granting you stacking Primary Stat for every labyrinth chamber completed."
category = addon:ClassifyItem(Context(282427))
assert(category == "progress", "Nalorakk's Ferocity should use the same upgrade rule")

tooltipText = "Halazzi's Shroud\nSoulbound\nUse: Permanently gain Halazzi's Shroud, allowing you to cheat death once while within the Labyrinth."
category = addon:ClassifyItem(Context(282718))
assert(category == "progress", "Halazzi's Shroud should use the same upgrade rule")

tooltipText = "Ancient Hash'ey Battle Art: Falco Strikes\nBinds to Warband\nUse:\nPermanently imbue your gloves with Akil'zon's winds. While inside a delve, you have a chance to strike an enemy."
category = addon:ClassifyItem(Context(280563))
assert(category == nil,
    "repeatable Delve glove enchants must stay hidden even with a multiline Use action")

tooltipText = "Use: Permanently imbue your gloves with Jan'alai's flames. While inside a delve, you have a chance to surround yourself in flames."
category = addon:ClassifyItem(Context(283996))
assert(category == nil, "other Ancient Hash'ey glove enchants must stay hidden")

itemUsable = false
tooltipText = "Use: Permanently gain Akil'zon's Swiftness, granting you stacking movement speed for every labyrinth chamber completed."
category = addon:ClassifyItem(Context(282424))
assert(category == nil, "unusable Labyrinth permanent powers should stay hidden")
tooltipText = "Use: Permanently imbue your gloves with Akil'zon's winds. While inside a delve, you have a chance to strike an enemy."
category = addon:ClassifyItem(Context(280563))
assert(category == nil, "unusable glove enhancements should stay hidden")
itemUsable = true

tooltipText = "A tale of an ancient warrior who would permanently gain power within the labyrinth."
category = addon:ClassifyItem(Context(282424))
assert(category == nil, "flavour text about Labyrinth effects should not trigger an FYI")

tooltipText = "Use: Permanently imbue your gloves with ancient power."
category = addon:ClassifyItem(Context(280563))
assert(category == nil, "an unrelated glove enchant should not match the Delve enhancement rule")

tooltipText = "Use: Permanently enchants shoulder armor with Akil'zon's Swiftness, increasing Speed by 52."
category = addon:ClassifyItem(Context(243963))
assert(category == nil, "an ordinary enchant must not be confused with a Labyrinth unlock")

tooltipText = "Use: Grants 750 reputation with the Army of the Light. (2 Sec Cooldown)\nCurrent: Paragon (250/10,000)"
category = addon:ClassifyItem(Context(152956))
assert(category == "progress", "Legion reputation insignias should be actionable at Paragon")

tooltipText = "Use: Grants 2000 reputation with the Army of the Light. (2 Sec Cooldown)"
category = addon:ClassifyItem(Context(152957))
assert(category == "progress", "numeric reputation grants should be detected generically")

tooltipText = "Use: Grants 1,000 reputation with the Klaxxi. (2 Sec Cooldown)\nProvides reputation with 'The Klaxxi'"
category = addon:ClassifyItem(Context(94226))
assert(category == "progress", "reputation amounts with a thousands separator should be actionable")

tooltipText = "Use: Grants 2,500 reputation with the Dragonscale Expedition. (2 Sec Cooldown)"
category = addon:ClassifyItem(Context(202091))
assert(category == "progress", "grouped reputation amounts above one thousand should be actionable")

tooltipText = "Use: Grants 250 reputation with the Court of Farondis, up to Exalted reputation."
category = addon:ClassifyItem(Context(141340))
assert(category == "progress", "capped reputation grants should remain actionable")

tooltipText = "Use: Increases your Argent Crusade reputation by 520."
category = addon:ClassifyItem(Context(44711))
assert(category == "progress", "commendation badges should be actionable")

tooltipText = "Use: Increases reputation with the denizens of Pandaria by 1,000. (7 Days Cooldown)"
category = addon:ClassifyItem(Context(86592))
assert(category == "progress", "reputation increases that name the faction before the amount should be actionable")

tooltipText = "Use: Increase reputation with the Nightfallen by 100."
category = addon:ClassifyItem(Context(147416))
assert(category == "progress", "singular increase-reputation actions should be actionable")

itemUsable = false
category = addon:ClassifyItem(Context(152956))
assert(category == nil, "unusable reputation tokens should remain hidden")
itemUsable = true

tooltipText = "Weathered Summons\nQuest\nThis Item Begins a Quest\nUse: Begin a quest to deliver the summons."
local questCategory, questReason = addon:ClassifyItem(Context(140))
assert(questCategory == "quest" and questReason == "Quest starter — click to begin",
    "items that begin a quest should be actionable")

tooltipText = "Use: Starts a quest to investigate the camp."
category = addon:ClassifyItem(Context(141))
assert(category == "quest", "explicit start-a-quest actions should be actionable")

itemUsable = false
category = addon:ClassifyItem(Context(140))
assert(category == nil, "unusable quest starters should remain hidden")
itemUsable = true

tooltipText = "Celestial Invitation\nItem Level 1\nBinds when picked up\nUnique\n"
    .. "This Item Begins a Quest\nA Celestial Invitation\n"
    .. "Defeat Algalon the Observer in a pet battle."
itemUsable = false
category = addon:ClassifyItem(Context(142210))
assert(category == "quest",
    "spell-less quest starters should stay actionable when IsUsableItem is false")
local questSnapshot = addon:GetTooltipSnapshot(Context(142210, {
    bag = 2,
    slot = 4,
    stackCount = 1,
}))
assert(questSnapshot.complete == true,
    "a begins-a-quest tooltip with no Use: line is complete")
itemUsable = true

tooltipText = "Celestial Invitation\nItem Level 1\nThis Item Begins a Quest\n"
    .. "\"Answer because: the stars demand it.\""
itemUsable = false
category = addon:ClassifyItem(Context(142210))
assert(category == "quest",
    "a word ending in 'use:' in flavour text must not count as a Use: line")
itemUsable = true

tooltipLines = {
    { leftText = "Celestial Invitation" },
    { leftText = "This Item Begins a Quest" },
    { leftText = "Requires Level 90", leftColor = { r = 1, g = 0.1, b = 0.1 } },
}
category = addon:ClassifyItem(Context(142210))
assert(category == nil, "spell-less quest starters with a failed requirement should remain hidden")
tooltipLines = nil

tooltipText = "Direbrew's Dire Brew\nSoulbound\nUnique\nThis Item Begins a Quest\n"
    .. "Direbrew's Dire Brew\nQuest completed\n"
    .. "Give Direbrew's Dire Brew to Ipfelkofer Ironkeg at the Brewfest camp near Ironforge."
itemUsable = false
category = addon:ClassifyItem(Context(38281))
assert(category == nil, "completed spell-less quest starters should remain hidden")
itemUsable = true

tooltipText = "Pit Fighter\nSoulbound\nThis Item Begins a Quest\nTrinket\n"
    .. "Equip: Your melee attacks have a chance to grant 17 mastery for 20 sec.\n"
    .. "Pit Fighter\nQuest completed\n"
    .. "Speak with Korgol Crushskull at the Darkmoon Faire."
category = addon:ClassifyItem(Context(71336))
assert(category == nil, "completed equippable quest starters should remain hidden")

tooltipText = "Celestial Invitation\nItem Level 1\nBinds when picked up\nUnique\n"
    .. "This Item Begins a Quest\nA Celestial Invitation\n"
    .. "Defeat Algalon the Observer in a pet battle."
containerQuestID = 44767
completedQuests[44767] = true
category = addon:ClassifyItem(Context(142210))
assert(category == nil, "a flagged-completed start quest should remain hidden")
completedQuests[44767] = nil
category = addon:ClassifyItem(Context(142210))
assert(category == "quest", "an unfinished start quest should stay actionable")
containerQuestID = nil

tooltipText = "Eye of C'Thun\nSoulbound\nThis Item Begins a Quest\nEye of C'Thun"
containerQuestInfo = { questID = 3961, isActive = true }
category = addon:ClassifyItem(Context(21710))
assert(category == nil, "a quest starter already in the log should remain hidden")
containerQuestInfo = { questID = 44767, isActive = false }
tooltipText = "Celestial Invitation\nItem Level 1\nBinds when picked up\nUnique\n"
    .. "This Item Begins a Quest\nA Celestial Invitation\n"
    .. "Defeat Algalon the Observer in a pet battle."
category = addon:ClassifyItem(Context(142210))
assert(category == "quest", "an available quest info table should stay actionable")
containerQuestInfo = nil

tooltipLines = {
    { leftText = "Blood of the Unmaker" },
    { leftText = "This Item Begins a Quest" },
    { type = 17, leftText = "Blood of the Unmaker", id = 32519 },
}
activeQuests[32519] = true
category = addon:ClassifyItem(Context(71035))
assert(category == nil, "an in-progress quest title on the tooltip should remain hidden")
activeQuests[32519] = nil
tooltipLines = {
    { leftText = "Nal'hadar Battery Core" },
    { leftText = "This Item Begins a Quest" },
    { type = 19, tooltipType = 23, tooltipID = 12491 },
}
completedQuests[12491] = true
category = addon:ClassifyItem(Context(38281))
assert(category == nil, "a completed nested quest tooltip should remain hidden")
completedQuests[12491] = nil
tooltipLines = {
    { leftText = "Celestial Invitation" },
    { leftText = "This Item Begins a Quest" },
    { type = 17, leftText = "A Celestial Invitation", id = 44767 },
}
category = addon:ClassifyItem(Context(142210))
assert(category == "quest", "a quest title for an available quest should stay actionable")
tooltipLines = nil

tooltipText = "Quest Item\nBinds when picked up\n\"Return this to the quartermaster.\""
category = addon:ClassifyItem(Context(142))
assert(category == nil, "quest turn-in items should not be treated as quest starters")

tooltipText = "A badge of the Army of the Light.\nReputation with this faction is earned through Argus world quests."
category = addon:ClassifyItem(Context(133))
assert(category == nil, "flavour text mentioning reputation must not become a reputation token")

tooltipText = "Use: Grants 750 artifact power to your currently equipped artifact."
category = addon:ClassifyItem(Context(134))
assert(category == nil, "artifact power items must not be treated as reputation tokens")

local pearlTooltips = {
    { 278335, "a cerulean hue" },
    { 278336, "a red hue" },
    { 278337, "an amber hue" },
    { 278339, "a purple hue" },
    { 278340, "Ula'tek's essence" },
}
for _, pearl in ipairs(pearlTooltips) do
    tooltipText = ("Use: Learn to infuse The Coiled Huntress with %s, unlocking additional "
        .. "visual effects when she sheds her skin.\nThis effect is Warband-wide."):format(pearl[2])
    category = addon:ClassifyItem(Context(pearl[1]))
    assert(category == "transmog", ("Coiled Huntress pearl %d should be learnable"):format(pearl[1]))
end

itemUsable = false
category = addon:ClassifyItem(Context(278336))
assert(category == nil, "an unusable visual-effect unlock should remain hidden")
itemUsable = true

tooltipText = "Use: Learn to infuse a weapon with power."
category = addon:ClassifyItem(Context(122))
assert(category == nil, "unrelated infusion actions must not be treated as visual unlocks")

tooltipText = "Drakewatcher Manuscript\nUnique\nUse: Unlocks this customization option for the Highland Drake at the Rostrum of Transformation."
local reason
category, reason = addon:ClassifyItem(Context(197118))
assert(category == "transmog", "Drakewatcher Manuscripts should be learnable")
assert(reason == "Mount customization — click to learn",
    "Drakewatcher Manuscripts should use the mount-customization reason")

tooltipText = "Use: Unlocks this customization option for the Renewed Proto-Drake at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(197357))
assert(category == "transmog", "Renewed Proto-Drake manuscripts should be learnable")

tooltipText = "Use: Unlocks this customization option for the Algarian Stormrider at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(210432))
assert(category == "transmog", "Algarian Stormrider manuscripts should be learnable")

tooltipText = "Use: Unlocks this customization option for the Cliffside Wylderdrake, Renewed Proto-Drake, Highland Drake, Windborne Velocidrake, and Winding Slitherdrake at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(198579))
assert(category == "transmog", "multi-drake Rostrum manuscripts should still be learnable")

tooltipText = "Airship Schematic\nUnique\nUse: Unlocks this customization option for the Delver's Dirigible at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(225542))
assert(category == "transmog", "Delver's Dirigible schematics should be learnable")

tooltipText = "Airship Schematic\nUnique\nUse: Unlocks this customization option for the Gob-Trotter at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(230218))
assert(category == "transmog", "Gob-Trotter schematics should be learnable")

tooltipText = "Delve-O-Bot 7001: Midnight Software Update Chip\nAirship Schematic\nSoulbound\n"
    .. "Use: Update your Delve-O-Bot 7001, adding Midnight delves to its destination matrix."
itemUsable = false
category, reason = addon:ClassifyItem(Context(275936, { itemType = "Miscellaneous", itemSubType = "Other" }))
assert(category == "toy", "a spell-less Delve-O-Bot software chip should be usable")
assert(reason == "Delve-O-Bot upgrade — click to apply",
    "the Delve-O-Bot chip should use the upgrade reason")
itemUsable = true
category = addon:ClassifyItem(Context(275936, { itemType = "Miscellaneous", itemSubType = "Airship Schematic" }))
assert(category == "toy", "a usable Delve-O-Bot chip should stay an upgrade, not a mount customization")

tooltipLines = {
    { leftText = "Airship Schematic" },
    { leftText = "Use: Update your Delve-O-Bot 7001, adding Midnight delves to its destination matrix.",
        leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Delver's Journey (7)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
itemUsable = false
category = addon:ClassifyItem(Context(275936))
assert(category == nil, "a Delve-O-Bot chip with an unmet requirement should remain hidden")
tooltipLines = nil
itemUsable = true

tooltipText = "Use: Update your notes about the delve."
category = addon:ClassifyItem(Context(275937))
assert(category == nil, "unrelated update text must not become a Delve-O-Bot upgrade")

tooltipText = "Use: Learn this dragonriding look."
category = addon:ClassifyItem(Context(197403, { itemSubType = "Drakewatcher Manuscript" }))
assert(category == "transmog", "Drakewatcher Manuscripts should match from item type")

tooltipText = "Flourishing Whimsydrake: Night Lights\nDrakewatcher Manuscript\nUnique\nUse: Learn this dragonriding look."
category = addon:ClassifyItem(Context(210482))
assert(category == "transmog", "Drakewatcher Manuscripts should match from the tooltip type line")

tooltipText = "Already known\nUse: Unlocks this customization option for the Highland Drake at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(197119))
assert(category == nil, "an already-known mount customization should remain hidden")

itemUsable = false
tooltipText = "Use: Unlocks this customization option for the Highland Drake at the Rostrum of Transformation."
category = addon:ClassifyItem(Context(197118))
assert(category == nil, "an unusable mount customization should remain hidden")
itemUsable = true

tooltipText = "A manuscript describing a customization option for the Highland Drake."
category = addon:ClassifyItem(Context(197120))
assert(category == nil, "flavour text mentioning customization must not become a learn action")

tooltipText = "Use: Teaches you how to craft a Drakewatcher Manuscript."
category = addon:ClassifyItem(Context(198599, { itemType = "Recipe", classID = 9 }))
assert(category == "recipe", "manuscript-crafting recipes must stay recipes")

tooltipText = "Unique\nUse: When summoned, Pepe will sometimes be dressed like a dragon. (1 Sec Cooldown)"
category, reason = addon:ClassifyItem(Context(213181))
assert(category == "transmog", "Pepe costume unlocks should be learnable")
assert(reason == "Pepe costume — click to learn",
    "Pepe costumes should use the Pepe-costume reason")

tooltipText = "Unique\nUse: When summoned, Pepe will sometimes be dressed like a viking."
category = addon:ClassifyItem(Context(127865))
assert(category == "transmog", "all Pepe costumes should be learnable, not only the dragon outfit")

tooltipText = "Already known\nUse: When summoned, Pepe will sometimes be dressed like a dragon."
category = addon:ClassifyItem(Context(213182))
assert(category == nil, "an already-known Pepe costume should remain hidden")

itemUsable = false
tooltipText = "Use: When summoned, Pepe will sometimes be dressed like a dragon."
category = addon:ClassifyItem(Context(213181))
assert(category == "transmog", "Pepe costume actions should not depend on IsUsableItem")

local explorerAction = "Use: When summoned, Pepe will sometimes be dressed like an explorer."
tooltipText = "A Tiny Explorer's Hat\nUnique\n" .. explorerAction
category, reason = addon:ClassifyItem(Context(999901))
assert(category == "transmog" and reason == "Pepe costume — click to learn",
    "the explorer costume should be learnable even when IsUsableItem is false")

tooltipText = "Already known\n" .. explorerAction
category = addon:ClassifyItem(Context(999901))
assert(category == nil, "known explorer costumes must stay hidden when IsUsableItem is false")

tooltipLines = {
    { leftText = explorerAction, leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Level 80", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(999901))
assert(category == nil, "Pepe costumes with unmet requirements must stay hidden")
tooltipLines = nil

tooltipText = "When summoned, Pepe will sometimes be dressed like an explorer."
category = addon:ClassifyItem(Context(999901))
assert(category == nil, "Pepe flavour text without a Use action must stay hidden")

tooltipText = "Use: Summon Pepe to ride on your head."
category = addon:ClassifyItem(Context(999901))
assert(category == nil, "unrelated Pepe actions must not receive the costume exception")
itemUsable = true

tooltipText = "A tiny goblet that reminds you of Pepe dressed like a dragon."
category = addon:ClassifyItem(Context(213183))
assert(category == nil, "flavour text mentioning Pepe must not become a costume unlock")

tooltipText = "Soulbound\nUse: Collect the weapon enchantment appearance of Mongoose."
category, reason = addon:ClassifyItem(Context(138796))
assert(category == "transmog", "weapon illusions should be learnable")
assert(reason == "Weapon illusion — click to learn",
    "weapon illusions should use the weapon-illusion reason")

tooltipText = "Use: Collect the weapon enchantment appearance of Mending."
category = addon:ClassifyItem(Context(138798))
assert(category == "transmog", "other weapon illusions should use the same detector")

tooltipText = "Already known\nUse: Collect the weapon enchantment appearance of Mongoose."
category = addon:ClassifyItem(Context(138797))
assert(category == nil, "an already-known weapon illusion should remain hidden")

itemUsable = false
tooltipText = "Use: Collect the weapon enchantment appearance of Mongoose."
category = addon:ClassifyItem(Context(138796))
assert(category == nil, "an unusable weapon illusion should remain hidden")
itemUsable = true

tooltipText = "Use: Collect the weapon enchantment appearance of Mending.\nRequires Guardians of Hyjal - Revered"
tooltipLines = {
    { leftText = "Use: Collect the weapon enchantment appearance of Mending.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Guardians of Hyjal - Revered", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(138798))
assert(category == nil, "a weapon illusion with an unmet requirement should remain hidden")
tooltipLines = nil

tooltipText = "The weapon enchantment appearance of Mongoose still shimmers on the blade."
category = addon:ClassifyItem(Context(138799))
assert(category == nil, "flavour text mentioning a weapon enchantment appearance must not become a learn action")

tooltipText = "Sin'dorei Gravestone\nGravestone Cosmetic\nSoulbound\n"
    .. "Use: Unlocks this Gravestone Cosmetic option at the Delver's Headquarters in Silvermoon City.\n"
    .. "You may sell this item to a vendor within 1 hour 59 min (including time offline) for a full refund."
category, reason = addon:ClassifyItem(Context(290101))
assert(category == "transmog", "Delver gravestone cosmetics should be unlockable")
assert(reason == "Delver cosmetic — click to unlock",
    "gravestone cosmetics should use the Delver-cosmetic reason")

tooltipText = "Well Urned Rest\nGravestone Cosmetic\nSoulbound\n"
    .. "Use: Unlocks this Gravestone Cosmetic option at the Delver's Headquarters in Silvermoon City."
category = addon:ClassifyItem(Context(290102))
assert(category == "transmog", "other gravestones should use the same detector")

tooltipText = "Already known\nUse: Unlocks this Gravestone Cosmetic option at the Delver's Headquarters in Silvermoon City."
category = addon:ClassifyItem(Context(290103))
assert(category == nil, "an already-known gravestone should remain hidden")

itemUsable = false
tooltipText = "Use: Unlocks this Gravestone Cosmetic option at the Delver's Headquarters in Silvermoon City."
category = addon:ClassifyItem(Context(290101))
assert(category == nil, "an unusable gravestone should remain hidden")
itemUsable = true

tooltipText = "Gravestone Cosmetic\nA weathered stone that unlocks this cosmetic option for nobody."
category = addon:ClassifyItem(Context(290104))
assert(category == nil, "flavour text without a Use: unlock must not become an unlock action")

tooltipText = "Use: Create a class set item appropriate for your loot specialization (Balance).\n"
    .. "Classes: Rogue, Death Knight, Mage, Druid\nRequires Level 30"
category = addon:ClassifyItem(Context(45661))
assert(category == "transmog", "usable class-set tier token detection failed")

tooltipText = "Use: Create a soulbound set leg item appropriate for your class."
category = addon:ClassifyItem(Context(280001))
assert(category == "transmog", "12.1 soulbound set-slot tokens should be detected")

tooltipText = "Use: Create a soulbound set helm item appropriate for your class."
category = addon:ClassifyItem(Context(280002))
assert(category == "transmog", "12.1 helm set tokens should use the same detector")

tooltipText = "Use: Create a soulbound Tier 17 item appropriate for your class.\n"
    .. "Classes: Rogue, Death Knight, Mage, Druid"
category = addon:ClassifyItem(Context(119323))
assert(category == "transmog", "Warlords numbered-tier tokens should be detected")

tooltipText = "Use: Create a soulbound tiered item appropriate for your class."
category = addon:ClassifyItem(Context(280004))
assert(category == nil, "tier tokens need a numbered tier, not any word starting with tier")

tooltipText = "Use: Create a soulbound mystery item appropriate for your class."
category = addon:ClassifyItem(Context(280003))
assert(category == nil, "non-set creations must not be treated as tier tokens")

tooltipText = "Baleful Armament\nItem Level 16\nBinds when picked up\n"
    .. "Use: Create a soulbound item appropriate for your loot specialization (Fury).\n"
    .. "Sell Price: 1"
category, reason = addon:ClassifyItem(Context(124562))
assert(category == "transmog", "Baleful Armament should be detected")
assert(reason == "Gear token — click to create item",
    "loot-specialization gear tokens should use the gear-token reason")

tooltipText = "Use: Create a soulbound item appropriate for your loot specialization."
category = addon:ClassifyItem(Context(124561))
assert(category == "transmog", "other loot-specialization tokens should use the same detector")

tooltipText = "Use: Create a soulbound item appropriate for your class."
category = addon:ClassifyItem(Context(280005))
assert(category == nil, "a soulbound item for your class is not a loot-specialization token")

itemUsable = false
tooltipText = "Use: Create a soulbound item appropriate for your loot specialization (Fury)."
category = addon:ClassifyItem(Context(124562))
assert(category == nil, "an unusable loot-specialization token should remain hidden")
itemUsable = true

tooltipLines = {
    {
        leftText = "Use: Create a soulbound item appropriate for your loot specialization (Fury).",
        leftColor = { r = 0, g = 1, b = 0 },
    },
    {
        leftText = "Requires Level 40",
        leftColor = { r = 1, g = 0.125, b = 0.125 },
    },
}
category = addon:ClassifyItem(Context(124554))
assert(category == nil, "a loot-specialization token with an unmet requirement should remain hidden")
tooltipLines = nil

macro, secureBySlot = addon:BuildSecureUse(Context(45661, { bag = 1, slot = 4 }), "transmog")
assert(macro == "/use item:45661" and not secureBySlot,
    "non-equippable tier tokens must use a stable item-ID action")

itemUsable = false
category = addon:ClassifyItem(Context(45661))
assert(category == nil, "tier tokens unusable by the current character should not appear")
itemUsable = true

tooltipLines = {
    {
        leftText = "Use: Create a class set item appropriate for your loot specialization.",
        leftColor = { r = 0, g = 1, b = 0 },
    },
    {
        leftText = "Classes: Paladin, Priest, Warlock",
        leftColor = { r = 1, g = 0.125, b = 0.125 },
    },
}
category = addon:ClassifyItem(Context(45644))
assert(category == nil, "tier tokens with an unmet class restriction should not appear")
tooltipLines = nil

tooltipText = "Already known\nUse: Teaches you how to craft a test item."
category = addon:ClassifyItem(Context(106, { itemType = "Recipe", classID = 9 }))
assert(category == nil, "known recipe should not be actionable")

tooltipText = "Use: Teaches you how to craft a test item."
category = addon:ClassifyItem(Context(107, { itemType = "Recipe", classID = 9 }))
assert(category == "recipe", "unknown recipe detection failed")

tooltipText = "Use: Teaches you how to craft a test item.\nRequires Northrend Leatherworking (75)"
tooltipLines = {
    { leftText = "Use: Teaches you how to craft a test item.", leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Northrend Leatherworking (75)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
category = addon:ClassifyItem(Context(111, { itemType = "Recipe", classID = 9 }))
assert(category == nil, "a recipe unusable by this character should not be actionable")

tooltipLines = {
    { leftText = "Use: Teaches you how to craft a test item.", leftColor = { r = 0, g = 1, b = 0 } },
    {
        leftText = "Requires Northrend Leatherworking (75)",
        leftColor = { GetRGB = function() return 1, 1, 1 end },
    },
}
category = addon:ClassifyItem(Context(112, { itemType = "Recipe", classID = 9 }))
assert(category == "recipe", "a recipe with a satisfied requirement should remain actionable")
tooltipLines = nil

-- English clients keep the exact recipe phrases: another Use: line on a
-- Recipe-class item is not a learn action.
tooltipText = "Test Recipe\nUse: Gain a test buff."
category = addon:ClassifyItem(Context(1107, { itemType = "Recipe", classID = 9 }))
assert(category == nil, "English recipes must still need a teaching phrase")

-- Glyphs are detected from their item class and any Use: line.
local glyphUse = "Use: Permanently teaches you this glyph."
tooltipText = "Glyph of the Test\nGlyph\n" .. glyphUse
local glyphCategory, glyphReason = addon:ClassifyItem(Context(1601, { itemType = "Glyph", classID = 16 }))
assert(glyphCategory == "transmog" and glyphReason == "Glyph — click to learn",
    "an unlearned glyph should be actionable")
tooltipText = "Glyph of the Test\nGlyph\nAlready known\n" .. glyphUse
assert(addon:ClassifyItem(Context(1602, { itemType = "Glyph", classID = 16 })) == nil,
    "a known glyph must stay hidden")
tooltipLines = {
    { leftText = glyphUse, leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Classes: Mage", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
assert(addon:ClassifyItem(Context(1603, { itemType = "Glyph", classID = 16 })) == nil,
    "a glyph for another class must stay hidden")
tooltipLines = nil
tooltipText = "Glyph of the Test\nGlyph\n" .. glyphUse
itemUsable = false
assert(addon:ClassifyItem(Context(1604, { itemType = "Glyph", classID = 16 })) == nil,
    "a glyph this character cannot use must stay hidden")
itemUsable = true
assert(addon:ClassifyItem(Context(1605, { classID = 15 })) == nil,
    "glyph wording must not make other item classes glyphs")
tooltipText = "Glyph of the Test\nGlyph\nUnique"
assert(addon:ClassifyItem(Context(1606, { itemType = "Glyph", classID = 16 })) == nil,
    "a glyph with no Use: line must not be offered")

-- Real 12.x glyph tooltips describe the effect, not "teaches you".
for index, effect in ipairs({
    "Use: When you Heroic Leap you now land with thunder.",
    "Use: Your Execute critical strikes summon a flock of carrion birds.",
}) do
    tooltipLines = {
        { leftText = "Glyph of the Test" },
        { leftText = "Warrior" },
        { leftText = effect, leftColor = { r = 0, g = 1, b = 0 } },
        { leftText = "Classes: Warrior", leftColor = { r = 1, g = 1, b = 1 } },
        { leftText = "Sell Price: 1" },
    }
    assert(addon:ClassifyItem(Context(1606 + index,
        { itemType = "Glyph", itemSubType = "Warrior", classID = 16, subclassID = 1 })) == "transmog",
        "a real warrior glyph tooltip should be actionable for a warrior")
    tooltipLines[4].leftColor = { r = 1, g = 0.125, b = 0.125 }
    assert(addon:ClassifyItem(Context(1608 + index,
        { itemType = "Glyph", itemSubType = "Warrior", classID = 16, subclassID = 1 })) == nil,
        "a real warrior glyph tooltip must stay hidden for other classes")
end
tooltipLines = nil

tooltipText = "Locked\nRequires Lockpicking"
category = addon:ClassifyItem(Context(109, { hasLoot = true }))
assert(category == nil, "locked lockbox should not be actionable")

tooltipText = "Unlocked strongbox"
category = addon:ClassifyItem(Context(110, { hasLoot = true }))
assert(category == "container", "unlocked container should remain actionable")

tooltipText = "Battle-Worn Locked Chest\n\"Once locked away by a careful smuggler.\"\nUse: Open the chest."
category = addon:ClassifyItem(Context(111, { hasLoot = true }))
assert(category == "container",
    "a picked box whose name or flavour mentions locked should remain actionable")

tooltipText = "Sturdy Box\n  Locked  \n<Right Click to Open>"
category = addon:ClassifyItem(Context(114, { hasLoot = true }))
assert(category == nil, "a padded Locked status line should still hide the box")

tooltipText = "You have collected all of the transmog looks contained in this cache.\n<Right Click to Open>"
category = addon:ClassifyItem(Context(264321, { hasLoot = true }))
assert(category == nil, "completed appearance cache should not be actionable")

-- BattlePetToolTip_Show copies GameTooltip:GetPoint(1). After a reload that
-- point does not exist yet, so a scan-tooltip SetBagItem on a caged pet errors.
local tooltipOverride
local surfaceArgsCalls = 0
TooltipUtil = {
    SurfaceArgs = function()
        surfaceArgsCalls = surfaceArgsCalls + 1
    end,
}
C_TooltipInfo.GetBagItem = function()
    if tooltipOverride then
        return tooltipOverride
    end
    return { lines = {} }
end
tooltipLines = nil
tooltipText = ""

local setBagItemCalls = 0
CreateFrame = function(_, name)
    return {
        SetOwner = function() end,
        ClearLines = function() end,
        GetName = function() return name end,
        NumLines = function() return 0 end,
        SetBagItem = function()
            setBagItemCalls = setBagItemCalls + 1
            error('BattlePetTooltip:SetPoint(): Usage: ("point" [, region or nil] [, "relativePoint"] [, offsetX, offsetY]')
        end,
    }
end
UIParent = UIParent or {}
addon.HideCompanionTooltips = function() end

C_PetJournal.GetPetInfoByItemID = function(itemID)
    if itemID == 271185 then
        return "Emberlyn", 1, 1, 262985, nil, nil, nil, nil, nil, nil, nil, 1, 555
    end
    if itemID == "item:271185" then
        error("GetPetInfoByItemID requires an item ID")
    end
    return nil
end

category = addon:ClassifyItem(Context(103, { link = "|Hbattlepet:77:1:1:1:1:1:0:0|h[Test Pet]|h" }))
assert(category == "pet", "battle-pet classification must not require a scan tooltip")
assert(setBagItemCalls == 0, "known battle pets must not call SetBagItem on the scan tooltip")

category = addon:ClassifyItem(Context(271185))
assert(category == "pet", "item-ID battle-pet lookup must not require a scan tooltip")
assert(setBagItemCalls == 0, "GetPetInfoByItemID pets must not call SetBagItem on the scan tooltip")

tooltipOverride = { battlePetSpeciesID = 77, lines = {} }
category = addon:ClassifyItem(Context(1628, { link = "item:1628" }))
assert(category == "pet", "TooltipData.battlePetSpeciesID must classify caged pets")
assert(setBagItemCalls == 0, "battlePetSpeciesID pets must not call SetBagItem on the scan tooltip")
assert(surfaceArgsCalls > 0, "TooltipUtil.SurfaceArgs should be used when it exists")

tooltipOverride = { battlePet = { speciesID = 77 }, lines = {} }
category = addon:ClassifyItem(Context(1629, { link = "item:1629" }))
assert(category == "pet", "nested battlePet.speciesID must still classify caged pets")
assert(setBagItemCalls == 0, "nested battlePet pets must not call SetBagItem on the scan tooltip")

tooltipOverride = {
    args = { { field = "battlePetSpeciesID", intVal = 77 } },
    lines = {},
}
category = addon:ClassifyItem(Context(1630, { link = "item:1630" }))
assert(category == "pet", "packed TooltipData.args battlePetSpeciesID must classify caged pets")
assert(setBagItemCalls == 0, "args-field battle pets must not call SetBagItem on the scan tooltip")

tooltipOverride = {
    type = Enum.TooltipDataType.BattlePet,
    hyperlink = "|Hbattlepet:77:1:1:1:1:1:0:0|h[Test Pet]|h",
    lines = {},
}
category = addon:ClassifyItem(Context(1631, { link = "item:1631" }))
assert(category == "pet", "battle-pet tooltip type plus hyperlink must classify caged pets")
assert(setBagItemCalls == 0, "battle-pet tooltip type must not call SetBagItem on the scan tooltip")

tooltipOverride = { lines = {} }
category = addon:ClassifyItem(Context(82800, {
    link = "item:82800",
    classID = 15,
    subclassID = 2,
    itemSubType = "Companion Pets",
}))
assert(setBagItemCalls == 0, "companion-pet item class must not call SetBagItem on the scan tooltip")

category = addon:ClassifyItem(Context(100, { hasLoot = true }))
assert(category == "container", "scan-tooltip SetBagItem errors must not hide openable items")
assert(setBagItemCalls == 1, "non-pet items should still fall back to the scan tooltip")

TooltipUtil = nil
tooltipOverride = { battlePetSpeciesID = 77, lines = {} }
category = addon:ClassifyItem(Context(1632, { link = "item:1632" }))
assert(category == "pet", "missing TooltipUtil.SurfaceArgs must not break battle-pet detection")

-- Explicit red restrictions apply to every collectible path, without requiring
-- IsUsableItem (some valid learn actions report false).
C_TooltipInfo.GetBagItem = function()
    return { lines = {
        { leftText = tooltipText },
        { leftText = "Requires Level 80", leftColor = { r = 1, g = 0.125, b = 0.125 } },
    } }
end
for _, fixture in ipairs({
    { id = 101, text = "Use: Teaches you how to summon this mount." },
    { id = 102, text = "Use: Add this toy to your Toy Box." },
    { id = 271185, text = "Use: Teaches you how to summon this pet." },
    { id = 999903, text = "Use: Teaches you how to summon and dismiss this companion." },
    { id = 999904, text = "Use: Add this Curio to your companion's collection." },
}) do
    tooltipText = fixture.text
    category = addon:ClassifyItem(Context(fixture.id))
    assert(category == nil, "restricted collectible must stay hidden: " .. fixture.id)
end

-- Pet reasons report ownership, and the ownership filter hides owned species.
tooltipLines = nil
C_TooltipInfo.GetBagItem = function()
    return { lines = tooltipLines or { { leftText = tooltipText } } }
end
local originalCollectedInfo = C_PetJournal.GetNumCollectedInfo
C_PetJournal.GetNumCollectedInfo = function() return 1, 3 end
tooltipText = "Lumpy\nBattle Pet"
local petContext = Context(82800, { link = "|Hbattlepet:777:1:3|h[Lumpy]|h" })
local petCategory, petReason = addon:ClassifyItem(petContext)
assert(petCategory == "pet" and petReason == "Battle pet (1/3 owned) — click to learn",
    "an owned-but-not-maxed pet should show its owned count")
assert(petContext.petSpeciesID == 777, "classification should expose the pet species")
addon.db = { petUncollectedOnly = true }
petContext = Context(82800, { link = "|Hbattlepet:777:1:3|h[Lumpy]|h" })
petCategory = addon:ClassifyItem(petContext)
assert(petCategory == nil and petContext.petSpeciesID == 777,
    "the ownership filter should hide owned species but keep their species ID")
C_PetJournal.GetNumCollectedInfo = function() return 0, 3 end
petCategory, petReason = addon:ClassifyItem(Context(82800, { link = "|Hbattlepet:777:1:3|h[Lumpy]|h" }))
assert(petCategory == "pet" and petReason == "Uncollected battle pet — click to learn",
    "the ownership filter should keep species you do not own")
addon.db = nil
C_PetJournal.GetNumCollectedInfo = originalCollectedInfo

-- Generic tooltip states use Blizzard's localized strings on other clients.
ITEM_SPELL_KNOWN = "Déjà connu"
ITEM_OPENABLE = "<Clic droit pour ouvrir>"
LOCKED = "Verrouillé"
ITEM_STARTS_QUEST = "Cet objet permet de commencer une quête"
ITEM_SPELL_TRIGGER_ONUSE = "Utiliser :"
ITEM_MIN_LEVEL = "Niveau %d requis"
ITEM_RACES_ALLOWED = "%s"
local localized = {}
assert(loadfile("Rules.lua"))("ItemFYI", localized)
assert(loadfile("Detection.lua"))("ItemFYI", localized)

tooltipText = "Coffre\n<Clic droit pour ouvrir>"
assert(localized:ClassifyItem(Context(5001)) == "container",
    "a localized right-click line should mark an openable")
tooltipText = "Coffre\nVerrouillé\n<Clic droit pour ouvrir>"
assert(localized:ClassifyItem(Context(5002)) == nil, "a localized Locked line should hide the box")
tooltipText = "Coffre\nDéjà connu\n<Clic droit pour ouvrir>"
assert(localized:ClassifyItem(Context(5003)) == nil, "a localized Already known line should hide the item")
tooltipText = "Invitation\nCet objet permet de commencer une quête"
assert(localized:ClassifyItem(Context(5004)) == "quest", "a localized quest-starter line should be detected")
tooltipLines = {
    { leftText = "Utiliser : Apprend à invoquer cette monture.", leftColor = { r = 1, g = 1, b = 1 } },
    { leftText = "Niveau 80 requis", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
assert(localized:ClassifyItem(Context(101)) == nil,
    "a red localized level requirement should hide a collectible")
tooltipLines[2] = { leftText = "Objet unique", leftColor = { r = 1, g = 0.125, b = 0.125 } }
assert(localized:ClassifyItem(Context(101)) == "mount",
    "a placeholder-only localized format must not turn every red line into a requirement")
tooltipLines = { { leftText = "Utiliser : Ouvrir le coffre." } }
assert(localized:GetTooltipSnapshot(Context(5007, { hasLoot = false, name = "Coffre" })).complete,
    "a localized Use: line should count as a complete tooltip")
tooltipLines = nil

-- Recipes: the Recipe item class plus the translated Use: line, with the
-- usual known, requirement, and usability guards.
local recipeUse = "Utiliser : Vous apprend à fabriquer un objet de test."
tooltipText = "Recette : Objet de test\n" .. recipeUse
assert(localized:ClassifyItem(Context(5101, { itemType = "Recette", classID = 9 })) == "recipe",
    "a localized recipe should be detected from its item class")
tooltipText = "Recette : Objet de test\nDéjà connu\n" .. recipeUse
assert(localized:ClassifyItem(Context(5102, { itemType = "Recette", classID = 9 })) == nil,
    "a localized known recipe must stay hidden")
tooltipLines = {
    { leftText = recipeUse, leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Niveau 80 requis", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
assert(localized:ClassifyItem(Context(5103, { itemType = "Recette", classID = 9 })) == nil,
    "a localized recipe with a red requirement must stay hidden")
tooltipLines = nil
tooltipText = "Recette : Objet de test\n" .. recipeUse
itemUsable = false
assert(localized:ClassifyItem(Context(5104, { itemType = "Recette", classID = 9 })) == nil,
    "a localized recipe this character cannot use must stay hidden")
itemUsable = true
assert(localized:ClassifyItem(Context(5105, { itemType = "Divers", classID = 15 })) == nil,
    "a translated Use: line must not make other item classes recipes")
tooltipText = "Recette : Objet de test\nObjet unique"
assert(localized:ClassifyItem(Context(5106, { itemType = "Recette", classID = 9 })) == nil,
    "a localized recipe with no Use: line must not be offered")

tooltipText = "Glyphe du test\nGlyphe\nUtiliser : Vous apprend ce glyphe de manière permanente."
assert(localized:ClassifyItem(Context(5110, { itemType = "Glyphe", classID = 16 })) == "transmog",
    "a localized glyph should be detected from its item class")
tooltipText = "Glyphe du test\nGlyphe\nDéjà connu\nUtiliser : Vous apprend ce glyphe de manière permanente."
assert(localized:ClassifyItem(Context(5111, { itemType = "Glyphe", classID = 16 })) == nil,
    "a localized known glyph must stay hidden")

-- Curios: the Consumable Curio subclasses plus the translated Use: line.
local curioUse = "Utiliser : Ajoute cette curiosité à la collection de votre compagnon."
local function CurioContext(itemID, subclassID)
    return Context(itemID, {
        name = "Malédiction", itemType = "Consommable", itemSubType = "Curiosité de combat",
        classID = 0, subclassID = subclassID or 11,
    })
end
tooltipText = "Malédiction\nCuriosité de combat\n" .. curioUse
assert(localized:ClassifyItem(CurioContext(5201)) == "curio",
    "a localized Combat Curio should be detected from its item class")
assert(localized:ClassifyItem(CurioContext(5202, 10)) == "curio",
    "a localized Utility Curio should be detected from its item class")
assert(localized:GetTooltipSnapshot(CurioContext(5203)).complete == true,
    "a localized Curio with its Use: line must not be retried")
tooltipText = "Malédiction\nCuriosité de combat\nRang 5/5\nLié"
assert(localized:GetTooltipSnapshot(CurioContext(5204)).complete == false,
    "a localized Curio missing its Use: line must be retried")
tooltipText = "Malédiction\nCuriosité de combat\nDéjà connu"
assert(localized:ClassifyItem(CurioContext(5205)) == nil
    and localized:GetTooltipSnapshot(CurioContext(5206)).complete == true,
    "a localized known Curio must be neither offered nor retried")
tooltipLines = {
    { leftText = curioUse, leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Niveau 80 requis", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
assert(localized:ClassifyItem(CurioContext(5207)) == nil,
    "a localized Curio with a red requirement must stay hidden")
tooltipLines = nil
tooltipText = "Potion de soins\nPotion\nUtiliser : Rend des points de vie."
local potion = Context(5208, { name = "Potion de soins", itemType = "Consommable", classID = 0, subclassID = 1 })
assert(localized:ClassifyItem(potion) == nil,
    "a translated Use: line must not make other consumables Curios")
tooltipText = "Potion de soins\nPotion\nRend des points de vie."
assert(localized:GetTooltipSnapshot(Context(5209, {
    name = "Potion de soins", classID = 0, subclassID = 1,
})).complete == true, "other localized consumables must not wait for a Curio action")
ITEM_SPELL_KNOWN, ITEM_OPENABLE, LOCKED, ITEM_STARTS_QUEST = nil, nil, nil, nil
ITEM_SPELL_TRIGGER_ONUSE, ITEM_MIN_LEVEL, ITEM_RACES_ALLOWED = nil, nil, nil

print("detection tests passed")
