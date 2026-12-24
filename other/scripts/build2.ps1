$ErrorActionPreference = "Stop"

$root    = Split-Path -Parent $PSScriptRoot
$packDir = Join-Path $root "src\pack"
$srcDir  = Join-Path $root "src"
$distDir = Join-Path $root "dist"
$tag     = "mcpack:1.0"

$mcVersion     = "1.21.1"
$neoforgeVer   = "21.1.265"
$installerName = "neoforge-$neoforgeVer-installer.jar"
$fatName       = "neoforge-$neoforgeVer-installer-fat.jar"
$serverEntry   = "maven/minecraft/$mcVersion/server.jar"

$installerPath = Join-Path $packDir $installerName
$fatPath       = Join-Path $packDir $fatName
$serverPath    = Join-Path $packDir "server.jar"

Write-Host "=== Minecraft offline build ===" -ForegroundColor Cyan
Write-Host "Root: $root"

if (-not (Test-Path $installerPath)) { throw "Missing $installerName in $packDir" }
if (-not (Test-Path $serverPath))    { throw "Missing server.jar in $packDir" }

Write-Host ""
Write-Host "[1/5] Generating fat installer..." -ForegroundColor Cyan
docker run --rm -v "${packDir}:/data" -w /data eclipse-temurin:21-jre java -jar $installerName --fat-installer --fat-include-installer-libs --fat-include-minecraft --fat-include-minecraft-libs --fat-offline
if ($LASTEXITCODE -ne 0) { throw "fat-installer exited $LASTEXITCODE" }
if (-not (Test-Path $fatPath)) { throw "fat installer not created: $fatPath" }

Write-Host ""
Write-Host "[2/5] Injecting server.jar into fat installer..." -ForegroundColor Cyan
Add-Type -AssemblyName System.IO.Compression.FileSystem
$fatFull    = (Resolve-Path $fatPath).Path
$serverFull = (Resolve-Path $serverPath).Path
$zip = [System.IO.Compression.ZipFile]::Open($fatFull, 'Update')
try {
    $old = $zip.GetEntry($serverEntry)
    if ($old) { $old.Delete() }
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $serverFull, $serverEntry) | Out-Null
    Write-Host "  added $serverEntry" -ForegroundColor Green
} finally {
    $zip.Dispose()
}

Write-Host ""
Write-Host "[3/5] docker build..." -ForegroundColor Cyan
Push-Location $srcDir
try {
    docker build -t $tag .
    if ($LASTEXITCODE -ne 0) { throw "docker build exited $LASTEXITCODE" }
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "[4/5] docker save..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$tarPath = Join-Path $distDir "mcpack.tar"
docker save -o $tarPath $tag
if ($LASTEXITCODE -ne 0) { throw "docker save exited $LASTEXITCODE" }

Write-Host ""
Write-Host "[5/5] Done" -ForegroundColor Cyan
$size = [math]::Round((Get-Item $tarPath).Length / 1MB, 1)
Write-Host "  $tarPath ($size MB)" -ForegroundColor Green

Write-Host ""
Write-Host "Friend runs:" -ForegroundColor Yellow
Write-Host "  docker load -i mcpack.tar"
Write-Host "  docker run -d --name mc -p 25565:25565 --restart unless-stopped $tag"