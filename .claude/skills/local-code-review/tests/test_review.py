"""Standard-library tests for the review gate, the secret screen and the condensed PR comment.

Run from the repository root:
    python3 -m unittest discover -s .claude/skills/local-code-review/tests -v

Secret-like samples are assembled at runtime so this file never contains a credential-shaped literal.
"""

import importlib.util
import unittest
from pathlib import Path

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
        self.assertHit("client_secret = " + SAMPLE_VALUE + "abc")
        self.assertHit("OPENAI_API_KEY=" + SAMPLE_VALUE)

    def test_known_provider_shapes_are_matched(self):
        self.assertHit("key " + "=" + " " + "AKIA" + "ABCDEFGHIJKLMNOP")
        self.assertHit("-----BEGIN " + "RSA " + "PRIVATE KEY-----")

    def test_ordinary_identifiers_are_not_matched(self):
        self.assertNoHit("let token = makeToken()")
        self.assertNoHit("tokenizer = " + QUOTE + "bpe_vocab_file" + QUOTE)
        self.assertNoHit("password = os.environ[" + QUOTE + "PW" + QUOTE + "]")
        self.assertNoHit("secret_name = " + QUOTE + "example" + QUOTE)

    def test_hits_report_line_numbers_and_labels(self):
        text = "first line\n" + "DB_PASSWORD = " + QUOTE + SAMPLE_VALUE + QUOTE + "\n"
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


if __name__ == "__main__":
    unittest.main()
