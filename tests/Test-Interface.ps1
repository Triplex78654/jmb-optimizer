# Installe l'appli, la fait vivre dans une vraie fenêtre (analyse, conseils, arrêter, régler, comparer, annuler), puis la désinstalle.
# ATTENTION : change de vrais réglages (et les remet). À lancer sur un PC de test, en administrateur. Photos et journal dans $env:JMB_OUT.
$ErrorActionPreference = 'Stop'; [Console]::OutputEncoding = [Text.Encoding]::UTF8
$racine = Split-Path $PSScriptRoot; $ps = "$([Environment]::SystemDirectory)\WindowsPowerShell\v1.0\powershell.exe"
if (-not $env:JMB_OUT) { $env:JMB_OUT = Join-Path $env:TEMP 'jmb-test' }; $null = New-Item $env:JMB_OUT -ItemType Directory -Force
function Verifie($ok, $quoi) { if (-not $ok) { throw "ÉCHEC : $quoi" }; "ok : $quoi" }
. "$racine\Installer.ps1"; $d = Get-DossierProtege
Verifie (-not (Test-Path $d)) 'pas encore installée'
# L'appli telle qu'un pote l'a : dossier à lui, avec un Turbo, une sauvegarde, un journal et un nettoyage du dimanche.
$vieux = "$env:USERPROFILE\Jmb d'essai (1)"; $null = New-Item "$vieux\Turbo", "$vieux\Sauvegardes" -ItemType Directory -Force
foreach ($n in $nomsAppli) { Copy-Item "$racine\$n" $vieux -Recurse -Force }
Set-Content "$vieux\Turbo\vu.txt" '1'; Set-Content "$vieux\Sauvegardes\a.reg" 'x'; Set-Content "$vieux\journal.txt" 'avant'
$null = Register-ScheduledTask -TaskName 'JmbDimanche' -Action (New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-File `"$vieux\Nettoyage.ps1`" -Auto") -Trigger (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00) -Force

function Get-Fenetres { @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like "*$d\Interface.ps1*" }) }
function Attends($secondes, $test) { $fin = (Get-Date).AddSeconds($secondes); while ((Get-Date) -lt $fin) { if (& $test) { return $true }; Start-Sleep -Milliseconds 300 }; $false }
$t = Get-Date
Start-Process $ps "-NoProfile -ExecutionPolicy Bypass -File `"$vieux\Interface.ps1`"" -WindowStyle Hidden
Verifie (Attends 60 { @(Get-Fenetres | Where-Object { (Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue).MainWindowTitle }).Count }) "ouverte depuis l'ancien dossier, installée et relancée depuis Program Files ($([int]((Get-Date) - $t).TotalSeconds) s)"
Verifie ((Get-Fenetres)[0].CommandLine -like '*-Nouveau*') 'message de première installation demandé'
Get-Fenetres | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Verifie ((Get-VersionDe $d) -eq (Get-VersionDe $racine)) 'bonne version installée'
Verifie ((Test-Path "$d\Turbo\vu.txt") -and (Test-Path "$d\Sauvegardes\a.reg") -and (Get-Content "$d\journal.txt") -eq 'avant') 'Turbo, sauvegardes et journal repris'
Verifie ((Get-ScheduledTask JmbDimanche).Actions[0].Arguments -eq "-File `"$d\Nettoyage.ps1`" -Auto") 'nettoyage du dimanche redirigé'
Verifie (@(Get-Raccourcis | Where-Object { Test-Path $_ }).Count -eq 2 -and (Get-ItemProperty $cleAppli).DisplayVersion -eq "$(Get-VersionDe $d)") 'raccourcis et entrée dans les applications installées'
# Personne d'autre qu'un administrateur ne peut écrire dans le dossier.
$ecrit = @(Get-ChildItem $d -Recurse -Force | ForEach-Object { Get-Acl $_.FullName }) + (Get-Acl $d) | ForEach-Object Access | Where-Object {
    $_.AccessControlType -eq 'Allow' -and $_.FileSystemRights -match 'FullControl|Modify|Write' -and "$($_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]))" -notin 'S-1-5-18', 'S-1-5-32-544', 'S-1-3-0', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464' }
Verifie (-not $ecrit) "dossier protégé en écriture $($ecrit | Select-Object -First 3 | ForEach-Object { "[$($_.IdentityReference) $($_.FileSystemRights)]" })"
# Nouvelle version : le dossier plus récent met à jour l'appli installée.
Set-Content "$d\version.txt" '0.9'; Install-Appli $vieux; Verifie ((Get-VersionDe $d) -eq (Get-VersionDe $racine)) 'mise à jour depuis un dossier plus récent'
Remove-Item "$d\Turbo" -Recurse -Force

# Parcours dans la vraie fenêtre : une copie de test remplace l'affichage final (jamais dans la version livrée).
$code = [IO.File]::ReadAllText("$d\Interface.ps1"); $fin = '[void]$win.ShowDialog()'; $k = $code.LastIndexOf($fin)
[IO.File]::WriteAllText("$d\Interface.ps1", $code.Substring(0, $k) + ". '$($PSScriptRoot -replace "'", "''")\parcours.ps1'", (New-Object Text.UTF8Encoding $true))
@(& "$PSScriptRoot\faux-pc.ps1") | Export-Clixml "$env:JMB_OUT\conseils.xml" -Depth 5 -Encoding UTF8
$p = Start-Process $ps "-NoProfile -STA -ExecutionPolicy Bypass -File `"$d\Interface.ps1`"" -PassThru -RedirectStandardError "$env:JMB_OUT\ui-erreurs.txt"; $null = $p.Handle
if (-not $p.WaitForExit(1200000)) { taskkill.exe /PID $p.Id /T /F | Out-Null }
$journal = Get-Content "$env:JMB_OUT\ui.txt" -Raw -Encoding UTF8; $journal
Verifie ($journal -match 'PARCOURS FINI' -and $journal -cnotmatch 'ÉCHEC|ERREUR') "parcours complet dans la fenêtre (code $($p.ExitCode))"

Uninstall-Appli -Oui
Verifie (Attends 30 { -not (Test-Path $d) }) 'désinstallée : dossier supprimé'
Verifie (-not (Test-Path $cleAppli) -and -not (Get-Raccourcis | Where-Object { Test-Path $_ })) 'désinstallée : raccourcis et entrée retirés'
Unregister-ScheduledTask -TaskName 'JmbDimanche' -Confirm:$false; Remove-Item $vieux -Recurse -Force
'=== INTERFACE OK ==='
