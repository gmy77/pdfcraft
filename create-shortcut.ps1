# Crea sul desktop la scorciatoia PDFCRAFT_TRADUTTORE verso l'exe compilato.
$ErrorActionPreference = 'Stop'
$exe = 'C:\Users\gimmy\repos\pdfcraft-it\target\release\pdfcraft.exe'
if (-not (Test-Path $exe)) { throw "Manca $exe: compila prima con build-it.ps1" }
$desktop = [Environment]::GetFolderPath('Desktop')
$lnk = Join-Path $desktop 'PDFCRAFT_TRADUTTORE.lnk'
$w = New-Object -ComObject WScript.Shell
$s = $w.CreateShortcut($lnk)
$s.TargetPath = $exe
$s.WorkingDirectory = Split-Path $exe
$s.IconLocation = $exe
$s.Description = 'PdfCraft 0.23.2 con traduttore (fork)'
$s.Save()
"Creato: $lnk"
