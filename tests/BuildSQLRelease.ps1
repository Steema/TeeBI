param([ValidateSet('Win32','Win64')][string[]]$Platforms = @('Win32','Win64'))

$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    foreach ($platform in $Platforms) {
        $compiler = if ($platform -eq 'Win32') { 'dcc32' } else { 'dcc64' }
        $out = ".sqlbuild\$platform\Release"
        New-Item -ItemType Directory -Force $out | Out-Null
        & $compiler -Q -B -DRELEASE '-$O+' '-$C-' '-$D-' '-$L-' '-$R-' '-$Q-' `
            '-NSSystem;Winapi;System.Win;Data;Xml;Vcl;Data.Win;Web;Soap;Datasnap' `
            -Usources "-N0$out" "-E$out" tests\SQLScript.dpr
        if ($LASTEXITCODE) { throw "$platform Release build failed" }
    }
} finally {
    Pop-Location
}
