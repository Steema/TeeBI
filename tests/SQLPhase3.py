"""Compare scans, primary key lookups and secondary integer indexes."""
import argparse
import csv
import random
from statistics import median
from SQLPhase1 import BUILD, run

SQL = BUILD / "phase3.sql"


def workload(rows, queries, baseline):
    rng = random.Random(160)
    keys = list(range(1, rows + 1))
    rng.shuffle(keys)
    blocks = {"load": ["CREATE TABLE records(id INTEGER PRIMARY KEY, b INT, v INT, plain INT);"]}
    for start in range(0, rows, 500):
        values = ",".join(f"({k},{k // 10},{k % 17},{k})" for k in keys[start:start+500])
        blocks["load"].append(f"INSERT INTO records VALUES {values};")
    blocks["load"].append("SELECT count(*) FROM records;")
    points = [rng.randrange(1, rows-100) for _ in range(queries)]
    blocks["pk-point"] = [f"SELECT v FROM records WHERE id={k};" for k in points]
    blocks["pk-first"] = ["SELECT count(*) FROM records WHERE id BETWEEN 10 AND 109;"]
    blocks["pk-range"] = [
        f"SELECT count(*),sum(v) FROM records WHERE id BETWEEN {k} AND {k+99};"
        for k in points]
    # Same values and query shape as the primary key, without a key constraint.
    blocks["plain-point"] = [q.replace("id=", "plain=") for q in blocks["pk-point"]]
    blocks["plain-range"] = [q.replace("id BETWEEN", "plain BETWEEN")
                             for q in blocks["pk-range"]]
    blocks["scan-point"] = [
        f"SELECT count(*),sum(v) FROM records WHERE b={k//10};" for k in points]
    blocks["scan-range"] = [
        f"SELECT count(*),sum(v) FROM records WHERE b BETWEEN {k//10} AND {k//10+9};"
        for k in points]
    if not baseline:
        blocks["create"] = ["CREATE INDEX by_b ON records(b);", "SELECT count(*) FROM records;"]
        blocks["index-point"] = blocks["scan-point"]
        blocks["index-range"] = blocks["scan-range"]
    return blocks


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rows", type=int, default=100000)
    parser.add_argument("--queries", type=int, default=100)
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--baseline", action="store_true")
    args = parser.parse_args()
    if args.rows < 1000 or min(args.queries, args.runs) < 1:
        parser.error("Use at least 1000 rows and positive queries and runs")
    blocks = workload(args.rows, args.queries, args.baseline)
    SQL.write_text("".join(f"-- {case}\n" + "\n".join(lines) + "\n"
                           for case, lines in blocks.items()), encoding="utf-8")
    samples = {engine: [] for engine in ("SQLite", "Win32", "Win64")}
    for i in range(args.runs):
        for engine, results in samples.items():
            output, times = run(engine, blocks, SQL)
            if engine == "SQLite":
                expected = output
            elif output != expected:
                raise ValueError(f"{engine} output differs from SQLite")
            results.append(times)
        print(f"Run {i+1}: {len(expected)} matching lines", flush=True)
    with (BUILD / "phase3.csv").open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["case", "statements", *[name+"_ms" for name in samples]])
        print("median ms per block     SQLite     Win32     Win64")
        for case, statements in blocks.items():
            values = [round(median(r[case] for r in results), 3) for results in samples.values()]
            writer.writerow([case, len(statements), *values])
            print(f"{case:20}", *(f"{v:9.3f}" for v in values))


if __name__ == "__main__":
    main()
