# Installe Jmb Optimizer dans Program Files. L'appli tourne en administrateur : si un autre programme pouvait modifier ses fichiers
# (dossier Documents, Téléchargements...), il obtiendrait ces droits. Chargé par Interface.ps1.
$nomsAppli = 'Interface.ps1', 'Installer.ps1', 'Nettoyage.ps1', 'Turbo.ps1', 'Jmb Optimizer.bat', 'icone.ico', 'version.txt', 'README.md', 'polices'
$cleAppli = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\JmbOptimizer'
function Get-DossierProtege { Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'Jmb Optimizer' }  # pas $env:ProgramFiles : une variable se modifie
function Get-VersionDe([string]$d) { try { [version]"$(Get-Content -LiteralPath "$d\version.txt" -ErrorAction Stop | Select-Object -First 1)".Trim() } catch { [version]'0.0' } }
function Get-Raccourcis { foreach ($x in 'CommonDesktopDirectory', 'CommonPrograms') { Join-Path ([Environment]::GetFolderPath($x)) 'Jmb Optimizer.lnk' } }

# Copie seulement les fichiers qui changent : les polices ouvertes par l'appli sont verrouillées (nouvelle police = nouveau nom de fichier).
function Copy-Nouveau([string]$de, [string]$vers) {
    $de = (Get-Item -LiteralPath $de).FullName
    foreach ($f in Get-ChildItem -LiteralPath $de -Recurse -File) {
        $cible = Join-Path $vers $f.FullName.Substring($de.Length).TrimStart('\')
        if ((Test-Path -LiteralPath $cible) -and (Get-FileHash -LiteralPath $cible).Hash -eq (Get-FileHash -LiteralPath $f.FullName).Hash) { continue }
        $null = New-Item (Split-Path $cible) -ItemType Directory -Force
        Copy-Item -LiteralPath $f.FullName $cible -Force -ErrorAction Stop
    }
}
function Register-Appli {
    $d = Get-DossierProtege; $cmd = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$d\Interface.ps1`""
    $ps = "$([Environment]::SystemDirectory)\WindowsPowerShell\v1.0\powershell.exe"
    $sh = New-Object -ComObject WScript.Shell
    foreach ($l in Get-Raccourcis) {
        $r = $sh.CreateShortcut($l); $r.TargetPath = $ps; $r.Arguments = $cmd; $r.WorkingDirectory = $d; $r.IconLocation = "$d\icone.ico"; $r.WindowStyle = 7
        $r.Description = 'Vérifie et accélère ton PC'; $r.Save()
        $o = [IO.File]::ReadAllBytes($l); $o[0x15] = $o[0x15] -bor 0x20; [IO.File]::WriteAllBytes($l, $o)  # « Exécuter en tant qu'administrateur » : l'appli s'ouvre plus vite
    }
    $null = New-Item $cleAppli -Force
    $v = @{ DisplayName = 'Jmb Optimizer'; DisplayVersion = "$(Get-VersionDe $d)"; Publisher = 'Triplex78654'; DisplayIcon = "$d\icone.ico"; InstallLocation = $d; UninstallString = "`"$ps`" $cmd -Desinstaller"; URLInfoAbout = 'https://github.com/Triplex78654/jmb-optimizer' }
    foreach ($k in $v.Keys) { Set-ItemProperty $cleAppli $k $v[$k] }
    foreach ($k in 'NoModify', 'NoRepair') { Set-ItemProperty $cleAppli $k 1 -Type DWord }
}
function Install-Appli([string]$de) {
    $vers = Get-DossierProtege
    foreach ($n in $nomsAppli) {
        $src = Join-Path $de $n
        if (Test-Path -LiteralPath $src -PathType Container) { Copy-Nouveau $src (Join-Path $vers $n) }
        elseif (Test-Path -LiteralPath $src) { $null = New-Item $vers -ItemType Directory -Force; Copy-Item -LiteralPath $src $vers -Force -ErrorAction Stop }
        else { throw "fichier manquant : $n" }
    }
    # « Annuler le Turbo », sauvegardes et journal de l'ancien dossier : repris une seule fois.
    foreach ($n in 'Turbo', 'Sauvegardes', 'journal.txt') { if ((Test-Path -LiteralPath "$de\$n") -and -not (Test-Path -LiteralPath "$vers\$n")) { Copy-Item -LiteralPath "$de\$n" $vers -Recurse -Force } }
    Get-ChildItem -LiteralPath $vers -Recurse -File | Unblock-File
    # Nettoyage automatique (tâche planifiée) qui visait l'ancien dossier : il suit.
    foreach ($t in Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { "$($_.Actions.Arguments)".IndexOf("$de\Nettoyage.ps1", [StringComparison]::OrdinalIgnoreCase) -ge 0 }) {
        try { foreach ($a in $t.Actions) { $a.Arguments = $a.Arguments -replace [regex]::Escape("$de\Nettoyage.ps1"), "$vers\Nettoyage.ps1".Replace('$', '$$') }; $null = Set-ScheduledTask -InputObject $t -ErrorAction Stop } catch {}
    }
    Register-Appli
}
# -Oui : sans question (tests).
function Uninstall-Appli([switch]$Oui) {
    Add-Type -AssemblyName PresentationFramework
    $d = Get-DossierProtege; $q = { param($t, $b) [Windows.MessageBox]::Show($t, 'Jmb Optimizer', $b, 'Question') }
    if (-not $Oui -and (& $q 'Désinstaller Jmb Optimizer ?' 'YesNo') -ne 'Yes') { return }
    if (Test-Path "$d\Turbo\etat.xml") {
        $r = if ($Oui) { 'Yes' } else { & $q "Remettre aussi les réglages d'avant le Turbo ?`n`nSi tu réponds Non, ils restent comme maintenant et ne pourront plus être annulés." 'YesNoCancel' }
        if ($r -eq 'Cancel') { return }
        if ($r -eq 'Yes') { $null = & "$([Environment]::SystemDirectory)\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$d\Turbo.ps1" -Mode Annuler }
    }
    if (Test-Path "$d\Sauvegardes") { Copy-Item "$d\Sauvegardes" (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Jmb Optimizer - Sauvegardes') -Recurse -Force }
    Get-Raccourcis | Where-Object { Test-Path -LiteralPath $_ } | Remove-Item -Force
    Remove-Item $cleAppli -Recurse -Force -ErrorAction SilentlyContinue
    # Le dossier part juste après la fermeture : un script ne peut pas effacer celui où il tourne.
    Start-Process "$([Environment]::SystemDirectory)\cmd.exe" -WindowStyle Hidden -WorkingDirectory ([Environment]::SystemDirectory) -ArgumentList "/c ping -n 4 127.0.0.1 >nul & rmdir /s /q `"$d`""
    if (-not $Oui) { [void][Windows.MessageBox]::Show('Jmb Optimizer est désinstallé.', 'Jmb Optimizer') }
}
