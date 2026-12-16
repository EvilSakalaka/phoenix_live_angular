# LiveAngular — repository instructions

## Mission
Build two reusable libraries: `phoenix_live_angular` and `@live-angular/core`. Angular owns rendering; Phoenix Channels owns transport and per-view process execution. Preserve LiveView-like state and callback ergonomics without depending on LiveView.

## Start here
Read README.md, docs/ARCHITECTURE.md, docs/DECISIONS.md, protocol/SPECIFICATION.md and docs/TASKS.md before editing. Read the relevant server/client/security/testing documents for each task. Inspect existing files, git status, dependency versions and lockfiles. The user has already scaffolded both libraries and a Phoenix playground; implementation status is unverified. Do not regenerate or overwrite existing projects. Reconcile existing code with the contracts; report conflicts before changing architecture.

## Non-negotiable rules
- No phoenix_live_view dependency, HEEx, DOM patching, custom WebSocket transport or REST endpoints for view actions.
- Use official Phoenix JS client; one shared socket per Angular application, one channel process per mounted server view. No additional GenServer per view.
- Public state is explicit JSON-safe DTOs; private state and authenticated context never serialized. Fail closed; authorize joins and sensitive events. Never create atoms from client strings.
- Angular Signals and DestroyRef; no NgRx requirement. No DOM ownership on server. Keep transport/state logic independent of Angular where practical.
- Follow protocol v1. Full snapshots in v0.1; patches deferred. No automatic mutation replay. No arbitrary client-selected modules.
- Preserve existing user changes. No destructive git commands, publishing, remote pushes, dependency upgrades or license changes without approval. Use compatible installed versions; document actual versions.
- Implement small vertical slices, tests alongside code, idiomatic Elixir and strict TypeScript. No placeholder success, swallowed errors, or unbounded queues.
- Run available checks; never claim unrun tests passed. Report commands, outcomes, changed files, limitations and next task. Update TASKS.md only for verified completion.

## First assignment
Audit repository and run baseline checks, then implement the first incomplete server task (S1). Do not implement the whole roadmap in one change. Stop after a coherent tested milestone and summarize.
