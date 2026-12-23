# Nettoyage du PC : seulement ce qui est sûr. Pas de « nettoyeur de registre » ni de « booster de RAM » (inutiles ou risqués), pas de caches de shaders (sinon les jeux resaccadent).
# -Simulation : montre ce qui serait libéré sans rien supprimer.  -Cookies : vide aussi les cookies (déconnecte des sites).
# -Choix temp,navig,... : ne fait que les parties cochées dans Interface.ps1 (sans -Choix : tout sauf cookies, comme le dimanche).
# -Fenetre : lancé par Interface.ps1, qui affiche la sortie ; aucune question posée (DNS : « dnsauto » coché = passer sur le plus rapide).
# -Selection : mises à jour cochées dans l'appli (ID Windows Update ou ID winget) ; rien n'est installé sans elle.
param([switch]$Simulation, [switch]$Cookies, [switch]$Auto, [string]$Choix, [switch]$Fenetre, [string]$Selection)
# Seulement les modules et les chemins réservés à l'administrateur : un module ou un programme piégé posé dans le dossier de l'utilisateur serait sinon lancé en administrateur.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
$env:PSModulePath = "$([Environment]::SystemDirectory)\WindowsPowerShell\v1.0\Modules;$([Environment]::GetFolderPath('ProgramFiles'))\WindowsPowerShell\Modules"
if ($Fenetre) { [Console]::OutputEncoding = [Text.Encoding]::UTF8 }  # sinon les accents arrivent cassés dans la fenêtre

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $a = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""; if ($Simulation) { $a += ' -Simulation' }; if ($Cookies) { $a += ' -Cookies' }; if ($Auto) { $a += ' -Auto' }; if ($Choix) { $a += " -Choix $Choix" }
    Start-Process powershell -ArgumentList $a -Verb RunAs; exit
}

$journal = "$PSScriptRoot\journal.txt"
if ((Get-Item $journal -ErrorAction SilentlyContinue).Length -gt 1MB) { $fin = Get-Content $journal -Tail 5000 -Encoding UTF8; Set-Content $journal $fin -Encoding UTF8 }  # garde seulement la fin
Start-Transcript $journal -Append | Out-Null  # garde une trace de chaque passage, même invisible (dimanche)
$alertes = @()
$bons = $rates = 0  # mises à jour installées / ratées, donné à l'appli à la fin
# « Arrêter » dans l'appli pose ce fichier : on finit ce qui est en cours, puis on s'arrête proprement.
function Stop-Demande { $Fenetre -and (Test-Path -LiteralPath "$PSScriptRoot\arret.flag") }
function Veut([string]$id) { (-not $Choix -or ($Choix -split ',') -contains $id) -and -not (Stop-Demande) }
function Avance([string]$id, [double]$pct, [string]$texte, [string]$quoi) { if ($Fenetre) { "@@pas|$id|$([int]$pct)|$texte|$quoi" } }  # avancement à l'intérieur d'une étape
function Fait([string]$id) { if ($Fenetre) { "@@$id" } }  # repère lu par Interface.ps1 pour le pourcentage
function Debut([string]$id) { "[{0:HH:mm:ss}] début $id" -f (Get-Date) }  # dans le journal : montre l'étape qui bloque
function Taille($o) { if (-not $o) { 'taille inconnue' } elseif ($o -ge 1GB) { '{0:N1} Go' -f ($o / 1GB) } else { '{0:N0} Mo' -f [math]::Max(1, $o / 1MB) } }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# winget par son dossier officiel (Program Files) : l'alias du PATH est dans un dossier que n'importe quel programme peut modifier.
function Get-Winget {
    $w = Get-AppxPackage Microsoft.DesktopAppInstaller -ErrorAction SilentlyContinue | Sort-Object { [version]$_.Version } | Select-Object -Last 1 | ForEach-Object { Join-Path $_.InstallLocation 'winget.exe' }
    if ($w -and (Test-Path -LiteralPath $w)) { $w }
}
# Lance winget caché. Le Store peut le mettre à jour en plein milieu : son dossier change, donc on le cherche à chaque fois et on lui laisse une minute pour revenir.
function Start-Winget([string]$arg) {
    foreach ($essai in 1..12) {
        try { return Start-Process (Get-Winget) -ArgumentList $arg -WindowStyle Hidden -PassThru -ErrorAction Stop } catch { if ($essai -lt 12) { Start-Sleep 5 } }
    }
}
# Logiciels à mettre à jour, lus dans le tableau de « winget upgrade » (colonnes repérées sur l'en-tête, quelle que soit la langue).
function Get-Logiciels {
    # --include-unknown : aussi les programmes installés sans numéro de version (Battle.net, Roblox...), signalés à part.
    $o = @(& $winget upgrade --include-unknown --accept-source-agreements --disable-interactivity | ForEach-Object { ("$_" -split "`r")[-1] })
    $script:illisible = $false
    $i = 0; while ($i -lt $o.Count -and $o[$i] -notmatch '^-{20,}') { $i++ }
    # Pas de tableau : tout est à jour, sauf si winget donne un code d'erreur ou beaucoup de lignes (présentation changée ?). On le dit au lieu d'annoncer « à jour ».
    if ($i -ge $o.Count -or $i -eq 0) { $script:illisible = "$o" -match '0x8[0-9a-fA-F]{7}' -or @($o | Where-Object { $_.Trim() }).Count -gt 8; return }
    $col = @([regex]::Matches($o[$i - 1], '\S+') | ForEach-Object Index)  # Nom, Id, Version, Disponible, Source
    if ($col.Count -lt 4) { $script:illisible = $true; return }
    $lus = 0
    foreach ($l in $o[($i + 1)..($o.Count - 1)]) {
        if ($l.Length -le $col[3]) { break }  # fin du tableau
        $c = for ($k = 0; $k -lt 4; $k++) { $fin = if ($k + 1 -lt $col.Count) { [math]::Min($col[$k + 1], $l.Length) } else { $l.Length }; $l.Substring($col[$k], $fin - $col[$k]).Trim() }
        # winget lui-même (AppInstaller) : pas proposé, il s'arrête net en se mettant à jour, et le Microsoft Store s'en occupe tout seul.
        if ($c[1] -match '^[\w.+-]+$' -and $c[3]) { $lus++; if ($c[1] -eq 'Microsoft.AppInstaller') { continue }; [pscustomobject]@{ Nom = $c[0]; Id = $c[1]; Version = $c[2]; Dispo = $c[3]; Inconnu = $c[2] -notmatch '^\d' } }  # ID tronqué (…) : ignoré ; « Unknown » = version inconnue
    }
    if (-not $lus) { $script:illisible = $true }
}
# Poids du téléchargement : adresse de l'installeur (ligne avant le SHA256 dans « winget show »), puis taille demandée au serveur.
# 3 à la fois (winget supporte mal plus) ; un « winget show » bloqué plus de 60 s est arrêté : taille inconnue.
function Get-Taille([string[]]$ids) {
    $pool = [runspacefactory]::CreateRunspacePool(1, 3); $pool.Open()
    $taches = foreach ($id in $ids) {
        $ps = [powershell]::Create().AddScript({
            param($id, $winget)
            $psi = New-Object Diagnostics.ProcessStartInfo $winget, "show --id $id --exact --accept-source-agreements --disable-interactivity"
            $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
            try { $p = [Diagnostics.Process]::Start($psi) } catch { return 0 }
            $lu = $p.StandardOutput.ReadToEndAsync()
            if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch {}; return 0 }  # délai dépassé
            $o = @($lu.Result -split "`r?`n" | ForEach-Object { ($_ -split "`r")[-1] })
            for ($k = 1; $k -lt $o.Count; $k++) {
                if ($o[$k] -match ':\s*[0-9a-fA-F]{64}\s*$' -and $o[$k - 1] -match '(https?://\S+)') {
                    try { return [long](Invoke-WebRequest $Matches[1] -Method Head -UseBasicParsing -TimeoutSec 10).Headers['Content-Length'] } catch { return 0 }
                }
            }
            0
        }).AddArgument($id).AddArgument($winget)
        $ps.RunspacePool = $pool
        @{ Id = $id; Ps = $ps; H = $ps.BeginInvoke() }
    }
    $r = @{}
    foreach ($t in $taches) { try { $r[$t.Id] = @($t.Ps.EndInvoke($t.H))[-1] } catch {}; $t.Ps.Dispose() }
    $pool.Close(); $r
}
$L = $env:LOCALAPPDATA; $R = $env:APPDATA
$total = 0
function Clear-Place([string]$label, [string[]]$paths, [int]$olderDays = 0) {
    $limit = (Get-Date).AddDays(-$olderDays); $bytes = 0
    foreach ($p in $paths) {
        foreach ($dir in (Get-Item $p -Force -ErrorAction SilentlyContinue)) {
            if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }  # lien vers un autre dossier : jamais suivi, sinon on viderait ce dossier-là
            $files = Get-ChildItem $dir.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $limit }
            foreach ($f in $files) {
                if ($Simulation) { $bytes += $f.Length; continue }
                try { $len = $f.Length; Remove-Item $f.FullName -Force -ErrorAction Stop; $bytes += $len } catch {}  # fichier ouvert : on le laisse
            }
        }
    }
    $script:total += $bytes
    "{0,-34} {1,8:N0} Mo" -f $label, ($bytes / 1MB)
}

# Navigateurs Chromium (Chrome, Edge, Brave, Opera, Opera GX) : caches seulement, tous profils.
$chromium = @("$L\Google\Chrome\User Data", "$L\Microsoft\Edge\User Data", "$L\BraveSoftware\Brave-Browser\User Data")
$cache = foreach ($u in $chromium) { "$u\*\Cache", "$u\*\Code Cache", "$u\*\GPUCache", "$u\*\Service Worker\CacheStorage" }
$cache += "$L\Opera Software\*\Cache", "$R\Opera Software\*\Code Cache", "$R\Opera Software\*\GPUCache", "$L\Mozilla\Firefox\Profiles\*\cache2", "$R\discord\Cache", "$R\discord\Code Cache"

"=== Nettoyage $(if ($Simulation) { '(SIMULATION, rien n''est supprimé)' }) ==="
if (Veut temp)  { Debut temp; Clear-Place 'Fichiers temporaires (utilisateur)' @("$env:TEMP\*") 1
                 Clear-Place 'Fichiers temporaires (Windows)'     @("$env:windir\Temp\*") 1; Fait temp }
if (Veut navig) { Debut navig; Clear-Place 'Caches des navigateurs/Discord'     $cache; Fait navig }
if (Veut crash) { Debut crash; Clear-Place 'Rapports de plantage'               @("$L\CrashDumps", "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$env:windir\Minidump", "$env:windir\LiveKernelReports\*.dmp"); Fait crash }
if (Veut minia) { Debut minia; Clear-Place 'Miniatures de l''explorateur'       @("$L\Microsoft\Windows\Explorer\thumbcache_*.db"); Fait minia }
if (Veut logs)  { Debut logs; Clear-Place 'Journaux Windows (CBS, logs)'       @("$env:windir\Logs\CBS\*.log", "$env:windir\Logs\DISM\*.log") 7; Fait logs }
if (Veut amd)   { Debut amd; Clear-Place "Restes d'installation AMD (C:\AMD)" @("C:\AMD"); Fait amd }
if ($Cookies -or ($Choix -split ',') -contains 'cookies') {
    Debut cookies
    $ck = foreach ($u in $chromium) { "$u\*\Network\Cookies" }; $ck += "$R\Opera Software\*\Network\Cookies", "$L\Mozilla\Firefox\Profiles\*\cookies.sqlite"
    Clear-Place 'Cookies (déconnexion des sites)' $ck; Fait cookies
}

if (-not $Simulation) {
    if (Veut wu) {
        Debut wu
        # sc.exe rend la main tout de suite (Stop-Service peut attendre sans fin) ; 30 s max pour que les services s'arrêtent.
        foreach ($s in 'wuauserv', 'bits') { $null = sc.exe stop $s }
        $limite = (Get-Date).AddSeconds(30)
        while ((Get-Service wuauserv, bits -ErrorAction SilentlyContinue | Where-Object Status -ne 'Stopped') -and (Get-Date) -lt $limite) { Start-Sleep -Milliseconds 500 }
        if (Get-Service wuauserv, bits -ErrorAction SilentlyContinue | Where-Object Status -ne 'Stopped') {
            'Téléchargements Windows Update : ignoré (Windows Update ne s''arrête pas en 30 s, il travaille sans doute ; réessaie plus tard).'
        } else { Clear-Place 'Téléchargements Windows Update' @("$env:windir\SoftwareDistribution\Download\*") }
        foreach ($s in 'wuauserv', 'bits') { $null = sc.exe start $s }
        try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop; 'Cache d''optimisation de distribution  vidé' } catch {}
        Fait wu
    }
    # Seulement si cochée dans l'appli : la corbeille garde les gros fichiers et restes supprimés par l'appli (jamais le dimanche).
    if ($Choix -and (Veut corbeille)) { Debut corbeille; Clear-RecycleBin -Force -ErrorAction SilentlyContinue; 'Corbeille                          vidée'; Fait corbeille }
    if (Veut dism) { Debut dism; 'Composants Windows obsolètes (DISM), patience...'; Dism.exe /Online /Cleanup-Image /StartComponentCleanup /Quiet /NoRestart | Out-Null; Fait dism }
    # TRIM seulement sur les SSD (quelques secondes). Disques durs ignorés : une défragmentation peut durer des heures, Windows la fait déjà seul.
    if (Veut optim) {
        Debut optim; 'Optimisation des SSD (TRIM)...'
        foreach ($v in Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' }) {
            $num = (Get-Partition -DriveLetter $v.DriveLetter -ErrorAction SilentlyContinue | Select-Object -First 1).DiskNumber
            $type = (Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object DeviceId -eq "$num").MediaType
            if ($null -ne $num -and $type -eq 'SSD') { Optimize-Volume -DriveLetter $v.DriveLetter -ReTrim -ErrorAction SilentlyContinue; "  $($v.DriveLetter): TRIM fait" }
            else { "  $($v.DriveLetter): ignoré (pas un SSD)" }
        }
        Fait optim
    }
    if (Veut antivirus) {
        Debut antivirus
        # Avec un autre antivirus (Avast, Norton...), Defender est coupé : ne pas annoncer « aucune menace » sans avoir analysé.
        $st = Get-MpComputerStatus -ErrorAction SilentlyContinue
        if (-not $st.AntivirusEnabled -or $st.AMRunningMode -notin @($null, 'Normal')) {
            $av = (Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | Where-Object displayName -notmatch 'Defender').displayName -join ', '
            "Antivirus : Defender n'est pas l'antivirus actif$(if ($av) { " ($av protège le PC)" }), lance une analyse depuis ton antivirus."
        } else {
            'Analyse rapide antivirus (Defender)...'
            try {
                Start-MpScan -ScanType QuickScan -ErrorAction Stop
                $t = Get-MpThreatDetection | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddMinutes(-30) }
                if ($t) { $alertes += "$(@($t).Count) menace(s) trouvée(s) : voir Sécurité Windows"; "ATTENTION : $(@($t).Count) menace(s) trouvée(s), voir Sécurité Windows > Historique de protection" } else { 'Aucune menace trouvée.' }
            } catch { "Antivirus : analyse impossible ($($_.Exception.Message))."; $alertes += 'Analyse antivirus impossible : lance-la depuis Sécurité Windows' }
        }
        Fait antivirus
    }
    if (($Choix -split ',') -contains 'sfc') {  # jamais le dimanche : trop long
        Debut sfc; 'Réparation des fichiers Windows (sfc), 5 à 15 minutes...'; sfc.exe /scannow | Out-Null
        "Réparation terminée (détails : $env:windir\Logs\CBS\CBS.log)."; Fait sfc
    }
}

# Santé : disques, place libre, redémarrage en attente. Ne change rien.
if (Veut sante) {
    Debut sante; "`nSanté du PC :"
    foreach ($d in Get-PhysicalDisk | Where-Object BusType -ne 'USB') {
        $usure = ($d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue).Wear
        $ok = $d.HealthStatus -eq 'Healthy'
        "  Disque {0} : {1}{2}" -f $d.FriendlyName, $(if ($ok) { 'en bonne santé' } else { "PROBLÈME ($($d.HealthStatus)), sauvegarde tes fichiers" }), $(if ($usure) { ", usure $usure %" })
        if (-not $ok) { $alertes += "Disque $($d.FriendlyName) en mauvaise santé : sauvegarde tes fichiers" }
        elseif ($usure -ge 90) { $alertes += "Disque $($d.FriendlyName) usé à $usure % : prévois de le remplacer" }
    }
    $c = Get-Volume ($env:SystemDrive.TrimEnd(':'))
    $pct = 100 * $c.SizeRemaining / $c.Size
    "  Disque {0} : {1:N0} Go libres ({2:N0} %){3}" -f $env:SystemDrive, ($c.SizeRemaining / 1GB), $pct, $(if ($pct -lt 10) { ', presque plein : Windows ralentit' })
    if ($pct -lt 10) { $alertes += "Disque $env:SystemDrive presque plein ({0:N0} %)" -f $pct }
    if ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')) {
        '  Redémarrage en attente : redémarre pour finir les mises à jour.'; $alertes += 'Redémarre le PC pour finir les mises à jour'
    } else { '  Pas de redémarrage en attente.' }
    Fait sante
}

# Windows Update (Windows + pilotes) : liste avec la taille ; installe seulement ce qui a été coché dans l'appli (-Selection), jamais le dimanche.
$installer = ($Choix -split ',') -contains 'majpilotes' -and $Selection -and -not $Simulation
$sel = @($Selection -split ',' | Where-Object { $_ })
$selWu = @($sel | Where-Object { $_ -match '^[0-9a-f]{8}-[0-9a-f]{4}-' })  # ID Windows Update ; le reste = ID winget
# Attend une tâche Windows Update lancée en arrière-plan (Begin...) ; l'annule et s'arrête avec un message si elle dépasse le délai.
function Wait-Wu($tache, [datetime]$limite, [string]$quoi, [int]$minutes, [int]$total = 0) {
    $vu = ''; $stop = $false
    while (-not $tache.IsCompleted) {
        if ((Get-Date) -gt $limite) { try { $tache.RequestAbort() } catch {}; throw "Windows Update : délai dépassé ($quoi, plus de $minutes min), arrêté. Réessaie plus tard ou passe par Paramètres > Windows Update." }
        if (-not $stop -and (Stop-Demande)) { $stop = $true; try { $tache.RequestAbort() } catch {} }  # la mise à jour en cours d'installation se termine
        if ($total) {
            try {
                $p = $tache.GetProgress(); $k = [math]::Min($total, $p.CurrentUpdateIndex + 1); $t = "$quoi $k sur $total ($($p.PercentComplete) %)"
                if ($t -ne $vu) { $vu = $t; Avance pilotes $(if ($quoi -like 'T*') { $p.PercentComplete / 2 } else { 50 + $p.PercentComplete / 2 }) "Windows Update : $($t.ToLower())" }
            } catch {}
        }
        Start-Sleep -Milliseconds 500
    }
}
# PowerShell refuse $null comme rappel des Begin... : un objet vide suffit (on surveille IsCompleted nous-mêmes).
$rappel = New-Object Object
# Retour arrière avant toute mise à jour. Point refusé car un autre a moins de 24 h : pas d'erreur, il sert.
$point = $false
if ($installer -and $sel -and -not (Stop-Demande)) {
    Avance pilotes 0 'Point de restauration Windows'
    foreach ($essai in 1, 2) {
        try { Checkpoint-Computer -Description 'Jmb Optimizer : avant les mises à jour' -RestorePointType APPLICATION_INSTALL -ErrorAction Stop -WarningAction SilentlyContinue; $point = $true; break }
        catch { if ($essai -eq 1) { try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop; "Protection du système activée sur $env:SystemDrive (nécessaire pour le retour arrière)." } catch {} } }
    }
    if ($point) { 'Point de restauration prêt (retour arrière possible).' } else { 'Point de restauration impossible sur ce PC.' }
}
if ((Veut pilotes) -or ($installer -and $selWu -and -not (Stop-Demande))) {
Debut pilotes
"`nRecherche des mises à jour Windows et pilotes (Windows Update), patience..."
try {
    $wus = New-Object -ComObject Microsoft.Update.Session
    $cherche = $wus.CreateUpdateSearcher()
    $t = $cherche.BeginSearch("IsInstalled=0 and IsHidden=0", $rappel, $null)
    Wait-Wu $t (Get-Date).AddMinutes(5) 'recherche' 5
    $maj = $cherche.EndSearch($t).Updates; $t.CleanUp()
    if ($maj.Count) {
        "$($maj.Count) mise(s) à jour Windows et pilotes disponible(s) :"
        foreach ($u in $maj) {
            # Carte graphique signalée à part : Windows Update propose souvent un pilote AMD/NVIDIA plus VIEUX que celui d'Adrenalin.
            $genre = if ($u.Type -ne 2) { 'windows' } elseif ($u.DriverClass -eq 'Display') { 'gpu' } else { 'pilote' }
            "  - {0} ({1})" -f $u.Title, (Taille $u.MaxDownloadSize)
            if ($Fenetre) { "##maj|$genre|$($u.Identity.UpdateID)|$($u.Title)|$($u.MaxDownloadSize)" }
        }
        if (-not $installer) {
            $alertes += "$($maj.Count) mise(s) à jour Windows et pilotes : ouvre Jmb Optimizer > Tout mettre à jour"
        } else {
            $choisies = @(foreach ($u in $maj) { if ($u.Identity.UpdateID -in $selWu) { $u } })
            if (-not $point -and @($choisies | Where-Object Type -eq 2).Count) {  # pas de pilote sans retour arrière possible
                $rates += @($choisies | Where-Object Type -eq 2).Count; $choisies = @($choisies | Where-Object Type -ne 2); 'Pilotes NON installés : point de restauration impossible.'; $alertes += 'Pilotes non installés : point de restauration impossible'
            }
            $col = New-Object -ComObject Microsoft.Update.UpdateColl
            foreach ($u in $choisies) { if (-not $u.EulaAccepted) { $u.AcceptEula() }; $null = $col.Add($u) }
            if ($col.Count) {
                'Téléchargement et installation, patience...'
                $limite = (Get-Date).AddMinutes(60)  # téléchargement + installation
                $dl = $wus.CreateUpdateDownloader(); $dl.Updates = $col
                $t = $dl.BeginDownload($rappel, $rappel, $null); Wait-Wu $t $limite 'Téléchargement' 60 $col.Count; $null = $dl.EndDownload($t); $t.CleanUp()
                if (Stop-Demande) { throw 'Windows Update : arrêté à ta demande, rien n''a été installé.' }
                $ins = $wus.CreateUpdateInstaller(); $ins.Updates = $col
                $t = $ins.BeginInstall($rappel, $rappel, $null); Wait-Wu $t $limite 'Installation' 60 $col.Count; $r = $ins.EndInstall($t); $t.CleanUp()
                for ($k = 0; $k -lt $col.Count; $k++) { switch ($r.GetUpdateResult($k).ResultCode) { { $_ -in 2, 3 } { $bons++ } { $_ -notin 0, 2, 3, 5 } { $rates++ } }; "  {0} : {1}" -f $col.Item($k).Title, $(switch ($r.GetUpdateResult($k).ResultCode) { { $_ -in 2, 3 } { 'installé' } { $_ -in 0, 5 } { 'pas installé (arrêté)' } default { 'ÉCHEC' } }) }
                if ($r.RebootRequired) { $alertes += 'Mises à jour installées : redémarre le PC'; 'Redémarre le PC pour terminer.' }
            }
        }
    } else { 'Windows Update : tout est à jour.' }
} catch {
    if ($_.Exception.Message -like 'Windows Update : arrêté*') { $_.Exception.Message }
    elseif ($_.Exception.Message -like 'Windows Update : délai*') { $rates += $selWu.Count; $_.Exception.Message; $alertes += 'Windows Update trop long : réessaie plus tard' }
    else { $rates += $selWu.Count; "Windows Update : erreur ($($_.Exception.Message))" }
}
# Windows Update a souvent du retard sur le pilote AMD : on affiche sa date pour comparer avec AMD Adrenalin.
Get-CimInstance Win32_VideoController | Where-Object Name -match 'AMD|Radeon' | ForEach-Object {
    $vieux = if ($_.DriverDate -lt (Get-Date).AddMonths(-6)) { '  -> plus de 6 mois, vérifie dans AMD Adrenalin'; $alertes += 'Pilote AMD de plus de 6 mois : vérifie dans AMD Adrenalin' }
    "Carte graphique : {0}, pilote {1} du {2:dd/MM/yyyy}{3}" -f $_.Name, $_.DriverVersion, $_.DriverDate, $vieux
}
Fait pilotes
} elseif (($Choix -split ',') -contains 'majpilotes') { Fait pilotes }  # installation sans MAJ Windows cochée : l'étape compte quand même dans le pourcentage

# Logiciels : winget (intégré à Windows) met à jour Chrome, Discord, 7-Zip... Liste avec la taille ; installe seulement ce qui a été coché (-Selection).
if (($Choix -split ',') -contains 'logiciels') {
    Debut logiciels
    $selLogi = @($sel | Where-Object { $_ -notin $selWu })
    $winget = Get-Winget
    if (-not $winget) { "`nwinget absent : installe « Programme d'installation d'application » depuis le Microsoft Store." }
    elseif ($installer) {
        $k = 0
        foreach ($id in $selLogi) {
            if (Stop-Demande) { "`nArrêté à ta demande : $($selLogi.Count - $k) logiciel(s) pas mis à jour."; break }
            Avance logiciels (100 * $k / $selLogi.Count) "Mise à jour $($k + 1) sur $($selLogi.Count)" $id; $k++
            "`nMise à jour de $id..."
            # Fenêtre cachée à part (sa sortie ne gêne pas) ; 10 min max, sinon winget et son installeur sont arrêtés.
            $p = Start-Winget "upgrade --id $id --exact --silent --include-unknown --accept-source-agreements --accept-package-agreements --disable-interactivity"
            if (-not $p) { $rates++; "  $id : ÉCHEC (winget ne répond pas)"; continue }
            $null = $p.Handle  # sinon ExitCode reste vide avec Start-Process
            if (-not $p.WaitForExit(600000)) { $rates++; $null = & "$([Environment]::SystemDirectory)\taskkill.exe" /PID $p.Id /T /F 2>&1; "  $id : ÉCHEC (délai dépassé)"; continue }
            switch ($p.ExitCode) {
                0 { $bons++; "  $id : mis à jour" }
                -1978334967 { $bons++; "  $id : mis à jour, fini au prochain redémarrage" }  # 0x8A150109
                { $_ -in -1978335189, -1978334963 } { $bons++; "  $id : déjà à jour" }  # 0x8A15002B, 0x8A15010D
                default { $rates++; "  $id : ÉCHEC (code $_, ferme le logiciel et réessaie)" }
            }
        }
    } else {
        "`nRecherche des logiciels à mettre à jour (winget), patience..."
        $logi = @(Get-Logiciels)
        if ($logi) {
            $tailles = Get-Taille $logi.Id
            # Version inconnue : winget ne sait pas si c'est à jour, la mise à jour peut réinstaller la même version. Pas comptée dans la note.
            "$(@($logi | Where-Object { -not $_.Inconnu }).Count) logiciel(s) à mettre à jour, $(@($logi | Where-Object Inconnu).Count) à version inconnue :"
            foreach ($p in $logi | Sort-Object Inconnu) {
                "  - {0} {1} -> {2} ({3})" -f $p.Nom, $(if ($p.Inconnu) { 'version inconnue' } else { $p.Version }), $p.Dispo, (Taille $tailles[$p.Id])
                if ($Fenetre) { "##maj|$(if ($p.Inconnu) { 'inconnu' } else { 'logiciel' })|$($p.Id)|$($p.Nom) $(if ($p.Inconnu) { '?' } else { $p.Version }) → $($p.Dispo)|$($tailles[$p.Id])" }
            }
        } elseif ($script:illisible) { "Logiciels : la réponse de winget n'a pas pu être lue. Réessaie, ou passe par le Microsoft Store > Téléchargements."; if ($Fenetre) { '##illisible' } }
        else { 'Logiciels : tout est à jour.' }
    }
    Fait logiciels
}

# DNS (remplace DNS Jumper) : mesure les serveurs et propose le plus rapide. Seulement quand tu lances l'appli toi-même.
if (-not $Auto -and (Veut dns)) {
    Debut dns
    $route = Get-NetRoute -DestinationPrefix 0.0.0.0/0 | Sort-Object RouteMetric | Select-Object -First 1
    $carte = $route.InterfaceIndex
    $box = if ($route.NextHop -ne '0.0.0.0') { $route.NextHop }  # adresse de la box de chacun (Livebox, Freebox...)
    $actuel = @((Get-DnsClientServerAddress -InterfaceIndex $carte -AddressFamily IPv4).ServerAddresses)
    $dns = [ordered]@{
        "Actuel ($($actuel -join ', '))" = $actuel
        'Cloudflare'                = '1.1.1.1', '1.0.0.1', '2606:4700:4700::1111', '2606:4700:4700::1001'
        'Google'                    = '8.8.8.8', '8.8.4.4', '2001:4860:4860::8888', '2001:4860:4860::8844'
        'Quad9 (bloque les arnaques)' = '9.9.9.9', '149.112.112.112', '2620:fe::fe', '2620:fe::9'
        'AdGuard (bloque les pubs)' = '94.140.14.14', '94.140.15.15', '2a10:50c0::ad1:ff', '2a10:50c0::ad2:ff'
        'OpenDNS'                   = '208.67.222.222', '208.67.220.220', '2620:119:35::35', '2620:119:53::53'
        'Cloudflare (bloque malwares)'   = '1.1.1.2', '1.0.0.2', '2606:4700:4700::1112', '2606:4700:4700::1002'
        'Quad9 (sans filtre)'           = '9.9.9.10', '149.112.112.10'
        'AdGuard (sans filtre)'         = '94.140.14.140', '94.140.14.141'
        'Control D (sans filtre)'       = '76.76.2.0', '76.76.10.0'
        'Control D (bloque pubs)'       = '76.76.2.2', '76.76.10.2'
        'CleanBrowsing (sécurité)'      = '185.228.168.9', '185.228.169.9'
        'Comodo Secure'                 = '8.26.56.26', '8.20.247.20'
        'Level3'                        = '4.2.2.1', '4.2.2.2'
        'Hurricane Electric'            = '74.82.42.42'
        'UltraDNS'                      = '64.6.64.6', '64.6.65.6'
        'DNS.WATCH'                     = '84.200.69.80', '84.200.70.40'
        'Alternate DNS (bloque pubs)'   = '76.76.19.19', '76.223.122.150'
        'FDN (association française)'   = '80.67.169.12', '80.67.169.40'
        'Box (FAI)'                 = $box
    }
    $sites = 'google.com', 'youtube.com', 'microsoft.com', 'amazon.fr', 'wikipedia.org', 'discord.com', 'steampowered.com'
    "`nTest des DNS (temps médian sur $($sites.Count) sites)..."
    # Un DNS mort fait attendre 7 s : on les essaie 8 à la fois pour écarter les morts (15 s max en tout), puis on chronomètre les vivants un par un (mesure non faussée).
    $pool = [runspacefactory]::CreateRunspacePool(1, 8); $pool.Open()
    $essais = foreach ($n in @($dns.Keys | Where-Object { $dns[$_] })) {
        $ps = [powershell]::Create().AddScript({ param($n, $ip) try { $null = Resolve-DnsName google.com -Server $ip -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop; $n } catch {} }).AddArgument($n).AddArgument(@($dns[$n])[0])
        $ps.RunspacePool = $pool
        @{ Ps = $ps; H = $ps.BeginInvoke() }
    }
    $limite = (Get-Date).AddSeconds(15)
    while (@($essais | Where-Object { -not $_.H.IsCompleted }).Count -and (Get-Date) -lt $limite) { Start-Sleep -Milliseconds 100 }
    $vivants = @(foreach ($e in $essais) {
        if ($e.H.IsCompleted) { try { $e.Ps.EndInvoke($e.H) } catch {}; $e.Ps.Dispose() }
        else { $null = $e.Ps.BeginStop($null, $null) }  # pas fini à temps : compté comme mort, arrêté sans attendre
    })
    $null = $pool.BeginClose($null, $null)
    $res = foreach ($nom in $dns.Keys) {
        if (-not $dns[$nom]) { continue }
        if ($nom -notlike 'Actuel*' -and @($dns[$nom])[0] -in $actuel) { continue }  # même serveur que l'actuel : pas de doublon
        if ($nom -notin $vivants) { [pscustomobject]@{ Nom = $nom; Ms = 99999; Ip = $dns[$nom] }; continue }
        $ms = @(); $rates = 0; $lent = $false
        foreach ($s in $sites) {
            try {
                $ms += (Measure-Command { Resolve-DnsName $s -Server @($dns[$nom])[0] -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop }).TotalMilliseconds
                if ($ms[-1] -gt 1000) { $lent = $true; break }  # plus d'1 s : ne peut pas gagner, inutile d'insister
            } catch { if (++$rates -ge 2) { break } }  # 2 échecs = DNS pas fiable, on n'attend pas les autres sites
        }
        $ms = @($ms | Sort-Object)
        # échec sur plus de la moitié des sites = injoignable
        $med = if ($lent -or $ms.Count -gt $sites.Count / 2) { [math]::Round($ms[[int][math]::Floor($ms.Count / 2)]) } else { 99999 }
        [pscustomobject]@{ Nom = $nom; Ms = $med; Ip = $dns[$nom] }
    }
    $res = @($res | Sort-Object Ms)
    foreach ($r in $res) { "  {0,-45} {1}" -f $r.Nom, $(if ($r.Ms -eq 99999) { 'ne répond pas (refusé ou injoignable)' } else { "$($r.Ms) ms" }) }
    # On ne passe jamais tout seul sur un DNS qui filtre (pubs, sites, arnaques) : des sites ou jeux pourraient mal charger.
    $best = @($res | Where-Object { $_.Nom -notmatch 'bloque|curit|Secure' })[0]
    if (-not $Simulation -and $best.Ms -lt 99999) {
        if ($best.Nom -like 'Actuel*') { 'Ton DNS actuel est déjà le plus rapide (parmi les DNS sans filtre).'; $q = '' } else { $q = "O = passer sur $($best.Nom), " }
        if ($Fenetre) { $c = if (($Choix -split ',') -contains 'dnsauto') { 'O' } else { "Pour l'appliquer, active « Passer sur le plus rapide »." } }
        else { $c = Read-Host "${q}A = remettre le DNS automatique de la box, Entrée = ne rien changer" }
        if ($c -eq 'O' -and $best.Nom -notlike 'Actuel*') { Set-DnsClientServerAddress -InterfaceIndex $carte -ServerAddresses $best.Ip; Clear-DnsClientCache; "DNS changé : $($best.Nom)" }
        elseif ($c -eq 'A') { Set-DnsClientServerAddress -InterfaceIndex $carte -ResetServerAddresses; Clear-DnsClientCache; 'DNS remis en automatique (box).' }
    }
    Fait dns
}

if ($Fenetre -and $installer) { "##bilan|$bons|$rates" }
"`n=== Libéré : {0:N2} Go (hors corbeille / Windows Update DISM) ===" -f ($total / 1GB)
Stop-Transcript | Out-Null

# Notification Windows seulement s'il y a quelque chose à faire (sinon silence).
if ($alertes -and -not $Fenetre) {
    $null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    $xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02)
    $txt = $xml.GetElementsByTagName('text')
    $null = $txt.Item(0).AppendChild($xml.CreateTextNode('Jmb Optimizer : à vérifier'))
    $null = $txt.Item(1).AppendChild($xml.CreateTextNode($alertes -join "`n"))
    # shortcut: affichée sous le nom « Windows PowerShell » (appli déjà enregistrée), en créer une propre si ça gêne.
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe').Show([Windows.UI.Notifications.ToastNotification]::new($xml))
}
if (-not $Auto -and -not $Fenetre) { Read-Host 'Entrée pour fermer' }
