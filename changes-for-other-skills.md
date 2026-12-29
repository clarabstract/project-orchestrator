# Changes other skills need for project-orchestrator v0

Listed, not made. Each skill's owner decides.

## All skills: no machine-specific paths

Every path or personal name a skill uses comes from a setting with a documented default, never from the skill text. The same settings names as project-orchestrator where they overlap: `solutions-root`, `packages-root`, `skills-root`, `reviewers-root`, `reviewer`. Known cases:

- solution-planner: the reviewer folder for the attention rater is an input, never a fixed path. The review server's port, `--allow-host` and wake command are already flags; keep them out of SKILL.md text.
- spec-component: nothing found hard-coded in SKILL.md; keep it that way when the `spec/plan/` changes land.
- spec-reviewer: its package path comes from `packages-root`.

## solution-planner (stays generic)

1. **Independent attention rater.** Step 9: a subagent that didn't write the plan rates `high`/`low` and flags lines, instead of the planner rating its own work.
2. **Reviewer profile input and scoring.** Now listed in the attention-rater skill's `docs/integration.md`.
3. **Presentation format:** a `route` field on rated items (`reviewer`, or `specialist:<area>`), and the policy/mechanism split for routed security items.
4. **Review page:** the level pill, factor popup and corrections. Now listed in the attention-rater skill's `docs/integration.md`.
5. **Revising a plan:** when a finding traces to an item rated below `high`, append a miss to the calibration log.
6. **Specialist verdicts.** Now listed in the attention-rater skill's `docs/integration.md`.
7. **Deployment** (for the Deploy stage): a place in the solution spec for the tool that deploys each service and the clients that will use it, carried into the service's slice. Until then the orchestrator asks the person.

## solution-planner: per-component slices

1. **Statement script outputs YAML** (Clara, Dec 4): `list-requirement-statements` gets a YAML mode, keyed `group:` then `name: statement`, optionally filtered to one component's requirements. A slice's `requirements.yaml` is that output as is.
2. **A slice script** in `assets/solution-folder/scripts/` (`.ps1` and `.sh`): given a component key and a package folder, writes `spec/plan/<solution>/` there (a cut-down `spec/solution-spec.yaml` with only that component and its connections; the plan's `problem`, `budget`, `stakes`, constraints and no-gos in a gitignored `plan-context.yaml`; `spec/requirements.yaml` from the statement script's YAML mode; any model provider specs; a README) and adds the solution's line to the package's `spec-locations.yaml`. Generic, needs nothing installed. Its `spec-locations.yaml` line points inside the package (`<solution>: spec/plan/<solution>`), so it stays a plain path, not a git reference.
3. **Reused components:** step 1 reads an existing component's own spec, not other solutions' plans, and the checks flag a requirement that contradicts it. Boundaries of an existing component are the package's, so the plan writes `reuse` or `modify` with `changes`, never a fresh `owns`.

## spec-component (renamed from spec-service; decided; the items below apply to it)

1. Steps 1, 2 and 7 and "The solution folder belongs to the planner": read the slices in `spec/plan/<solution>/` instead of the solution folder, every slice at once.
2. Write findings to the package's `findings/`, naming the solution whose slice they're about.
2a. "The solution spec is fixed" becomes "each slice is fixed"; the package's spec is the merge, and a conflict between slices is a finding against the later one.
3. Step 7: `spec/` may already hold `plan/` and `contracts/`; only the spec's own files must be absent for a `build`.
4. Checker: done in the draft PR (`--slices`: reads every slice, checks the package's `findings/`, coverage over all slices, refuses a slice that resolves to a solution folder). Contract checks for libraries, scripts and skills not built yet.

5. **Checks that are owed:** a way to mark an entry under `not-checked` in `review/findings.yaml` as owed, with what it waits for, on the coordinator's word, so that `goes-ahead.mjs` doesn't wait for it and `commit-records.mjs` doesn't hold what it's about. Until then the orchestrator tells the thread to carry on.

## spec-links (mechanical)

0. **Portable links** (Clara, Dec 4): `spec-locations.yaml` values may be git references (`repo`, `ref`, optional `path`) as well as local paths. A gitignored `spec-locations.local.yaml` beside it maps names to local checkouts. Resolution order: local file, then `<checkouts-root>/<repo>` (a setting), then an error naming the repo to clone. Plain-path entries keep working.

1. Next: the coverage check (requirements with no `@spec` marker).
2. Nothing needed: slices are laid out as cut-down solution folders, so spec-links resolves `<solution>:requirements.…` through `spec-locations.yaml` to the slice.

## spec-reviewer

1. v0 = the conformance reviewer as briefed in project-orchestrator. Give it a prompt or skill in `<packages-root>\spec-reviewer\`.

## Contracts for libraries, scripts and skills

1. Drafted Dec 3 on the spec-component (then spec-service) branch `claude/project-thread-rbpqe6` (SKILL.md and per-kind references; checker reads slices). Decided: evolve spec-service into one **spec-component** skill. SKILL.md holds the flow every kind shares (read the slices, draft, check, approval, `modify` and breaking-change rules, findings). Each kind gets a reference file and checker mode: service (today's entity and GraphQL content), library (public API), script (CLI), skill (invocation and output formats). Until then the build thread writes library and script contracts first and stops.
2. spec-reviewer's spec mode covers these contracts too: every connection's `uses` exists in the contract, nothing contradicts `does-not`.
3. Breaking-change detection per contract form: GraphQL schema diff (services), declaration diff such as api-extractor (TypeScript libraries), by hand for CLI and skill format references.
