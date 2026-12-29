"""Run from repository root after building Win64 Release."""
import csv, hashlib, json, subprocess, sys
from datetime import date
from pathlib import Path
from statistics import median
from time import perf_counter_ns
import SQLConformance as suite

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
        "SQLReport.py", "BuildSQLRelease.ps1")]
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

def collect():
    out.mkdir(exist_ok=True)
    before = snapshot()
    suite.main()
    (out/"cases.csv").write_bytes((suite.BUILD/"SQLConformance.csv").read_bytes())
    benchmark()
    if snapshot()!=before:
        raise ValueError("Source changed during run")
    git = lambda *args: subprocess.check_output(["git",*args],text=True).strip()
    meta = dict(date=str(date.today()),base=git("rev-parse","HEAD"),
                version=git("describe","--tags","--always","--dirty"),files=before)
    (out/"snapshot.json").write_text(json.dumps(meta,indent=2)+"\n")

if __name__=="__main__" and sys.argv[1:]==["run"]:
    collect()


