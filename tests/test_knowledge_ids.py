"""Tests for tools/knowledge_ids.py, on small made-up tables."""

import contextlib
import importlib.util
import io
from pathlib import Path
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location(
    "knowledge_ids", Path(__file__).resolve().parents[1] / "tools" / "knowledge_ids.py"
)
knowledge_ids = importlib.util.module_from_spec(spec)
spec.loader.exec_module(knowledge_ids)

BUILD = "12.1.7.100"
KNOWLEDGE = "Study to increase your Midnight Alchemy Knowledge by $s1."
RULES = """addon.Rules = {
    [105] = { category = "container" },
}
AddTreatise(104, 9)
for _, range in ipairs({
    -- BEGIN GENERATED: tools/knowledge_ids.py
    { 100, 100 }, { 900, 900 },
    -- END GENERATED
}) do
"""


class KnowledgeIDTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.data = self.root / "csv"
        self.data.mkdir()
        (self.root / "ItemFYI.toc").write_text("## Interface: 120107, 16001\n", encoding="utf-8")
        (self.root / "Rules.lua").write_text(RULES, encoding="utf-8")
        # 100-102 match; 103 is another expansion; 104 and 105 have rules;
        # 106 has another spell; 107 has no effect; 293417 is excluded.
        items = [(100, 11), (101, 11), (102, 11), (103, 10), (104, 11), (105, 11), (106, 11),
                 (107, 11), (293417, 11)]
        self.table("ItemSparse", "ID,Display_lang,ExpansionID",
                   [f'{item},"Item, {item}",{expansion}' for item, expansion in items])
        self.table("ItemXItemEffect", "ID,ItemEffectID,ItemID",
                   [f"{item},{2 if item == 106 else 1},{item}" for item, _ in items if item != 107])
        self.table("ItemEffect", "ID,SpellID", ["1,50", "2,51"])
        self.table("Spell", "ID,Description_lang", [f'50,"{KNOWLEDGE}"', '51,"Restores health."'])

    def table(self, name, header, lines, build=BUILD):
        path = self.data / f"{name}.{build}.csv"
        path.write_text("\n".join([header, *lines]) + "\n", encoding="utf-8")

    def run_tool(self, *options):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = knowledge_ids.main([str(self.data), "--root", str(self.root), *options])
        return code, out.getvalue(), err.getvalue()

    def rules(self):
        return (self.root / "Rules.lua").read_text(encoding="utf-8")

    def test_reports_changes_without_writing(self):
        code, out, _ = self.run_tool()
        self.assertEqual(code, 1)
        self.assertIn("6 matched, 2 with explicit rules, 1 excluded, 3 in the list", out)
        self.assertIn("+ 101 Item, 101", out)
        self.assertIn("- 900", out)
        self.assertIn("excluded 293417", out)
        self.assertEqual(self.rules(), RULES)

    def test_write_is_deterministic(self):
        self.assertEqual(self.run_tool("--write")[0], 0)
        first = self.rules()
        self.assertIn("    -- 3 items from build 12.1.7.100\n    { 100, 102 },\n", first)
        code, out, _ = self.run_tool()
        self.assertEqual((code, "already has these IDs" in out), (0, True))
        self.run_tool("--write")
        self.assertEqual(self.rules(), first)

    def test_mixed_builds_need_an_override(self):
        (self.data / f"Spell.{BUILD}.csv").rename(self.data / "Spell.12.1.7.99.csv")
        code, _, err = self.run_tool("--write", "--allow-other-build")
        self.assertEqual((code, self.rules()), (2, RULES))
        self.assertIn("--allow-mixed-builds", err)
        code, _, err = self.run_tool("--write", "--allow-mixed-builds")
        self.assertEqual(code, 0)
        self.assertIn("warning: the tables come from different builds", err)
        self.assertIn("Spell 12.1.7.99", self.rules())

    def test_other_version_needs_an_override(self):
        for path in list(self.data.iterdir()):
            path.rename(self.data / path.name.replace("12.1.7", "12.2.0"))
        code, _, err = self.run_tool("--allow-mixed-builds")
        self.assertEqual(code, 2)
        self.assertIn("--allow-other-build", err)
        self.assertEqual(self.run_tool("--allow-other-build")[0], 1)

    def test_rejects_unlabelled_missing_and_duplicate_tables(self):
        spell = self.data / f"Spell.{BUILD}.csv"
        unlabelled = self.data / "Spell.csv"
        spell.rename(unlabelled)
        self.assertIn("must include its build", self.run_tool()[2])
        unlabelled.unlink()
        self.assertIn("expected one Spell CSV", self.run_tool()[2])
        self.table("Spell", "ID,Description_lang", ["50,x"])
        self.table("Spell", "ID,Description_lang", ["50,x"], "12.1.7.101")
        self.assertIn("found 2", self.run_tool()[2])

    def test_rejects_wrong_columns_and_empty_results(self):
        self.table("Spell", "ID,Text", ["50,x"])
        self.assertIn("missing column Description_lang", self.run_tool()[2])
        self.table("Spell", "ID,Description_lang", ["50,x"])
        code, _, err = self.run_tool("--write")
        self.assertEqual((code, self.rules()), (2, RULES))
        self.assertIn("no knowledge items matched", err)


if __name__ == "__main__":
    unittest.main()
