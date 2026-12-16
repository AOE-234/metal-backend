# Metal graphics development records

These records come from the graphics project that Smash Couch builds on. Its task counts refer to the graphics work. For the Mac app, see [what has been checked](../../smash-couch/STATUS.md) and [how to install it](../../smash-couch/HOW-TO-USE.md).

| Looking for | Open |
|---|---|
| Earlier Ryubing reference | [Source copy used for the P3.1 build record](https://github.com/AOE-234/metal-backend/tree/4e30a188c0e64b8de402137f09e0113e6dd55f2e/src/ryubing). The [Mac build](../../smash-couch/releases/59.0.0/) uses its own pinned version. |
| Original development milestones | [Roadmap](PROGRESS.md) and [next backend task](NEXT_TASK.md) |
| Decisions and earlier investigations | [Session index](SESSION_LOG.md) and [phase notes](../session-logs/) |
| Design and setup | [Architecture](../../blueprint/architecture.md) and [toolchain](../toolchain.md) |
| Development process | [Backend workflow](../../blueprint/agent-ops.md) and [original instructions](original-workflow.md) |
| Historical template publishing notes | [Operations manual](../../blueprint/operations-manual.md) |

From the repository root, use `python3 tools/verify_progress.py` to check the task records. After a roadmap change, `python3 tools/gen_next_task.py` refreshes the summary and next task. The optional commit hook does both steps.
