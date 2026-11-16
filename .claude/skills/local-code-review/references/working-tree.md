# Pre-commit / working-tree reviews

The same `local-code-review` skill supports a developer-driven review loop
before committing. There is no separate skill name and no automatic commit,
stash, branch switch, index update, or push.

## Capture an immutable review target

From the repository root, run:

```bash
python3 <skill-directory>/scripts/review.py snapshot --base origin/main --working-tree
```

For explicitly selected new files, repeat the literal file option:

```bash
python3 <skill-directory>/scripts/review.py snapshot --base origin/main --working-tree \
  --include-untracked src/new-handler.py --include-untracked tests/test_new_handler.py
```

Do not pass directories or globs. Enumerate files and exclude secrets, generated
artifacts, and unrelated work. Ignored untracked files are not accepted. The
developer must explicitly identify which new files to include; do not silently
add every untracked file.

This mode combines staged and unstaged tracked content into a full tree, taking
the latest working-file version of partially staged files. Staged new files are
already tracked by the index and included automatically. Tracked deletions are
represented. Staged-only versions overwritten by newer working content are not
separately reviewed. Purely staging identical content does not invalidate review.

The helper copies the real index into a private temporary index, applies Git's
normal staging filters there, and writes a Git tree. The real index, files, HEAD,
and branches remain unchanged. No commit is created. The tree is pinned by a
local `refs/local-review/...` reference so ordinary Git garbage collection does
not discard evidence. These private refs/objects may contain reviewed source;
do not include sensitive new files or push them with `--mirror`/custom refspecs.
Normal `git push -u origin HEAD` does not publish these private refs.

The snapshot retains the starting HEAD, base tip, merge base, criteria digest,
parent round, selected new files, excluded untracked paths, and reviewed tree.
A branch may have no feature commits yet if the working tree has actual changes.
An unborn repository, detached HEAD, or branch `main` is not supported.

Conflicted indexes, submodules, split indexes, skip-worktree and assume-unchanged
entries are explicitly rejected in this mode rather than risking omitted code.
Do not automatically change these settings; explain the limitation and use
committed review after the developer deliberately prepares the repository.

## Parallel inspection and validation

Set `review_target = snapshot.tree`. Send the same snapshot to all three reviewers.
Use:

```bash
git diff --no-ext-diff --no-textconv <merge_base> <review_target>
git show <review_target>:<repository-relative-path>
```

The original `snapshot.head` does NOT include the uncommitted changes. Reviewers
must not use it as the diff target or inspect mutable live files as their source
of truth. Read callers, unchanged context, tests, and diagram sources from the
pinned tree as well.

Save the complete snapshot-command JSON outside the repository. The coordinator
can create an isolated validation copy:

```bash
python3 <skill-directory>/scripts/review.py export --input <snapshot-output.json>
```

Run focused, permitted checks from the returned `directory`. It contains only
the pinned tree's files, without .git metadata, ignored files, or excluded
untracked files. Git checkout filters can run as in a normal checkout, subject
to normal permissions. No branch or worktree is registered/switched.
Do not copy unrelated live source into the export or run mutating checks in the
developer's checkout. Use existing trusted dependencies only where the check
supports that without changing the source under review.

Tests requiring Git metadata, unavailable dependencies, or ignored local
configuration may not run in this isolated copy. Record exact limitations and
mark affected important criteria incomplete; do not claim a live-tree run was
a snapshot run. Exception: unavailable build execution alone is a disclosed
`not_run` limitation, not an incomplete criterion or gate blocker; see `criteria.md`.
An executed build failure still blocks. Record commands with this execution context. For checks that
modify reviewed sources inside the export, explain that behavior and do not
present checks of generated/mutated sources as untouched-snapshot evidence.

Clean up only the exact temporary export directory returned by this invocation
after all checks and workers finish. Keep the Git tree and report evidence.

## Freshness and repeated runs

Use the normal report JSON and `record` command. The helper reconstructs the
same selected snapshot before accepting it. Tracked/selected file edits,
excluded-path list changes, HEAD/branch changes, base changes, policy changes,
or a stale parent round reject the report. An excluded file's content is not
reviewed; changing only that content is outside this review's scope.

If anything changes during review, discard that attempt and review a new
snapshot; do not copy old findings onto a new target without inspecting it.
Working-tree passes are provisional for publication: they are NOT automatically
applied to the starting HEAD. Save all rounds in the same branch history and
continue fixing/reviewing without intermediate commits if desired.

## Bind to the developer's eventual commit

Once review passes (or the developer explicitly stops), the developer stages
and commits their chosen content. The skill does not do that for them.
Then run from the same branch/checkout:

```bash
python3 <skill-directory>/scripts/review.py bind
```

Binding verifies:

- The working tree is clean, including nonignored untracked files.
- The entire committed Git tree equals the reviewed tree, not just selected files.
- Branch, base tip, merge base, and criteria are unchanged.
- The committed HEAD descends from the starting HEAD, without rewritten history.

Partial commits that omit reviewed unstaged content and commits adding excluded
files both fail. Review again when any content differs. The developer may need
to manage unrelated untracked files deliberately before binding; never delete
or stash them automatically.

Binding adds the actual committed snapshot and timestamp to the latest round
without changing its original snapshot, finding dispositions, checks, diagrams,
status, or round count. Repeating bind on the same commit is idempotent.
Later commits, even with an identical tree, invalidate an existing binding and
require a new review. A stopped/blocked result never becomes passed by binding.

The PR skill refuses unbound working-tree reviews, even with `--allow-incomplete`.
It may bind after the developer has committed, before PR creation, then uses
the bound HEAD for normal remote freshness checks. Its report shows both the
original reviewed tree and eventual bound commit. All prior runs remain visible.
