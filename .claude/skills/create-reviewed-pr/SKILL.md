---
name: create-reviewed-pr
description: Create a GitHub PR to main from an already-pushed branch and publish a consolidated report covering every recorded local review run as a PR comment. Use only when the developer explicitly requests PR creation.
---

# Create a PR with local review history

Only run when the developer explicitly requests a PR. Do not push, commit,
rebase, merge, approve, or change remote configuration. A review pass is not
permission to create a PR. Preserve normal network and write-action permissions.

## Preconditions and preview

1. Locate the sibling `local-code-review/scripts/review.py`. Both skills must
   be installed under the same skills directory.
2. Require Git, Python 3.9+, authenticated GitHub CLI (`gh`), a clean tree, a
   named feature branch, and local review history. This version supports
   same-repository PRs only, from the same-named branch on `origin`, targeting
   `main`. If another remote was explicitly chosen during review, pass
   `--remote <name>` consistently. Do not guess fork or upstream mappings.
   If the latest round reviewed uncommitted content and has no commit binding,
   run the sibling helper's `bind` command now, after the developer has committed.
   It requires an identical full committed tree, unchanged branch/base/criteria,
   and descendant history. It records the actual commit without changing the
   review status or creating another round. If binding fails, stop and request a
   fresh review; do not attach the working-tree pass to the starting HEAD.
3. Read the complete local review `summary`, including all recorded rounds for
   this branch in this checkout, not just the latest passing run. Draft a factual PR title and description
   using any repository PR template; cover purpose, changes, verification,
   rollout/compatibility where relevant. Do not claim human review.
4. Show the proposed PR title/body and full review summary before publication.
   Include the latest recorded diagram-selection explanation and Mermaid
   diagrams, if any. Diagrams must correspond to the same reviewed HEAD as the
   latest round or its exact bound tree; do not generate or replace them from
   current unreviewed code.
   Review summaries may include source paths, descriptions, commands, limitations,
   and developer stop reasons. Exclude credentials, sensitive logs and unrelated
   local information. If the stored report contains sensitive content, stop and
   have it corrected/reviewed rather than silently publishing it.
5. If the latest review is `stopped`, `changes_requested`, or `incomplete`, ask
   whether to create the PR with that status prominently disclosed. Only explicit
   approval authorizes `--allow-incomplete`. Never relabel it passed.

## Create or resume

Write the PR description to a temporary UTF-8 file outside the working tree.
Run the sibling helper from the target repository:

```bash
python3 <absolute-path-to-review.py> pr \
  --title "<title>" --body-file "<temporary-description-file>"
```

Use `--draft` only if requested. Use `--allow-incomplete` only after the explicit
decision above. The helper:

1. Fetches `main` and the feature branch from the selected remote without
   pushing. Requires the remote branch SHA to equal the reviewed local HEAD.
2. Requires the refreshed base, HEAD, branch, and criteria to match the report.
   For working-tree reviews, it requires the verified commit binding described
   above and compares the remote branch with that bound HEAD. Later commits,
   base advances, or criteria changes require another local
   review. An unfinished-review override does not bypass freshness.
3. Resolves the repository from that remote's URL, not a guessed account or
   working-directory default. Uses GitHub CLI for the configured GitHub host.
4. Reuses an existing open PR with the exact source branch and target `main`,
   or creates it. An existing PR's title/body/draft state is not overwritten.
5. Posts the complete local history as a top-level **PR comment**, not inline
   remote review comments. Start with an all-runs overview containing total
   recorded runs, each reviewed commit, result, and finding disposition counts.
   Then include only the latest fresh round's adaptive diagrams and source
   references, labeled with the reviewed commit. Preserve raw fenced `mermaid`
   blocks for GitHub rendering; do not escape them into plain text or convert
   them into external image links. If the latest round selected none, include
   that reason and do not resurrect diagrams from earlier rounds.
   Include every run's narrative summary, level/criterion coverage, findings,
   disposition evidence, checks, limitations, and stop reason below that overview.
   Preserve unsuccessful and stopped runs even when a later run passes. Only
   the latest fresh round determines the current result; old failures remain
   history, not current blockers. Never substitute a latest-run-only summary,
   except the condensed comment described below, which discloses the omission.
   Working-tree rounds retain their original tree and starting HEAD and show
   the eventual bound commit separately, never claiming the old HEAD was reviewed.
   An invisible per-branch marker makes repeat runs
   update the same comment owned by the authenticated account. The comment shows
   Level 1 Developer / Peer, Level 2 Senior Engineer / Technical Lead, and
   Level 3 Architect coverage, including every criterion's status and reason.
   Every finding
   includes its severity code and label: P0 Critical, P1 High, P2 Medium, or
   P3 Low, using the local review skill's current definitions. No P4 category is used.

Rerunning this skill after additional local review rounds refreshes that same
comment with the entire accumulated history, not only the new rounds. A run
means a successfully recorded coordinator round, not each parallel worker or an
aborted attempt that never called `record`. History from another checkout or
machine is unavailable and must not be invented.

If PR creation succeeds but comment publication fails, report the partial result
and PR URL. Rerunning the same command reuses the PR and retries the comment.
Never report full success unless both operations succeeded. If the complete
comment exceeds the helper's 60,000-byte budget, the helper posts a condensed
comment instead of failing. The condensed comment keeps the all-runs table, the
latest run's level and criterion statuses, its findings (ID, severity, status,
location, title), its checks and its limitations. It omits every run's
narrative, finding detail and evidence, disposition evidence, criterion reasons
and diagrams. Its header names these omissions and says the complete record is
the local review store (`review.py summary`). The omission is never silent. Show
the developer that the condensed form will be used before publication. If the
condensed comment still exceeds the budget, the helper refuses and creates
nothing.

Delete only the temporary description file. Return the actual PR URL and the
actual local review status. Do not imply this replaces CI, branch protection,
CODEOWNERS, or independent human review.
