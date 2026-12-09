# Build PdfCraft con il traduttore (fork 0.23.2) e i cataloghi italiani.
# Uso: powershell -ExecutionPolicy Bypass -File build-it.ps1
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$env:CRAFT_I18N_DIR = 'C:\Users\gimmy\repos\craft-i18n'
if (-not (Test-Path (Join-Path $env:CRAFT_I18N_DIR 'locales\it\pdfcraft.tsv'))) {
    throw "Cataloghi italiani non trovati in $env:CRAFT_I18N_DIR"
}
Push-Location $root
try {
    cargo build --release -p pdfcraft
    $exe = Join-Path $root 'target\release\pdfcraft.exe'
    if (Test-Path $exe) {
        "OK: $exe (" + [math]::Round((Get-Item $exe).Length / 1MB, 1) + " MB)"
    } else {
        throw "Build finita ma manca $exe"
    }
} finally {
    Pop-Location
}
