## TeeBI Unit Tests

Automated test project to verify TeeBI features.
This project can run inside the IDE using TestInsight plugin, and also outside the IDE as a standalone executable.

`TeeBI_ChartTests.dpr` is a separate Win32 console test for TeeChart Pro and TeeBI VCL. Run it from the repository root or the `tests` folder with the `BISamples` store configured. It checks automatic XYZ, candlestick, world map, grouped-year, subtable row-count, and multiple-series charts, including a shared date-time X axis.

## Performance benchmarks

Both test runners measure every individual test using `TStopwatch.ElapsedMilliseconds`.
When the complete suite passes, a timestamped file named
`yyyy-mm-dd-hh-nn-ss-bench.txt` is written to `tests/benchmarks`.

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



