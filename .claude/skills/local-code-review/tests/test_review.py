"""Standard-library tests for the review gate, the secret screen and the condensed PR comment.

Run from the repository root:
    python3 -m unittest discover -s .claude/skills/local-code-review/tests -v

Secret-like samples are assembled at runtime so this file never contains a credential-shaped literal.
"""

import argparse
import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "review.py"
_spec = importlib.util.spec_from_file_location("review", SCRIPT)
review = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(review)

QUOTE = '"'
SAMPLE_VALUE = "x" * 8 + "9" * 4  # 12 characters with a digit, not a real credential


def finding(severity, status, identifier="LR-900"):
    return {"id": identifier, "severity": severity, "status": status}


def report(findings=(), checks=(), levels=None):
    if levels is None:
        levels = {"developer": {"status": "complete"}}
    return {"findings": list(findings), "checks": list(checks), "levels": levels}


class GateTests(unittest.TestCase):
    def test_clean_report_passes(self):
        self.assertEqual(review.gate(report()), "passed")

    def test_open_or_accepted_blocking_findings_request_changes(self):
        for severity in ("P0", "P1", "P2"):
            for status in ("open", "accepted"):
                with self.subTest(severity=severity, status=status):
                    self.assertEqual(review.gate(report([finding(severity, status)])), "changes_requested")

    def test_resolved_or_dismissed_blocking_findings_do_not_block(self):
        for status in ("resolved", "dismissed"):
            with self.subTest(status=status):
                self.assertEqual(review.gate(report([finding("P2", status)])), "passed")

    def test_open_p3_is_advisory(self):
        self.assertEqual(review.gate(report([finding("P3", "open")])), "passed")

    def test_failed_check_requests_changes_even_without_findings(self):
        checks = [{"status": "failed", "command": "swift test", "detail": "1 failure"}]
        self.assertEqual(review.gate(report(checks=checks)), "changes_requested")

    def test_not_run_check_does_not_block(self):
        checks = [{"status": "not_run", "command": "swift build", "detail": "no toolchain"}]
        self.assertEqual(review.gate(report(checks=checks)), "passed")

    def test_incomplete_level_makes_result_incomplete(self):
        levels = {"developer": {"status": "complete"}, "senior": {"status": "incomplete"}}
        self.assertEqual(review.gate(report(levels=levels)), "incomplete")

    def test_blocking_finding_takes_precedence_over_incomplete_level(self):
        levels = {"developer": {"status": "incomplete"}}
        self.assertEqual(review.gate(report([finding("P1", "open")], levels=levels)), "changes_requested")


class SecretScreenTests(unittest.TestCase):
    def assertHit(self, line):
        self.assertTrue(review.secret_hits(line), msg=line[:40])

    def assertNoHit(self, line):
        self.assertEqual(review.secret_hits(line), [], msg=line[:40])

    def test_credential_assignments_are_case_insensitive_and_quote_agnostic(self):
        self.assertHit("API" + "_KEY=" + QUOTE + SAMPLE_VALUE + QUOTE)
        self.assertHit("DB_PASSWORD = " + QUOTE + SAMPLE_VALUE + QUOTE)
        self.assertHit("db_password: " + SAMPLE_VALUE)
        self.assertHit("{} = {}abc".format("client_secret", SAMPLE_VALUE))
        self.assertHit("OPENAI_API_KEY=" + SAMPLE_VALUE)

    def test_known_provider_shapes_are_matched(self):
        self.assertHit("key " + "=" + " " + "AKIA" + "ABCDEFGHIJKLMNOP")
        self.assertHit("-----BEGIN " + "RSA " + "PRIVATE KEY-----")

    def test_ordinary_identifiers_are_not_matched(self):
        self.assertNoHit("let token = makeToken()")
        self.assertNoHit("tokenizer = " + QUOTE + "bpe_vocab_file" + QUOTE)
        self.assertNoHit("password = os.environ[" + QUOTE + "PW" + QUOTE + "]")
        self.assertNoHit("{} = {}".format("secret_name", QUOTE + "example" + QUOTE))

    def test_hits_report_line_numbers_and_labels(self):
        text = "first line\n" + "{} = {}\n".format("DB_PASSWORD", QUOTE + SAMPLE_VALUE + QUOTE)
        self.assertEqual(review.secret_hits(text), [(2, "credential assignment")])

    def test_screen_text_refuses_without_printing_the_value(self):
        text = "ok\n" + "DB_PASSWORD = " + QUOTE + SAMPLE_VALUE + QUOTE
        with self.assertRaises(review.ReviewError) as caught:
            review.screen_text(text, "the PR comment")
        message = str(caught.exception)
        self.assertIn("line 2", message)
        self.assertIn("credential assignment", message)
        self.assertNotIn(SAMPLE_VALUE, message)

    def test_screen_text_accepts_clean_text(self):
        review.screen_text("## Local AI review\n\nNo findings recorded.", "the PR comment")


class CondensedCommentTests(unittest.TestCase):
    class Repo:
        marker = "<!-- local-review:test -->"

    def sample_round(self):
        return {
            "round": 1,
            "status": "passed",
            "findings": [dict(finding("P3", "open", "LR-901"), level="developer", file="a.swift", line=3,
                              title="Example advisory")],
            "checks": [{"status": "passed", "command": "unit", "detail": "ok"}],
            "limitations": ["Example limitation."],
            "levels": {},
            "snapshot": {
                "mode": "committed", "head": "a" * 40, "base_ref": "origin/main", "base_tip": "b" * 40,
                "merge_base": "b" * 40, "criteria_digest": "c" * 64,
            },
        }

    def test_condensed_comment_discloses_what_it_omits(self):
        text = review.condensed_summary(self.Repo(), [self.sample_round()], 123456)
        self.assertIn("This comment is condensed.", text)
        self.assertIn("Omitted from this comment:", text)
        self.assertIn("All Mermaid diagrams", text)
        self.assertIn("Latest status: passed", text)
        self.assertIn("- Criteria digest: " + "c" * 64, text)

    def test_condensed_comment_passes_the_secret_screen(self):
        text = review.condensed_summary(self.Repo(), [self.sample_round()], 123456)
        self.assertEqual(review.secret_hits(text), [])


def sample_round(status="passed", round_number=1):
    return {
        "round": round_number,
        "status": status,
        "findings": [dict(finding("P3", "open", "LR-901"), level="developer", file="a.swift", line=3,
                          title="Example advisory")],
        "checks": [{"status": "passed", "command": "unit", "detail": "ok"}],
        "limitations": ["Example limitation."],
        "levels": {},
        "snapshot": {
            "mode": "committed", "head": "a" * 40, "base_ref": "origin/main", "base_tip": "b" * 40,
            "merge_base": "b" * 40, "criteria_digest": "c" * 64,
        },
    }


def valid_report():
    levels = {
        name: {"status": "complete", "reason": "Covered.",
               "criteria": {key: {"status": "reviewed", "reason": "Inspected."} for key in level["criteria"]}}
        for name, level in review.LEVELS.items()
    }
    return {
        "summary": "Scoped test report.", "reviewer": "test",
        "levels": levels, "findings": [],
        "checks": [{"status": "passed", "command": "unit", "detail": "ok"}],
        "limitations": [], "visualization": {"decision": "No diagram needed.", "diagrams": []},
    }


class ValidateReportTests(unittest.TestCase):
    def test_valid_report_passes(self):
        review.validate_report(valid_report(), None)

    def test_missing_level_is_refused(self):
        report = valid_report()
        del report["levels"]["senior"]
        with self.assertRaises(review.ReviewError):
            review.validate_report(report, None)

    def test_incomplete_criterion_requires_incomplete_level(self):
        report = valid_report()
        report["levels"]["developer"]["criteria"]["code_quality"] = {"status": "incomplete", "reason": "Unread."}
        with self.assertRaises(review.ReviewError):
            review.validate_report(report, None)

    def test_accepted_finding_needs_disposition_evidence(self):
        report = valid_report()
        report["findings"] = [dict(finding("P3", "accepted"), level="developer", file="a.swift", line=3,
                                   title="Advisory", detail="d", evidence="e", suggestion="s")]
        with self.assertRaises(review.ReviewError):
            review.validate_report(report, None)

    def test_dropped_previous_finding_is_refused(self):
        previous = {"findings": [dict(finding("P2", "open", "LR-002"), level="developer", file="a.swift", line=3,
                                      title="t", detail="d", evidence="e", suggestion="s")]}
        with self.assertRaises(review.ReviewError) as caught:
            review.validate_report(valid_report(), previous)
        self.assertIn("LR-002 was dropped", str(caught.exception))

    def test_changed_previous_finding_is_refused(self):
        old = dict(finding("P2", "open", "LR-002"), level="developer", file="a.swift", line=3,
                   title="t", detail="d", evidence="e", suggestion="s")
        report = valid_report()
        report["findings"] = [dict(old, title="Quietly renamed")]
        with self.assertRaises(review.ReviewError) as caught:
            review.validate_report(report, {"findings": [old]})
        self.assertIn("Preserve original finding LR-002", str(caught.exception))


class ValidateVisualizationTests(unittest.TestCase):
    def diagram(self, **overrides):
        base = {
            "type": "flowchart", "title": "Path", "description": "Reviewed implementation.",
            "mermaid": "flowchart TD\n  A[\"Start\"] --> B[\"End\"]\n",
            "sources": [{"file": "Sources/A.swift", "line": 3}],
        }
        base.update(overrides)
        return base

    def test_valid_flowchart_passes(self):
        review.validate_visualization({"decision": "One path.", "diagrams": [self.diagram()]})

    def test_empty_decision_is_refused(self):
        with self.assertRaises(review.ReviewError):
            review.validate_visualization({"decision": "  ", "diagrams": []})

    def test_more_than_two_diagrams_is_refused(self):
        with self.assertRaises(review.ReviewError):
            review.validate_visualization({"decision": "x", "diagrams": [self.diagram()] * 3})

    def test_code_fences_are_refused(self):
        bad = self.diagram(mermaid="flowchart TD\n  A --> B\n" + "`" * 3)
        with self.assertRaises(review.ReviewError):
            review.validate_visualization({"decision": "x", "diagrams": [bad]})

    def test_absolute_source_path_is_refused(self):
        bad = self.diagram(sources=[{"file": "/etc/hosts", "line": 1}])
        with self.assertRaises(review.ReviewError):
            review.validate_visualization({"decision": "x", "diagrams": [bad]})


class PublicationPathTests(unittest.TestCase):
    """create_pr refusal and preview paths. Git and GitHub calls are stubbed; none are made."""

    class StubRepo:
        branch = "m1-second-part"
        marker = "<!-- local-review:test -->"
        root = Path(".")

        def __init__(self, rounds):
            self._rounds = rounds

        def history(self):
            return self._rounds

        def require_fresh(self, rounds, require_committed=False):
            return {"base_ref": "origin/main", "head": "a" * 40}

        def git(self, *args, env=None):
            if args[0] == "fetch":
                return ""
            if args[0] == "rev-parse":
                return "a" * 40
            raise AssertionError("unexpected git call: " + " ".join(args))

    def make_args(self, body_text, preview_file=None, allow_incomplete=False):
        handle = tempfile.NamedTemporaryFile("w", suffix=".md", delete=False, encoding="utf-8")
        handle.write(body_text)
        handle.close()
        return argparse.Namespace(title="Test PR", body_file=handle.name, remote="origin",
                                  allow_incomplete=allow_incomplete, draft=False, preview_file=preview_file)

    def no_github(self):
        return mock.patch.object(review, "gh_json", side_effect=AssertionError("gh called")), \
            mock.patch.object(review, "run", side_effect=AssertionError("gh or git run called"))

    def test_secret_in_body_is_refused_before_any_git_or_gh_call(self):
        args = self.make_args("Notes: " + "DB" + "_PASSWORD = " + '"' + "x" * 8 + "9999" + '"')
        gh, run = self.no_github()
        with gh, run, self.assertRaises(review.ReviewError) as caught:
            review.create_pr(self.StubRepo([sample_round()]), args)
        self.assertIn("the PR description", str(caught.exception))

    def test_unfinished_review_is_refused_without_explicit_allow(self):
        args = self.make_args("Clean body.")
        gh, run = self.no_github()
        with gh, run, self.assertRaises(review.ReviewError):
            review.create_pr(self.StubRepo([sample_round(status="changes_requested")]), args)

    def test_preview_writes_the_comment_and_stops_before_gh(self):
        preview = Path(tempfile.mkdtemp()) / "preview.md"
        args = self.make_args("Clean body.", preview_file=str(preview))
        gh, run = self.no_github()
        with mock.patch.object(review, "summary", return_value="## Clean comment\n"), gh, run:
            result = review.create_pr(self.StubRepo([sample_round()]), args)
        self.assertEqual(preview.read_text(encoding="utf-8"), "## Clean comment\n")
        self.assertFalse(result["condensed"])
        self.assertIn("no PR was created", result["note"])

    def test_oversize_history_previews_the_condensed_comment(self):
        preview = Path(tempfile.mkdtemp()) / "preview.md"
        args = self.make_args("Clean body.", preview_file=str(preview))
        gh, run = self.no_github()
        with mock.patch.object(review, "summary", return_value="x" * 70000), gh, run:
            result = review.create_pr(self.StubRepo([sample_round()]), args)
        self.assertTrue(result["condensed"])
        self.assertIn("This comment is condensed.", preview.read_text(encoding="utf-8"))

    def test_condensed_comment_still_over_budget_is_refused(self):
        args = self.make_args("Clean body.", preview_file=str(Path(tempfile.mkdtemp()) / "p.md"))
        gh, run = self.no_github()
        with mock.patch.object(review, "summary", return_value="x" * 70000), \
                mock.patch.object(review, "condensed_summary", return_value="y" * 70000), gh, run:
            with self.assertRaises(review.ReviewError) as caught:
                review.create_pr(self.StubRepo([sample_round()]), args)
        self.assertIn("still exceeds comment budget", str(caught.exception))


class ScreenSecretsTests(unittest.TestCase):
    """Working-tree screen over stubbed git plumbing. The sample credential is assembled at runtime."""

    def repo(self, changed_names):
        instance = review.Repository.__new__(review.Repository)
        instance.root = Path(".")
        instance.git = lambda *args, env=None: (
            "t" * 40 if args[0] == "rev-parse" else "".join(name + "\0" for name in changed_names)
        )
        return instance

    def blob(self, text_value, returncode=0):
        return subprocess.CompletedProcess(args=[], returncode=returncode,
                                           stdout=text_value.encode("utf-8"), stderr=b"")

    def test_secret_in_changed_file_is_refused_with_path_and_line(self):
        content = "let a = 1\n" + "DB" + "_PASSWORD = " + '"' + "x" * 8 + "9999" + '"\n'
        with mock.patch.object(review.subprocess, "run", return_value=self.blob(content)):
            with self.assertRaises(review.ReviewError) as caught:
                self.repo(["Config.swift"]).screen_secrets("t" * 40)
        self.assertIn("Config.swift:2", str(caught.exception))
        self.assertNotIn("x" * 8 + "9999", str(caught.exception))

    def test_clean_changed_file_passes(self):
        with mock.patch.object(review.subprocess, "run", return_value=self.blob("let a = 1\n")):
            self.repo(["Clean.swift"]).screen_secrets("t" * 40)

    def test_binary_file_is_skipped(self):
        content = "\0" + "DB" + "_PASSWORD = " + '"' + "x" * 8 + "9999" + '"'
        with mock.patch.object(review.subprocess, "run", return_value=self.blob(content)):
            self.repo(["image.bin"]).screen_secrets("t" * 40)

    def test_no_changed_files_passes(self):
        self.repo([]).screen_secrets("t" * 40)


if __name__ == "__main__":
    unittest.main()
