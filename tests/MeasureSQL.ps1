param(
    [ValidateRange(1000,1000000)][int]$Rows = 30000,
    [ValidateRange(1,100000)][int]$Queries = 60,
    [ValidateRange(1,1000)][int]$Runs = 3,
    [switch]$Writes,
    [switch]$BetweenOnly,
    [string]$Runner = (Join-Path $PSScriptRoot '..\.sqlbuild\SQLScript.exe')
)

$ErrorActionPreference = 'Stop'
function Get-MedianMs($Values) {
    $sorted = @($Values | Sort-Object)
    $middle = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return $sorted[$middle] }
    return ($sorted[$middle-1] + $sorted[$middle]) / 2
}

$path = Join-Path $PSScriptRoot "../.sqlbuild/profile-$PID.sql"
try {
    & "$PSScriptRoot/NewSQLBenchmark.ps1" -Rows $Rows -Queries $Queries -Path $path
    $lines = [IO.File]::ReadAllLines($path)
    $load = @($lines -cmatch '^(CREATE TABLE z1\(|INSERT INTO z1 VALUES )')
    $ranges = @($lines -cmatch '^SELECT count\(\*\) FROM z1 WHERE ')
    if ($ranges.Count -ne $Queries -or $load.Count -ne 1+[math]::Ceiling($Rows/500)) {
        throw 'Unexpected benchmark structure'
    }
    if ($Writes) {
        $repeat = [math]::Min(30, [int][math]::Floor(3000000 / $Rows))
        $step = [int][math]::Floor($Rows / 100)
        $cases = [ordered]@{
            Empty = @($load[0])
            Load = $load
            UpdateAll = $load + @('UPDATE z1 SET b=b+1;') * $repeat
            UpdateSome = $load + @("UPDATE z1 SET b=b+1 WHERE a <= $step;") * $repeat
            DeleteSome = $load + @(1..$repeat | ForEach-Object { "DELETE FROM z1 WHERE a <= $($_*$step);" })
            AddColumn = $load + @(1..$repeat | ForEach-Object { "ALTER TABLE z1 ADD COLUMN n$_ INT;" })
        }
        foreach ($case in $cases.Keys) {
            $check = 'SELECT count(*) FROM z1;'
            if ($case -ne 'Empty') { $check = 'SELECT count(*),sum(b) FROM z1;' }
            if ($case -eq 'AddColumn') { $check += "SELECT n$repeat FROM z1 LIMIT 1;" }
            [IO.File]::WriteAllLines($path, [string[]]($cases[$case] + $check), [Text.UTF8Encoding]::new($false))
            $samples = @(& "$PSScriptRoot/CompareSQL.ps1" -SqlFile $path -Runner $Runner -Runs $Runs)
            $tee = Get-MedianMs $samples.TeeBI_ms
            $sqlite = Get-MedianMs $samples.SQLite_ms
            if ($case -eq 'Empty') { $baseTee = $tee; $baseSQLite = $sqlite; continue }
            $n = if ($case -eq 'Load') { 1 } else { $repeat }
            [pscustomobject]@{
                Case = $case
                TeeBI_ms = [math]::Round(($tee-$baseTee)/$n,2)
                SQLite_ms = [math]::Round(($sqlite-$baseSQLite)/$n,2)
            }
            if ($case -eq 'Load') { $baseTee = $tee; $baseSQLite = $sqlite }
        }
        return
    }
    $load += 'SELECT count(*) FROM z1;'
    $cases = [ordered]@{
        Load = @()
        Sum = @('SELECT sum(b) FROM z1;') * $Queries
        LowerBound = $ranges -replace ' AND .*$', ';'
        Range = $ranges
        Between = $ranges -replace '\(b >= (\d+)\) AND \(b <= (\d+)\)', 'b BETWEEN $1 AND $2'
    }
    if ($BetweenOnly) { $cases = [ordered]@{ Load = @(); Between = $cases.Between } }
    foreach ($case in $cases.Keys) {
        [IO.File]::WriteAllLines($path, [string[]]($load + $cases[$case]), [Text.UTF8Encoding]::new($false))
        $samples = @(& "$PSScriptRoot/CompareSQL.ps1" -SqlFile $path -Runner $Runner -Runs $Runs)
        $tee = Get-MedianMs $samples.TeeBI_ms
        $sqlite = Get-MedianMs $samples.SQLite_ms
        if ($case -eq 'Load') { $baseTee = $tee; $baseSQLite = $sqlite }
        [pscustomobject]@{
            Case = $case
            TeeBI_ms = [math]::Round($tee,2)
            SQLite_ms = [math]::Round($sqlite,2)
            TeeBI_query_ms = if ($case -ne 'Load') { [math]::Round(($tee-$baseTee)/$Queries,3) }
            SQLite_query_ms = if ($case -ne 'Load') { [math]::Round(($sqlite-$baseSQLite)/$Queries,3) }
        }
    }
} finally {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
}

