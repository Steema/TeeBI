"""Run from repository root after building Win32 and Win64 Release."""
import csv, hashlib, json, subprocess, sys
from datetime import date, timedelta
from pathlib import Path
from statistics import median
from time import perf_counter_ns
import SQLConformance as suite
import SQLPhase1 as phase1

out = Path("tests/sql-results")
doc = Path("SQL.md")
suite.RUNNER = suite.BUILD / "Win64/Release/SQLScript.exe"
queries = {
    "count": "SELECT count(*) FROM z;",
    "sum": "SELECT sum(b) FROM z;",
    "range": "SELECT count(*) FROM z WHERE b BETWEEN 120 AND 440;",
    "and": "SELECT count(*) FROM z WHERE b>=120 AND b<=440;",
    "lookup": "SELECT b FROM z WHERE a=720;",
    "minimum": "SELECT min(b) FROM z;",
    "average": "SELECT avg(b) FROM z;",
    "groups": "SELECT g,count(*),sum(b) FROM z GROUP BY g ORDER BY g;",
}

for name in ("sum", "range"):
    queries[name+"-short"] = queries[name]

def repeats(case):
    return 75 if case.endswith("-short") else 150

def snapshot():
    files = [Path("tests") / name for name in (
        "SQLScript.dpr", "SQLConformance.sql", "SQLConformance.py",
        "SQLReport.py", "SQLPhase1.py", "SQLParameters.dpr", "SQLBoundaries.py", "BuildSQLRelease.ps1")]
    files += [p for p in Path("sources").iterdir()
              if p.suffix.lower() in (".pas", ".inc")]
    return {p.as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(files)}

def benchmark():
    path = suite.BUILD / "report-workload.sql"
    setup = "CREATE TABLE z(a INT,b INT,g INT);\n"
    for start in range(0, 20000, 500):
        setup += "INSERT INTO z VALUES " + ",".join(
            f"({i},{i*37%1000},{i%8})" for i in range(start,start+500)) + ";\n"
    commands = {"TeeBI": [suite.RUNNER,path,"--mark-nulls"],
                "SQLite": ["sqlite3","-batch","-bail","-init","NUL",
                           "-nullvalue","<NULL>",":memory:"]}
    records = []
    for case, query in queries.items():
        path.write_bytes((setup + (query+"\n")*repeats(case)).encode())
        for trial in range(12):
            values = {}
            for engine in list(commands)[::1 if trial%2 else -1]:
                with path.open("rb") as stream:
                    start = perf_counter_ns()
                    result = subprocess.run(commands[engine], stdin=stream, capture_output=True,
                                            check=True, timeout=60)
                    elapsed = perf_counter_ns()-start
                values[engine] = result.stdout.splitlines()
                records.append([case,trial,engine,elapsed,hashlib.sha256(
                    b"\n".join(values[engine])).hexdigest()])
            if values["SQLite"] != values["TeeBI"] or len(values["SQLite"]) != (1200 if case=="groups" else repeats(case)):
                raise ValueError(case)
        print(case, flush=True)
    with (out/"benchmark.csv").open("w",newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["case","trial","engine","ns","output_sha256"])
        writer.writerows(records)

# These blocks share one load. Keep the end-to-end trials above independent.
type_queries = {
    "int32": "SELECT count(*) FROM typed WHERE i BETWEEN 120 AND 440;",
    "int64": "SELECT count(*) FROM typed WHERE j BETWEEN 4294967416 AND 4294967736;",
    "single": "SELECT count(*) FROM typed WHERE x BETWEEN 30.0 AND 110.0;",
    "double": "SELECT count(*) FROM typed WHERE y BETWEEN 30.0 AND 110.0;",
    "extended": "SELECT count(*) FROM typed WHERE z BETWEEN 30.0 AND 110.0;",
    "decimal": "SELECT sum(price) FROM typed;",
    "varchar": "SELECT count(*) FROM typed WHERE label LIKE 'item12%';",
    "boolean": "SELECT count(*) FROM typed WHERE active=TRUE;",
    "date": "SELECT count(*) FROM typed WHERE daystamp BETWEEN '2024-03-01' AND '2024-05-31';",
    "time": "SELECT count(*) FROM typed WHERE clocktime>='12:00:00';",
    "datetime": "SELECT min(created),max(created) FROM typed;",
    "timestamp": "SELECT count(*) FROM typed WHERE stamp>='2024-07-01 12:00:00';",
}
type_engines = ("SQLite", "Win32", "Win64")
type_repeats = 50
type_trials = 6


def type_blocks():
    setup = ["CREATE TABLE typed(i INT32,j INT64,x SINGLE,y DOUBLE,z EXTENDED,"
             "price DECIMAL(10,2),label VARCHAR(12),active BOOLEAN,daystamp DATE,"
             "clocktime TIME,created DATETIME,stamp TIMESTAMP);"]
    for start in range(0, 20000, 500):
        rows = []
        for n in range(start, start + 500):
            v = n * 37 % 1000
            f = v / 4
            day = date(2024, 1, 1) + timedelta(days=n * 17 % 366)
            clock = f"{n % 24:02}:{n % 60:02}:15"
            stamp = f"{day} {clock}"
            rows.append(f"({v},{4294967296+v},{f},{f},{f},{f},'item{v:03}',"
                        f"{'TRUE' if n % 2 else 'FALSE'},'{day}','{clock}','{stamp}','{stamp}')")
        setup.append("INSERT INTO typed VALUES " + ",".join(rows) + ";")
    setup.append("SELECT count(*) FROM typed;")
    return {"load": setup, **{k: [q]*type_repeats for k, q in type_queries.items()}}


def benchmark_types(trials=type_trials):
    blocks = type_blocks()
    path = suite.BUILD / "types-workload.sql"
    path.write_text("".join(f"-- {case}\n" + "\n".join(lines) + "\n"
                            for case, lines in blocks.items()), encoding="utf-8")
    records = []
    for trial in range(trials):
        offset = trial % len(type_engines)
        outputs = {}
        for engine in type_engines[offset:] + type_engines[:offset]:
            rows, times = phase1.run(engine, blocks, path)
            pos = 0
            for case in blocks:
                n = 1 if case == "load" else type_repeats
                values = rows[pos:pos+n]
                if case == "decimal":
                    # SQLite prints integral sums of REAL values with a .0 suffix.
                    values = [v.removesuffix(".0") for v in values]
                if len(values) != n or len(set(values)) != 1:
                    raise ValueError((engine, case, values[:2]))
                if outputs.setdefault(case, values[0]) != values[0]:
                    raise ValueError((engine, case, outputs[case], values[0]))
                records.append([case, trial, engine, n, times[case], values[0]])
                pos += n
            if len(rows) != pos:
                raise ValueError((engine, len(rows), pos))
        print("types", trial, flush=True)
    if trials == type_trials:
        with (out/"types.csv").open("w", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(["case","trial","engine","n","ms","result"])
            writer.writerows(records)


def collect():
    out.mkdir(exist_ok=True)
    before = snapshot()
    suite.main()
    (out/"cases.csv").write_bytes((suite.BUILD/"SQLConformance.csv").read_bytes())
    benchmark()
    benchmark_types()
    if snapshot()!=before:
        raise ValueError("Source changed during run")
    git = lambda *args: subprocess.check_output(["git",*args],text=True).strip()
    meta = dict(types_sqlite=phase1.sqlite3.sqlite_version,date=str(date.today()),base=git("rev-parse","HEAD"),
                version=git("describe","--tags","--always","--dirty"),files=before)
    (out/"snapshot.json").write_text(json.dumps(meta,indent=2)+"\n")

if __name__=="__main__" and sys.argv[1:]==["run"]:
    collect()


