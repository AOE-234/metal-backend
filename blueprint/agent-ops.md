# Working on Metal graphics

For the Mac app, use the [contribution guide](../CONTRIBUTING.md). These records cover work on the graphics engine. The [old template instructions](operations-manual.md) are kept for reference.

| File | Purpose |
| --- | --- |
| [Roadmap](../docs/backend/PROGRESS.md) | Task IDs, status and evidence |
| [Next task](../docs/backend/NEXT_TASK.md) | Automatically generated from the roadmap |
| [Session index](../docs/backend/SESSION_LOG.md) | Results, decisions and unfinished checks |
| [Architecture](architecture.md) | Technical decisions and requirements |

## Update the records

1. Read the assigned task and its acceptance criteria. Check the architecture notes before starting.
2. Mark work in progress with 🔄 in the roadmap. Preserve the task ID and its prerequisites.
3. Record how you checked the work. Mark it ✅ only when the acceptance criteria are met. Use ⬜ for pending, 🚫 for blocked or ⏸️ for skipped.
4. From the repository root, run `python3 tools/gen_next_task.py`, then `python3 tools/verify_progress.py`. The optional [commit hook](../.githooks/pre-commit) also runs these commands.
5. Add the outcome to the session index and commit the related changes together. Write the summary in English.

The [original workflow](../docs/backend/original-workflow.md) records the project’s older directory layout, commit examples, design decisions and recovery procedures.
