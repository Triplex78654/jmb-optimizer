# Tests sans risque (rien n'est changé sur le PC) : syntaxe, encodage, lecture de winget, détection du matériel.
# Lancer : powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Base.ps1
$ErrorActionPreference = 'Stop'; [Console]::OutputEncoding = [Text.Encoding]::UTF8
$racine = Split-Path $PSScriptRoot
function Verifie($ok, $quoi) { if (-not $ok) { throw "ÉCHEC : $quoi" }; "ok : $quoi" }
foreach ($f in Get-ChildItem $racine -Filter *.ps1) {
    $err = $null; $null = [Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$err)
    Verifie (-not $err) "syntaxe de $($f.Name) $($err | Select-Object -First 3 | ForEach-Object { "[ligne $($_.Extent.StartLineNumber) : $($_.Message)]" })"
    $o = [IO.File]::ReadAllBytes($f.FullName); Verifie ($o[0] -eq 0xEF -and $o[1] -eq 0xBB -and $o[2] -eq 0xBF) "$($f.Name) en UTF-8 avec BOM"
}
Verifie ((Get-Content "$racine\Interface.ps1" -Raw) -notmatch 'JMB_TEST|parcours\.ps1') 'aucun crochet de test dans la version livrée'
. "$racine\Installer.ps1"
foreach ($n in $nomsAppli) { Verifie (Test-Path "$racine\$n") "fichier livré présent : $n" }

& "$PSScriptRoot\Test-Logiciels.ps1"

$c = @(& "$PSScriptRoot\faux-pc.ps1"); $c | ForEach-Object { "[$($_.Id) > $($_.Action)] $($_.Titre) | $($_.Quoi)"; $_.Etapes | ForEach-Object { "    - $_" } }
Verifie ("$($c.Id)" -eq 'ram ecran144 plein barrette') 'conseils trouvés, le plus utile d''abord'
Verifie ($c[0].Quoi -like '2133 au lieu de 3600*' -and $c[0].Etapes[0] -like '*clé de récupération*' -and "$($c[0].Etapes)" -match 'DOCP') 'conseil RAM complet (vitesse, BitLocker, nom du réglage ASUS)'
. ([scriptblock]::Create(([Management.Automation.Language.Parser]::ParseFile("$racine\Turbo.ps1", [ref]$null, [ref]$null)).Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Get-VitesseVendue' }, $true).Extent.Text))
$refs = [ordered]@{ 'F4-3600C16D-16GVKC' = 3600; 'F5-6000J3038F16G' = 0; 'CMK16GX4M2B3200C16' = 3200; 'CMK32GX5M2B5600C36' = 5600; 'KF436C17BB/8' = 3600; 'KF560C36BBEK2-32' = 6000; 'BL8G32C16U4B.8FE' = 3200
    'CP16G4DFRA32A' = 3200; 'CT16G4DFRA32A.C16FN' = 0; 'TEAMGROUP-UD4-3200' = 3200; 'M378A1K43CB2-CTD' = 0; '' = 0; '9905678-012.A00G' = 0 }
foreach ($r in $refs.Keys) { $v = Get-VitesseVendue $r; Verifie ($v -eq $refs[$r]) "RAM « $r » : $v MT/s" }
# winget change de dossier pendant les mises à jour : on réessaie au lieu de tout rater
. ([scriptblock]::Create(([Management.Automation.Language.Parser]::ParseFile("$racine\Nettoyage.ps1", [ref]$null, [ref]$null)).Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq 'Start-Winget' }, $true).Extent.Text))
$script:fois = 0; function Start-Sleep { }; function Get-Winget { $script:fois++; if ($script:fois -lt 3) { 'C:\absent\winget.exe' } elseif ($script:fois -eq 3) { $null } else { "$env:windir\System32\cmd.exe" } }
$p = Start-Winget '/c exit 7'; $null = $p.Handle; $null = $p.WaitForExit(10000)
Verifie ($script:fois -eq 4 -and $p.ExitCode -eq 7) 'winget absent un moment : relancé quand il revient'
function Get-Winget { 'C:\absent\winget.exe' }; Verifie (-not (Start-Winget 'x')) 'winget absent pour de bon : signalé, sans bloquer'
'=== BASE OK ==='
