# TeeBI SQL reference

This reference covers Win64 Release and includes a Win32 Release comparison for the mixed-type workload from a working tree with type support and parser changes after the base commit below. The [input hashes](tests/sql-results/snapshot.json) identify the Pascal units, include files and test inputs used for this run.

## Query files directly with TSQLParser

Use a single-quoted source in FROM. The parser owns the input tables for the
lifetime of the result provider. No DLL, script object or callback is required.
An application-supplied OnGetData callback still gets the first opportunity
to resolve the source. Double any apostrophes inside SQL string literals.

```pascal
Parser:=TSQLParser.Create(nil,
  'select _filename, sum(Amount) from ''sales/**/*.csv'' group by _filename');
try
  Data:=Parser.Calculate;
finally
  Parser.Free;
end;
try
  Data.Load;
  // Consume the rows here.
finally
  Data.Free;
end;
```

| FROM source | Rows read |
| --- | --- |
| `'sales.csv'` | One table |
| `'sales.pdf'` | Best aligned text table detected by TPDFSource (Delphi) |
| `'report.xlsx/Last Month'` | One populated worksheet with a single contiguous table |
| `'report.html/sales'` | HTML table with id or name sales |
| `'report.htm/Table2'` | Second HTML table in document order if no table is named Table2 |
| `'sales/'` | All supported tables directly inside the folder |
| `'sales/202?-*.csv'` | Matching file names at this level |
| `'sales/**/*.csv'` | Matching files at this level and below |
| `'sales.zip'` | Supported tables at the archive root |
| `'sales.zip/2026/orders.csv'` | A specific member |
| `'sales.zip/**/*.json'` | JSON files throughout the archive |
| `'https://example.org/orders.csv'` | One HTTP or HTTPS download |
| `'https://example.org/sales.zip/*.csv'` | Matching files in a downloaded ZIP |

Worksheet and table selectors work on local files and HTTP(S) URLs.
The existing importers load the document before selection. Names are
case-insensitive. HTML uses id first, then name if id is absent. Table
positions start at one. Use well-formed XML-compatible HTML with the
default reader. Missing or ambiguous selectors raise errors. Without a
selector the file must still contain a single table. The headless FPC
build excludes these two importers.

Paths are relative to the process working directory unless absolute. Use
`*` for any sequence and `?` for one character in the final file name.
Place `**/` immediately before that name to recurse. Mask case sensitivity
depends on the platform. HTTP directories and nested archives are unsupported.
Folder scans skip unsupported extensions, including SQL scripts. Each matching
file must contain one table. No matches or incompatible columns raise errors.

Rows are appended in sorted path order with duplicates preserved. Columns
match by name, missing cells become NULL and new columns appear at the end.
Mixed integer widths promote to Int64 and mixed floating point and integer
values to Double. Use ORDER BY for a defined query result order.

A plain SELECT * keeps the file schema. Explicitly reference `_filename`,
`_filepath`, `_folder`, `_extension`, `_archive`, `_url` or `_row_number`
to materialize provenance. Row numbers start at one in each file. Paths
inside ZIPs are relative to the archive root. Unavailable metadata is NULL.
Existing columns take precedence over generated names.

Run only trusted SQL against trusted sources. Downloads and ZIP extraction
use temporary disk space. The full archive is extracted before filtering.
There are no built-in size quotas. Set `TSQLParser.DisableRemoteFiles:=True`
before running queries to disable HTTP and HTTPS across the process.
Local paths still use the host process permissions. FPC HTTPS needs OpenSSL.

## Dynamic PIVOT with GROUP BY

Each grouping expression can specify its axis. This example returns twelve
month rows and one column per year, with no static list of years.

```sql
SELECT SUM(Amount) AS Total FROM OrdersByDate
GROUP BY MONTH(SoldOn) ROWS, YEAR(SoldOn) COLUMNS
```

With a suffix on any dimension, other dimensions default to ROWS. For example,
`GROUP BY Region, SalesYear COLUMNS` puts Region on rows. Swap the suffixes
to transpose the grid. Multiple COLUMNS dimensions build nested headings.
Use plain aggregates such as SUM and COUNT. The COLUMNS syntax rejects
HAVING and calculations on aggregate results. Filters can leave empty bins.

TSQLParser and TBIQuery use the existing TSummary engine. No SQL library
is required in Delphi. For an existing empty TBIQuery and a Sales table
with separate Region and SalesYear fields, the equivalent native setup is

```pascal
Query.Dimensions.Add(Sales['Region'], TDimensionStyle.Row);
Query.Dimensions.Add(Sales['SalesYear'], TDimensionStyle.Column);
Query.Measures.Add(Sales['Amount'], TAggregate.Sum).Alias := 'Total';
SQL := TBISQL.From(Query);
```

SQL generation maps Row and Column to ROWS and COLUMNS. Queries without
suffixes retain automatic layout. The parser also accepts BI_ROWS and
BI_ITEMS, which the generator keeps for mixed automatic and explicit
native layouts. SQLRoundTrip checks both directions.

Native results retain the measure, dimension and value hierarchy.
TSQLScript and the shared library expose scalar columns instead. A single
measure uses headings such as 2024 and 2025. Multiple measures use headings
such as Total_2024 and N_2024. Nested keys use underscores. A missing key
gets a NULL heading. Empty SUM cells are null and empty COUNT cells are zero.

## Execution model

TeeBI SQL evaluates queries against in-memory TeeBI data. The [script interpreter](sources/BI.SQL.Script.pas) reads statements in sequence and maintains tables for the script. It handles mutations directly. For SELECT it passes the statement and tables to TBISQL.From in the [SQL parser](sources/BI.SQL.pas). The parser builds TeeBI selection or [summary](sources/BI.Summary.pas) objects using [expressions](sources/BI.Expression.pas). The script loads the result as a [TDataItem](sources/BI.DataItem.pas) table, invokes the output callback and frees the result. Consumers that need the rows later must copy them during the callback.

The [console runner](tests/SQLScript.dpr) prints pipe-separated values and can mark missing cells. SQLite runs separately as the reference engine. All classifications below apply to this script entry point.

Calls such as `SUM(LENGTH(label))` use the shared TeeBI expression parser for the inner expression. This avoids a store lookup for the complete text of the function call. Use braces around field names that contain operators or parentheses, for example `{Weight (kg)}`.

## Dialect and limitations

Supported means the named forms passed on the fixtures. Partially supported means a working subset has a known boundary. Unsupported means the script rejects the named form. **Every unlisted feature or variation is not yet verified.** No ISO SQL edition, SQLite compatibility level or compliance percentage is claimed. The suite samples common relational SQL and SQLite dialect features such as LIMIT, GROUP_CONCAT and INSERT OR REPLACE.

| Feature | Status | Scope and evidence |
|---|---|---|
| SELECT, FROM, WHERE, DISTINCT, AS | Supported | Single-table projections, expressions, aliases and duplicate elimination |
| GROUP BY, HAVING, ORDER BY | Supported | select3 includes grouping by position or alias, aggregate filters and expression ordering |
| LIMIT, OFFSET | Supported | Row windows including DISTINCT results |
| INTEGER, INT, INT64, BIGINT, INT32 | Supported | Signed 64-bit integers except INT32, which selects signed 32-bit storage |
| REAL, DOUBLE, FLOAT, SINGLE, EXTENDED | Supported | Double precision except for explicit native SINGLE and EXTENDED. Script literals pass through Double |
| DATE, DATETIME, TIMESTAMP, TIME | Supported | All four declarations map to native dkDateTime. See ISO literals below |
| BOOLEAN, BOOL | Supported | Native dkBoolean with TRUE, FALSE, 1, 0 or NULL |
| TEXT, CHAR, VARCHAR | Supported | Native text. Optional positive length for CHAR and VARCHAR neither truncates nor pads |
| NUMERIC, DECIMAL | Partially supported | Double storage. Optional precision and scale are checked syntactically but do not enforce rounding or fixed-point arithmetic |
| BLOB columns | Unsupported | No binary storage mapping in the script interpreter |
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

## Dates, times and native column types

The script accepts quoted ISO dates (`'2024-02-29'`), times (`'13:14:15.123'`) and timestamps with a space or T between them. Seconds are required in times. Fractional seconds may contain one to three digits. Time zones are unsupported. These declarations use the same Delphi TDateTime storage and do not enforce distinct date-only and time-only constraints. The console formats nonzero whole days as dates, fractional days with no date as times, and other values as timestamps. A midnight timestamp therefore prints as its date. Zero prints as midnight.

```sql
CREATE TABLE events(id INT, starts TIMESTAMP, active BOOLEAN, label VARCHAR(32), price DECIMAL(8,2));
INSERT INTO events VALUES(1,'2024-02-29 13:14:15',TRUE,'Demo',12.50);
SELECT starts,label,price FROM events WHERE active=TRUE;
```

[Native checks](tests/SQLParameters.dpr) inspect all eight TeeBI storage kinds and exercise date and Boolean parameters under comma-decimal and day-first regional settings. A date column declaration does not imply support for arbitrary SQLite date functions.

## Conformance methodology

[Fixtures](tests/SQLConformance.sql) adapt selected SQLite 3.50.1 tests including select3.test, distinct2.test, limit.test, in.test, like.test, null.test and func.test, plus local regression cases. This is the complete named fixture file, a subset of SQLite behavior. [SQLConformance.py](tests/SQLConformance.py) prepends shared setup to each case and runs two fresh processes. It compares ordered output, normalizes decimal-looking cells numerically and distinguishes missing values from empty strings. Numeric text can compare equal to numbers. Embedded delimiters, newlines and literal null markers can confuse this format. The SQLite comparison checks values only. Native type checks run separately.

[Case records](tests/sql-results/cases.csv) contain queries, expected and actual output and diagnostic timings. Any error, unsupported response or difference counts as failure. No failures or skips remain in this run. An earlier sandbox run had 18 default-store configuration errors. Access to the normal configured registry resolved all 18. Separate [boundary probes](tests/SQLBoundaries.py) record two successful scripts and seventeen expected rejections in [boundaries.csv](tests/sql-results/boundaries.csv), excluded from conformance totals.

## SQLite speedtest1

[SQLiteSpeedtest.py](tests/SQLiteSpeedtest.py) runs the original SQLite 3.50.1 C program and separately replays SQL captured with its --script option. See [build instructions and replay differences](tests/SQLScript.md). The native in-memory program at size 100 took 1.776 s for main and 2.602 s for the default mix1 suite (medians of three runs). These native totals apply to SQLite only.

| Shared CLI replay, median of three runs | SQLite | TeeBI Win32 | TeeBI Win64 |
|---|---:|---:|---:|
| main size 100, blocks 100 through 145, seven blocks | 0.753 s | 1.885 s | 1.926 s |
| main size 1, 26 of 32 blocks with adaptations | 0.038 s | 0.151 s | 0.155 s |

Both TeeBI targets matched the reference outputs of the adapted scripts. The first seven blocks load three tables of 50,000 rows each at size 100. The smaller replay includes additional writes, lookups and indexes. Neither replay is an official SQLite benchmark score for TeeBI.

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

### Mixed-type benchmark method

The [mixed-type trials](tests/sql-results/types.csv) use the same 20,000 rows for all queries in each run. The generator writes one script to `.sqlbuild/types-workload.sql`. It loads 40 batches of 500 rows into a table with all eight TeeBI storage kinds. It uses quarter-unit values for the three floating-point filters, alternating Boolean values, repeated labels and ISO dates spanning 2024. SQLite uses its own storage rules, including text for the ISO values. These results compare SQL workloads, not the precision of the underlying storage formats.

Each trial rotates the order of the three engines. The load includes the final count and, for TeeBI, file reading. The query blocks exclude loading and include parsing, filtering or aggregation and result formatting. TeeBI uses elapsed times at result callbacks and prints to a pipe. Python times SQLite statements with caching disabled and formats rows in memory. All queries return one row. The harness compares every result, allowing a trailing .0 on the decimal sum. These timings are separate from the end-to-end trials above.

<!-- SQL generated -->
## Generated evidence

2026-12-30 · `v20250601-463-g186bdc1-dirty` · base commit `186bdc10c9f585e82ca5e5bd9655fd93fd16918a`

200 cases · 200 passed · 0 failed · 0 skipped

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
| TYPES | 15 | 0 | Supported |

### End-to-end results

| Repeated SQL | N | TeeBI ms (MAD) | SQLite ms (MAD) | TeeBI ms/N | SQLite ms/N | SQLite / TeeBI |
|---|---:|---:|---:|---:|---:|---:|
| `SELECT count(*) FROM z;` | 150 | 50.436 (0.442) | 20.302 (0.758) | 0.3362 | 0.1353 | 0.403 |
| `SELECT sum(b) FROM z;` | 150 | 66.283 (4.612) | 91.132 (6.141) | 0.4419 | 0.6075 | 1.375 |
| `SELECT count(*) FROM z WHERE b BETWEEN 120 AND 440;` | 150 | 53.325 (0.703) | 83.145 (1.465) | 0.3555 | 0.5543 | 1.559 |
| `SELECT count(*) FROM z WHERE b>=120 AND b<=440;` | 150 | 55.681 (1.647) | 95.036 (1.783) | 0.3712 | 0.6336 | 1.707 |
| `SELECT b FROM z WHERE a=720;` | 150 | 49.130 (0.970) | 79.170 (2.270) | 0.3275 | 0.5278 | 1.611 |
| `SELECT min(b) FROM z;` | 150 | 66.771 (1.901) | 92.365 (1.233) | 0.4451 | 0.6158 | 1.383 |
| `SELECT avg(b) FROM z;` | 150 | 62.198 (0.856) | 80.751 (1.272) | 0.4147 | 0.5383 | 1.298 |
| `SELECT g,count(*),sum(b) FROM z GROUP BY g ORDER BY g;` | 150 | 115.210 (1.334) | 395.575 (3.960) | 0.7681 | 2.6372 | 3.433 |
| `SELECT sum(b) FROM z;` | 75 | 56.413 (2.008) | 58.744 (1.622) | 0.7522 | 0.7833 | 1.041 |
| `SELECT count(*) FROM z WHERE b BETWEEN 120 AND 440;` | 75 | 50.475 (0.732) | 60.275 (1.410) | 0.6730 | 0.8037 | 1.194 |

### Mixed-type workload

SQLite 3.50.4 runs through Python sqlite3. TeeBI uses Win32 and Win64 Release. The first row measures the whole load in milliseconds. Other rows show milliseconds per query over 50 executions, using the median of 5 measured batches after one warm-up.

| Type | SQL or operation | Result | Win32 | Win64 | SQLite |
|---|---|---|---:|---:|---:|
| LOAD | `Load 20,000 rows and verify count` | 20000 | 75.6818 | 84.0861 | 36.5213 |
| INT32 | `SELECT count(*) FROM typed WHERE i BETWEEN 120 AND 440;` | 6420 | 0.1718 | 0.1488 | 0.4509 |
| INT64 | `SELECT count(*) FROM typed WHERE j BETWEEN 4294967416 AND 4294967736;` | 6420 | 0.1794 | 0.1477 | 0.4759 |
| SINGLE | `SELECT count(*) FROM typed WHERE x BETWEEN 30.0 AND 110.0;` | 6420 | 0.1791 | 0.1472 | 0.6521 |
| DOUBLE | `SELECT count(*) FROM typed WHERE y BETWEEN 30.0 AND 110.0;` | 6420 | 0.2794 | 0.1437 | 0.6867 |
| EXTENDED | `SELECT count(*) FROM typed WHERE z BETWEEN 30.0 AND 110.0;` | 6420 | 2.8838 | 2.8913 | 0.6956 |
| DECIMAL | `SELECT sum(price) FROM typed;` | 2497500 | 0.2773 | 0.2164 | 0.6381 |
| VARCHAR | `SELECT count(*) FROM typed WHERE label LIKE 'item12%';` | 200 | 3.5031 | 3.5314 | 0.7912 |
| BOOLEAN | `SELECT count(*) FROM typed WHERE active=TRUE;` | 10000 | 1.1597 | 1.3696 | 0.5494 |
| DATE | `SELECT count(*) FROM typed WHERE daystamp BETWEEN '2024-03-01' AND '2024-05-31';` | 5027 | 24.0076 | 18.5884 | 1.7005 |
| TIME | `SELECT count(*) FROM typed WHERE clocktime>='12:00:00';` | 9996 | 10.7024 | 8.4383 | 1.1817 |
| DATETIME | `SELECT min(created),max(created) FROM typed;` | 2024-01-01 00:00:15 / 2024-12-31 19:55:15 | 0.5881 | 0.4203 | 1.3171 |
| TIMESTAMP | `SELECT count(*) FROM typed WHERE stamp>='2024-07-01 12:00:00';` | 10029 | 21.8006 | 16.2800 | 1.4276 |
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
./tests/BuildSQLRelease.ps1
python -B tests/SQLReport.py run
python -B tests/SQLBoundaries.py
python -B tests/RenderSQL.py
python -B tests/RenderSQL.py --check
```

Only the delimited Generated evidence block is maintained by [the renderer](tests/RenderSQL.py). Check mode compares source hashes, case names, paired output hashes, table structure, links and rendered text. Review boundary errors, configuration, classifications and narrative manually after each run. The checker accepts LF and CRLF equivalents. Run from a clean checkout and record the starting revision. The original driver calls Git after writing tracked CSVs, so its version can include a dirty suffix from the results alone. The recorded base commit alone does not include the local changes described above. The separate [workload guide](tests/SQLScript.md) describes other benchmarks with different timing boundaries.

## Publication review

- [x] Run all named fixtures, reconcile outcomes and review expected rejections.
- [x] Check paired outputs, repetitions, variability, ratios and workload coverage.
- [x] Provide local scripts, synthetic data recipe and machine-readable evidence.
- [x] Classify documented forms, identify unverified scope and describe semantic limitations.
- [x] Run the SQL example and check the local README link, Markdown tables and source links. No external URLs are required.
- [x] Review the reference against the implementation and raw outputs, including public file contents.
- [ ] Rebuild the committed engine and harness in a clean checkout and run all named cases against that revision.
- [x] Verify repository inputs and evidence files, review public content and check rendered Markdown and README navigation.
