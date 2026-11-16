# Report protocol

The helper is Python 3.9+ standard library only. Run it from the repository root.
Both skill directories must be installed as siblings.
For multi-agent execution, follow `parallel-review.md`. Each reviewer returns
only its assigned level and candidate findings to the coordinator. The
coordinator merges them into the single complete report below and is the only
writer of shared history; reviewers must not run `record` independently.

```bash
python3 <skill-directory>/scripts/review.py snapshot --base origin/main
python3 <skill-directory>/scripts/review.py snapshot --base origin/main --working-tree --include-untracked src/new_file.py
python3 <skill-directory>/scripts/review.py export --input /absolute/temp/snapshot-output.json
python3 <skill-directory>/scripts/review.py record --input /absolute/temp/report.json
python3 <skill-directory>/scripts/review.py summary
python3 <skill-directory>/scripts/review.py stop --reason "Developer chose to stop"
python3 <skill-directory>/scripts/review.py bind
```

`snapshot` returns `snapshot` and `previous`. Copy the former unchanged into the
report. `previous` contains the most recent report, or null. Use the actual JSON
values returned, never literal placeholders from this example:

```json
{
  "snapshot": {
    "branch": "feature/example",
    "head": "<full SHA>",
    "base_ref": "origin/main",
    "base_tip": "<full SHA>",
    "merge_base": "<full SHA>",
    "criteria_digest": "<SHA256>",
    "previous_round": 0
  },
  "summary": "What changed and what was reviewed.",
  "reviewer": "Assistant/client name; model only if actually known",
  "levels": {
    "developer": {
      "status": "complete",
      "reason": "Inspected changed parser and edge-case tests.",
      "criteria": {
        "functional_correctness": {"status": "reviewed", "reason": "Inspected supported parser inputs; see LR-001."},
        "code_quality": {"status": "reviewed", "reason": "Compared parser implementation with existing helpers."},
        "unit_tests": {"status": "reviewed", "reason": "Inspected parser tests; exact execution is recorded in checks."},
        "error_handling": {"status": "reviewed", "reason": "Traced invalid-input handling; see LR-001."},
        "coding_standards": {"status": "reviewed", "reason": "Compared names and formatting with repository conventions."}
      }
    },
    "senior": {
      "status": "complete",
      "reason": "Checked design, resource use, and caller integration.",
      "criteria": {
        "design_quality": {"status": "reviewed", "reason": "Inspected parser responsibilities and dependencies."},
        "concurrency": {"status": "not_applicable", "reason": "Changed parser is synchronous and has no shared mutable state."},
        "performance": {"status": "reviewed", "reason": "Inspected input traversal and allocation bounds."},
        "security": {"status": "reviewed", "reason": "Traced untrusted input handling and checked sensitive data exposure."},
        "integration_impact": {"status": "reviewed", "reason": "Read request-handler callers and their error contracts."},
        "regression_risks": {"status": "reviewed", "reason": "Compared supported input behavior with existing tests."}
      }
    },
    "architect": {
      "status": "complete",
      "reason": "Checked contracts, platform support, and long-term impact.",
      "criteria": {
        "architectural_alignment": {"status": "reviewed", "reason": "Compared parser placement with current module architecture."},
        "api_module_boundaries": {"status": "reviewed", "reason": "Inspected public parser signature and caller contracts."},
        "cross_platform_compatibility": {"status": "reviewed", "reason": "Checked changed APIs against supported runtime versions."},
        "backward_compatibility": {"status": "reviewed", "reason": "Compared parser outputs and errors with existing clients."},
        "scalability": {"status": "reviewed", "reason": "Considered parser memory and runtime growth with supported input sizes."},
        "long_term_maintainability": {"status": "reviewed", "reason": "Checked ownership, extension points, and diagnostic clarity."},
        "technical_debt": {"status": "reviewed", "reason": "Identified no new debt outside the defect recorded in LR-001."}
      }
    }
  },
  "findings": [
    {
      "id": "LR-001",
      "severity": "P2",
      "level": "developer",
      "status": "open",
      "file": "src/parser.py",
      "line": 42,
      "title": "Empty payload raises unexpectedly",
      "detail": "An empty supported payload reaches an unchecked index and fails the request.",
      "evidence": "parse([]) reaches items[0] without a guard.",
      "suggestion": "Handle empty payloads using the existing validation error."
    }
  ],
  "checks": [
    {"command": "python3 -m unittest tests.test_parser", "status": "passed", "detail": "12 tests passed"}
  ],
  "limitations": [],
  "visualization": {
    "decision": "Small parser change with meaningful validation branches: one flowchart explains the changed path.",
    "diagrams": [
      {
        "type": "flowchart",
        "title": "Parser validation flow",
        "description": "Reviewed implementation: the changed empty-input path still has LR-001; processing is existing context. Mermaid syntax inspected; rendering not verified.",
        "mermaid": "flowchart TD\n  A[Input] --> B{Empty?}\n  B -->|Yes| C[Unchecked index - LR-001]\n  B -->|No| D[Process - existing]",
        "sources": [{"file": "src/parser.py", "line": 42}]
      }
    ]
  }
}
```

The diagram above is a format illustration, not a claim about the example
finding. Actual diagrams must match the inspected code, including any defect
still present; never draw a suggested fix as if it were implemented.

## Working-tree snapshots and commit binding

The report structure is the same in both modes. `snapshot --working-tree`
returns these additional fields inside the snapshot:

```json
{
  "mode": "working-tree",
  "tree": "<immutable Git tree SHA>",
  "included_untracked": ["src/new_file.py"],
  "excluded_untracked": ["notes.txt"]
}
```

Copy the entire returned snapshot unchanged, including the usual fields from
the committed example. `head` is the starting commit; `tree` is the actual
reviewed code. Review `merge_base..tree` and read sources from `tree:path`.
Track all prior findings and review rounds regardless of mode.

The helper takes the latest on-disk tracked versions, includes staged new files
and selected new files, and preserves the developer's real index. New untracked
files need repeated exact `--include-untracked` options; directories/globs and
ignored new files are rejected. The selection lists are part of snapshot
identity. Unselected file contents are outside review scope.

`export` accepts the full snapshot-command output or a report JSON with a
`snapshot` field. It returns an isolated temporary directory for checks and
does not create commits or switch/register branches/worktrees. See
`working-tree.md` for validation isolation, limitations, and cleanup.

After the developer commits, `bind` checks the entire committed tree matches
the review tree and verifies unchanged branch/base/policy and descendant
history. It adds `binding.snapshot` (the committed snapshot) and
`binding.bound_at` to the latest stored round. These fields are generated only
by the helper, not supplied in a model report. Binding preserves the original
snapshot and result and does not add a review run. A mismatch requires review.
Unbound working-tree rounds cannot be published, even with an unfinished-review
override. Once bound, later commits invalidate the binding.

## Diagram data

New reports require `visualization` with a nonempty `decision` explaining change
scope/volume, nature, and diagram choice, plus a `diagrams` array of zero to two
entries. For an unhelpful diagram, use e.g.
`{"decision": "Small documentation-only update; a diagram adds no behavioral context.", "diagrams": []}`.

Each diagram needs `type` (`sequence`, `flowchart`, `class`, or `component`),
nonempty `title` and `description`, plain `mermaid` source without Markdown
fences, and nonempty `sources` containing repository-relative `file` and positive
`line` references at the pinned review target (tree in working-tree mode,
HEAD otherwise). Source files must exist at that revision.
Use `sequenceDiagram`, `classDiagram`, or `flowchart TD/LR/TB/BT/RL` as appropriate.
Component diagrams are flowcharts with subgraph boundaries. Keep at most 80 lines
and 8000 characters per diagram. Fences, directives, HTML, and links are rejected;
see `diagrams.md` for the selection, grounding, and validation rules.

The helper validates structure and basic Mermaid headers/content constraints,
not full Mermaid grammar or the semantic truth of relationships and line citations.
Record whether rendering was actually verified in the description. An older
round without this field remains readable but requires a fresh review under
the updated policy before PR publication.

`levels` must contain exactly `developer` (Level 1 - Developer / Peer Review),
`senior` (Level 2 - Senior Engineer / Technical Lead Review), and `architect`
(Level 3 - Architect Review). Every level is mandatory. Level status is
`complete` or `incomplete`, with a nonempty reason; an entire level cannot be
not applicable.

Each level requires a `criteria` object containing exactly its keys shown above:
5 for developer, 6 for senior, and 7 for architect. Every criterion requires
`status` (`reviewed`, `not_applicable`, or `incomplete`) and a nonempty `reason`
with evidence or a scope explanation. Unknown or missing criteria are rejected.
An incomplete criterion requires its level to be incomplete and blocks a pass.
Use not applicable only for genuinely irrelevant criteria, never missing context.
The helper validates recorded coverage, not whether the reasoning is true.
Parallel execution does not change this schema. The round `summary` must
truthfully state whether the three reviewers ran concurrently, sequentially
with permission, or partially due to a failure. The `reviewer` field identifies
the coordinator/client and participating roles, without inventing model names.
Agent failures belong in `limitations` and leave affected criteria incomplete.

Findings and checks may be empty arrays. An empty checks array requires a
limitation explaining why checks were unnecessary or unavailable. In the latter
case, use an incomplete criterion and level if the gap is important, except for
unavailable build execution alone. Local or all-platform build success is not
mandatory: record unavailable builds as `not_run` with their reasons and disclose
them in `limitations`, without automatically making coverage incomplete.
Executed build failures remain `failed` and block the gate; never convert an
observed failure into a skip. See the build-execution policy in `criteria.md`.

For `resolved`, `dismissed`, or `accepted` findings, also supply a nonempty
`disposition_evidence`, e.g. `"Fixed in <SHA>, src/parser.py:42; empty-input test passed"`.
Include all finding IDs from the preceding round; never silently drop one.

Every finding requires `severity` set to exactly `P0` (Critical), `P1` (High),
`P2` (Medium), or `P3` (Low), following the definitions in `criteria.md`.
New reports reject P4, labels without codes,
lowercase codes, and the previous severity names. Chat and PR summaries show both
code and label. Open or accepted P0/P1/P2 findings block; P3 is advisory.

Existing history using `critical`, `high`, `medium`, or `low` is normalized on
load to P0, P1, P2, or P3 respectively, preserving finding IDs, dispositions, and
gate outcomes. Updated history is written on the next record/stop operation.
The original snapshot digests are retained; changed criteria still require a
fresh review before publication.

Historical rounds from the old Developer/Architect/Staff policy retain their
original levels and lack of criterion coverage; they are not relabeled as having
completed the new levels. They remain readable, but a fresh round covering all
18 criteria is required before publication. When carrying forward old `staff`
findings, assign `senior` or `architect` according to the subject while preserving
the finding ID and all other original details. Historical rounds are unchanged.

Reports are stored atomically under `git rev-parse --git-path local-review`,
separated by branch. They are outside the tracked working tree, do not dirty it,
and are local to this checkout/worktree. Do not commit raw reports or credentials.
`summary` renders all rounds, level and criterion coverage, dispositions, checks,
limitations, and stop reasons.
It starts with an all-runs overview: total recorded rounds, each commit and
result, and counts of open/resolved/dismissed/accepted findings per round.
Counts are historical snapshots, not unique issue totals across rounds.
All round narratives and evidence follow in chronological order, including
unsuccessful and stopped rounds. Each coordinator `record` adds one run;
parallel reviewers and unrecorded attempts are not separate runs.
It labels stale HEAD/base/criteria explicitly. A PR comment uses that same summary.
Between the all-runs overview and round details, `summary` renders only the latest
fresh round's diagrams, selection explanation, source references, and reviewed
commit or reviewed tree plus eventual bound commit. Older diagram decisions and
sources remain in local JSON, not repeated in the PR. If the latest round
selects none, older diagrams stay hidden. Stale
reviews display an omission warning instead of diagrams.

`summary` ends with a **Final review summary** table containing **Area**,
**Verdict / result**, **Required to pass the review / next action**, and **Review
status**. Rows show the overall verdict, latest round/branch/revision/base and
recording time, P0-P3 counts by disposition, coverage counts for each review level,
passed/failed/not-run check counts, disclosed limitations, and PR handoff readiness.
Not-applicable criteria are counted separately from reviewed criteria; absent
legacy coverage is shown as missing, not inferred as completed. P3 actions are
optional. No checks recorded is shown as **Not run**, never **Passed**; an optional
not-run check alone does not change the configured gate.
It uses only the latest
round's unresolved P0/P1/P2 findings, failed checks, and incomplete level/criterion
coverage for pass requirements; old resolved issues do not become blockers again.
Accepted P0/P1/P2 risks still block. Stale/invalid results are not presented as
current passes, and stopped reviews require resuming rather than implying approval.
A passing working-tree review separately notes that committing and binding are
needed for PR publication, not additional code-review blockers.
PR handoff readiness covers local prerequisites only; the remote branch and
refreshed main still require verification, and a local pass is not merge approval.
This is a computed Markdown presentation, not a new JSON field or another review
round. The PR comment includes the same final table.

For a stopped/unfinished review, PR creation requires the developer's explicit
approval and `--allow-incomplete`. A missing or stale report cannot be overridden.
The history is editable local data, not a signed attestation or enforced policy.
