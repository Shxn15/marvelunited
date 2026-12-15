#!/usr/bin/env python3
"""Checks the project's code rules without starting Godot (runs first in CI).

1. Typed boundaries: every GDScript function declares a type for each parameter and
   a return type (lambdas excluded). Use `Variant` where a value really is dynamic.
2. Every tests/*_test.gd script is registered in tools/run_tests.sh, so CI runs it.

Usage: python3 tools/check_code.py   (exit code 1 lists every violation)
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIRS = ["scripts", "maps", "assets"]
FUNC = re.compile(r"^\s*(?:static\s+)?func\s+(\w+)\s*\((.*?)\)\s*(->\s*[\w\[\]\.]+)?\s*:", re.M)


def untyped_signatures() -> list[str]:
    problems = []
    for folder in SOURCE_DIRS:
        for path in sorted((ROOT / folder).rglob("*.gd")):
            text = path.read_text(encoding="utf-8")
            for match in FUNC.finditer(text):
                name, params, returns = match.groups()
                line = text.count("\n", 0, match.start()) + 1
                where = f"{path.relative_to(ROOT)}:{line} {name}()"
                for param in filter(None, (p.strip() for p in params.split(","))):
                    if ":" not in param.split("=")[0]:
                        problems.append(f"{where}: parameter '{param.split('=')[0].strip()}' has no type")
                if not returns:
                    problems.append(f"{where}: no return type")
    return problems


def unregistered_tests() -> list[str]:
    runner = (ROOT / "tools" / "run_tests.sh").read_text(encoding="utf-8")
    registered = set(re.findall(r"\[(\w+)\]=", runner))
    return [f"tests/{path.name}: not registered in tools/run_tests.sh"
            for path in sorted((ROOT / "tests").glob("*_test.gd")) if path.stem not in registered]


def main() -> int:
    problems = untyped_signatures() + unregistered_tests()
    for problem in problems:
        print(problem)
    if problems:
        print(f"{len(problems)} code rule violation(s).")
        return 1
    print("Code rules OK.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
