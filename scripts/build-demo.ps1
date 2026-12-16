$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$libraryPath = Join-Path $repoRoot "packages\angular"
$frontendPath = Join-Path $repoRoot "examples\frontend"
$staticPath = Join-Path $repoRoot "examples\backend\priv\static\angular"
$builtFrontendPath = Join-Path $frontendPath "dist\live-angular-demo\browser"

Push-Location $libraryPath
try {
    & npm.cmd run build -- --configuration production
    if ($LASTEXITCODE -ne 0) { throw "Angular library build failed." }
}
finally {
    Pop-Location
}

Push-Location $frontendPath
try {
    if (-not (Test-Path "node_modules")) {
        & npm.cmd ci --ignore-scripts --install-links
        if ($LASTEXITCODE -ne 0) { throw "Frontend dependency installation failed." }
    }

    & npm.cmd run build -- --configuration production
    if ($LASTEXITCODE -ne 0) { throw "Frontend production build failed." }
}
finally {
    Pop-Location
}

if (-not (Test-Path $builtFrontendPath)) {
    throw "Expected frontend output was not created: $builtFrontendPath"
}

New-Item -ItemType Directory -Force -Path $staticPath | Out-Null
Get-ChildItem -LiteralPath $staticPath -Force |
    Where-Object { $_.Name -ne ".gitkeep" } |
    Remove-Item -Recurse -Force
Copy-Item -Path (Join-Path $builtFrontendPath "*") -Destination $staticPath -Recurse -Force

Write-Output "Angular production files copied to $staticPath"
