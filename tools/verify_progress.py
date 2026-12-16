#!/usr/bin/env python3
"""Check the format and consistency of PROGRESS.md.

Check that
1. The summary matches the total and completed task counts.
2. At most one task is active.
3. Task IDs are unique.
4. Completed tasks have dates.
5. The percentage is correct.

Usage: python3 tools/verify_progress.py
"""

import re
import sys
from pathlib import Path

from gen_next_task import find_current_phase, find_next_task, parse_tasks, task_counts


def verify_progress(progress_path: Path, next_task_path: Path) -> tuple[bool, list[str]]:
    """Return the result and any problems found in the progress files."""
    errors = []

    if not progress_path.exists():
        errors.append(f"File not found: {progress_path}")
        return False, errors

    content = progress_path.read_text(encoding="utf-8")
    tasks = parse_tasks(content)
    counts = task_counts(tasks)
    next_task = find_next_task(tasks)
    current_phase = find_current_phase(tasks, next_task)

    # Allow only one active task.
    if counts["in_progress"] > 1:
        errors.append(f"Found {counts['in_progress']} active tasks. Only one can be active.")

    # Compare the heading with the task counts.
    if counts["total"] == 0:
        errors.append("No task rows found. Expected | P0.1 | Description | Status |")
    else:
        header_match = re.search(
            r"^# Progress:\s*(\d+)/(\d+)\s*tasks\s*\((\d+\.?\d*)%\)",
            content,
            flags=re.MULTILINE,
        )
        if header_match:
            reported_completed = int(header_match.group(1))
            reported_total = int(header_match.group(2))
            reported_pct = float(header_match.group(3))
            if reported_completed != counts["completed"] or reported_total != counts["total"]:
                errors.append(
                    "Progress mismatch. "
                    f"Heading reports {reported_completed}/{reported_total}, "
                    f"rows show {counts['completed']}/{counts['total']}"
                )
            if abs(reported_pct - counts["percent"]) > 0.1:
                errors.append(
                    f"Heading reports {reported_pct}%, rows show {counts['percent']}%"
                )
        else:
            errors.append("Missing heading: # Progress: N/M tasks (P%)")

    # Detect duplicate IDs.
    task_ids = [task["task_id"] for task in tasks]
    seen = {}
    for tid in task_ids:
        if tid in seen:
            errors.append(f"Duplicate task ID: {tid}")
        seen[tid] = True

    # Completed tasks require a date.
    for task in tasks:
        if task["status"] == "✅" and not re.search(r"\d{4}-\d{2}-\d{2}", task["done_at"]):
            errors.append(f"{task['task_id']} is marked ✅ without a completion date")

    # Compare the summary with the task table.
    expected_stats = {
        "Total tasks": str(counts["total"]),
        "Completed": f"{counts['completed']} ({counts['percent']}%)",
        "In progress": str(counts["in_progress"]),
        "Blocked": str(counts["blocked"]),
        "Skipped": str(counts["skipped"]),
        "Pending": str(counts["pending"]),
        "Current phase": current_phase,
        "Next task": (
            f"{next_task['task_id']} — {next_task['task_desc']}"
            if next_task is not None
            else "None"
        ),
    }
    for key, expected in expected_stats.items():
        stat_match = re.search(rf"^- {re.escape(key)}:\s*(.+)$", content, flags=re.MULTILINE)
        if not stat_match:
            errors.append(f"Missing summary field: {key}")
            continue
        actual = stat_match.group(1).strip()
        if actual != expected:
            errors.append(f"Summary field {key} reads {actual}, expected {expected}")

    # Check that both files identify the same task.
    if not next_task_path.exists():
        errors.append(f"File not found: {next_task_path}")
    elif next_task is not None:
        next_task_content = next_task_path.read_text(encoding="utf-8")
        id_match = re.search(r"\| Task ID \|\s*(P\d+\.\d+(?:\.\d+)?[a-z]?)\s*\|", next_task_content)
        if not id_match:
            errors.append("NEXT_TASK.md is missing the task ID")
        elif id_match.group(1) != next_task["task_id"]:
            errors.append(
                f"NEXT_TASK.md points to {id_match.group(1)}, "
                f"but PROGRESS.md indicates {next_task['task_id']}"
            )
    else:
        next_task_content = next_task_path.read_text(encoding="utf-8")
        if "All tasks complete" not in next_task_content:
            errors.append("No tasks remain, but NEXT_TASK.md does not show completion")

    return len(errors) == 0, errors


def main():
    repo_root = Path(__file__).resolve().parent.parent
    progress_path = repo_root / "docs" / "backend" / "PROGRESS.md"
    next_task_path = repo_root / "docs" / "backend" / "NEXT_TASK.md"

    print(f"Checking {progress_path} ...")
    passed, errors = verify_progress(progress_path, next_task_path)

    if passed:
        counts = task_counts(parse_tasks(progress_path.read_text(encoding="utf-8")))
        print(f"✅ Passed. {counts['completed']}/{counts['total']} tasks complete")
        return 0
    else:
        print(f"🚫 Verification failed with {len(errors)} problems.")
        for err in errors:
            print(f"  - {err}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
