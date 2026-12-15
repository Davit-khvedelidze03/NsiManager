. "$PSScriptRoot\tools.ps1"
Set-Location "$PSScriptRoot\nsi-client"
if (-not (Test-Path 'node_modules')) { npm ci }
npm start
