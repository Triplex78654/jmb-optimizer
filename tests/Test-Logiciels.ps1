# Test de Get-Logiciels (lecture du tableau de « winget upgrade ») sur une vraie sortie de winget, sans rien installer.
# Lancer : powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Logiciels.ps1   (affiche OK, sinon s'arrête sur l'erreur)
$ErrorActionPreference = 'Stop'
$racine = Split-Path $PSScriptRoot
# On prend la fonction telle qu'elle est dans Nettoyage.ps1, sans exécuter le script (il demanderait l'administrateur).
$ast = [Management.Automation.Language.Parser]::ParseFile("$racine\Nettoyage.ps1", [ref]$null, [ref]$null)
$f = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-Logiciels' }, $true)
. ([scriptblock]::Create($f.Extent.Text))
$sortie = Get-Content "$PSScriptRoot\winget-upgrade.txt" -Encoding UTF8
function winget { $sortie }  # remplace winget.exe pendant le test

$l = @(Get-Logiciels)
function Verifie($ok, $quoi) { if (-not $ok) { throw "ÉCHEC : $quoi" } }
Verifie ($l.Count -eq 28) "28 logiciels attendus, $($l.Count) lus"
$t = $l | Where-Object Id -eq 'Telegram.TelegramDesktop'
Verifie ($t.Nom -eq 'Telegram Desktop' -and $t.Version -eq '7.5.1' -and $t.Dispo -eq '7.5.2' -and -not $t.Inconnu) 'Telegram mal lu'
Verifie (($l | Where-Object Id -eq 'Roblox.Roblox').Inconnu) 'Roblox doit être à version inconnue'
Verifie (($l | Where-Object Id -eq 'Microsoft.VCRedist.2010.x64').Nom -eq 'Microsoft Visual C++ 2010  x64 Redistributable - 10.0.40219') 'nom avec espaces coupé'
Verifie (-not ($l | Where-Object { $_.Id -notmatch '^[\w.+-]+$' })) 'ID invalide accepté'
"OK : $($l.Count) logiciels lus correctement."
