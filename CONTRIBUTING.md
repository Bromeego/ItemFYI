# Development

Player-facing documentation is in [README.md](README.md). This file is for
maintainers and contributors.

## Reporting issues

Please log bugs and suggestions in this GitHub repository, using the issue
templates. Prefer GitHub issues over CurseForge comments so they stay in one
place.

## Testing

From the repository root:

```bash
./tools/validate.sh
```

GitHub Actions runs the same check on every push and pull request.
WoW runs Lua 5.1, and so does CI. Install `lua5.1` (or at least the
`liblua5.1-0` library) locally too: without it, the fallback runner uses a newer
Lua that accepts syntax WoW rejects, and prints a warning.
It also runs on version tags and checks release metadata. Python 3 is required
for the release checks and their tests.

## Knowledge item IDs

`Rules.lua` lists the Midnight profession knowledge items whose tooltips are
read again while their action is still loading. `tools/knowledge_ids.py`
rebuilds that list from four game tables. It works offline on files you
download first, and nothing else runs it: not the addon, not
`tools/validate.sh`, not CI.

1. From [wago.tools](https://wago.tools/db2), export `ItemSparse`,
   `ItemXItemEffect`, `ItemEffect` and `Spell` as CSV for the **live Retail
   build**, for example `https://wago.tools/db2/Spell/csv?build=12.1.7.71586`.
   Without `?build=`, the site serves its newest build, which can be a test
   build, and not always the same one for every table.
2. Put them in an empty folder and keep the downloaded names, which hold the
   build (`Spell.12.1.7.71586.csv`).
3. Run `python3 tools/knowledge_ids.py <folder>`. It lists additions (`+`),
   removals (`-`) and exclusions, and exits with 1 if `Rules.lua` differs.
4. Check the changes, then run it again with `--write` and update the count in
   `tests/test_rules.lua`.

The tables are joined as `ItemSparse.ID` → `ItemXItemEffect.ItemID`,
`ItemEffectID` → `ItemEffect.ID`, `SpellID` → `Spell.ID`. An item is kept when
a linked spell's English description matches `study to increase your
.*knowledge by` (any case) and its `ExpansionID` is 11 (Midnight). Items with
an explicit rule in `Rules.lua` (the treatises) and items in the script's
`EXCLUDED` table are left out. `EXCLUDED` holds items seen only in test-build
data; remove an entry once the item is on live Retail.

The script stops if the tables come from different builds, or from a version
other than the Retail one in `ItemFYI.toc`. To accept that knowingly, pass
`--allow-mixed-builds` or `--allow-other-build`.

After changing the script, run `python3 tests/test_knowledge_ids.py`.

## Releasing

Keep `## Version:` in `ItemFYI.toc` as a real version number (for example
`0.2.19`). Do not replace it with `@project-version@`; the addon is often
loaded directly from this Git checkout.

With CurseForge set to package all commits, every push to `main` is uploaded.
A Git tag is optional and is only something you create yourself.

1. Finish and test changes.
2. Update `CHANGELOG.md` when the change should appear in release notes.
3. Update `## Version:` in `ItemFYI.toc` when the public version changes.
4. Validate, commit, and merge the release changes into `main`. CurseForge
   packages that commit as an **alpha**.

To publish a build most CurseForge users will receive, also create a tag.
The easiest way is the **Tag release** workflow: on GitHub, open
**Actions → Tag release → Run workflow** on `main`. It runs the validation
suite, then creates and pushes the tag that matches the TOC version. It refuses
to run from any other branch and fails instead of moving an existing tag.

To tag from your own checkout instead, use the TOC as the source of truth.
After merging, update your local `main`,
run the validation suite, then create its matching tag:

```bash
git switch main
git pull --ff-only origin main
./tools/validate.sh
python3 tools/release.py --create-tag
```

The helper requires a clean checkout on `main`, fetches the remote, checks that
HEAD matches `origin/main`, and requires the latest numbered changelog heading
to match `## Version:` in `ItemFYI.toc`. It creates an annotated tag derived from
that version and prints the exact push command. It never moves an existing tag
or pushes automatically.

For example, TOC version `0.2.40` produces tag `v0.2.40`. To check a proposed tag
without creating it, use `python3 tools/release.py --tag v0.2.40`.

Tag CI independently verifies that the pushed tag matches the TOC and changelog.
This reports mistakes but cannot prevent an external CurseForge integration
from reacting to a manually pushed tag; use the helper to catch mistakes before
pushing. Bump the TOC and add its numbered changelog section before each release.

- Untagged `main` commits → **alpha**
- Tags containing `beta`, such as `v0.2.20-beta1` → **beta**
- Tags such as `v0.2.20` → **release**

See tags on GitHub under **Releases → Tags**, or with `git tag`. Nothing is
tagged until you run `git tag`.
