param(
    [string]$SqlFile = (Join-Path $PSScriptRoot 'SQLScript.sql'),
    [string]$Runner = (Join-Path $PSScriptRoot '..\.sqlbuild\SQLScript.exe'),
    [ValidateRange(1,1000)][int]$Runs = 3
)

$ErrorActionPreference = 'Stop'
$file = (Resolve-Path -LiteralPath $SqlFile).Path
$runnerPath = (Resolve-Path -LiteralPath $Runner).Path
$read = '.read "' + $file.Replace('\','/') + '"'
for ($i = 1; $i -le $Runs; $i++) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $actual = @(& $runnerPath $file 2>$null)
    $teeTime = $timer.Elapsed.TotalMilliseconds
    if ($LASTEXITCODE) { throw "TeeBI failed. Run SQLScript.exe with $file for details." }
    $timer.Restart()
    $expected = @(sqlite3 -batch -bail -init NUL :memory: $read)
    $sqliteTime = $timer.Elapsed.TotalMilliseconds
    if ($LASTEXITCODE) { throw 'SQLite failed' }
    if ($actual.Count -ne $expected.Count) {
        throw "TeeBI returned $($actual.Count) lines and SQLite returned $($expected.Count)"
    }
    for ($row = 0; $row -lt $actual.Count; $row++) {
        if ($actual[$row] -cne $expected[$row]) {
            throw "Line $($row+1) differs. TeeBI '$($actual[$row])', SQLite '$($expected[$row])'"
        }
    }
    [pscustomobject]@{
        Run = $i
        Lines = $actual.Count
        TeeBI_ms = [math]::Round($teeTime,2)
        SQLite_ms = [math]::Round($sqliteTime,2)
    }
}
