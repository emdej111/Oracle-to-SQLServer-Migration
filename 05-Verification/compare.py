#!/usr/bin/env python3
"""Run the same checks on Oracle and SQL Server and compare the output line by line.

Usage: 05-Verification/compare.py

Both sides of a check start at the same moment, because some results depend on
the current date. The raw output is written to 05-Verification/output/.
The exit code is 1 if a difference appears that is not on the list of known ones.
"""
from __future__ import annotations

import os
import subprocess
import sys
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "05-Verification"
OUTPUT = FOLDER / "output"
CHECKS = [
    "01-Row-Counts",
    "02-Format-Rounds",
    "03-Table-Hashes",
    "05-Business-Queries",
    "06-Behaviour",
    "07-Literal-Translation",
]

# Differences that are understood and accepted. The README explains each one.
KNOWN = {
    "B09": "decision: weights are kept with 3 decimals",
    "B13": "accepted: SQL Server ignores a space at the end",
    "A09": "accepted: an error ends the transaction of the caller",
    "A10": "accepted: sequences do not roll back",
}


def run_side(check: str, engine: str, suffix: str) -> list[str]:
    """Run one file on one database and return its result lines."""
    result = subprocess.run(
        [str(ROOT / "tools" / f"run-{engine}.sh"), str(FOLDER / f"{check}-{suffix}.sql")],
        capture_output=True,
        encoding="utf-8",
        env={**os.environ, "SQLCMD_OPTS": "-h -1"},
    )
    if result.returncode != 0:
        raise RuntimeError(f"{check} failed on {suffix}:\n{result.stdout[-2000:]}{result.stderr}")
    (OUTPUT / f"{check}-{suffix}.txt").write_text(result.stdout, encoding="utf-8")
    # Every result line starts with a letter, digits and |. Spaces are not
    # stripped here, a missing space is a difference like any other.
    return [
        line for line in result.stdout.split("\n")
        if line[:1].isalpha() and line[1:2].isdigit() and "|" in line[:4]
    ]


def group_lines(lines: list[str], parts: int) -> dict[str, list[str]]:
    """Group the lines by the first parts of their text, separated by |."""
    groups: dict[str, list[str]] = defaultdict(list)
    for line in lines:
        groups["|".join(line.split("|")[:parts])].append(line)
    return groups


def count_differences(left: list[str], right: list[str], ordered: bool) -> int:
    """Count the lines that are missing or different on one of the sides."""
    if ordered:
        pairs = sum(a != b for a, b in zip(left, right))
        return pairs + abs(len(left) - len(right))
    return max(len(set(left) - set(right)), len(set(right) - set(left)))


def main() -> int:
    """Run all checks, print a summary and return the exit code."""
    OUTPUT.mkdir(exist_ok=True)
    jobs = [(c, e, s) for c in CHECKS for e, s in (("oracle", "Oracle"), ("sqlserver", "SQLServer"))]
    with ThreadPoolExecutor(max_workers=4) as pool:
        results = dict(zip(jobs, pool.map(lambda job: run_side(*job), jobs)))

    unexpected = 0
    for check in CHECKS:
        # Rounds, counts and hashes are listed per table, the rest per query
        parts = 2 if check in ("02-Format-Rounds", "03-Table-Hashes") else 1
        left = group_lines(results[(check, "oracle", "Oracle")], parts)
        right = group_lines(results[(check, "sqlserver", "SQLServer")], parts)
        if not left or not right:
            raise RuntimeError(f"{check} returned no lines, nothing was compared")

        print(f"\n{check}\n{'-' * 78}")
        for key in sorted(set(left) | set(right)):
            ordered = check in ("05-Business-Queries", "06-Behaviour")
            wrong = count_differences(left[key], right[key], ordered)
            if wrong == 0:
                verdict = "equal"
            elif key in KNOWN:
                verdict = f"DIFFERENT, {KNOWN[key]}"
            elif check in ("02-Format-Rounds", "07-Literal-Translation"):
                verdict = "DIFFERENT, shown on purpose"
            else:
                verdict = "DIFFERENT, NOT EXPECTED"
                unexpected += 1
            print(f"{key:<24}{len(left[key]):>7}{len(right[key]):>7}{wrong:>7}  {verdict}")

    # Round 9 is the final format, so it has to match like every other check
    final_left = [x for x in results[("02-Format-Rounds", "oracle", "Oracle")] if x.startswith("R9")]
    final_right = [x for x in results[("02-Format-Rounds", "sqlserver", "SQLServer")] if x.startswith("R9")]
    unexpected += int(count_differences(final_left, final_right, ordered=False) > 0)

    print("\nColumns: check, lines in Oracle, lines in SQL Server, different lines")
    print(f"Unexpected differences: {unexpected}")
    return 1 if unexpected else 0


if __name__ == "__main__":
    sys.exit(main())
