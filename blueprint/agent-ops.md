# Agent operation manual

## Four project records

| File | Role | Owner | Frequency |
|------|------|------|------|
| `PROGRESS.md` | State machine | Agent | Each task |
| `NEXT_TASK.md` | Current instructions | Script | Each commit |
| `SESSION_LOG.md` | Historical records | Agent | Each session |
| `blueprint/` | Technical specifications | Human | When changing the plan |

## Session lifecycle

```
Start → Read NEXT_TASK.md
     → Mark in PROGRESS.md 🔄
     → Execute according to blueprint/ specifications
     → Verify acceptance criteria
     → Mark in PROGRESS.md ✅
     → git commit (Conventional Commits)
     → python3 tools/gen_next_task.py
     → Append to SESSION_LOG.md
End
```

## PROGRESS.md status icon

`⬜` Waiting to start · `🔄` In progress · `✅` Completed · `🚫` Blocked · `⏸️` Skipped

## Commit format

```
<type>(<scope>): P{X}.{Y} <Task description> [done]

type:  feat|fix|docs|test|refactor|perf|build|ci|chore
scope: tools|demo|gal|metal|shader|cmd|test|docs
```

## Scope comparison at each stage

| Stage | Scope |
|------|-------|
| P0-P1 | tools |
| P2 | demo |
| P3 | gal |
| P4 | metal |
| P5 | cmd |
| P6 | test |
| P7 | perf |
| P8 | fix |
| P9 | docs |

## Blocking processing process

1. Mark the task as 🚫
2. Add to the Block list: Block ID / Description / Affected task / Solution
3. If it can be released by another task → transfer to execute that task
4. If human intervention is required → Report and wait

## Tool script

- `tools/gen_next_task.py` — Generate NEXT_TASK.md
- `tools/verify_progress.py` — Verify PROGRESS.md
- `.githooks/pre-commit` — Automatic verification when submitting + automatic generation
