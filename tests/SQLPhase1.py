"""Generate and validate seven adapted speedtest1.c blocks on both Release targets."""
import argparse
import csv
import math
from pathlib import Path
import random
from statistics import median
import sqlite3
import subprocess
from time import perf_counter

BUILD = Path(__file__).resolve().parents[1] / ".sqlbuild"
SQL = BUILD / "phase1.sql"
REPORT = BUILD / "phase1.csv"


def generate(rows, queries):
    # One statement per line. Each block ends in a result callback.
    rng = random.Random(130)
    keys = list(range(1, rows + 1))
    rng.shuffle(keys)
    with SQL.open("w", encoding="utf-8") as f:
        def emit(s):
            print(s, file=f)

        emit("-- setup")
        emit("CREATE TABLE marker(id INT);")
        emit("INSERT INTO marker VALUES(1);")
        emit("CREATE TABLE z1(a INT,b INT,c TEXT,e INT);")
        for start in range(0, rows, 500):
            values = [f"({a},{b},'item{a % 1000:03}',{a % 256})"
                      for b, a in enumerate(keys[start:start+500], start+1)]
            emit("INSERT INTO z1 VALUES " + ",".join(values) + ";")
        emit("SELECT id FROM marker;")
        for case, fields, suffix in [
            (140, "count(*),avg(b),sum(length(c)),group_concat(c)", ""),
            (142, "a,b,c", " ORDER BY a"),
            (145, "a,b,c", " ORDER BY a LIMIT 10"),
        ]:
            emit(f"-- {case}")
            for i in range(queries):
                emit(f"SELECT {fields} FROM z1 WHERE c LIKE '%{i % 100:02}%'{suffix};")
        emit("-- 210")
        emit("ALTER TABLE z1 ADD COLUMN d INT;")
        emit("SELECT count(d) FROM z1;")
        emit("-- 250")
        emit("UPDATE z1 SET d=b*4;")
        emit("SELECT id FROM marker;")
        emit("-- 260")
        emit("SELECT sum(d) FROM z1;")
        emit("-- 520")
        emit("SELECT DISTINCT c FROM z1 ORDER BY c;")
        emit("SELECT DISTINCT e FROM z1 ORDER BY e;")


def reference(blocks):
    # The Windows CLI timer rounds short statements to zero. Time the same
    # statements with a monotonic high-resolution clock, including row formatting.
    output, times = [], {}
    start = perf_counter()
    db = sqlite3.connect(":memory:", isolation_level=None, cached_statements=0)
    try:
        for case, statements in blocks.items():
            begin = perf_counter()
            for statement in statements:
                for row in db.execute(statement):
                    output.append("|".join("<NULL>" if v is None else str(v) for v in row))
            times[case] = (perf_counter() - begin) * 1000
    finally:
        db.close()
    times["total"] = (perf_counter() - start) * 1000
    return output, times


def run(engine, blocks, sql=SQL):
    if engine == "SQLite":
        return reference(blocks)
    cmd = [BUILD / engine / "Release" / "SQLScript.exe", sql, "--timings"]
    start = perf_counter()
    proc = subprocess.run(cmd, cwd=BUILD, text=True, capture_output=True, timeout=300)
    total = (perf_counter() - start) * 1000
    if proc.returncode:
        raise RuntimeError(f"{engine}: {proc.stderr}")
    output = proc.stdout.splitlines()
    stamps = [float(s.split()[1]) for s in proc.stderr.splitlines()
              if s.startswith("result_ms ")]
    times = [b-a for a, b in zip([0]+stamps, stamps)]
    result = {}
    pos = 0
    for case, statements in blocks.items():
        n = sum(s.startswith("SELECT") for s in statements)
        result[case] = sum(times[pos:pos+n])
        pos += n
    if pos != len(times):
        raise RuntimeError(f"{engine}: expected {pos} timing samples, got {len(times)}")
    result["total"] = total
    return output, result


def compare(expected, actual, queries, engine):
    if len(actual) != len(expected):
        raise ValueError(f"{engine}: {len(actual)} lines, expected {len(expected)}")
    for i, (a, b) in enumerate(zip(expected, actual)):
        if a == b:
            continue
        if 1 <= i <= queries:  # Only AVG may differ in decimal formatting.
            x, y = a.split("|"), b.split("|")
            if x[0] == y[0] and x[2:] == y[2:] and math.isclose(float(x[1]), float(y[1]), rel_tol=1e-12):
                continue
        raise ValueError(f"{engine} line {i+1}: expected {a}, got {b}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rows", type=int, default=100000)
    parser.add_argument("--queries", type=int, default=10)
    parser.add_argument("--runs", type=int, default=3)
    args = parser.parse_args()
    if not (1000 <= args.rows <= 1000000 and args.queries > 0 and args.runs > 0):
        parser.error("Use 1000..1000000 rows and positive queries and runs")
    print('SQLite', sqlite3.sqlite_version, flush=True)
    generate(args.rows, args.queries)
    blocks = {}
    for line in SQL.read_text(encoding="utf-8").splitlines():
        if line.startswith("-- "):
            statements = blocks[line[3:]] = []
        else:
            statements.append(line)
    samples = {name: [] for name in ("SQLite", "Win32", "Win64")}
    for i in range(args.runs):
        for engine, results in samples.items():
            output, times = run(engine, blocks)
            if engine == "SQLite":
                expected = output
            else:
                compare(expected, output, args.queries, engine)
            results.append(times)
        print(f"Run {i+1}: {len(expected)} matching lines", flush=True)
    with REPORT.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["case", *[name+"_ms" for name in samples]])
        print("case     SQLite     Win32     Win64  (median ms)")
        for case in [*blocks, "total"]:
            values = [round(median(r[case] for r in results), 2) for results in samples.values()]
            writer.writerow([case, *values])
            print(f"{case:6}", *(f"{v:9.2f}" for v in values))


if __name__ == "__main__":
    main()
