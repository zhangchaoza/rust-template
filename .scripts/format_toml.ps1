#!/usr/bin/env pwsh

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command tombi -ErrorAction SilentlyContinue)) {
    Write-Error 'Required command not found: tombi'
    exit 1
}

$failed = $false

# Template directories that define their own tombi.toml.
$templateDirs = @(
    Get-ChildItem -Path $repoRoot -Directory | Where-Object {
        Test-Path (Join-Path $_.FullName 'tombi.toml')
    }
)

foreach ($dir in $templateDirs) {
    Write-Host "===== $($dir.FullName) ====="
    Push-Location $dir.FullName
    try {
        & tombi format .
        if ($LASTEXITCODE -ne 0) {
            $failed = $true
        }
    }
    finally {
        Pop-Location
    }
}

# Repository TOML files outside template directories (e.g. root and .github).
$excluded = @($templateDirs.Name) + @('temp', 'target', '.git')
$repoFiles = @(
    Get-ChildItem -Path $repoRoot -Filter *.toml -File -Recurse -Force | Where-Object {
        $relative = [System.IO.Path]::GetRelativePath($repoRoot, $_.FullName)
        $top = ($relative -split '[\\/]')[0]
        $top -notin $excluded
    } | ForEach-Object { $_.FullName }
)

if ($repoFiles.Count -gt 0) {
    Write-Host "===== $repoRoot ====="
    Push-Location $repoRoot
    try {
        & tombi format @repoFiles
        if ($LASTEXITCODE -ne 0) {
            $failed = $true
        }
    }
    finally {
        Pop-Location
    }
}

if ($failed) {
    exit 1
}
