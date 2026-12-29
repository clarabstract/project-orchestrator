# Project orchestrator skill

> **Status:** written by an AI coding agent from an agreed design and not yet reviewed by a person. See [AI-DECLARATION.md](AI-DECLARATION.md).

An agent skill that takes a software solution from a problem description to built packages, with its services online and its workflows on their schedule. The agent that runs it is a coordinator: it starts one thread per stage (planning, contracts, building, reviews, acceptance, deployment, scheduling), passes information between them and keeps track of where each component is. It doesn't plan, build or review anything itself.

Its main job is keeping the holdout test cases away from whoever builds. Each thread works in one folder, builders get requirement statements but never the test cases, and threads only hear from each other through the coordinator. This makes leaks less likely but doesn't rule them out: see "Known gaps" in [SKILL.md](SKILL.md).

It's written for Claude Code sessions and Claude project chats. The stages use [solution-planner](https://github.com/clarabstract/solution-planner), [spec-component](https://github.com/clarabstract/spec-component), [spec-reviewer](https://github.com/clarabstract/spec-reviewer) and [attention-rater](https://github.com/clarabstract/attention-rater). This is an experiment, and it may change between versions.

- [spec/contract.md](spec/contract.md): what it promises
- [SKILL.md](SKILL.md): what the coordinator does, and the settings it needs (the paths in it are examples)
- [changes-for-other-skills.md](changes-for-other-skills.md): working notes on what it needed from the other skills, some of it since done
