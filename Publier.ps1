# Publie une nouvelle version de Jmb Optimizer : tes potes verront le bouton « Mise à jour » en ouvrant l'appli.
# Exemple : clic droit > Exécuter avec PowerShell, ou  .\Publier.ps1 1.1.0 "Nouveau test DNS"
param([Parameter(Mandatory)][version]$Version, [string]$Notes = 'Améliorations et corrections.')
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$avant = [version]"$(Get-Content version.txt)".Trim()
if ($Version -le $avant) { throw "La version doit être plus grande que $avant." }
Set-Content version.txt "$Version" -Encoding Ascii
# Zip fait AVANT le commit : s'il échoue (fichier bloqué...), rien n'est envoyé et tu peux relancer.
$zip = Join-Path $env:TEMP 'JmbOptimizer.zip'
Remove-Item $zip -ErrorAction SilentlyContinue
try {
    # L'exe (icône + demande administrateur) est refait à chaque publication à partir de Lanceur.cs, avec le compilateur de Windows.
    & "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" -nologo -target:winexe -codepage:65001 -optimize '-out:Jmb Optimizer.exe' -win32icon:icone.ico -win32manifest:Lanceur.manifest -r:System.Windows.Forms.dll Lanceur.cs
    if ($LASTEXITCODE) { throw 'compilation de Lanceur.cs' }
    Compress-Archive -Path Interface.ps1, Nettoyage.ps1, 'Jmb Optimizer.exe', 'Jmb Optimizer.bat', icone.ico, version.txt, README.md -DestinationPath $zip -Force -ErrorAction Stop
}
catch { Set-Content version.txt "$avant" -Encoding Ascii; throw "Zip impossible ($($_.Exception.Message)). Ferme Jmb Optimizer et relance." }
git add -A; git commit -m "v$Version : $Notes"; git push
if ($LASTEXITCODE) { throw 'git push a échoué' }
gh release create "v$Version" $zip --title "Jmb Optimizer $Version" --notes $Notes
"Publié. Lien pour tes potes : https://github.com/Triplex78654/jmb-optimizer/releases/latest/download/JmbOptimizer.zip"
