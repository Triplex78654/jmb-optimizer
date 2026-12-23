# Mode Turbo : analyse tout ce qui se lance avec Windows, propose quoi couper, et sait tout remettre comme avant.
# -Mode Scan      : ne change rien ; écrit Turbo\scan.xml (lu par Interface.ps1).
# -Mode Appliquer : applique Turbo\choix.xml (ce que tu as coché). L'ancien réglage est écrit dans Turbo\etat.xml AVANT chaque changement.
# -Mode Annuler   : remet tout ce qui est dans Turbo\etat.xml. Les protections réactivées restent actives.
# -Mode Mesure    : ne change rien ; écrit Turbo\mesure.xml (avant / après le redémarrage).
# Règle de sécurité : rien ici ne coupe Defender, le pare-feu, Windows Update, un anti-cheat ou les mises à jour des navigateurs.
param([ValidateSet('Scan', 'Appliquer', 'Annuler', 'Mesure')][string]$Mode = 'Scan')
# Seulement les modules et les chemins réservés à l'administrateur : un module ou un programme piégé posé dans le dossier de l'utilisateur serait sinon lancé en administrateur.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
$env:PSModulePath = "$([Environment]::SystemDirectory)\WindowsPowerShell\v1.0\Modules;$([Environment]::GetFolderPath('ProgramFiles'))\WindowsPowerShell\Modules"
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$dossier = Join-Path $PSScriptRoot 'Turbo'
$fScan = Join-Path $dossier 'scan.xml'; $fChoix = Join-Path $dossier 'choix.xml'; $fEtat = Join-Path $dossier 'etat.xml'

# --- Registre (.NET : pas de caractère spécial mal compris dans les noms, et une clé existante n'est jamais vidée)
function Get-Racine([string]$p) { if ($p -like 'HKCU:\*') { [Microsoft.Win32.Registry]::CurrentUser } else { [Microsoft.Win32.Registry]::LocalMachine } }
function Read-Reg([string]$p, [string]$n) {
    $k = (Get-Racine $p).OpenSubKey($p.Substring(6))
    if (-not $k) { return @{ Existe = $false } }
    try {
        if ($k.GetValueNames() -notcontains $n) { return @{ Existe = $false } }
        @{ Existe = $true; Valeur = $k.GetValue($n, $null, 'DoNotExpandEnvironmentNames'); Type = "$($k.GetValueKind($n))" }
    } finally { $k.Close() }
}
function Write-Reg([string]$p, [string]$n, $v, [string]$type) {
    $v = switch ($type) { 'DWord' { [int]$v } 'QWord' { [long]$v } 'Binary' { , [byte[]]$v } 'MultiString' { , [string[]]$v } default { [string]$v } }
    $k = (Get-Racine $p).CreateSubKey($p.Substring(6))
    try { $k.SetValue($n, $v, [Microsoft.Win32.RegistryValueKind]$type) } finally { $k.Close() }
}
function Remove-Reg([string]$p, [string]$n) {
    $k = (Get-Racine $p).OpenSubKey($p.Substring(6), $true)
    if ($k) { try { $k.DeleteValue($n, $false) } finally { $k.Close() } }
}
function Get-NomsReg([string]$p) { $k = (Get-Racine $p).OpenSubKey($p.Substring(6)); if ($k) { try { $k.GetValueNames() } finally { $k.Close() } } }
function Get-SousCles([string]$p) { $k = (Get-Racine $p).OpenSubKey($p.Substring(6)); if ($k) { try { $k.GetSubKeyNames() } finally { $k.Close() } } }
function Test-RegEgal([string]$p, [string]$n, $v) { $a = Read-Reg $p $n; $a.Existe -and "$($a.Valeur)" -eq "$v" }

# --- Outils
function Pct([int]$n) { "@@$n" }  # lu par Interface.ps1
function Taille($o) { if ($o -ge 1GB) { '{0:N1} Go' -f ($o / 1GB) } else { '{0:N0} Mo' -f ($o / 1MB) } }
# Chemin du programme dans une ligne de commande, avec ou sans guillemets.
function Get-Exe([string]$cmd) {
    $c = [Environment]::ExpandEnvironmentVariables($cmd).Trim() -replace '^\\\?\?\\', ''
    if ($c -match '^"([^"]+)"') { return $Matches[1] }
    if ($c -match '(?i)^(.+?\.(exe|cmd|bat|vbs|ps1|scr))(\s|$)') { return $Matches[1] }
    $c
}
# RAM de tous les processus rangés dans le dossier du programme (Steam = steam.exe + ses fenêtres web).
function Get-RamDe([string]$exe) {
    if ($exe -notmatch '^[A-Za-z]:\\') { return 0 }
    $d = $exe -replace '\\[^\\]+$', ''
    $seul = $d -like "$env:windir*" -or ($d -split '\\').Count -lt 3
    $s = 0
    foreach ($p in $script:procs) {
        if ($p.Path -and $(if ($seul) { $p.Path -eq $exe } else { $p.Path.StartsWith("$d\", 'OrdinalIgnoreCase') })) { $s += $p.Ram }
    }
    $s
}
function Get-Signature([string]$exe) {
    if (-not $exe -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { return 'fichier introuvable' }
    try { $s = Get-AuthenticodeSignature -LiteralPath $exe -ErrorAction Stop } catch { return '' }
    if ($s.Status -eq 'Valid') { if ($s.SignerCertificate.Subject -match 'O="?([^",]+)') { "signé $($Matches[1])" } else { 'signé' } }
    else { 'pas signé : vérifie que tu le connais' }
}

# --- Tri. L'ordre compte : ce qui protège passe avant tout le reste.
$regles = @(
    @{ N = 'rouge'; R = 'SecurityHealth|Windows ?Defender|MsMpEng|WinDefend|Avast|\bAVG|Bitdefender|Kaspersky|Norton|McAfee|\bESET|\bekrn|Malwarebytes|MBAM|Sophos|F-Secure|TrendMicro|Avira'; P = 'antivirus' }
    @{ N = 'rouge'; R = 'Vanguard|vgtray|^vgc|^vgk|FACEIT|EasyAntiCheat|BattlEye|BEService|PunkBuster|EAAntiCheat|Ricochet|GameGuard'; P = 'anti-cheat : le jeu ne se lancerait plus' }
    @{ N = 'rouge'; R = 'GoogleUpdate|gupdate|edgeupdate|BraveUpdate|BraveSoftwareUpdate|brave$|bravem$|MozillaMaintenance|Firefox.*(Update|Background)|Opera.*(update|autoupdate)|Vivaldi.*update'; P = 'mises à jour de sécurité du navigateur' }
    @{ N = 'vert'; R = 'NvTm|NvTelemetry|Telemetry|TouchpointAnalytics|HP ?Analytics|CrashReport'; P = "envoi de statistiques à l'éditeur" }
    @{ N = 'rouge'; R = 'Realtek|RtkAud|RtHDV|RAVCpl|Nahimic|DolbyDAX|WavesSvc|Synaptics|NVDisplay|NvContainer|AMD External|amdfendr|AmdRSServ|igfx|Intel\(R\).*(Graphics|Management)'; P = 'pilote (son, carte graphique, pavé tactile)' }
    @{ N = 'orange'; R = 'OneDrive|GoogleDrive|Google Drive|Dropbox|iCloud|MEGAsync|pCloud|Nextcloud'; P = "tes fichiers ne se synchronisent plus tant que tu ne l'ouvres pas" }
    @{ N = 'orange'; R = 'LGHUB|\bLogi(tech|Options|Bolt|\b)|Razer|Corsair|iCUE|SteelSeries|HyperX|Wooting|Roccat|\bMSI\b|Dragon ?Center|Armoury|RGB|NZXT|Afterburner|RTSS|Radeon|RSX|AMDNoise|NVIDIA'; P = 'peut gérer ta souris, ton clavier, tes lumières, tes ventilateurs ou ta carte graphique' }
    @{ N = 'orange'; R = 'VPN|WireGuard|Tailscale|ZeroTier|Docker|Parsec|TeamViewer|AnyDesk|1Password|Bitwarden|KeePass'; P = 'coupe si tu ne t''en sers pas dès l''allumage' }
    @{ N = 'vert'; R = 'Discord|Steam|EpicGames|Epic Games|EADesktop|EADM|EALauncher|Origin\b|Battle\.net|Ubisoft|Uplay|GalaxyClient|GOG|RiotClient|Rockstar|Roblox|Overwolf|CurseForge|Medal|Outplayed'; P = "s'ouvrira normalement quand tu le lances" }
    @{ N = 'vert'; R = 'Spotify|Deezer|Teams|Skype|Zoom|Slack|WhatsApp|Telegram|Signal\b|AutoLaunch|Opera|Vivaldi|Chrome|Copilot|Adobe(?!ARM)|AGSService|AGMService|CCleaner|IObit|Advanced ?SystemCare|DriverBooster|iTunesHelper|SunJavaUpdate|jusched|uTorrent|BitTorrent|qBittorrent|Cortana|PhoneLink|YourPhone|Grammarly|Canva|Notion|Figma|ChatGPT|Claude|Ollama|LM ?Studio'; P = "s'ouvrira normalement quand tu le lances" }
)
function Get-Tri([string]$texte) {
    foreach ($r in $regles) { if ($texte -match "(?i)$($r.R)") { return $r } }
    @{ N = 'orange'; P = "je ne le connais pas : coche seulement si tu sais que tu n'en as pas besoin au démarrage" }
}
$groupes = @{ securite = '1. Sécurité (renforcer)'; defender = "2. Defender (moins lourd, toujours aussi protégé)"; demarrage = '3. Programmes au démarrage (à couper)'; service = '4. Services (à couper)'
              tache = '5. Tâches planifiées (à couper)'; fond = '6. Windows en arrière-plan (à couper)'; jeux = '7. Jeux'; visuel = '8. Effets visuels'; appli = '9. Applis préinstallées (à désinstaller)' }
$script:items = New-Object Collections.ArrayList; $script:gardes = New-Object Collections.ArrayList
function Add-Item2([string]$cat, [string]$niveau, [string]$id, [string]$texte, [string]$detail, $actions, $ram = 0, $coche = $null) {
    $avis = if ($script:dejaCoupes -contains $id) { "S'est remis tout seul depuis ton dernier Turbo. " } else { '' }
    [void]$script:items.Add([pscustomobject]@{ Cat = $cat; Groupe = $groupes[$cat]; Niveau = $niveau; Id = $id; Texte = $texte; Detail = "$avis$detail"
        Coche = $(if ($null -ne $coche) { [bool]$coche } else { $niveau -eq 'vert' }); Ram = [long]$ram; Actions = @($actions) })
}
function Add-Garde([string]$t) { if ($script:gardes -notcontains $t) { [void]$script:gardes.Add($t) } }
function New-ActionReg($p, $n, $v, $type = 'DWord') { @{ T = 'reg'; P = $p; N = $n; V = $v; Type = $type } }

# --- Mesure
function Get-Mesure {
    $os = Get-CimInstance Win32_OperatingSystem
    $m = @{ Date = Get-Date; Allume = $os.LastBootUpTime; Ram = [long]($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) * 1KB; RamTotale = [long]$os.TotalVisibleMemorySize * 1KB
            Processus = @(Get-Process).Count; Services = @(Get-Service -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running').Count; Boot = 0 }
    try {  # temps de démarrage mesuré par Windows lui-même
        $e = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -ErrorAction Stop
        $m.Boot = [int](([xml]$e.ToXml()).Event.EventData.Data | Where-Object Name -eq 'BootTime').'#text' / 1000
        $m.BootDate = $e.TimeCreated
    } catch {}
    $m
}
function Show-Mesure($m, [string]$titre) {
    $min = [int]($m.Date - $m.Allume).TotalMinutes
    "$titre : $(Taille $m.Ram) de RAM sur $(Taille $m.RamTotale), $($m.Processus) processus, $($m.Services) services" + $(if ($m.Boot) { ", démarrage {0:N0} s" -f $m.Boot }) + " (PC allumé depuis $min min)"
}

# ================= ANALYSE =================
function Find-Demarrage {
    $cv = 'Software\Microsoft\Windows\CurrentVersion'; $ap = "$cv\Explorer\StartupApproved"
    $src = @(
        @{ P = "HKCU:\$cv\Run"; A = "HKCU:\$ap\Run" }, @{ P = "HKLM:\$cv\Run"; A = "HKLM:\$ap\Run" }
        @{ P = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; A = "HKLM:\$ap\Run32" }
    )
    $entrees = @(foreach ($s in $src) { foreach ($n in @(Get-NomsReg $s.P) | Where-Object { $_ }) { @{ Nom = $n; Cmd = "$((Read-Reg $s.P $n).Valeur)"; A = $s.A } } })
    try { $shell = New-Object -ComObject WScript.Shell } catch { $shell = $null }
    foreach ($s in @{ D = [Environment]::GetFolderPath('Startup'); A = "HKCU:\$ap\StartupFolder" }, @{ D = [Environment]::GetFolderPath('CommonStartup'); A = "HKLM:\$ap\StartupFolder" }) {
        if (-not $s.D) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $s.D -File -Force -ErrorAction SilentlyContinue | Where-Object Name -ne 'desktop.ini') {
            $cible = if ($f.Extension -eq '.lnk' -and $shell) { $l = $shell.CreateShortcut($f.FullName); "`"$($l.TargetPath)`" $($l.Arguments)" } else { "`"$($f.FullName)`"" }
            $entrees += @{ Nom = $f.Name; Cmd = $cible; A = $s.A }
        }
    }
    foreach ($e in $entrees) {
        $etat = Read-Reg $e.A $e.Nom
        if ($etat.Existe -and @($etat.Valeur).Count -and (@($etat.Valeur)[0] -band 1)) { continue }  # déjà désactivé
        $exe = Get-Exe $e.Cmd; $tri = Get-Tri "$($e.Nom) $($e.Cmd)"; $nom = $e.Nom -replace '\.lnk$', ''
        if ($tri.N -eq 'rouge') { Add-Garde "$nom : $($tri.P)"; continue }
        $ram = Get-RamDe $exe
        # Même format que le Gestionnaire des tâches (03 = désactivé, puis la date) : tu peux aussi le réactiver de là-bas.
        $bin = [byte[]](@(3, 0, 0, 0) + [BitConverter]::GetBytes((Get-Date).ToFileTimeUtc()))
        $detail = @($tri.P, $(if ($ram) { "$(Taille $ram) de RAM en ce moment" }), (Get-Signature $exe), $exe) | Where-Object { $_ }
        Add-Item2 demarrage $tri.N "run:$($e.A):$($e.Nom)" $nom ($detail -join ' · ') (New-ActionReg $e.A $e.Nom $bin 'Binary') $ram
    }
    # Applis du Store qui se lancent à l'ouverture de session
    $b = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
    foreach ($pkg in @(Get-SousCles $b)) {
        foreach ($t in @(Get-SousCles "$b\$pkg")) {
            $st = Read-Reg "$b\$pkg\$t" 'State'
            if (-not $st.Existe -or $st.Valeur -ne 2) { continue }  # 2 = activé
            $nom = $pkg -replace '_[^_]+$', ''; $tri = Get-Tri "$nom $t"
            if ($tri.N -eq 'rouge') { Add-Garde "$nom : $($tri.P)"; continue }
            Add-Item2 demarrage $tri.N "store:$pkg\$t" "$nom (appli du Store)" $tri.P (New-ActionReg "$b\$pkg\$t" 'State' 1)
        }
    }
    # Ce que Windows a lui-même noté comme lent au démarrage
    try {
        $lents = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 101, 103 } -MaxEvents 60 -ErrorAction Stop | ForEach-Object {
            $d = ([xml]$_.ToXml()).Event.EventData.Data
            [pscustomobject]@{ Nom = ($d | Where-Object Name -eq 'Name').'#text'; S = [int]($d | Where-Object Name -eq 'TotalTime').'#text' / 1000 }
        } | Group-Object Nom | ForEach-Object { $_.Group | Sort-Object S -Descending | Select-Object -First 1 } | Sort-Object S -Descending | Select-Object -First 5
        if ($lents) { 'Windows a noté ces lenteurs au démarrage :'; foreach ($l in $lents) { '  {0} : {1:N1} s' -f $l.Nom, $l.S } }
    } catch {}
}

function Find-Services {
    $imprimante = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'PDF|XPS|OneNote|Fax' -and $_.DriverName -notmatch 'PDF|XPS|OneNote|Fax' }).Count -gt 0
    # Services Windows inutiles à la maison. « demand » = Windows peut encore les lancer s'il en a besoin.
    $connus = @(
        @{ S = 'DiagTrack'; M = 'disabled'; T = 'Télémétrie Windows'; D = "envoie des données d'utilisation à Microsoft"; N = 'vert' }
        @{ S = 'dmwappushservice'; M = 'disabled'; T = 'Télémétrie (messages WAP)'; D = 'sert surtout aux PC gérés par une entreprise'; N = 'vert' }
        @{ S = 'MapsBroker'; M = 'disabled'; T = 'Cartes hors ligne'; D = "inutile si tu n'utilises pas l'appli Cartes"; N = 'vert' }
        @{ S = 'RetailDemo'; M = 'disabled'; T = 'Mode démo magasin'; D = 'pour les PC en vitrine'; N = 'vert' }
        @{ S = 'Fax'; M = 'disabled'; T = 'Fax'; D = 'pour envoyer des fax'; N = 'vert' }
        @{ S = 'WMPNetworkSvc'; M = 'demand'; T = 'Partage Windows Media'; D = 'diffusion de musique sur le réseau'; N = 'vert' }
        @{ S = 'TrkWks'; M = 'demand'; T = 'Suivi des raccourcis réseau'; D = "répare des raccourcis entre PC d'une entreprise"; N = 'vert' }
        @{ S = 'RemoteRegistry'; M = 'disabled'; T = 'Registre à distance'; D = 'le couper améliore aussi la sécurité'; N = 'vert' }
        @{ S = 'WSearch'; M = 'disabled'; T = 'Indexation des fichiers'; D = 'la recherche de fichiers marche encore, mais plus lentement'; N = 'orange' }
        @{ S = 'lfsvc'; M = 'disabled'; T = 'Localisation'; D = 'coupe la météo locale et « Localiser mon appareil »'; N = 'orange' }
    )
    if ($imprimante) { Add-Garde "Impression : tu as une imprimante installée" }
    else { $connus += @{ S = 'Spooler'; M = 'disabled'; T = 'Impression'; D = 'aucune imprimante trouvée ; coupe aussi « Imprimer en PDF »'; N = 'orange' } }
    $xbox = "ne coche pas si tu joues avec l'appli Xbox ou le Game Pass"
    $connus += @{ S = 'XblAuthManager'; M = 'disabled'; T = 'Connexion Xbox Live'; D = $xbox; N = 'orange' }, @{ S = 'XblGameSave'; M = 'disabled'; T = 'Sauvegardes Xbox Live'; D = $xbox; N = 'orange' },
               @{ S = 'XboxNetApiSvc'; M = 'disabled'; T = 'Réseau Xbox Live'; D = $xbox; N = 'orange' }, @{ S = 'DusmSvc'; M = 'disabled'; T = 'Statistiques de consommation internet'; D = 'le compteur de données des Paramètres ne marchera plus'; N = 'orange' }
    # Matériel absent = service inutile. Si la liste du matériel est illisible, on ne propose rien.
    $pnp = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.PNPClass -and $_.Present -ne $false } | ForEach-Object PNPClass | Sort-Object -Unique)
    if ($pnp) {
        if ($pnp -contains 'Bluetooth') { Add-Garde 'Bluetooth : ton PC en a un' }
        else { foreach ($b in @('bthserv', 'Bluetooth'), @('BthAvctpSvc', 'Bluetooth (son)'), @('BTAGService', 'Bluetooth (micro)')) { $connus += @{ S = $b[0]; M = 'disabled'; T = $b[1]; D = 'aucun Bluetooth trouvé ; à remettre si tu branches une clé Bluetooth'; N = 'orange' } } }
        if (-not $imprimante -and $pnp -notcontains 'Image') { $connus += @{ S = 'stisvc'; M = 'demand'; T = 'Scanner'; D = 'aucun scanner trouvé'; N = 'orange' } }
    }
    try {
        $cartes = @(Get-NetAdapter -Physical -IncludeHidden -ErrorAction Stop)
        if ($cartes | Where-Object { $_.NdisPhysicalMedium -in 1, 9 -or "$($_.PhysicalMediaType)" -match '802\.11|Wireless' }) { Add-Garde 'Wi-Fi : ton PC en a un' }
        elseif ($cartes) { $connus += @{ S = 'WlanSvc'; M = 'disabled'; T = 'Wi-Fi'; D = 'aucune carte Wi-Fi trouvée ; à remettre si tu branches une clé Wi-Fi'; N = 'orange' } }
    } catch {}
    $tous = @(Get-CimInstance Win32_Service)
    foreach ($c in $connus) {
        $s = $tous | Where-Object Name -eq $c.S
        # Déjà coupé, ou « à la demande » et arrêté : ça ne coûte rien, on n'y touche pas.
        if (-not $s -or $s.StartMode -eq 'Disabled' -or ($s.StartMode -eq 'Manual' -and $s.State -ne 'Running')) { continue }
        if ($s.StartMode -eq 'Manual' -and $c.M -eq 'demand') { continue }
        Add-Item2 service $c.N "svc:$($c.S)" $c.T "$($c.D) · service $($c.S)" @{ T = 'service'; S = $c.S; M = $c.M }
    }
    foreach ($s in $tous | Where-Object { $_.StartMode -eq 'Auto' -and $_.PathName -and $_.Name -notmatch '_[0-9a-f]{4,8}$' -and $_.Name -notin $connus.S }) {
        $exe = Get-Exe $s.PathName
        if ($exe -like "$env:windir\*" -and $exe -notlike '*\DriverStore\*') { continue }  # service de Windows
        $texte = "$($s.Name) $($s.DisplayName) $exe"
        $tri = Get-Tri $texte
        if ($tri.N -eq 'rouge') { Add-Garde "$($s.DisplayName) : $($tri.P)"; continue }
        $sig = Get-Signature $exe
        if ($exe -like '*\DriverStore\*') { Add-Garde "$($s.DisplayName) : pilote"; continue }
        if ($sig -like 'signé Microsoft*') { Add-Garde "$($s.DisplayName) : service Microsoft"; continue }
        $ram = Get-RamDe $exe
        $detail = @($tri.P, 'passe en « à la demande »', $(if ($ram) { "$(Taille $ram) de RAM en ce moment" }), $sig, $exe) | Where-Object { $_ }
        Add-Item2 service $tri.N "svc:$($s.Name)" $s.DisplayName ($detail -join ' · ') @{ T = 'service'; S = $s.Name; M = 'demand' } $ram
    }
}

function Find-Taches {
    $ms = '\Application Experience\Microsoft Compatibility Appraiser*', '\Application Experience\ProgramDataUpdater', '\Autochk\Proxy', '\Customer Experience Improvement Program\*',
          '\Feedback\Siuf\*', '\Maps\Maps*', '\Windows Error Reporting\QueueReporting'
    foreach ($t in Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.Settings.Enabled -ne $false }) {
        $ch = "$($t.TaskPath)$($t.TaskName)"; $act = @{ T = 'tache'; N = $t.TaskName; P = $t.TaskPath }
        if ($t.TaskPath -like '\Microsoft\*') {
            $court = $ch -replace '^\\Microsoft\\Windows', ''
            if (($ms | Where-Object { $court -like $_ }) -or $ch -like '\Microsoft\Office\OfficeTelemetry*') { Add-Item2 tache vert "tache:$ch" $t.TaskName 'collecte de données pour Microsoft' $act }
            continue
        }
        $cmd = (@($t.Actions) | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join ' '
        if ($cmd -match 'Nettoyage\.ps1') { continue }  # le nettoyage du dimanche de Jmb Optimizer
        $tri = Get-Tri "$($t.TaskName) $cmd"
        if ($tri.N -eq 'rouge') { Add-Garde "$($t.TaskName) : $($tri.P)"; continue }
        $quand = if (@($t.Triggers) | Where-Object { "$($_.CimClass.CimClassName)" -match 'Logon|Boot' }) { "se lance à l'allumage" } else { 'se lance de temps en temps' }
        # Une tâche peut être la tienne ou une mise à jour utile : cochée seulement si c'est de la pure collecte de données.
        Add-Item2 tache $(if ($tri.P -like 'envoi de*') { 'vert' } else { 'orange' }) "tache:$ch" $t.TaskName "$quand · $($cmd.Trim())" $act
    }
}

function Add-Reglage([string]$cat, [string]$niveau, [string]$id, [string]$texte, [string]$detail, $actions) {
    $reste = @($actions | Where-Object { -not (Test-RegEgal $_.P $_.N $_.V) })
    if ($reste) { Add-Item2 $cat $niveau $id $texte $detail $reste }
}
function Find-Windows {
    $cv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'; $pol = 'HKLM:\SOFTWARE\Policies\Microsoft'
    if (-not (Test-RegEgal "$pol\Windows\DataCollection" 'AllowTelemetry' 0)) {  # 0 = déjà encore plus strict
        Add-Reglage fond vert 'telemetrie' 'Données de diagnostic envoyées (mises au minimum)' "Windows affichera « géré par votre organisation » à cet endroit, c'est normal" (New-ActionReg "$pol\Windows\DataCollection" 'AllowTelemetry' 1)
    }
    $cdm = "$cv\ContentDeliveryManager"
    $pubs = foreach ($n in 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-338393Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled') { New-ActionReg $cdm $n 0 }
    Add-Reglage fond vert 'pubs' 'Pubs, suggestions et applis installées sans demander' 'dans le menu Démarrer, les Paramètres et les notifications' (@($pubs) + (New-ActionReg "$cv\AdvertisingInfo" 'Enabled' 0))
    # Windows 11 récent : le pilote UCPD de Microsoft refuse ce réglage aux programmes. On ne le contourne pas, on montre où cliquer.
    if ((Get-Service UCPD -ErrorAction SilentlyContinue).Status -eq 'Running') {
        $w = @($script:procs | Where-Object Nom -in 'Widgets', 'WidgetService', 'WidgetBoard')
        if ($w -and -not (Test-RegEgal "$cv\Explorer\Advanced" 'TaskbarDa' 0)) {
            Add-Conseil 'widgets' 'Les widgets tournent en fond' "Météo et actualités : $(Taille ($w | Measure-Object Ram -Sum).Sum) de mémoire. Windows ne laisse que toi les couper." @('Appuie sur le bouton jaune : les réglages de la barre des tâches s''ouvrent.', 'Coupe l''interrupteur « Widgets ». Tu peux le remettre quand tu veux au même endroit.') 'barre'
        }
    } else { Add-Reglage fond vert 'widgets' 'Widgets (météo et actualités)' 'plusieurs processus Edge en moins en arrière-plan' (New-ActionReg "$pol\Dsh" 'AllowNewsAndInterests' 0) }
    Add-Reglage fond vert 'edge' 'Edge préchargé en arrière-plan' "Edge s'ouvre toujours quand tu veux ; il affichera « géré par votre organisation »" @((New-ActionReg "$pol\Edge" 'StartupBoostEnabled' 0), (New-ActionReg "$pol\Edge" 'BackgroundModeEnabled' 0))
    Add-Reglage fond vert 'p2p' "Envoi de mises à jour Windows à d'autres PC" 'tes mises à jour arrivent toujours, directement de Microsoft' (New-ActionReg "$pol\Windows\DeliveryOptimization" 'DODownloadMode' 0)
    Add-Reglage fond orange 'storefond' "Applis du Store en arrière-plan" 'coupe aussi leurs notifications (mail, alarmes, WhatsApp du Store...)' (New-ActionReg "$pol\Windows\AppPrivacy" 'LetAppsRunInBackground' 2)

    # Depuis 2017, Windows donne un processus à chaque service dès 3,5 Go de RAM. Un seuil au-dessus de ta RAM les regroupe comme avant.
    $ctl = 'HKLM:\SYSTEM\CurrentControlSet\Control'
    $ko = [long]((Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | Measure-Object Capacity -Sum).Sum / 1KB)
    if (-not $ko) { $ko = [long]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1KB) }
    $seuil = Read-Reg $ctl 'SvcHostSplitThresholdInKB'
    $deja = $seuil.Existe -and ($seuil.Valeur -lt 0 -or $seuil.Valeur -ge $ko)  # négatif = seuil énorme mis par un autre outil
    if (-not $deja -and $ko -gt 3670016 -and $ko -lt [int]::MaxValue) {
        $nb = @($script:procs | Where-Object Nom -eq 'svchost').Count
        Add-Reglage fond orange 'svchost' 'Regrouper les services Windows (beaucoup moins de processus)' "$nb processus svchost en ce moment · un peu de RAM en moins, mais pas de FPS en plus · si un service plante, ceux de son groupe s'arrêtent avec lui" (New-ActionReg $ctl 'SvcHostSplitThresholdInKB' $ko)
    }
    Add-Reglage fond orange 'rechercheweb' 'Résultats web dans la recherche du menu Démarrer' 'la recherche ne montre plus que tes applis, réglages et fichiers' (New-ActionReg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1)
    if (Test-RegEgal "$ctl\Session Manager\Power" 'HiberbootEnabled' 1) {
        Add-Reglage fond orange 'arretcomplet' 'Démarrage rapide (pour un vrai arrêt complet)' "Windows repart de zéro à chaque allumage, ce qui évite des lenteurs et bugs qui s'accumulent ; l'allumage peut prendre quelques secondes de plus" (New-ActionReg "$ctl\Session Manager\Power" 'HiberbootEnabled' 0)
    }

    if ([Environment]::OSVersion.Version.Build -ge 22621) {  # option officielle de Windows 11 (Paramètres > Affichage > Graphiques)
        $dx = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; $v = "$((Read-Reg $dx 'DirectXUserGlobalSettings').Valeur)"
        if ($v -notmatch 'SwapEffectUpgradeEnable=1') {  # les autres options de cette valeur (HDR auto, VRR) sont gardées
            $v = (($v -replace 'SwapEffectUpgradeEnable=\d;?', '').TrimEnd(';') + ';SwapEffectUpgradeEnable=1;').TrimStart(';')
            Add-Reglage jeux vert 'fenetre' 'Activer les optimisations pour les jeux en fenêtre' 'moins de latence dans les jeux DirectX 10 et 11 en fenêtré ou sans bordure' (New-ActionReg $dx 'DirectXUserGlobalSettings' $v 'String')
        }
    }
    if (Test-RegEgal "$ctl\GraphicsDrivers" 'HwSchMode' 1) { Add-Reglage jeux orange 'hags' 'Activer la planification GPU accélérée' 'la carte graphique gère elle-même sa file d''attente ; annule si un jeu saccade après' (New-ActionReg "$ctl\GraphicsDrivers" 'HwSchMode' 2) }
    $dvr = "$cv\GameDVR"
    if (Test-RegEgal $dvr 'HistoricalCaptureEnabled' 1) { Add-Reglage jeux vert 'dvrfond' "Couper l'enregistrement Xbox permanent en fond" '« Enregistrer ce qui vient de se passer » ne marchera plus' (New-ActionReg $dvr 'HistoricalCaptureEnabled' 0) }
    Add-Reglage jeux orange 'dvr' 'Couper la capture vidéo de la Game Bar' "ne coche pas si tu fais des clips avec Win + Alt + R (AMD et NVIDIA ne sont pas concernés)" @((New-ActionReg $dvr 'AppCaptureEnabled' 0), (New-ActionReg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0))
    if (Test-RegEgal 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 0) { Add-Reglage jeux vert 'modejeu' 'Réactiver le mode Jeu' 'Windows donne la priorité au jeu ouvert' (New-ActionReg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1) }

    Add-Reglage visuel orange 'transparence' 'Couper la transparence' 'moins joli, gain faible' (New-ActionReg "$cv\Themes\Personalize" 'EnableTransparency' 0)
    Add-Reglage visuel orange 'animations' 'Couper les animations des fenêtres' 'Windows paraît plus vif' @((New-ActionReg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String'), (New-ActionReg "$cv\Explorer\Advanced" 'TaskbarAnimations' 0))
}

function Find-Applis {
    $noms = [ordered]@{ 'Clipchamp.Clipchamp' = 'Clipchamp'; 'Microsoft.BingNews' = 'Actualités'; 'Microsoft.BingWeather' = 'Météo'; 'Microsoft.GetHelp' = "Obtenir de l'aide"; 'Microsoft.Getstarted' = 'Astuces'
        'Microsoft.MicrosoftOfficeHub' = 'Microsoft 365 (raccourci, pas Word ni Excel)'; 'Microsoft.MicrosoftSolitaireCollection' = 'Solitaire'; 'Microsoft.MixedReality.Portal' = 'Réalité mixte'; 'Microsoft.People' = 'Contacts'
        'Microsoft.PowerAutomateDesktop' = 'Power Automate'; 'Microsoft.Todos' = 'To Do'; 'Microsoft.WindowsFeedbackHub' = 'Hub de commentaires'; 'Microsoft.WindowsMaps' = 'Cartes'; 'Microsoft.ZuneVideo' = 'Films et TV'
        'Microsoft.YourPhone' = 'Mobile connecté (lien avec ton téléphone)'; 'Microsoft.OutlookForWindows' = 'Outlook (nouveau)'; 'MSTeams' = 'Teams'; 'MicrosoftTeams' = 'Teams (perso)'; 'Microsoft.Copilot' = 'Copilot'
        'Microsoft.549981C3F5F10' = 'Cortana'; 'Microsoft.SkypeApp' = 'Skype'; 'Microsoft.Windows.DevHome' = 'Dev Home'; '7EE7776C.LinkedInforWindows' = 'LinkedIn'
        'Microsoft.GamingApp' = 'Appli Xbox (garde-la si tu as le Game Pass)'; 'Microsoft.BingSearch' = 'Recherche Bing'; 'MicrosoftCorporationII.MicrosoftFamily' = 'Contrôle parental (Family)'; 'MicrosoftCorporationII.QuickAssist' = 'Assistance rapide'
        'Microsoft.Microsoft3DViewer' = 'Visionneuse 3D'; 'Microsoft.MSPaint' = 'Paint 3D (pas Paint)'; 'Microsoft.Print3D' = 'Print 3D'; 'Microsoft.Messaging' = 'Messages'; 'Microsoft.OneConnect' = 'Forfaits mobiles'; 'Microsoft.Wallet' = 'Portefeuille' }
    try { $pk = @(Get-AppxPackage -ErrorAction Stop) } catch { "Applis préinstallées : pas lisibles ($($_.Exception.Message))"; return }
    foreach ($p in $pk | Where-Object { $noms.Contains($_.Name) -or $_.Name -like 'king.com.*' }) {
        $n = if ($noms.Contains($p.Name)) { $noms[$p.Name] } else { $p.Name -replace '^king\.com\.', '' }
        Add-Item2 appli orange "appx:$($p.Name)" $n "ses données locales sont effacées ; réinstallable depuis le Microsoft Store" @{ T = 'appx'; Nom = $p.Name; Complet = $p.PackageFullName; Famille = $p.PackageFamilyName; Lieu = $p.InstallLocation }
    }
}

function Find-Securite {
    'Sécurité :'
    $st = $null; try { $st = Get-MpComputerStatus -ErrorAction Stop } catch {}
    $autres = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | Where-Object displayName -notmatch 'Defender' | ForEach-Object displayName | Sort-Object -Unique)
    if ($autres) { "  Autre antivirus installé : $($autres -join ', '). Deux antivirus ensemble ralentissent le PC : garde-en un seul." }
    $defenderActif = $st -and $st.AntivirusEnabled -and "$($st.AMRunningMode)" -notmatch 'Passive|Not running'
    if (-not $defenderActif) {
        if ($autres) { '  Defender est en veille, c''est normal avec un autre antivirus : je ne change rien.' }
        else { '  ATTENTION : Defender est éteint et je ne vois aucun autre antivirus. Ouvre « Sécurité Windows » pour le rallumer.' }
    } else {
        $ram = ($script:procs | Where-Object { $_.Nom -in 'MsMpEng', 'NisSrv', 'MpDefenderCoreService' } | Measure-Object Ram -Sum).Sum
        "  Defender : actif, $(Taille $ram) de RAM, temps réel $(if ($st.RealTimeProtectionEnabled) { 'oui' } else { 'NON' }), signatures de $($st.AntivirusSignatureAge) jour(s)"
        Add-Garde 'Defender : antivirus'
        if ($st.IsTamperProtected -eq $false) { "  ATTENTION : la protection contre les falsifications est coupée. Seul toi peux la remettre : Sécurité Windows > Protection contre les virus > Gérer les paramètres." }
        if ($st.AntivirusSignatureAge -gt 3) { '  Signatures en retard : lance « Tout mettre à jour ».' }
        $mp = Get-MpPreference
        foreach ($r in @{ N = 'DisableRealtimeMonitoring'; T = 'Rallumer la protection en temps réel' }, @{ N = 'DisableBehaviorMonitoring'; T = 'Rallumer la surveillance des comportements suspects' },
                       @{ N = 'DisableIOAVProtection'; T = "Rallumer l'analyse des téléchargements" }, @{ N = 'DisableScriptScanning'; T = "Rallumer l'analyse des scripts" }) {
            if ($mp.($r.N) -eq $true) { Add-Item2 securite vert "mp:$($r.N)" $r.T 'cette protection est coupée sur ton PC' @{ T = 'mp'; N = $r.N; V = $false; Sur = $true } }
        }
        if (-not $st.RealTimeProtectionEnabled -and $mp.DisableRealtimeMonitoring -ne $true) { '  ATTENTION : la protection en temps réel est éteinte alors que le réglage est bon. Redémarre ; si ça continue, ouvre Sécurité Windows et rallume-la.' }
        if ([int]$mp.PUAProtection -ne 1) { Add-Item2 securite vert 'mp:PUAProtection' 'Bloquer les logiciels indésirables' 'barres de pub et faux optimiseurs cachés dans des installeurs' @{ T = 'mp'; N = 'PUAProtection'; V = 1; Sur = $true } }
        if ([int]$mp.MAPSReporting -eq 0) { Add-Item2 securite vert 'mp:MAPSReporting' 'Protection dans le cloud' 'repère les virus très récents (envoie des infos sur les fichiers suspects à Microsoft)' @{ T = 'mp'; N = 'MAPSReporting'; V = 2; Sur = $true } }
        # Exclusions : un virus s'en ajoute souvent une. Trop large = cochée ; précise = juste montrée.
        $larges = '^[A-Za-z]:\\?\*?$', '^[A-Za-z]:\\(Users|Windows|Program Files|Program Files \(x86\)|ProgramData)(\\\*?)?$', '^[A-Za-z]:\\Users\\[^\\]+(\\\*?)?$', '\\(Temp|Downloads|AppData(\\(Local|Roaming))?)(\\\*?)?$'
        foreach ($e in @($mp.ExclusionPath) | Where-Object { $_ }) {
            $large = [bool]($larges | Where-Object { [Environment]::ExpandEnvironmentVariables($e) -match $_ })
            Add-Item2 securite $(if ($large) { 'vert' } else { 'orange' }) "excl:$e" "Refaire surveiller par Defender : $e" $(if ($large) { "zone très large où un virus peut se cacher : je conseille d'enlever cette exception" } else { "exception en place : coche si ce n'est pas toi qui l'as ajoutée" }) @{ T = 'exclusion'; N = 'ExclusionPath'; V = $e; Sur = $true }
        }
        foreach ($e in @($mp.ExclusionExtension) | Where-Object { $_ }) { Add-Item2 securite $(if ($e -match '^\.?(exe|dll|bat|cmd|ps1|vbs|js|scr|msi)$') { 'vert' } else { 'orange' }) "exclx:$e" "Refaire surveiller par Defender les fichiers $e" 'un virus peut en profiter' @{ T = 'exclusion'; N = 'ExclusionExtension'; V = $e; Sur = $true } }
        foreach ($e in @($mp.ExclusionProcess) | Where-Object { $_ }) { Add-Item2 securite orange "exclp:$e" "Refaire surveiller par Defender le programme : $e" "exception en place : coche si ce n'est pas toi qui l'as ajoutée" @{ T = 'exclusion'; N = 'ExclusionProcess'; V = $e; Sur = $true } }

        # Plus léger sans rien couper : seules les analyses planifiées sont concernées, pas la protection en temps réel.
        $cpu = [int]$mp.ScanAvgCPULoadFactor
        if ($cpu -eq 0 -or $cpu -gt 25) { Add-Item2 defender vert 'mp:cpu' 'Analyses planifiées limitées à environ 25 % du processeur' "au lieu de $(if ($cpu) { "$cpu %" } else { 'sans limite' }) ; l'analyse dure plus longtemps mais vérifie autant" @{ T = 'mp'; N = 'ScanAvgCPULoadFactor'; V = 25 } }
        if ($mp.ScanOnlyIfIdleEnabled -eq $false) { Add-Item2 defender vert 'mp:idle' 'Analyses planifiées seulement quand tu ne fais rien' "pas d'analyse en pleine partie" @{ T = 'mp'; N = 'ScanOnlyIfIdleEnabled'; V = $true } }
        if ($mp.PSObject.Properties['EnableLowCpuPriority'] -and $mp.EnableLowCpuPriority -eq $false) { Add-Item2 defender vert 'mp:prio' 'Analyses planifiées en priorité basse' 'les jeux passent toujours avant' @{ T = 'mp'; N = 'EnableLowCpuPriority'; V = $true } }
    }
    $coupes = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { "$($_.Enabled)" -eq 'False' } | ForEach-Object Name)
    "  Pare-feu : $(if ($coupes) { "COUPÉ sur $($coupes -join ', ')" } else { 'actif' })"
    foreach ($f in $coupes) { Add-Item2 securite $(if ($autres) { 'orange' } else { 'vert' }) "fw:$f" "Rallumer le pare-feu ($f)" $(if ($autres) { 'ton autre antivirus a peut-être le sien : vérifie avant' } else { 'protège contre les connexions venues du réseau' }) @{ T = 'parefeu'; N = $f; Sur = $true } }
    if (Test-RegEgal 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 0) {
        Add-Item2 securite vert 'uac' 'Rallumer la demande de confirmation administrateur (UAC)' "sans elle, n'importe quel programme a tous les droits" @{ T = 'reg'; P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; N = 'EnableLUA'; V = 1; Type = 'DWord'; Sur = $true }
    }
    if (Test-RegEgal 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 1) { "  Intégrité de la mémoire : active. La couper peut donner quelques FPS, mais ça baisse la sécurité : je n'y touche pas." }
    $w = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $sh = Read-Reg $w 'Shell'; $ui = Read-Reg $w 'Userinit'
    if (($sh.Existe -and "$($sh.Valeur)".Trim() -notmatch '(?i)^(.*\\windows\\)?explorer\.exe$') -or ($ui.Existe -and "$($ui.Valeur)".Trim().TrimEnd(',') -notmatch '(?i)^([a-z]:\\windows\\system32\\)?userinit\.exe$')) {
        "  ATTENTION : le démarrage de Windows a été modifié (Shell=$($sh.Valeur) ; Userinit=$($ui.Valeur)). Ça peut être un virus : lance une analyse antivirus complète."
    }
}

# Endroits où un virus se cache pour se relancer. Seulement signalé : à toi (ou à l'antivirus) de juger.
function Find-Cachettes {
    'Cachettes de virus connues :'
    $n = 0
    foreach ($p in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run') {
        foreach ($v in @(Get-NomsReg $p) | Where-Object { $_ }) { $n++; "  À vérifier, lancement caché : $v = $((Read-Reg $p $v).Valeur)" }
    }
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    foreach ($e in @(Get-SousCles $k)) { $d = Read-Reg "$k\$e" 'Debugger'; if ($d.Existe -and $d.Valeur) { $n++; "  À vérifier, $e est remplacé par : $($d.Valeur)" } }
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Windows') {
        $d = Read-Reg $k 'AppInit_DLLs'; if ($d.Existe -and "$($d.Valeur)".Trim()) { $n++; "  À vérifier, chargé dans tous les programmes : $($d.Valeur)" }
    }
    foreach ($c in 'CommandLineEventConsumer', 'ActiveScriptEventConsumer') {
        foreach ($w in Get-CimInstance -Namespace root/subscription -ClassName $c -ErrorAction SilentlyContinue) { $n++; "  À vérifier, script caché dans WMI : $($w.Name) $($w.CommandLineTemplate)" }
    }
    if (-not $n) { '  rien de suspect.' }
}
# Ce qui bride le PC et qu'un logiciel ne doit pas changer tout seul (BIOS, écran, pilotes) : expliqué, pas touché.
# Vitesse annoncée dans la référence d'une barrette (F4-3600C16..., CMK16GX4M2B3200C16, KF436C17BB, BL8G32C16U4B, CP16G4DFRA32A, UD4-3200). 0 = pas trouvée.
function Get-VitesseVendue([string]$ref) {
    $r = $ref.Trim().ToUpper()
    $v = if ($r -match '(?<!\d)(\d{4})C\d{2}') { [int]$Matches[1] } elseif ($r -match '^CM\w*M\d[A-Z](\d{4})C') { [int]$Matches[1] }
         elseif ($r -match '^KF[45](\d{2})[CSR]') { 100 * [int]$Matches[1] } elseif ($r -match '^BL\d*K?\d*G(\d{2})C') { 100 * [int]$Matches[1] }
         elseif ($r -match '^CT\d+G[45]\w*?A(\d{2})\w?$|^CP\d+G[45]\w*?A(\d{2})\w?$') { 100 * [int]"$($Matches[1])$($Matches[2])" } elseif ($r -match 'UD[45]-(\d{4})(?!\d)') { [int]$Matches[1] } else { 0 }
    if ($v -in 32, 3200) { 3200 } elseif ($v -ge 2133 -and $v -le 9600) { $v } else { 0 }
}
# Fréquence actuelle et maximale de chaque écran, à la même définition. Lecture seule.
function Get-Ecrans {
    if (-not ('Jmb.Ecran' -as [type])) {
        Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices;
namespace Jmb { public static class Ecran {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName; public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra; public int dmFields, dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
    public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
    public short dmLogPixels; public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency, dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct DISPLAY_DEVICE { public int cb; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString; public int StateFlags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettingsW(string d, int n, ref DEVMODE m);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplayDevicesW(string d, uint n, ref DISPLAY_DEVICE x, uint f);
  public static string[] Lire() {
    var r = new List<string>();
    for (uint i = 0; i < 32; i++) {
      var x = new DISPLAY_DEVICE(); x.cb = Marshal.SizeOf(x); if (!EnumDisplayDevicesW(null, i, ref x, 0)) break; if ((x.StateFlags & 1) == 0) continue;
      var c = new DEVMODE(); c.dmSize = (short)Marshal.SizeOf(c); if (!EnumDisplaySettingsW(x.DeviceName, -1, ref c)) continue;
      int max = c.dmDisplayFrequency; var m = new DEVMODE(); m.dmSize = (short)Marshal.SizeOf(m);
      for (int n = 0; EnumDisplaySettingsW(x.DeviceName, n, ref m); n++) if (m.dmPelsWidth == c.dmPelsWidth && m.dmPelsHeight == c.dmPelsHeight && (m.dmDisplayFlags & 2) == 0 && m.dmDisplayFrequency > max) max = m.dmDisplayFrequency;
      r.Add(c.dmPelsWidth + "|" + c.dmPelsHeight + "|" + c.dmDisplayFrequency + "|" + max);
    } return r.ToArray(); } } }
'@
    }
    foreach ($l in [Jmb.Ecran]::Lire()) { $a = $l -split '\|'; [pscustomobject]@{ L = [int]$a[0]; H = [int]$a[1]; Hz = [int]$a[2]; Max = [int]$a[3] } }
}
# Ce que l'appli ne peut pas faire à ta place, avec la marche à suivre. Le plus utile d'abord. Lu par Interface.ps1.
$script:conseils = New-Object Collections.ArrayList
function Add-Conseil([string]$id, [string]$titre, [string]$quoi, [string[]]$etapes, [string]$action = '') {
    [void]$script:conseils.Add([pscustomobject]@{ Id = $id; Titre = $titre; Quoi = $quoi; Etapes = $etapes; Action = $action }); "  À faire toi-même : $titre. $quoi"
}
function Find-Materiel {
    "`nMatériel bridé :"
    $portable = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes | Where-Object { $_ -in 8, 9, 10, 11, 14, 30, 31, 32 }).Count -gt 0
    $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | Where-Object { $_.ConfiguredClockSpeed })
    if ($ram) {
        $v = ($ram | Measure-Object ConfiguredClockSpeed -Minimum).Minimum
        # La barrette la plus lente décide : on prend la plus petite des vitesses annoncées.
        $max = ($ram | ForEach-Object { [math]::Max([int]$_.Speed, (Get-VitesseVendue "$($_.PartNumber)")) } | Measure-Object -Minimum).Minimum
        "  RAM : $($ram.Count) barrette(s) à $v MT/s, vendue(s) pour $max"
        if (-not $portable) {
            $cm = "$((Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue).Manufacturer)"
            $touche, $nom = if ($cm -match 'ASUS') { 'Suppr ou F2', 'DOCP, XMP ou EXPO' } elseif ($cm -match 'ASRock') { 'F2 ou Suppr', 'XMP ou EXPO' } elseif ($cm -match 'HP|Hewlett') { 'F10', 'XMP' } elseif ($cm -match 'Dell|Lenovo') { 'F2', 'XMP' } else { 'Suppr', 'XMP ou EXPO' }
            $etapes = @("Prends cet écran en photo : l'appli ne sera plus là pendant le réglage.", "Appuie sur le bouton jaune : ton PC redémarre dans le BIOS. Sinon, redémarre et appuie plusieurs fois sur $touche.",
                "Cherche « $nom » (souvent dès la première page) et active le profil proposé.", "Enregistre et quitte avec F10. Si le PC ne démarre plus, éteins-le et rallume-le : il revient aux réglages d'avant tout seul, le plus souvent.")
            if ($cm -match 'HP|Hewlett|Dell|Lenovo|Acer') { $etapes += 'Sur un PC de marque comme le tien, ce réglage est parfois absent : dans ce cas, ne change rien.' }
            $bl = try { (Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop).ProtectionStatus } catch {}
            if ("$bl" -eq 'On') { $etapes = @("Ton disque est chiffré : note d'abord ta clé de récupération (aka.ms/myrecoverykey), Windows peut la demander au redémarrage.") + $etapes }
            if ($max -gt $v + 50) { Add-Conseil 'ram' 'Ta RAM tourne au ralenti' "$v au lieu de $max. Souvent plus utile pour les jeux que tout le reste." $etapes 'bios' }
            elseif ($v -in 2133, 2400, 2666, 4800) { Add-Conseil 'ram' 'Ta RAM est peut-être au ralenti' "$v, c'est une vitesse de base. Vérifie celle écrite sur les barrettes ou sur ta facture." (@("Regarde la vitesse écrite sur tes barrettes ou ta facture. Si c'est $v, ne change rien.") + $etapes) 'bios' }
        }
    }
    try {
        foreach ($e in Get-Ecrans) {
            "  Écran $($e.L) x $($e.H) : $($e.Hz) Hz, maximum $($e.Max) Hz"
            if ($e.Hz -gt 1 -and $e.Max -ge $e.Hz + 10) {
                Add-Conseil "ecran$($e.Max)" "Ton écran est bloqué à $($e.Hz) Hz" "Il peut monter à $($e.Max) Hz : l'image sera bien plus fluide." @('Appuie sur le bouton jaune : les réglages de Windows s''ouvrent.', 'Si tu as plusieurs écrans, choisis le bon en haut de la page.', "Descends jusqu'à « Choisir une fréquence d'actualisation » et prends $($e.Max) Hz.", 'Si l''image disparaît, ne touche à rien : Windows revient en arrière tout seul après 15 secondes.') 'affichage'
            }
        }
    } catch { "  Écrans : pas lus ($($_.Exception.Message))" }
    $sys = try { Get-Partition -DriveLetter $env:SystemDrive[0] -ErrorAction Stop | Get-Disk -ErrorAction Stop | Get-PhysicalDisk -ErrorAction Stop } catch {}
    if ("$(@($sys)[0].MediaType)" -eq 'HDD') { Add-Conseil 'hdd' 'Windows est sur un vieux type de disque' 'Un SSD changerait tout : démarrage, ouverture des jeux, chargements.' @('Achète un SSD (500 Go au moins), au format accepté par ton PC.', 'Fais copier Windows dessus, ou réinstalle-le.', 'Garde ton disque actuel pour stocker tes fichiers.') }
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction SilentlyContinue
    if ($c.Size -and $c.FreeSpace / $c.Size -lt 0.1) { Add-Conseil 'plein' 'Ton disque est presque plein' "Il reste $(Taille $c.FreeSpace) : ça ralentit Windows." @('Appuie sur le bouton jaune : l''appli cherche tes plus gros fichiers.', 'Coche ceux dont tu n''as plus besoin : ils vont à la corbeille.', 'Vide la corbeille pour récupérer la place.') 'gros' }
    if ($ram.Count -eq 1 -and @(Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | Where-Object MemoryDevices -gt 1).Count) { Add-Conseil 'barrette' 'Tu as une seule barrette de RAM' 'En mettre deux identiques accélère nettement beaucoup de jeux.' @('Regarde la référence de ta barrette (écrite dessus).', 'Achète la même, ou un lot de deux.', 'Installe-les dans les emplacements conseillés par la notice de ta carte mère.') }
    foreach ($d in Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -notin 22, 45 } | Select-Object -First 10) { "  Pilote en erreur (code $($d.ConfigManagerErrorCode)) : $(if ($d.Name) { $d.Name } else { $d.DeviceID })" }
    if (-not $script:conseils.Count) { '  rien à faire.' }
}

function Start-Scan {
    $etat = if (Test-Path $fEtat) { Import-Clixml $fEtat }
    $script:dejaCoupes = @($etat.Faits | Where-Object { $_ } | ForEach-Object Id)
    $m = Get-Mesure; $avant = $null
    Show-Mesure $m 'Maintenant'
    if ($etat.Mesure) {
        Show-Mesure $etat.Mesure 'Avant le Turbo'
        if ($m.Allume -lt $etat.Date) { "  Redémarre pour voir le vrai résultat." }
        else {
            $avant = $etat.Mesure
            '  Gain : {0} de RAM, {1} processus' -f $(if ($etat.Mesure.Ram -ge $m.Ram) { Taille ($etat.Mesure.Ram - $m.Ram) } else { "aucun ($(Taille ($m.Ram - $etat.Mesure.Ram)) de plus)" }), ($etat.Mesure.Processus - $m.Processus)
            '  (compare avec les mêmes applis ouvertes, sinon ça ne veut rien dire)'
        }
    }
    Pct 10
    $script:procs = @(Get-Process | ForEach-Object { [pscustomobject]@{ Nom = $_.ProcessName; Path = $(try { $_.Path } catch {}); Ram = $_.WorkingSet64 } })
    "`nCe qui prend le plus de RAM :"
    $script:procs | Group-Object Nom | ForEach-Object { [pscustomobject]@{ N = $_.Name; C = $_.Count; R = ($_.Group | Measure-Object Ram -Sum).Sum } } | Sort-Object R -Descending | Select-Object -First 12 |
        ForEach-Object { '  {0,-32} {1,9}   ({2} processus)' -f $_.N, (Taille $_.R), $_.C }
    ''
    $etapes = @(@('Find-Securite', 25), @('Find-Cachettes', 32), @('Find-Materiel', 38), @('Find-Demarrage', 50), @('Find-Services', 65), @('Find-Taches', 80), @('Find-Windows', 88), @('Find-Applis', 96))
    foreach ($e in $etapes) {
        try { & $e[0] } catch { "  $($e[0]) : partie sautée ($($_.Exception.Message))" }  # une partie illisible n'empêche pas le reste
        Pct $e[1]
    }
    if ($script:gardes.Count) { "`nGardé exprès ($($script:gardes.Count)) :"; $script:gardes | Sort-Object | ForEach-Object { "  $_" } }
    $rang = @{ vert = 0; orange = 1 }
    [pscustomobject]@{ Mesure = $m; Avant = $avant; Conseils = @($script:conseils); Items = @($script:items | Sort-Object Groupe, { $rang[$_.Niveau] }, { -$_.Ram }, Texte) } | Export-Clixml $fScan -Depth 6 -Encoding UTF8
    "`n$($script:items.Count) élément(s) trouvé(s), rien n'a été changé."
}

function Start-Mesurer {
    $etat = Import-Clixml $fEtat; Pct 30
    $m = Get-Mesure; Show-Mesure $etat.Mesure 'Avant le Turbo'; Show-Mesure $m 'Maintenant'
    [pscustomobject]@{ Mesure = $m; Avant = $etat.Mesure } | Export-Clixml (Join-Path $dossier 'mesure.xml') -Depth 4 -Encoding UTF8
}

# ================= APPLIQUER / ANNULER =================
function Set-ServiceMode([string]$s, [string]$mode) { $r = & sc.exe config $s start= $mode 2>&1; if ($LASTEXITCODE) { throw "refusé par Windows ($LASTEXITCODE)" } }
function Get-Avant($a) {
    switch ($a.T) {
        'reg' { Read-Reg $a.P $a.N }
        'service' {
            $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$($a.S)"; $s = Read-Reg $k 'Start'
            if (-not $s.Existe) { throw 'service introuvable' }
            $mode = switch ([int]$s.Valeur) { 2 { if (Test-RegEgal $k 'DelayedAutostart' 1) { 'delayed-auto' } else { 'auto' } } 3 { 'demand' } 4 { 'disabled' } default { throw 'service système : pas touché' } }
            @{ Mode = $mode }
        }
        'mp' { @{ Valeur = (Get-MpPreference).($a.N) } }
        default { @{} }
    }
}
# Dernier contrôle avant d'agir : choix.xml ou etat.xml modifié par un autre programme ne peut servir qu'à ce que le Turbo sait faire,
# et jamais à couper une protection. $retour = on annule.
function Assert-Action($a, $avant, [bool]$retour) {
    $ok = switch ("$($a.T)") {
        'reg' {
            $p = "$($a.P)"
            $exacts = @{ 'HKLM:\SYSTEM\CurrentControlSet\Control|SvcHostSplitThresholdInKB' = '^\d{7,10}$'; 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power|HiberbootEnabled' = '^0$'
                         'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers|HwSchMode' = '^2$'; 'HKCU:\Software\Policies\Microsoft\Windows\Explorer|DisableSearchBoxSuggestions' = '^1$'
                         'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences|DirectXUserGlobalSettings' = '^(\w+=\w+;)+$' }
            $forme = $exacts["$p|$($a.N)"]
            if ($p -match '[\\/]\.\.?([\\/]|$)') { $false }
            elseif ($forme) { "$($a.V)" -match $forme }
            elseif ($p -eq 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System') { $a.N -eq 'EnableLUA' -and "$($a.V)" -eq '1' -and -not $retour }
            else {
                $permis = @(
                    '^HK(CU|LM):\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\(Run|Run32|StartupFolder)$', '^HKCU:\\Software\\Classes\\Local Settings\\Software\\Microsoft\\Windows\\CurrentVersion\\AppModel\\SystemAppData\\[^\\]+\\[^\\]+$'
                    '^HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\(ContentDeliveryManager|AdvertisingInfo|GameDVR|Themes\\Personalize|Explorer\\Advanced)$', '^HKCU:\\(System\\GameConfigStore|Software\\Microsoft\\GameBar|Control Panel\\Desktop\\WindowMetrics)$'
                )
                $politiques = @{ 'Windows\DataCollection' = 'AllowTelemetry'; 'Dsh' = 'AllowNewsAndInterests'; 'Edge' = 'StartupBoostEnabled', 'BackgroundModeEnabled'; 'Windows\DeliveryOptimization' = 'DODownloadMode'; 'Windows\AppPrivacy' = 'LetAppsRunInBackground' }
                [bool]($permis | Where-Object { $p -match $_ }) -or ($p -like 'HKLM:\SOFTWARE\Policies\Microsoft\*' -and $a.N -in @($politiques[$p.Substring(34)]))
            }
        }
        'service' {
            $mode = if ($retour) { $avant.Mode } else { $a.M }
            "$($a.S)" -match '^[\w .()$-]+$' -and $mode -in 'auto', 'delayed-auto', 'demand', 'disabled' -and
            ($retour -or ($a.S -notmatch '^(WinDefend|WdNisSvc|MDCoreSvc|Sense|SecurityHealthService|wscsvc|mpssvc|BFE|wuauserv|UsoSvc|BITS|CryptSvc|TrustedInstaller|EventLog|RpcSs|Audiosrv|Dhcp|Dnscache)$' -and (Get-Tri "$($a.S)").N -ne 'rouge'))
        }
        'tache' { $retour -or ($a.P -notmatch '^\\Microsoft\\Windows\\(Windows Defender|WindowsUpdate|UpdateOrchestrator)\\' -and (Get-Tri "$($a.N)").N -ne 'rouge') }
        'mp' {
            if ($retour) { $a.N -in 'ScanAvgCPULoadFactor', 'ScanOnlyIfIdleEnabled', 'EnableLowCpuPriority' }
            else { "$($a.N)=$($a.V)" -in 'DisableRealtimeMonitoring=False', 'DisableBehaviorMonitoring=False', 'DisableIOAVProtection=False', 'DisableScriptScanning=False', 'PUAProtection=1', 'MAPSReporting=2', 'ScanAvgCPULoadFactor=25', 'ScanOnlyIfIdleEnabled=True', 'EnableLowCpuPriority=True' }
        }
        'exclusion' { -not $retour -and $a.N -in 'ExclusionPath', 'ExclusionExtension', 'ExclusionProcess' }
        'parefeu' { -not $retour -and $a.N -in 'Domain', 'Private', 'Public' }
        'appx' { -not $retour -or ("$($a.Lieu)" -match '^[A-Za-z]:\\(Program Files\\WindowsApps|Windows\\SystemApps)\\[^\\]+$') }
        default { $false }
    }
    if (-not $ok) { throw 'refusé par sécurité : réglage inattendu' }
}
function Invoke-Action($a) {
    Assert-Action $a $null $false
    switch ($a.T) {
        'reg' { Write-Reg $a.P $a.N $a.V $a.Type }
        'service' { Set-ServiceMode $a.S $a.M }
        'tache' { $null = Disable-ScheduledTask -TaskName $a.N -TaskPath $a.P -ErrorAction Stop }
        'appx' { Remove-AppxPackage -Package $a.Complet -ErrorAction Stop }
        'mp' {
            $x = @{ $a.N = $a.V }; Set-MpPreference @x -ErrorAction Stop
            if ("$((Get-MpPreference).($a.N))" -ne "$($a.V)") { throw 'Windows a refusé : règle-le dans « Sécurité Windows »' }
        }
        'exclusion' { $x = @{ $a.N = $a.V }; Remove-MpPreference @x -ErrorAction Stop }
        'parefeu' { Set-NetFirewallProfile -Name $a.N -Enabled True -ErrorAction Stop }
        default { throw "action inconnue : $($a.T)" }
    }
}
function Undo-Action($a, $avant) {
    Assert-Action $a $avant $true
    switch ($a.T) {
        'reg' { if ($avant.Existe) { Write-Reg $a.P $a.N $avant.Valeur $avant.Type } else { Remove-Reg $a.P $a.N } }
        'service' { Set-ServiceMode $a.S $avant.Mode }
        'tache' { $null = Enable-ScheduledTask -TaskName $a.N -TaskPath $a.P -ErrorAction Stop }
        'mp' { $x = @{ $a.N = $avant.Valeur }; Set-MpPreference @x -ErrorAction Stop }
        'appx' {
            $manif = "$($a.Lieu)\AppxManifest.xml"
            if (-not (Test-Path -LiteralPath $manif)) { throw 'réinstalle-la depuis le Microsoft Store' }
            Add-AppxPackage -DisableDevelopmentMode -Register $manif -ErrorAction Stop
        }
    }
}
function Save-Etat($etat) {  # écrit à côté puis remplace : une coupure de courant ne peut pas abîmer la sauvegarde
    $etat | Export-Clixml "$fEtat.tmp" -Depth 6 -Encoding UTF8
    Move-Item -LiteralPath "$fEtat.tmp" -Destination $fEtat -Force
}
function New-PointRestauration {
    'Point de restauration Windows...'
    $j = Start-Job {
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'; $n = 'SystemRestorePointCreationFrequency'
        $avant = (Get-ItemProperty $k -Name $n -ErrorAction SilentlyContinue).$n
        try {  # Windows n'en accepte qu'un par 24 h : limite levée juste le temps de le créer
            New-ItemProperty $k -Name $n -Value 0 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Checkpoint-Computer -Description 'Jmb Optimizer : avant le Turbo' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; 'ok'
        } catch { $_.Exception.Message }
        finally { if ($null -eq $avant) { Remove-ItemProperty $k -Name $n -ErrorAction SilentlyContinue } else { Set-ItemProperty $k -Name $n -Value $avant } }
    }
    $r = if (Wait-Job $j -Timeout 180) { "$(Receive-Job $j -ErrorAction SilentlyContinue | Select-Object -Last 1)" } else { 'trop long' }
    Remove-Job $j -Force -ErrorAction SilentlyContinue
    if ($r -eq 'ok') { '  créé.' } else { "  pas créé ($r). La sauvegarde de Jmb Optimizer suffit pour « Annuler le Turbo »." }
}
function Start-Appliquer {
    $choix = @(Import-Clixml $fChoix); Remove-Item $fChoix -ErrorAction SilentlyContinue
    if (-not $choix) { 'Rien à faire.'; return }
    $etat = if (Test-Path $fEtat) { Import-Clixml $fEtat }  # illisible = erreur : on s'arrête plutôt que d'écraser la sauvegarde
    $faits = New-Object Collections.ArrayList; foreach ($f in @($etat.Faits)) { if ($f) { [void]$faits.Add($f) } }
    $mesure = if ($etat.Mesure) { $etat.Mesure } else { Get-Mesure }
    New-PointRestauration; Pct 15
    $ok = 0; $rates = 0; $i = 0
    foreach ($c in $choix) {
        if (Test-Path -LiteralPath "$PSScriptRoot\arret.flag") { "Arrêté à ta demande : $($choix.Count - $i) réglage(s) pas faits."; break }  # « Arrêter » dans l'appli
        $err = $null
        foreach ($a in @($c.Actions)) {
            $f = $null
            try {
                $f = [pscustomobject]@{ Id = $c.Id; Texte = $c.Texte; Action = $a; Avant = (Get-Avant $a) }
                [void]$faits.Add($f)
                Save-Etat ([pscustomobject]@{ Date = Get-Date; Mesure = $mesure; Faits = @($faits) })  # l'ancien réglage est sauvé avant de toucher
                Invoke-Action $a
            } catch {
                $err = $_.Exception.Message
                if ($f -and $faits.Contains($f)) { $faits.Remove($f) }
            }
        }
        if ($err) { $rates++; "  Pas pu : $($c.Texte) ($err)" } else { $ok++; "  Fait : $($c.Texte)" }
        $i++; Pct (15 + [int](84 * $i / $choix.Count))
    }
    if ($faits.Count) { Save-Etat ([pscustomobject]@{ Date = Get-Date; Mesure = $mesure; Faits = @($faits) }) } else { Remove-Item $fEtat -ErrorAction SilentlyContinue }
    "`n=== Turbo : $ok réglage(s) fait(s)$(if ($rates) { ", $rates refusé(s)" }). Redémarre le PC, puis reclique sur TURBO pour voir l'avant / après. ==="
}
function Start-Annuler {
    if (-not (Test-Path $fEtat)) { 'Aucun Turbo à annuler.'; return }
    $etat = Import-Clixml $fEtat; $faits = @($etat.Faits); $restent = New-Object Collections.ArrayList; $n = 0; $i = 0
    for ($k = $faits.Count - 1; $k -ge 0; $k--) {  # du plus récent au plus ancien : on finit sur le réglage d'origine
        $f = $faits[$k]
        if ($f.Action.Sur) { "  Gardé pour ta sécurité : $($f.Texte)" }
        else { try { Undo-Action $f.Action $f.Avant; $n++; if ($dernier -ne $f.Texte) { "  Remis : $($f.Texte)" }; $dernier = $f.Texte } catch { [void]$restent.Insert(0, $f); "  Pas pu : $($f.Texte) ($($_.Exception.Message))" } }
        $i++; Pct ([int](99 * $i / $faits.Count))
    }
    if ($restent.Count) { Save-Etat ([pscustomobject]@{ Date = $etat.Date; Mesure = $etat.Mesure; Faits = @($restent) }) } else { Remove-Item $fEtat }
    "`n=== Turbo annulé : $n réglage(s) remis$(if ($restent.Count) { ", $($restent.Count) à refaire à la main" }). Redémarre le PC. ==="
}

$null = New-Item $dossier -ItemType Directory -Force
$journal = Join-Path $dossier 'journal-turbo.txt'
if ((Get-Item $journal -ErrorAction SilentlyContinue).Length -gt 1MB) { Remove-Item $journal }
try { Start-Transcript $journal -Append | Out-Null } catch {}
$code = 0
try { switch ($Mode) { 'Scan' { Start-Scan } 'Appliquer' { Start-Appliquer } 'Annuler' { Start-Annuler } 'Mesure' { Start-Mesurer } } }
catch { "ERREUR : $($_.Exception.Message)"; $code = 1 }
try { Stop-Transcript | Out-Null } catch {}
exit $code
