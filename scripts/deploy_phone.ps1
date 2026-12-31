<#
.SYNOPSIS
    Builds the slim android-arm64 Release APK (~17.6 MB) using a temporary ASCII
    drive mapping (workaround for Windows Dart AOT gen_snapshot non-ASCII path bug)
    and installs + launches it on a connected Android device via ADB.

.EXAMPLE
    .\scripts\deploy_phone.ps1
    .\scripts\deploy_phone.ps1 -SkipBuild
#>
param(
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$parentDir   = Split-Path -Parent $projectRoot
$folderName  = Split-Path -Leaf $projectRoot
$adb         = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
$apkRelPath  = "build\app\outputs\flutter-apk\app-release.apk"

if (-not (Test-Path $adb)) {
    throw "ADB not found at $adb"
}

if (-not $SkipBuild) {
    # Pick an unused drive letter for ASCII virtual mapping
    $used = (Get-PSDrive -PSProvider FileSystem).Name
    $drive = @('P','Q','R','S','T','U','V','W','X','Y','Z') | Where-Object { $used -notcontains $_ } | Select-Object -First 1
    if (-not $drive) { throw "No free drive letter available for subst." }
    $driveColon = "${drive}:"

    Write-Host "[1/3] Mapping $driveColon -> $parentDir ..." -ForegroundColor Cyan
    subst $driveColon "$parentDir"
    try {
        Push-Location "$driveColon\$folderName"
        Write-Host "[2/3] Building android-arm64 Release APK ..." -ForegroundColor Cyan
        flutter build apk --release --target-platform android-arm64
        if ($LASTEXITCODE -ne 0) { throw "flutter build failed with exit code $LASTEXITCODE" }
    }
    finally {
        Pop-Location
        subst $driveColon /D | Out-Null
    }
}

$apkPath = Join-Path $projectRoot $apkRelPath
if (-not (Test-Path $apkPath)) {
    throw "APK not found at $apkPath. Run without -SkipBuild first."
}

$sizeMB = [math]::Round((Get-Item $apkPath).Length / 1MB, 2)
Write-Host "[3/3] Installing $apkRelPath ($sizeMB MB) to connected device ..." -ForegroundColor Cyan

& $adb install -r $apkPath
if ($LASTEXITCODE -ne 0) { throw "adb install failed with exit code $LASTEXITCODE" }

& $adb shell am start -n com.puzzles.puzzle_collection/.MainActivity
Write-Host "Done! App launched on device." -ForegroundColor Green
