# Builds dist\cad-sim-copilot.zip with the skill folder at the top level,
# ready to upload in Claude (Customize > Skills > Upload a skill).
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$zip = Join-Path $dist "cad-sim-copilot.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path (Join-Path $root "skills\cad-sim-copilot") -DestinationPath $zip
Write-Host "Created $zip"
