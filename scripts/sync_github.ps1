<#
.SYNOPSIS
    Runs flutter analyze + flutter test, then stages, commits, and pushes
    changes to GitHub (origin main).

.EXAMPLE
    .\scripts\sync_github.ps1 -Message "polish(sudoku): tweak numpad"
    .\scripts\sync_github.ps1 -SkipTests
#>
param(
    [string]$Message = "",
    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

Push-Location $projectRoot
try {
    if (-not $SkipTests) {
        Write-Host "[1/3] Running flutter analyze & flutter test ..." -ForegroundColor Cyan
        flutter analyze
        if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed." }
        flutter test
        if ($LASTEXITCODE -ne 0) { throw "flutter test failed." }
    }

    $status = git status --porcelain
    if (-not $status) {
        Write-Host "Working tree clean. Pushing any unpushed commits ..." -ForegroundColor Yellow
        git push origin main
        return
    }

    if ([string]::IsNullOrWhiteSpace($Message)) {
        $ts = Get-Date -Format "yyyy-MM-dd HH:mm"
        $Message = "chore: sync updates ($ts)"
    }

    Write-Host "[2/3] Committing changes: $Message" -ForegroundColor Cyan
    git add -A
    git commit -m $Message
    if ($LASTEXITCODE -ne 0) { throw "git commit failed." }

    Write-Host "[3/3] Pushing to origin main ..." -ForegroundColor Cyan
    git push origin main
    if ($LASTEXITCODE -ne 0) { throw "git push failed." }

    Write-Host "Synced to GitHub successfully!" -ForegroundColor Green
}
finally {
    Pop-Location
}
