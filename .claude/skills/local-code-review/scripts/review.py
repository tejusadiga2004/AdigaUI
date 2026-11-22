#!/usr/bin/env python3
"""Commit-bound local review history and an explicit GitHub PR handoff."""

import argparse
import codecs
from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
import html
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import urlparse


LEVELS = {
    "developer": {
        "label": "Level 1 - Developer / Peer Review",
        "criteria": {
            "functional_correctness": "Functional correctness",
            "code_quality": "Code quality",
            "unit_tests": "Unit tests",
            "error_handling": "Error handling",
            "coding_standards": "Coding standards",
        },
    },
    "senior": {
        "label": "Level 2 - Senior Engineer / Technical Lead Review",
        "criteria": {
            "design_quality": "Design quality",
            "concurrency": "Concurrency",
            "performance": "Performance",
            "security": "Security",
            "integration_impact": "Integration impact",
            "regression_risks": "Regression risks",
        },
    },
    "architect": {
        "label": "Level 3 - Architect Review",
        "criteria": {
            "architectural_alignment": "Architectural alignment",
            "api_module_boundaries": "API and module boundaries",
            "cross_platform_compatibility": "Cross-platform compatibility",
            "backward_compatibility": "Backward compatibility",
            "scalability": "Scalability",
            "long_term_maintainability": "Long-term maintainability",
            "technical_debt": "Technical debt",
        },
    },
}
SEVERITIES = {"P0": "Critical", "P1": "High", "P2": "Medium", "P3": "Low"}
LEGACY_SEVERITIES = {"critical": "P0", "high": "P1", "medium": "P2", "low": "P3"}
FINDING_STATUSES = {"open", "resolved", "dismissed", "accepted"}
DIAGRAM_HEADERS = {
    "sequence": "sequenceDiagram",
    "flowchart": "flowchart",
    "class": "classDiagram",
    "component": "flowchart",
}
ORIGINAL_FIELDS = (
    "id", "severity", "level", "file", "line", "title", "detail", "evidence", "suggestion"
)
SKILL_DIR = Path(__file__).resolve().parents[1]
# Secret-like patterns screened before review content is pinned and before a PR body or comment is posted. Matches are
# reported by line number and pattern name only; the matched text is never printed or stored. This is a heuristic,
# not a complete secret scanner, and it is not a substitute for repository secret scanning.
#
# Credential keywords match in any case. A keyword may take a known suffix (`secretKey`, `apikeyvalue`) but not an
# arbitrary lowercase tail, so `tokenizer` does not match. A quoted value of 6+ characters matches, spaces included.
# An unquoted value of 8+ characters matches when it ends at whitespace, a comma, a semicolon or the line end, and
# it may not contain a dot, bracket, parenthesis or quote. That excludes `password = os.environ["PW"]`,
# `password = passwordProvider.get()` and `token = makeToken()`, while `Hunter2!Strong` and `ab12cd34` match.
CREDENTIAL_KEYWORD = (
    r"(?i:password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|account[_-]?key)"
)
CREDENTIAL_SUFFIX = r"(?:key|value|val|secret|token|pass|password|str|string)?(?![a-z])"
SECRET_PATTERNS = (
    ("private key block", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("AWS access key id", re.compile(r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b")),
    ("GitHub token", re.compile(r"\bgh[pousr]_[A-Za-z0-9]{36,}\b")),
    ("Slack token", re.compile(r"\bxox[baprs]-[A-Za-z0-9-]{10,}")),
    ("Google API key", re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b")),
    ("Stripe secret key", re.compile(r"\b(?:sk|rk)_(?:live|test)_[0-9A-Za-z]{16,}\b")),
    ("OpenAI or Anthropic key", re.compile(r"\bsk-(?:ant-|proj-)?[A-Za-z0-9_-]{20,}")),
    ("URL credentials", re.compile(r"\b[a-zA-Z][a-zA-Z0-9+.-]*://[^\s/:@]+:[^\s/@]{6,}@")),
    ("authorization header", re.compile(
        r"(?i:authorization)[\"']?\s*[:=]\s*[\"']?(?i:basic|bearer|token)\s+[A-Za-z0-9+/=._~-]{8,}"
    )),
    ("bearer token", re.compile(r"\b(?i:bearer)\s+[A-Za-z0-9._~+/=-]{20,}")),
    ("credential assignment", re.compile(
        r"\b[\w.-]*" + CREDENTIAL_KEYWORD + CREDENTIAL_SUFFIX + r"[\w.-]*"
        r"[\"']?\s*[:=]\s*"
        r"(?:\"[^\"\n]{6,}\"|'[^'\n]{6,}'|[^\s\"'`,;()\[\]{}.<>]{8,}(?=[\s,;]|$))"
    )),
)


def decode_for_screen(data):
    """Decodes a blob for the secret screen. Nothing is skipped: UTF-16 with a byte-order mark is decoded as UTF-16;
    other blobs with NUL bytes (UTF-16 without a mark, or stray NULs) have the NULs removed before UTF-8 decoding."""
    if data.startswith((codecs.BOM_UTF16_LE, codecs.BOM_UTF16_BE)):
        return data.decode("utf-16", errors="replace")
    if b"\0" in data:
        return data.replace(b"\0", b"").decode("utf-8", errors="replace")
    return data.decode("utf-8", errors="replace")


def secret_hits(text_value):
    """Returns (line number, pattern label) for each line of `text_value` that matches a secret pattern."""
    hits = []
    for number, line in enumerate(text_value.splitlines(), 1):
        for label, pattern in SECRET_PATTERNS:
            if pattern.search(line):
                hits.append((number, label))
                break
    return hits


def screen_text(text_value, what):
    """Refuses text that contains secret-like content. Reports line numbers and labels only."""
    hits = secret_hits(text_value)
    if hits:
        raise ReviewError(
            "Secret-like content in {}; nothing was published. Remove or redact the values (the screen does not "
            "print them), then retry: {}".format(
                what, "; ".join("line {} ({})".format(number, label) for number, label in hits[:20])
            )
        )


class ReviewError(Exception):
    pass


def run(args, cwd=None, input_text=None, env=None):
    result = subprocess.run(
        args, cwd=cwd, input=input_text, env=env, text=True, capture_output=True, check=False
    )
    if result.returncode:
        raise ReviewError(
            "{} failed: {}".format(args[0], result.stderr.strip() or result.stdout.strip())
        )
    return result.stdout.strip()


def read_json(path):
    with path.open(encoding="utf-8") as handle:
        return json.load(handle)


def timestamp():
    return datetime.now(timezone.utc).isoformat()


def text(value, label):
    if not isinstance(value, str) or not value.strip():
        raise ReviewError("{} must be a nonempty string".format(label))


def remote_name(value):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", value):
        raise ReviewError("Use a simple remote name, such as origin")
    return value


def render_text(value):
    # Keep report text from becoming HTML or an invisible comment marker.
    return html.escape(str(value), quote=False).replace("`", "&#96;")


class Repository:
    def __init__(self):
        self.root = Path(run(["git", "rev-parse", "--show-toplevel"]))
        self.branch = self.git("symbolic-ref", "--quiet", "--short", "HEAD")
        if self.branch == "main":
            raise ReviewError("Use a named feature branch, not main")
        store = Path(self.git("rev-parse", "--git-path", "local-review"))
        self.store = store if store.is_absolute() else self.root / store
        branch_key = hashlib.sha256(self.branch.encode()).hexdigest()
        self.path = self.store / (branch_key + ".json")
        self.marker = "<!-- local-review:{} -->".format(branch_key)

    def git(self, *args, env=None):
        git_env = dict(os.environ if env is None else env, GIT_OPTIONAL_LOCKS="0")
        return run(["git", *args], cwd=self.root, env=git_env)

    def git_path(self, name):
        path = Path(self.git("rev-parse", "--git-path", name))
        return path if path.is_absolute() else self.root / path

    def history(self):
        if not self.path.exists():
            return []
        data = read_json(self.path)
        if not isinstance(data, dict) or data.get("schema_version") != 1:
            raise ReviewError("Unsupported local history format")
        rounds = data.get("rounds")
        if not isinstance(rounds, list) or not rounds:
            raise ReviewError("Invalid local history: expected nonempty rounds")
        for item in rounds:
            for finding in item["findings"]:
                if finding["severity"] in LEGACY_SEVERITIES:
                    finding["severity"] = LEGACY_SEVERITIES[finding["severity"]]
        return rounds

    def clean(self):
        if self.git("status", "--porcelain", "--untracked-files=all"):
            raise ReviewError("Commit or remove your own uncommitted/untracked changes first")

    @contextmanager
    def locked(self):
        self.store.mkdir(parents=True, exist_ok=True)
        lock = self.path.with_suffix(".lock")
        try:
            fd = os.open(str(lock), os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        except FileExistsError as exc:
            raise ReviewError(
                "Another operation holds {}. If interrupted, verify no helper is running "
                "before removing this specific lock file.".format(lock)
            ) from exc
        try:
            with os.fdopen(fd, "w") as handle:
                handle.write(str(os.getpid()))
            yield
        finally:
            lock.unlink()

    def save(self, rounds):
        self.store.mkdir(parents=True, exist_ok=True)
        fd, name = tempfile.mkstemp(dir=self.store, prefix=".review-", suffix=".tmp")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as handle:
                json.dump({"schema_version": 1, "rounds": rounds}, handle, indent=2)
                handle.write("\n")
                handle.flush()
                os.fsync(handle.fileno())
            os.replace(name, self.path)
        finally:
            if os.path.exists(name):
                os.unlink(name)

    @contextmanager
    def temporary_index(self):
        self.store.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="index-", dir=self.store) as directory:
            path = Path(directory) / "index"
            original = self.git_path("index")
            if original.exists():
                shutil.copyfile(original, path)
            env = dict(os.environ, GIT_INDEX_FILE=str(path), GIT_LITERAL_PATHSPECS="1")
            yield env

    def working_tree(self, include_untracked):
        if self.git("ls-files", "--unmerged"):
            raise ReviewError("Resolve index conflicts before a working-tree review")
        if self.git("rev-parse", "--shared-index-path"):
            raise ReviewError("Split indexes are not supported in working-tree mode; use committed review")
        entries = self.git("ls-files", "-v", "-z").split("\0")
        if any(entry and (entry[0] == "S" or entry[0].islower()) for entry in entries):
            raise ReviewError("Working-tree mode cannot review skip-worktree or assume-unchanged files")
        staged = self.git("ls-files", "--stage", "-z").split("\0")
        if any(entry.startswith("160000 ") for entry in staged):
            raise ReviewError("Submodules are not supported in working-tree mode; use committed review")
        untracked = set(filter(None, self.git(
            "ls-files", "--others", "--exclude-standard", "-z"
        ).split("\0")))
        tracked = set(filter(None, self.git("ls-files", "--cached", "-z").split("\0")))
        selected = sorted(set(include_untracked))
        for name in selected:
            path = PurePosixPath(name)
            if (path.is_absolute() or ".." in path.parts or "\\" in name
                    or any(ord(char) < 32 for char in name)
                    or name not in untracked | tracked):
                raise ReviewError("Select an existing, nonignored repository-relative file: " + name)
        index = self.git_path("index")
        before = index.read_bytes() if index.exists() else None
        with self.temporary_index() as env:
            if before is None:
                self.git("read-tree", "--empty", env=env)
            # Only the private index is updated. Latest on-disk tracked content wins.
            if tracked:
                self.git("-c", "core.splitIndex=false", "-c", "core.fsmonitor=false",
                         "add", "-u", "--", ".", env=env)
            if selected:
                self.git("-c", "core.splitIndex=false", "-c", "core.fsmonitor=false",
                         "add", "--", *selected, env=env)
            tree = self.git("write-tree", env=env)
        after = index.read_bytes() if index.exists() else None
        if before != after:
            raise ReviewError("The developer index changed during snapshot capture; retry")
        return tree, selected, sorted(untracked - set(selected))

    def screen_secrets(self, tree):
        """Refuses a working-tree capture whose changed files contain secret-like text. Reads tree objects only."""
        head_tree = self.git("rev-parse", "HEAD^{tree}")
        changed = [
            name for name in self.git(
                "diff-tree", "-r", "-z", "--no-renames", "--diff-filter=ACMRT", "--name-only", head_tree, tree
            ).split("\0") if name
        ]
        problems = []
        for name in changed:
            result = subprocess.run(
                ["git", "show", "{}:{}".format(tree, name)], cwd=self.root, capture_output=True, check=False,
            )
            if result.returncode:
                raise ReviewError("Secret screen could not read " + name)
            for number, label in secret_hits(decode_for_screen(result.stdout)):
                problems.append("{}:{} ({})".format(name, number, label))
        if problems:
            raise ReviewError(
                "Secret-like content in working-tree files; nothing was pinned. Remove or redact the values "
                "(the screen does not print them), then retry: " + "; ".join(problems[:20])
            )

    def snapshot(self, base, previous_round, working_tree=False, include_untracked=None):
        if include_untracked and not working_tree:
            raise ReviewError("--include-untracked requires --working-tree")
        if not working_tree:
            self.clean()
        if self.git("symbolic-ref", "--quiet", "--short", "HEAD") != self.branch:
            raise ReviewError("Branch changed during the operation; retry on the intended branch")
        if not base.endswith("/main"):
            raise ReviewError("This bundle requires <remote>/main as the review base")
        remote_name(base[:-5])
        head = self.git("rev-parse", "--verify", "HEAD^{commit}")
        base_tip = self.git("rev-parse", "--verify", "refs/remotes/" + base + "^{commit}")
        merge_base = self.git("merge-base", head, base_tip)
        tree = None
        if working_tree:
            tree, selected, excluded = self.working_tree(include_untracked or [])
            if (tree, selected, excluded) != self.working_tree(include_untracked or []):
                raise ReviewError("Working-tree content changed during snapshot capture; retry")
            self.screen_secrets(tree)
        if head == merge_base and (
            not working_tree or tree == self.git("rev-parse", head + "^{tree}")
        ):
            raise ReviewError("No feature commits to review against this base")
        digest = hashlib.sha256()
        for path, required in [
            (SKILL_DIR / "references" / "criteria.md", True),
            (self.root / ".github" / "local-review-criteria.md", False),
        ]:
            if path.is_symlink():
                raise ReviewError("Review criteria must not be symbolic links: {}".format(path))
            payload = path.read_bytes() if required or path.exists() else b""
            digest.update(len(payload).to_bytes(8, "big"))
            digest.update(payload)
        snapshot = {
            "branch": self.branch,
            "head": head,
            "base_ref": base,
            "base_tip": base_tip,
            "merge_base": merge_base,
            "criteria_digest": digest.hexdigest(),
            "previous_round": previous_round,
        }
        if working_tree:
            if (self.git("rev-parse", "HEAD") != head
                    or self.git("symbolic-ref", "--quiet", "--short", "HEAD") != self.branch):
                raise ReviewError("HEAD or branch changed during snapshot capture; retry")
            snapshot.update(
                mode="working-tree", tree=tree, included_untracked=selected,
                excluded_untracked=excluded,
            )
            # Keep snapshot objects reachable without creating commits or changing HEAD.
            self.git("update-ref", "refs/local-review/{}/{}".format(self.path.stem, tree), tree)
        return snapshot

    def snapshot_like(self, reviewed, previous_round):
        mode = reviewed.get("mode", "committed")
        if mode not in {"committed", "working-tree"}:
            raise ReviewError("Unknown snapshot mode")
        return self.snapshot(
            reviewed["base_ref"], previous_round, working_tree=mode == "working-tree",
            include_untracked=reviewed.get("included_untracked", []),
        )

    def require_fresh(self, rounds, require_committed=False):
        if not rounds:
            raise ReviewError("No local review exists; run local-code-review first")
        latest = rounds[-1]
        reviewed = latest["snapshot"]
        binding = latest.get("binding")
        if reviewed.get("mode") == "working-tree" and not binding and require_committed:
            raise ReviewError("Working-tree review is not bound to a commit; commit the reviewed content and run bind")
        expected = binding["snapshot"] if binding else reviewed
        actual = self.snapshot_like(expected, len(rounds) - 1)
        if actual != expected:
            raise ReviewError("Review is stale: HEAD, branch, base, or criteria changed; review again")
        if binding:
            self.validate_binding(reviewed, actual)
        validate_report(latest, None)
        return actual

    def validate_binding(self, reviewed, committed):
        if reviewed.get("mode") != "working-tree" or committed.get("mode", "committed") != "committed":
            raise ReviewError("Only a working-tree review can be bound to a committed snapshot")
        if any(reviewed[key] != committed[key] for key in (
            "branch", "base_ref", "base_tip", "merge_base", "criteria_digest", "previous_round"
        )):
            raise ReviewError("Review is stale: branch, base, or criteria changed; review again")
        if self.git("rev-parse", committed["head"] + "^{tree}") != reviewed["tree"]:
            raise ReviewError("Committed content differs from the reviewed tree; review again")
        if self.git("merge-base", reviewed["head"], committed["head"]) != reviewed["head"]:
            raise ReviewError("Commit history was rewritten after review; review again")

    def bind(self):
        rounds = self.history()
        if not rounds or rounds[-1]["snapshot"].get("mode") != "working-tree":
            raise ReviewError("The latest round must be a working-tree review to bind")
        if rounds[-1].get("binding"):
            self.require_fresh(rounds, require_committed=True)
            return rounds[-1]["binding"]
        reviewed = rounds[-1]["snapshot"]
        committed = self.snapshot(reviewed["base_ref"], len(rounds) - 1)
        self.validate_binding(reviewed, committed)
        validate_report(rounds[-1], None)
        binding = {"snapshot": committed, "bound_at": timestamp()}
        rounds[-1]["binding"] = binding
        self.save(rounds)
        return binding

    def export(self, snapshot):
        if self.snapshot_like(snapshot, snapshot["previous_round"]) != snapshot:
            raise ReviewError("Snapshot changed; take a new snapshot before exporting")
        target = snapshot.get("tree", snapshot["head"])
        directory = Path(tempfile.mkdtemp(prefix="local-review-code-"))
        try:
            with self.temporary_index() as env:
                self.git("read-tree", target, env=env)
                self.git("checkout-index", "--all", "--prefix=" + str(directory) + os.sep, env=env)
        except (ReviewError, OSError):
            shutil.rmtree(directory)
            raise
        return {
            "directory": str(directory), "review_target": target,
            "note": "Snapshot-only files; no .git metadata, ignored files, or excluded untracked files.",
        }

    def record(self, report):
        if not isinstance(report, dict):
            raise ReviewError("Report must be a JSON object")
        rounds = self.history()
        snapshot = report.get("snapshot")
        if not isinstance(snapshot, dict) or not isinstance(snapshot.get("base_ref"), str):
            raise ReviewError("Report requires a snapshot object from the snapshot command")
        if snapshot != self.snapshot_like(snapshot, len(rounds)):
            raise ReviewError("Review snapshot or parent round changed; take a new snapshot")
        validate_report(report, rounds[-1] if rounds else None)
        for diagram in report["visualization"]["diagrams"]:
            for source in diagram["sources"]:
                target = snapshot.get("tree", snapshot["head"])
                kind = self.git("cat-file", "-t", target + ":" + source["file"])
                if kind != "blob":
                    raise ReviewError("Diagram source must be a tracked file: " + source["file"])
        # Never accept a model-supplied status or round number.
        saved = {
            key: report[key] for key in
            ("snapshot", "summary", "reviewer", "levels", "findings", "checks", "limitations",
             "visualization")
        }
        saved.update(round=len(rounds) + 1, recorded_at=timestamp(), status=gate(report))
        self.save([*rounds, saved])
        return saved

    def stop(self, reason):
        text(reason, "Stop reason")
        rounds = self.history()
        if not rounds:
            raise ReviewError("No recorded review to stop")
        # Stopping a stale review is allowed, but never makes it publishable.
        rounds[-1]["status"] = "stopped"
        rounds[-1]["stop_reason"] = reason
        rounds[-1]["stopped_at"] = timestamp()
        self.save(rounds)


def validate_report(report, previous):
    for key in ("summary", "reviewer"):
        text(report.get(key), key)
    levels = report.get("levels")
    if not isinstance(levels, dict) or set(levels) != set(LEVELS):
        raise ReviewError("Exactly developer, senior, and architect review levels are required")
    for name, level in levels.items():
        if not isinstance(level, dict) or level.get("status") not in {
            "complete", "incomplete"
        }:
            raise ReviewError("Invalid review level status: {}".format(name))
        text(level.get("reason"), name + " reason")
        criteria = level.get("criteria")
        if not isinstance(criteria, dict) or set(criteria) != set(LEVELS[name]["criteria"]):
            raise ReviewError("All required criteria must be recorded for level " + name)
        for key, result in criteria.items():
            if not isinstance(result, dict) or result.get("status") not in {
                "reviewed", "not_applicable", "incomplete"
            }:
                raise ReviewError("Invalid criterion status: {}.{}".format(name, key))
            text(result.get("reason"), "{}.{} reason".format(name, key))
            if result["status"] == "incomplete" and level["status"] != "incomplete":
                raise ReviewError("Incomplete criteria require an incomplete review level: " + name)
    for key in ("findings", "checks", "limitations"):
        if not isinstance(report.get(key), list):
            raise ReviewError("{} must be an array".format(key))
    for limitation in report["limitations"]:
        text(limitation, "limitation")
    if not report["checks"] and not report["limitations"]:
        raise ReviewError("Explain absent checks in limitations")
    ids = set()
    for finding in report["findings"]:
        if not isinstance(finding, dict):
            raise ReviewError("Each finding must be an object")
        for key in ORIGINAL_FIELDS:
            if key != "line":
                text(finding.get(key), "Finding " + key)
        if not re.fullmatch(r"LR-[0-9]{3,}", finding["id"]) or finding["id"] in ids:
            raise ReviewError("Finding IDs must be unique LR-001-style identifiers")
        ids.add(finding["id"])
        if finding["severity"] not in SEVERITIES:
            raise ReviewError("Finding severity must be P0, P1, P2, or P3")
        if finding["level"] not in LEVELS or finding.get("status") not in FINDING_STATUSES:
            raise ReviewError("Invalid finding level or status")
        if type(finding.get("line")) is not int or finding["line"] < 1:
            raise ReviewError("Finding line must be a positive integer")
        if finding["status"] != "open":
            text(finding.get("disposition_evidence"), "Finding disposition_evidence")
    if previous:
        current = {item["id"]: item for item in report["findings"]}
        for old in previous["findings"]:
            new = current.get(old["id"])
            if new is None:
                raise ReviewError("Previous finding {} was dropped".format(old["id"]))
            # Retired Staff findings must move to a current level in the new round.
            legacy_reassignment = old["level"] == "staff" and new["level"] in {"senior", "architect"}
            preserved = [
                key for key in ORIGINAL_FIELDS if key != "level" or not legacy_reassignment
            ]
            if any(new[key] != old[key] for key in preserved):
                raise ReviewError(
                    "Preserve original finding {}; add disposition evidence instead".format(old["id"])
                )
    for check in report["checks"]:
        if not isinstance(check, dict) or check.get("status") not in {
            "passed", "failed", "not_run"
        }:
            raise ReviewError("Invalid check status")
        text(check.get("command"), "Check command")
        text(check.get("detail"), "Check detail")
    validate_visualization(report.get("visualization"))


def validate_visualization(visualization):
    if not isinstance(visualization, dict):
        raise ReviewError("Report requires a visualization decision and diagrams array")
    text(visualization.get("decision"), "Visualization decision")
    diagrams = visualization.get("diagrams")
    if not isinstance(diagrams, list) or len(diagrams) > 2:
        raise ReviewError("Visualization must contain zero, one, or two diagrams")
    for diagram in diagrams:
        if not isinstance(diagram, dict) or diagram.get("type") not in DIAGRAM_HEADERS:
            raise ReviewError("Diagram type must be sequence, flowchart, class, or component")
        for key in ("title", "description", "mermaid"):
            text(diagram.get(key), "Diagram " + key)
        code = diagram["mermaid"].strip()
        header = DIAGRAM_HEADERS[diagram["type"]]
        first = code.splitlines()[0].strip()
        valid_header = (
            re.fullmatch(r"flowchart\s+(TB|TD|BT|RL|LR)", first)
            if header == "flowchart" else first == header
        )
        if not valid_header or len(code.splitlines()) < 2:
            raise ReviewError("Mermaid header must match the diagram type and include a body")
        if len(code.splitlines()) > 80 or len(code) > 8000:
            raise ReviewError("Keep each Mermaid diagram within 80 lines and 8000 characters")
        if ("`" in code or "~" in code or "%%" in code
                or re.search(r"<[A-Za-z/!]|https?://|javascript:|^\s*(click|link)\b",
                             code, re.IGNORECASE | re.MULTILINE)):
            raise ReviewError("Use plain Mermaid without fences, directives, HTML, or links")
        sources = diagram.get("sources")
        if not isinstance(sources, list) or not sources:
            raise ReviewError("Each diagram requires source file/line references")
        for source in sources:
            if not isinstance(source, dict):
                raise ReviewError("Diagram source must contain file and line")
            text(source.get("file"), "Diagram source file")
            path = PurePosixPath(source["file"])
            if (path.is_absolute() or ".." in path.parts or str(path) == "."
                    or "\\" in source["file"]
                    or any(ord(char) < 32 for char in source["file"])):
                raise ReviewError("Diagram source must be a repository-relative file path")
            if type(source.get("line")) is not int or source["line"] < 1:
                raise ReviewError("Diagram source line must be a positive integer")


def gate(report):
    if any(check["status"] == "failed" for check in report["checks"]):
        return "changes_requested"
    if any(item["severity"] in {"P0", "P1", "P2"} and item["status"] in {"open", "accepted"}
           for item in report["findings"]):
        return "changes_requested"
    if any(level["status"] == "incomplete" for level in report["levels"].values()):
        return "incomplete"
    return "passed"


def final_summary_table(latest, current):
    status = latest["status"]
    snapshot = latest["snapshot"]
    working = snapshot.get("mode") == "working-tree"
    pending_binding = working and not latest.get("binding")
    requirements = []
    coverage_rows = []
    if not current:
        requirements.append("Run a fresh review; the recorded code/base/criteria result is not current.")
    for finding in latest["findings"]:
        if finding["severity"] in {"P0", "P1", "P2"} and finding["status"] in {"open", "accepted"}:
            requirements.append("Resolve or technically dismiss {} ({} {}, {}): {}.".format(
                finding["id"], finding["severity"], SEVERITIES[finding["severity"]],
                finding["status"], finding["title"],
            ))
    for check in latest["checks"]:
        if check["status"] == "failed":
            requirements.append("Fix and rerun failed check: " + check["command"] + ".")
    for name in dict.fromkeys([*LEVELS, *latest["levels"]]):
        policy = LEVELS.get(name)
        label = policy["label"] if policy else name
        level = latest["levels"].get(name)
        if level is None:
            coverage_rows.append((label, "No coverage recorded", "Run this review level.", "Not recorded"))
            continue
        criteria = level.get("criteria", {})
        level_actions = []
        gaps = [
            (key, criterion) for key, criterion in criteria.items()
            if criterion["status"] == "incomplete"
        ]
        for key, criterion in gaps:
            title = policy["criteria"].get(key, key) if policy else key
            level_actions.append("Complete {} / {}: {}.".format(label, title, criterion["reason"]))
        if level["status"] == "incomplete" and not gaps:
            level_actions.append("Complete {}: {}.".format(label, level["reason"]))
        requirements.extend(level_actions)
        if policy:
            required = policy["criteria"]
            counts = {
                state: sum(criteria[key]["status"] == state for key in required if key in criteria)
                for state in ("reviewed", "not_applicable", "incomplete")
            }
            missing = len(set(required) - set(criteria))
            coverage = "{} reviewed; {} not applicable; {} incomplete; {} missing ({} required)".format(
                counts["reviewed"], counts["not_applicable"], counts["incomplete"], missing, len(required)
            )
            if missing:
                level_actions.append("Run a fresh review covering the missing criteria.")
        else:
            coverage = "Legacy level; current criterion coverage not recorded"
            level_actions.append("Run all current review levels.")
        blockers = sum(
            finding["level"] == name and finding["severity"] in {"P0", "P1", "P2"}
            and finding["status"] in {"open", "accepted"} for finding in latest["findings"]
        )
        coverage_rows.append((
            label, coverage, "\n".join(level_actions) or "None for criterion coverage.",
            "{}; {} blocking findings{}".format(
                level["status"], blockers, "; recorded result only" if not current else ""
            ),
        ))
    if status == "stopped":
        requirements.append("Resume review and record a completed round; stopping is not approval.")
    elif requirements and current:
        requirements.append("Record another review round after addressing these requirements.")
    if not requirements:
        requirements.append("None for the local review gate; validation limitations remain disclosed below.")
    if pending_binding:
        requirements.append("For PR publication, commit the exact reviewed content and bind it.")

    verdict = {
        "passed": "Passed locally" if pending_binding else "Passed",
        "changes_requested": "Changes required",
        "incomplete": "Incomplete",
        "stopped": "Stopped - not approved",
    }[status] if current else "Not current"
    review_status = status + ("; current" if current else "; recorded result is stale or invalid")
    if pending_binding:
        review_status += "; working-tree commit binding pending"
    elif latest.get("binding"):
        review_status += "; bound to commit"

    def cell(value):
        return render_text(value).replace("|", "&#124;").replace("\r", "").replace("\n", "<br>")

    rows = [("Overall", verdict, "\n".join(requirements), review_status)]
    revision = "tree " + snapshot["tree"] if working else "commit " + snapshot["head"]
    rows.append((
        "Review snapshot",
        "Round {}; branch {}; {}; base {}".format(
            latest["round"], snapshot["branch"], revision, snapshot["base_ref"]
        ),
        "None." if current else "Review the current code/base/criteria again.",
        ("Current" if current else "Stale or invalid") + "; recorded " + latest["recorded_at"],
    ))
    for severity, label in SEVERITIES.items():
        findings = [finding for finding in latest["findings"] if finding["severity"] == severity]
        counts = {
            state: sum(finding["status"] == state for finding in findings)
            for state in ("open", "accepted", "resolved", "dismissed")
        }
        pending = [
            finding["id"] for finding in findings if finding["status"] in {"open", "accepted"}
        ]
        advisory = severity == "P3"
        action = (
            ("Optional improvements: " if advisory else "Resolve or technically dismiss: ")
            + ", ".join(pending)
        ) if pending else "None."
        rows.append((
            severity + " - " + label,
            "{} open; {} accepted; {} resolved; {} dismissed".format(
                counts["open"], counts["accepted"], counts["resolved"], counts["dismissed"]
            ),
            action,
            "Advisory only" if advisory else "{} blocking findings".format(len(pending)),
        ))
    rows.extend(coverage_rows)
    check_counts = {
        state: sum(check["status"] == state for check in latest["checks"])
        for state in ("passed", "failed", "not_run")
    }
    check_actions = [
        "Fix and rerun: " + check["command"] for check in latest["checks"] if check["status"] == "failed"
    ] + [
        "Disclosed, not run: {} ({})".format(check["command"], check["detail"])
        for check in latest["checks"] if check["status"] == "not_run"
    ]
    check_status = (
        "Failed" if check_counts["failed"] else
        "Not fully run" if check_counts["not_run"] else
        "Passed" if latest["checks"] else "Not run"
    )
    if not current:
        check_status += "; recorded result only"
    rows.append((
        "Validation checks",
        "{} passed; {} failed; {} not run".format(
            check_counts["passed"], check_counts["failed"], check_counts["not_run"]
        ),
        "\n".join(check_actions) or (
            "None." if latest["checks"] else "See limitations; no commands were recorded."
        ),
        check_status,
    ))
    rows.append((
        "Limitations", "{} recorded".format(len(latest["limitations"])),
        "\n".join(latest["limitations"]) or "None recorded.",
        "Disclosed gaps" if latest["limitations"] else "None recorded",
    ))
    if not current or status != "passed":
        handoff = ("Normal handoff blocked", "Satisfy a current local review gate before normal PR handoff.")
    elif pending_binding:
        handoff = ("Commit binding pending", "Commit exactly the reviewed tree, then run bind.")
    else:
        handoff = (
            "Local review prerequisites satisfied",
            "Developer pushes; create-reviewed-pr verifies the remote branch and refreshed main.",
        )
    binding = (
        "\nRecorded bound commit: " + latest["binding"]["snapshot"]["head"]
        if latest.get("binding") else ""
    )
    rows.append(("PR handoff", handoff[0], handoff[1] + binding, "Remote checks pending; not merge approval"))
    lines = [
        "### Final review summary", "",
        "| Area | Verdict / result | Required to pass the review / next action | Review status |",
        "| --- | --- | --- | --- |",
    ]
    lines.extend("| {} |".format(" | ".join(cell(value) for value in row)) for row in rows)
    return lines


def summary(repo, rounds):
    if not rounds:
        raise ReviewError("No local review exists")
    current = True
    try:
        repo.require_fresh(rounds)
        if rounds[-1].get("binding"):
            freshness = "Reviewed working-tree content matches the bound commit, cached base, and criteria."
        elif rounds[-1]["snapshot"].get("mode") == "working-tree":
            freshness = "Matches current working-tree snapshot, cached base, and criteria. Not yet bound to a commit."
        else:
            freshness = "Matches current local HEAD, cached base, and criteria."
    except ReviewError as exc:
        current = False
        freshness = "NOT CURRENT: " + str(exc)
    lines = [
        repo.marker, "## Local AI review", "",
        "**Latest status: {}**".format(rounds[-1]["status"]), "",
        render_text(freshness), "",
        "Self-reported local AI review; not a human approval or signed attestation.",
        "Publication checks the remote branch and refreshed main before posting.", "",
        "### All review runs", "",
        "**Total recorded runs: {}**".format(len(rounds)), "",
        "| Run | Reviewed revision | Result | Open | Resolved | Dismissed | Accepted |",
        "| --- | --- | --- | --- | --- | --- | --- |",
    ]
    for item in rounds:
        counts = {
            status: sum(finding["status"] == status for finding in item["findings"])
            for status in ("open", "resolved", "dismissed", "accepted")
        }
        snap = item["snapshot"]
        revision = "tree " + snap["tree"] if snap.get("mode") == "working-tree" else snap["head"]
        lines.append("| {} | {} | {} | {} | {} | {} | {} |".format(
            item["round"], revision, item["status"],
            counts["open"], counts["resolved"], counts["dismissed"], counts["accepted"]
        ))
    lines.append("")
    lines += ["### Diagrams - latest reviewed revision only", ""]
    latest = rounds[-1]
    visualization = latest.get("visualization")
    if not current:
        lines += ["Diagrams omitted because the latest review is not current; review again.", ""]
    elif visualization is None:
        lines += ["Diagram decision not recorded in this legacy round; review again.", ""]
    else:
        validate_visualization(visualization)
        snap = latest["snapshot"]
        working = snap.get("mode") == "working-tree"
        revision_label = "Reviewed tree: " if working else "Reviewed commit: "
        lines += [
            revision_label + (snap["tree"] if working else snap["head"]), "",
            render_text(visualization["decision"]), "",
        ]
        if latest.get("binding"):
            lines += ["Bound commit: " + latest["binding"]["snapshot"]["head"], ""]
        if not visualization["diagrams"]:
            lines += ["No diagram selected for this revision.", ""]
        for diagram in visualization["diagrams"]:
            lines += [
                "#### " + render_text(diagram["title"]), "",
                render_text(diagram["description"]), "",
                "```mermaid", diagram["mermaid"].strip(), "```", "",
                "**Sources at reviewed {}:**".format("tree" if working else "commit"),
            ]
            for source in diagram["sources"]:
                lines.append("- {}:{}".format(render_text(source["file"]), source["line"]))
            lines.append("")
    for item in rounds:
        snap = item["snapshot"]
        lines += [
            "### Round {}: {}".format(item["round"], item["status"]), "",
            render_text(item["summary"]), "",
            "- Reviewer: " + render_text(item["reviewer"]),
            "- Recorded: " + render_text(item["recorded_at"]),
            "- Branch: " + render_text(snap["branch"]),
            "- HEAD: " + render_text(snap["head"]),
            "- Base: {} at {}".format(render_text(snap["base_ref"]), snap["base_tip"]),
            "- Merge base: " + snap["merge_base"],
            "- Criteria SHA256: " + snap["criteria_digest"], "",
        ]
        if snap.get("mode") == "working-tree":
            lines += [
                "- Review mode: working-tree (HEAD above is the starting commit, not the reviewed code)",
                "- Reviewed tree: " + snap["tree"],
                "- Explicitly included new files: " + (
                    ", ".join(render_text(path) for path in snap["included_untracked"]) or "None"
                ),
                "- Excluded untracked files: " + (
                    ", ".join(render_text(path) for path in snap["excluded_untracked"]) or "None"
                ),
            ]
            if item.get("binding"):
                lines += [
                    "- Bound commit: " + item["binding"]["snapshot"]["head"],
                    "- Bound at: " + render_text(item["binding"]["bound_at"]),
                ]
            else:
                lines.append("- Commit binding: pending; not eligible for PR publication")
            lines.append("")
        for name in [*LEVELS, "staff"]:
            if name not in item["levels"]:
                continue
            lens = item["levels"][name]
            label = LEVELS[name]["label"] if name in LEVELS else "Staff Engineer (legacy)"
            lines.append("- {}: {} - {}".format(
                label, lens["status"], render_text(lens["reason"])
            ))
            if "criteria" not in lens:
                lines.append(
                    "  - Criterion coverage not recorded (legacy format; fresh review required)."
                )
            for key, result in lens.get("criteria", {}).items():
                criterion = LEVELS[name]["criteria"].get(key, key) if name in LEVELS else key
                lines.append("  - {}: {} - {}".format(
                    render_text(criterion), result["status"], render_text(result["reason"])
                ))
        lines += ["", "**Findings**", ""]
        if not item["findings"]:
            lines += ["No findings recorded.", ""]
        for finding in item["findings"]:
            lines += [
                "- {} [{} {} / {} / {}] {}:{} - {}".format(
                    finding["id"], finding["severity"], SEVERITIES[finding["severity"]],
                    finding["level"], finding["status"],
                    render_text(finding["file"]), finding["line"], render_text(finding["title"])
                ),
                "  - Scenario: " + render_text(finding["detail"]),
                "  - Evidence: " + render_text(finding["evidence"]),
                "  - Suggested fix: " + render_text(finding["suggestion"]),
            ]
            if finding["status"] != "open":
                lines.append("  - Disposition: " + render_text(finding["disposition_evidence"]))
        lines += ["", "**Checks**", ""]
        if not item["checks"]:
            lines.append("No checks run; see limitations.")
        for check in item["checks"]:
            lines.append("- {}: {} - {}".format(
                check["status"], render_text(check["command"]), render_text(check["detail"])
            ))
        lines += ["", "**Limitations**", ""]
        lines += [("- " + render_text(value)) for value in item["limitations"]] or ["None recorded."]
        if item.get("stop_reason"):
            lines += ["", "**Developer stopped:** " + render_text(item["stop_reason"])]
        lines.append("")
    lines += final_summary_table(latest, current)
    return "\n".join(lines)


def condensed_summary(repo, rounds, full_bytes):
    """Short PR comment used when the full history exceeds the comment budget.

    It keeps the all-runs table, the latest round's coverage, findings, checks and limitations,
    and says plainly what is omitted from the comment.
    """
    latest = rounds[-1]
    lines = [
        repo.marker, "## Local AI review (condensed)", "",
        "**Latest status: {}**".format(latest["status"]), "",
        "This comment is condensed. The complete local review history ({:,} bytes) exceeds the comment size limit "
        "and is kept in the local review record, not posted here. Run `review.py summary` in the reviewing checkout "
        "to read it.".format(full_bytes),
        "",
        "Omitted from this comment:",
        "- Every run's narrative summary, finding detail, finding evidence and disposition evidence. Earlier "
        "runs' findings appear only as the counts in the table below.",
        "- Every run's criterion reasons and level narratives. Only the latest run's criterion statuses appear.",
        "- Checks and limitations from earlier runs, and every run's stop reason.",
        "- Earlier runs' criteria and snapshot digests, and the freshness line.",
        "- All Mermaid diagrams and the diagram-selection decisions.",
        "",
        "Self-reported local AI review; not a human approval or signed attestation.", "",
        "### All review runs", "",
        "**Total recorded runs: {}**".format(len(rounds)), "",
        "| Run | Reviewed revision | Result | Open | Resolved | Dismissed | Accepted |",
        "| --- | --- | --- | --- | --- | --- | --- |",
    ]
    for item in rounds:
        counts = {
            status: sum(finding["status"] == status for finding in item["findings"])
            for status in ("open", "resolved", "dismissed", "accepted")
        }
        snap = item["snapshot"]
        revision = "tree " + snap["tree"] if snap.get("mode") == "working-tree" else snap["head"]
        lines.append("| {} | {} | {} | {} | {} | {} | {} |".format(
            item["round"], revision, item["status"],
            counts["open"], counts["resolved"], counts["dismissed"], counts["accepted"]
        ))
    snap = latest["snapshot"]
    lines += ["", "### Latest run", ""]
    if snap.get("mode") == "working-tree":
        lines.append("- Reviewed tree: " + snap["tree"])
        if latest.get("binding"):
            lines.append("- Bound commit: " + latest["binding"]["snapshot"]["head"])
        else:
            lines.append("- Commit binding: pending")
    else:
        lines.append("- Reviewed commit: " + snap["head"])
    lines += [
        "- Mode: " + snap.get("mode", "committed"),
        "- Base: {} (tip {}, merge base {})".format(snap["base_ref"], snap["base_tip"], snap["merge_base"]),
        "- Criteria digest: " + snap["criteria_digest"],
    ]
    if snap.get("mode") == "working-tree":
        included = ", ".join(snap.get("included_untracked", [])) or "none"
        excluded = ", ".join(snap.get("excluded_untracked", [])) or "none"
        lines += ["- Included untracked files: " + included, "- Excluded untracked files: " + excluded]
    lines.append("")
    for name in LEVELS:
        if name not in latest["levels"]:
            continue
        lens = latest["levels"][name]
        lines.append("- {}: {}".format(LEVELS[name]["label"], lens["status"]))
        for key, result in lens.get("criteria", {}).items():
            criterion = LEVELS[name]["criteria"].get(key, key)
            lines.append("  - {}: {}".format(render_text(criterion), result["status"]))
    lines += ["", "**Findings (latest run; detail omitted here)**", ""]
    if not latest["findings"]:
        lines += ["No findings recorded.", ""]
    for finding in latest["findings"]:
        lines.append("- {} [{} {} / {} / {}] {}:{} - {}".format(
            finding["id"], finding["severity"], SEVERITIES[finding["severity"]],
            finding["level"], finding["status"],
            render_text(finding["file"]), finding["line"], render_text(finding["title"])
        ))
    lines += ["", "**Checks (latest run)**", ""]
    if not latest["checks"]:
        lines.append("No checks run; see limitations.")
    for check in latest["checks"]:
        lines.append("- {}: {} - {}".format(
            check["status"], render_text(check["command"]), render_text(check["detail"])
        ))
    lines += ["", "**Limitations (latest run)**", ""]
    lines += [("- " + render_text(value)) for value in latest["limitations"]] or ["None recorded."]
    lines.append("")
    return "\n".join(lines)


def gh_json(args, cwd, payload=None):
    output = run(
        ["gh", *args], cwd=cwd,
        input_text=json.dumps(payload) if payload is not None else None
    )
    return json.loads(output)


def create_pr(repo, args):
    rounds = repo.history()
    reviewed = repo.require_fresh(rounds, require_committed=True)
    remote = remote_name(args.remote)
    if reviewed["base_ref"] != remote + "/main":
        raise ReviewError("PR remote must match the reviewed base remote")
    if rounds[-1]["status"] != "passed" and not args.allow_incomplete:
        raise ReviewError("Unfinished review: explicit approval and --allow-incomplete required")
    text(args.title, "PR title")
    body = Path(args.body_file).read_text(encoding="utf-8")
    text(body, "PR body")
    screen_text(body, "the PR description")
    repo.git(
        "fetch", "--no-tags", remote,
        "+refs/heads/main:refs/remotes/{}/main".format(remote),
        "+refs/heads/{}:refs/remotes/{}/{}".format(repo.branch, remote, repo.branch)
    )
    reviewed = repo.require_fresh(rounds, require_committed=True)
    pushed = repo.git(
        "rev-parse", "--verify", "refs/remotes/{}/{}^{{commit}}".format(remote, repo.branch)
    )
    if pushed != reviewed["head"]:
        raise ReviewError("Remote branch differs from reviewed HEAD; push the exact reviewed commit first")
    comment = summary(repo, rounds)
    full_bytes = len(comment.encode("utf-8"))
    if full_bytes > 60000:
        comment = condensed_summary(repo, rounds, full_bytes)
        if len(comment.encode("utf-8")) > 60000:
            raise ReviewError("Condensed review comment still exceeds comment budget; no PR was created or updated")
        # Never silent: the developer sees the condensed form before anything is created or posted.
        print(
            "Full review history is {:,} bytes, over the 60,000-byte comment budget. The condensed comment "
            "will be posted; its header lists what it omits.".format(full_bytes), file=sys.stderr,
        )
    # The comment is screened before preview, creation or posting, so nothing it would publish reaches GitHub.
    screen_text(comment, "the PR comment")
    if args.preview_file:
        preview = Path(args.preview_file)
        preview.write_text(comment, encoding="utf-8")
        return {
            "preview": str(preview), "condensed": full_bytes > 60000, "comment_bytes": len(comment.encode("utf-8")),
            "note": "Preview only: no PR was created and no comment was posted.",
        }
    remote_url = repo.git("remote", "get-url", remote)
    target = gh_json(
        ["repo", "view", remote_url, "--json", "nameWithOwner,url"], repo.root
    )
    repo_url = target["url"]
    parsed = urlparse(repo_url)
    if parsed.scheme != "https" or not parsed.hostname:
        raise ReviewError("GitHub CLI returned a non-HTTPS repository URL")
    name = target["nameWithOwner"]
    if parsed.path.strip("/") != name or not re.fullmatch(r"[\w.-]+/[\w.-]+", name):
        raise ReviewError("Unexpected repository identity from GitHub CLI")
    api_prefix = ["api", "--hostname", parsed.hostname]
    account = gh_json([*api_prefix, "user"], repo.root)
    prs = gh_json(
        ["pr", "list", "--repo", repo_url, "--head", repo.branch, "--base", "main",
         "--state", "open", "--json", "number,url,headRefOid,isCrossRepository"], repo.root
    )
    prs = [pr for pr in prs if not pr["isCrossRepository"]]
    if len(prs) > 1:
        raise ReviewError("Multiple matching PRs; resolve ambiguity before retrying")
    repo.require_fresh(rounds, require_committed=True)
    if prs:
        pr = prs[0]
    else:
        command = [
            "gh", "pr", "create", "--repo", repo_url, "--head", repo.branch,
            "--base", "main", "--title", args.title, "--body", body,
        ]
        if args.draft:
            command.append("--draft")
        created_url = run(command, cwd=repo.root)
        # Surface the created PR even if the following read or comment fails.
        print("PR created: " + created_url, file=sys.stderr)
        pr = gh_json(
            ["pr", "view", created_url, "--repo", repo_url,
             "--json", "number,url,headRefOid"], repo.root
        )
    print("PR: " + pr["url"], file=sys.stderr)
    if pr["headRefOid"] != reviewed["head"]:
        raise ReviewError("PR head changed; PR exists, but review comment was not published")
    repo.require_fresh(rounds, require_committed=True)
    endpoint = "repos/{}/issues/{}/comments".format(name, pr["number"])
    pages = gh_json(
        [*api_prefix, "--paginate", "--slurp", endpoint + "?per_page=100"], repo.root
    )
    existing = [
        entry for page in pages for entry in page
        if entry.get("user", {}).get("id") == account["id"]
        and (entry.get("body") or "").startswith(repo.marker + "\n")
    ]
    if len(existing) > 1:
        raise ReviewError("Duplicate owned review comments found; PR exists, resolve duplicates")
    if existing:
        endpoint = "repos/{}/issues/comments/{}".format(name, existing[0]["id"])
    response = gh_json(
        [*api_prefix, endpoint, "--method", "PATCH" if existing else "POST", "--input", "-"],
        repo.root, {"body": comment}
    )
    return {
        "pr_url": pr["url"], "comment_url": response["html_url"],
        "review_status": rounds[-1]["status"], "reviewed_head": reviewed["head"],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    snapshot_parser = commands.add_parser("snapshot")
    snapshot_parser.add_argument("--base", default="origin/main")
    snapshot_parser.add_argument("--working-tree", action="store_true")
    snapshot_parser.add_argument("--include-untracked", action="append", default=[])
    record_parser = commands.add_parser("record")
    record_parser.add_argument("--input", required=True)
    commands.add_parser("summary")
    commands.add_parser("bind")
    export_parser = commands.add_parser("export")
    export_parser.add_argument("--input", required=True, help="Snapshot command output or report JSON")
    stop_parser = commands.add_parser("stop")
    stop_parser.add_argument("--reason", required=True)
    pr_parser = commands.add_parser("pr")
    pr_parser.add_argument("--title", required=True)
    pr_parser.add_argument("--body-file", required=True)
    pr_parser.add_argument("--remote", default="origin")
    pr_parser.add_argument("--allow-incomplete", action="store_true")
    pr_parser.add_argument("--draft", action="store_true")
    pr_parser.add_argument(
        "--preview-file",
        help="Write the exact comment that would be posted to this path and stop; nothing is created or posted.",
    )
    args = parser.parse_args()
    try:
        repo = Repository()
        if args.command == "snapshot":
            rounds = repo.history()
            print(json.dumps({
                "snapshot": repo.snapshot(
                    args.base, len(rounds), working_tree=args.working_tree,
                    include_untracked=args.include_untracked,
                ),
                "previous": rounds[-1] if rounds else None,
            }, indent=2))
        elif args.command == "summary":
            print(summary(repo, repo.history()))
        elif args.command == "export":
            print(json.dumps(repo.export(read_json(Path(args.input))["snapshot"]), indent=2))
        else:
            with repo.locked():
                if args.command == "record":
                    print(json.dumps(repo.record(read_json(Path(args.input))), indent=2))
                elif args.command == "stop":
                    repo.stop(args.reason)
                    print("Review stopped; findings preserved.")
                elif args.command == "bind":
                    print(json.dumps(repo.bind(), indent=2))
                else:
                    print(json.dumps(create_pr(repo, args), indent=2))
    except (ReviewError, OSError, ValueError, KeyError, TypeError) as exc:
        print("ERROR: " + str(exc), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
