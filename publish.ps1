$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\tools.ps1"

$out = Join-Path $PSScriptRoot 'publish'
if (Test-Path $out) { Remove-Item $out -Recurse -Force }

Write-Host '== Client (ng build)' -ForegroundColor Cyan
Push-Location "$PSScriptRoot\nsi-client"
try {
    if (-not (Test-Path 'node_modules')) { npm ci }
    npm run build
    if ($LASTEXITCODE -ne 0) { throw 'Angular-ის build ვერ შესრულდა' }
} finally { Pop-Location }

Write-Host '== API (dotnet publish)' -ForegroundColor Cyan
dotnet publish "$PSScriptRoot\NsiManager.Api\NsiManager.Api.csproj" -c Release -r win-x64 --self-contained true -o "$out\api"
if ($LASTEXITCODE -ne 0) { throw 'API-ის publish ვერ შესრულდა' }
Remove-Item "$out\api\appsettings.Development.json" -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$out\api\logs" | Out-Null

Copy-Item "$PSScriptRoot\nsi-client\dist\nsi-client\browser" "$out\api\wwwroot" -Recurse

Write-Host "`nმზადაა: $out\api — IIS საიტის Physical path (პორტი 9006)" -ForegroundColor Green
