#!/usr/bin/env python3
"""Generate NEXT_TASK.md from the task list in PROGRESS.md.

Use the active task or the first pending task. Include its ID and description
so the next contributor can pick up the work.

Usage: python3 tools/gen_next_task.py
"""

import argparse
import re
import sys
from datetime import datetime
from pathlib import Path

TASK_RE = re.compile(
    r"^\|\s*(P\d+\.\d+(?:\.\d+)?[a-z]?)\s*\|\s*(.*?)\s*\|\s*([⬜🔄✅🚫⏸️])\s*\|\s*(.*?)\s*\|\s*(.*?)\s*\|"
)
PHASE_RE = re.compile(r"^##\s*Phase\s+(\d+)\s*[:\uff1a—\-]\s*(.+?)\s*$")


def read_progress(progress_path: Path) -> str | None:
    """Read the progress file."""
    if not progress_path.exists():
        print(f"Cannot find {progress_path}")
        return None

    return progress_path.read_text(encoding="utf-8")


def parse_tasks(content: str) -> list[dict]:
    """Read the task table, keeping the phase associated with each row."""
    tasks = []
    current_phase = "Unknown"

    for line in content.splitlines():
        phase_match = PHASE_RE.match(line)
        if phase_match:
            current_phase = f"Phase {phase_match.group(1)} — {phase_match.group(2).strip()}"
            continue

        task_match = TASK_RE.match(line)
        if task_match:
            tasks.append(
                {
                    "task_id": task_match.group(1),
                    "task_desc": task_match.group(2).strip(),
                    "status": task_match.group(3),
                    "done_at": task_match.group(4).strip(),
                    "evidence": task_match.group(5).strip(),
                    "phase": current_phase,
                }
            )

    return tasks


def find_next_task(tasks: list[dict]) -> dict | None:
    """Return the active task or the first pending task."""
    for task in tasks:
        if task["status"] == "🔄":
            return task

    for task in tasks:
        if task["status"] == "⬜":
            return task

    return None


def find_current_phase(tasks: list[dict], task: dict | None) -> str:
    """Find the current phase."""
    if task is not None:
        return task["phase"]

    for task_item in tasks:
        if task_item["status"] in {"⬜", "🔄"}:
            return task_item["phase"]

    if tasks:
        return tasks[-1]["phase"]

    return "Unknown"


def task_counts(tasks: list[dict]) -> dict:
    """Count the tasks in each state."""
    total = len(tasks)
    completed = sum(1 for task in tasks if task["status"] == "✅")
    in_progress = sum(1 for task in tasks if task["status"] == "🔄")
    blocked = sum(1 for task in tasks if task["status"] == "🚫")
    pending = sum(1 for task in tasks if task["status"] == "⬜")
    skipped = sum(1 for task in tasks if task["status"] == "⏸️")
    percent = round(completed / total * 100, 1) if total else 0.0
    return {
        "total": total,
        "completed": completed,
        "in_progress": in_progress,
        "blocked": blocked,
        "pending": pending,
        "skipped": skipped,
        "percent": percent,
    }


def refresh_progress_stats(content: str, tasks: list[dict], next_task: dict | None, current_phase: str) -> str:
    """Recalculate the heading and summary from the task rows."""
    counts = task_counts(tasks)
    now = datetime.now().astimezone().isoformat(timespec="seconds")
    next_task_text = (
        f"{next_task['task_id']} — {next_task['task_desc']}"
        if next_task is not None
        else "None"
    )

    content = re.sub(
        r"^# Last updated: .*$",
        f"# Last updated: {now}",
        content,
        flags=re.MULTILINE,
    )
    content = re.sub(
        r"^# Current phase: .*$",
        f"# Current phase: {current_phase}",
        content,
        flags=re.MULTILINE,
    )
    content = re.sub(
        r"^# Progress: .*$",
        f"# Progress: {counts['completed']}/{counts['total']} tasks ({counts['percent']}%)",
        content,
        flags=re.MULTILINE,
    )

    stats_block = (
        "# ===================================================================\n"
        "## ── Summary ──\n"
        "# ===================================================================\n"
        f"- Total tasks: {counts['total']}\n"
        f"- Completed: {counts['completed']} ({counts['percent']}%)\n"
        f"- In progress: {counts['in_progress']}\n"
        f"- Blocked: {counts['blocked']}\n"
        f"- Skipped: {counts['skipped']}\n"
        f"- Pending: {counts['pending']}\n"
        f"- Current phase: {current_phase}\n"
        f"- Next task: {next_task_text}"
    )

    return re.sub(
        r"# ===================================================================\n## ── Summary ──\n# ===================================================================\n(?:- .*(?:\n|$))+",
        stats_block + "\n",
        content,
        count=1,
    )


def generate_next_task(progress_path: Path, output_path: Path) -> bool:
    """Refresh the progress summary and write the next task."""
    content = read_progress(progress_path)
    if content is None:
        return False

    tasks = parse_tasks(content)
    task = find_next_task(tasks)
    phase = find_current_phase(tasks, task)

    refreshed_content = refresh_progress_stats(content, tasks, task, phase)
    if refreshed_content != content:
        progress_path.write_text(refreshed_content, encoding="utf-8")

    if task is None:
        print("All tasks complete!")
        output_path.write_text(
            "# All tasks complete 🎉\n\n"
            "There are no pending tasks in PROGRESS.md.\n\n"
            f"Generated at {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n",
            encoding="utf-8",
        )
        return True

    title = "Current Metal backend task" if task["status"] == "🔄" else "Next Metal backend task"

    content = f"""# {title} — {task['task_id']} {task['task_desc']}

> Generated at {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
> Phase: {phase}

## Task details

| Field | Details |
|------|------|
| Task ID | {task['task_id']} |
| Task | {task['task_desc']} |
| Status | {task['status']} |
| Priority | 🔴 High |
| Prerequisites | See PROGRESS.md |

## Steps

1. Read the relevant section of `blueprint/architecture.md`.
2. Mark the task 🔄 in PROGRESS.md.
3. Complete the work.
4. Check the acceptance criteria.
5. Mark the task ✅ in PROGRESS.md.
6. Commit the changes using the Conventional Commits format.
7. Run this script again to refresh this page.

## After finishing

- Update PROGRESS.md by marking {task['task_id']} ✅.
- Run `python3 tools/gen_next_task.py` to generate the next task.
- Record the work in SESSION_LOG.md.

## References

- [Instructions for agents](../../AGENTS.md)
- [Overall progress](PROGRESS.md)
- [Technical specifications](../../blueprint/architecture.md)
"""
    output_path.write_text(content, encoding="utf-8")
    print(f"Generated {output_path}")
    print(f"Next task: {task['task_id']} — {task['task_desc']}")
    return True


def main():
    parser = argparse.ArgumentParser(description="Generate NEXT_TASK.md from PROGRESS.md")
    parser.add_argument("--path", default="docs/backend/PROGRESS.md", help="Progress file path")
    parser.add_argument("--output", default="docs/backend/NEXT_TASK.md", help="Output file path")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    progress_path = Path(args.path)
    output_path = Path(args.output)
    if not progress_path.is_absolute():
        progress_path = repo_root / progress_path
    if not output_path.is_absolute():
        output_path = repo_root / output_path

    success = generate_next_task(progress_path, output_path)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
