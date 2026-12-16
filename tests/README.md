## TeeBI Unit Tests

Automated test project to verify TeeBI features.
This project can run inside the IDE using TestInsight plugin, and also outside the IDE as a standalone executable.

Both runners configure `BISamples` in a temporary INI file using the repository's
`sampledata` folder. They search upward from the executable directory and then
from the working directory. No Windows registry setup is required.

`TeeBI_ChartTests.dpr` is a separate Win32 console test for TeeChart Pro and TeeBI VCL. It checks automatic XYZ, candlestick, world map, grouped-year, subtable row-count, and multiple-series charts, including a shared date-time X axis.

Run `TeeBI_ChartTests.exe -automatic` to skip the gallery drawing sweep and run the inference tests independently. The Win32 project enables `CHARTWEB` and includes `..\server` in the unit search path. For a direct dcc32 build, add `-DCHARTWEB` and the server directory to -U. The tests use an in-memory web context to check X-Chart-Style and the grouped rows without starting a server. They cover automatic defaults, explicit overrides and reset, bar and pie thresholds, cursor selection, row/column direction, grouping, stacking and field mapping.

## Performance benchmarks

Both standalone runners and AutoRun demos repeat the suite three times in the
same process. Each test is timed with `TStopwatch.ElapsedMilliseconds`.
`BI.Benchmark` stores the median for each test in the Milliseconds column.
The first comparison can use a previous single-run result. A failed round
stops the run without saving a partial benchmark. Filtered suites run once.
When the complete suite passes, a timestamped file named
`yyyy-mm-dd-hh-nn-ss-bench.txt` is written to `tests/benchmarks`.

VCL demos that use `BI.Demo.AutoRun` share the same benchmark implementation.
Running a demo with `--autorun` measures its smoke test as `Demo.AutoRun` and
writes a result only after the demo reports success.

The new file contains the current duration, the value from the most recent
benchmark for the same runner, the absolute and percentage differences, and a
status. A result is marked `REGRESSION` when it is at least 10 ms and 20% slower.
No benchmark is written when a test fails or when DUnitX runs only a filtered
subset of the suite.

!["TeeBI DUnitX TestInsight](https://github.com/Steema/BI/blob/master/docs/img/TeeBI_DUnitX_TestInsight_Tests.png)

Using:

### DUnitX test framework

https://github.com/VSoftTechnologies/DUnitX

Copyright Vincent Parret et al., VSoft Technologies

DUnitX Google+ community:

https://plus.google.com/communities/110602661860791972403

### TestInsight IDE plugin

https://bitbucket.org/sglienke/testinsight/wiki/Home

Copyright Stefan Glienke


### Embarcadero RAD Studio and DUnitX

http://docwiki.embarcadero.com/RADStudio/XE8/en/Developing_Tests_with_DUnitX



