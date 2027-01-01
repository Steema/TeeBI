# TeeBI

TeeBI is an in-memory analytics library for Delphi and Free Pascal. Load data, run queries and summaries, and display the results in charts, grids, and pivot tables.

[Install TeeBI](install/readme.md) · [Run the starter demo](demos/start_here/readme.md) · [Read the documentation](docs/readme.md) · [SQL reference](SQL.md) · [Connect an AI agent via MCP](mcp/)

> <a href="https://berneda.com/"><img src="docs/img/teebi-server-beta.png" alt="Beta" width="40" height="40" align="middle"> <strong>Try the live TeeBI server</strong></a>
>
> Explore sample datasets, run queries, and create charts in your browser.

[![TeeBI Start Here demo showing a stock summary in a pivot grid and stacked bar chart](demos/start_here/TeeBI_StartHere.png)](demos/start_here/readme.md)

## What you can do

- [Import data](demos/delphi/vcl/Import) from files and databases into the column-oriented `TDataItem` model.
- [Query and summarize data](https://github.com/Steema/TeeBI/wiki/queries) in Pascal or with TeeBI’s SQL-like syntax.
- [Explore results](docs/img/readme.md) in charts, grids, and multidimensional pivot tables.
- Work with data in memory and explore the [speed benchmarks](demos/delphi/vcl/Speed) and [large-data examples](demos/experiments/bigdata/OneBillion).

## Try it

The [Start Here demo](demos/start_here/readme.md) loads the included CSV and displays total stock by category and color. The form’s `BIQuery1`, `BIGrid1`, and `BIChart1` components share the same query result.

```pascal
Source := TBICSV.FromFile('products-10000.csv');
BIQuery1.Parse(Source, 'Sum(Stock) group by Category, Color');

StockByCategory := BIQuery1.Calculate;
BIGrid1.Data := StockByCategory;
BIChart1.Data := StockByCategory;
```

Open [TeeBI_StartHere.dproj](demos/start_here/TeeBI_StartHere.dproj) in RAD Studio to run the full example, including sample-file lookup and data cleanup.

## Import INI, YAML and TOML

Include `BI.CSV` in your uses clause. Call `TBIINI.FromFile('sites.ini')`,
`TBIYAML.FromFile('products.yml')` (also `.yaml`) or
`TBITOML.FromFile('products.toml')`. Free the returned `TDataItem` after use.
Each reader also accepts strings via `FromText`.

Each file produces one table. INI and TOML sections become rows with a
`Section` column. Keys before the first section form a separate row.
For TOML, a series of `[[products]]` tables with the same name also works.
YAML accepts a mapping or a block list of records, optionally under one
root key. Nested mapping keys become dotted column names.

Use simple scalar values on a single line. Numbers and booleans are inferred
per column. Quote identifiers such as `"001"` to preserve leading zeros.
Absent keys and YAML nulls become missing values. Column names are matched
case-insensitively. Duplicate keys in a row raise an error.

These readers cover a tabular subset. Avoid YAML anchors, aliases, tags,
flow collections, multiline values and multiple documents, and TOML arrays,
inline tables and multiple groups of array tables. Limits are 1,024 columns,
10 million table cells and 64 nested YAML mapping levels.

## Explore further

[More demos](demos) · [API reference](https://www.steema.com/docs/TeeBIVCLReference.htm) · [Release notes](docs/releasenotes.md)

For questions and discussion, join the [TeeBI Telegram group](https://t.me/steema_bi).
