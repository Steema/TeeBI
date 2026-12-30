# TeeBI SQL shared library

Deploy just TeeBISQL.dll matching the host process architecture. The Windows
build links the Delphi runtime and TeeBI SQL engine into the DLL. It uses
Windows system libraries. No RAD Studio installation, BPLs, TeeChart, MCP
server or data directory is required on the target machine.

From the repository root with Delphi 13 command-line compilers on PATH, run

    .\sqlapi\Build.ps1
    python sqlapi/check.py

The builds go to .sqlbuild/Win32/SQLAPI and .sqlbuild/Win64/SQLAPI.
The Python example selects the DLL matching Python's bitness. Other native
hosts can resolve the two exports by name using the signatures in teebi_sql.h.
Other operating systems require separate builds and have not been tested.

## Contract

Call teebi_sql_exec with a NUL-terminated UTF-8 script and the address of a
char pointer. Each call creates fresh in-memory tables using BI.SQL.Script.
Include setup and queries in the same call. For example,

    CREATE TABLE t (id INTEGER);
    INSERT INTO t VALUES (42);
    SELECT * FROM t;

returns

    [{"columns":["id"],"rows":[[42]]}]

Status 0 returns one JSON array entry per SELECT in order, or [] for no
queries. Rows use column order. Dates use ISO text, missing and non-finite
values become null. Use an integer-aware JSON parser for large Int64 values.
Status 1 returns plain UTF-8 error text and discards any earlier results.
Status -1 indicates a missing output argument or internal failure.
Release every non-null returned pointer with teebi_sql_free before unloading.

Results are buffered in memory. Serialize calls within a process until
concurrent use has been validated. Use trusted scripts. This interface
does not load the MCP dataset catalog or provide persistent sessions.
