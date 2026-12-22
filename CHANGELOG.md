# Changelog

## Unreleased

- Midnight profession knowledge items no longer stay missing until a manual
  `/ifyi scan` when the game loads their tooltip in stages, or briefly reports
  them as unusable (#26). ItemFYI now checks such an item again a few times,
  then stops.
- `/ifyi why` also shows what the last automatic scan recorded, whether the
  item is in the list, and what the button is showing.

## 0.2.62

- Items whose Use: line says "Join together ..." now appear as "All parts
  ready — click to combine" once every piece is in your bags. This covers
  sets named with a shared word ("Join together the Lower, Middle and Upper
  Map Fragments") and lists of full item names ("Join together the Sealed
  Box and the Iron Key"). The set shows once, not once per piece, and it
  comes and goes as pieces enter or leave your bags. English clients only;
  the Map Fragments keep their item-ID rule, so they work on every client.

## 0.2.61

- WoW: Forever's Upper, Middle and Lower Map Fragments now appear once all
  three are in your bags, as "All map fragments ready — click to join", to
  make Cuergo's Treasure Map.
- New `/ifyi why <item>` command: type it with an item ID or a
  shift-clicked link to see whether ItemFYI offers that item and which check
  hides it (category turned off, ignored, skipped, already known, locked,
  unusable, red requirement line), along with the tooltip text it read.
  This helps with reports from translated clients.

## 0.2.60

- Items whose Use: line makes something new, such as WoW: Forever's Wood
  Bundle ("Fletch to create Makeshift Stickin' Spears"), now appear with
  "Makes an item — click to create". "Combine ... to create" keeps its own
  checks, and "Used to create ..." tools are not offered. The Wood Bundle
  works on every client; other "to create" items are matched on English
  clients only, because the translations share no common wording.

## 0.2.59

- Updated the Retail TOC interface version to 12.1.7 (`120107`).

## 0.2.58

- Translated clients now detect the same tooltip actions as English ones.
  On German, French, Spanish, Portuguese, Italian, Russian, Korean and
  Simplified Chinese, this adds mount and Delver's Dirigible customizations,
  Delver gravestone cosmetics, Delve-O-Bot chips, Pepe costumes, weapon
  illusions, ensembles and arsenals, tier and loot-specialization tokens,
  housing decor, fish to gut, clean or salvage, Discarded Weapons,
  profession skill books, Garrison Resources, naval equipment, follower
  tokens, Labyrinth powers, reputation tokens, Blingtron messages, Hallow's
  End treats, and stacks ready to combine.
- Midnight Nullcore tier tokens ("Synthesize a soulbound set ... item") and
  weapon arsenals such as Weapons of the Lightforged now appear on English
  clients too.

## 0.2.57

- Profession knowledge items, such as Glimmer of Midnight Alchemy Knowledge
  and the weekly treatises, now appear on German, French, Spanish,
  Portuguese, Italian, Russian, Korean and Simplified Chinese clients, not
  just English ones (#25).

## 0.2.56

- WoW: Forever sealed writs, such as Sealed Journeyman's Writ, now appear so
  you can tear them open for their crafting order, including right after you
  log in. They stay hidden below the writ's required level.

## 0.2.55

- WoW: Forever Waylaid crates, such as Waylaid Crate: Apprentice Textiles,
  now appear once your bags hold any one of the bundles listed on the crate
  (for example 40 Linen Cloth or 20 Light Leather). They stay hidden below the
  crate's required level, and update as materials arrive or leave.

## 0.2.54

- Quest items that combine several different items, such as Sinew Thread
  for Prepared Incense, now appear once every listed part is in your bags.
  The button updates as parts arrive or leave, and shows once per combine.

## 0.2.53

- WoW: Forever profession books such as Pelt Collecting for Beginners now
  appear until you reach the skill they can raise you to. They stay hidden if
  they would teach a new profession while you already know two.

## 0.2.52

- Delver's Headquarters gravestone cosmetics, such as Sin'dorei Gravestone
  and Well Urned Rest, now appear so you can unlock them.
- Pressing the button or its key binding repeatedly no longer shows "The item
  was not found" or "Interrupted". After each use, the button waits until the
  next item is ready.

## 0.2.51

- ItemFYI now loads in WoW: Forever without needing "Load out of date
  AddOns". Forever uses the same addon API as Retail; categories whose game
  systems don't exist there (such as housing decor or Delve Curios) simply
  stay empty.

## 0.2.50

- The button now shows a cooldown sweep while its item is on cooldown, such
  as reputation tokens or Heroic Soul Fragments, so repeated clicks no longer
  fail silently. It uses Blizzard's standard cooldown display.
- In combat, the button icon turns grey when its action can't be used then
  (pet cages and equippable appearance tokens), and returns to colour when
  combat ends.
- Right-clicking to skip an item no longer prints a chat message.
  Ctrl-right-click still prints the key to restore an ignored item, and
  `/ifyi skip` still confirms the skip.

## 0.2.49

- Uncollected mounts now appear even if the mount journal finishes loading
  after the login scan. Previously such a mount stayed hidden until that bag
  changed or `/ifyi scan` was used. ItemFYI rechecks it a few times over about
  7 seconds, without re-reading tooltips or rescanning bags.
- New: unlearned glyphs for your class are shown under **Transmog, visuals &
  customizations**. Some glyphs can be rejected by the game because of your
  specialization, a talent, or a spell you have not learned yet; their
  tooltips do not show this, so right-click to skip them.
- Non-English clients: unlearned recipes and Delve Curios are now detected,
  using the client's translated "Use:" line. English clients are unchanged.
- Curios are recognised by their item type number rather than the English
  type name when deciding whether a tooltip is still loading.

## 0.2.48

- **Temporary safety restriction:** the ItemFYI button now hides while a
  vendor, bank, mailbox, auction house, trade, scrapper, or other window that
  can route bag items is open, and returns when you close it. This applies to
  every reminder and to the keybinding. Previously only pet cages and
  equippable appearance tokens were hidden, and using one at a vendor closed
  the vendor first; ItemFYI no longer closes the vendor. In these windows WoW
  can sell, deposit, mail, or trade a clicked item instead of using it, and
  that has not yet been ruled out for item-ID actions.
- The bank no longer leaves reminders hidden until `/reload` if it opens and
  closes as different bank types.
- Skipping, ignoring, or hiding a category now takes effect immediately, even
  right after a bag update that changed nothing.
- An item you pick up and put back in the same slot right after looting it
  now shows its reminder.
- Item tooltips that load slowly now have about 7 seconds to finish loading
  before ItemFYI stops checking them, instead of about 2, with no extra
  tooltip reads.
- Faster login scans with full bags, and skill-ups or level-ups no longer
  re-read the tooltips of gear whose requirements you already meet.

## 0.2.47

- New housing decor now shows its reminder automatically. Previously, if the
  decor's tooltip loaded before its "Add this Decor to your House Chest" line,
  the reminder did not appear until `/ifyi scan`.

## 0.2.46

- Fixed reminders that could stay out of date after combat. If combat
  interrupted a bag scan and the next event only refreshed the button (such as
  opening a vendor), the rest of that bag was not checked until another bag
  change.
- Picking up or using an item now only hides its reminder while the item is
  locked, instead of forgetting and rescanning it every time it is dragged.
- **Clear permanent ignores** in settings now asks for confirmation.
  `/ifyi clearignored` still clears immediately.
- Mounts whose collection data has not loaded yet are no longer shown as
  uncollected.
- Words such as "because:" in flavour text no longer count as a "Use:" line.

## 0.2.45

- When combat ends, immediately clear a pet cage or appearance action whose bag
  changed during combat, so a quick click cannot use whatever moved into that
  slot before the rescan.
- When several bag slots hold the same reminder, always show the first slot
  instead of one that could change between scans.
- `/ifyi unignore` without a key now explains how to use it.

## 0.2.44

- Added an **ItemFYI: Use current item** keybinding in its own ItemFYI section
  under Options → Keybindings, easy to find by searching for "ItemFYI". The bound key is shown on the button, in its tooltip, and in
  settings, and keeps every mouse-click safety check. Alt-modified bindings
  work too; Alt only starts a drag when the cursor is over the button.
- Added **Only show battle pets you don't own yet**. Pet reminders now say how
  many of the species you own, for example "Battle pet (1/3 owned)".
- Used the client's translated text for "Already known", "Locked",
  right-click-to-open, quest starters, the "Use:" prefix, and red level,
  skill, class, race, and reputation requirements, improving non-English
  clients. Red race requirements now hide items on English clients too.
- The settings **Rescan bags** button now clears session skips like
  `/ifyi scan`, and runs immediately during the login delay.
- `/ifyi unignore` now says when a key is not on the ignore list instead of
  reporting that it was restored.

## 0.2.43

- Keep scanning after an unexpected error in one inventory work tick, instead
  of stalling all reminders until the next reload. The error is still reported.
- Stop a scan timer queued just before a tooltip retry from starting a second,
  parallel work chain that doubled per-frame work during login scans.
- Drop recipes learned from a trainer or another copy as soon as they are
  learned, refreshing only recipe tooltips.
- Only treat a box as locked when its tooltip has Blizzard's own "Locked" status
  line, so items that mention "locked" in their name or flavour text still show.

## 0.2.42

- Recognize Hallow's End bags whose Use line does not say "open". Handful of
  Treats says "Claim your treats", and the pumpkins, Crudely Wrapped Gift, and
  old Treat Bag only say "Right Click to Open".

## 0.2.41

- Recognize explicit House Chest decor deposits even when the generic item
  usability check reports false, including additional copies of learned decor.
  Unmet tooltip requirements still prevent reminders.

## 0.2.40

- Target the displayed pet cage when learning a pet, with combat and
  inventory-interaction safeguards.
- Keep bank updates out of carried-item counts and remove outside-bag entries
  during a full rescan.
- Honor red tooltip requirements on mounts, toys, pets, companions, and Curios;
  refresh eligibility when character requirements change.
- Read the runtime version from addon metadata. Add a matching-tag helper and
  CI checks for the TOC version, release tag, and latest changelog release.
- Document English tooltip coverage and update the CI checkout action.

## 0.2.39

- Stop showing Ancient Hash'ey Battle Arts glove enhancements. These are
  repeatable enchants rather than collection unlocks. Permanent Labyrinth
  Loa power unlocks remain supported.

## 0.2.38

- Recognize stack conversions using "to obtain", including Heroic Soul
  Fragments once at least three are in your bags.
- Recognize Pepe costume unlocks, including A Tiny Explorer's Hat, when the
  usable-item API reports false. Already-known costumes and unmet tooltip
  requirements remain hidden, without additional inventory scanning.

## 0.2.37

- Recognize permanent Loa power consumables and Ancient Hash'ey glove
  enhancements from the Labyrinth of Kindo'jan using their tooltip actions
  rather than item-specific IDs, without extra inventory scanning.

## 0.2.36

- Fixed Companion Curios whose collection Use: action arrives after the rest
  of their tooltip. Combat and Utility Curios now receive bounded follow-up
  reads instead of being cached as non-actionable, without retrying ordinary
  multiline item tooltips.
- Added regression coverage for partially loaded and already-known Curios.

## 0.2.35

- Updated the Retail TOC interface version to 12.1.5 (`120105`).
  No addon functionality has changed in this release.

## 0.2.34

- Automatically refresh quest-starter FYIs on quest acceptance and abandonment
  even when the item stays in the same bag slot. Re-evaluate only remembered
  starters and their tooltips; no full inventory scan is needed.
- Limit retries for unresolved name-only tooltips to two follow-up reads instead
  of four. Completely empty or failed tooltip reads retain their existing
  recovery limit, and delayed actionable Curios remain eligible for retries.

- Recognized Draenor consumables with a `Use: Gain N Garrison Resources`
  tooltip (including Pile of Frostfire Turnips and Icemother Milk) as
  actionable progression items, without adding item-specific rules.

- Reduced reload/login frame hitches by time-slicing bag-slot indexing as
  well as tooltip classification, removing repeated queue compaction and
  front-of-queue shifts, and rebuilding the notification list only after a
  scan batch finishes.
- Retained fresh cross-bag stack totals before classifying and safely revisited
  bags that changed midway through a sliced scan.
- Deferred automatic login scans until the UI has settled, then paced startup
  tooltip reads to one item every 40ms. Manual scans remain immediate.
- Added `/ifyi perf` to report scan progress, tooltip reads, retries, and
  peak work-tick time when diagnosing reload frame hitches.
- Added `/ifyi perfitems` to identify the remaining items with incomplete
  tooltips, including item ID, bag/slot, read attempts, and sampled text,
  without rescanning the inventory.
- Stopped treating every normal item without a Use: line as incomplete. Fully
  populated crafting-reagent and equipment tooltips are cached after one read
  instead of receiving repeated scheduled retries, while short/name-only
  tooltips still retry for late-arriving Curio and similar Use: lines.
- Recognized all eight Ahn'Qiraj scarabs (20858–20865) and Dark Iron
  Residue (18945) as inert name-only turn-in materials, eliminating four
  unnecessary delayed tooltip retries per item without skipping legitimate
  incomplete learnable tooltips.

## 0.2.33

- Detected loot-specialization gear tokens such as Baleful Armament. Their
  Use line creates a soulbound item for your loot specialization, so the
  tier-token check was missing them.

## 0.2.32

- Detected Blingtron messages such as Encoded Message. Their Use line says
  "Decode the message" or "Decrypt the message", so the openable check was
  missing them.
- Detected the Jeweled Arakkoa Effigy from Tanaan Jungle. Using it pries out
  the three Arakkoa eyes, but its Use line does not say "open".

## 0.2.31

- Detected Warlords tier tokens such as Shoulders of the Iron Vanquisher. Their
  Use line creates a "Tier 17 item" rather than a "set item", so the tier-token
  check was missing them.

## 0.2.30

- Detected the Delve-O-Bot 7001 software update chip. It is a miscellaneous
  Airship Schematic with a Use line and no spell, so the usable-item check
  was hiding it.

## 0.2.29

- The +N list now counts each caged battle pet on its own. Those cages share
  one item, so every pet was showing the total number of cages.

## 0.2.28

- Hid quest starters you have already accepted or completed, such as Eye of
  C'Thun, Direbrew's Dire Brew, Blood of the Unmaker, and Nal'hadar Battery
  Core. Starters you have not begun still show.

## 0.2.27

- Hid quest starters whose quest is already completed, such as Direbrew's Dire
  Brew and Pit Fighter. Unfinished starters such as Celestial Invitation still
  show.

## 0.2.26

- Detected quest starters that have no Use spell, such as Celestial Invitation.
  Those items only say "This Item Begins a Quest", so the usable-item check was
  hiding them and the tooltip never finished loading.

## 0.2.25

- Detected weapon illusion items, such as Illusion: Mongoose, from their
  "Collect the weapon enchantment appearance" use text.

## 0.2.24

- Moved the button size slider below the category list so the Quests checkbox
  no longer sits on top of it.

## 0.2.23

- Detected reputation tokens whose amount uses a thousands separator, such as
  Grants 1,000 reputation, and the older commendation lines that put the
  faction name or the amount in a different place.

## 0.2.22

- Hovering the +N count lists the other waiting items, including each item's
  reason, while clicks on that corner still use the current item.

## 0.2.21

- Detected bag items that begin a quest from the "This Item Begins a Quest"
  line or an explicit begin or start action, and added a Quests category so
  those items can be shown or hidden on their own.

## 0.2.20

- Added CurseForge packaging so tagged releases can be built automatically
  without shipping tests, tools, or GitHub files in the addon zip.
- Rewrote the player README and moved maintainer release notes to
  CONTRIBUTING.md.
- Added GitHub issue templates so bugs and suggestions can be logged in this
  repository.

## 0.2.19

- Detected Drakewatcher Manuscripts, Airship Schematics, and other Rostrum of
  Transformation customizations from item type or use text, covering every
  dragonriding mount rather than a single drake.
- Detected Pepe costume unlocks such as A Tiny Dragon Goblet from their
  "when summoned, Pepe will sometimes be dressed" use text.

## 0.2.18

- Refreshed the button tooltip when the current item changes while the cursor
  is still hovering, instead of keeping the previous item's tooltip.

## 0.2.17

- Updated the button icon when loot replaces a cache in the same bag slot,
  instead of keeping the opened container's artwork.

## 0.2.16

- Stopped looted Companion Curios from being ignored when Blizzard first
  returns a name-only tooltip. Those slots now retry and reload item data
  until the Use: line is available, instead of being cached as finished.

## 0.2.15

- Replaced full-bag reclassification with a dirty-bag inventory index and a
  time-sliced work queue so routine bag, mail, vendor, and combat events no
  longer rebuild every tooltip.
- Kept `/ifyi scan` and the settings rescan authoritative when later bag events
  coalesce, retried incomplete tooltips per slot, and refreshed requirement
  colours from targeted character-state and collection events.

## 0.2.14

- Stopped currency-only world quest turn-ins from reclassifying every bag
  slot. Quest-log scans now run only when a weekly treatise completion flag
  actually changes; bag rewards still refresh through normal bag events.

## 0.2.13

- Stopped treating every bag scan as a full tooltip refetch. Unchanged slots
  reuse cached snapshots, but each scan still runs live collection and
  usability checks. Using an item only refreshes other copies of that item.
  Login and a manual scan still fetch fresh tooltips.

## 0.2.12

- Stopped opening a vendor from immediately reclassifying every bag slot. That
  hitch stacked with auto-sell addons as junk left the bags. Merchant and other
  inventory-routing window scans now wait for bag events to settle and reuse
  unchanged tooltip snapshots.

## 0.2.11

- Stopped leaving combat from immediately reclassifying every bag slot, which
  froze the client as loot such as Cursed Surge bags appeared. Combat-end
  scans now wait for bag events to settle and reuse unchanged tooltip snapshots.

## 0.2.10

- Coalesced mailbox and other bag bursts into one scan after items stop
  arriving, and reused tooltip snapshots for unchanged slots so picking up
  mail no longer reclassifies the whole bag on every item.

## 0.2.9

- Stopped bag rescans on `GET_ITEM_INFO_RECEIVED` and `ITEM_DATA_LOAD_RESULT`
  unless ItemFYI previously asked for that item, so hovering tooltips no longer
  hitch while every bag slot is reclassified.

## 0.2.8

- Identified caged battle pets from TooltipData's `battlePetSpeciesID` field,
  battle-pet tooltip type, and companion-pet item class so bag scans skip
  `SetBagItem` after a reload even when the nested `battlePet` table is absent.

## 0.2.7

- Stopped bag scans from erroring on caged battle pets after a reload, when
  Blizzard's pet tooltip tries to anchor to a GameTooltip that has no points yet.
- Kept Lua 5.1 tests passing when pet-journal lookup returns no species ID.

## 0.2.6

- Detected WoD garrison bag items from their use text, including naval
  equipment such as Ice Cutter and Trained Shark Tank, follower upgrades, and
  building blueprints.
- Detected reputation tokens such as Legion insignias whose use text grants a
  numeric amount of reputation, including after the faction is at Paragon.

## 0.2.5

- Hid the battle-pet companion tooltip when leaving the ItemFYI button, and
  stopped bag scans from leaving a pet card stuck over other items.

## 0.2.4

- Tightened the attention glow so it sits closer to the icon.
- Added a settings toggle to show or hide the attention glow.

## 0.2.3

- Sized the attention glow outside the icon and raised the stack count above it
  so the quantity is no longer hidden by the proc sparkle.

## 0.2.2

- Detected bag items whose use text is `Disenchant this item to produce ...`,
  such as Darkmoon Faire Discarded Weapons, using the same processing path as
  salvage. Ordinary gear that can be disenchanted with Enchanting remains
  excluded.

## 0.2.1

- Detected 12.1 Venomous Abyss tier tokens such as Venomcast Relic, whose use
  text creates a soulbound set slot item for the current class rather than a
  loot-specialization class-set item.

## 0.2.0

- Stopped Alt-drag from using the current item when click-on-press is enabled.
- Stopped `Use: Opens ...` portal and similar text from matching as openables.
- Required Voidshards and Void Vestiges to be usable before they are offered.
- Switched the attention glow to `ActionButtonSpellAlertManager`, with the
  deprecated overlay-glow helpers as a fallback.
- Replaced the deprecated Options slider template with `UISliderTemplate` and
  addon-owned labels.
- Cached each bag tooltip once per scan, including requirement colours and
  battle-pet metadata.
- Hid appearances already known to `C_TransmogCollection` while still showing
  Warband tokens on the wrong armour class.
- Rescanned after loot-spec changes and player quest-log updates so weekly
  treatises and spec-specific tokens refresh without a bag event.
- Listed ignored item names in settings and added `/ifyi ignored`.
- Documented that a bare `/ifyi` opens settings, and registered the Addon
  Compartment entry.
- Confirmed the embedded EditModeExpanded-1.0 library is still upstream MINOR
  118 for 12.1.

- Added generic learnable visual-effect detection for all five Coiled Huntress
  pearls: Cerulean, Sinful, Amber, Cursebound, and Blighted.
- Renamed the transmog setting to **Transmog & visual unlocks** to reflect the
  additional learnable family it controls.
- Generalized word-number stack conversions such as `Combine two ... to create
  ...`, allowing Venom-Cursed Fragments and similarly worded items to work
  without item-ID rules.
- Generalized explicit single-item gutting and salvage actions, replacing the
  Shimmersiren and Rotten Rimefin Tuna ID rules with guarded tooltip detection.
- Documented the detection hierarchy and the narrow cases where explicit item
  data remains necessary, reducing the exception list from 68 to 64 rules.
- Added generic numeric stack-conversion detection for tooltip actions such as
  Bloom Baubles, using the whole-bag count and Blizzard's usability result.
- Renamed the container setting to **Openables & stack combines** to reflect the
  actions it controls.
- Added Fractured Spark of Starlight conversion when at least two usable
  fragments are present across equipped bags.
- Stopped housing plans with unmet profession or skill requirements from being
  offered to characters that cannot add them.
- Prevented slot-targeted appearance actions from selling or moving their item
  inside merchant and other inventory-routing windows.
- Slot-targeted appearances now explain that their merchant window will close
  before use. WoW does not reliably reopen a fully closed vendor interaction,
  so ItemFYI leaves it closed rather than promising an unsafe or inconsistent
  handoff. Clients unable to close it safely hide the action instead.
- Other risky inventory-routing interactions still suppress slot-targeted
  actions until their window closes; safe item-ID actions remain available.
- Added generic support for directly usable legacy tier tokens that create a
  class-set item for the current loot specialization.
- Added class-restriction filtering so tier tokens for an ineligible character
  are not offered even when Blizzard's generic usability result is incomplete.
- Added threshold-aware gutting and cleaning for Draenor fish, shown only when
  the tooltip-required batch of five is available across equipped bags.
- Added Rotten Rimefin Tuna salvage while deliberately excluding Frosted
  Rimefin Tuna because defrosting starts a one-hour expiry timer.
- Added Shimmersiren as an explicit profession action for gutting from the
  ItemFYI button.
- Added profession knowledge consumables across Midnight, The War Within, and
  Dragonflight, including one-time treasures and patron-order rewards detected
  from their explicit study action.
- Added weekly completion gates for all Thalassian, Algari, Undermine, and
  Draconic Treatises so used treatises do not remain queued until reset.
- Renamed the profession setting to cover both permanent skill and knowledge
  items; temporary profession buffs remain excluded.
- Added a toggleable profession skill category for permanent increases such as
  Muck-Covered Writings, including stated-cap and unmet-requirement checks.
- Added a toggleable Companion Curios category for items with an explicit action
  to add the Curio to the companion collection.
- Fixed recipe filtering when Blizzard's generic item-usability result remains
  true despite a red unmet profession or skill requirement in the tooltip.
- Fixed equippable appearance items such as unsupported weapon types trying to
  equip instead of invoking their Warband collection action.
- Uses exact bag-slot actions only for equippable appearance tokens, while
  retaining item-ID actions for vendor containers and other items.
- Invalidates slot-targeted actions as soon as their bag changes and blocks
  those actions in combat to prevent stale slots from using another item.
- Stopped recipes with unmet profession, specialization, or skill requirements
  from appearing on characters that cannot learn them.
- Added threshold-aware support for Ascendant Voidshards at five and Void
  Vestiges at four.
- Counts threshold items across all equipped bags, including split stacks.
- Added threshold-aware support for Venom-Cursed Fragments, shown only when at
  least two are available to combine.
- Fixed Pet Journal species lookup and added detection for non-battle companion
  items such as Emberlyn.
- Stopped background bag scans from hiding tooltips owned by bags, vendors, or
  other UI elements.
- Stopped completed appearance caches, including Cache of Void-Touched
  Legwear, from appearing when their tooltip says every contained look is
  already collected.
- Fixed left-click actions for both click-on-press and click-on-release settings.
- Added optional EllesmereUI and ElvUI skin adapters while preserving ItemFYI's
  built-in dark style as the fallback.
- Stopped non-usable housing dyes and tooltip-marked locked lockboxes from
  appearing as actionable items.
- Removed the button title and Blizzard quick-slot border while retaining the
  dark padded background around the item icon.
- Added Blizzard Edit Mode support with per-layout button positions.
- Added an Edit Mode placeholder so the button remains selectable when no
  actionable item is waiting.
- Preserved Alt-drag positioning and migrated the existing saved position.
- Added a native Blizzard AddOns settings panel.
- Changed bare `/ifyi` to open settings while keeping `/ifyi help` and all
  existing commands.
- Added category toggles, button sizing, position reset, dismissed-item cleanup,
  and manual bag rescanning.
- Deferred button layout changes made during combat until combat ends.

## 0.1.0 — MVP

- Added event-driven scanning of all equipped bags.
- Added a single secure action button with exact bag-slot targeting.
- Added mount, toy, battle-pet, housing-decor, transmog-token, recipe, and
  container detection.
- Added explicit Midnight Dawncrest and 12.1 Mistcrest container rules.
- Added session skip and persistent ignore controls.
- Added combat-safe deferred refreshes, candidate reasons, `+N` count, movable
  position, slash commands, and local validation tests.
