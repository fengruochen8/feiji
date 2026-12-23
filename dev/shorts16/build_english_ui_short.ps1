$ErrorActionPreference='Stop'
Set-Location -LiteralPath (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent)
python ./dev/shorts16/feature.py
if ($LASTEXITCODE) {throw 'Shorts export failed'}
