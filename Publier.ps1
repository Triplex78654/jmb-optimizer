# Publie une nouvelle version de Jmb Optimizer : tes potes verront le bouton « Mise à jour » en ouvrant l'appli.
# Exemple : clic droit > Exécuter avec PowerShell, ou  .\Publier.ps1 1.1.0 "Nouveau test DNS"
param([Parameter(Mandatory)][version]$Version, [string]$Notes = 'Améliorations et corrections.')
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$avant = [version]"$(Get-Content version.txt)".Trim()
if ($Version -le $avant) { throw "La version doit être plus grande que $avant." }
Set-Content version.txt "$Version" -Encoding Ascii
git add -A; git commit -m "v$Version : $($Notes.Split("`n")[0])" -m $Notes; git tag "v$Version"; git push origin HEAD "v$Version"
if ($LASTEXITCODE) { throw 'git push a échoué' }
"Envoyé. GitHub teste sur trois vrais Windows, puis publie (environ 20 minutes) : https://github.com/Triplex78654/jmb-optimizer/actions"
"Lien pour tes potes : https://github.com/Triplex78654/jmb-optimizer/releases/latest/download/JmbOptimizer.zip"
