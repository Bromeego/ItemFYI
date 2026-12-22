local _, addon = ...

local wipe = wipe or function(target)
    for key in pairs(target) do
        target[key] = nil
    end
end

local EXPENSIVE_WORK_PER_TICK = 2
local RECONCILE_SLOTS_PER_TICK = 12
local TIME_BUDGET_MS = 2
local MAX_TOOLTIP_RETRIES = 4
-- A real item may have a complete, name-only tooltip. Two follow-up reads
-- are enough to catch normal delayed Use: lines without polling indefinitely.
-- Empty/error tooltips still get the longer recovery window above.
local MAX_NAME_ONLY_RETRIES = 2
-- The first follow-up read waits this long, and each later one twice as
-- long (0.45, 0.9, 1.8, 3.6 s). Slow item data then has ~6.75 s to arrive
-- for the same four reads, instead of 1.8 s, before the slot stops retrying.
local TOOLTIP_RETRY_DELAY = 0.45
local WORK_TICK_DELAY = 0
-- Spread the initial login scan out: inventory FYIs are not time-critical.
local LOGIN_CLASSIFY_TICK_DELAY = 0.04

local forceRefreshReasons = {
    login = true,
    manual = true,
    ["manual settings scan"] = true,
}

local rebuildOnlyReasons = {
    dismissed = true,
    unignored = true,
    ["ignore list cleared"] = true,
    ["skip list cleared"] = true,
    ["session skips cleared"] = true,
    ["category changed"] = true,
    ["settings changed"] = true,
    ["unsafe item interaction opened"] = true,
    ["unsafe item interaction closed"] = true,
}

local restrictionReasons = {
    ["character state"] = true,
    PLAYER_LOOT_SPEC_UPDATED = true,
}

local collectionCategories = {
    ["collection:mount"] = "mount",
    ["collection:toy"] = "toy",
    ["collection:pet"] = "pet",
    ["collection:transmog"] = "transmog",
    ["collection:companion"] = "pet",
    ["collection:recipe"] = "recipe",
}

-- These categories have no collection API; "Already known" exists only in the
-- tooltip, so a cached snapshot would keep showing a recipe learned elsewhere.
local tooltipCollectionKinds = {
    recipe = true,
}

local function SlotKey(bag, slot)
    return tostring(bag) .. ":" .. tostring(slot)
end

local function EquippedBagCount()
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5
end

local function IsCarriedBag(bag)
    return type(bag) == "number" and bag >= 0 and bag <= EquippedBagCount()
end

local function TimeNow()
    if debugprofilestop then
        return debugprofilestop()
    end
end

local function EnsureState(self)
    if not self.slotIndex then
        self.slotIndex = {}
    end
    if not self.itemTotals then
        self.itemTotals = {}
    end
    if not self.dirtyBags then
        self.dirtyBags = {}
    end
    if not self.reconcileQueue then
        self.reconcileQueue = {}
    end
    if not self.reconcileHead then
        self.reconcileHead = 1
    end
    if not self.reconcileQueued then
        self.reconcileQueued = {}
    end
    if not self.pendingItemIDs then
        self.pendingItemIDs = {}
    end
    if not self.classifyQueue then
        self.classifyQueue = {}
    end
    if not self.classifyHead then
        self.classifyHead = 1
    end
    if not self.classifyQueued then
        self.classifyQueued = {}
    end
    if not self.retryQueue then
        self.retryQueue = {}
    end
    if not self.changedTotals then
        self.changedTotals = {}
    end
    if not self.eligibilityKinds then
        self.eligibilityKinds = {}
    end
    if not self.metrics then
        self:ResetMetrics()
    end
end

local function GetEntry(self, bag, slot)
    local bagSlots = self.slotIndex and self.slotIndex[bag]
    return bagSlots and bagSlots[slot]
end

local function SetEntry(self, bag, slot, entry)
    self.slotIndex[bag] = self.slotIndex[bag] or {}
    self.slotIndex[bag][slot] = entry
end

local function AdjustTotal(self, itemID, delta)
    if not itemID or delta == 0 then
        return
    end
    local before = self.itemTotals[itemID] or 0
    local after = before + delta
    if after <= 0 then
        self.itemTotals[itemID] = nil
        after = 0
    else
        self.itemTotals[itemID] = after
    end
    if before ~= after then
        self.changedTotals[itemID] = true
    end
end

local function Fingerprint(info, bag, slot)
    if not info then
        return nil
    end
    local itemID = info.itemID or (C_Container.GetContainerItemID and C_Container.GetContainerItemID(bag, slot))
    if not itemID then
        return nil
    end
    return {
        itemID = itemID,
        link = info.hyperlink or (C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bag, slot)),
        stackCount = tonumber(info.stackCount) or 1,
        hasLoot = info.hasLoot == true,
        icon = info.iconFileID,
    }
end

local function FingerprintsEqual(left, right)
    return left and right
        and left.itemID == right.itemID
        and left.link == right.link
        and left.stackCount == right.stackCount
        and left.hasLoot == right.hasLoot
end

local function UnqueueClassify(self, bag, slot)
    local key = SlotKey(bag, slot)
    self.classifyQueued[key] = nil
end

local function QueueClassify(self, bag, slot)
    local key = SlotKey(bag, slot)
    if self.classifyQueued[key] then
        return
    end
    self.classifyQueued[key] = true
    self.classifyQueue[#self.classifyQueue + 1] = { bag = bag, slot = slot }
end

-- Retry state of one indexed item: entry.retry = {
--   reads = incomplete tooltip reads so far,
--   counts = { [kind] = { scheduled = n, run = n } },
--   pending = { kind = kind, deferred = true while combat holds it } or nil }.
-- The table is the item's identity. Replacing, removing or refreshing the item
-- drops it, so a delayed callback holding the old table can no longer match,
-- even when an identical item has returned to the slot. pending is the only
-- live retry, so a slot never has two; a superseded callback does nothing.
-- Each kind has its own allowance: a tooltip that completes on its last retry
-- can still wait for usability.
local function IsPendingRetry(entry, state, pending)
    return entry ~= nil and entry.retry == state and state.pending == pending
end

local function RunRetry(self, bag, slot, state, pending)
    local count = state.counts[pending.kind]
    count.run = count.run + 1
    state.pending = nil
    self:NoteMetric("tooltipRetriesRun")
    QueueClassify(self, bag, slot)
end

-- Retries that came due in combat. Reconciliation runs first, so an item that
-- changed meanwhile has already dropped its retry state.
local function PromoteRetries(self)
    if not self.retryQueue[1] then
        return
    end
    for index = 1, #self.retryQueue do
        local job = self.retryQueue[index]
        if IsPendingRetry(GetEntry(self, job.bag, job.slot), job.state, job.pending) then
            RunRetry(self, job.bag, job.slot, job.state, job.pending)
        end
    end
    wipe(self.retryQueue)
end

local function RetryLimit(kind, snapshot)
    if kind == "tooltip" and snapshot and snapshot.nameOnly then
        return MAX_NAME_ONLY_RETRIES
    end
    return MAX_TOOLTIP_RETRIES
end

-- What the slot still waits for, if anything. A partial tooltip comes first:
-- the other checks need its text, and only it needs a new tooltip read.
local function RetryKind(entry)
    if entry.snapshot and entry.snapshot.complete == false then
        return "tooltip"
    end
    return entry.collectionDataPending and "collection"
        or entry.usabilityPending and "usability" or nil
end

local function ScheduleRetry(self, bag, slot, entry, kind)
    local state = entry.retry
    if state.pending and state.pending.kind == kind then
        return
    end
    local count = state.counts[kind]
    if not count then
        count = { scheduled = 0, run = 0 }
        state.counts[kind] = count
    end
    if count.scheduled >= RetryLimit(kind, entry.snapshot) then
        state.pending = nil
        return
    end
    count.scheduled = count.scheduled + 1
    local pending = { kind = kind }
    state.pending = pending
    self:NoteMetric("tooltipRetriesScheduled")
    C_Timer.After(TOOLTIP_RETRY_DELAY * 2 ^ (count.scheduled - 1), function()
        if not IsPendingRetry(GetEntry(addon, bag, slot), state, pending) then
            return
        end
        if addon:IsInCombat() then
            pending.deferred = true
            addon.scanPending = true
            addon.retryQueue[#addon.retryQueue + 1] =
                { bag = bag, slot = slot, state = state, pending = pending }
            return
        end
        RunRetry(addon, bag, slot, state, pending)
        if not addon.workActive then
            addon:RunScheduledInventory()
        end
    end)
end

-- Takes a set of item IDs. A login scan changes the total of nearly every
-- item, and walking the whole index once per item ID took several
-- milliseconds in one unsliced tick; a single pass covers them all.
-- With includeDependents, also requeues slots whose action depends on other
-- carried items (a combine of several named parts).
local function QueueItemSlots(self, itemIDs, includeDependents)
    if not next(itemIDs) or not self.slotIndex then
        return
    end
    for bag, bagSlots in pairs(self.slotIndex) do
        for slot, entry in pairs(bagSlots) do
            if (entry.itemID ~= nil and itemIDs[entry.itemID])
                or (includeDependents and entry.dependsOnBagContents) then
                QueueClassify(self, bag, slot)
            end
        end
    end
end

local function RemoveSlot(self, bag, slot)
    local entry = GetEntry(self, bag, slot)
    if not entry then
        return
    end
    AdjustTotal(self, entry.itemID, -(entry.stackCount or 0))
    self.slotIndex[bag][slot] = nil
    UnqueueClassify(self, bag, slot)
    if self.scanCache then
        self.scanCache[SlotKey(bag, slot)] = nil
    end
    self.rebuildNeeded = true
    self:NoteMetric("slotsChanged")
end

function addon:ClearInventoryState()
    self.slotIndex = {}
    self.itemTotals = {}
    self.dirtyBags = {}
    self.reconcileQueue = {}
    self.reconcileHead = 1
    self.reconcileQueued = {}
    self.reconcileBag = nil
    self.reconcileSlot = nil
    self.reconcileSlotCount = nil
    self.allBagsDirty = false
    self.forceRefresh = false
    self.rebuildOnly = false
    self.eligibilityKinds = {}
    self.pendingItemIDs = {}
    self.classifyQueue = {}
    self.classifyHead = 1
    self.classifyQueued = {}
    self.retryQueue = {}
    self.changedTotals = {}
    self.workActive = false
    self.initialScanActive = false
    self.rebuildNeeded = false
    self.scanCache = {}
    self.pendingItemLoads = {}
    self.candidates = {}
    if self.SetCandidate then
        self:SetCandidate(nil, 0)
    else
        self.current = nil
    end
end

function addon:NoteDirtyBag(bagID)
    EnsureState(self)
    if bagID == nil then
        self.allBagsDirty = true
        return
    end
    if IsCarriedBag(bagID) then
        self.dirtyBags[bagID] = true
    end
end

function addon:InvalidateSecureActionForBag(bagID)
    local current = self.current
    if current and current.secureBySlot and current.bag == bagID and not self:IsInCombat() then
        self:SetCandidate(nil, 0)
        -- The bag event may not change any indexed slot; still restore the
        -- reminder once the scan has confirmed what the slot holds.
        self.rebuildNeeded = true
    end
end

-- Combat blocks the BAG_UPDATE invalidation above. Once combat ends, drop a
-- slot action whose bag changed so it cannot use whatever moved into the slot
-- before the delayed rescan runs.
function addon:InvalidateSecureActionForCombatChanges()
    local current = self.current
    if current and current.secureBySlot
        and (self.allBagsDirty or (self.dirtyBags and self.dirtyBags[current.bag])) then
        self:InvalidateSecureActionForBag(current.bag)
    end
end

function addon:NoteItemRefresh(itemID, keepTooltip)
    if itemID == nil then
        return
    end
    EnsureState(self)
    self.pendingItemIDs[itemID] = true
    if keepTooltip then
        return
    end
    self:InvalidateScanCacheForItem(itemID)
    for bag, bagSlots in pairs(self.slotIndex) do
        for slot, entry in pairs(bagSlots) do
            if entry.itemID == itemID then
                entry.snapshot = nil
                entry.classified = false
                entry.retry = nil
            end
        end
    end
end

-- Work that a rebuild-only shortcut must not skip. This includes a bag
-- reconciliation paused by combat partway through a bag.
local function HasQueuedWork(self)
    if self.forceRefresh or self.allBagsDirty or (self.dirtyBags and next(self.dirtyBags))
        or self.reconcileBag ~= nil
        or (self.reconcileQueue and self.reconcileQueue[self.reconcileHead or 1] ~= nil) then
        return true
    end
    if (self.eligibilityKinds and next(self.eligibilityKinds))
        or (self.pendingItemIDs and next(self.pendingItemIDs)) then
        return true
    end
    if (self.classifyQueue and self.classifyQueue[self.classifyHead or 1])
        or (self.retryQueue and self.retryQueue[1]) then
        return true
    end
    return false
end

function addon:HasInventoryWork()
    return HasQueuedWork(self) or self.rebuildOnly == true or self.rebuildNeeded == true
end

function addon:NoteScanIntent(reason)
    EnsureState(self)
    reason = reason or ""

    if forceRefreshReasons[reason] then
        if reason == "login" then
            self.initialScanActive = true
        else
            self.initialScanActive = false
        end
        self.forceRefresh = true
        self.allBagsDirty = true
        self.rebuildOnly = false
        return
    end

    if restrictionReasons[reason] then
        self.eligibilityKinds.restriction = true
        self.rebuildOnly = false
        return
    end

    local collectionCategory = collectionCategories[reason]
    if collectionCategory then
        self.eligibilityKinds[collectionCategory] = true
        self.rebuildOnly = false
        return
    end

    if reason == "quest state" then
        -- Quest acceptance/abandonment changes usefulness without moving the
        -- item. Re-evaluate only known starters using cached tooltip snapshots.
        self.eligibilityKinds.quest = true
        self.rebuildOnly = false
        return
    end

    if reason == "quest completion" then
        self.rebuildOnly = false
        return
    end

    if reason == "item used" or reason == "GET_ITEM_INFO_RECEIVED"
        or reason == "ITEM_DATA_LOAD_RESULT" then
        self.rebuildOnly = false
        return
    end

    if rebuildOnlyReasons[reason] then
        if reason == "settings changed" and self.db and self.db.enabled
            and not next(self.slotIndex) then
            self.forceRefresh = true
            self.allBagsDirty = true
            self.rebuildOnly = false
            return
        end
        -- Skips, filters, and interaction blocks change which indexed items
        -- are offered. Queued bag work may find no slot changes and so never
        -- set this itself, which would leave a skipped item on the button.
        self.rebuildNeeded = true
        if not self.forceRefresh and not self.allBagsDirty and not next(self.dirtyBags)
            and not next(self.pendingItemIDs) and not next(self.eligibilityKinds) then
            self.rebuildOnly = true
        end
        return
    end

    if reason == "BAG_UPDATE" or reason == "BAG_UPDATE_DELAYED" or reason == "combat ended" then
        self.rebuildOnly = false
    end
end

local function ClearSnapshots(self)
    self:InvalidateScanCache()
    for bag, bagSlots in pairs(self.slotIndex) do
        for slot, entry in pairs(bagSlots) do
            if not IsCarriedBag(bag) then
                RemoveSlot(self, bag, slot)
            else
                entry.snapshot = nil
                entry.classified = false
                entry.category = nil
                entry.reason = nil
                entry.uniqueKey = nil
                entry.retry = nil
            end
        end
    end
end

local function QueueEligibility(self, kind)
    if not kind then
        return
    end
    for bag, bagSlots in pairs(self.slotIndex) do
        for slot, entry in pairs(bagSlots) do
            local shouldQueue = false
            if kind == "restriction" then
                if entry.sawRestrictionText then
                    -- Skill-ups fire this often, and most gear has a met
                    -- "Requires Level" line. Only a red line can turn white,
                    -- and only an offered item can lose a met requirement
                    -- (an unlearned profession). Recheck the rest from cache.
                    local snapshot = entry.snapshot
                    if entry.category or not snapshot or snapshot.unmetRequirement then
                        entry.snapshot = nil
                        if self.scanCache then
                            self.scanCache[SlotKey(bag, slot)] = nil
                        end
                    end
                    shouldQueue = true
                elseif entry.category == "profession" then
                    shouldQueue = true
                end
            elseif kind == "quest" then
                -- Only revisit known quest starters. Quest acceptance can
                -- update the tooltip without changing the bag fingerprint.
                -- Remember starters even if the active-quest tooltip changes,
                -- so abandoning can restore them.
                shouldQueue = entry.category == "quest" or entry.questStarterKnown == true
                if shouldQueue then
                    entry.snapshot = nil
                    if self.scanCache then
                        self.scanCache[SlotKey(bag, slot)] = nil
                    end
                end
            elseif entry.category == kind or (kind == "pet" and entry.petSpeciesID) then
                -- Owned-count filters can hide a pet; keep rechecking its species.
                shouldQueue = true
                if tooltipCollectionKinds[kind] then
                    entry.snapshot = nil
                    if self.scanCache then
                        self.scanCache[SlotKey(bag, slot)] = nil
                    end
                end
            end
            if shouldQueue then
                QueueClassify(self, bag, slot)
            end
        end
    end
end

local function QueuePendingItemIDs(self)
    if not next(self.pendingItemIDs) then
        return
    end
    QueueItemSlots(self, self.pendingItemIDs)
    self.pendingItemIDs = {}
end

-- Inventory indexing used to traverse every equipped bag synchronously before
-- the sliced tooltip queue could start. Slice the index pass too so a login
-- with hundreds of occupied slots doesn't consume one long frame.
local function QueueBagReconcile(self, bag)
    if not IsCarriedBag(bag) then
        return
    end
    if self.reconcileQueued[bag] then
        return
    end
    self.reconcileQueued[bag] = true
    self.reconcileQueue[#self.reconcileQueue + 1] = bag
end

local function QueueDirtyBagReconciles(self)
    if self.allBagsDirty then
        for bag = 0, EquippedBagCount() do
            QueueBagReconcile(self, bag)
        end
        self.allBagsDirty = false
        wipe(self.dirtyBags)
    else
        for bag in pairs(self.dirtyBags) do
            QueueBagReconcile(self, bag)
        end
        wipe(self.dirtyBags)
    end
end

local function ReconcileSlot(self, bag, slot)
    self:NoteMetric("slotsInspected")
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local existing = GetEntry(self, bag, slot)
    -- A picked-up or in-use item is locked but still in its slot. Keep its
    -- entry, totals, and tooltip snapshot, and only hide it until it unlocks,
    -- instead of discarding and reclassifying it on every drag.
    if info and info.isLocked and existing
        and (info.itemID == nil or info.itemID == existing.itemID) then
        if not existing.locked then
            existing.locked = true
            self.rebuildNeeded = true
        end
        return
    end
    local fingerprint = Fingerprint(info, bag, slot)
    if not fingerprint then
        if existing then
            RemoveSlot(self, bag, slot)
        end
        return
    end

    local changed = not existing or not FingerprintsEqual(existing, fingerprint)
    if changed then
        if existing then
            AdjustTotal(self, existing.itemID, -(existing.stackCount or 0))
        else
            existing = {}
            SetEntry(self, bag, slot, existing)
        end
        existing.itemID = fingerprint.itemID
        existing.link = fingerprint.link
        existing.stackCount = fingerprint.stackCount
        existing.hasLoot = fingerprint.hasLoot
        existing.icon = fingerprint.icon
        existing.snapshot = nil
        existing.classified = false
        existing.category = nil
        existing.reason = nil
        existing.uniqueKey = nil
        existing.questStarterKnown = nil
        existing.sawRestrictionText = nil
        existing.awaitingItemInfo = nil
        existing.context = nil
        existing.petSpeciesID = nil
        existing.dependsOnBagContents = nil
        existing.collectionDataPending = nil
        existing.usabilityPending = nil
        -- A new item can already be on the cursor. Index it hidden, so the
        -- ITEM_LOCK_CHANGED from putting it back in place restores it.
        existing.locked = info.isLocked == true or nil
        existing.bag = bag
        existing.slot = slot
        AdjustTotal(self, fingerprint.itemID, fingerprint.stackCount)
        existing.retry = nil
        if self.scanCache then
            self.scanCache[SlotKey(bag, slot)] = nil
        end
        self:NoteMetric("slotsChanged")
        QueueClassify(self, bag, slot)
    else
        if existing.locked then
            existing.locked = nil
            self.rebuildNeeded = true
        end
        -- An unresolved slot with a retry on the way waits for it, so a burst
        -- of bag events costs no extra reads. Once its retries are used up,
        -- each later change to the bag checks it once more.
        if not existing.classified and not (existing.retry and existing.retry.pending) then
            QueueClassify(self, bag, slot)
        end
    end
end

function addon:IsIndexedSlotLocked(bag, slot)
    local entry = GetEntry(self, bag, slot)
    return entry ~= nil and entry.locked == true
end

local function FinishReconcileBag(self, bag, slotCount)
    -- Every slot <= slotCount was inspected, including empty/locked slots.
    -- Only entries beyond the current bag size can still be stale.
    local bagSlots = self.slotIndex[bag]
    if bagSlots then
        for slot in pairs(bagSlots) do
            if slot > slotCount then
                RemoveSlot(self, bag, slot)
            end
        end
    end
    self.reconcileBag = nil
    self.reconcileSlot = nil
    self.reconcileSlotCount = nil
end

local function ProcessReconcileTick(self, started)
    QueueDirtyBagReconciles(self)
    local inspected = 0
    local limit = self.reconcileSlotsPerTick or RECONCILE_SLOTS_PER_TICK

    while inspected < limit do
        if started and (TimeNow() - started) >= TIME_BUDGET_MS then
            break
        end

        local bag = self.reconcileBag
        if bag == nil then
            local head = self.reconcileHead or 1
            bag = self.reconcileQueue[head]
            if bag == nil then
                self.reconcileQueue = {}
                self.reconcileHead = 1
                return false
            end
            self.reconcileHead = head + 1
            self.reconcileQueued[bag] = nil
            self.reconcileBag = bag
            self.reconcileSlot = 1
            self.reconcileSlotCount = C_Container.GetContainerNumSlots(bag) or 0
        end

        local slot = self.reconcileSlot
        if slot > self.reconcileSlotCount then
            FinishReconcileBag(self, bag, self.reconcileSlotCount)
        else
            ReconcileSlot(self, bag, slot)
            self.reconcileSlot = slot + 1
            inspected = inspected + 1
        end
    end

    return true
end

-- Cancelled or replaced jobs remain in the array until their turn, but are
-- skipped when dequeued. This avoids walking the full queue on every frame.

function addon:RebuildCandidates()
    local candidates = {}
    local seen = {}
    local countsByKey = {}
    if self.db and self.db.enabled and self.slotIndex then
        for _, bagSlots in pairs(self.slotIndex) do
            for _, entry in pairs(bagSlots) do
                local key = entry.uniqueKey or (entry.itemID and tostring(entry.itemID))
                if entry.category and key then
                    -- Pet cages share item 82800. Count the species, not every cage.
                    countsByKey[key] = (countsByKey[key] or 0) + (tonumber(entry.stackCount) or 1)
                end
            end
        end
        for bag, bagSlots in pairs(self.slotIndex) do
            for slot, entry in pairs(bagSlots) do
                local category = entry.category
                local key = entry.uniqueKey or (entry.itemID and tostring(entry.itemID))
                if category and key and not entry.locked and self:IsCategoryEnabled(category)
                    and not (self.db.ignored and self.db.ignored[key])
                    and not (self.sessionSkipped and self.sessionSkipped[key]) then
                    local context = entry.context
                    if context then
                        local secureMacro, secureBySlot, blockedInCombat =
                            self:BuildSecureUse(context, category)
                        candidates[#candidates + 1] = {
                            key = key,
                            itemID = entry.itemID,
                            name = context.name,
                            link = context.link,
                            icon = context.icon,
                            count = countsByKey[key] or entry.stackCount,
                            bag = bag,
                            slot = slot,
                            category = category,
                            reason = entry.reason,
                            priority = self.CategoryPriority[category] or 100,
                            secureMacro = secureMacro,
                            secureBySlot = secureBySlot,
                            blockedInCombat = blockedInCombat,
                        }
                    end
                end
            end
        end
    end

    table.sort(candidates, function(left, right)
        if left.priority ~= right.priority then
            return left.priority < right.priority
        end
        if left.itemID ~= right.itemID then
            return left.itemID < right.itemID
        end
        if left.bag ~= right.bag then
            return left.bag < right.bag
        end
        return left.slot < right.slot
    end)

    -- Deduplicate after sorting so the first bag slot always represents a key;
    -- pairs() order would otherwise pick a different slot between rebuilds.
    local unique = {}
    for _, candidate in ipairs(candidates) do
        if not seen[candidate.key] then
            seen[candidate.key] = true
            unique[#unique + 1] = candidate
        end
    end
    candidates = unique

    self.candidates = candidates
    self.rebuildNeeded = false
    -- While a vendor or routing window is open, SetCandidate leaves the button
    -- without an action; the list stays available to /ifyi list.
    self:SetCandidate(candidates[1], #candidates)
end

-- Read-only view of what the automatic scan recorded for a slot, for
-- /ifyi why. Returns nil when the slot is not indexed with that item.
function addon:GetSlotState(bag, slot, itemID)
    local entry = GetEntry(self, bag, slot)
    if not entry or entry.itemID ~= itemID then
        return nil
    end
    local snapshot = entry.snapshot
    local queued = self.classifyQueued and self.classifyQueued[SlotKey(bag, slot)]
    local kind = RetryKind(entry)
    local retry = queued and "check queued now" or "none needed"
    if kind then
        local state = entry.retry
        local count = state and state.counts[kind] or { scheduled = 0, run = 0 }
        local limit = RetryLimit(kind, snapshot)
        local pending = state and state.pending
        local status = "exhausted"
        if queued then
            status = "check queued now"
        elseif pending then
            status = pending.deferred and "1 waiting for combat to end" or "1 pending"
        end
        retry = ("%s, %d of %d scheduled, %d run, %s"):format(
            kind, count.scheduled, limit, count.run, status)
    end
    return {
        snapshot = snapshot and self:DescribeSnapshot(snapshot),
        category = entry.category,
        locked = entry.locked == true,
        usabilityPending = entry.usabilityPending == true,
        retry = retry,
    }
end

local function ClassifySlot(self, bag, slot)
    local entry = GetEntry(self, bag, slot)
    if not entry then
        return
    end

    local info = {
        itemID = entry.itemID,
        hyperlink = entry.link,
        iconFileID = entry.icon,
        stackCount = entry.stackCount,
        hasLoot = entry.hasLoot,
        isLocked = false,
    }
    local context = self:BuildContext(bag, slot, info)
    if not context then
        entry.awaitingItemInfo = true
        entry.classified = false
        entry.category = nil
        entry.reason = nil
        entry.context = nil
        self.rebuildNeeded = true
        return
    end

    context.hasLoot = entry.hasLoot
    context.stackCount = entry.stackCount
    context.totalCount = self.itemTotals[entry.itemID] or entry.stackCount
    entry.context = context
    entry.awaitingItemInfo = nil
    if entry.snapshot and entry.snapshot.complete ~= false then
        context.tooltipSnapshot = entry.snapshot
    end

    self.useScanCache = true
    local category, itemReason = self:ClassifyItem(context)
    local snapshot = context.tooltipSnapshot
    self.useScanCache = nil

    entry.snapshot = snapshot
    entry.questStarterKnown = entry.questStarterKnown or (snapshot and snapshot.questStarter == true)
    entry.sawRestrictionText = snapshot and snapshot.sawRestrictionText
    entry.uniqueKey = context.uniqueKey
    entry.petSpeciesID = context.petSpeciesID
    entry.dependsOnBagContents = context.dependsOnBagContents or nil
    entry.collectionDataPending = context.collectionDataPending or nil
    entry.usabilityPending = context.usabilityPending or nil
    entry.classified = true
    entry.category = category
    entry.reason = itemReason
    self.rebuildNeeded = true

    -- Collection data that has not loaded yet (a mount journal entry), or a
    -- knowledge item reported unusable, uses the same bounded delays as a
    -- partial tooltip but reuses the complete snapshot.
    local kind = RetryKind(entry)
    local state = entry.retry
    if kind then
        if not state then
            state = { reads = 0, counts = {} }
            entry.retry = state
        end
        if not category then
            entry.classified = false
        end
    end
    if kind == "tooltip" then
        state.reads = state.reads + 1
        -- Item info is already available here. Asking ITEM_DATA_LOAD_RESULT to
        -- restart the slot would reset retries and loop until the Use: line
        -- appears. Request load once as a hint, and rely on bounded delays.
        if state.reads == 1 and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(context.itemID)
        end
    elseif state then
        state.reads = 0
        state.counts.tooltip = nil
    end
    if state and not entry.collectionDataPending then
        state.counts.collection = nil
    end
    -- The usability allowance is kept for as long as the item stays in the
    -- slot, so a result that keeps changing cannot earn new retries.
    if kind then
        ScheduleRetry(self, bag, slot, entry, kind)
    elseif state then
        state.pending = nil
    end
end

local function DequeueClassify(self)
    -- A front-removal shifts every queued job; use an index so each dequeue is O(1).
    -- Reset the array when drained to avoid keeping processed jobs indefinitely.
    while true do
        local head = self.classifyHead or 1
        local job = self.classifyQueue[head]
        if not job then
            self.classifyQueue = {}
            self.classifyHead = 1
            return
        end

        self.classifyHead = head + 1
        if self.classifyHead > #self.classifyQueue then
            self.classifyQueue = {}
            self.classifyHead = 1
        end

        local key = SlotKey(job.bag, job.slot)
        local queued = self.classifyQueued[key]
        self.classifyQueued[key] = nil
        if queued and GetEntry(self, job.bag, job.slot) then
            return job
        end
    end
end

function addon:ProcessInventoryTick(maxExpensive)
    EnsureState(self)
    self:NoteMetric("workTicks")
    if self:IsInCombat() then
        self.scanPending = true
        self.workActive = false
        return false
    end
    if not self.db or not self.db.enabled then
        self:ClearInventoryState()
        self.workActive = false
        return false
    end

    local expensiveLimit = maxExpensive or self.workPerTick
        or (self.initialScanActive and 1) or EXPENSIVE_WORK_PER_TICK
    local started = TimeNow()
    local expensive = 0
    local function RecordTick()
        if started then
            local elapsed = TimeNow() - started
            if elapsed >= 0 then
                local metrics = self.metrics
                metrics.totalTickMs = (metrics.totalTickMs or 0) + elapsed
                metrics.maxTickMs = math.max(metrics.maxTickMs or 0, elapsed)
            end
        end
    end

    if self.forceRefresh then
        self.forceRefresh = false
        self.allBagsDirty = true
        ClearSnapshots(self)
    end

    -- Finish indexing all dirty bags before classifying: split-stack thresholds
    -- need correct totals from every equipped bag, not partial per-frame totals.
    if ProcessReconcileTick(self, started) then
        self.workActive = true
        RecordTick()
        return true
    end

    if next(self.changedTotals) then
        QueueItemSlots(self, self.changedTotals, true)
        wipe(self.changedTotals)
    end

    PromoteRetries(self)

    if next(self.eligibilityKinds) then
        for kind in pairs(self.eligibilityKinds) do
            QueueEligibility(self, kind)
        end
        wipe(self.eligibilityKinds)
    end
    QueuePendingItemIDs(self)

    while expensive < expensiveLimit do
        if started and (TimeNow() - started) >= TIME_BUDGET_MS then
            break
        end
        local job = DequeueClassify(self)
        if not job then
            break
        end
        ClassifySlot(self, job.bag, job.slot)
        expensive = expensive + 1
    end

    if expensive > (self.metrics.maxWorkPerTick or 0) then
        self.metrics.maxWorkPerTick = expensive
    end

    -- Rebuilding candidates traverses the full slot index and updates the UI.
    -- Doing it after every two classified items makes a full login scan hitch.
    -- Commit a coherent candidate list once this batch has drained instead.
    if (self.rebuildNeeded or self.rebuildOnly)
        and not self.classifyQueue[self.classifyHead or 1] then
        self:RebuildCandidates()
        self.rebuildOnly = false
    end

    local remaining = self:HasInventoryWork()
    self.workActive = remaining
    RecordTick()
    if not remaining then
        self.initialScanActive = false
    end
    return remaining
end

function addon:FlushInventoryWork()
    while self:ProcessInventoryTick(self.workPerTick or EXPENSIVE_WORK_PER_TICK) do
    end
end

local function NextInventoryTickDelay()
    return addon.initialScanActive and LOGIN_CLASSIFY_TICK_DELAY or WORK_TICK_DELAY
end

local function TickErrorHandler(message)
    local handler = geterrorhandler and geterrorhandler()
    if handler then
        handler(message)
        return message
    end
    return debug and debug.traceback and debug.traceback(message, 2) or message
end

-- workActive suppresses new scan timers while a tick chain runs. An error in
-- one tick would otherwise leave it set and stall scanning until a reload.
-- The failing job is already dequeued, so the next scan moves past it.
local function RunInventoryTick()
    local ok, remaining = xpcall(function()
        return addon:ProcessInventoryTick()
    end, TickErrorHandler)
    if ok then
        return remaining
    end
    addon.workActive = false
    addon.initialScanActive = false
    if not (geterrorhandler and geterrorhandler()) then
        error(remaining, 0)
    end
    return false
end

local function ContinueInventoryWork()
    if addon:IsInCombat() then
        addon.scanPending = true
        addon.workActive = false
        return
    end
    local remaining = RunInventoryTick()
    if remaining then
        C_Timer.After(NextInventoryTickDelay(), ContinueInventoryWork)
    end
end

function addon:RunScheduledInventory()
    EnsureState(self)
    if self:IsInCombat() then
        self.scanPending = true
        return
    end
    if not self.db or not self.db.enabled then
        self:ClearInventoryState()
        return
    end

    if self.rebuildOnly and not HasQueuedWork(self) then
        self:RebuildCandidates()
        self.rebuildOnly = false
        self.workActive = false
        return
    end

    self.workActive = true
    local remaining = RunInventoryTick()
    if remaining then
        C_Timer.After(NextInventoryTickDelay(), ContinueInventoryWork)
    end
end

function addon:ScanBags(reason)
    EnsureState(self)
    if reason then
        self:NoteScanIntent(reason)
    end
    if not self.rebuildOnly and not HasQueuedWork(self) then
        self.allBagsDirty = true
    end
    self:RunScheduledInventory()
end
