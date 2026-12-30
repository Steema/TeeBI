# TeeBI Drill Studio

- Keep one demo project, TeeBIDrill.dpr. Use Build.ps1 for every Win64 build, including animation work.
- Run and distribute only build\TeeBIDrill.exe and the matching build\TeeBIDrill-Win64.zip. Do not generate alternative demo executables in preview or TeeChart test directories.
- Keep checks in tests\Drill\StudioCheck.dpr. Build the checks and the demo against the same TeeChart VCL sources with TDrillAnimation enabled.
