# Test de Get-Logiciels (lecture du tableau de « winget upgrade ») sur une vraie sortie de winget, sans rien installer.
# Lancer : powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Logiciels.ps1   (affiche OK, sinon s'arrête sur l'erreur)
$ErrorActionPreference = 'Stop'
$racine = Split-Path $PSScriptRoot
# On prend la fonction telle qu'elle est dans Nettoyage.ps1, sans exécuter le script (il demanderait l'administrateur).
$ast = [Management.Automation.Language.Parser]::ParseFile("$racine\Nettoyage.ps1", [ref]$null, [ref]$null)
$f = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-Logiciels' }, $true)
. ([scriptblock]::Create($f.Extent.Text))
$sortie = Get-Content "$PSScriptRoot\winget-upgrade.txt" -Encoding UTF8
function faux-winget { $sortie }; $winget = 'faux-winget'  # remplace winget.exe pendant le test

$l = @(Get-Logiciels)
function Verifie($ok, $quoi) { if (-not $ok) { throw "ÉCHEC : $quoi" } }
Verifie ($l.Count -eq 28) "28 logiciels attendus, $($l.Count) lus"
$t = $l | Where-Object Id -eq 'Telegram.TelegramDesktop'
Verifie ($t.Nom -eq 'Telegram Desktop' -and $t.Version -eq '7.5.1' -and $t.Dispo -eq '7.5.2' -and -not $t.Inconnu) 'Telegram mal lu'
Verifie (($l | Where-Object Id -eq 'Roblox.Roblox').Inconnu) 'Roblox doit être à version inconnue'
Verifie (($l | Where-Object Id -eq 'Microsoft.VCRedist.2010.x64').Nom -eq 'Microsoft Visual C++ 2010  x64 Redistributable - 10.0.40219') 'nom avec espaces coupé'
Verifie (-not ($l | Where-Object { $_.Id -notmatch '^[\w.+-]+$' })) 'ID invalide accepté'
Verifie (-not $script:illisible) 'tableau normal signalé illisible'
$sortie = 'Aucun package installé ne correspond aux critères.'; Verifie (-not (Get-Logiciels) -and -not $script:illisible) 'tout à jour signalé illisible'
$sortie = 'Une erreur inattendue s''est produite : 0x8a15000f'; Verifie (-not (Get-Logiciels) -and $script:illisible) 'erreur de winget passée sous silence'
$sortie = 'Nom Id', '------------------------------', 'a b'; Verifie (-not (Get-Logiciels) -and $script:illisible) 'nouvelle présentation passée sous silence'
"OK : $($l.Count) logiciels lus correctement."
