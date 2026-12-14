$ErrorActionPreference = 'Stop'

$outputDir = $PSScriptRoot

function Write-CsvRows {
  param(
    [string]$Name,
    [string[]]$Header,
    [object[][]]$Rows
  )

  $path = Join-Path $outputDir $Name
  $lines = [System.Collections.Generic.List[string]]::new()
  $lines.Add(($Header -join ','))
  foreach ($row in $Rows) {
    $escaped = foreach ($value in $row) {
      $text = [string]$value
      if ($text.Contains(',') -or $text.Contains('"') -or $text.Contains("`n")) {
        '"' + $text.Replace('"', '""') + '"'
      }
      else {
        $text
      }
    }
    $lines.Add(($escaped -join ','))
  }
  [System.IO.File]::WriteAllLines($path, $lines, [System.Text.UTF8Encoding]::new($false))
}

Copy-Item (Join-Path $outputDir '..\ChartXYZ.csv') (Join-Path $outputDir '01_xyz_36_points.csv') -Force
Copy-Item (Join-Path $outputDir '..\ChartOHLC.csv') (Join-Path $outputDir '02_ohlc_6_candles.csv') -Force

Write-CsvRows '03_world_geo_freight_by_country.csv' @('ShipCountry','Freight') @(
  @('Argentina',132.50), @('Brazil',281.75), @('Canada',194.20), @('France',340.10),
  @('Germany',415.80), @('Italy',176.30), @('Japan',299.90), @('Spain',221.40),
  @('UK',388.60), @('USA',512.25)
)

Write-CsvRows '04_year_summary_source.csv' @('Quantity','OrderDate') @(
  @(2,'2023-01-01'), @(4,'2023-08-01'), @(8,'2024-01-01')
)

Write-CsvRows '05_subtable_counts_flat.csv' @('TableName','RowCount') @(
  @('Customers',3), @('Orders',7), @('Empty',0)
)

$categoryRows = for ($row = 0; $row -lt 40; $row++) {
  ,@("Station $row", (100 + $row), (200 + $row), (300 + $row))
}
Write-CsvRows '06_multiple_measures_categories_40.csv' @('Location','Temperature','Pressure','Humidity') $categoryRows

$noCategoryRows = for ($row = 0; $row -lt 40; $row++) {
  ,@((100 + $row), (200 + $row), (300 + $row))
}
Write-CsvRows '07_multiple_measures_no_category_40.csv' @('Temperature','Pressure','Humidity') $noCategoryRows

foreach ($count in @(2, 40, 2000)) {
  $dateRows = for ($row = 0; $row -lt $count; $row++) {
    $timestamp = [datetime]'2025-01-01T00:00:00Z'
    $timestamp = $timestamp.AddHours($row).ToString('yyyy-MM-dd HH:mm:ss')
    ,@($timestamp, (100 + $row), (200 + $row), (300 + $row))
  }
  Write-CsvRows ("08_datetime_measures_{0}_rows.csv" -f $count) @('Timestamp','Temperature','Pressure','Humidity') $dateRows
}

foreach ($count in @(99, 100)) {
  $measureRows = for ($row = 0; $row -lt $count; $row++) {
    ,@(($row * 0.5))
  }
  Write-CsvRows ("09_rowcount_threshold_{0}.csv" -f $count) @('Measurement') $measureRows
}

$percentageRows = for ($row = 0; $row -lt 4; $row++) {
  ,@("Period $row", (25 + $row), (75 - $row))
}
Write-CsvRows '10_percentage_composition.csv' @('Category','Part A','Part B') $percentageRows

Write-CsvRows '11_scatter_unordered_xy.csv' @('X','Y') @(
  @(2.5,0.25), @(1.5,1.25), @(2.5,2.25), @(4.5,3.25)
)
Write-CsvRows '12_scatter_ordered_xy.csv' @('X','Y') @(
  @(1.5,0.25), @(2.5,1.25), @(2.5,2.25), @(4.5,3.25)
)
Write-CsvRows '13_scatter_manual_line_xy.csv' @('X','Y') @(
  @(2.5,0.25), @(1.5,1.25), @(2.5,2.25), @(4.5,3.25)
)

$markRows = for ($row = 0; $row -lt 30; $row++) {
  ,@("Category $row", ($row + 0.5))
}
Write-CsvRows '14_automatic_marks_30_categories.csv' @('Category','Measurement') $markRows

$readme = @'
Automatic chart detection datasets generated from tests/TeeBI_ChartTests.dpr.

The CSV files reproduce the source column names, inferable types, values and row counts used by the tests.
Internal TeeBI metadata that CSV cannot encode (geographic links, percentage semantics, nested subtables,
manual series selection and runtime resize operations) is represented by explicit columns and filenames.
'@
[System.IO.File]::WriteAllText((Join-Path $outputDir 'README.txt'), $readme, [System.Text.UTF8Encoding]::new($false))

$zipPath = Join-Path $outputDir 'automatic_chart_test_datasets.zip'
if (Test-Path -LiteralPath $zipPath) {
  Remove-Item -LiteralPath $zipPath
}
$files = Get-ChildItem -LiteralPath $outputDir -File | Where-Object { $_.Extension -in @('.csv', '.txt') }
Compress-Archive -LiteralPath $files.FullName -DestinationPath $zipPath -CompressionLevel Optimal

Write-Output $zipPath
