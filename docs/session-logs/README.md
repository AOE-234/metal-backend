# How to archive session logs

This directory holds older entries from [the session index](../backend/SESSION_LOG.md), organized by phase and date.

## Why keep separate archives?

Long logs take more time to read, make old conclusions look current and bury key findings. Keeping task evidence, technical conclusions and session history separate makes each easier to review.

## Organizing the files

- Keep the index, current summary and latest three to five entries in [the session index](../backend/SESSION_LOG.md).
- Store the complete Phase 0 history in `phase-0.md` and Phase 1 in `phase-1.md`.
- Add `phase-2.md`, `phase-3.md` and further files as needed.

## Where to record each type of information

| Information type | Writing position |
|----------|----------|
| Current tasks and next steps | `NEXT_TASK.md` |
| Task status and evidence path | `PROGRESS.md` |
| Recent session summary | [the session index](../backend/SESSION_LOG.md) |
| Complete historical overview of the stage | `docs/session-logs/phase-*.md` |
| Stable technical conclusions | `docs/*.md` |
| Architecture decision | `blueprint/architecture.md` |

## Keeping the log current

At the end of each session, append a short entry to [the session index](../backend/SESSION_LOG.md). Once it contains more than five entries, move the older entries to the corresponding `phase-*.md` files in chronological order. Also record important findings in the relevant `docs/*.md` file so they can be found outside the log.
