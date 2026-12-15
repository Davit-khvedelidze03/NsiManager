$dotnetRoot = Join-Path $env:USERPROFILE '.dotnet10'
if (-not (Test-Path (Join-Path $dotnetRoot 'dotnet.exe'))) {
    throw ".NET 10 SDK ვერ მოიძებნა: $dotnetRoot"
}

$nvmHome = if ($env:NVM_HOME) { $env:NVM_HOME } else { Join-Path $env:LOCALAPPDATA 'nvm' }
$nodeDir = Get-ChildItem $nvmHome -Directory -Filter 'v24*' -ErrorAction SilentlyContinue |
    Sort-Object { [version]$_.Name.TrimStart('v') } | Select-Object -Last 1
if (-not $nodeDir) {
    throw "Node 24 ვერ მოიძებნა $nvmHome-ში. დააყენეთ: nvm install 24"
}

$env:DOTNET_ROOT = $dotnetRoot
$env:DOTNET_MULTILEVEL_LOOKUP = '0'
$env:NG_CLI_ANALYTICS = 'false'
$env:PATH = "$dotnetRoot;$($nodeDir.FullName);$env:PATH"
