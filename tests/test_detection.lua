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

-- "Use: Join together ..." sets: a shared plural noun or full names.
itemData[5101] = { name = "Left Rune Shard" }
itemData[5102] = { name = "Middle Rune Shard" }
itemData[5103] = { name = "Right Rune Shard" }
itemData[5104] = { name = "Sealed Box" }
itemData[5105] = { name = "Iron Key" }
tooltipText = "Left Rune Shard\nUse: Join together the Left, Middle and Right Rune Shards."
addon.itemTotals = { [5101] = 1, [5103] = 1 }
local joinContext = Context(5101, { name = "Left Rune Shard" })
category = addon:ClassifyItem(joinContext)
assert(category == nil and joinContext.dependsOnBagContents == true,
    "a join must wait for every piece and recheck when the bags change")

addon.itemTotals[5102] = 1
local joinKeys = {}
for itemID, name in pairs({ [5101] = "Left Rune Shard", [5102] = "Middle Rune Shard",
    [5103] = "Right Rune Shard" }) do
    joinContext = Context(itemID, { name = name })
    category, reason = addon:ClassifyItem(joinContext)
    assert(category == "container" and reason == "All parts ready — click to combine",
        "a shared-noun join should be offered from every piece: " .. name)
    joinKeys[joinContext.uniqueKey] = true
end
local keyCount = 0
for _ in pairs(joinKeys) do keyCount = keyCount + 1 end
assert(keyCount == 1, "every piece of one join should share a single action")

itemUsable = false
category = addon:ClassifyItem(Context(5101, { name = "Left Rune Shard" }))
assert(category == nil, "an unusable join must stay hidden")
itemUsable = true

category = addon:ClassifyItem(Context(5105, { name = "Iron Key" }))
assert(category == nil, "a join must list the item itself")

tooltipText = "Use: Join together the Left and Right Rune Shards."
category = addon:ClassifyItem(Context(5103, { name = "Right Rune Shard" }))
assert(category == "container", "a two-piece shared-noun join should be recognised")

tooltipText = "Use: Join together the Sealed Box and the Iron Key."
addon.itemTotals = { [5104] = 1, [5105] = 1 }
category = addon:ClassifyItem(Context(5105, { name = "Iron Key" }))
assert(category == "container", "a join of full item names should be recognised")
addon.itemTotals = { [5105] = 1 }
category = addon:ClassifyItem(Context(5105, { name = "Iron Key" }))
assert(category == nil, "a full-name join must wait for every piece")

-- The real map fragment wording, through the generic path (IDs without rules).
itemData[5111] = { name = "Upper Map Fragment" }
itemData[5112] = { name = "Lower Map Fragment" }
itemData[5113] = { name = "Middle Map Fragment" }
tooltipText = "Upper Map Fragment\nItem Level 1\nUse: Join together the Lower, Middle and "
    .. "Upper Map Fragments.\nSell Price: 62"
addon.itemTotals = { [5111] = 1, [5112] = 1, [5113] = 1 }
category = addon:ClassifyItem(Context(5111, { name = "Upper Map Fragment" }))
assert(category == "container", "the real map fragment wording should be recognised generically")

tooltipText = "Use: Join together the Left or Right Rune Shards."
addon.itemTotals = { [5101] = 1, [5103] = 1 }
category = addon:ClassifyItem(Context(5101, { name = "Left Rune Shard" }))
assert(category == nil, "a join with a choice of pieces is not a full set")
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

-- /ifyi why (issue #26): a fresh read names the check that hid the item.
tooltipLines = {
    { leftText = translatedKnowledgeText.ruRU, leftColor = { r = 0, g = 1, b = 0 } },
    { leftText = "Requires Midnight Alchemy (1)", leftColor = { r = 1, g = 0.125, b = 0.125 } },
}
local explained = addon:ExplainItem(Context(238539))
assert(explained.category == nil, "explain should report the hidden item")
assert(explained.knowledgeText and explained.unmetRequirement and explained.usable,
    "explain should show knowledge text matched and the red requirement")
tooltipLines = nil
explained = addon:ExplainItem(Context(238539))
assert(explained.category == "profession" and not explained.unmetRequirement,
    "explain should report an offered knowledge item")
itemUsable = false
explained = addon:ExplainItem(Context(238539))
assert(explained.category == nil and explained.usable == false,
    "explain should report an unusable item")
itemUsable = true

-- Every tooltip action ItemFYI matches, on each translated client. The text
-- is Blizzard's own (Wowhead tooltips for the item ID in each row):
-- { itemID, locale, what, category, reason prefix, bag count, Use: line }.
local translatedActions = {
    { 205876, "koKR", "customization", "transmog", "Mount customization", 1, "사용 효과: 변신 강단 주위에서 고원 비룡 꾸미기 선택지를 해제합니다." },
    { 205876, "frFR", "customization", "transmog", "Mount customization", 1, "Utilise: Débloque cette option de personnalisation pour le drake des hautes-terres sur la tribune de transformation." },
    { 205876, "deDE", "customization", "transmog", "Mount customization", 1, "Benutzen: Schaltet diese Anpassungsoption für den Hochlanddrachen frei, wenn der Gegenstand in der Nähe des Podiums der Transformation benutzt wird." },
    { 205876, "zhCN", "customization", "transmog", "Mount customization", 1, "使用:  解锁幻形讲坛处的高地幼龙的该自定义选项。" },
    { 205876, "esES", "customization", "transmog", "Mount customization", 1, "Uso: Desbloquea esta opción de personalización para el draco de las Tierras Altas en el podio de transformación." },
    { 205876, "ruRU", "customization", "transmog", "Mount customization", 1, "Использование: Открывает новый вариант персонализации для дракона нагорья у постамента трансформации." },
    { 205876, "ptBR", "customization", "transmog", "Mount customization", 1, "Uso: Desbloqueia esta opção de personalização para o Draco do Planalto na Tribuna de Transformação." },
    { 205876, "itIT", "customization", "transmog", "Mount customization", 1, "Usa: Sblocca quest'opzione di personalizzazione per il Draco delle Alture presso il Podio della Trasformazione." },
    { 225542, "koKR", "dirigible customization", "transmog", "Mount customization", 1, "사용 효과: 해당 구렁 탐험가의 비행선 꾸미기 선택지를 해제하여 변신 강단에서 사용할 수 있도록 합니다." },
    { 225542, "frFR", "dirigible customization", "transmog", "Mount customization", 1, "Utilise: Débloque cette option de personnalisation pour le dirigeable des archéologues sur la tribune de transformation." },
    { 225542, "deDE", "dirigible customization", "transmog", "Mount customization", 1, "Benutzen: Schaltet diese Anpassungsoption für das Luftschiff des Tiefenforschers frei, wenn der Gegenstand in der Nähe des Podiums der Transformation benutzt wird." },
    { 225542, "zhCN", "dirigible customization", "transmog", "Mount customization", 1, "使用:  解锁幻形讲坛处的地下堡行者的飞船的该自定义选项。" },
    { 225542, "esES", "dirigible customization", "transmog", "Mount customization", 1, "Uso: Desbloquea esta opción de personalización para el dirigible de explorador de profundidades en el podio de transformación." },
    { 225542, "ruRU", "dirigible customization", "transmog", "Mount customization", 1, "Использование: Открывает новый вариант персонализации дирижабля для вылазок у постамента трансформации." },
    { 225542, "ptBR", "dirigible customization", "transmog", "Mount customization", 1, "Uso: Desbloqueia esta opção de personalização para o Dirigível do Imersor na Tribuna de Transformação." },
    { 225542, "itIT", "dirigible customization", "transmog", "Mount customization", 1, "Usa: Sblocca questa opzione di personalizzazione per il Dirigibile delle Scorribande presso il Podio della Trasformazione." },
    { 262951, "koKR", "gravestone", "transmog", "Delver cosmetic", 1, "사용 효과: 실버문 구렁 탐험가 본부에서 사용 가능한 묘비 꾸미기 선택지를 해제합니다." },
    { 262951, "frFR", "gravestone", "transmog", "Delver cosmetic", 1, "Utilise: Débloque cette option ornementale pour pierre tombale au quartier général des archéologues de Lune-d’Argent." },
    { 262951, "deDE", "gravestone", "transmog", "Delver cosmetic", 1, "Benutzen: Schaltet diese kosmetische Option für Grabsteine im Tiefenforscherhauptquartier in Silbermond frei." },
    { 262951, "zhCN", "gravestone", "transmog", "Delver cosmetic", 1, "使用:  在银月城的地下堡行者总部解锁此墓碑外观选项。" },
    { 262951, "esES", "gravestone", "transmog", "Delver cosmetic", 1, "Uso: Desbloquea esta opción cosmética de lápida en el Cuartel de los Exploradores de las Profundidades de Lunargenta." },
    { 262951, "ruRU", "gravestone", "transmog", "Delver cosmetic", 1, "Использование: Открывает декоративное надгробие в штабе исследователей в Луносвете." },
    { 262951, "ptBR", "gravestone", "transmog", "Delver cosmetic", 1, "Uso: Desbloqueia esta opção cosmética para Lápide no Quartel-general do Imersor, em Luaprata." },
    { 262951, "itIT", "gravestone", "transmog", "Delver cosmetic", 1, "Usa: Sblocca questa opzione cosmetica per la lapide presso il Quartier Generale delle Scorribande a Lunargenta." },
    { 275936, "koKR", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "사용 효과: 구렁 탐사봇 7001을 업데이트하여 목적지 매트릭스에 한밤 구렁을 추가합니다." },
    { 275936, "frFR", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "Utilise: Vous effectuez une mise à jour de votre Méca-Gouffre 7001, ce qui ajoutera les Gouffres de Midnight à sa matrice de destinations." },
    { 275936, "deDE", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "Benutzen: Aktualisiert Euren Tiefenbot 7001, wodurch die Tiefen von Midnight zu dessen Reisematrix hinzugefügt werden." },
    { 275936, "zhCN", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "使用:  更新你的地下堡机器人7001型，将至暗之夜地下堡添加至其目标矩阵。" },
    { 275936, "esES", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "Uso: Actualiza tu Profundibot 7001 y añade profundidades de Midnight a su sistema." },
    { 275936, "ruRU", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "Использование: Добавляет вылазки Midnight в матрицу назначений \"Вылазкобота-7001\"." },
    { 275936, "ptBR", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "Uso: Atualiza seu Imersobô 7001, adicionando as Imersões de Midnight à matriz de destinos do dispositivo." },
    { 275936, "itIT", "Delve-O-Bot chip", "toy", "Delve-O-Bot upgrade", 1, "Usa: Aggiorna il tuo Scorribot 7001, aggiungendo le Scorribande di Midnight alla sua matrice di destinazione." },
    { 213181, "koKR", "Pepe costume", "transmog", "Pepe costume", 1, "사용 효과: 소환된 피프가 때때로 용 의상을 입습니다." },
    { 213181, "frFR", "Pepe costume", "transmog", "Pepe costume", 1, "Utilise: Lors de son invocation, Pépé portera parfois une tenue de Dragon." },
    { 213181, "deDE", "Pepe costume", "transmog", "Pepe costume", 1, "Benutzen: Wenn Pepe beschworen wird, ist er manchmal gekleidet wie ein Drache." },
    { 213181, "zhCN", "Pepe costume", "transmog", "Pepe costume", 1, "使用:  召唤后，佩佩偶尔会打扮成巨龙的模样。" },
    { 213181, "esES", "Pepe costume", "transmog", "Pepe costume", 1, "Uso: Al ser invocado, es posible que Pepe vaya disfrazado de dragón." },
    { 213181, "ruRU", "Pepe costume", "transmog", "Pepe costume", 1, "Использование: Призванный Пепе иногда будет одет, как дракон." },
    { 213181, "ptBR", "Pepe costume", "transmog", "Pepe costume", 1, "Uso: Quando evocado, Pepe às vezes vem vestido de dragão." },
    { 213181, "itIT", "Pepe costume", "transmog", "Pepe costume", 1, "Usa: Quando compare, Pepe a volte si presenta travestito da drago." },
    { 127865, "koKR", "Pepe costume", "transmog", "Pepe costume", 1, "사용 효과: 소환된 피프가 때때로 바이킹 의상을 입습니다." },
    { 127865, "frFR", "Pepe costume", "transmog", "Pepe costume", 1, "Utilise: Lors de son invocation, Pépé portera parfois une tenue de viking." },
    { 127865, "deDE", "Pepe costume", "transmog", "Pepe costume", 1, "Benutzen: Wenn Pepe beschworen wird, ist er manchmal gekleidet wie ein Wikinger." },
    { 127865, "zhCN", "Pepe costume", "transmog", "Pepe costume", 1, "使用:  召唤时，佩佩偶尔会打扮成维京人的模样。" },
    { 127865, "esES", "Pepe costume", "transmog", "Pepe costume", 1, "Uso: Al ser invocado, es posible que Pepe vaya disfrazado de vikingo." },
    { 127865, "ruRU", "Pepe costume", "transmog", "Pepe costume", 1, "Использование: Призванный Пепе иногда будет одет, как викинг." },
    { 127865, "ptBR", "Pepe costume", "transmog", "Pepe costume", 1, "Uso: Ao ser evocado, Pepe às vezes vem vestido de viking." },
    { 127865, "itIT", "Pepe costume", "transmog", "Pepe costume", 1, "Usa: Quando compare, Pepe a volte si presenta travestito da vichingo." },
    { 118572, "koKR", "weapon illusion", "transmog", "Weapon illusion", 1, "사용 효과: 라그나로스의 불길 무기 마법부여의 형상을 수집합니다." },
    { 118572, "frFR", "weapon illusion", "transmog", "Weapon illusion", 1, "Utilise: Vous obtenez l’apparence de l’enchantement d’arme Flammes de Ragnaros." },
    { 118572, "deDE", "weapon illusion", "transmog", "Weapon illusion", 1, "Benutzen: Sammelt die Waffenillusionsvorlage 'Flammen von Ragnaros'." },
    { 118572, "zhCN", "weapon illusion", "transmog", "Weapon illusion", 1, "使用:  收集拉格纳罗斯的怒焰的武器附魔外观。" },
    { 118572, "esES", "weapon illusion", "transmog", "Weapon illusion", 1, "Uso: Recoge la aparición del encantamiento de arma Llamas de Ragnaros." },
    { 118572, "ruRU", "weapon illusion", "transmog", "Weapon illusion", 1, "Использование: Дает иллюзию чар для оружия \"Пламя Рагнароса\"." },
    { 118572, "ptBR", "weapon illusion", "transmog", "Weapon illusion", 1, "Uso: Coleta a aparência de encantamento de armas de Chamas de Ragnaros." },
    { 118572, "itIT", "weapon illusion", "transmog", "Weapon illusion", 1, "Usa: Ottieni l'aspetto dell'incantamento per arma Fiamme di Ragnaros." },
    { 191002, "koKR", "class set token", "transmog", "Tier token", 1, "사용 효과: 자신의 직업에 적합한 태초의 존재의 매장터 직업 세트 귀속 아이템을 만듭니다." },
    { 191002, "frFR", "class set token", "transmog", "Tier token", 1, "Utilise: Vous créez un objet d’ensemble de classe du sépulcre des Fondateurs. Il vous sera lié et sera adapté à votre classe." },
    { 191002, "deDE", "class set token", "transmog", "Tier token", 1, "Benutzen: Erschafft einen seelengebundenen Klassensetgegenstand des Mausoleums der Ersten, der zu Eurer Klasse passt." },
    { 191002, "zhCN", "class set token", "transmog", "Tier token", 1, "使用:  制造一件适用于你职业的初诞者圣墓职业套装灵魂绑定物品。" },
    { 191002, "esES", "class set token", "transmog", "Tier token", 1, "Uso: Crea un objeto de conjunto de clase del Sepulcro de los Primeros apropiado para tu clase que se liga al alma." },
    { 191002, "ruRU", "class set token", "transmog", "Tier token", 1, "Использование: Создать персональный предмет классового комплекта из Гробницы Предвечных, который подходит для вашего класса." },
    { 191002, "ptBR", "class set token", "transmog", "Tier token", 1, "Uso: Cria um item vinculado do Conjunto de Classe do Sepulcro dos Primogênitos adequado à sua classe." },
    { 191002, "itIT", "class set token", "transmog", "Tier token", 1, "Usa: Crea un pezzo d'equipaggiamento vincolato del Set di classe Sepolcro dei Primi, in base alla tua classe." },
    { 249366, "koKR", "Nullcore set token", "transmog", "Tier token", 1, "사용 효과: 자신의 직업에 적합한 세트 어깨보호구 귀속 아이템을 합성합니다." },
    { 249366, "frFR", "Nullcore set token", "transmog", "Tier token", 1, "Utilise: Vous synthétisez un objet d’ensemble pour les épaules. Il vous sera lié et adapté à votre classe." },
    { 249366, "deDE", "Nullcore set token", "transmog", "Tier token", 1, "Benutzen: Synthetisiert einen seelengebundenen Schultersetgegenstand, der zu Eurer Klasse passt." },
    { 249366, "zhCN", "Nullcore set token", "transmog", "Tier token", 1, "使用:  为你的职业合成一个灵魂绑定的套装肩部物品。" },
    { 249366, "esES", "Nullcore set token", "transmog", "Tier token", 1, "Uso: Sintetiza un objeto de hombros ligado al alma y apropiado para tu clase." },
    { 249366, "ruRU", "Nullcore set token", "transmog", "Tier token", 1, "Использование: Синтезировать персональные подходящие вашему классу наплечники из комплекта." },
    { 249366, "ptBR", "Nullcore set token", "transmog", "Tier token", 1, "Uso: Sintetiza um item para os ombros do conjunto vinculado adequado para a sua classe." },
    { 249366, "itIT", "Nullcore set token", "transmog", "Tier token", 1, "Usa: Sintetizza un pezzo d'equipaggiamento vincolato per spalle del set in base alla tua classe." },
    { 124561, "koKR", "loot spec token", "transmog", "Gear token", 1, "사용 효과: 자신의 전리품 획득 시 전문" },
    { 124561, "frFR", "loot spec token", "transmog", "Gear token", 1, "Utilise: Crée un objet correspondant à votre spécialisation de butin. Il vous sera lié." },
    { 124561, "deDE", "loot spec token", "transmog", "Gear token", 1, "Benutzen: Erschafft einen seelengebundenen Gegenstand, der für Eure Beutespezialisierung nützlich ist." },
    { 124561, "zhCN", "loot spec token", "transmog", "Gear token", 1, "使用:  制造一件适用于你当前拾取专精" },
    { 124561, "esES", "loot spec token", "transmog", "Gear token", 1, "Uso: Crea un objeto ligado al alma útil para tu especialización de botín." },
    { 124561, "ruRU", "loot spec token", "transmog", "Gear token", 1, "Использование: Создать персональный предмет, соответствующий вашей специализации для добычи." },
    { 124561, "ptBR", "loot spec token", "transmog", "Gear token", 1, "Uso: Cria um item vinculado adequado à sua Especialização de Saque." },
    { 124561, "itIT", "loot spec token", "transmog", "Gear token", 1, "Usa: Crea un pezzo d'equipaggiamento vincolato, in base alla tua specializzazione per il bottino attuale." },
    { 249745, "koKR", "ensemble", "transmog", "Uncollected appearance", 1, "사용 효과: 이 방어구 세트 형상을 획득합니다." },
    { 249745, "frFR", "ensemble", "transmog", "Uncollected appearance", 1, "Utilise: Vous collectionnez les apparences de cet ensemble d’armure." },
    { 249745, "deDE", "ensemble", "transmog", "Uncollected appearance", 1, "Benutzen: Sammelt die Vorlagen dieses Rüstungssets." },
    { 249745, "zhCN", "ensemble", "transmog", "Uncollected appearance", 1, "使用:  收集这套护甲套装外观。" },
    { 249745, "esES", "ensemble", "transmog", "Uncollected appearance", 1, "Uso: Reúne las apariencias de este conjunto de armadura." },
    { 249745, "ruRU", "ensemble", "transmog", "Uncollected appearance", 1, "Использование: Дает иллюзию внешнего вида этого комплекта доспехов." },
    { 249745, "ptBR", "ensemble", "transmog", "Uncollected appearance", 1, "Uso: Coleta as aparências deste conjunto de armadura." },
    { 249745, "itIT", "ensemble", "transmog", "Uncollected appearance", 1, "Usa: Ottieni gli aspetti dell'equipaggiamento di questo set." },
    { 150372, "koKR", "arsenal", "transmog", "Uncollected appearance", 1, "사용 효과: 아지노스의 쌍날검 형상을 획득합니다." },
    { 150372, "frFR", "arsenal", "transmog", "Uncollected appearance", 1, "Utilise: Vous collectionnez les apparences des glaives de guerre d’Azzinoth." },
    { 150372, "deDE", "arsenal", "transmog", "Uncollected appearance", 1, "Benutzen: Sammelt die Vorlagen der Kriegsgleven von Azzinoth." },
    { 150372, "zhCN", "arsenal", "transmog", "Uncollected appearance", 1, "使用:  收集埃辛诺斯战刃的外观。" },
    { 150372, "esES", "arsenal", "transmog", "Uncollected appearance", 1, "Uso: Reúne las apariencias de las gujas de guerra de Azzinoth." },
    { 150372, "ruRU", "arsenal", "transmog", "Uncollected appearance", 1, "Использование: Дает иллюзию внешнего вида боевых клинков Аззинота." },
    { 150372, "ptBR", "arsenal", "transmog", "Uncollected appearance", 1, "Uso: Coleta as aparências das Glaives de Guerra de Azzinoth." },
    { 150372, "itIT", "arsenal", "transmog", "Uncollected appearance", 1, "Usa: Ottieni gli aspetti dell'equipaggiamento dell'arsenale Lame da Guerra di Azzinoth." },
    { 152396, "koKR", "weapon arsenal", "transmog", "Uncollected appearance", 1, "사용 효과: 빛벼림 무기 형상을 수집합니다." },
    { 152396, "frFR", "weapon arsenal", "transmog", "Uncollected appearance", 1, "Utilise: Vous collectionnez les apparences d’armes sancteforge." },
    { 152396, "deDE", "weapon arsenal", "transmog", "Uncollected appearance", 1, "Benutzen: Sammelt die Vorlagen der lichtgeschmiedeten Waffen." },
    { 152396, "zhCN", "weapon arsenal", "transmog", "Uncollected appearance", 1, "使用:  收集光铸武器外观。" },
    { 152396, "esES", "weapon arsenal", "transmog", "Uncollected appearance", 1, "Uso: Reúne las apariencias de armas forjadas por la Luz." },
    { 152396, "ruRU", "weapon arsenal", "transmog", "Uncollected appearance", 1, "Использование: Получить варианты внешнего вида оружия из светостали." },
    { 152396, "ptBR", "weapon arsenal", "transmog", "Uncollected appearance", 1, "Uso: Coleta as aparências de armas Forjadas a Luz." },
    { 152396, "itIT", "weapon arsenal", "transmog", "Uncollected appearance", 1, "Usa: Ottieni gli aspetti dell'arsenale Armi Forgialuce." },
    { 233220, "koKR", "warband appearance", "transmog", "Uncollected appearance", 1, "사용 효과: 이 형상을 전투부대 수집품에 추가합니다." },
    { 233220, "deDE", "warband appearance", "transmog", "Uncollected appearance", 1, "Benutzen: Diese Vorlage zur Kriegsmeutensammlung hinzufügen." },
    { 233220, "zhCN", "warband appearance", "transmog", "Uncollected appearance", 1, "使用：将此外观添加到你的战团收藏中。" },
    { 233220, "esES", "warband appearance", "transmog", "Uncollected appearance", 1, "Uso: Añade esta apariencia a la colección de banda guerrera." },
    { 233220, "ruRU", "warband appearance", "transmog", "Uncollected appearance", 1, "Использование: добавляет эту иллюзию для трансмогрификации в коллекцию вашего отряда." },
    { 233220, "ptBR", "warband appearance", "transmog", "Uncollected appearance", 1, "Usar: adiciona esta aparência à coleção do Bando de Guerra." },
    { 233220, "itIT", "warband appearance", "transmog", "Uncollected appearance", 1, "Usa: Aggiungi questo aspetto alla collezione della Brigata." },
    { 263321, "koKR", "house chest decor", "decor", "Housing decor", 1, "사용 효과: 이 장식을 집 보관함에 추가합니다." },
    { 263321, "frFR", "house chest decor", "decor", "Housing decor", 1, "Utilise: Placez cet élément de décoration dans votre coffre de maison." },
    { 263321, "deDE", "house chest decor", "decor", "Housing decor", 1, "Benutzen: Fügt diese Dekoration zu Eurer Haustruhe hinzu." },
    { 263321, "zhCN", "house chest decor", "decor", "Housing decor", 1, "使用:  将此装饰添加到你的住宅收纳箱中。" },
    { 263321, "esES", "house chest decor", "decor", "Housing decor", 1, "Uso: Añade este adorno al cofre de tu casa." },
    { 263321, "ruRU", "house chest decor", "decor", "Housing decor", 1, "Использование: Добавить предмет декора в домашний сундук." },
    { 263321, "ptBR", "house chest decor", "decor", "Housing decor", 1, "Uso: Coloca esta decoração no baú da sua casa." },
    { 263321, "itIT", "house chest decor", "decor", "Housing decor", 1, "Usa: Aggiunge questa decorazione al tuo Forziere della Casa." },
    { 111651, "koKR", "gut and clean", "profession", "Fish ready", 5, "사용 효과: 작은 통통 망둑어 5마리의 내장을 발라내고 손질합니다." },
    { 111651, "frFR", "gut and clean", "profession", "Fish ready", 5, "Utilise: Ouvrir et vider 5 petits dormeurs tachetés." },
    { 111651, "deDE", "gut and clean", "profession", "Fish ready", 5, "Benutzen: Nehmt 5 kleine dicke Schläfer aus und säubert sie." },
    { 111651, "zhCN", "gut and clean", "profession", "Fish ready", 5, "使用:  宰杀并清洁5条小型塘鲈。" },
    { 111651, "esES", "gut and clean", "profession", "Fish ready", 5, "Uso: Destripa y limpia 5 cotos gordos pequeños." },
    { 111651, "ruRU", "gut and clean", "profession", "Fish ready", 5, "Использование: Разделать 5 малых толстопузиков:малых толстопузиков." },
    { 111651, "ptBR", "gut and clean", "profession", "Fish ready", 5, "Uso: Estripar e limpar 5 Pestanas Gordos Pequenos." },
    { 111651, "itIT", "gut and clean", "profession", "Fish ready", 5, "Usa: Sventri e pulisci 5 Piccoli Eleotridi Grassi." },
    { 238378, "koKR", "gut one fish", "profession", "Profession material", 1, "사용 효과: 일렁이는 세이렌을 절단합니다. 이 괴물 같으니." },
    { 238378, "frFR", "gut one fish", "profession", "Profession material", 1, "Utilise: Vous étripez l’étinsirène. Espèce de monstre." },
    { 238378, "deDE", "gut one fish", "profession", "Profession material", 1, "Benutzen: Weidet die Schimmersirene aus. Ihr Monster." },
    { 238378, "zhCN", "gut one fish", "profession", "Profession material", 1, "使用:  宰杀烁光海妖。你这个怪物。" },
    { 238378, "esES", "gut one fish", "profession", "Profession material", 1, "Uso: Destripa a la sirenacentella. Eres un monstruo." },
    { 238378, "ruRU", "gut one fish", "profession", "Profession material", 1, "Использование: Вспороть живот мерцающей сирене. Чудовище ты, и больше никто." },
    { 238378, "ptBR", "gut one fish", "profession", "Profession material", 1, "Uso: Destripa a Sirena Cintilante. Seu monstro!" },
    { 238378, "itIT", "gut one fish", "profession", "Profession material", 1, "Usa: Permette di eviscerare la Sirenaurea. Mostro." },
    { 199346, "koKR", "salvage", "profession", "Profession material", 1, "사용 효과: 서리지느러미 다랑어에서 쓸 만한 부위를 챙깁니다." },
    { 199346, "frFR", "salvage", "profession", "Profession material", 1, "Utilise: Vous récupérez tout ce que vous pouvez sur le thon frimageoire." },
    { 199346, "deDE", "salvage", "profession", "Profession material", 1, "Benutzen: Bergt aus dem Raureifflossenthunfisch so viel Material, wie ihr könnt." },
    { 199346, "zhCN", "salvage", "profession", "Profession material", 1, "使用:  从淞鳍金枪鱼身上尽可能进行回收。" },
    { 199346, "esES", "salvage", "profession", "Profession material", 1, "Uso: Recupera lo que puedas del atún hieloaleta." },
    { 199346, "ruRU", "salvage", "profession", "Profession material", 1, "Использование: Выбрать уцелевшие куски льдистого тунца." },
    { 199346, "ptBR", "salvage", "profession", "Profession material", 1, "Uso: Salva o que for possível do Atum Barbatana-da-geada." },
    { 199346, "itIT", "salvage", "profession", "Profession material", 1, "Usa: Recupera tutto il possibile dal Tonno Pinnabrina." },
    { 72018, "koKR", "disenchant to produce", "profession", "Profession material", 1, "사용 효과: 이 아이템에서 마력을 추출하여 예언자의 먼지를 얻습니다." },
    { 72018, "frFR", "disenchant to produce", "profession", "Profession material", 1, "Utilise: Désenchantez cet objet pour obtenir de la Poudre de devin." },
    { 72018, "deDE", "disenchant to produce", "profession", "Profession material", 1, "Benutzen: Entzaubert diesen Gegenstand, um Wahrsagerstaub zu erhalten." },
    { 72018, "zhCN", "disenchant to produce", "profession", "Profession material", 1, "使用:  分解这个物品可获得占卜者之尘。" },
    { 72018, "esES", "disenchant to produce", "profession", "Profession material", 1, "Uso: Desencanta este objeto para crear polvo de veritas." },
    { 72018, "ruRU", "disenchant to produce", "profession", "Profession material", 1, "Использование: Распыление предмета для получения пыли Воржея." },
    { 72018, "ptBR", "disenchant to produce", "profession", "Profession material", 1, "Uso: Desencanta este item para produzir Pó do Adivinho." },
    { 72018, "itIT", "disenchant to produce", "profession", "Profession material", 1, "Usa: Disincanta quest'oggetto per ricavarne la Polvere dell'Indovino." },
    { 254875, "koKR", "skill increase", "profession", "Permanent profession skill", 1, "사용 효과: 한밤 낚시 숙련도가 100만큼 증가하며, 최대 한도는 300입니다." },
    { 254875, "frFR", "skill increase", "profession", "Permanent profession skill", 1, "Utilise: Augmente la compétence en pêche de Midnight de 100, jusqu’à un maximum de 300." },
    { 254875, "deDE", "skill increase", "profession", "Permanent profession skill", 1, "Benutzen: Erhöht Eure Fertigkeit im Angeln von Midnight um 100, bis zu einem Maximum von 300." },
    { 254875, "zhCN", "skill increase", "profession", "Permanent profession skill", 1, "使用:  使至暗之夜钓鱼技能提高100点，最高可达300点。" },
    { 254875, "esES", "skill increase", "profession", "Permanent profession skill", 1, "Uso: Aumenta 100 p. la habilidad en pesca de Midnight, hasta un máximo de 300." },
    { 254875, "ruRU", "skill increase", "profession", "Permanent profession skill", 1, "Использование: Повышает навык рыбной ловли Midnight на 100 вплоть до 300." },
    { 254875, "ptBR", "skill increase", "profession", "Permanent profession skill", 1, "Uso: Aumenta em 100 a perícia em Pesca de Midnight, até um máximo de 300." },
    { 254875, "itIT", "skill increase", "profession", "Permanent profession skill", 1, "Usa: Aumenta la competenza in Pesca di Midnight di 100, fino a un massimo di 300." },
    { 101436, "koKR", "garrison resources", "progress", "Garrison Resources", 1, "사용 효과: 25의 주둔지 자원을 얻습니다. (5 초 재사용 대기시간)" },
    { 101436, "frFR", "garrison resources", "progress", "Garrison Resources", 1, "Utilise: Recevez 25 ressources de fief. (5 S Recharge)" },
    { 101436, "deDE", "garrison resources", "progress", "Garrison Resources", 1, "Benutzen: Erhaltet 25 Garnisonsressourcen. (5 Sek. Abklingzeit)" },
    { 101436, "zhCN", "garrison resources", "progress", "Garrison Resources", 1, "使用:  获得25点要塞资源。 (5​秒 冷却)" },
    { 101436, "esES", "garrison resources", "progress", "Garrison Resources", 1, "Uso: Obtienes 25 recursos de la ciudadela. (5 Seg Reutilización)" },
    { 101436, "ruRU", "garrison resources", "progress", "Garrison Resources", 1, "Использование: Получение 25 ед. ресурсов гарнизона. (5 Сек Восстановление)" },
    { 101436, "ptBR", "garrison resources", "progress", "Garrison Resources", 1, "Uso: Ganha 25 Recursos da Guarnição. (5 Seg Recarga)" },
    { 101436, "itIT", "garrison resources", "progress", "Garrison Resources", 1, "Usa: Fornisce 25 Risorse per la Guarnigione. (5 S Recupero)" },
    { 127892, "koKR", "naval equipment", "progress", "Naval equipment", 1, "사용 효과: 함선에 Q-43 딸랑이 기뢰를 장착합니다." },
    { 127892, "frFR", "naval equipment", "progress", "Naval equipment", 1, "Utilise: Équipez un navire de mines sonores Q-43." },
    { 127892, "deDE", "naval equipment", "progress", "Naval equipment", 1, "Benutzen: Rüstet ein Kriegsschiff mit Q43-Radaumacherminen aus." },
    { 127892, "zhCN", "naval equipment", "progress", "Naval equipment", 1, "使用:  为舰船装备Q-43噪音水雷。" },
    { 127892, "esES", "naval equipment", "progress", "Naval equipment", 1, "Uso: Equipa un barco con minas ruidosas Q-43." },
    { 127892, "ruRU", "naval equipment", "progress", "Naval equipment", 1, "Использование: Оснастить корабль шумовыми минами К-43." },
    { 127892, "ptBR", "naval equipment", "progress", "Naval equipment", 1, "Uso: Equipa um navio com Minas Sonoras Q-43." },
    { 127892, "itIT", "naval equipment", "progress", "Naval equipment", 1, "Usa: Equipaggia una nave con delle Mine Soniche Q-43." },
    { 120302, "koKR", "follower token", "progress", "Follower upgrade", 1, "사용 효과: 고급, 희귀, 또는 영웅 등급의 추종자 무기 연마제를 만들어냅니다." },
    { 120302, "frFR", "follower token", "progress", "Follower upgrade", 1, "Utilise: Crée une amélioration d’arme de sujet peu commune, rare ou épique." },
    { 120302, "deDE", "follower token", "progress", "Follower upgrade", 1, "Benutzen: Erschafft eine ungewöhnliche, seltene oder epische Waffenverbesserung für Anhänger." },
    { 120302, "zhCN", "follower token", "progress", "Follower upgrade", 1, "使用:  制造一件优秀、精良或史诗品质的追随者武器强化徽记。" },
    { 120302, "esES", "follower token", "progress", "Follower upgrade", 1, "Uso: Crea una mejora de arma inusual, poco común o épica para un seguidor." },
    { 120302, "ruRU", "follower token", "progress", "Follower upgrade", 1, "Использование: Создает необычное, редкое или эпическое улучшение для оружия соратника." },
    { 120302, "ptBR", "follower token", "progress", "Follower upgrade", 1, "Uso: Cria um aprimoramento de arma de seguidor incomum, raro ou épico." },
    { 120302, "itIT", "follower token", "progress", "Follower upgrade", 1, "Usa: Crea un incantamento per arma pregiato, raro o epico per un seguace." },
    { 137209, "koKR", "champion token", "progress", "Follower upgrade", 1, "사용 효과: 고급, 희귀, 또는 영웅 등급의 용사 방어구 세트를 만들어냅니다." },
    { 137209, "frFR", "champion token", "progress", "Follower upgrade", 1, "Utilise: Crée une amélioration d’armure de champion inhabituelle, rare ou épique." },
    { 137209, "deDE", "champion token", "progress", "Follower upgrade", 1, "Benutzen: Erschafft eine ungewöhnliche, seltene oder epische Rüstungsverbesserung für Champions." },
    { 137209, "zhCN", "champion token", "progress", "Follower upgrade", 1, "使用:  制造一件优秀、精良或史诗品质的勇士护甲强化徽记。" },
    { 137209, "esES", "champion token", "progress", "Follower upgrade", 1, "Uso: Crea una mejora de armadura inusual, poco común o épica para un campeón." },
    { 137209, "ruRU", "champion token", "progress", "Follower upgrade", 1, "Использование: Создает необычное, редкое или эпическое улучшение для доспехов защитника." },
    { 137209, "ptBR", "champion token", "progress", "Follower upgrade", 1, "Uso: Cria um aprimoramento de armadura de Campeão incomum, raro ou épico." },
    { 137209, "itIT", "champion token", "progress", "Follower upgrade", 1, "Usa: Crea un incantamento per armatura pregiato, raro o epico per un campione." },
    { 282424, "koKR", "labyrinth power", "progress", "Labyrinth power", 1, "사용 효과: 아킬존의 신속함을 영구적으로 얻습니다. 완료한 미궁 방 하나당 이동 속도 증가 효과가 중첩됩니다." },
    { 282424, "frFR", "labyrinth power", "progress", "Labyrinth power", 1, "Utilise: Vous obtenez définitivement Rapidité d’Akil’zon, ce qui augmente votre vitesse de déplacement chaque fois que vous terminez une salle du labyrinthe." },
    { 282424, "deDE", "labyrinth power", "progress", "Labyrinth power", 1, "Benutzen: Erhaltet dauerhaft Akil'zons Schnelligkeit, wodurch ihr für jede abgeschlossene Labyrinthkammer eine kumulierbare Bewegungsgeschwindigkeit erhaltet." },
    { 282424, "zhCN", "labyrinth power", "progress", "Labyrinth power", 1, "使用:  永久获得埃基尔松的迅捷，每完成一个迷宫房间，即可获得叠加的移动速度。" },
    { 282424, "esES", "labyrinth power", "progress", "Labyrinth power", 1, "Uso: Obtienes Presteza de Akil'zon de forma permanente, lo que te otorga velocidad de movimiento acumulable por cada cámara de laberinto completada." },
    { 282424, "ruRU", "labyrinth power", "progress", "Labyrinth power", 1, "Использование: Вы навсегда получаете стремительность Акил'зон. Ваша скорость передвижения повышается после каждой пройденной залы Лабиринта." },
    { 282424, "ptBR", "labyrinth power", "progress", "Labyrinth power", 1, "Uso: Recebe permanentemente Rapidez de Akil’zon, que concede velocidade de movimento que acumula a cada câmara do labirinto concluída." },
    { 282424, "itIT", "labyrinth power", "progress", "Labyrinth power", 1, "Usa: Conferisce permanentemente Rapidità di Akil'zon, che fornisce aumenti alla velocità di movimento cumulabili per ogni camera del Labirinto completata." },
    { 282718, "koKR", "labyrinth power", "progress", "Labyrinth power", 1, "사용 효과: 할라지의 장막을 영구적으로 얻어 미궁 안에서 한 번 죽음을 모면할 수 있습니다." },
    { 282718, "frFR", "labyrinth power", "progress", "Labyrinth power", 1, "Utilise: Vous obtenez définitivement Voile d’Halazzi, ce qui vous permet de tromper la mort une fois dans le labyrinthe." },
    { 282718, "deDE", "labyrinth power", "progress", "Labyrinth power", 1, "Benutzen: Erhaltet dauerhaft Halazzis Schleier, mit dem ihr den Tod einmal im Labyrinth überlisten könnt." },
    { 282718, "zhCN", "labyrinth power", "progress", "Labyrinth power", 1, "使用:  永久获得哈尔拉兹之幕，使你在迷宫内有一次免于死亡的机会。" },
    { 282718, "esES", "labyrinth power", "progress", "Labyrinth power", 1, "Uso: Obtienes Sudario de Halazzi de forma permanente, lo que te permite burlar a la muerte dentro del laberinto." },
    { 282718, "ruRU", "labyrinth power", "progress", "Labyrinth power", 1, "Использование: Вы навсегда получаете покров Халаззи, позволяющий один раз избежать смерти, пока вы находитесь в Лабиринте." },
    { 282718, "ptBR", "labyrinth power", "progress", "Labyrinth power", 1, "Uso: Recebe permanentemente Mortalha de Halazzi, que permite escapar da morte uma vez dentro do labirinto." },
    { 282718, "itIT", "labyrinth power", "progress", "Labyrinth power", 1, "Usa: Conferisce permanentemente Manto di Halazzi, consentendo di evitare la morte una volta all'interno del Labirinto." },
    { 152957, "koKR", "reputation insignia", "progress", "Reputation token", 1, "사용 효과: 빛의 군대에 대한 평판이 250만큼 증가합니다. (2 초 재사용 대기시간)" },
    { 152957, "frFR", "reputation insignia", "progress", "Reputation token", 1, "Utilise: Augmente de 250 la réputation auprès de l’armée de la Lumière. (2 S Recharge)" },
    { 152957, "deDE", "reputation insignia", "progress", "Reputation token", 1, "Benutzen: Gewährt 250 Ruf bei der Armee des Lichts. (2 Sek. Abklingzeit)" },
    { 152957, "zhCN", "reputation insignia", "progress", "Reputation token", 1, "使用:  在圣光军团中获得250点声望。 (2​秒 冷却)" },
    { 152957, "esES", "reputation insignia", "progress", "Reputation token", 1, "Uso: Otorga 250 p. de reputación con el Ejército de la Luz. (2 Seg Reutilización)" },
    { 152957, "ruRU", "reputation insignia", "progress", "Reputation token", 1, "Использование: Улучшает отношение Армии Света к вам на 250. (2 Сек Восстановление)" },
    { 152957, "ptBR", "reputation insignia", "progress", "Reputation token", 1, "Uso: Concede 250 de reputação com o Exército da Luz. (2 Seg Recarga)" },
    { 152957, "itIT", "reputation insignia", "progress", "Reputation token", 1, "Usa: Aumenta di 250 la reputazione con l'Armata della Luce. (2 S Recupero)" },
    { 254759, "koKR", "reputation increase", "progress", "Reputation token", 1, "사용 효과: 죽지 않는 군대에 대한 평판이 300만큼 증가합니다." },
    { 254759, "frFR", "reputation increase", "progress", "Reputation token", 1, "Utilise: Augmente votre réputation auprès de l’Armée immortelle de 300." },
    { 254759, "deDE", "reputation increase", "progress", "Reputation token", 1, "Benutzen: Erhöht Euren Ruf bei der Unvergänglichen Armee um 300." },
    { 254759, "zhCN", "reputation increase", "progress", "Reputation token", 1, "使用:  使你在不朽军团中的声望提高300点。" },
    { 254759, "esES", "reputation increase", "progress", "Reputation token", 1, "Uso: Aumenta 300 p. tu reputación con el Ejército Inmortal." },
    { 254759, "ruRU", "reputation increase", "progress", "Reputation token", 1, "Использование: Улучшает отношение Неумирающей армии на 300." },
    { 254759, "ptBR", "reputation increase", "progress", "Reputation token", 1, "Uso: Aumenta em 300 a reputação com o Exército Imorredouro." },
    { 254759, "itIT", "reputation increase", "progress", "Reputation token", 1, "Usa: Aumenta la reputazione con l'Armata Imperitura di 300." },
    { 114002, "koKR", "encoded message", "container", "Blingtron message", 1, "사용 효과: 내용을 판독합니다." },
    { 114002, "frFR", "encoded message", "container", "Blingtron message", 1, "Utilise: Vous décodez le message." },
    { 114002, "deDE", "encoded message", "container", "Blingtron message", 1, "Benutzen: Entschlüsselt die Nachricht." },
    { 114002, "zhCN", "encoded message", "container", "Blingtron message", 1, "使用:  破解信息。" },
    { 114002, "esES", "encoded message", "container", "Blingtron message", 1, "Uso: Descifra el mensaje." },
    { 114002, "ruRU", "encoded message", "container", "Blingtron message", 1, "Использование: Дешифровать сообщение" },
    { 114002, "ptBR", "encoded message", "container", "Blingtron message", 1, "Uso: Decodifique a mensagem." },
    { 114002, "itIT", "encoded message", "container", "Blingtron message", 1, "Usa: Decodifica il messaggio." },
    { 170060, "koKR", "encrypted message", "container", "Blingtron message", 1, "사용 효과: 내용을 해독합니다." },
    { 170060, "frFR", "encrypted message", "container", "Blingtron message", 1, "Utilise: Vous décryptez le message." },
    { 170060, "deDE", "encrypted message", "container", "Blingtron message", 1, "Benutzen: Entschlüsselt die Nachricht." },
    { 170060, "zhCN", "encrypted message", "container", "Blingtron message", 1, "使用:  解码讯息。" },
    { 170060, "esES", "encrypted message", "container", "Blingtron message", 1, "Uso: Descifra el mensaje." },
    { 170060, "ruRU", "encrypted message", "container", "Blingtron message", 1, "Использование: Расшифровать сообщение." },
    { 170060, "ptBR", "encrypted message", "container", "Blingtron message", 1, "Uso: Decifra a mensagem." },
    { 170060, "itIT", "encrypted message", "container", "Blingtron message", 1, "Usa: Decodifica il messaggio." },
    { 37586, "koKR", "treats", "container", "Hallow's End treats", 1, "사용 효과: 사탕을 챙깁니다." },
    { 37586, "frFR", "treats", "container", "Hallow's End treats", 1, "Utilise: Vous récupérez vos sucreries." },
    { 37586, "deDE", "treats", "container", "Hallow's End treats", 1, "Benutzen: Sichert Euch Eure Süßigkeiten." },
    { 37586, "zhCN", "treats", "container", "Hallow's End treats", 1, "使用:  领取你的糖果。" },
    { 37586, "esES", "treats", "container", "Hallow's End treats", 1, "Uso: Recibe tus dulces." },
    { 37586, "ruRU", "treats", "container", "Hallow's End treats", 1, "Использование: Забрать конфеты." },
    { 37586, "ptBR", "treats", "container", "Hallow's End treats", 1, "Uso: Reivindica suas balas." },
    { 37586, "itIT", "treats", "container", "Hallow's End treats", 1, "Usa: Riscatta i dolcetti." },
    { 243342, "koKR", "stack combine", "container", "Stack of 10", 10, "사용 효과: 꽃송이 장신구 10개를 결합해 물의 꽃송이를 만듭니다." },
    { 243342, "frFR", "stack combine", "container", "Stack of 10", 10, "Utilise: Vous combinez 10 verroteries fleuries pour créer une floraison du Verseau." },
    { 243342, "deDE", "stack combine", "container", "Stack of 10", 10, "Benutzen: Kombiniert 10 Blütenkugeln, um eine Blüte des Wassermanns zu erschaffen." },
    { 243342, "zhCN", "stack combine", "container", "Stack of 10", 10, "使用:  结合10个绽华小珠来创造一个宝瓶花。" },
    { 243342, "esES", "stack combine", "container", "Stack of 10", 10, "Uso: Combina 10 fruslerías de floración para crear una floración de acuario." },
    { 243342, "ruRU", "stack combine", "container", "Stack of 10", 10, "Использование: Объединить 10 цветущие безделушки:цветущих безделушек, чтобы создать водоцвет." },
    { 243342, "ptBR", "stack combine", "container", "Stack of 10", 10, "Uso: Combine 10 Iscas de Floração para criar uma Floração de Aquário." },
    { 243342, "itIT", "stack combine", "container", "Stack of 10", 10, "Usa: Combina 10 Bolle in Bocciolo per creare un Bocciolo di Aquarius." },
    { 246321, "koKR", "knowledge", "profession", "Profession knowledge", 1, "사용 효과: 연구합니다. 한밤 연금술 지식이 2만큼 증가합니다." },
    { 246321, "frFR", "knowledge", "profession", "Profession knowledge", 1, "Utilise: Vous étudiez afin d’augmenter votre connaissance de l’alchimie de Midnight de 2." },
    { 246321, "deDE", "knowledge", "profession", "Profession knowledge", 1, "Benutzen: Studieren, um Euer Alchemiewissen von Midnight um 2 zu erhöhen." },
    { 246321, "zhCN", "knowledge", "profession", "Profession knowledge", 1, "使用:  研究以使你的至暗之夜炼金学知识增加2点。" },
    { 246321, "esES", "knowledge", "profession", "Profession knowledge", 1, "Uso: Estudias para aumentar 2 p. tu conocimiento de alquimia de Midnight." },
    { 246321, "ruRU", "knowledge", "profession", "Profession knowledge", 1, "Использование: Изучить, повышая ваше знание алхимии Midnight на 2." },
    { 246321, "ptBR", "knowledge", "profession", "Profession knowledge", 1, "Uso: Estuda para aumentar em 2 o Conhecimento de Alquimia de Midnight." },
    { 246321, "itIT", "knowledge", "profession", "Profession knowledge", 1, "Usa: Da studiare per aumentare la Conoscenza dell'Alchimia di Midnight di 2." },
    { 233220, "frFR", "warband appearance", "transmog", "Uncollected appearance", 1, "Utiliser : ajoute cette apparence à votre collection de bataillon." },
}
for _, row in ipairs(translatedActions) do
    local itemID, locale, label, expected, reasonPrefix, count, useText = unpack(row)
    local fields = { totalCount = count }
    if expected == "decor" then
        fields.classID, fields.subclassID = 20, 0
    end
    tooltipText = useText
    local actual, reason = addon:ClassifyItem(Context(itemID, fields))
    assert(actual == expected and string.sub(reason or "", 1, #reasonPrefix) == reasonPrefix,
        ("%s %s (%d) gave %s / %s"):format(locale, label, itemID, tostring(actual), tostring(reason)))
end

-- Fish need the stated count, and the bulk line must not fall through to the
-- single-fish action on clients whose two verbs share a word.
for _, row in ipairs(translatedActions) do
    if row[3] == "gut and clean" then
        tooltipText = row[7]
        assert(addon:ClassifyItem(Context(row[1], { totalCount = 1 })) == nil,
            "too few fish to gut and clean must stay hidden: " .. row[2])
    end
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

-- WoW: Forever quest bundles that turn into another item.
tooltipText = "Wood Bundle\nSoulbound\nUse: Fletch to create Makeshift Stickin' Spears."
-- 9000 has no explicit rule, so this exercises the English wording match.
category, reason = addon:ClassifyItem(Context(9000, { name = "Wood Bundle" }))
assert(category == "container" and reason == "Makes an item — click to create",
    "a one-verb create action should be offered for fletching")

-- The real Wood Bundle's ID works on every client, whatever the wording.
for _, text in ipairs({
    "Benutzen: Befiedern, um behelfsmäßige Stechspeere zu bauen.",
    "Utilise: Empennage destiné à la création d’une lance transperçante de fortune.",
    "Uso: Material para crear lanzas trinchadoras improvisadas.",
    "Uso: Emplume para criar Lanças de Espetar Improvisadas.",
    "Использование: Отнести, чтобы сделать самодельные копья.",
    "사용 효과: 깃을 달아 급조한 찌르기 창을 만듭니다.",
    "使用: 制作出简易刺矛。",
    "使用: 削成臨時戳刺長矛。",
}) do
    tooltipText = text
    category, reason = addon:ClassifyItem(Context(271629, { name = "Wood Bundle" }))
    assert(category == "container" and reason == "Makes an item — click to create",
        "the Wood Bundle should be offered on every client: " .. text)
end

tooltipText = "Charm Pouch Pieces\nUse: Empty to create a Charm Pouch."
category = addon:ClassifyItem(Context(9001))
assert(category == "container", "any one-verb create action should be offered")

itemUsable = false
tooltipText = "Wood Bundle\nSoulbound\nUse: Fletch to create Makeshift Stickin' Spears."
category = addon:ClassifyItem(Context(271629))
assert(category == nil, "an unusable Wood Bundle should remain hidden")
category = addon:ClassifyItem(Context(9000))
assert(category == nil, "an unusable create action should remain hidden")
itemUsable = true

tooltipText = "Rubbing Kit\nUse: Used to create rubbings of the runes in the Ruins of Eldarath."
category = addon:ClassifyItem(Context(9002))
assert(category == nil, "a tool described as used to create something is not an action")

tooltipText = "Spear\n\"Fletch to create spears, said the carpenter.\""
category = addon:ClassifyItem(Context(9003))
assert(category == nil, "flavour text that mentions creating is not an action")

tooltipText = nil
tooltipLines = {
    { leftText = "Requires Level 10", leftColor = { r = 1, g = 0.125, b = 0.125 } },
    { leftText = "Use: Fletch to create Makeshift Stickin' Spears.", leftColor = { r = 0, g = 1, b = 0 } },
}
category = addon:ClassifyItem(Context(271629))
assert(category == nil, "a Wood Bundle with an unmet requirement should remain hidden")
category = addon:ClassifyItem(Context(9000))
assert(category == nil, "a create action with an unmet requirement should remain hidden")
tooltipLines = nil

-- WoW: Forever map fragments: "Join together the Lower, Middle and Upper Map
-- Fragments." needs all three and is offered once.
tooltipText = "Upper Map Fragment\nUse: Join together the Lower, Middle and Upper Map Fragments."
addon.itemTotals = { [9251] = 1, [9253] = 1 }
local fragmentContext = Context(9251)
category = addon:ClassifyItem(fragmentContext)
assert(category == nil and fragmentContext.dependsOnBagContents,
    "two map fragments should wait, and recheck when the bags change")
addon.itemTotals[9252] = 1
for _, fragmentID in ipairs({ 9251, 9252, 9253 }) do
    fragmentContext = Context(fragmentID)
    category, reason = addon:ClassifyItem(fragmentContext)
    assert(category == "container" and reason == "All map fragments ready — click to join"
        and fragmentContext.uniqueKey == "combine:cuergo-map",
        "all three map fragments should offer one join: " .. fragmentID)
end
itemUsable = false
category = addon:ClassifyItem(Context(9251))
assert(category == nil, "unusable map fragments should remain hidden")
itemUsable = true
addon.itemTotals = nil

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

-- Profession knowledge (#26) waits for its translated action. A bare Use:
-- prefix is not the action, but any wording after it is, so a client whose
-- wording is not matched does not retry a finished tooltip.
for text, complete in pairs({
    ["Sang séché\nLié quand ramassé"] = false,
    ["Sang séché\nLié quand ramassé\nUtiliser :"] = false,
    ["Sang séché\nUtiliser : \nNiveau d'objet 1"] = false,
    ["Sang séché\nUtiliser : Vous étudiez afin d’augmenter votre connaissance de l’alchimie de Midnight de 1."] = true,
    ["Sang séché\nUtiliser : Texte inconnu."] = true,
    ["Sang séché\nDéjà connu"] = true,
}) do
    tooltipText = text
    assert(localized:GetTooltipSnapshot(Context(259189, { name = "Sang séché" })).complete == complete,
        "wrong knowledge tooltip completeness: " .. text)
    assert(localized:GetTooltipSnapshot(Context(259187, { name = "Sang séché" })).complete == true,
        "unlisted items must not wait for a knowledge action: " .. text)
end

-- Formatting codes are not wording, and a known action cut off anywhere is
-- still loading. Full sentences in any language are finished.
local function KnowledgeComplete(prefix, wording, itemID)
    tooltipText = "Test Item\nBinds when picked up\n" .. prefix .. wording
    return localized:GetTooltipSnapshot(Context(itemID or 259189, { name = "Test Item" })).complete
end
for _, codes in ipairs({ "|r", "|cffffffff|r", " |cnGREEN_FONT_COLOR:|r ", "|T123:0|t", "|n", "|A:icon:1:1|a" }) do
    assert(KnowledgeComplete("Use: ", codes) == false and KnowledgeComplete("Utiliser : ", codes) == false,
        "formatting codes alone are not an action: " .. codes)
end
assert(KnowledgeComplete("|cff00ff00Use:|r ", "Unknown but finished wording") == true,
    "formatting around a prefix must not hide its wording")
local fullActions = {
    "Study to increase your Midnight Alchemy Knowledge by 1.",
    "Studieren, um Euer Alchemiewissen von Midnight um 2 zu erhöhen.",
    "Vous étudiez afin d’augmenter votre connaissance de l’alchimie de Midnight de 2.",
    "Estudias para aumentar 2 p. tu conocimiento de alquimia de Midnight.",
    "Estuda para aumentar em 2 o Conhecimento de Alquimia de Midnight.",
    "Da studiare per aumentare la Conoscenza dell'Alchimia di Midnight di 2.",
    "Изучить, повышая ваше знание алхимии Midnight на 2.",
    "연구합니다. 한밤 연금술 지식이 2만큼 증가합니다.",
    "研究以使你的至暗之夜炼金学知识增加2点。",
}
for _, action in ipairs(fullActions) do
    assert(KnowledgeComplete("Use: ", action), "a full action must be complete: " .. action)
    local cutOff = 0
    for length = 1, #action - 1 do
        local complete = KnowledgeComplete("Use: ", string.sub(action, 1, length))
        local matched = localized:DescribeSnapshot({ text = string.lower(tooltipText) }).knowledgeText
        if not complete then cutOff = cutOff + 1 end
        assert(complete == matched,
            ("cut off after %d bytes: %s"):format(length, tooltipText))
    end
    assert(cutOff > 10, "cut-off actions must be retried: " .. action)
end
for _, wording in ipairs({
    "Estudia para aumentar en 2 tus saberes de Midnight.",
    "Study to increase your Midnight Alchemy mastery by 1.",
    "研究後可使你的至暗之夜鍊金術知識提高1點。",
}) do
    assert(KnowledgeComplete("Use: ", wording), "an unrecognised full translation is final: " .. wording)
end
assert(KnowledgeComplete("Use: ", "Study to increase your", 259187) and KnowledgeComplete("Use: ", "|r", 259187),
    "items that are not listed must not wait for wording")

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
