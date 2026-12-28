# TeeBI MCP Server

TeeBI MCP Server is a Delphi console application that lets MCP clients explore and analyze local datasets with the TeeBI analytics engine. It runs locally over standard input and output (stdio).

## Build on Windows

1. Clone the [TeeBI repository](https://github.com/Steema/TeeBI), which includes the server source and sample datasets.
2. Open [TeeBI_MCP.dproj](sources/TeeBI_MCP.dproj) in RAD Studio 13 Florence.
3. Select **Windows 64-bit** and the **Base** configuration, then build the project. The executable is written to `mcp/sources/Win64/Base/TeeBI_MCP.exe`.

## Connect an MCP client

For clients that use an `mcpServers` JSON configuration, add this entry and update both paths to match your checkout. The sample data directory must be writable because the server stores its configuration there.

```json
{
  "mcpServers": {
    "teebi": {
      "command": "C:/src/TeeBI/mcp/sources/Win64/Base/TeeBI_MCP.exe",
      "args": ["--data-dir", "C:/src/TeeBI/sampledata"]
    }
  }
}
```

Once the client has loaded the server, try asking it to list the TeeBI datasets and preview the first two rows of `Animals`.

## What you can do

- List datasets, inspect their column types, and preview rows.
- Run TeeBI SQL queries and pivot summaries. The natural-language tool translates basic aggregate requests such as “count by cuisine” locally.
- Import local data, export results to CSV, JSON, or HTML, and generate SVG charts.

See the [tool reference](plugin/SKILL.md) for tool names and example queries.
