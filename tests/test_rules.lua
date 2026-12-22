local addon = {}
local chunk = assert(loadfile("Rules.lua"))
chunk("ItemFYI", addon)

assert(addon.Rules[280732], "Warbound Pack of Hero Mistcrests is missing")
assert(addon.Rules[280732].category == "container", "Mistcrest rule has the wrong category")
assert(addon.Rules[246752], "Hero Dawncrest pack is missing")
assert(addon.Rules[279382] == nil and addon.Rules[231757] == nil,
    "standard stack conversions should use generic tooltip detection")
assert(addon.Rules[268650] and addon.Rules[268650].minCount == 5
    and addon.Rules[268650].requireUsable == true,
    "Ascendant Voidshard must require a usable stack of five")
assert(addon.Rules[279576] and addon.Rules[279576].minCount == 4
    and addon.Rules[279576].requireUsable == true,
    "Void Vestige must require a usable stack of four")
assert(addon.Rules[271629] and addon.Rules[271629].requireUsable == true,
    "the WoW: Forever Wood Bundle must be offered on every client, only when usable")
assert(addon.CategoryPriority.curio < addon.CategoryPriority.container,
    "curios must precede ordinary containers")
assert(addon.CategoryPriority.profession < addon.CategoryPriority.container,
    "profession progress items must precede ordinary containers")
assert(addon.CategoryPriority.progress < addon.CategoryPriority.container,
    "garrison and reputation items must precede ordinary containers")
assert(addon.CategoryPriority.quest < addon.CategoryPriority.container,
    "quest starters must precede ordinary containers")
assert(addon.Rules[245755] and addon.Rules[245755].completedQuestID == 95127
    and addon.WatchedQuestIDs[95127] == true,
    "Thalassian Alchemy treatise must use its weekly completion quest")
assert(addon.Rules[238378] == nil and addon.Rules[199346] == nil,
    "standard gut and salvage actions should use generic tooltip detection")
assert(addon.Rules[222548] and addon.Rules[222548].completedQuestID == 83730,
    "Algari Inscription treatise must use its weekly completion quest")
assert(addon.Rules[194703] and addon.Rules[194703].completedQuestID == 74112,
    "Draconic Jewelcrafting treatise must use its weekly completion quest")
assert(addon.CategoryPriority.mount < addon.CategoryPriority.container, "collectibles must precede containers")

-- Knowledge IDs are retry hints (#26): the reported items are covered, the
-- neighbours outside each range are not, and none of them has a rule.
local hints = addon.KnowledgeRetryItemIDs
for _, itemID in ipairs({ 259189, 259195, 263456, 263454, 246320, 263464, 259193 }) do
    assert(hints[itemID], "reported knowledge item is missing: " .. itemID)
end
assert(not hints[259187] and not hints[259204] and not hints[245755],
    "only verified knowledge items without a rule may be retry hints")
for _, itemID in ipairs({ 287339, 287349, 293417, 293688 }) do
    assert(not hints[itemID], "items not confirmed on live Retail must not be hints: " .. itemID)
end
local hintCount = 0
for itemID in pairs(hints) do
    hintCount = hintCount + 1
    assert(addon.Rules[itemID] == nil, "a retry hint must not duplicate a rule: " .. itemID)
end
assert(hintCount == 169, "unexpected number of knowledge retry hints: " .. hintCount)

local count = 0
for itemID, rule in pairs(addon.Rules) do
    assert(type(itemID) == "number" and itemID > 0, "invalid rule item ID")
    assert(type(rule.category) == "string", "rule category is required")
    assert(type(rule.reason) == "string" and rule.reason ~= "", "rule reason is required")
    assert(rule.minCount == nil or (type(rule.minCount) == "number" and rule.minCount >= 1),
        "rule minimum count must be a positive number")
    assert(rule.completedQuestID == nil
        or (type(rule.completedQuestID) == "number" and rule.completedQuestID >= 1),
        "rule completion quest must be a positive number")
    assert(rule.requireUsable == nil or type(rule.requireUsable) == "boolean",
        "rule usability flag must be boolean")
    if rule.requiresItemIDs ~= nil then
        assert(type(rule.requiresItemIDs) == "table" and #rule.requiresItemIDs >= 2,
            "rule required items must list at least two item IDs")
        local includesSelf = false
        for _, requiredID in ipairs(rule.requiresItemIDs) do
            assert(type(requiredID) == "number" and requiredID > 0, "invalid required item ID")
            includesSelf = includesSelf or requiredID == itemID
            assert(addon.Rules[requiredID] and addon.Rules[requiredID].uniqueKey == rule.uniqueKey,
                "every required item must share the combine's rule and key")
        end
        assert(includesSelf, "a combine rule must require its own item")
        assert(type(rule.uniqueKey) == "string", "a combine rule needs a shared unique key")
    end
    count = count + 1
end

assert(addon.Rules[127413] and addon.Rules[127413].category == "container"
    and addon.Rules[127413].requireUsable == true,
    "Jeweled Arakkoa Effigy must be a usable openable")

assert(count == 69, ("expected 69 explicit rules, found %d"):format(count))
print(("rule tests passed (%d rules)"):format(count))
