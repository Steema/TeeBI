"""Compare the ordered SELECT cases in SQLConformance.sql."""
from collections import Counter
import csv
from decimal import Decimal
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from time import perf_counter

TESTS = Path(__file__).resolve().parent
BUILD = TESTS.parent / ".sqlbuild"
RUNNER = BUILD / "SQLScript.exe"


def execute(command, **kwargs):
    start = perf_counter()
    result = subprocess.run(command, capture_output=True, text=True,
                            errors="replace", timeout=10, **kwargs)
    return result, round((perf_counter() - start) * 1000, 2)


def cells(output):
    # Keep NULL distinct from empty strings and normalize numeric formatting.
    def value(s):
        return Decimal(s) if re.fullmatch(r"-?\d+(?:\.\d+)?", s) else s
    return [[value(s) for s in line.split("|")] for line in output.splitlines()]


def compare(path, sql):
    expected, ref_ms = execute(
        ["sqlite3", "-batch", "-bail", "-init", "NUL", "-nullvalue", "<NULL>", ":memory:"], input=sql)
    if expected.returncode:
        raise ValueError(f"Invalid SQLite fixture: {expected.stderr}")
    path.write_text(sql, encoding="utf-8")
    try:
        actual, ms = execute([RUNNER, path, "--mark-nulls"])
    except subprocess.TimeoutExpired:
        return "error", ref_ms, None, expected.stdout, "Timeout after 10s"
    if actual.returncode:
        message = actual.stderr.strip() or f"Exit {actual.returncode}"
        status = "unsupported" if message.startswith(
            ("Unsupported ", "SQL Parse Error: Unsupported ")) else "error"
        return status, ref_ms, ms, expected.stdout, message
    status = "match" if cells(expected.stdout) == cells(actual.stdout) else "different"
    return status, ref_ms, ms, expected.stdout, actual.stdout


def main():
    source = (TESTS / "SQLConformance.sql").read_text(encoding="utf-8")
    setup, *parts = re.split(
        r"^-- case ([\w.-]+)(?:[ \t]+([\w.-]+))?[ \t]*$", source, flags=re.M)
    names = parts[::3]
    if not names or len(set(names)) != len(names):
        raise ValueError("Missing or duplicate case names")
    counts = Counter()
    categories = {}
    report = BUILD / "SQLConformance.csv"
    with TemporaryDirectory(dir=BUILD) as folder, report.open(
            "w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream)
        writer.writerow(["case", "category", "status", "sqlite_ms", "teebi_ms",
                         "expected", "actual_or_error", "query"])
        for name, category, query in zip(names, parts[1::3], parts[2::3]):
            category = category or name.split("-")[0]
            result = compare(Path(folder) / "case.sql", setup + query)
            counts[result[0]] += 1
            categories.setdefault(category, Counter())[result[0]] += 1
            writer.writerow([name, category, *result, query.strip()])
    for category, results in categories.items():
        print(f"{category}: {results['match']}/{sum(results.values())}", dict(results))
    print(f"{counts['match']}/{len(names)} ({counts['match']/len(names):.1%})", counts)
    print(report)


if __name__ == "__main__":
    main()
