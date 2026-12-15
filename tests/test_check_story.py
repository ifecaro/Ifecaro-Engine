"""Local author-export checks. No HTTP requests or published dialogue."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from scripts.check_story import audit

START = "node_0"


def scene(key, *choices):
    return dict(id=key, chapter_id="one", choices=list(choices),
                texts=[dict(lang="en", paragraphs="Synthetic body", choices=["caption"] * len(choices))])


def pages(items, size):
    total = (len(items) + size - 1) // size
    return [dict(page=n+1, perPage=size, totalItems=len(items), totalPages=total,
                 items=items[n*size:(n+1)*size]) for n in range(total)]


class StoryAudit(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.write("chapters", {"items": [{"id": "one"}, {"id": "two"}]})

    def write(self, name, raw):
        (self.folder / f"{name}.json").write_text(json.dumps(raw), encoding="utf-8-sig")

    def report(self, nodes, **kwargs):
        self.write("paragraphs", pages(nodes, 2))
        return audit(self.folder, START, **kwargs)

    def test_graph_and_timer_semantics(self):
        root = scene(START, dict(to=["a", "b"], time_limit=3, timeout_to=" c , d "),
                     dict(to="missing", timeout_to="cold"), dict(to=""))
        report = self.report([root, *(scene(key) for key in "abcd"), scene("cold")])
        self.assertEqual(report["summary"]["direct"], 3)
        self.assertEqual(report["summary"]["with_timers"], 5)
        self.assertEqual(report["via_timer"], ["c", "d"])
        self.assertEqual(report["issues"]["missing_targets"], [[START, 1, "to", "missing"]])
        self.assertEqual(report["issues"]["empty_choices"], [[START, 2]])
        self.assertEqual(report["issues"]["unreachable"], ["cold"])
        self.assertEqual(report["inactive_timeouts"], [[START, 1, "timeout_to", "cold"]])

    def test_missing_inactive_timeout_is_still_a_reference(self):
        report = self.report([scene(START, dict(to=[], time_limit=0, timeout_to="hidden"))])
        self.assertEqual(report["issues"]["missing_targets"], [[START, 0, "timeout_to", "hidden"]])
        self.assertEqual(report["issues"]["unclassified_stops"], [])
        self.assertEqual(report["no_visible_successor"], [START])

    def test_cross_chapter_exit_is_distinct_from_missing(self):
        next_scene = scene("next")
        next_scene["chapter_id"] = "two"
        report = self.report([scene(START, dict(to="next")), next_scene])
        self.assertEqual(report["chapter_exits"], [[START, 0, "to", "next"]])
        self.assertFalse(any(report["issues"].values()))

    def test_no_implicit_endings_locks_or_loop_approvals(self):
        nodes = [scene(START, dict(to="a"), dict(to="")), scene("a", dict(to=START), dict(to="end")),
                 scene("end")]
        findings = self.report(nodes)["issues"]
        self.assertEqual(findings["unclassified_stops"], ["end"])
        self.assertTrue(findings["review_cycles"])
        self.assertEqual(findings["empty_choices"], [[START, 1]])
        review = dict(endings=["end"], locked=[[START, 1]], loop_edges=[["a", 0, "to", START]])
        accepted = self.report(nodes, review=review)
        self.assertFalse(any(accepted["issues"].values()))
        self.assertEqual(accepted["summary"]["direct"], 3)
        for stale in [dict(endings=["a"]), dict(locked=[[START, 0]]),
                      dict(loop_edges=[["a", 1, "to", "end"]]), dict(ignore=["a"])]:
            with self.subTest(stale=stale), self.assertRaises(ValueError):
                self.report(nodes, review=stale)

    def test_disconnected_self_loop(self):
        report = self.report([scene(START), scene("isolated", dict(to="isolated"))])
        self.assertEqual(report["issues"]["review_cycles"], [["isolated", 0, "to", "isolated"]])
        self.assertEqual(report["issues"]["unreachable"], ["isolated"])

    def test_translation_requires_body_caption_and_live_timer(self):
        root = scene(START, dict(to="one", time_limit=2, timeout_to="two"), dict(to="two"))
        root["texts"].append(dict(lang="es", paragraphs="texto", choices=[" "]))
        first = scene("one")
        first["texts"].append(dict(lang="es", paragraphs="  ", choices=[]))
        second = scene("two")
        second["texts"].append(dict(lang="es", paragraphs="texto", choices=[]))
        report = self.report([root, first, second])
        self.assertEqual(report["coverage"]["es"]["reachable"], 1)
        self.assertEqual(report["coverage"]["es"]["translated_unreachable"], ["two"])
        self.assertEqual(report["issues"]["missing_text"], [["one", "es"]])
        self.assertEqual(report["issues"]["caption_count"], [[START, "es", 2, 1]])
        self.assertEqual(report["issues"]["blank_captions"], [[START, 0, "es"]])
        self.assertEqual(report["issues"]["translation_gaps"], [[START, 0, "to", "one", "es"]])
        self.assertEqual(self.report([root, first, second], locales=["en"])["issues"]["missing_text"], [])

    def test_incomplete_or_inconsistent_export_is_not_a_story_result(self):
        a, b = pages([scene(START), scene("end")], 1)
        for raw in [[a], [b, a], [a, a], [a, dict(b, items=[])], [a, dict(b, perPage=2)],
                    [a, dict(b, items=a["items"])], {"items": [], "page": 1}, [], "bad"]:
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                self.write("paragraphs", raw)
                audit(self.folder, START)

    def test_invalid_or_ambiguous_records(self):
        root = scene(START)
        for nodes in [[scene("other")], [root, root], [dict(root, chapter_id="none")],
                      [scene(START, dict(to=[1]))], [scene(START, dict(time_limit=-1))]]:
            with self.subTest(nodes=nodes), self.assertRaises(ValueError):
                self.report(nodes)

    def test_duplicate_language_rejected_regardless_of_body_or_order(self):
        root = scene(START)
        filled = root["texts"][0]
        blank = dict(filled, paragraphs=" ")
        other = dict(filled, lang="es")
        for first in (blank, filled):
            for last in (blank, filled):
                with self.subTest(first=first, last=last):
                    with self.assertRaisesRegex(ValueError, "duplicate language en"):
                        self.report([dict(root, texts=[first, other, last])])

    def test_cli_separates_pending_content_from_bad_input_and_omits_prose(self):
        cmd = [sys.executable, "scripts/check_story.py", str(self.folder), "--start", START]
        self.write("paragraphs", {"items": [scene(START)]})
        missing_start = subprocess.run(cmd[:-2], capture_output=True)
        self.assertEqual(missing_start.returncode, 2)
        self.assertIn(b"--start", missing_start.stderr)
        result = subprocess.run(cmd, capture_output=True, text=True)
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertNotIn("Synthetic body", result.stdout)
        self.assertEqual(json.loads(result.stdout)["issues"]["unclassified_stops"], [START])
        self.write("review", dict(endings=[START]))
        self.assertEqual(subprocess.run(cmd + ["--review", str(self.folder / "review.json")],
                                        capture_output=True).returncode, 0)
        (self.folder / "paragraphs.json").write_text('{"items":[')
        failed = subprocess.run(cmd, capture_output=True)
        self.assertEqual(failed.returncode, 2)
        self.assertEqual(failed.stdout, b"")


if __name__ == "__main__":
    unittest.main()
