#!/usr/bin/env pwsh

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$tempRoot = Join-Path $repoRoot 'temp'
$valuesFile = Join-Path $repoRoot '.github/workflows/template_values.toml'
$templates = @(
    'clap_gitversion'
    'clap_gitversion_175'
    'clap_gitversion_ws'
    'clap_gitversion_ws_175'
    'clap_gitversion_vws'
    'clap_gitversion_vws_175'
)

# Preflight: required commands.
foreach ($command in @('pwsh', 'cargo', 'cargo-make', 'dotnet-gitversion')) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        Write-Error "Required command not found: $command"
        exit 1
    }
}
& cargo generate --version *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Error "Required cargo subcommand not available: cargo generate (cargo-generate)"
    exit 1
}

# Preflight: required files and template directories.
if (-not (Test-Path $valuesFile)) {
    Write-Error "Template values file not found: $valuesFile"
    exit 1
}
foreach ($template in $templates) {
    if (-not (Test-Path (Join-Path (Join-Path $repoRoot $template) 'cargo-generate.toml'))) {
        Write-Error "Template not found or missing cargo-generate.toml: $template"
        exit 1
    }
}

# Fresh temp directory for generated projects.
New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
Get-ChildItem -Path $tempRoot -Force | Remove-Item -Recurse -Force

$results = [System.Collections.Generic.List[object]]::new()
foreach ($template in $templates) {
    $projectName = "${template}_test_proj"
    $projectPath = Join-Path $tempRoot $projectName
    $templatePath = Join-Path $repoRoot $template

    Write-Host ""
    Write-Host "===== $template ====="

    $passed = $true

    & cargo generate --path $templatePath --name $projectName --destination $tempRoot --template-values-file $valuesFile | Out-Host
    if ($LASTEXITCODE -ne 0) {
        $passed = $false
    }
    else {
        Push-Location $projectPath
        try {
            & cargo make check --allow-no-vcs | Out-Host
            if ($LASTEXITCODE -ne 0) {
                $passed = $false
            }
        }
        finally {
            Pop-Location
        }
    }

    $results.Add([PSCustomObject]@{
        Template = $template
        Passed   = $passed
    })
}

Write-Host ""
Write-Host "===== Summary ====="
foreach ($result in $results) {
    $status = if ($result.Passed) { 'PASSED' } else { 'FAILED' }
    Write-Host ("{0,-28} {1}" -f $result.Template, $status)
}

if ($results.Where({ -not $_.Passed })) {
    exit 1
}
