#!/usr/bin/env python3
"""Checks the project's code rules without starting Godot (runs first in CI).

1. Typed boundaries: every GDScript function declares a type for each parameter and
   a return type (lambdas excluded). Use `Variant` where a value really is dynamic.
2. Every tests/*_test.gd script is registered in tools/run_tests.sh, so CI runs it.
3. No special cases for single characters: engine and view code never compares a value
   with a hero or villain id (==, !=, `in [...]`, `match`). Villain mechanics belong in
   scripts/core/villains/<id>.gd, numbers and switches in the character's JSON.
4. An effect op that the cards of only one hero or villain use is registered in that
   character's rule file (scripts/core/heroes|villains/<id>.gd), not in a shared one.
   Basic ops any card could use are listed in GENERIC_OPS.
5. No GDScript file is longer than MAX_LINES; files above WARN_LINES are listed as a
   reminder to split them (a module, a rule file or a view layer) before they grow.
6. A script that calls an engine callback such as _process() directly declares it
   itself: Godot may refuse to compile a call to a callback only a subclass defines.

Usage: python3 tools/check_code.py   (exit code 1 lists every violation)
"""
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIRS = ["scripts", "maps", "assets"]
CHARACTER_RULES_DIR = "scripts/core/villains"
COMPARE = re.compile(r'(?:==|!=)\s*"(\w+)"|"(\w+)"\s*(?:==|!=)')
IN_LIST = re.compile(r'\bin\s+\[([^\]]*)\]')
MATCH = re.compile(r'^(\s*)match\s+(.+):\s*$')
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


def character_ids() -> set[str]:
    ids = set()
    for folder in ("heroes", "villains"):
        for path in (ROOT / "data" / folder).glob("*.json"):
            data = json.loads(path.read_text(encoding="utf-8"))
            for item in data if isinstance(data, list) else [data]:
                ids.add(str(item.get("id", "")))
    return ids - {""}


def character_special_cases() -> list[str]:
    ids = character_ids()
    problems = []
    for folder in SOURCE_DIRS[:2]:
        for path in sorted((ROOT / folder).rglob("*.gd")):
            if path.relative_to(ROOT).as_posix().startswith(CHARACTER_RULES_DIR + "/"):
                continue
            lines = path.read_text(encoding="utf-8").splitlines()
            for number, line in enumerate(lines, 1):
                code = line.split("#")[0]
                found = [a or b for a, b in COMPARE.findall(code)]
                for items in IN_LIST.findall(code):
                    found += re.findall(r'"(\w+)"', items)
                for name in sorted(set(found) & ids):
                    problems.append(f"{path.relative_to(ROOT)}:{number}: special case for character '{name}'")
                match = MATCH.match(line)
                if match:
                    depth = len(match.group(1))
                    for case in lines[number:number + 120]:
                        if case.strip() and len(case) - len(case.lstrip()) <= depth:
                            break
                        pattern = re.match(r'^\s*((?:"\w+"\s*,?\s*)+):', case)
                        names = set(re.findall(r'"(\w+)"', pattern.group(1))) & ids if pattern else set()
                        if names:
                            problems.append(f"{path.relative_to(ROOT)}:{number}: match on character id {sorted(names)}")
                            break
    return problems


def unregistered_tests() -> list[str]:
    runner = (ROOT / "tools" / "run_tests.sh").read_text(encoding="utf-8")
    registered = set(re.findall(r"\[(\w+)\]=", runner))
    return [f"tests/{path.name}: not registered in tools/run_tests.sh"
            for path in sorted((ROOT / "tests").glob("*_test.gd")) if path.stem not in registered]


# Basic effects that happen to have one user today but are no character mechanic.
GENERIC_OPS = {"defeat_thugs", "log", "name"}
REGISTER = re.compile(r'register\("([a-z_0-9]+)"')
OPS_LIST = re.compile(r"const OPS := \[(.*?)\]", re.S)


def op_owners() -> dict[str, set[str]]:
    owners: dict[str, set[str]] = {}

    def walk(value: object, owner: str) -> None:
        if isinstance(value, dict):
            if isinstance(value.get("op"), str):
                owners.setdefault(value["op"], set()).add(owner)
            for item in value.values():
                walk(item, owner)
        elif isinstance(value, list):
            for item in value:
                walk(item, owner)

    for path in (ROOT / "data").rglob("*.json"):
        folder = path.parent.name
        owner = f"{folder}/{path.stem}" if folder in ("heroes", "villains") else "shared"
        walk(json.loads(path.read_text(encoding="utf-8")), owner)
    return owners


def single_character_ops_in_shared_files() -> list[str]:
    owners = op_owners()
    problems = []
    for path in sorted((ROOT / "scripts" / "core").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        ops = set(REGISTER.findall(text))
        for block in OPS_LIST.findall(text):
            ops |= set(re.findall(r'"([a-z_0-9]+)"', block))
        for op in sorted(ops - GENERIC_OPS):
            users = owners.get(op, set())
            if len(users) == 1 and "shared" not in users:
                problems.append(f"{path.relative_to(ROOT)}: op '{op}' is only used by {next(iter(users))};"
                                " register it in that character's rule file")
    return problems


CALLBACKS = ("_process", "_physics_process", "_ready", "_input", "_unhandled_input", "_draw", "_gui_input")
CALLBACK_CALL = re.compile(r"(?<![\w.])(" + "|".join(CALLBACKS) + r")\(")


def undeclared_callback_calls() -> list[str]:
    problems = []
    for folder in SOURCE_DIRS[:2]:
        for path in sorted((ROOT / folder).rglob("*.gd")):
            text = path.read_text(encoding="utf-8")
            for number, line in enumerate(text.splitlines(), 1):
                code = line.split("#", 1)[0]
                if re.match(r"\s*(static\s+)?func\s", code):
                    continue
                for name in CALLBACK_CALL.findall(code):
                    if not re.search(rf"^(static\s+)?func\s+{name}\(", text, re.M):
                        problems.append(f"{path.relative_to(ROOT)}:{number}: calls {name}() without declaring it in this script")
    return problems


MAX_LINES = 600
WARN_LINES = 540


def long_files() -> tuple[list[str], list[str]]:
    problems, notes = [], []
    for folder in ("scripts", "tests", "tools", "maps"):
        for path in sorted((ROOT / folder).rglob("*.gd")):
            lines = path.read_text(encoding="utf-8").count("\n")
            where = f"{path.relative_to(ROOT)}: {lines} lines"
            if lines > MAX_LINES:
                problems.append(f"{where} (limit {MAX_LINES}); split it")
            elif lines > WARN_LINES:
                notes.append(f"note: {where}, close to the limit of {MAX_LINES}")
    return problems, notes


def main() -> int:
    too_long, notes = long_files()
    for note in notes:
        print(note)
    problems = (untyped_signatures() + unregistered_tests() + character_special_cases()
                + single_character_ops_in_shared_files() + undeclared_callback_calls() + too_long)
    for problem in problems:
        print(problem)
    if problems:
        print(f"{len(problems)} code rule violation(s).")
        return 1
    print("Code rules OK.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
