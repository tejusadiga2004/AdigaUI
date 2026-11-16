# Adaptive review diagrams

The coordinator selects zero, one, or at most two Mermaid diagrams after merging
review results. Selection is based primarily on the nature of the actual branch
changes; volume adjusts scope, not diagram type or the need for one.
Use inspected code at the report's pinned review target, never a hypothetical
fix or architecture inferred from filenames alone.
For working-tree mode the target is `snapshot.tree`, not the starting HEAD;
for committed mode it is `snapshot.head`.

## Selection policy

| Nature of change | Preferred type | Mermaid header |
| --- | --- | --- |
| Request lifecycle, calls across modules/services, async messages, authentication or event handling | Sequence | `sequenceDiagram` |
| Algorithms, branches, validation, retries, or error paths | Flowchart | `flowchart TD` or another supported direction |
| Classes, interfaces, inheritance, composition, or domain model relationships | Class | `classDiagram` |
| Module/service dependencies or architectural boundaries | Component | `flowchart LR` with `subgraph` boundaries |
| Documentation, formatting, mechanical renames, simple config, or trivial behavior | None, unless a diagram provides material understanding | No diagram |

Use the full branch diff, not just the latest fix commit, for scope:

```bash
git diff --stat <merge_base> <review_target>
git diff --numstat <merge_base> <review_target>
```

Consider changed source-file count, added/deleted lines, control-flow complexity,
affected modules/services, and exposed contracts. Separate generated, vendored,
lockfile and mechanical churn from semantic changes; do not inflate complexity
from their line counts. Record binary files as such rather than numeric lines.

These are starting heuristics, not hard cutoffs:

- **Small/localized:** Roughly up to 5 meaningful files and 200 changed lines
  inside one module. Usually zero or one diagram.
- **Medium/interactive:** Roughly 6-15 meaningful files or 201-800 changed lines,
  or a meaningful multi-party interaction. Usually one diagram.
- **Large/cross-component:** More than 15 meaningful files or 800 changed lines,
  or changes across architectural/service boundaries. Up to two complementary
  diagrams, such as component + sequence or class + flowchart.

A tiny race fix may justify a sequence diagram. A thousand-line mechanical
rename may justify none. Do not select two merely because the diff is large,
or draw a class diagram just because the implementation uses classes.
Explain the observed scope, nature, chosen type(s), and usefulness in the
`visualization.decision` field. An empty `diagrams` list also requires a reason.

## Code grounding and clarity

- Ask existing reviewers for the key interactions/relationships and source
  locations they inspected. Do not start a fourth diagram agent.
- Draw only the changed path and the existing context needed to explain it.
  Identify changed versus unchanged elements in labels and the description.
  State that the view represents the reviewed implementation, not a proposed fix.
- Cite repository-relative source files with positive line numbers at the
  reviewed tree/commit. Mention relevant symbols in the description or node labels.
  The helper verifies referenced files exist at that revision; the coordinator
  must check line accuracy and that each edge/call/relationship is supported.
- Keep each diagram focused: aim for 12 nodes/participants or fewer, at most
  80 lines and 8000 characters. For large codebases, summarize boundaries rather
  than every function. Describe omitted paths in the caption.
- Use simple, GitHub-compatible Mermaid, not an image URL or a code screenshot.
  Component views use flowcharts with subgraphs, not unsupported UML syntax.
  Use neutral IDs and plain quoted labels. Avoid HTML, links, click handlers,
  init directives, embedded Markdown fences, backticks, and tilde syntax.
- Inspect syntax and source consistency before recording. If a trusted Mermaid
  renderer is already installed, use it locally to validate syntax. Do not send
  source/diagrams to external renderers or install packages just for a diagram.
  Without rendering, disclose "Mermaid syntax inspected; rendering not verified"
  in the description; the helper checks headers/shape, not the complete grammar.
- If an accurate/readable diagram cannot be produced, omit it with a specific
  decision reason and limitation rather than publishing an invented diagram.
  A diagram omission alone does not fail code review; missing architectural
  context that prevents review still marks the affected criteria incomplete.

## Persistence and PR publication

Store the decision and diagrams in the same recorded round as the review.
Do not regenerate diagrams from unreviewed working-tree code at PR creation.
Every fresh review round re-evaluates selection and creates its own decision;
never implicitly reuse diagrams from an earlier commit.

Only the latest fresh round's diagrams render in `summary` and the PR comment.
Earlier rounds retain their textual summaries, findings, and checks, but their
old diagrams are not repeated. The latest diagrams are labeled with their
reviewed commit, or reviewed tree and bound commit for pre-commit rounds.
Binding preserves the original diagrams because the full committed tree must
match exactly. If the latest review is stale, hide diagrams and request a
fresh review. A latest decision of "none" does not resurrect older diagrams.

Diagrams are informational, not evidence that tests passed or an independent
approval. The usual freshness, gate, publication preview, and sensitive-data
checks apply. If the full report exceeds the comment size budget, the PR helper
posts the condensed comment defined in create-reviewed-pr. That comment omits
diagrams and says so in its header; the complete record, including diagrams,
stays in the local review store. The condensed comment is never silent.
