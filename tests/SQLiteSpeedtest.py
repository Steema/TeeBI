"""Run SQLite speedtest1 and replay a documented subset of its expanded SQL."""
import argparse
import csv
import math
from pathlib import Path
import re
from statistics import median
import subprocess
from time import perf_counter

BUILD = Path(__file__).resolve().parents[1] / ".sqlbuild"
EXE = BUILD / "speedtest1.exe"
SKIP = {200: "VACUUM", 300: "bitwise operators", 310: "four-way JOIN",
        320: "correlated subquery and rowid", 980: "integrity_check", 990: "ANALYZE"}
CHANGES = {
    150: "two integer indexes instead of five indexes",
    170: "text range without text index",
    180: "omit text index",
    210: "initialize added column with UPDATE instead of DEFAULT",
    290: "omitted d defaults to NULL on replacement",
    400: "explicit TEXT type for b",
    500: "explicit INTEGER type for b and omit WITHOUT ROWID",
}
CHECKS = {100: "z1", 110: "z2", 120: "t3", 150: "z1", 180: "t4", 190: "z2",
          230: "z2", 240: "z2", 250: "z2", 270: "z2", 280: "t3", 290: "z2",
          400: "t5", 500: "t6"}


def native(name, size, runs):
    totals = []
    for trial in range(runs):
        data = subprocess.check_output([EXE, "--memdb", "--testset", name, "--size", str(size)],
                                       cwd=BUILD, text=True, timeout=600)
        (BUILD / f"official-{name}-{size}-{trial}.txt").write_text(data)
        totals.append(float(re.search(r"TOTAL\.+\s+([0-9.]+)s", data)[1]))
    print(f"SQLite native {name} size {size}: {median(totals):.3f}s median", flush=True)


def capture(size):
    raw = BUILD / f"speedtest1-main-{size}.sql"
    subprocess.run([EXE, "--memdb", "--testset", "main", "--primarykey", "--size", str(size),
                    "--script", raw], cwd=BUILD, stdout=subprocess.DEVNULL, check=True, timeout=600)
    blocks = re.findall(r"^-- begin test (\d+) [^\n]*\n(.*?)^-- end test \1$", raw.read_text(),
                        re.MULTILINE | re.DOTALL)
    if len(blocks) != 32:
        raise ValueError("Expected SQLite 3.50.1 main test set")
    return {int(number): sql for number, sql in blocks}


def adapt(number, sql):
    sql = re.sub(r"^(BEGIN|COMMIT);+\s*$", "", sql, flags=re.MULTILINE)
    if number == 150:
        sql = "CREATE INDEX t1b ON z1(b);\nCREATE INDEX t2b ON z2(b);"
    if number == 180:
        sql = sql.replace("CREATE INDEX t4c ON t4(c);", "")
    if number == 210:
        sql = sql.replace("d INT DEFAULT 123;", "d INT;\nUPDATE z2 SET d=123;")
    if number == 400:
        sql = sql.replace(", b )", ", b TEXT)")
    if number == 500:
        sql = sql.replace(", b )WITHOUT ROWID", ", b INTEGER)")
    if number in CHECKS:
        table = CHECKS[number]
        fields = "count(*)"
        if number in (230, 240, 250, 270):
            fields += ",sum(d)"
        sql += f"\nSELECT {fields} FROM {table};"
        if number == 290:
            sql += "\nSELECT count(*) FROM t3;"
    return sql.strip()


def compare(number, ref, rows):
    if number == 520:  # DISTINCT has no ORDER BY.
        return sorted(ref) == sorted(rows)
    if len(ref) != len(rows):
        return False
    for a, b in zip(ref, rows):
        if a == b:
            continue
        if number in (130, 140, 160, 161, 170):
            x, y = a.split("|"), b.split("|")
            if len(x) == len(y) == 4 and x[0] == y[0] and x[2:] == y[2:]:
                try:
                    if math.isclose(float(x[1]), float(y[1]), rel_tol=1e-12):
                        continue
                except ValueError:
                    pass
        return False
    return True


def replay(size, runs, prefix=False):
    blocks = capture(size)
    suffix = "-through145" if prefix else ""
    if prefix:
        blocks = {n: sql for n, sql in blocks.items() if n <= 145}
    path = BUILD / f"replay-main-{size}{suffix}.sql"
    with path.open("w", encoding="utf-8") as f:
        print("CREATE TABLE block_id(label TEXT);", file=f)
        for number, sql in blocks.items():
            if number in SKIP:
                continue
            print(f"-- test {number}\nDELETE FROM block_id;\nINSERT INTO block_id VALUES('block_{number}');",
                  "SELECT label FROM block_id;", adapt(number, sql), sep="\n", file=f)
    commands = {"SQLite": ["sqlite3", "-batch", "-bail", "-init", "NUL", "-nullvalue", "<NULL>",
                            ":memory:", ".read " + path.name]}
    for target in ("Win32", "Win64"):
        commands[target] = [BUILD / target / "Release/SQLScript.exe", path, "--mark-nulls"]
    times = {key: [] for key in commands}
    failures = set()
    for trial in range(runs):
        outputs = {}
        for engine, cmd in commands.items():
            start = perf_counter()
            proc = subprocess.run(cmd, cwd=BUILD, capture_output=True, text=True, timeout=600)
            times[engine].append(perf_counter()-start)
            if proc.returncode:
                raise RuntimeError(f"{engine} {proc.stdout.splitlines()[-1:]} {proc.stderr[:300]}")
            outputs[engine] = {}
            for line in proc.stdout.splitlines():
                if re.fullmatch("block_[0-9]+", line):
                    rows = outputs[engine][int(line[6:])] = []
                else:
                    rows.append(line)
            if outputs[engine].keys() != blocks.keys() - SKIP.keys():
                raise ValueError(f"{engine}: incomplete replay")
        for number, ref in outputs["SQLite"].items():
            for engine in ("Win32", "Win64"):
                if not compare(number, ref, outputs[engine][number]):
                    failures.add((number, engine))
                    print(number, engine, str(ref[:1])[:100], str(outputs[engine][number][:1])[:100])
    with (BUILD / f"replay-status-{size}{suffix}.csv").open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["test", "Win32", "Win64", "notes"])
        for n in blocks:
            writer.writerow([n, *["skip" if n in SKIP else "different" if (n,e) in failures else "match"
                                  for e in ("Win32","Win64")], SKIP.get(n,CHANGES.get(n,""))])
    if failures:
        raise ValueError(sorted(failures))
    skipped = len(blocks.keys() & SKIP.keys())
    print(f"Replay size {size}{suffix}: {len(blocks)-skipped} blocks matched, {skipped} skipped")
    for engine, values in times.items():
        print(f"{engine} shared script: {median(values):.3f}s median")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--size", type=int, default=100)
    parser.add_argument("--replay-size", type=int, default=1)
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--through145", action="store_true", help="Replay only main tests 100 through 145")
    args = parser.parse_args()
    if args.runs < 1 or min(args.size, args.replay_size) < 0:
        parser.error("Use positive runs and nonnegative sizes (0 skips the corresponding stage)")
    if args.size:
        for name in ("main","mix1"):
            native(name, args.size, args.runs)
    if args.replay_size:
        replay(args.replay_size, args.runs, args.through145)
