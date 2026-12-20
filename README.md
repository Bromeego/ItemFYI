# ItemFYI

**ItemFYI** helps you notice useful items in your bags that are easy to forget
about.

It checks your bags for supported items such as:

- Containers and other items that can be opened
- Items that teach you something, such as toys, pets, mounts, recipes, or
  appearances
- Items that begin a quest
- Items that make something new when used, such as WoW: Forever's Wood
  Bundle ("Use: Fletch to create Makeshift Stickin' Spears")

When ItemFYI finds something, it shows a small notification so you can decide
what to do with it.

## How to use it

When an item appears in the ItemFYI notification:

- **Click** the item to use or open it
- **Right-click** to skip it for this session and move on to the next item
- **Ctrl-right-click** to ignore it if you do not want ItemFYI to show that
  item again

A dark sweep over the icon shows when the item is still on cooldown. Pet
cages and appearance tokens can't be used from the button in combat, so their
icon turns grey until combat ends.

Alt-drag moves the button, or you can place it in Blizzard Edit Mode.

To use the current item from the keyboard, bind a key under
**Options → Keybindings → ItemFYI → ItemFYI: Use current item** (or search for
"ItemFYI"). The key is
shown on the button and works exactly like a left-click, including the
vendor and bank safety checks.

### Hidden while a vendor, bank, or mailbox is open

For now, the button hides while any of these windows is open: a vendor, bank
(character, warband, guild, or void storage), mailbox, auction house or black
market, trade, scrapper, transmogrifier, item upgrade or catalyst, or similar
item-interaction window. It returns as soon as you close the window. ItemFYI
does not close a vendor for you.

In these windows, WoW can sell, deposit, mail, trade, or scrap an item you
click instead of using it. Until that is confirmed safe for every kind of
ItemFYI action, the button stays out of the way. If one of these windows opens
during combat, the button cannot change until combat ends, so don't click it
until then.

You can also type:

```text
/ifyi
```

to open the addon settings. Options are also available under
**Options → AddOns → ItemFYI** and from the minimap Addon Compartment.

ItemFYI is designed to stay simple and out of the way. It does not manage your
bags or replace your inventory addon — it just gives you a quick heads-up
about items you may have missed. It never opens or learns anything
automatically.

## Installation

1. Extract the `ItemFYI` folder into
   `World of Warcraft/_retail_/Interface/AddOns/`
2. Restart WoW or type `/reload`

## Commands

- `/ifyi` — open settings
- `/ifyi help` — show command help
- `/ifyi scan` — clear session skips and scan again
- `/ifyi list` — list currently detected actions
- `/ifyi why <item>` — explain why an item in your bags is or isn't offered
  (item ID or shift-clicked link)
- `/ifyi skip` / `/ifyi ignore` — skip or permanently ignore the current item
- `/ifyi ignored` / `/ifyi unignore <key>` / `/ifyi clearignored` — manage the
  ignore list
- `/ifyi clearskips` — clear session skips
- `/ifyi reset` — reset the button position

## Notes

Retail only. ItemFYI does not scan the bank, auto-open items, or pick locks.
ElvUI and EllesmereUI skins are used when those addons are installed.

Reminders and stack thresholds use items carried in your bags, including the
reagent bag. WoW's ability to craft with bank reagents is separate from these
bag-item reminders.

Battle pets show while you own fewer than the species limit. Enable
**Only show battle pets you don't own yet** in settings to limit reminders to
new species.

Detection works on English, German, French, Spanish (Spain), Portuguese
(Brazil), Italian, Russian, Korean, and Simplified Chinese clients. Mounts,
toys, pets, and appearances use collection APIs; tooltip actions such as
profession knowledge, stack combines, tier tokens, reputation tokens, and
fish processing are matched in each of those languages using Blizzard's own
wording. Mexican Spanish and Traditional Chinese clients get the generic
checks ("Already known", "Locked", right-click-to-open, quest starters,
recipes, Curios, glyphs, and decor), but not every item-specific action yet.
The WoW: Forever-only items (sealed writs, Waylaid crates, Forever skill
books, multi-part combines and "Join together ..." sets, and other "Use: ...
to create" items) are still English-only. The Wood Bundle and the Upper,
Middle and Lower Map Fragments are recognised by item ID, so they work on
every client.

See [CHANGELOG.md](CHANGELOG.md) for release notes.

## Reporting issues

Please [open a GitHub issue](https://github.com/Bromeego/ItemFYI/issues) in
this repository. Bug reports and suggestions submitted here are easier to
track than comments on CurseForge.

## Development

Maintainer notes for testing, packaging, and releases live in
[CONTRIBUTING.md](CONTRIBUTING.md).
