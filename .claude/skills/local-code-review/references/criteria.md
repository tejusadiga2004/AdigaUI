# Default review policy

These are review levels, not claims that an AI replaces engineers at those levels.
Add repository-specific criteria in `.github/local-review-criteria.md`.
Every round must consider all three levels and all 18 criteria below, regardless
of change size. Use three concurrent level reviewers and one coordinating
assistant as described in `parallel-review.md`; present results in level order.
The coordinator also records the adaptive diagram decision under `diagrams.md`,
based on change nature and meaningful code volume. Diagrams are explanatory,
not replacements for any review criterion or verification evidence.
Both committed and pre-commit reviews must cover the same criteria and gates.
Pre-commit mode uses a pinned Git tree and requires exact content-to-commit
binding before PR publication; follow `working-tree.md`.
Each criterion needs `reviewed`, `not_applicable`, or `incomplete`
plus concrete evidence or a reason. A genuinely irrelevant criterion may be not
applicable; an entire level cannot be skipped. Missing context or important
unavailable validation is incomplete, not not-applicable, except for unavailable
build execution as described below.

## Level 1 - Developer / Peer Review

- **Functional correctness:** Requirements, supported inputs, edge cases, and actual behavior.
- **Code quality:** Readability, types, duplication, cleanup, and local maintainability.
- **Unit tests:** Meaningful coverage of changed behavior, regressions, and edge cases.
- **Error handling:** Validation, propagation, recovery, diagnostics, and resource cleanup.
- **Coding standards:** Repository conventions, naming, formatting, and relevant documentation.

## Level 2 - Senior Engineer / Technical Lead Review

- **Design quality:** Cohesion, coupling, appropriate abstractions, and existing patterns.
- **Concurrency:** Races, synchronization, async ordering, shared state, and consistency.
- **Performance:** Concrete hot paths, latency, resource use, and algorithmic costs.
- **Security:** Trust boundaries, authentication/authorization, input handling, and sensitive data.
- **Integration impact:** Callers, dependencies, services, schemas, and end-to-end behavior.
- **Regression risks:** Supported behavior that may break and focused regression evidence.

## Level 3 - Architect Review

- **Architectural alignment:** Fit with the existing architecture and its documented decisions.
- **API and module boundaries:** Public contracts, encapsulation, ownership, and dependency direction.
- **Cross-platform compatibility:** Supported operating systems, runtimes, browsers, and environments.
- **Backward compatibility:** Existing clients, data formats, migrations, and upgrade/rollback paths.
- **Scalability:** Behavior at realistic growth in traffic, data, and distributed deployment.
- **Long-term maintainability:** Evolvability, operational support, observability, and ownership.
- **Technical debt:** Concrete debt introduced, removed, or consciously deferred by this change.

Tie every concern to changed behavior and evidence. Avoid speculative redesigns.
Deduplicate findings across levels; assign the most appropriate primary level
while recording the relevant coverage under every affected criterion.

## Severity

Every issue must have exactly one severity below. Use the code in JSON and show
both the code and label in chat and PR summaries. P4 is not used.

| Severity | Label | Meaning | Gate |
| --- | --- | --- | --- |
| P0 | Critical | Security vulnerability, data loss/corruption, crash, or broken core functionality. Must fix before merge. | Blocking |
| P1 | High | Incorrect behavior, concurrency issue, regression, or breaking change likely to affect users. Should fix before merge. | Blocking |
| P2 | Medium | Edge-case bug, missing error handling, missing tests for important paths, performance concern. | Blocking |
| P3 | Low | Minor issue, readability, naming, or maintainability improvement. | Advisory |

These definitions replace the previous Blocker/Major/Minor/Cosmetic labels.
The existing review gate is unchanged: open or accepted P0/P1/P2 findings block
a pass, while P3 findings are advisory. P3 is not restricted to cosmetic issues.

Every finding must explain the triggering condition and consequence and cite
evidence. Do not turn every checklist item into a finding. Deduplicate across
levels. Keep uncertainty in limitations, rather than asserting an unverified bug.

## Verification and disposition

- Checks are `passed`, `failed`, or `not_run`; explain failures and skips.
- Failed checks block the gate. Important skipped checks also require an
  `incomplete` criterion and level, subject to the build-execution policy below.
  Nonessential skips may remain explicit limitations.
- Successful local builds or builds on every supported platform are not mandatory.
  If a build cannot run because the environment, toolchain, dependencies, credentials,
  or target platform is unavailable, record it as `not_run` with the exact reason
  and disclose the limitation. This alone must not create a finding, make a
  criterion/level incomplete, or block a pass. Review build configuration and
  cross-platform compatibility from available code evidence; do not mark those
  criteria not applicable merely because execution is unavailable.
- A build that actually runs and fails remains `failed` and blocks a pass;
  do not relabel an observed failure as `not_run`. Never claim an unavailable
  build passed. Missing design/context evidence or concrete code defects still
  affect the review normally. A local pass does not certify build success or
  replace repository CI/branch-protection requirements.
- Finding status is `open`, `resolved`, `dismissed`, or `accepted`.
- `resolved` and `dismissed` require evidence; `accepted` requires an explicit
  developer decision recorded in evidence. Accepted blocking risks never pass.
- Do not reclassify severity or mark a criterion not applicable merely to achieve a pass.
- If requirements or architecture context are missing, ask for that context or
  record an incomplete review.
