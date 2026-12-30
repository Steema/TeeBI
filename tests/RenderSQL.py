"""Regenerate the delimited block or check it without modifying files."""
from SQLReport import *
import re

def read(name):
    with (out/name).open(encoding="utf-8-sig",newline="") as stream:
        return list(csv.DictReader(stream))

meta = json.loads((out/"snapshot.json").read_text())
def matches_snapshot():
    current = snapshot()
    expected_files = {Path(k): v for k, v in meta["files"].items()}
    if set(map(Path, current)) != expected_files.keys():
        return False
    for name, digest in current.items():
        expected = expected_files[Path(name)]
        if digest != expected:
            lf = Path(name).read_bytes().replace(b"\r\n", b"\n")
            if all(hashlib.sha256(data).hexdigest() != expected
                   for data in (lf, lf.replace(b"\n", b"\r\n"))):
                return False
    return True

if not matches_snapshot():
    sys.exit("Stale SQL inputs. Rebuild and rerun.")
cases = read("cases.csv")
names = re.findall(r"^-- case ([\w.-]+)", Path("tests/SQLConformance.sql").read_text(), re.M)
assert names == [r["case"] for r in cases]
passed = sum(r["status"]=="match" for r in cases)
lines = ["<!-- SQL generated -->", "## Generated evidence", "",
         f'{meta["date"]} · `{meta["version"]}` · base commit `{meta["base"]}`', "",
         f"{len(cases)} cases · {passed} passed · {len(cases)-passed} failed · 0 skipped", "",
         "| Fixture family | Passed | Failed | Classification within fixture |",
         "|---|---:|---:|---|"]
for category in dict.fromkeys(r["category"] for r in cases):
    rows = [r for r in cases if r["category"]==category]
    n = sum(r["status"]=="match" for r in rows)
    status = "Supported" if n==len(rows) else "Partially supported" if n else "Not yet verified"
    lines.append(f"| {category} | {n} | {len(rows)-n} | {status} |")
if passed != len(cases):
    sys.exit("Review nonmatches in cases.csv before updating")
lines += ["", "### End-to-end results", "",
          "| Repeated SQL | N | TeeBI ms (MAD) | SQLite ms (MAD) | TeeBI ms/N | SQLite ms/N | SQLite / TeeBI |",
          "|---|---:|---:|---:|---:|---:|---:|"]
raw = read("benchmark.csv")
assert len(raw)==24*len(queries)
for case,q in queries.items():
    pairs = {(int(r["trial"]),r["engine"]):r for r in raw if r["case"]==case}
    for i in range(12):
        assert pairs[i,"SQLite"]["output_sha256"]==pairs[i,"TeeBI"]["output_sha256"]
    def stats(e):
        v = [int(pairs[i,e]["ns"])/1e6 for i in range(1,12)]
        m = median(v)
        return m,median(abs(x-m) for x in v)
    t,a = stats("TeeBI")
    s,b = stats("SQLite")
    n = repeats(case)
    lines.append(f"| `{q}` | {n} | {t:.3f} ({a:.3f}) | {s:.3f} ({b:.3f}) | {t/n:.4f} | {s/n:.4f} | {s/t:.3f} |")
lines += ["", "### Mixed-type workload", "",
          f"SQLite {meta['types_sqlite']} runs through Python sqlite3. TeeBI uses Win32 and Win64 Release. "
          "The first row measures the whole load in milliseconds. Other rows show milliseconds per query "
          f"over {type_repeats} executions, using the median of {type_trials-1} measured batches after one warm-up.",
          "", "| Type | SQL or operation | Result | Win32 | Win64 | SQLite |",
          "|---|---|---|---:|---:|---:|"]
typed = read("types.csv")
assert len(typed) == (1+len(type_queries))*len(type_engines)*type_trials
for case, query in {"load": "Load 20,000 rows and verify count", **type_queries}.items():
    rows = [r for r in typed if r["case"] == case]
    n = 1 if case == "load" else type_repeats
    assert {int(r["n"]) for r in rows} == {n}
    assert len({r["result"] for r in rows}) == 1
    timings = []
    for engine in ("Win32", "Win64", "SQLite"):
        samples = sorted((int(r["trial"]), float(r["ms"])) for r in rows if r["engine"] == engine)
        assert [trial for trial, _ in samples] == list(range(type_trials))
        timings.append(f"{median(ms for trial, ms in samples if trial)/n:.4f}")
    value = rows[0]["result"].replace("|", " / ")
    lines.append(f"| {case.upper()} | `{query}` | {value} | " + " | ".join(timings) + " |")
lines.append("<!-- SQL end -->")
old = doc.read_text(encoding="utf8")
new,count = re.subn("<!-- SQL generated -->.*?<!-- SQL end -->",lambda m:"\n".join(lines),old,flags=re.S)
assert count==1
for link in re.findall(r"\]\(([^)]+)\)",new):
    assert Path(link).is_file(),link
assert new.count("```")%2==0
for row in new.splitlines():
    if row.startswith("|"):
        if not prev.startswith("|"):
            width=row.count("|")
        assert row.count("|")==width,row
    prev=row
if sys.argv[1:]==["--check"]:
    if new!=old:
        sys.exit("Stale SQL.md")
else:
    doc.write_text(new,encoding="utf8")
