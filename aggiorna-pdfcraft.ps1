# Aggiorna PdfCraft Traduttore all'ultima release ufficiale, riapplica il traduttore,
# ricompila in italiano e aggiorna l'exe + la scorciatoia sul desktop.
#
#   powershell -ExecutionPolicy Bypass -File aggiorna-pdfcraft.ps1
#   powershell -ExecutionPolicy Bypass -File aggiorna-pdfcraft.ps1 -OnlyCheck     (solo confronto versioni)
#   powershell -ExecutionPolicy Bypass -File aggiorna-pdfcraft.ps1 -Force         (ricompila anche senza novita')
#   powershell -ExecutionPolicy Bypass -File aggiorna-pdfcraft.ps1 -Tag v0.24.0
param(
    [string]$Tag = '',
    [switch]$Force,
    [switch]$OnlyCheck,
    [switch]$NoBuild
)
$ErrorActionPreference = 'Stop'

$repo    = 'C:\Users\gimmy\repos\pdfcraft-it'
$i18n    = 'C:\Users\gimmy\repos\craft-i18n'
$catalog = Join-Path $i18n 'locales\it\pdfcraft.tsv'
$apps    = 'C:\Users\gimmy\Apps\PdfCraft-Traduttore'
$exe     = Join-Path $apps 'pdfcraft.exe'
$desktop = [Environment]::GetFolderPath('Desktop')
$lnk     = Join-Path $desktop 'PDFCRAFT_TRADUTTORE.lnk'

function Step([string]$m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Warn([string]$m) { Write-Host "!!  $m" -ForegroundColor Yellow }
function Die([string]$m)  { Write-Host "XX  $m" -ForegroundColor Red; exit 1 }

# Aggiunge al catalogo le righe del traduttore che mancano (per chiave). Non duplica nulla.
function Add-MissingRows([string]$Catalog, [string[]]$Rows) {
    $have = @{}
    foreach ($r in [System.IO.File]::ReadAllLines($Catalog, [System.Text.Encoding]::UTF8)) {
        $c = $r -split "`t"
        if ($c.Count -ge 2) { $have[$c[1]] = $true }
    }
    $add = @()
    foreach ($r in $Rows) {
        $c = $r -split "`t"
        if ($c.Count -ge 2 -and -not $have.ContainsKey($c[1])) { $add += $r }
    }
    if ($add.Count -gt 0) {
        $bytes = [System.IO.File]::ReadAllBytes($Catalog)
        $text = ($add -join "`n") + "`n"
        if ($bytes.Length -gt 0 -and $bytes[-1] -ne 10) { $text = "`n" + $text }
        [System.IO.File]::AppendAllText($Catalog, $text, (New-Object System.Text.UTF8Encoding($false)))
    }
    return $add.Count
}

# --- 0. requisiti -------------------------------------------------------------
foreach ($cmd in 'git', 'cargo') {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { Die "Manca $cmd nel PATH" }
}
if (-not (Test-Path $repo)) { Die "Manca il repository $repo" }
if (-not (Test-Path $i18n)) { Die "Manca il checkout dei cataloghi $i18n" }

Push-Location $repo
try {
    # --- 1. versione ufficiale piu' recente ------------------------------------
    Step 'Cerco l''ultima release ufficiale'
    git fetch upstream --tags --quiet --force
    if (-not $Tag) {
        $Tag = git tag --list 'v*' --sort=-v:refname | Where-Object { $_ -notmatch 'nightly' } | Select-Object -First 1
    }
    if (-not $Tag) { Die 'Nessun tag ufficiale trovato' }

    $branch = git rev-parse --abbrev-ref HEAD
    $current = ''
    if ($branch -match '^feat/traduttore-(.+)$') { $current = $Matches[1] }
    Write-Host "    ufficiale: $Tag    installata: $(if ($current) { $current } else { 'sconosciuta' })"

    if ($OnlyCheck) {
        if ($current -eq $Tag) { 'Gia'' aggiornato.' } else { "Aggiornamento disponibile: $current -> $Tag" }
        return
    }
    if ($current -eq $Tag -and (Test-Path $exe) -and -not $Force) {
        Step "Gia'' aggiornato a $Tag (usa -Force per ricompilare)"
        return
    }

    # --- 2. il repository deve essere pulito ----------------------------------
    $dirty = git status --porcelain
    if ($dirty) { Die "Il repository ha modifiche non committate:`n$dirty" }

    # --- 3. salvo i commit del traduttore e i file di servizio -----------------
    Step 'Riapplico il traduttore sulla nuova versione'
    $ours = @(git log --reverse --format=%H --grep='solo fork' $branch)
    if (-not $ours) { Die 'Nessun commit del traduttore (messaggi con "solo fork")' }
    $tooling = @('aggiorna-pdfcraft.ps1', 'build-it.ps1', 'create-shortcut.ps1', 'translator-it.tsv')
    # I file di servizio viaggiano nella versione piu' recente, comunque sia la cronologia.
    $tmp = Join-Path $env:TEMP ('pdfcraft-tool-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    foreach ($f in $tooling) {
        $src = Join-Path $repo $f
        if (Test-Path $src) { Copy-Item $src $tmp -Force }
    }

    git checkout -q -B "feat/traduttore-$Tag" $Tag
    if ($LASTEXITCODE -ne 0) { Die "git checkout di $Tag fallito" }

    foreach ($c in $ours) {
        git cherry-pick -n $c
        if ($LASTEXITCODE -ne 0) {
            Warn "Conflitti riapplicando $c"
            git status --short
            Die @"
Risolvi i conflitti nei file qui sopra, poi:
  cd $repo
  git add -A
  git commit -m "feat(ui): pulsante Traduci (solo fork) su $Tag"
  git cherry-pick --quit
  powershell -ExecutionPolicy Bypass -File .\aggiorna-pdfcraft.ps1 -Force
Gli agganci sono sempre: crates/ui-egui/src/lib.rs, crates/ui-egui/Cargo.toml,
crates/ui-egui/src/canvas.rs (campo + init + chiamata a translate::show),
crates/ui-egui/src/canvas/selection.rs (pulsante + ramo Translate), apps/pdfcraft/src/main.rs.
"@
        }
    }
    foreach ($f in $tooling) {
        $src = Join-Path $tmp $f
        if (Test-Path $src) { Copy-Item $src (Join-Path $repo $f) -Force }
    }
    Remove-Item $tmp -Recurse -Force
    git add -A
    git diff --cached --quiet
    if ($LASTEXITCODE -eq 0) {
        Warn 'Nessuna differenza da applicare: il traduttore sembra gia'' nella versione ufficiale'
    } else {
        git commit -q -m "feat(ui): pulsante Traduci sulla selezione di testo, su PdfCraft $Tag (solo fork)"
        if ($LASTEXITCODE -ne 0) { Die 'Commit del traduttore fallito' }
    }
    Write-Host "    ramo: feat/traduttore-$Tag   commit: $(git rev-parse --short HEAD)"

    # --- 4. cataloghi italiani ------------------------------------------------
    Step 'Allineo i cataloghi italiani'
    Push-Location $i18n
    try {
        git fetch origin --quiet
        $rows = [System.IO.File]::ReadAllLines((Join-Path $repo 'translator-it.tsv'), [System.Text.Encoding]::UTF8)
        $main = git show origin/main:locales/it/pdfcraft.tsv
        $haveMain = @{}
        foreach ($r in $main) { $c = $r -split "`t"; if ($c.Count -ge 2) { $haveMain[$c[1]] = $true } }
        $missing = 0
        foreach ($r in $rows) { $c = $r -split "`t"; if ($c.Count -ge 2 -and -not $haveMain.ContainsKey($c[1])) { $missing++ } }
        if ($missing -eq 0) {
            git checkout -q -B main origin/main
            git branch -D it/traduttore-023 2>$null | Out-Null
            Write-Host '    righe italiane gia'' upstream: niente commit locale'
        } else {
            Write-Host "    mancano $missing righe upstream: riallineo il branch locale"
            git rebase origin/main 2>&1 | Select-Object -Last 3
            if ($LASTEXITCODE -ne 0) { Die "Rebase di craft-i18n fermo: risolvi e lancia git rebase --continue in $i18n" }
        }
        $added = Add-MissingRows $catalog $rows
        if ($added -gt 0) { Write-Host "    aggiunte $added righe italiane" }
    } finally { Pop-Location }

    # --- 5. compilo -----------------------------------------------------------
    if ($NoBuild) {
        Warn "-NoBuild: mi fermo qui. Per compilare e installare: cargo build --release -p pdfcraft"
        return
    }
    Step 'Compilo la release (puo'' volerci un po'')'
    $env:CRAFT_I18N_DIR = $i18n
    cargo build --release -p pdfcraft
    if ($LASTEXITCODE -ne 0) { Die 'Compilazione fallita' }
    $built = Join-Path $repo 'target\release\pdfcraft.exe'
    if (-not (Test-Path $built)) { Die "Manca $built" }

    # --- 6. installo: exe + scorciatoia ---------------------------------------
    Step 'Installo'
    New-Item -ItemType Directory -Force -Path $apps | Out-Null
    if (Test-Path $exe) { Copy-Item $exe "$exe.bak" -Force }
    Copy-Item $built $exe -Force
    $w = New-Object -ComObject WScript.Shell
    $s = $w.CreateShortcut($lnk)
    $s.TargetPath = $exe
    $s.WorkingDirectory = $apps
    $s.IconLocation = $exe
    $s.Description = "PdfCraft $Tag con traduttore (fork)"
    $s.Save()

    Write-Host ''
    Write-Host "Fatto: PdfCraft $Tag con traduttore" -ForegroundColor Green
    Write-Host "  exe:        $exe ($([math]::Round((Get-Item $exe).Length / 1MB, 1)) MB)"
    Write-Host "  scorciatoia $lnk"
    Write-Host "  ramo:       feat/traduttore-$Tag"
} finally {
    Pop-Location
}
