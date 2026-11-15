---
name: create-reviewed-pr
description: Create a GitHub PR to main from an already-pushed branch and publish the commit-bound local review history as a PR comment. Use only when the developer explicitly requests PR creation.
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
3. Read the local review `summary`. Draft a factual PR title and description
   using any repository PR template; cover purpose, changes, verification,
   rollout/compatibility where relevant. Do not claim human review.
4. Show the proposed PR title/body and full review summary before publication.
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
   Any new commit, base advance, or criteria change requires another local
   review. An unfinished-review override does not bypass freshness.
3. Resolves the repository from that remote's URL, not a guessed account or
   working-directory default. Uses GitHub CLI for the configured GitHub host.
4. Reuses an existing open PR with the exact source branch and target `main`,
   or creates it. An existing PR's title/body/draft state is not overwritten.
5. Posts the complete local history as a top-level **PR comment**, not inline
   remote review comments. An invisible per-branch marker makes repeat runs
   update the same comment owned by the authenticated account. The comment shows
   Level 1 Developer / Peer, Level 2 Senior Engineer / Technical Lead, and
   Level 3 Architect coverage, including every criterion's status and reason.
   Every finding
   includes its severity code and label: P0 Critical, P1 High, P2 Medium, or
   P3 Low, using the local review skill's current definitions. No P4 category is used.

If PR creation succeeds but comment publication fails, report the partial result
and PR URL. Rerunning the same command reuses the PR and retries the comment.
Never report full success unless both operations succeeded. Large histories
that exceed the helper's comment size budget are rejected before creating a PR;
do not silently truncate evidence.

Delete only the temporary description file. Return the actual PR URL and the
actual local review status. Do not imply this replaces CI, branch protection,
CODEOWNERS, or independent human review.
