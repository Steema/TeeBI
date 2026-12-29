param(
    [ValidateRange(1000,1000000)][int]$Rows = 100000,
    [ValidateRange(1,100000)][int]$Queries = 2400,
    [string]$Path = (Join-Path $PSScriptRoot '..\.sqlbuild\speed.sql')
)

$ErrorActionPreference = 'Stop'
$writer = [IO.StreamWriter]::new($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path), $false, [Text.UTF8Encoding]::new($false))
try {
    $writer.WriteLine([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'SQLScript.sql')))
    $writer.WriteLine('-- Adapted from SQLite speedtest1.c tests 100 and 130')
    $writer.WriteLine('CREATE TABLE z1(a INTEGER, b INTEGER, c TEXT);')
    $random = [Random]::new(130)
    for ($i = 1; $i -le $Rows; $i++) {
        if (($i-1) % 500 -eq 0) { $writer.Write('INSERT INTO z1 VALUES ') }
        $b = $random.Next($Rows)
        $writer.Write("($i,$b,'item$b')")
        if ($i % 500 -eq 0 -or $i -eq $Rows) { $writer.WriteLine(';') }
        else { $writer.Write(',') }
    }
    for ($i = 0; $i -lt $Queries; $i++) {
        $lo = $random.Next($Rows - 100)
        $hi = $lo + $random.Next(10,100)
        $writer.WriteLine("SELECT count(*) FROM z1 WHERE (b >= $lo) AND (b <= $hi);")
    }
    $writer.WriteLine('ALTER TABLE z1 ADD COLUMN note TEXT;')
    $writer.WriteLine('DELETE FROM z1 WHERE a <= 500;')
    $writer.WriteLine('SELECT sum(a) FROM z1;')
    $writer.WriteLine('SELECT count(*) FROM z1;')
} finally {
    $writer.Dispose()
}
