# Test complet du Turbo : analyse, application, annulation, puis comparaison avec l'état d'origine.
# ATTENTION : change de vrais réglages (et les remet). À lancer sur un PC de test, en administrateur.
$ErrorActionPreference = 'Stop'; [Console]::OutputEncoding = [Text.Encoding]::UTF8
$racine = Split-Path $PSScriptRoot; $turbo = "$racine\Turbo.ps1"; $d = "$racine\Turbo"
function Verifie($ok, $quoi) { if (-not $ok) { throw "ÉCHEC : $quoi" }; "ok : $quoi" }
function Lance($mode) { $o = @(powershell -NoProfile -ExecutionPolicy Bypass -File $turbo -Mode $mode); $script:code = $LASTEXITCODE; $script:sortie = $o -join "`n"; $script:sortie }
# On prend les fonctions de Turbo.ps1 pour lire l'état, sans lancer le script.
$ast = [Management.Automation.Language.Parser]::ParseFile($turbo, [ref]$null, [ref]$null)
. ([scriptblock]::Create($ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$regles' }, $true).Extent.Text))
foreach ($f in $ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $false)) { . ([scriptblock]::Create($f.Extent.Text)) }
function Etat($a) {
    $v = switch ($a.T) { 'reg' { $r = Read-Reg $a.P $a.N; "$($r.Existe)|$($r.Type)|$($r.Valeur)" } 'service' { (Get-Avant $a).Mode } 'tache' { "$((Get-ScheduledTask -TaskName $a.N -TaskPath $a.P).Settings.Enabled)" } 'mp' { "$((Get-MpPreference).($a.N))" } default { '' } }
    "$v"
}
# Faux programmes au démarrage, avec un nom piégé (crochets) et un programme à ne jamais proposer.
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
Write-Reg $run 'Steam [test] *' '"C:\Program Files (x86)\Steam\steam.exe" -silent' 'String'
Write-Reg $run 'Riot Vanguard' '"C:\Program Files\Riot Vanguard\vgtray.exe"' 'String'
Write-Reg $run 'TrucInconnu' 'C:\Outils\truc.exe /x' 'String'
$null = Register-ScheduledTask -TaskName 'JmbTest' -Action (New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c exit') -Trigger (New-ScheduledTaskTrigger -AtLogOn) -Force
Verifie ((Get-Exe '"C:\A b\c.exe" -x') -eq 'C:\A b\c.exe' -and (Get-Exe 'C:\A b\c.exe -x') -eq 'C:\A b\c.exe') 'chemins lus'


'--- ATTAQUES SIMULÉES'
function Refuse($a, $avant, $retour, $quoi) { $r = $false; try { Assert-Action $a $avant $retour } catch { $r = $true }; Verifie $r "refusé : $quoi" }
Refuse @{ T = 'mp'; N = 'DisableRealtimeMonitoring'; V = $true } $null $false 'couper Defender'
Refuse @{ T = 'mp'; N = 'DisableRealtimeMonitoring'; V = $false } @{ Valeur = $true } $true 'recouper Defender en annulant'
Refuse @{ T = 'service'; S = 'WinDefend'; M = 'disabled' } $null $false 'couper le service Defender'
Refuse @{ T = 'service'; S = 'mpssvc'; M = 'disabled' } $null $false 'couper le pare-feu'
Refuse @{ T = 'reg'; P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; N = 'virus'; V = 'x'; Type = 'String' } $null $false 'ajouter un virus au démarrage'
Refuse @{ T = 'reg'; P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'; N = 'DisableAntiSpyware'; V = 1; Type = 'DWord' } $null $false 'couper Defender par le registre'
Refuse @{ T = 'reg'; P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; N = 'EnableLUA'; V = 0; Type = 'DWord' } $null $false "couper l'UAC"
Refuse @{ T = 'appx'; Lieu = 'C:\Users\Public\virus' } @{} $true "installer une fausse appli en annulant"
$ctl = 'HKLM:\SYSTEM\CurrentControlSet\Control'
Refuse @{ T = 'reg'; P = $ctl; N = 'SvcHostSplitThresholdInKB'; V = 'x'; Type = 'String' } $null $false 'seuil de services invalide'
Refuse @{ T = 'reg'; P = $ctl; N = 'BootDriverFlags'; V = 1; Type = 'DWord' } $null $false 'autre valeur système à côté du seuil'
Refuse @{ T = 'reg'; P = "$ctl\DeviceGuard"; N = 'EnableVirtualizationBasedSecurity'; V = 0; Type = 'DWord' } $null $false 'couper la sécurité par virtualisation'
Assert-Action @{ T = 'reg'; P = $ctl; N = 'SvcHostSplitThresholdInKB'; V = 33554432; Type = 'DWord' } $null $false; 'ok : seuil de services valide accepté'
Refuse @{ T = 'commande'; V = 'calc' } $null $false 'action inventée'
# Dossier piégé dans Temp : le nettoyage ne doit pas suivre le lien.
$net = [Management.Automation.Language.Parser]::ParseFile("$racine\Nettoyage.ps1", [ref]$null, [ref]$null)
. ([scriptblock]::Create($net.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Clear-Place' }, $true).Extent.Text))
$t = Join-Path $env:TEMP "jmbtest$PID"; $null = New-Item "$t\zone\vrai", "$t\precieux" -ItemType Directory -Force
Set-Content "$t\precieux\photo.txt" 'x'; Set-Content "$t\zone\vrai\dechet.txt" 'x'; $null = New-Item "$t\zone\piege" -ItemType Junction -Value "$t\precieux"
Start-Sleep 1; $total = 0; $null = Clear-Place 'test' @("$t\zone\*")
Verifie ((Test-Path "$t\precieux\photo.txt") -and -not (Test-Path "$t\zone\vrai\dechet.txt")) 'lien piégé non suivi, vrai déchet supprimé'
cmd /c rmdir "$t\zone\piege"; Remove-Item $t -Recurse -Force

'--- ANALYSE'; Lance Scan
Verifie ($code -eq 0 -and $sortie -cnotmatch 'partie sautée|ERREUR') 'analyse sans erreur'
$scan = Import-Clixml "$d\scan.xml"; $items = @($scan.Items)
$items | ForEach-Object { "[$($_.Niveau)$(if ($_.Coche) { ' X' })] $($_.Groupe) | $($_.Texte) | $($_.Detail)" }
Verifie (($items | Where-Object Texte -eq 'Steam [test] *').Niveau -eq 'vert') 'Steam proposé en vert'
Verifie (-not ($items | Where-Object Texte -like '*Vanguard*') -and $sortie -match 'Riot Vanguard : anti-cheat') 'anti-cheat gardé'
Verifie (($items | Where-Object Texte -eq 'TrucInconnu').Niveau -eq 'orange' -and -not ($items | Where-Object Texte -eq 'TrucInconnu').Coche) 'inconnu en orange, pas coché'
Verifie (($items | Where-Object Texte -eq 'JmbTest').Niveau -eq 'orange') 'tâche trouvée'
$sv = $items | Where-Object Id -eq 'svchost'
Verifie ($sv.Niveau -eq 'orange' -and -not $sv.Coche -and $sv.Actions[0].V -gt 3670016) 'regroupement des services proposé, pas coché'
Verifie (-not ($items | Where-Object { $_.Actions | Where-Object { $_.T -eq 'service' -and $_.S -match '^(WinDefend|mpssvc|wuauserv|BITS|Audiosrv|Dhcp|Dnscache|EventLog|RpcSs)$' } })) 'services vitaux jamais proposés'

# Tout sauf : applis à désinstaller, et services tiers de la machine de test (ils la font tourner).
$choix = @($items | Where-Object { $_.Cat -ne 'appli' -and -not ($_.Cat -eq 'service' -and $_.Niveau -eq 'orange') })
$actions = @($choix | ForEach-Object { $_.Actions })
$avant = @($actions | ForEach-Object { Etat $_ })
$choix | Export-Clixml "$d\choix.xml" -Depth 6 -Encoding UTF8
'--- APPLIQUER'; Lance Appliquer
Verifie ($code -eq 0 -and $sortie -match '=== Turbo : (\d+)') "appliqué ($($choix.Count) choisis)"
$rates = @([regex]::Matches($sortie, '(?m)^  Pas pu : (.+?) \(') | ForEach-Object { $_.Groups[1].Value })
foreach ($c in $choix | Where-Object { $_.Texte -notin $rates }) { foreach ($a in $c.Actions) {
    if ($a.T -eq 'reg') { Verifie ((Etat $a) -eq "True|$($a.Type)|$($a.V)") "réglé : $($c.Texte) / $($a.N)" }
    if ($a.T -eq 'service') { Verifie ((Etat $a) -eq $a.M) "réglé : $($c.Texte)" }
    if ($a.T -eq 'tache') { Verifie ((Etat $a) -eq 'False') "réglé : $($c.Texte)" }
} }
Verifie (-not ($rates | Where-Object { $_ -match 'Steam|Truc|JmbTest|Pubs|Widgets' })) 'les réglages principaux passent'
'--- DEUXIÈME ANALYSE'; Lance Scan
$items2 = @((Import-Clixml "$d\scan.xml").Items)
Verifie (-not ($items2 | Where-Object Texte -in 'Steam [test] *', 'JmbTest', 'TrucInconnu')) 'plus proposé une fois coupé'
Verifie ($sortie -match 'Avant le Turbo') 'avant / après affiché'
'--- MESURE'; Lance Mesure
$mes = Import-Clixml "$d\mesure.xml"
Verifie ($code -eq 0 -and $mes.Avant.Ram -gt 0 -and $mes.Mesure.Processus -gt 0) 'mesure avant / après lisible'
'--- ANNULER'; Lance Annuler
Verifie ($code -eq 0) 'annulation sans erreur'
for ($i = 0; $i -lt $actions.Count; $i++) {
    $a = $actions[$i]; if ($a.Sur) { continue }
    Verifie ((Etat $a) -eq $avant[$i]) "remis comme avant : $($a.T) $($a.N)$($a.S) [$($avant[$i])]"
}
Verifie (-not (Test-Path "$d\etat.xml")) 'plus rien à annuler'
foreach ($n in 'Steam [test] *', 'Riot Vanguard', 'TrucInconnu') { Remove-Reg $run $n }
Unregister-ScheduledTask -TaskName 'JmbTest' -Confirm:$false
"=== TOUT EST OK : $($items.Count) éléments trouvés, $($choix.Count) appliqués puis remis ==="
