# TeeBI SQL reference

This reference covers the Win64 Release build at the tested commit below. The version uses Git describe because this snapshot falls between release tags. The [input hashes](tests/sql-results/snapshot.json) cover the clean checkout's top-level Pascal units, include files and test inputs.

## Execution model

TeeBI SQL evaluates queries against in-memory TeeBI data. The [script interpreter](sources/BI.SQL.Script.pas) reads statements in sequence and maintains tables for the script. It handles mutations directly. For SELECT it passes the statement and tables to TBISQL.From in the [SQL parser](sources/BI.SQL.pas). The parser builds TeeBI selection or [summary](sources/BI.Summary.pas) objects using [expressions](sources/BI.Expression.pas). The script loads the result as a [TDataItem](sources/BI.DataItem.pas) table, invokes the output callback and frees the result. Consumers that need the rows later must copy them during the callback.

The [console runner](tests/SQLScript.dpr) prints pipe-separated values and can mark missing cells. SQLite runs separately as the reference engine. All classifications below apply to this script entry point.

## Dialect and limitations

Supported means the named forms passed on the fixtures. Partially supported means a working subset has a known boundary. Unsupported means the script rejects the named form. **Every unlisted feature or variation is not yet verified.** No ISO SQL edition, SQLite compatibility level or compliance percentage is claimed. The suite samples common relational SQL and SQLite dialect features such as LIMIT, GROUP_CONCAT and INSERT OR REPLACE.

| Feature | Status | Scope and evidence |
|---|---|---|
| SELECT, FROM, WHERE, DISTINCT, AS | Supported | Single-table projections, expressions, aliases and duplicate elimination |
| GROUP BY, HAVING, ORDER BY | Supported | select3 includes grouping by position or alias, aggregate filters and expression ordering |
| LIMIT, OFFSET | Supported | Row windows including DISTINCT results |
| CREATE TABLE, column declarations | Partially supported | INT and INTEGER map to signed 64-bit integers, REAL and DOUBLE to double precision, TEXT to text |
| BLOB, DATE, BOOLEAN, NUMERIC, DECIMAL, VARCHAR columns | Unsupported | ColumnType rejects these names even though CAST accepts NUMERIC |
| PRIMARY KEY | Partially supported | Explicit integer and text keys tested. Missing keys raise an error instead of generating an integer |
| CREATE INDEX | Partially supported | One integer column. Text and multi-column indexes rejected. No plan selection claim |
| ALTER TABLE | Partially supported | ADD COLUMN and RENAME TO tested. Interpreter implements these two branches |
| INSERT INTO, UPDATE, DELETE | Supported | VALUES lists, column lists, INSERT SELECT including self-copy, assignments and filtered deletion |
| REPLACE INTO, INSERT OR REPLACE | Supported | Repeated keys and omitted values in REPLACE_INTO |
| BEGIN, COMMIT, ROLLBACK, DROP TABLE, CREATE VIEW, leading WITH | Unsupported | Rejected by script dispatch |
| JOIN variants, nested queries, UNION, INTERSECT, EXCEPT, windows, parameter binding | Not yet verified | Outside this report's positive and negative checks |

| Expressions | Status | Tested scope |
|---|---|---|
| `+`, `-`, `*`, `/`, `=`, `!=`, `<`, `>`, `<=`, `>=`, AND, OR | Supported | Numeric expressions and filters on fixture values |
| BETWEEN, NOT BETWEEN, IN, NOT IN | Supported | Bounds and value lists |
| LIKE, concatenation (two vertical bars) | Supported | ASCII patterns with percent and underscore, chained concatenation |
| IS NULL, IS NOT NULL, COALESCE, CASE | Supported | Missing cells, fallback values, simple, searched and nested branches |
| COUNT, SUM, MIN, MAX, AVG, GROUP_CONCAT | Supported | Grouped and scalar examples, custom string separator |
| SUBSTR, INSTR, REPLACE, LENGTH, LOWER, UPPER, TRIM, LTRIM, RTRIM | Supported | TEXT and string function fixtures |
| ABS, SIGN, ROUND, POWER, SQRT, FLOOR, CEILING | Supported | MATH fixtures including negative rounding |
| CAST | Partially supported | INTEGER, INT, REAL, NUMERIC and TEXT tested. Parser rejects unknown targets |
| Unicode collation, overflow, nonfinite numbers, JSON and date functions | Not yet verified | No general coercion or precision guarantee |

## Conformance methodology

[Fixtures](tests/SQLConformance.sql) adapt selected SQLite 3.50.1 tests including select3.test, distinct2.test, limit.test, in.test, like.test, null.test and func.test, plus local regression cases. This is the complete named fixture file, a subset of SQLite behavior. [SQLConformance.py](tests/SQLConformance.py) prepends shared setup to each case and runs two fresh processes. It compares ordered output, normalizes decimal-looking cells numerically and distinguishes missing values from empty strings. Numeric text can compare equal to numbers. Embedded delimiters, newlines and literal null markers can confuse this format. Column metadata and storage types are unchecked.

[Case records](tests/sql-results/cases.csv) contain queries, expected and actual output and diagnostic timings. Any error, unsupported response or difference counts as failure. No failures or skips remain in this run. An earlier sandbox run had 18 default-store configuration errors. Access to the normal configured registry resolved all 18. Separate [boundary probes](tests/SQLBoundaries.py) record two successful scripts and fifteen expected rejections in [boundaries.csv](tests/sql-results/boundaries.csv), excluded from conformance totals.

## Performance versus SQLite

For 150 repetitions TeeBI took less time on grouped aggregates and more on unfiltered COUNT. At 75 repetitions SUM was comparable (ratio within 0.90–1.10). The two shorter workloads were added after exploratory runs to examine setup costs. All workloads from the final run are shown. These measurements apply to whole scripts.

| Setting | Value |
|---|---|
| Host | Intel Core i9-13900HK, 14 cores, 20 logical processors, 34,048,909,312 bytes physical memory reported by Windows |
| OS and driver | Windows 11 Pro 10.0.26300, Python 3.14.7 |
| TeeBI | Delphi dcc64 37.0.60952.8797, Win64 Release, full rebuild, optimization enabled, assertions, debug info, local symbols, range and overflow checks disabled by [build flags](tests/BuildSQLRelease.ps1) |
| SQLite | 3.50.1 64-bit CLI, source ID b77dc5e0f596d2140d9ac682b2893ff65d3a4140aa86067a3efebe29dc914c95, in-memory database, init file disabled, automatic indexes enabled |
| Concurrency | Sequential clients, one process at a time, SQLite PRAGMA threads = 0, TeeBI defaults, internal worker count unmeasured, no affinity control |
| Data | z(a INT,b INT,g INT), 20,000 rows, a from 0 through 19,999, b = (37 × a) modulo 1,000, g = a modulo 8, 40 inserts of 500 rows, no declared keys or indexes |

Each trial starts fresh processes and empty tables. Both read identical SQL from a local file, SQLite via redirected stdin and TeeBI by file name. Trial zero checks equivalence and warms file caches. Eleven measured trials alternate engine order. OS caches are not flushed. Within a batch N identical SELECTs share loaded data. Every pair must match line for line after newline normalization and return the expected row count.

The [raw timings](tests/sql-results/benchmark.csv) use wall-clock nanoseconds from before process launch through captured output and exit. They include startup, file reading, parsing, loading, execution, materialization, formatting and shutdown together. Generation and comparison are excluded. No separate execution-only timing is available. TeeBI builds a result table and SQLite uses CLI output. **ms/N** amortizes all costs over N statements. MAD is the median absolute deviation from the batch median in milliseconds. Divide the SQLite median by the TeeBI median before rounding. Above 1 favors TeeBI. The spread describes these trials only.

<!-- SQL generated -->
## Generated evidence

2026-12-29 · `v20250601-462-gd431849` · tested commit `d431849877b483bbd08a2bb55b8b1ceb453472a8`

185 cases · 185 passed · 0 failed · 0 skipped

| Fixture family | Passed | Failed | Classification within fixture |
|---|---:|---:|---|
| select3 | 19 | 0 | Supported |
| DISTINCT | 6 | 0 | Supported |
| LIMIT | 6 | 0 | Supported |
| OFFSET | 6 | 0 | Supported |
| BETWEEN | 6 | 0 | Supported |
| IN | 6 | 0 | Supported |
| LIKE | 6 | 0 | Supported |
| NULL | 18 | 0 | Supported |
| TEXT | 5 | 0 | Supported |
| MATH | 7 | 0 | Supported |
| SUBSTR | 7 | 0 | Supported |
| REPLACE | 4 | 0 | Supported |
| INSTR | 4 | 0 | Supported |
| CONCAT | 4 | 0 | Supported |
| CAST | 11 | 0 | Supported |
| CASE | 25 | 0 | Supported |
| UPDATE | 20 | 0 | Supported |
| INSERT | 5 | 0 | Supported |
| GROUP_CONCAT | 8 | 0 | Supported |
| INSERT_SELECT | 5 | 0 | Supported |
| REPLACE_INTO | 7 | 0 | Supported |

### End-to-end results

| Repeated SQL | N | TeeBI ms (MAD) | SQLite ms (MAD) | TeeBI ms/N | SQLite ms/N | SQLite / TeeBI |
|---|---:|---:|---:|---:|---:|---:|
| `SELECT count(*) FROM z;` | 150 | 49.553 (0.362) | 18.965 (0.195) | 0.3304 | 0.1264 | 0.383 |
| `SELECT sum(b) FROM z;` | 150 | 61.849 (0.209) | 79.258 (0.261) | 0.4123 | 0.5284 | 1.281 |
| `SELECT count(*) FROM z WHERE b BETWEEN 120 AND 440;` | 150 | 53.118 (0.723) | 81.314 (0.683) | 0.3541 | 0.5421 | 1.531 |
| `SELECT count(*) FROM z WHERE b>=120 AND b<=440;` | 150 | 54.614 (0.742) | 90.895 (0.899) | 0.3641 | 0.6060 | 1.664 |
| `SELECT b FROM z WHERE a=720;` | 150 | 45.869 (0.644) | 71.121 (0.257) | 0.3058 | 0.4741 | 1.551 |
| `SELECT min(b) FROM z;` | 150 | 67.308 (0.746) | 94.116 (4.021) | 0.4487 | 0.6274 | 1.398 |
| `SELECT avg(b) FROM z;` | 150 | 64.218 (1.345) | 81.343 (2.175) | 0.4281 | 0.5423 | 1.267 |
| `SELECT g,count(*),sum(b) FROM z GROUP BY g ORDER BY g;` | 150 | 110.708 (0.272) | 402.751 (3.301) | 0.7381 | 2.6850 | 3.638 |
| `SELECT sum(b) FROM z;` | 75 | 46.820 (0.556) | 49.033 (0.185) | 0.6243 | 0.6538 | 1.047 |
| `SELECT count(*) FROM z WHERE b BETWEEN 120 AND 440;` | 75 | 41.694 (0.600) | 50.158 (0.362) | 0.5559 | 0.6688 | 1.203 |
<!-- SQL end -->

## Executable examples

Run this script with the console runner. The first result retains the missing value. The second uses the integer index.

```sql
CREATE TABLE t(id INT,s TEXT);
INSERT INTO t VALUES(1,'x'),(2,'y');
ALTER TABLE t ADD COLUMN v DOUBLE;
ALTER TABLE t RENAME TO u;
DELETE FROM u WHERE id=2;
SELECT * FROM u;
CREATE INDEX ix ON u(id);
SELECT id FROM u WHERE id=1;
```

## Reproduction and maintenance

From the repository root in PowerShell, use a configured TeeBI default store and the compiler, Python and sqlite3 CLI above on PATH. The [report driver](tests/SQLReport.py) generates the data locally and selects the Release runner explicitly. No external dataset is needed.

```powershell
./tests/BuildSQLRelease.ps1 -Platforms Win64
python -B tests/SQLReport.py run
python -B tests/SQLBoundaries.py
python -B tests/RenderSQL.py
python -B tests/RenderSQL.py --check
```

Only the delimited Generated evidence block is maintained by [the renderer](tests/RenderSQL.py). Check mode compares source hashes, case names, paired output hashes, table structure, links and rendered text. Review boundary errors, configuration, classifications and narrative manually after each run. The checker accepts LF and CRLF equivalents. Run from a clean checkout and record the starting revision. The original driver calls Git after writing tracked CSVs, so its version can include a dirty suffix from the results alone. This report uses Git describe on the verified starting commit. The separate [workload guide](tests/SQLScript.md) describes other benchmarks with different timing boundaries.

## Publication review

- [x] Run all named fixtures, reconcile outcomes and review expected rejections.
- [x] Check paired outputs, repetitions, variability, ratios and workload coverage.
- [x] Provide local scripts, synthetic data recipe and machine-readable evidence.
- [x] Classify documented forms, identify unverified scope and describe semantic limitations.
- [x] Run the SQL example and check the local README link, Markdown tables and source links. No external URLs are required.
- [x] Review the reference against the implementation and raw outputs, including public file contents.
- [x] Rebuild the committed engine and harness in a clean checkout and run all named cases against that revision.
- [x] Verify repository inputs and evidence files, review public content and check rendered Markdown and README navigation.
