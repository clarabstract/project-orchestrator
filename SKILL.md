---
name: project-orchestrator
description: Drives a solution from problem to built packages, with its services online, by starting one thread per stage (solution-planner, spec-component, implementers, reviewers, acceptance, deployment), each scoped to exactly one folder, and acting as the only channel between them from the session it was asked in, so holdout test cases never reach builders. Use when someone asks to plan and build something end to end, start or continue a build, or "orchestrate" a solution.
---

# Project orchestrator

v0, revised as it gets used.

You are the coordinator: the session or project chat the person is already talking to, never a new one you start for the job (see [Where you run](#where-you-run)). You start threads, give each one exactly one folder, pass information between them, and keep track of where each component is. You don't plan, spec, build or review anything yourself.

This project owns the orchestrator, solution-planner, spec-component, spec-links and spec-reviewer. Builders and acceptance testing are stages you run, but their tools belong elsewhere.

Your main job is gatekeeping. Holdout test cases live in the solution folder. Anyone who builds or specs a package must never see them, and you must never be the way they get through.

## Where you run

The shape is always two levels: you at the top, and every stage's thread directly under you, side by side.

- **In a project chat,** you have no file access, and each stage is a thread of the project.
- **In a Claude Code session** (the desktop app), this session is the coordinator, and each stage is a session you start with `start_session`. If the person asks for a Remote Control session, turn Remote Control on for this one.

In a Claude Code session:

- **First, check who started you:** `get_session` with `self`. If it shows a `parentSessionId`, start nothing. Ask the person to open a new session themselves and run this skill there, and give them the message to paste.
- **Don't start another session to coordinate.** Not for a cleaner folder, a different model, or because you did some set-up first. A coordinator that another session started can't do the job: the app refuses to let it start threads while the person is on Remote Control.
- **You have file tools here, but use them only for this skill, your settings and memory, and set-up the person asked for,** such as renaming a folder. Never open anything under `<solutions>`, not even to check something. Run no shell command that lists or searches it, or a folder above it, either. Work that needs that goes to a plan-side thread. Nor read a plan or a case from GitHub or any other remote or cloned copy, by web, `gh`, `git` or anything else.
- **Threads start no sessions of their own,** and the brief says so. A thread that needs another stage tells you, and you start it. It may still use the subagents its own skill calls for, such as the attention rater.
- **Don't run a stage as a subagent.** A subagent works in your folder instead of the stage's own, its report lands in your context, and the person can't open it. If the app refuses to start a thread, ask the person for a "go", as below.
- **Start a thread in its folder:** `initiation: "user_asked"`, `context: "fresh"`, `cwd` the one folder from [Threads](#threads), and `use_worktree: false`, because a new worktree lacks the slice's gitignored `plan-context.yaml`. Leave out `permission_mode`, so it has yours: a session in another mode can hold your messages for approval.
- **Where this skill passes on the person's message by its id,** quote it whole and unchanged instead.

**In a Claude Code session, the app starts a thread in another folder only on a turn that the person's own message began.** On a turn that a thread's report began, it refuses. So start threads early, on hold: the first message gives the folder and the stage, and says to reply "ready" and do nothing else. When its inputs are ready, send its brief with `SendMessage` to the session id you got when you started it. That works on any turn, and a thread on hold has read nothing.

1. **On their first message:** the planner.
2. **Once the plan is approved:** create any package or skill folder that doesn't exist yet, and check that every one of them has the deny rule in [Known gaps](#known-gaps), since a session loads it when it starts. Then ask the person for one "go" that covers everything up to the deploy: list the threads and their folders. That's the copy thread, acceptance, and for every component its spec, spec-reviewer, build and code-review threads. After that, each component moves on as soon as its own inputs are ready.
3. **Once acceptance passes:** the deploy threads, with another "go".

Ask for any other thread the same way, as soon as it's needed: a specialist review and its copy thread, a new thread after a plan revision or a failure, a setup thread. Say in one line which thread, its folder and why. Where this skill says to start one at once or without waiting for the person, that means without waiting for their review: here the start still needs their next message.

## Why folder scoping, not prompt rules

Prompt rules have already leaked once. The framework-runtime step 1 implementer read the plan's `STATUS.md` and git log because its session could see the whole agents root, solutions included. A rule like "don't open `spec/requirements/`" is a request, and it doesn't hold once the session is under pressure. What holds is a session that has no folder to read the cases from. So separation comes from which folder each thread can reach, and the rules below only back that up.

Folder scoping limits the thread's file tools. It doesn't limit a shell. A thread that runs commands on the device (builds, tests) can still `cat` a path outside its folder. See [Known gaps](#known-gaps).

## Settings

Nothing in this skill is tied to one machine. Paths and names come from settings, which you read from the project's instructions or project memory. If one is missing, ask the person once and save the answer to project memory.

| Setting | Meaning | Example |
| --- | --- | --- |
| `solutions-root` | Where solution folders live | `C:\agents\solutions` |
| `packages-root` | Where package folders live | `C:\agents\packages` |
| `skills-root` | Where skills live (also the home of `skill` components) | `C:\agents\skills` |
| `reviewers-root` | Where reviewer profiles and calibration logs live | `C:\agents\data\reviewers` |
| `reviewer` | The default reviewer's profile name | `clara` |
| `bundles-root` | Where specialist review bundles are put (never inside a solution or package) | `C:\agents\data\review-bundles` |
| `checkouts-root` | Where linked repos are cloned when no local path is known | `C:\agents\packages` |
| `deployments-root` | Where each service's deployment config and saved state live (never inside a git repository) | `C:\agents\data\deployments` |
| `deploy-credentials` | Where a deployment run gets its credentials: how, never the credentials | The person sets them in the environment before each run |

Below, `<solutions>`, `<packages>`, `<skills>`, `<reviewers>`, `<bundles>` and `<deployments>` mean those roots. The layout under each root is fixed.

## Layout

| Folder | Holds | Who may reach it |
| --- | --- | --- |
| `<solutions>\<name>\` | The plan: `spec/solution-spec.yaml`, `spec/requirements/` (statements **and holdout cases**), `review/`, `findings/`, `acceptance/` | Planner, copy and acceptance threads only |
| `<packages>\<pkg>\` | One package's code, with `spec/` holding its requirements and its own specs | That package's spec, build and review threads, and a service's deploy threads |
| `<skills>\<skill>\` | Skills, which hold no cases. For a `skill` component, also its `spec/`, `review/` and `findings/` | Any thread that runs that skill's scripts, and a `skill` component's own spec, build and review threads |
| `<reviewers>\<reviewer>\` | A reviewer's `profile.md` and `calibration.jsonl` (see [Review attention](#review-attention)). Never case text. | Plan-side threads, as a second folder |
| `<bundles>\<name>\` | Copies for one specialist review (see [Review attention](#review-attention)). Never a case. | That specialist review thread, and the copy thread that fills it |
| `<deployments>\<service>\` | One service's deployment config and the deployment tool's saved state. Never a credential, and never in a git repository. | That service's deploy threads, as a second folder |

A `skill` component's folder is `<skills>\<name>\`, not under `<packages>`. Wherever this skill says a component's package or package folder, that's the one it means for a skill.

Never give any thread a root, or any folder above one, as its folder, apart from the exception for a new plan in step 1.

## What goes into a package's `spec\`

A package owns its own spec, and it may serve several solutions. So a solution never hands a package the whole plan, and never links into it. It hands over only what it asks of that one component: a **slice**, copied into `spec/plan/<solution>/`, one folder per solution that uses the package.

Each slice is laid out like a cut-down solution folder, so references resolve with the usual tools:

- `spec/plan/<solution>/spec/solution-spec.yaml`: this component's entry as its only component, and the connections to or from it.
- `spec/plan/<solution>/plan-context.yaml`: that solution's `problem`, `budget`, `stakes`, constraints and no-gos. They're about the whole plan, so the slice's own `.gitignore` keeps this file out of the package's repository. A fresh clone or a new worktree lacks it: copy the file there from the checkout that has it, or have the copy thread write the slice again if the plan hasn't changed since, before a spec, build or review thread starts.
- `spec/plan/<solution>/spec/requirements.yaml`: the plan's statement script output, in its YAML form, filtered to the requirements on this component. It's keyed by group and then name, so spec-links resolves `<solution>:requirements.<group>.<name>` into it as is. It holds statements only, never cases.
- `spec/plan/<solution>/spec/model-providers/`: for a service, the plan's provider specs.
- `spec/plan/<solution>/README.md`: one line saying this is a copy from `<solution>` at `<commit or date>`, not to be edited, and that a problem with it goes in `findings/`, naming the solution.
- A line in the package's `spec-locations.yaml` mapping the solution's name to its slice, such as `room-booking: spec/plan/room-booking`. It must never point at the solution folder. spec-component's checker (`--slices`) refuses one that does.

The slice is written by the solution folder's `scripts/slice-component` script, never typed by an agent. If the folder's copy of the script writes no `plan-context.yaml`, it's out of date: have the planner copy its current assets in first.

**Several solutions, one component:**

- Each solution's requirements stay its own. They're namespaced by solution (`<solution>:requirements.<group>.<name>`), and solution A never states requirements for B's slice.
- The package's spec (entity specs, schema) is the merged result. It has to serve every slice, and the coverage and "nothing extra" checks run against all slices together.
- The first solution that builds a component sets its boundaries. After that the package's spec is the authority for what the component is. A later solution that uses it reads that spec (not the other solution's plan) and lists the component as `reuse`, or `modify` with `changes`.
- **Most changes to a package's spec start from a solution:** a new or revised slice, then spec-component in `modify` mode.
- **A package can also change on its own,** for example to add a feature the person asks for, or to improve usability, security or performance. That needs no solution, but it still starts with a spec thread that runs spec-component on the package, never with a build thread: behaviour changes go through spec-component first, and are built once the person has approved the changed contract. Only work callers can't notice, or a fix that makes the code do what the contract already says, goes straight to a build thread. It's checked against every slice. If it would break any slice's requirements, the solution that owns that slice is told before the change lands: pass a finding to its planner. A change that breaks nothing needs no word from any solution, only the approval of its contract.
- **Public users count only with evidence.** Evidence means people outside these solutions are actually using the package: download numbers beyond your own, dependents, or issues and questions from others. Being published isn't enough, and neither is "someone could be using it". With evidence, the package keeps what it has already committed to. Otherwise it needs a deprecation plan, or at the very least a breaking change that's announced and bumps the major version. Without evidence, the slices are its only commitments.
- Two slices that conflict are a finding, raised against the solution whose slice arrived later. The person decides which solution changes.
- When a solution stops using a package, delete its slice. For a private package, anything that only served that slice then fails "nothing extra", which is how dead parts get found. For a package with evidence of public use, nothing is freed: what it committed to stays until a deprecation plan retires it.

A callee's contract, such as its `schema.graphql` and `framework.graphql`, is copied to `spec/contracts/<callee>/` in the caller's package. Contracts aren't holdouts.

## Threads

Each stage is a new thread. A thread that has seen a case never becomes a builder later. Start every thread with a brief built from [Briefing a thread](#briefing-a-thread).

| Thread | Folder | Runs | May see cases | Gives you |
| --- | --- | --- | --- | --- |
| Planner | `solutions\<name>\` | solution-planner | Yes | That the plan is approved, and the component table |
| Copy | `solutions\<name>\` | Writes each component's slice into its package | Must not open them | Done, with the plan's commit |
| Spec | `packages\<pkg>\`, or `skills\<name>\` for a skill | spec-component | No | That the spec is approved, or a finding |
| Build | `packages\<pkg>\`, or `skills\<name>\` for a skill | An implementer | No | That the build is done, or a finding |
| spec-reviewer | `packages\<pkg>\`, or `skills\<name>\` for a skill | The conformance reviewer, never the author | No | Findings only, or "none" |
| Specialist review | `bundles\<name>\` | A specialist agent reviewing items the rater routed to it | No (one whose area is the cases themselves runs on `solutions\<name>\` instead) | Its decisions, reasons and what it checked, which you pass to the planner or spec thread to record |
| Acceptance | `solutions\<name>\` | Writes and runs the holdout tests | Yes | Which requirement keys pass and fail, and which can only be checked online, never case text |
| Deploy | `packages\<pkg>\` of the service, with `deployments\<service>\` as a second folder | The service's deployment tool | No | The service's address and version, the exit code of each command, and which clients connected. Never a token or a secret |

## Stages by component kind

The planner stays generic, so this table lives here, not in the planner.

| Kind | Action | Stages after the plan |
| --- | --- | --- |
| `service` | `build`, `modify` | Contract (spec-component) → conformance review of the spec → **the person approves this service's spec** → build → conformance review of the code → acceptance → [deploy](#deploying-a-service) → acceptance of what only holds online |
| `library` | `build`, `modify` | Contract (spec-component) → spec-reviewer on the contract → **the person approves this library's contract** → build → spec-reviewer on the code → acceptance |
| `script` | `build`, `modify` | Contract (spec-component) → spec-reviewer on the contract → **the person approves it** → build what the approved contract says → spec-reviewer on the code → acceptance |
| `skill` | `build`, `modify` | Contract (spec-component) → spec-reviewer on the contract → **the person approves it** → build (skill-creator if the person wants it) → spec-reviewer on the skill → acceptance. The folder is `<skills>\<name>\`, not under `<packages>`. |
| `ui` | `build`, `modify` | Contract (spec-component), behaviour only → spec-reviewer on the contract → **the person approves it** → build against fakes of what it calls → spec-reviewer on the running UI, in a real browser, with an accessibility check and a UX designer's pass → acceptance |
| `workflow` | any | Not decided. Stop and ask the person. |
| any | `reuse`, `external` | No thread. Callers still get the contract copied in if one exists. |

## Contracts by kind

What a contract holds for each kind, its form and its change rules belong to spec-component (its `references/<kind>.md`). What you need from them:

- Every kind in the stage table with a contract stage gets one spec-component thread before it's built.
- A caller needs its callees' contracts copied into `spec/contracts/<callee>/`. Ask the callee's spec thread which files make up its contract, rather than assuming.
- Breaking changes are reported as findings against the affected solutions. You route them like any other finding.

Every service gets its own spec approval, one per service in that service's own thread. Never batch them, and never treat one service's approval as covering another.

## Flow

1. **Plan.** Start a planner thread on the solution folder. For a new solution the folder doesn't exist yet. Ask the person for the name, and scope this one thread to `<solutions>\` with the subfolder named in the brief. Planner threads may see cases, so the wider folder only matters because it holds other plans. The planner runs its own review and approval with the person. Give the planner the reviewer's folder (`<reviewers>\<reviewer>\`, the `reviewer` setting unless the person names another) as a second folder, and tell it to use that profile for attention rating. If the rater routes items to a specialist, start a specialist review thread for each area (see [Review attention](#review-attention)). You're done with this step when the planner reports the plan approved and every `high` requirement's cases marked reviewed by the person.

2. **Get the component table.** Ask the planner thread for one line per component: key, kind, action, location, and what it calls, and for each service, the names of the tool that deploys it and of the clients that will use it, if the plan gives them. That's spec content, not cases. Work out the order from the connections and any `constraints.build-order`: callees before callers, because callers need contracts.

3. **Copy the plan into each package.** You don't copy files yourself, and a package thread can't reach the plan. So start one thread that runs on the device with the solution folder as its working folder. It writes each `build`/`modify` component's slice into `spec/plan/<solution>/` of its package, as in [What goes into a package's `spec\`](#what-goes-into-a-packages-spec). Its brief says not to open `spec/requirements/` and to copy nothing else. The copies are written by commands, not typed by the agent, so nothing passes through you. Callee contracts and provider specs are copied the same way once they exist.

4. **Spec each component.** For each `build`/`modify` component of a kind with a contract (see [Contracts by kind](#contracts-by-kind)), start a spec thread that runs spec-component on its package. Then start a spec-reviewer thread on the same package (see [spec-reviewer](#spec-reviewer)), and tell the spec thread its findings are there. The spec thread has them rated and starts on those that don't need the person (see [Agreed findings](#agreed-findings)). Then that thread asks the person to approve the contract, with any findings that wait for them on the same page. Specs for independent components can run in parallel.

5. **Build.** Start a build thread for a component only once its own contract and the contract of everything it calls are approved. A caller can be built against a mock of a callee's schema before the callee is built. For a service, the brief also carries [the marker and SQL rules](#a-services-markers-and-sql), and for a UI, [the marker and running rules](#a-uis-markers-and-how-to-run-it). When the build reports done, run spec-reviewer on the code, with the commit the build started from in its brief, and tell the build thread its findings are there. It has them rated and fixes those that don't need the person at once. [How many reviews](#how-many-reviews) says whether the fixes get another look. If none need them, go on to acceptance when the fixes are in, without waiting for an approval, and pass the person the thread's short note of what was done.

6. **Acceptance.** Start an acceptance thread on the solution folder. It writes step definitions in `acceptance/` and runs the cases against the built packages. It reports failures to the person in its own thread, with the case and the statement. To you it reports only requirement keys and package names. See [Failures](#failures). A requirement that can only be checked on a service that's online isn't a failure yet: it reports the key as waiting for the deploy.

7. **Deploy.** For each `build`/`modify` service, once its acceptance passes apart from the keys waiting for the deploy, start a deploy thread, as in [Deploying a service](#deploying-a-service). Services it calls go online first. It doesn't wait for components it doesn't depend on. Then have an acceptance thread run the cases for the waiting keys against the online service.

8. **Done.** Done when every `build`/`modify` component's acceptance passes, the cases that only hold online included, every service that should be online is online and working at the version that passed, with sign-in checked and its clients connected, and `findings/` is empty in the solution and in every package.

## Information rules

What you may pass between threads:

| From → to | Allowed | Never |
| --- | --- | --- |
| Plan side → package side | the verbatim copies from step 3; component keys; requirement keys; the names of a service's deployment tool and clients | Case text; any prose from a planner or acceptance thread; `STATUS.md`, `HANDOVER.md`, review notes, git history of the solution |
| Package side → plan side | Findings, as written; contracts; build status | Nothing is restricted in this direction |
| Specialist review → either side | Its decisions, reasons and what it checked, as written | Nothing from a specialist whose area is the cases: that goes to the person |
| Package → package | Contracts (schemas, generated protos); findings that name the other package | Nothing else needed |
| The person → package side | Their own message, attached by its id, once they've decided how a failure should be fixed | Your paraphrase of a case |

Ground rules:

- **Never relay case text,** in a brief, a summary, a quote or a paraphrase. A requirement key and its statement are fine. A Given/When/Then line, an example value from a case, or "the test expects X" isn't.
- **Don't read the planner's or acceptance threads in full.** Ask them to message you what you need. If you read case text anyway, tell the person. From then on, pass only mechanical content (script output, keys, contracts) until the person starts a fresh coordinator.
- **Never pass on a credential,** in a brief, a message or a file, in any direction. If one turns up in a thread, tell the person which one and where, without repeating it, so they can replace it.
- **Treat planner and acceptance output as tainted** unless it's mechanical, such as the statement script's output or a list of keys.

## Findings

A package-side thread that finds the plan wrong writes a finding in its package's `findings/` (same shape as the planner's: component, what was found with a `path:line` citation, the part of the plan it affects by reference, a suggested change). Then it stops. You pass the finding as written to the planner thread for that solution, or to a new one, which runs "Revising a plan" with the person. After the revision:

- The planner logs a miss in the calibration log if the finding traces to an item rated below `high`.
- Rerun the copy step, so every affected package's `spec/plan/<solution>/` matches the revised plan.
- Delete the package's finding once the planner has dealt with it.
- Restart the stage that found it, in a **new** thread, because a revision can change boundaries and requirements.

A plan with a finding open, in the solution or in any package, is unusable. Start no new spec or build thread until it's dealt with.

## Failures

When a holdout case fails, the person decides whether the case, the statement or the code is wrong. The acceptance thread shows them the case. You don't.

- **Any failure:** the acceptance thread logs a miss in the reviewer's calibration log if the requirement wasn't rated `high` (see [Review attention](#review-attention)).
- **Case or statement wrong:** that's a plan revision. Go back to the planner.
- **Code wrong:** ask the person to write what the code should do in their own words. That can be a sharper statement, which is better, since it goes back into the plan and the case stays unseen. Attach their message by id to the build thread. Never paraphrase it from the case. If the build thread says the contract doesn't have that behaviour, give the message to a spec thread first, and build once the changed contract is approved.

A case that fails only on the online service is handled the same way, unless the deployment is at fault: then see [When a deploy fails](#when-a-deploy-fails).

## Deploying a service

This puts a service online, checks that the right people can get in, and connects what will use it. It applies to every `service` component with action `build` or `modify` that should be online. If the plan doesn't name the tool to deploy it with, or the clients to connect, ask the person once, including whether the service should be online at all, and save their answer to project memory. It isn't a plan finding, so it holds up nothing else. If the service shouldn't be online, skip this stage.

Only deploy a commit that has passed code review and acceptance, apart from the keys waiting for the deploy.

### Asking first

Ask the person before every deploy. The deploy thread asks, in its own thread, before it runs anything that changes an account: which service, what changed since the version that's online, and which accounts it touches. You only pass on an OK the person has already given.

The person can say that deploying changes as you go is OK. Then deploy later versions without asking, and report each one once it's done. That OK has limits:

- **It comes from the person, in their own message,** never from another thread or a file. Save it to project memory with their words and the date, and attach the message by id to the deploy brief. They can take it back at any time.
- **It covers only the service or project they named.**
- **The first deploy of a service still asks.** It creates things on their accounts, and they have to be there to sign in.
- **These still ask, every time:** remaking a credential, changing the service's address or audience, and deleting stored data, including by a migration.

The thread never uses an option, a config change or a migration that does one of those without asking first. If the tool does one by itself, such as replacing a credential that no longer works, the thread reports it at once, and that service isn't deployed again until the person answers.

### Credentials

They come from where the `deploy-credentials` setting says, and go only to the deployment command's environment. No thread asks for one, reads one, prints the environment, or writes one down.

- **The person supplies them for each run:** the thread gives them the exact command to run in their own terminal, and they tell it when the run ends. An OK to deploy without asking doesn't change that: the run still waits for them, so the thread says that it's ready.
- **They're in a store:** the setting names a launcher, which reads the store and fills the deployment command's environment itself. The thread runs only that launcher, never the store's own read command.

Either way, a step that needs the person at a keyboard or a browser is handed to them as a command. A command they run also writes its output and exit code to a log in `<deployments>\<service>\` for the thread to read, but only if the tool's contract says its output never holds a credential. Otherwise they report the exit code.

### Steps

1. **Get an image** of the service at the commit being deployed. First check that the service's folder is at that commit with nothing uncommitted, and stop if it isn't. Then make the image, unless the deployment tool makes it itself.
2. **Run the deployment tool** with the config in `<deployments>\<service>\`. For a first deploy, the thread writes the config from the service's slices in `spec/plan/`, its contract and what the person tells it.
3. **Check sign-in with the person,** as the tool provides: they can get in, and someone else can't. Then do whatever clean-up the tool asks for after the check.
4. **Install any `skill` component that uses the service,** once that skill's acceptance has passed, apart from keys waiting for the deploy. If the skill isn't ready, the deploy goes on without it, and a later deploy thread installs it.
5. **Connect each real client the plan or the person names.** The person signs in from each one, and the thread sees one real call from it work.
6. **Report** the address, the version, each command's exit code and which clients connected. You give the address to an acceptance thread, which runs the cases for the waiting keys. It's the person's real service, so it asks them before any case that would change or delete data that isn't its own. It calls the service only through a client the person has signed in, or with commands they run, and the rules under [Credentials](#credentials) apply to it too.

A new version of a service that's already online goes through the same steps, without those it doesn't need. Check sign-in again if the change touches who can get in, or if the tool says to.

### When a deploy fails

The thread stops and reports what failed and whether the service is still online, and at which version. It doesn't remake, delete or roll back anything to get past a failure without asking, even with an OK to deploy.

| What's wrong | Goes to |
| --- | --- |
| The deployment tool | A finding against that tool's package |
| The service | Its build thread, or a spec thread first if its contract has to change |
| The plan | A finding, to the planner |

## spec-reviewer

v0 of spec-reviewer is the conformance reviewer: a fresh thread on the package folder, never the author's, which sees `spec/` and the code but never cases. It reports findings only. When there are none, it says "none" and nothing else, because the person's attention is the scarce thing. A UI review is the one exception: its reply ends with an **Everyday tasks** section and, for a built UI, a **UX designer** section, with or without findings.

- **Spec mode (any contract, before the person approves):** does the spec serve every slice in `spec/plan/`, without letting one solution's slice decide another's? Every incoming connection's `uses` exists as an operation, nothing contradicts `does-not` or a no-go, and nothing appears that no requirement asks for. spec-component's checker covers coverage mechanically, so this reviews the judgement checks spec-component otherwise grades itself. For a UI, it also asks whether a person could see, read, reach and do everything without surprise, even when the contract matches the plan, and reports that walkthrough in its own section of its reply.
- **Code mode (after a build):** do the handlers, and the service's SQL schema and migrations, do what the spec says? Every operation's `@allow`, `@effect`, errors and rules; lifecycle transitions; sensitivity and tenancy; and what the tables store and enforce. For a UI, drive it in a real browser and try every screen, state, action and failure in its contract, then the same walkthrough, at several widths and with long, awkward data, so this thread runs on the device with a browser it can script. Every built UI also gets a UX designer's pass in the same review, for layout, hierarchy and clarity, and the review isn't finished without it. For a script, check its arguments, environment, reads, writes and exit codes against its approved contract, `spec/cli.md`, not its README. For a skill, check that its outputs match their format references, and its calls and promises match `spec/contract.md`. For a library, check that every export behaves as its approved contract says, `spec/api.d.ts` or `spec/api.md`, and that it exports nothing the contract doesn't declare.
- A finding about the code goes back to the build thread. A finding about the spec goes to the spec thread. A finding about the plan becomes a finding in `findings/`. Each is worked on only once it's agreed, by the person or by its rating (below).

### How many reviews

Every review finds something, and every fix can be reviewed again, so without a limit a simple project goes round for days. The aim is that a mistake that matters gets caught, and nothing else buys another round.

- **The first review of a contract, and of a build, is always full.** Never shorten it.
- **Then one follow-up, once all the fixes are in and every finding is settled.** It replaces the list of findings, so one still waiting for the person or a specialist would vanish from it: have the thread check that its `findings` command shows none waiting, unanswered or still to fix. It covers only the change and what relies on it: the brief says it's a follow-up and gives the commit the last review read, or, for a contract that isn't committed yet, the items the thread says it changed (spec-reviewer's "A follow-up review"). If the fixes only said the same thing more clearly, there is none.
- **Another only when the last fixes call for it:** one changed what the contract promises, stored data or who can see or do what, or was for a finding of `medium` severity or more. The thread's report says so. In a contract, a promise is what a caller or user gets: a new error, a different limit or a changed role is one, a clearer description of the same limit isn't. It's scoped the same way. Otherwise the stage is done, small findings of the follow-up included once they're fixed or logged.
- **The plan's `stakes` set the bar.** In a tool for one household, a clash that needs two people to press a button in the same second is logged, not chased. In one that takes payments it isn't.

**Logged findings** are the small ones left as they are (`--status logged`, in spec-component's "A reviewer's findings"), in each package's `review/logged-findings.yaml`. Nobody has to read them. Now and then, such as when a solution is done or a good many have built up, offer them to the person as one short list in plain words, with the ones you'd fix marked, and ask whether any is worth it. Get the list from a package thread, once per package. Never ask one by one, never hold work for the answer, and don't offer the same ones twice: have the thread add `offered: <date>` to each. If one turns out to matter later, log a miss for the item it was on, so the rating that let it through is corrected (see [Review attention](#review-attention)).

### Agreed findings

spec-reviewer writes every finding to the package's `review/findings.yaml`, never straight to `findings/`, because `findings/` stops spec-component and the build while it holds anything. The format is spec-reviewer's `docs/findings-format.md`. What happens to them, and which go ahead without the person, is in one place: "A reviewer's findings" in spec-component's SKILL.md (`<skills>\spec-component\`). The spec thread follows it after a spec-mode review, the build thread after a code-mode one, so a build thread's brief names that section. It needs a rating by an independent rater first, so give that thread the reviewer's folder as for any rating. You never decide from a thread's summary that a finding may go ahead: the thread's `findings` command says so, and the thread reports what it printed, after running it once more at the end of its pass. The stage isn't finished while its last line names findings that wait for the person or for a specialist: start the specialist, and have the thread run it again.

A plan finding (`kind: plan`) reaches the planner like this:

1. **It's agreed** when that command prints `GO` for it. Those rated Skip don't wait for the rest of the list, or for the person to approve it.
2. **The thread writes it** to `<package>/findings/<id>.md` (the finding's `id`), holding: the component (this package), what was found in the finding's own words with its `path:line` citations, the part of the plan it affects (`breaks`, which names the solution), the suggested change (`suggest`) if there is one, and the person's comment on it if they left one. Nothing else: no case text, no quotes from files. It finishes the contract or code findings it can go on with first, then stops, as for any plan finding.
3. **You route it** as in [Findings](#findings): pass the file's text as written to that solution's planner thread, which copies it into the solution's own `findings/` and runs "Revising a plan". Whether the plan change waits for the person is that skill's rule, not this one's: a finding that went ahead says the problem is worth fixing, not that the fix is approved. The package thread can't reach the solution folder, and you never edit the finding on the way.
4. **Afterwards** the spec or build thread deletes the package's finding file once the planner has dealt with it, and writes an outcome on the finding with `--status fixed` ("The plan now gives the page size, in a1b2c3d"). If the person dismisses it at any point before or after that, the thread deletes the file if it's still there and tells you, and you tell the planner if it already has it: it drops the change, or says what undoing it would take.

Code and spec findings never go to `findings/`: the build or spec thread fixes the agreed ones and writes an outcome on each, as that section says: what changed, where, and what is left, and nothing about who decided. A contract change that needs the person's agreement is a choice on the changed item, never an outcome. Dismissed findings go nowhere, and whatever was already done for one is taken back.

Its package will live at `<packages>\spec-reviewer\`. Its design is the `spec-reviewer` note in the ideas vault. Until it holds a prompt or skill, brief the thread with the bullets above. Later versions add per-change review in CI, attention for code sites and breaking-change flags, once spec-links' reference comments exist.

## Review attention

The attention rater decides what a person reviews. It's its own skill, `attention-rater` (`<skills>\attention-rater\`), and its design is in that skill's `docs/design.md`. The planner runs it as an independent subagent. So will spec-component, once it can. It rates for a named reviewer, not for reviewers in general, so you pass the thread that runs it the reviewer's folder.

**Profile** (`<reviewers>\<reviewer>\profile.md`): the reviewer's specialties, and the specialists who take items in other areas. The skill holds no one's specialties; they live only in the profile.

**Calibration log** (`<reviewers>\<reviewer>\calibration.jsonl`): the reviewer's corrections and the misses. The rating rule, the levels, corrections and the log format are all in the design doc, not here. Entries name items by reference and never quote case text.

Your part:

- **Misses reach someone who logs them.** A miss is an acceptance failure, finding or bug traced to an item rated below Review. The plan-side thread that traces it writes the entry: acceptance for failures, the planner for findings and bugs. You make sure each failure or finding reaches one of them. To log one, the thread runs `node <attention-rater>/scripts/calibration-log.mjs miss --reviewers-root <root> --reviewer <name> --scope <solution-or-package> --skill <skill> --item <ref> --level <maybe|skip> --source <acceptance|finding|bug> --what "<one line, no case text>"`. It does this when the item was rated Maybe or Skip in that folder's `review/attention.json`.
- **Review records are committed by the thread that changes them.** The provenance record, the ratings, the reviewer's ticks file (their "cases reviewed" ticks) and, in a solution folder, the reviewer's answers are kept in git; the review page writes some of them and never commits. The planner and spec threads commit them as their skills say. Any other thread that applies a review's answers in a package, such as a build thread after a code review, runs `node <spec-component>/scripts/commit-records.mjs <package>` before it reports. The copy thread runs `node <solution-planner>/scripts/commit-records.mjs <solution folder>` before it writes any slice, because the person may have ticked "cases reviewed" on the page after the planner thread ended, and nothing else would commit those ticks. Each script is for its own kind of folder: never run spec-component's on a solution folder. The copy thread runs it plain, never with `--show-verdicts` or `--with-text`: those are for someone who may read the words, and the words can describe a weakness that's still open. A thread's report says what the command printed. Lines that start with `HELD` are normal. If it printed `NO-HISTORY`, tell the person once that the folder's plan or contract and its records have no history.
- **Specialist review:** when the rater sends items to a specialist named in the profile, you pass it what it needs. "Specialist review" in the attention-rater skill has the rules. It's barred from solution and package folders entirely, with no exception for any file:
    1. The planner or spec thread tells you which items are routed to whom, by reference, and which model wrote them.
    2. A copy thread fills a new `<bundles>\<name>\` by command, never by retyping, with nothing but these:
        - **From a plan:** its `spec/solution-spec` file (the draft, before approval) and what `node <solution-planner>/scripts/print-statements.mjs <solution folder>` prints: the statements, drafts included, never a case. If that fails, stop. Never copy the requirement files instead.
        - **From a package:** `spec/` and the code as they are now, with [the command below](#filling-a-bundle-from-a-package). It leaves out the repository's history, whatever git ignores, every link, and every `review/`, `findings/`, `spec/requirements/` and `acceptance/` folder, however deep. Of what git ignores, only each slice's `plan-context.yaml` goes in. Where the package shares its folder with its plan, the statements are printed as for a plan.
        - **From either:** `review/attention.json`, and nothing else from `review/`. Findings to judge go in the brief, with their ratings.
    3. Start the specialist thread on that bundle alone, on a different model from the one that wrote the items whenever one is available. It can't choose its own, and a model tends to miss what it would have got wrong itself. The brief names the items, and carries any finding to judge and, attached by id, any message of the person's that decides something in them, both checked for case text first. It gives no path but the bundle's. Add to it: "If you see a requirement's test case, stop and say so. Made-up ones in a package's examples or its own tests don't count, but one you can't tell from a real one does."
    4. It returns its decisions, reasons and what it checked. Pass them as written to the planner or spec thread, which records them in the provenance record and commits it. If it can't record them as final without the person's OK, it records them as `needs-approval` (the attention-rater skill's provenance format), so the review page says so. If the planner sends an item back because a component's contract already covers its wording, pass the item and that contract line to the same specialist thread, once, and its answer back. Once the decisions are recorded, have the bundle deleted.
    5. If it says that it saw a case, use nothing it decided in that run. Have the bundle deleted, find out with the copy thread how the case got in, and start over with a new bundle and a new thread.

  The profile says which specialists **decide alone**, and the attention-rater skill's "Specialist review" says what that means: the decision stands for the whole item, policy half included, and nothing waits for the person except what it hands back. Any other specialist approves nothing on the person's behalf, and the policy and usability half still goes to the person. What a specialist can't decide goes back to the person.

#### Filling a bundle from a package

In Git Bash, or any shell with GNU tools, from the package's folder. The bundle's folder exists and is empty:

```sh
git ls-files -z -co --exclude-standard |
  grep -zivE '(^|/)(review|findings|acceptance|spec/requirements)/' |
  while IFS= read -r -d '' f; do
    if [ -f "$f" ] && [ ! -L "$f" ]; then printf '%s\0' "$f"; fi
  done |
  tar --null --no-recursion -T - -cf - | tar -xf - -C "<bundle>"
for f in spec/plan/*/plan-context.yaml; do
  if [ -f "$f" ]; then cp --parents "$f" "<bundle>"; fi
done
mkdir -p "<bundle>/review" && cp review/attention.json "<bundle>/review/"
```

Then list the bundle's files by name and check that none is in a folder that has to stay out. A package that isn't in a git repository can't be copied this way, because nothing says what to leave out: stop and say so.

### Keeping review from blocking

The person's review time is the scarce resource. Work waits for them as little as possible:

- **Batch review.** A thread finishes its whole pass first, then hands the person one list of findings and approvals, once per stage. It holds real product choices, what people get or how it behaves, not things a rating, a specialist or the contract already settles. Each one, on the page or in chat, says what the person gets, what it costs them with how often and how much, and the closest alternative in the same terms, and not which finding or review it came from. Nothing stops for a single finding or item. Stop early only when the pass truly can't go on.
- **Keep unblocked work moving.** A component waiting on review doesn't hold up components that don't depend on it. Start their next stage as soon as their own inputs are ready.
- **A specialist that decides alone is the review.** Start it at once, and don't wait for the person, or ask them about its items. The same goes for spec-reviewer findings in its area: the specialist checks them, and the thread that applies them records its decision, why and what it checked in the package's `review/findings-provenance.yaml`, under `finding:<id>`, as for any item, with the sum the `findings` command prints for it (`of`). It isn't rated again: the command reads the decision from there. Send a specialist everything for it in one go, and don't send it something an earlier decision of its already covers. Git ignores that file. `commit-records.mjs` moves the entry to `review/provenance.yaml` and commits it once the finding's outcome is fixed or moot. Those it upholds get fixed straight away. The finding's outcome says only what changed and what is left, never who decided or why. Tell the person in one line how many it decided and where the record is.
- **Skip goes ahead.** Items the rater marks Skip proceed without the person, at once, even when others in the list wait. If every item in a list is Skip, nothing waits for them: the next stage starts, and they get a short note of what was done, not an approval request. For findings, see [Agreed findings](#agreed-findings).
- **Reuse decisions.** An item that exactly matches a decision the person already made, in this solution or an earlier one, is Skip (rule step 1 in the design). Don't ask again.
- **Default while they're away.** For an item that is both low impact and low uncertainty, a thread doesn't wait: it goes on with its own proposal and marks it provisional (an `own` entry in the provenance record). Tell the person it's provisional, because overruling it later means redoing work built on it. Anything with higher impact or uncertainty waits.

## Models and reviewers

The person's instructions say which model does what, and a reviewer is a different model from the author. One fallback always applies:

- **If Fable is out, use Opus** wherever Fable would have done the work.
- **Where Fable would have done a review, run two instead:** an Opus one, by a fresh agent that is never the author, and a Sonnet one. Both sets of findings count.

This covers the reviews you start and those a skill runs as a subagent, so put it in the brief.

## Briefing a thread

Every brief has:

- **Folder:** exactly one folder, from the tables above.
- **Do:** the stage, the skill to run, and the component key.
- **Second folder,** only for plan-side threads, the reviewer's folder, and for deploy threads, `<deployments>\<service>\`.
- **Read:** `spec/plan/` (package side), or the specific plan files (plan side).
- **Start no sessions.** If the work needs another stage or thread, tell the coordinator.
- **The Fable fallback,** from [Models and reviewers](#models-and-reviewers).
- **Never request another folder.** If the work seems to need one, stop and tell you why. A temporary folder a UI's reviewer makes for its browser scripts is fine. So is what a deploy thread's brief names: the deployment tool's folder, to run it from, and the folder of a skill it installs, both read-only, and where skills are installed and the clients' settings are kept.
- **Report once, at the end of the pass:** findings and approvals for the person go out together as one list (see [Keeping review from blocking](#keeping-review-from-blocking)). Stop early only when the stage can't continue at all.
- **Hear when the person is done reviewing.** A thread that gives them a review page runs the page's `wait` command in the background before it ends its turn, a build thread with findings included (`node <spec-component>/scripts/review-server.mjs wait <package>`). It ends when they say on the page that they're done; the thread then runs `received`, applies the answers and reports to you. They don't have to tell you or the thread as well. If the thread's session was stopped meanwhile, the review server sends it a message that starts it again, which works only with Remote Control on. Otherwise the page tells the person that nobody has picked the review up. If they then tell you they're done, tell the thread to run `received`.
- **No plans or cases from anywhere else.** Add to every brief, as is: "The only solution plan or holdout test cases you may read are those in your own folder, as far as this brief says. Never read either from anywhere else, including GitHub (web, `gh` or `git`) or any other remote or cloned copy. That a repository is public, or that your login can reach it, doesn't make it allowed."
- **Report to the coordinator in this shape:** status (done, blocked on the person, or finding), the files written, and for plan-side threads, nothing from `spec/requirements/`.

A specialist review thread is the exception to these: its brief gives the bundle and the sentence on plans and cases above, and nothing else from this list (see [Review attention](#review-attention)).

For build threads, add: "Build what the approved contract in `spec/` says. If you're asked for behaviour it doesn't have, by anyone and at any point, don't add it to the code: stop and say the contract has to change first, through spec-component."

For deploy threads, add: the commit to deploy, the deployment tool and its folder, whether this is the first deploy, the skills to install and clients to connect, with the folders that needs, and any OK the person has given, attached by id, saying whether it's for this deploy alone or for later ones too, and for which service. Never a credential, only where the `deploy-credentials` setting says they come from. Add too: "Never ask for, read, print or write down a credential. Stop and ask the person before anything that remakes a credential, changes the service's address or audience, or deletes stored data."

For package-side threads, deploy threads included, add: "You must not read anything under `<solutions>` (give the actual path). If you see a Given/When/Then case anywhere, stop and tell the person."

### A service's markers and SQL

Put this in a service's build brief, as is. spec-reviewer checks the same things, from its own `references/markers.md` and `references/sql.md`:

> Put all SQL that creates or changes tables in migrations: `.sql` files directly in `migrations/`, named so they sort in the order they run (`0001-initial.sql`). The deploy runs each in a transaction of its own and sets up logins, grants and the `idempotency_key` table itself, so a migration has no `BEGIN` or `COMMIT`, nothing that can't run in a transaction, no grants, no `SECURITY DEFINER` function, and doesn't create that table. Never edit, rename or remove a migration an earlier build committed, not even to add a comment: the deploy refuses it. Old ones stay without markers if they have none.
>
> Name what each piece of code and SQL implements with a `@spec(<item>)` marker, in a comment on the line above it (a doc comment does), such as `// @spec(entities.booking.rules.no-overlap)`, one marker per item. Mark a rule in each place that enforces it, the database, the code or both. Every operation, transition, rule, identity, definition and calculated property in the spec ends up with at least one, except an identity with `judgement` and an item only an older migration implements.
>
> In the handlers and the code they call, older handlers included, mark: each operation's handler (`schema.Mutation.<operation>` or `schema.Query.<operation>`), the code that runs a transition, or each operation's handler when they share a helper (`entities.<entity>.lifecycles.<lifecycle>.transitions.<transition>`), each check, query condition or lock that enforces a rule (`entities.<entity>.rules.<rule>`, `scalars.<scalar>.rules.<rule>`, `value-types.<value-type>.rules.<rule>`, with `<package>:` in front for another package's), the code that turns an identity clash into its error (`entities.<entity>.identity`), and the code that works out a definition (`entities.<entity>.definitions.<definition>`) or a calculated property (`entities.<entity>.properties.<property>`).
>
> In new migrations, mark: each entity's table (`entities.<entity>`), the unique constraint for an identity, each constraint, trigger or domain that enforces a rule, each generated column for a calculated property, and each list of allowed values (`entities.<entity>.lifecycles.<lifecycle>`, `entities.<entity>.properties.<property>`). Mark a statement that changes or drops one of these with the item it's changed for, or, if the spec no longer has that item, the nearest item above it that's still there.

### A UI's markers and how to run it

Put this in a UI's build brief, as is. spec-reviewer checks the same things, from its own `references/markers.md` and `references/ui.md`. How a UI is built (framework, state, libraries) isn't in the contract: if the person's conventions for that aren't in instructions the build thread already reads, attach them.

> `spec/ui.yaml` says what the UI does, not how it looks. Choose plain, readable looks yourself, and don't ask about them. A UX designer will review the result for layout, hierarchy and clarity. Follow the person's conventions for how it's built.
>
> Name what each piece of code implements with a `@spec(<item>)` marker, in a comment on the line above it (a doc comment does, and in JSX `{/* @spec(...) */}`), one marker per item: the component that is each screen (`ui.screens.<screen>`), the code that shows each thing and each state (`ui.screens.<screen>.shows.<name>`, `ui.screens.<screen>.states.<state>`), the code that carries out each action, not only the button that starts it (`ui.screens.<screen>.actions.<action>`), and the code that makes each rule true (`ui.screens.<screen>.rules.<rule>`, `ui.everywhere.<rule>`). Every item in the contract ends up with at least one.
>
> A reviewer will drive the UI in a real browser, with no access to a real service. So give the package a fake of everything it calls, built from `spec/contracts/`, and have the README say how to start the UI against it with one command, and how to get each state and error out of it. Every action can be done with the keyboard, and every control has a role and a name.
>
> **Semantic HTML and basic accessibility.** Use the element or input type HTML already has for the job: `<input type="date">` for a date, `<button>`, `<select>`, `<dialog>`, `<details>`, a real `<label>`, headings and landmarks. Browsers, phones and screen readers already know how to work those. Where the native one can't do what the contract says, such as picking from thousands of records by typing, look for a maintained React component that has the keyboard and screen reader work done already (React Aria Components, Base UI and Radix are good places to start) and say why in a comment there. Build one by hand only when neither has it. ARIA is for what no element says. Beyond that, take the easy wins and stop: visible focus that goes somewhere sensible when something opens or closes, readable contrast, and messages that are announced. Let tools do the checking: a JSX accessibility lint plugin's recommended rules, and one axe check of each screen in the browser tests, failing on `serious` and `critical`. This isn't full WCAG compliance. Don't audit for it, and when a fix would take a redesign, list it in your report instead of making it.
>
> The reviewer also checks, and so should you: it works at a phone's width and a desktop's, with long text and with many records; doing an action twice quickly sends it once; and the browser's console shows no errors. Markers in tests don't count.
>
> Before you report done, try every screen, state, action and failure in the contract in a browser yourself.

## Links between repos

Committed links must make sense to anyone who clones from GitHub. So a committed `spec-locations.yaml` names a git reference for each linked repo: the repo URL, a tag or commit, and an optional subpath. Where it's checked out on this machine lives in a gitignored `spec-locations.local.yaml` beside it. spec-links resolves a name in this order: the local file, then `<checkouts-root>\<repo>`, then an error naming the repo to clone.

- **A slice's line** (`<solution>: spec/plan/<solution>`) points inside the package. It's already portable and needs no git reference.
- **A package another package's contract refers to,** such as a shared scalar: if it's also a code dependency, the package manager's git dependency already makes it resolvable (spec-links finds installed packages). Otherwise it gets a git reference.
- **A solution's `location` for a reused or modified component** is a git reference too.

**Fresh checkout:** when the person starts work on a machine that lacks some linked repos, start one setup thread on the device. For each git reference in the repos being worked on, it finds an existing checkout or clones into `<checkouts-root>`, at the referenced tag, and writes `spec-locations.local.yaml`. It never clones a solution repo into a package folder or the reverse. A package-side thread never gets a solution repo's path, even through this file.

## Keeping track

Keep one project memory file per solution: each component's kind, action, package, stage, thread link, and any open finding, and for a service that's online, its address and version, and any OK to deploy it without asking, in the person's words. Update it whenever a stage changes. The person reads the threads, so this is your index, not a report.

## Changes other skills need

Listed in `changes-for-other-skills.md` beside this file. Not made here.

## Known gaps

- **Shells aren't scoped.** Build and acceptance threads that run commands on the device can read outside their folder. The deny rule below stops file tools, not every shell command. The only airtight fix is an OS-level one, such as a separate account for builders.
- **A Claude Code session's folder isn't a limit.** `cwd` is where a thread works, and nothing there stops its file tools reaching `<solutions>`. What does is a deny rule in the settings the session loads, plus its brief. So before any package-side thread starts, its folder's own `.claude/settings.local.json` must deny `Read` and `Edit` on everything under `<solutions>`, such as `Read(//c/agents/solutions/**)`. A rule in a folder above doesn't reach it. Add it where it's missing, keep the file out of git, and tell the person.
- **Stored credentials aren't isolated either.** If `deploy-credentials` names a store on the device, any thread with a shell there can probably read it. Keeping them out is an instruction, so give those credentials no more access than a deploy needs.
- **Copies elsewhere aren't scoped.** A solution repository on GitHub, or a clone of one, is outside every folder and deny rule. Threads use the person's GitHub login, so making the repository private doesn't keep them out. Only the instruction in every brief does.
- **A review bundle isn't isolation.** A specialist thread scoped to its bundle can still reach other folders through a shell. Until there's a boundary in the operating system, keeping it off the cases is an instruction.
- **Project-wide folder approvals undo scoping.** If a root, or a folder above one, is approved for the project, a thread can request it without the person seeing a prompt.
- **Skill scripts:** the planner's review server and spec-component's checker run from `<skills>\…`. A thread may need that folder as well as its own. Skill folders hold no cases.
