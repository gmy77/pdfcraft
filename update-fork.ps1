# Porta il traduttore sull'ultima versione ufficiale di PdfCraft.
# Crea un worktree nuovo dal tag ufficiale e ci riapplica i nostri commit.
# Uso:
#   powershell -ExecutionPolicy Bypass -File update-fork.ps1              (ultimo tag non-nightly)
#   powershell -ExecutionPolicy Bypass -File update-fork.ps1 -Tag v0.24.0
param([string]$Tag = '')
$ErrorActionPreference = 'Stop'
$repo = 'C:\Users\gimmy\repos\pdfcraft-it'
$i18n = 'C:\Users\gimmy\repos\craft-i18n'

Push-Location $repo
try {
    git fetch upstream --tags --quiet
    if (-not $Tag) {
        $Tag = git tag --list 'v*' --sort=-v:refname | Where-Object { $_ -notmatch 'nightly' } | Select-Object -First 1
    }
    if (-not $Tag) { throw 'Nessun tag ufficiale trovato' }
    "Versione ufficiale scelta: $Tag"

    # I nostri commit, dal piu' vecchio al piu' recente (solo quelli di questo ramo).
    $ours = git log --reverse --format=%H --grep='solo fork' HEAD
    if (-not $ours) { throw 'Nessun commit del traduttore trovato (messaggi con "(solo fork)")' }
    "Commit da riapplicare: $($ours.Count)"

    $dir = Join-Path (Split-Path $repo) "pdfcraft-it-$Tag"
    $branch = "feat/traduttore-$Tag"
    if (Test-Path $dir) { throw "Esiste gia' $dir : rimuovilo o usa un altro tag" }
    git worktree add $dir $Tag -b $branch
    if ($LASTEXITCODE -ne 0) { throw "git worktree add fallito per $Tag" }

    Push-Location $dir
    try {
        foreach ($c in $ours) {
            git cherry-pick -n $c
            if ($LASTEXITCODE -ne 0) {
                throw @"
Conflitti su $Tag (commit $c).
Risolvili nei file elencati da git status, poi:
  cd $dir
  git add -A && git commit -m 'feat(ui): pulsante Traduci (solo fork) su $Tag'
  git cherry-pick --quit
I punti di aggancio sono sempre gli stessi: crates/ui-egui/src/lib.rs, crates/ui-egui/Cargo.toml,
crates/ui-egui/src/canvas.rs (campo + init + chiamata a translate::show),
crates/ui-egui/src/canvas/selection.rs (pulsante + ramo Translate), apps/pdfcraft/src/main.rs.
"@
            }
        }
        git commit -m "feat(ui): pulsante Traduci sulla selezione di testo, su PdfCraft $Tag (solo fork)"
        "Ramo pronto: $branch in $dir"
    } finally { Pop-Location }

    # Cataloghi: le righe italiane del traduttore stanno in un commit locale di craft-i18n.
    Push-Location $i18n
    try {
        git fetch origin --quiet
        git rebase origin/main 2>&1 | Select-Object -Last 3
        if ($LASTEXITCODE -ne 0) { "ATTENZIONE: rebase di craft-i18n fermo, risolvi e lancia git rebase --continue in $i18n" }
    } finally { Pop-Location }

    Push-Location $dir
    try {
        $env:CRAFT_I18N_DIR = $i18n
        "Compilo: se fallisce, sistema gli errori e rilancia cargo build --release -p pdfcraft"
        cargo build --release -p pdfcraft 2>&1 | Select-Object -Last 5
        $built = Join-Path $dir 'target\release\pdfcraft.exe'
        if (Test-Path $built) {
            $apps = 'C:\Users\gimmy\Apps\PdfCraft-Traduttore'
            New-Item -ItemType Directory -Force -Path $apps | Out-Null
            Copy-Item $built (Join-Path $apps 'pdfcraft.exe') -Force
            "Exe aggiornato in $apps (la scorciatoia sul desktop punta li')"
        }
    } finally { Pop-Location }
} finally {
    Pop-Location
}
