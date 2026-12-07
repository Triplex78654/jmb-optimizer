# Nettoyage du PC : seulement ce qui est sûr. Pas de « nettoyeur de registre » ni de « booster de RAM » (inutiles ou risqués), pas de caches de shaders (sinon les jeux resaccadent).
# -Simulation : montre ce qui serait libéré sans rien supprimer.  -Cookies : vide aussi les cookies (déconnecte des sites).
# -Choix temp,navig,... : ne fait que les parties cochées dans Interface.ps1 (sans -Choix : tout sauf cookies, comme le dimanche).
# -Fenetre : lancé par Interface.ps1, qui affiche la sortie ; aucune question posée (DNS : « dnsauto » coché = passer sur le plus rapide).
param([switch]$Simulation, [switch]$Cookies, [switch]$Auto, [string]$Choix, [switch]$Fenetre)
if ($Fenetre) { [Console]::OutputEncoding = [Text.Encoding]::UTF8 }  # sinon les accents arrivent cassés dans la fenêtre

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $a = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""; if ($Simulation) { $a += ' -Simulation' }; if ($Cookies) { $a += ' -Cookies' }; if ($Auto) { $a += ' -Auto' }; if ($Choix) { $a += " -Choix $Choix" }
    Start-Process powershell -ArgumentList $a -Verb RunAs; exit
}

Start-Transcript "$PSScriptRoot\journal.txt" -Append | Out-Null  # garde une trace de chaque passage, même invisible (dimanche)
$alertes = @()
function Veut([string]$id) { -not $Choix -or ($Choix -split ',') -contains $id }
$L = $env:LOCALAPPDATA; $R = $env:APPDATA
$total = 0
function Clear-Place([string]$label, [string[]]$paths, [int]$olderDays = 0) {
    $limit = (Get-Date).AddDays(-$olderDays); $bytes = 0
    foreach ($p in $paths) {
        foreach ($dir in (Get-Item $p -Force -ErrorAction SilentlyContinue)) {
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
if (Veut temp)  { Clear-Place 'Fichiers temporaires (utilisateur)' @("$env:TEMP\*") 1
                 Clear-Place 'Fichiers temporaires (Windows)'     @("$env:windir\Temp\*") 1 }
if (Veut navig) { Clear-Place 'Caches des navigateurs/Discord'     $cache }
if (Veut crash) { Clear-Place 'Rapports de plantage'               @("$L\CrashDumps", "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$env:windir\Minidump", "$env:windir\LiveKernelReports\*.dmp") }
if (Veut minia) { Clear-Place 'Miniatures de l''explorateur'       @("$L\Microsoft\Windows\Explorer\thumbcache_*.db") }
if (Veut logs)  { Clear-Place 'Journaux Windows (CBS, logs)'       @("$env:windir\Logs\CBS\*.log", "$env:windir\Logs\DISM\*.log") 7 }
if (Veut amd)   { Clear-Place "Restes d'installation AMD (C:\AMD)" @("C:\AMD") }
if ($Cookies -or ($Choix -split ',') -contains 'cookies') {
    $ck = foreach ($u in $chromium) { "$u\*\Network\Cookies" }; $ck += "$R\Opera Software\*\Network\Cookies", "$L\Mozilla\Firefox\Profiles\*\cookies.sqlite"
    Clear-Place 'Cookies (déconnexion des sites)' $ck
}

if (-not $Simulation) {
    if (Veut wu) {
        Stop-Service wuauserv, bits -Force -ErrorAction SilentlyContinue
        Clear-Place 'Téléchargements Windows Update' @("$env:windir\SoftwareDistribution\Download\*")
        Start-Service wuauserv, bits -ErrorAction SilentlyContinue
        try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop; 'Cache d''optimisation de distribution  vidé' } catch {}
    }
    if (Veut corbeille) { Clear-RecycleBin -Force -ErrorAction SilentlyContinue; 'Corbeille                          vidée' }
    if (Veut dism) { 'Composants Windows obsolètes (DISM), patience...'; Dism.exe /Online /Cleanup-Image /StartComponentCleanup /Quiet /NoRestart | Out-Null }
    # Sans option, Windows choisit selon le disque : TRIM pour un SSD, défragmentation pour un disque dur (défragmenter un SSD l'userait).
    if (Veut optim) { 'Optimisation des disques (SSD : TRIM, disque dur : défragmentation)...'; Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | ForEach-Object { Optimize-Volume -DriveLetter $_.DriveLetter -ErrorAction SilentlyContinue } }
    if (Veut antivirus) {
        'Analyse rapide antivirus (Defender)...'; Start-MpScan -ScanType QuickScan -ErrorAction SilentlyContinue
        $t = Get-MpThreatDetection | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddMinutes(-30) }
        if ($t) { $alertes += "$(@($t).Count) menace(s) trouvée(s) : voir Sécurité Windows"; "ATTENTION : $(@($t).Count) menace(s) trouvée(s), voir Sécurité Windows > Historique de protection" } else { 'Aucune menace trouvée.' }
    }
}

# Pilotes : vérification ; installation seulement si « majpilotes » est coché (jamais le dimanche).
$installer = ($Choix -split ',') -contains 'majpilotes' -and -not $Simulation
if ((Veut pilotes) -or $installer) {
"`nRecherche de pilotes plus récents (Windows Update), patience..."
try {
    $wus = New-Object -ComObject Microsoft.Update.Session
    $maj = $wus.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver'").Updates
    if ($maj.Count) {
        "$($maj.Count) pilote(s) à mettre à jour :"
        foreach ($u in $maj) { "  - $($u.Title)" }
        if (-not $installer) {
            $alertes += "$($maj.Count) pilote(s) à mettre à jour (coche « Installer les pilotes » dans l'appli)"
        } else {
            # Pas la carte graphique : Windows Update propose souvent un pilote AMD plus VIEUX que celui d'Adrenalin.
            $col = New-Object -ComObject Microsoft.Update.UpdateColl
            foreach ($u in $maj) { if ($u.DriverClass -ne 'Display') { if (-not $u.EulaAccepted) { $u.AcceptEula() }; $null = $col.Add($u) } else { "  (ignoré, carte graphique : passe par AMD Adrenalin) $($u.Title)" } }
            if ($col.Count) {
                try { Checkpoint-Computer -Description 'Avant mise à jour des pilotes' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop; 'Point de restauration créé (retour arrière possible).' }
                catch { "Point de restauration impossible ($($_.Exception.Message)) : installation quand même." }
                'Téléchargement et installation des pilotes, patience...'
                $dl = $wus.CreateUpdateDownloader(); $dl.Updates = $col; $null = $dl.Download()
                $ins = $wus.CreateUpdateInstaller(); $ins.Updates = $col; $r = $ins.Install()
                for ($k = 0; $k -lt $col.Count; $k++) { "  {0} : {1}" -f $col.Item($k).Title, $(if ($r.GetUpdateResult($k).ResultCode -eq 2) { 'installé' } else { 'ÉCHEC' }) }
                if ($r.RebootRequired) { $alertes += 'Pilotes installés : redémarre le PC'; 'Redémarre le PC pour terminer.' }
            }
        }
    } else { 'Pilotes (Windows Update) : tout est à jour.' }
} catch { "Pilotes : erreur Windows Update ($($_.Exception.Message))" }
# Windows Update a souvent du retard sur le pilote AMD : on affiche sa date pour comparer avec AMD Adrenalin.
Get-CimInstance Win32_VideoController | Where-Object Name -match 'AMD|Radeon' | ForEach-Object {
    $vieux = if ($_.DriverDate -lt (Get-Date).AddMonths(-6)) { '  -> plus de 6 mois, vérifie dans AMD Adrenalin'; $alertes += 'Pilote AMD de plus de 6 mois : vérifie dans AMD Adrenalin' }
    "Carte graphique : {0}, pilote {1} du {2:dd/MM/yyyy}{3}" -f $_.Name, $_.DriverVersion, $_.DriverDate, $vieux
}
}

# Logiciels : winget (intégré à Windows) met à jour Chrome, Discord, 7-Zip... Seulement si coché ; en simulation, liste seulement.
if (($Choix -split ',') -contains 'logiciels') {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { "`nwinget absent : installe « Programme d'installation d'application » depuis le Microsoft Store." }
    elseif ($Simulation) { "`nLogiciels qui ont une mise à jour :"; winget upgrade --accept-source-agreements --disable-interactivity }
    else { "`nMise à jour des logiciels (winget), patience..."; winget upgrade --all --silent --accept-source-agreements --accept-package-agreements --disable-interactivity }
}

# DNS (remplace DNS Jumper) : mesure les serveurs et propose le plus rapide. Seulement quand tu lances l'appli toi-même.
if (-not $Auto -and (Veut dns)) {
    $carte = (Get-NetRoute -DestinationPrefix 0.0.0.0/0 | Sort-Object RouteMetric | Select-Object -First 1).InterfaceIndex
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
        'Box (FAI)'                 = '192.168.1.254'
    }
    $sites = 'google.com', 'youtube.com', 'microsoft.com', 'amazon.fr', 'wikipedia.org', 'discord.com', 'steampowered.com'
    "`nTest des DNS (temps médian sur $($sites.Count) sites)..."
    # Un DNS mort fait attendre 7 s : on les essaie tous en même temps pour écarter les morts, puis on chronomètre les vivants un par un (mesure non faussée).
    $vivants = @($dns.Keys | Where-Object { $dns[$_] } | ForEach-Object {
        Start-Job -ArgumentList $_, @($dns[$_])[0] { param($n, $ip) try { $null = Resolve-DnsName google.com -Server $ip -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop; $n } catch {} }
    } | Receive-Job -Wait -AutoRemoveJob)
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
    $best = $res[0]
    if (-not $Simulation -and $best.Ms -lt 99999) {
        if ($best.Nom -like 'Actuel*') { 'Ton DNS actuel est déjà le plus rapide.'; $q = '' } else { $q = "O = passer sur $($best.Nom), " }
        if ($Fenetre) { $c = if (($Choix -split ',') -contains 'dnsauto') { 'O' } else { "Pour l'appliquer, active « Passer sur le plus rapide »." } }
        else { $c = Read-Host "${q}A = remettre le DNS automatique de la box, Entrée = ne rien changer" }
        if ($c -eq 'O' -and $best.Nom -notlike 'Actuel*') { Set-DnsClientServerAddress -InterfaceIndex $carte -ServerAddresses $best.Ip; Clear-DnsClientCache; "DNS changé : $($best.Nom)" }
        elseif ($c -eq 'A') { Set-DnsClientServerAddress -InterfaceIndex $carte -ResetServerAddresses; Clear-DnsClientCache; 'DNS remis en automatique (box).' }
    }
}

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
