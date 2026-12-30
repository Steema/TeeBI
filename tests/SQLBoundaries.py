"""Independent boundary checks for the script interface."""
from SQLReport import suite, out
import csv, subprocess

setup = "CREATE TABLE t(id INT,s TEXT); INSERT INTO t VALUES(1,'x'),(2,'y'); "
ok = [
    "ALTER TABLE t ADD COLUMN v DOUBLE; ALTER TABLE t RENAME TO u; DELETE FROM u WHERE id=2; SELECT * FROM u;",
    "CREATE INDEX ix ON t(id); SELECT id FROM t WHERE id=1;",
]
bad = ["BEGIN;", "COMMIT;", "ROLLBACK;", "DROP TABLE t;", "CREATE VIEW v AS SELECT * FROM t;",
       "WITH v AS (SELECT * FROM t) SELECT * FROM v;", "CREATE INDEX ix ON t(s);",
       "CREATE INDEX ix ON t(id,s);", "CREATE TABLE k(id INTEGER PRIMARY KEY); INSERT INTO k VALUES(NULL);"]
bad += [f"CREATE TABLE u(x {kind});" for kind in ("BLOB","VARCHAR(0)","DECIMAL(2,3)","CHAR(-1)")]
bad += ["CREATE TABLE u(x DATE); INSERT INTO u VALUES('2023-02-29');",
        "CREATE TABLE u(x TIME); INSERT INTO u VALUES('24:00:00');",
        "CREATE TABLE u(x BOOLEAN); INSERT INTO u VALUES(2);",
        "CREATE TABLE u(x INT32); INSERT INTO u VALUES(2147483648);"]
path = suite.BUILD/"boundary.sql"
with (out/"boundaries.csv").open("w",newline="") as stream:
    writer = csv.writer(stream)
    writer.writerow(["sql","exit","result_or_error"])
    for q in ok+bad:
        path.write_text(setup+q)
        p = subprocess.run([suite.RUNNER,path,"--mark-nulls"],capture_output=True,text=True,timeout=10)
        value = (p.stderr if p.returncode else p.stdout).strip()
        print(value)
        assert (value==("1|x|<NULL>" if q==ok[0] else "1") and not p.returncode) if q in ok else p.returncode==1 and value
        writer.writerow([setup+q,p.returncode,value])
