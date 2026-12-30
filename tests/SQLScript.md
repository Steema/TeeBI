# Running a shared SQL workload

From the repository root in PowerShell with Delphi and sqlite3 on PATH, run

```powershell
.\tests\BuildSQLRelease.ps1
foreach ($platform in 'Win32','Win64') {
    $runner = ".sqlbuild\$platform\Release\SQLScript.exe"
    .\tests\CompareSQL.ps1 -Runner $runner
    .\tests\MeasureSQL.ps1 -Rows 100000 -Queries 100 -Runs 3 -Runner $runner
    .\tests\MeasureSQL.ps1 -Writes -Rows 100000 -Runs 3 -Runner $runner
}
```

The Release script rebuilds both targets with optimization on and assertions, range checks, overflow checks and debug information off. Pass `-Runner` explicitly to select a Release binary. The default runner remains `.sqlbuild/SQLScript.exe`.

Generate one UTF-8 script containing the short regression tests and the long workload, then compare both engines.

```powershell
.\tests\NewSQLBenchmark.ps1
.\tests\CompareSQL.ps1 .sqlbuild/speed.sql -Runs 1 -Runner .sqlbuild/Win64/Release/SQLScript.exe
```

The default workload inserts 100,000 rows in batches of 500, runs 2,400 unindexed numeric range counts, adds a column, deletes 500 rows and checks the sum and count. The generator uses seed 130. Increase `-Queries` if either engine finishes in under five seconds. Generation time is excluded. Omit `-Runs 1` for three repetitions.

## Short performance comparison

Run the following command after building SQLScript.exe. Omit the arguments for a shorter run with 30,000 rows and 60 queries per case.

```powershell
.\tests\MeasureSQL.ps1 -Rows 100000 -Queries 100 -Runs 3
```

Each case runs the same generated data in a fresh process for each engine. CompareSQL checks all output lines. Load measures startup, loading and a row count. The other cases add SUM, a lower bound, a two-sided range with AND or the same bounds with BETWEEN. Total times are medians in milliseconds. Per-query estimates subtract the Load median and divide by the number of queries. Small differences can be noise, especially for short runs. Use the same binaries and settings for before/after comparisons.

Use `-BetweenOnly` to compare a previous binary supplied with `-Runner` against the current one. Run the write workload separately with the following command.

```powershell
.\tests\MeasureSQL.ps1 -Writes -Rows 100000 -Runs 7
```

Load estimates the whole batch of inserts plus validation after subtracting an empty table run. Other rows estimate milliseconds per statement after subtracting Load. Each batch repeats up to 30 statements, capped at three million input rows. UpdateSome updates the first 1% each time. DeleteSome removes another 1% of the original rows each time. AddColumn adds nullable integer columns and reads one value from the last column. Treat near-zero or negative differences as below measurement precision.

## Phase 1 of the SQLite speed comparison

From the repository root, rebuild both Release runners with timing support and run

```powershell
.\tests\BuildSQLRelease.ps1
python tests/SQLPhase1.py --rows 100000 --queries 10 --runs 3
```

The Python driver writes one standalone script to `.sqlbuild/phase1.sql` and the median
milliseconds per block to `.sqlbuild/phase1.csv`. It compares all ordered output lines
on every run, allowing relative error of 1e-12 only for AVG. Each run uses fresh
in-memory tables. There are no explicit indexes or prepared statement reuse.

These are adaptations of SQLite 3.50.1 speedtest1.c, not official scores. The fixture
uses shuffled integer keys, sequential values, repeated item labels and a small
integer category. The three LIKE blocks use the same substring patterns.

| ID | Work measured |
| --- | --- |
| 140 | COUNT, AVG, SUM(LENGTH) and GROUP_CONCAT with LIKE |
| 142 | LIKE with ORDER BY on the shuffled key |
| 145 | Same query with LIMIT 10 |
| 210 | Add a nullable integer column and count its non-NULL values instead of using DEFAULT 123 |
| 250 | Fill the new column with b * 4 and read a one-row timing marker |
| 260 | Sum the updated column |
| 520 | Two ordered DISTINCT queries on text and integer columns of the shared table |

The first three timings are totals for `--queries` statements each. TeeBI reports
cumulative elapsed time after printing each result with `--timings`. SQLite runs via
Python's sqlite3 library with perf_counter and formats rows in memory. TeeBI setup
includes file reading. Its total includes process startup and output over a pipe,
while SQLite runs in the existing Python process with the script already read.
Compare blocks as workload estimates. The median totals need not equal the sum
of the block medians.

## SQLite sources

The [SQLite 3.50.1 source archive](https://www.sqlite.org/2025/sqlite-src-3500100.zip) contains the Tcl regression tests and C benchmark in its test directory. To retrieve these locally, run

```powershell
curl.exe -fsSL https://www.sqlite.org/2025/sqlite-src-3500100.zip -o .sqlbuild/sqlite-src-3500100.zip
tar -xf .sqlbuild/sqlite-src-3500100.zip -C .sqlbuild sqlite-src-3500100/test
```

### Run the original SQLite benchmark

First build both Delphi Release targets and extract the SQLite test directory
as shown above. From an x64 Visual Studio developer PowerShell at the repo root,
compile the unmodified benchmark with the matching SQLite amalgamation.

```powershell
curl.exe -fsSL https://www.sqlite.org/2025/sqlite-amalgamation-3500100.zip -o .sqlbuild/sqlite-amalgamation-3500100.zip
Expand-Archive .sqlbuild/sqlite-amalgamation-3500100.zip .sqlbuild -Force
Push-Location .sqlbuild
cl /nologo /O2 /DSQLITE_ENABLE_RTREE /DSQLITE_ENABLE_MATH_FUNCTIONS /I sqlite-amalgamation-3500100 sqlite-src-3500100/test/speedtest1.c sqlite-amalgamation-3500100/sqlite3.c /Fe:speedtest1.exe
Pop-Location
python -B tests/SQLiteSpeedtest.py
python -B tests/SQLiteSpeedtest.py --size 0 --replay-size 100 --through145
```

The first invocation runs the native SQLite main and mix1 suites with --memdb
and --size 100 three times, saving official-*.txt under .sqlbuild. It then
captures main at size 1 with --primarykey and --script. The second invocation
captures main at size 100 and replays its first seven blocks. Use --replay-size 0
for native SQLite only. The original speedtest1-main-*.sql and the shared
replay-main-*.sql files are separate. Increasing the replay size for the whole
subset can be very slow, particularly for repeated deletes and replacements.

The replay uses the original expanded literal values. Both CLIs execute the
same modified SQL. It removes transaction wrappers and SQLite startup pragmas,
adds block markers and checks counts or sums after writes. It simplifies index
definitions, emulates the initial DEFAULT 123 with UPDATE and supplies explicit
types for the two untyped replacement tables. The omitted d column is NULL
on replacement. Six blocks are excluded (200, 300, 310, 320, 980 and 990).
See replay-status-*.csv for the per-block status. AVG uses relative tolerance
1e-12 and the final unordered DISTINCT output is compared as a multiset.
Write checks do not compare entire tables. Replay times include startup, parsing,
loading, checks and output. Native speedtest1 uses SQLite's C API and prepared
statements. Its totals cannot be compared directly to the CLI replay.

### Earlier adapted workloads

SQLScript.sql adapts select1-1.4 through select1-1.8 and delete-3.1.1 through delete-3.1.3. The generator adapts speedtest1.c cases 100 and 130 with deterministic random values, batched inserts, literal bounds and COUNT(*) in place of SQLite-specific aggregation. This comparison covers a subset of SQL semantics and does not produce an official SQLite benchmark score.

Each run starts fresh processes and includes startup, file reading and output. Use trusted SQL files only. The SQLite CLI can execute shell commands. The comparison checks ordered, pipe-separated output lines. Use ORDER BY for deterministic results. NULL and empty strings print alike. Numeric formatting can differ.

In Delphi call `TSQLScript.ExecuteFile(FileName, Callback)` from BI.SQL.Script. Each SELECT is loaded before the callback and freed immediately afterwards. The script owns its in-memory tables. An error stops execution. Existing single-query APIs are unchanged.

Supported statements include TeeBI SELECT queries, CREATE TABLE with simple unquoted names and [native column types](../SQL.md#dates-times-and-native-column-types), INSERT INTO ... VALUES with literal rows and an optional column list (omitted columns are NULL), UPDATE ... SET with optional WHERE and simultaneous assignments using the original row values, ALTER TABLE ... ADD [COLUMN] or RENAME TO, and DELETE FROM with optional TeeBI WHERE expressions. Use semicolons between statements. CAST supports INTEGER (INT), REAL, NUMERIC and TEXT. TeeBI uses a fixed double column for NUMERIC, so large integers may lose precision. BLOB casts, other constraints, transactions, composite indexes and triggers are outside this subset.

## Per-case conformance

After compiling the runner above, run `python tests/SQLConformance.py` from the repository root with Python 3 and sqlite3 on PATH. The report is written to `.sqlbuild/SQLConformance.csv`. The process completes even when individual TeeBI cases fail. Invalid SQLite fixtures stop the run.

SQLConformance.sql contains 200 cases. Fifteen cover type declarations and conversions. Twenty cover GROUP_CONCAT, INSERT INTO SELECT and conflict handling with REPLACE INTO. The original 19 come from SQLite 3.50.1 test/select3.test. Six more cases per category exercise DISTINCT, LIMIT, OFFSET, BETWEEN, IN and LIKE. The additional fixtures adapt distinct2.test, limit.test, in.test and like.test. The 30 additional NULL, text and mathematics cases include examples adapted from null.test and func.test. Another 30 cases cover SUBSTR, REPLACE, INSTR, concatenation and CAST, including four adapted func-2 cases. The 25 CASE checks include SQLite null.test cases null-2.1 through null-2.8, both CASE forms, nested branches, implicit NULL, conditional aggregates, filtering, grouping and sorting. The 20 UPDATE and 5 INSERT cases include adaptations of update.test and insert.test plus multi-column assignments, NULL handling and partial inserts. Local checks have a local- prefix. The LIKE queries compare matching row IDs under SQLite's default case handling, without testing index use or collations.

The setup before the first case marker is repeated in a fresh database for each query. Add a unique `-- case name CATEGORY` line before each additional SELECT. If the category is omitted, the runner uses the name prefix before the first hyphen. The runner passes --mark-nulls to distinguish missing values from empty strings. Reserve <NULL> for missing values and avoid pipes and line breaks in fixture text. The comparison preserves row order and column boundaries and treats 1 and 1.0 as equal. Times include process startup and setup.

The report distinguishes match, different, error and unsupported. Only explicit Unsupported diagnostics get the last status. Other parser errors and ten-second timeouts count as errors. TeeBI may report a missing default store during name resolution when run under a restricted Windows profile.

## Phase 2 additions

GROUP_CONCAT skips NULL values and produces NULL when no values remain. The separator
defaults to a comma. A quoted constant or NULL (empty separator) is supported. Input
order determines concatenation order. A result ORDER BY only sorts the output groups.

```sql
CREATE TABLE source(id INT, name TEXT);
INSERT INTO source VALUES(1,'Anna'),(1,'Joan'),(2,'Maria');
CREATE TABLE names(id INTEGER PRIMARY KEY, label TEXT);
INSERT INTO names SELECT id,group_concat(name,' / ') FROM source GROUP BY id;
REPLACE INTO names VALUES(2,'Maria / Marc');
SELECT * FROM names ORDER BY id;
```

INSERT and REPLACE accept VALUES or a materialized SELECT and an optional column
list. REPLACE and INSERT OR REPLACE delete the conflicting key and insert a full
new row. Without a key they append. Script tables accept one inline INTEGER, INT
or TEXT PRIMARY KEY. Supply non-null keys explicitly. Generated keys, updating key
columns and composite keys are unsupported. The key dictionary checks conflicts and handles exact integer key lookups.

Use TSQLTemplate for repeated positional binding from Delphi.

```pascal
Query:=TSQLTemplate.Create(
  'CREATE TABLE names(id INT, label TEXT); '+
  'INSERT INTO names VALUES(?1,?2); SELECT label FROM names WHERE id=?1;');
try
  Query.Execute([7,'Anna'],PrintResult);
finally
  Query.Free;
end;
```

Placeholders use one-based ?NNN or the next slot with ?. Numbering spans the script.
Each execution creates fresh script tables. The template caches placeholder positions
and emits SQL literals for integer, floating-point, Boolean, varDate, text and NULL arguments. It
does not cache a parsed query plan. Use trusted templates and value positions only.
The Delphi checks in SQLParameters.dpr use the same build flags as SQLScript.dpr.

## Phase 3 — integer index comparisons

```powershell
.\tests\BuildSQLRelease.ps1
python -B tests/SQLPhase3.py --rows 100000 --queries 100 --runs 3
```

The driver generates `.sqlbuild/phase3.sql`, validates the output against SQLite and
writes median block times to `.sqlbuild/phase3.csv`. The timing conventions are the
same as in phase 1. The primary key and plain column contain identical shuffled
integers. The secondary column has repeated keys. The driver repeats the same
secondary lookups before and after `CREATE INDEX by_b ON records(b)`.
The create block includes one count query. The first primary key range, including
the cost of sorting the key, is timed separately. Use --baseline to omit explicit
index creation when testing older binaries.

Script tables use the key dictionary for integer equality and build sorted row
indexes for primary key ranges on demand. A secondary index requires an explicit
CREATE INDEX on one INT or INTEGER column. Supported filters include equality,
BETWEEN and paired inclusive bounds on the same column with integer literals.
Other predicates still scan. After changes, affected sorted indexes are rebuilt
on next use. Matches are restored to input order. When more than a quarter of
the table matches, the current heuristic scans instead of sorting the matches.
This is a subset of SQLite indexing, without composite, unique or text indexes.
