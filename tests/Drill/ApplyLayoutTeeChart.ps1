param([string]$WebRoot = (Join-Path $PSScriptRoot '..\..\..\web'))
$ErrorActionPreference = 'Stop'
$WebRoot = (Resolve-Path -LiteralPath $WebRoot).Path
$patch = Join-Path $PSScriptRoot 'layout-teechart.patch'
$bundle = Join-Path $WebRoot 'teechart-5.0.1.js'
$expected = '5BA8C5A1CCA5D515A5783354206CC17F158480952D85E4C2177A95A1798BE2DE'
git -C $WebRoot apply --check $patch
if ($LASTEXITCODE) { throw 'Check the web revision before applying the patch.' }
if (Test-Path -LiteralPath $bundle) {
    if ((Get-FileHash -LiteralPath $bundle).Hash -ne $expected) { throw 'Unexpected local TeeChart file.' }
} else {
    $temp = [IO.Path]::GetTempFileName()
    try {
        Invoke-WebRequest 'https://cdn.jsdelivr.net/npm/teechart.js@5.0.1/dist/teechart.js' -OutFile $temp
        if ((Get-FileHash -LiteralPath $temp).Hash -ne $expected) { throw 'Unexpected TeeChart download.' }
        [IO.File]::Copy($temp,$bundle)
    } finally { Remove-Item -LiteralPath $temp }
}
git -C $WebRoot apply $patch
if ($LASTEXITCODE) { throw 'Web patch failed.' }
