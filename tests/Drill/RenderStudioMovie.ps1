# Generate the guide frames, render the actual VCL scene, then encode the silent tour.
param([string]$FFmpeg = 'ffmpeg')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot\..\..\demos\delphi\vcl\DrillStudio"
try {
    & .\Build.ps1
    New-Item -ItemType Directory -Force build/film,build/guide | Out-Null
    & $FFmpeg -loglevel error -y -i DrillGuide.mp4 -vf 'fps=25,scale=1280:720' -start_number 0 'build/guide/%04d.bmp'
    if ($LASTEXITCODE) { throw 'Guide decode failed' }
    & .\build\units\StudioCheck.exe --film
    if ($LASTEXITCODE) { throw 'Courtyard render failed' }
    & $FFmpeg -hide_banner -loglevel error -y -framerate 60 -start_number 0 -i 'build/film/%04d.bmp' -frames:v 1800 -vf 'scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p' -c:v libx264 -preset fast -crf 16 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart 'build/TeeBI-Courtyard-FullHD.mp4'
    if ($LASTEXITCODE) { throw 'Tour encode failed' }
} finally {
    Pop-Location
}
