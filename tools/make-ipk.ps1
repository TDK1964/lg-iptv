<#
    make-ipk.ps1 — builds the webOS .ipk for this app.

    Steps:
      1. npm run build      — compile js/ -> dist/, build compat/css/bundles
      2. package-files.js   — stage only the shipping files into output/app
      3. ares-package       — pack output/app into output/<id>_<version>_all.ipk

    Usage (from anywhere):
      powershell -ExecutionPolicy Bypass -File tools\make-ipk.ps1
      powershell -ExecutionPolicy Bypass -File tools\make-ipk.ps1 -SkipBuild

    Requires LG's CLI on PATH:  npm install -g @webos-tools/cli
#>
[CmdletBinding()]
param(
    # Reuse the existing dist/ instead of rebuilding (faster for repeat packs).
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'

# Repo root is the parent of this script's folder (tools/).
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Fail($msg) { Write-Host "make-ipk: $msg" -ForegroundColor Red; exit 1 }

# ares-package is the one thing we can't install for them — check it first so
# the failure is a clear sentence, not a "command not found" three steps in.
$ares = Get-Command ares-package -ErrorAction SilentlyContinue
if (-not $ares) {
    Fail "ares-package not found on PATH. Install LG's CLI with:`n       npm install -g @webos-tools/cli"
}

$StageDir = Join-Path $Root 'output\app'
$OutDir   = Join-Path $Root 'output'

if ($SkipBuild) {
    Write-Host "make-ipk: skipping build (-SkipBuild)" -ForegroundColor Yellow
} else {
    Write-Host "make-ipk: building dist/ ..." -ForegroundColor Cyan
    npm run build
    if ($LASTEXITCODE -ne 0) { Fail "npm run build failed (exit $LASTEXITCODE)" }
}

Write-Host "make-ipk: staging shipping files -> output/app ..." -ForegroundColor Cyan
node tools/package-files.js $StageDir
if ($LASTEXITCODE -ne 0) { Fail "package-files.js failed (exit $LASTEXITCODE)" }

Write-Host "make-ipk: packaging ipk ..." -ForegroundColor Cyan
# --no-minify: bundles are already minified by terser during the build; the
# repo's release process packs without re-minifying.
ares-package --no-minify $StageDir --outdir $OutDir
if ($LASTEXITCODE -ne 0) { Fail "ares-package failed (exit $LASTEXITCODE)" }

$ipk = Get-ChildItem -Path $OutDir -Filter '*.ipk' |
       Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($ipk) {
    $kb = [math]::Round($ipk.Length / 1KB)
    Write-Host "make-ipk: done -> $($ipk.FullName) ($kb KB)" -ForegroundColor Green
} else {
    Write-Host "make-ipk: done, but no .ipk found in $OutDir" -ForegroundColor Yellow
}