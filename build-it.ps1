# Build PdfCraft con il traduttore (fork 0.23.2) e i cataloghi italiani.
# Uso: powershell -ExecutionPolicy Bypass -File build-it.ps1
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$env:CRAFT_I18N_DIR = 'C:\Users\gimmy\repos\craft-i18n'
$catalog = Join-Path $env:CRAFT_I18N_DIR 'locales\it\pdfcraft.tsv'
if (-not (Test-Path $catalog)) { throw "Cataloghi italiani non trovati in $env:CRAFT_I18N_DIR" }

# Le righe del traduttore non sono (ancora) upstream: si aggiungono al checkout solo se mancano.
$rowsFile = Join-Path $root 'translator-it.tsv'
$rows = [System.IO.File]::ReadAllLines($rowsFile, [System.Text.Encoding]::UTF8)
$have = @{}
foreach ($r in [System.IO.File]::ReadAllLines($catalog, [System.Text.Encoding]::UTF8)) {
    $c = $r -split "`t"
    if ($c.Count -ge 2) { $have[$c[1]] = $true }
}
$add = @()
foreach ($r in $rows) {
    $c = $r -split "`t"
    if ($c.Count -ge 2 -and -not $have.ContainsKey($c[1])) { $add += $r }
}
if ($add.Count -gt 0) {
    $bytes = [System.IO.File]::ReadAllBytes($catalog)
    $text = ($add -join "`n") + "`n"
    if ($bytes.Length -gt 0 -and $bytes[-1] -ne 10) { $text = "`n" + $text }
    [System.IO.File]::AppendAllText($catalog, $text, (New-Object System.Text.UTF8Encoding($false)))
    "Aggiunte $($add.Count) righe italiane al catalogo"
} else {
    "Righe italiane del traduttore gia' presenti"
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
