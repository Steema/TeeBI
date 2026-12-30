param([string]$TeeSource = 'C:\Root\TeeChartVCL\sources9\VCL')
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $src = (Resolve-Path '..\..\..\..\sources').Path
    $tee = (Resolve-Path $TeeSource).Path
    New-Item -ItemType Directory -Force build\units | Out-Null
    brcc32 CourtMedia.rc
    if ($LASTEXITCODE) { throw 'Cannot embed the sky and guide' }
    $options = @('-Q', '-NSSystem;System.Win;Winapi;Data;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;VclTee;Xml;Web;Datasnap;Bde;FireDAC;Soap',
        "-U.;$src;$src\vcl;$tee", "-I$src;$tee", "-R$tee;$tee\TeeWorld", '-N0build\units')
    dcc64 @options -B -Ebuild\units "$src\..\tests\Drill\StudioCheck.dpr"
    if ($LASTEXITCODE) { throw 'StudioCheck compilation failed' }
    & .\build\units\StudioCheck.exe
    if ($LASTEXITCODE) { throw 'Studio checks failed' }
    dcc64 @options -Ebuild '-Ubuild\units' TeeBIDrill.dpr
    if ($LASTEXITCODE) { throw 'TeeBIDrill compilation failed' }
    Compress-Archive -Path build\TeeBIDrill.exe -DestinationPath build\TeeBIDrill-Win64.zip -Force
} finally {
    Pop-Location
}
