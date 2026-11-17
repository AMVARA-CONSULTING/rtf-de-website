#!/usr/bin/env python3
"""
Accumulate real cursor-agent wall-clock seconds onto the active task file.

Used by agent-loop.sh after coding / handoff / testing / closing steps so
Redmine time_entry reflects execution time, not FEAT-creation→close calendar span.
"""
from __future__ import annotations

import argparse
import re
import sys
import time
from pathlib import Path

RUNTIME_LINE_RE = re.compile(
    r"^(\s*-\s*\*\*Agent runtime \(sec\):\*\*\s*)(\d+)(\s*)$",
    re.MULTILINE | re.IGNORECASE,
)
RUNTIME_META_INSERT_RE = re.compile(
    r"(^## Meta\s*\n(?:.*\n)*?)(^---\s*$)",
    re.MULTILINE,
)

STEP_GLOBS = {
    "feat": ("FEAT-*.md", "WIP-*.md", "UNTESTED-*.md"),
    "coding": ("WIP-*.md", "UNTESTED-*.md", "NEW-*.md", "FEAT-*.md"),
    "handoff": ("WIP-*.md", "UNTESTED-*.md"),
    "testing": ("TESTING-*.md", "CLOSED-*.md", "WIP-*.md", "UNTESTED-*.md"),
    # Trailing comma required: ("x") is a str, not a 1-tuple.
    "closing": ("CLOSED-*.md",),
}


def repo_tasks_dir() -> Path:
    # agents/lib/agent_runtime.py → agents/tasks/
    return Path(__file__).resolve().parent.parent / "tasks"


def _normalize_globs(globs: tuple[str, ...] | str) -> tuple[str, ...]:
    # Guard: a missing trailing comma turns a 1-tuple into a str; iterating a str
    # feeds pathlib.glob single characters and can raise IndexError.
    if isinstance(globs, str):
        return (globs,)
    return tuple(p for p in globs if p)


def candidate_tasks(tasks_dir: Path, step: str) -> list[Path]:
    globs = _normalize_globs(
        STEP_GLOBS.get(step, ("WIP-*.md", "UNTESTED-*.md", "TESTING-*.md", "CLOSED-*.md"))
    )
    found: list[Path] = []
    for pattern in globs:
        found.extend(tasks_dir.glob(pattern))
    root = tasks_dir.resolve()
    # Prefer root tasks/. For closing, also consider freshly archived files under
    # done/YYYY/MM/DD/ (030 often moves CLOSED-* before accumulate runs).
    out: list[Path] = []
    for p in found:
        if not p.is_file():
            continue
        parent = p.resolve().parent
        if parent == root:
            out.append(p.resolve())
    if step == "closing" and not out:
        done_root = (tasks_dir / "done").resolve()
        if done_root.is_dir():
            for pattern in globs:
                for p in done_root.glob(f"**/{pattern}"):
                    if p.is_file():
                        out.append(p.resolve())
    return sorted(set(out))


def pick_task(candidates: list[Path], *, since_epoch: float) -> Path | None:
    if not candidates:
        return None
    # Prefer files touched during / just after this agent run.
    recent = [p for p in candidates if p.stat().st_mtime >= since_epoch - 5]
    pool = recent or candidates
    return max(pool, key=lambda p: p.stat().st_mtime)


def read_runtime_seconds(text: str) -> int | None:
    m = RUNTIME_LINE_RE.search(text)
    if not m:
        return None
    try:
        return int(m.group(2))
    except ValueError:
        return None


def upsert_runtime_seconds(text: str, total_sec: int) -> str:
    total_sec = max(0, int(total_sec))
    if RUNTIME_LINE_RE.search(text):
        return RUNTIME_LINE_RE.sub(
            lambda m: f"{m.group(1)}{total_sec}{m.group(3)}",
            text,
            count=1,
        )
    line = f"- **Agent runtime (sec):** {total_sec}\n"
    # Prefer Meta section
    m = re.search(r"(^## Meta\s*\n)", text, re.MULTILINE)
    if m:
        # Insert after Meta heading, before next ## or ---
        start = m.end()
        # Find end of Meta block (next ## or ---)
        rest = text[start:]
        end_m = re.search(r"\n(?=## |---\s*$)", rest, re.MULTILINE)
        insert_at = start + (end_m.start() if end_m else 0)
        # If Meta has content, append before block end
        if end_m:
            insert_at = start + end_m.start()
            return text[:insert_at] + line + text[insert_at:]
        return text[:start] + line + text[start:]
    # Fallback: after first title line
    lines = text.splitlines(keepends=True)
    if not lines:
        return line + text
    return lines[0] + line + "".join(lines[1:])


def accumulate(step: str, seconds: int, tasks_dir: Path | None = None) -> Path | None:
    seconds = max(0, int(seconds))
    if seconds <= 0:
        return None
    tdir = tasks_dir or repo_tasks_dir()
    if not tdir.is_dir():
        print(f"agent_runtime: tasks dir missing: {tdir}", file=sys.stderr)
        return None
    # Files modified before this run started ≈ now - seconds
    since = time.time() - seconds
    target = pick_task(candidate_tasks(tdir, step), since_epoch=since)
    if target is None:
        print(f"agent_runtime: no task to attribute {seconds}s (step={step})", file=sys.stderr)
        return None
    text = target.read_text(encoding="utf-8")
    prev = read_runtime_seconds(text) or 0
    new_total = prev + seconds
    target.write_text(upsert_runtime_seconds(text, new_total), encoding="utf-8")
    print(f"agent_runtime: +{seconds}s → {target.name} (total {new_total}s)")
    return target


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    acc = sub.add_parser("accumulate", help="Add wall-clock seconds to the active task")
    acc.add_argument("--step", required=True, choices=sorted(STEP_GLOBS.keys()))
    acc.add_argument("--seconds", required=True, type=int)
    acc.add_argument("--tasks-dir", type=Path, default=None)

    rd = sub.add_parser("read", help="Print Agent runtime (sec) from a task file")
    rd.add_argument("task", type=Path)

    args = parser.parse_args(argv)
    if args.cmd == "accumulate":
        path = accumulate(args.step, args.seconds, args.tasks_dir)
        return 0 if path else 1
    if args.cmd == "read":
        text = args.task.read_text(encoding="utf-8")
        sec = read_runtime_seconds(text)
        print(sec if sec is not None else "")
        return 0 if sec is not None else 1
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
