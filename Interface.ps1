# Appli « Jmb Optimizer » en WPF (intégré à Windows, rien à installer). Le travail est fait par Nettoyage.ps1, dont la sortie s'affiche en direct.
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    try { Start-Process powershell -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`"" } catch {}  # UAC refusé : on ne fait rien
    exit
}
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$dir = $PSScriptRoot

# Options de « NETTOYER » : "id|libellé" (id = ce que comprend Nettoyage.ps1 -Choix). I = icône Segoe MDL2.
$groupes = @(
    @{ T = 'Nettoyage'; I = '&#xE74D;'; L = 'temp|Fichiers temporaires', 'navig|Caches des navigateurs et de Discord', 'crash|Rapports de plantage',
        "minia|Miniatures de l'explorateur", 'logs|Journaux Windows', "amd|Restes d'installation AMD", 'wu|Téléchargements Windows Update',
        'corbeille|Vider la corbeille', 'cookies|Cookies (te déconnecte des sites)' }
    @{ T = 'Optimisation'; I = '&#xE945;'; L = 'dism|Composants Windows obsolètes (lent)', 'optim|Optimiser les SSD (TRIM)', 'sfc|Réparer les fichiers Windows (sfc, très lent)' }
    @{ T = 'Mises à jour'; I = '&#xE964;'; L = 'pilotes|Vérifier Windows Update et les pilotes', 'logiciels|Vérifier les logiciels (winget)' }
    @{ T = 'Sécurité et santé'; I = '&#xEA18;'; L = 'antivirus|Analyse antivirus rapide', 'sante|Santé des disques, place libre, redémarrage' }
    @{ T = 'Internet'; I = '&#xE774;'; L = 'dns|Tester les 20 DNS', 'dnsauto|Passer sur le DNS le plus rapide' }
)
$decoches = 'cookies', 'sfc', 'logiciels', 'dns', 'dnsauto'  # ce qui change des réglages, te déconnecte ou est très long : à activer toi-même
# ANALYSER regarde tout ce qui se mesure sans rien changer. Installer passe toujours par « Tout mettre à jour » (tu choisis quoi).
$analyse = 'temp,navig,crash,minia,logs,amd,pilotes,dns,logiciels,sante'

$cartes = foreach ($g in $groupes) {
    $lignes = foreach ($l in $g.L) {
        $id, $texte = $l -split '\|', 2
        "<CheckBox Name=`"opt_$id`" Style=`"{StaticResource Toggle}`" IsChecked=`"$($id -notin $decoches)`" Content=`"$([Security.SecurityElement]::Escape($texte))`"/>"
    }
    @"
<Border Style="{StaticResource Card}"><StackPanel>
  <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
    <Border Width="34" Height="34" CornerRadius="10" Background="#14301F">
      <TextBlock FontFamily="Segoe MDL2 Assets" Text="$($g.I)" FontSize="16" Foreground="#4ADE80" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
    <TextBlock Text="$($g.T)" FontSize="16" FontWeight="SemiBold" Margin="12,0,0,0" VerticalAlignment="Center"/>
  </StackPanel>
  $($lignes -join "`n  ")
</StackPanel></Border>
"@
}

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Jmb Optimizer" Width="1240" Height="800" WindowStartupLocation="CenterScreen" ResizeMode="CanMinimize"
        Background="#0E1116" Foreground="#E6EDF3" FontFamily="Segoe UI" FontSize="14" BorderBrush="#222A35" BorderThickness="1">
  <WindowChrome.WindowChrome><WindowChrome CaptionHeight="46" GlassFrameThickness="0" ResizeBorderThickness="0" CornerRadius="0"/></WindowChrome.WindowChrome>
  <Window.Resources>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#161B22"/><Setter Property="CornerRadius" Value="16"/><Setter Property="Padding" Value="18,14"/>
      <Setter Property="Margin" Value="0,0,0,14"/><Setter Property="BorderBrush" Value="#222A35"/><Setter Property="BorderThickness" Value="1"/>
    </Style>
    <Style x:Key="Muted" TargetType="TextBlock"><Setter Property="Foreground" Value="#8B95A7"/><Setter Property="FontSize" Value="13"/></Style>
    <Style x:Key="Toggle" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#C9D1DC"/><Setter Property="Margin" Value="0,5"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <DockPanel Background="Transparent">
          <Border x:Name="Track" DockPanel.Dock="Right" Width="40" Height="22" CornerRadius="11" Background="#2A3240" Margin="12,0,0,0">
            <Ellipse x:Name="Knob" Width="16" Height="16" Fill="#8B95A7" HorizontalAlignment="Left" Margin="3,0,0,0">
              <Ellipse.RenderTransform><TranslateTransform/></Ellipse.RenderTransform></Ellipse>
          </Border>
          <ContentPresenter VerticalAlignment="Center"/>
        </DockPanel>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True">
            <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="Knob" Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.X)" To="18" Duration="0:0:0.15"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
            <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="Knob" Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.X)" To="0" Duration="0:0:0.15"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
            <Setter TargetName="Track" Property="Background" Value="#4ADE80"/><Setter TargetName="Knob" Property="Fill" Value="#0E1116"/>
          </Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#FFFFFF"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#E6EDF3"/><Setter Property="Background" Value="#1F2630"/><Setter Property="Padding" Value="14,9"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,8,8"/><Setter Property="FontSize" Value="13"/><Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="10" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.85"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Pill" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Height" Value="52"/><Setter Property="FontSize" Value="16"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="Margin" Value="0,0,0,10"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="26">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.88"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Chrome" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="Transparent"/><Setter Property="FontFamily" Value="Segoe MDL2 Assets"/><Setter Property="FontSize" Value="10"/>
      <Setter Property="Padding" Value="16,10"/><Setter Property="Margin" Value="0"/><Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
    </Style>
    <Style x:Key="TileVal" TargetType="TextBlock"><Setter Property="FontSize" Value="22"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="Text" Value="—"/><Setter Property="TextTrimming" Value="CharacterEllipsis"/></Style>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions><RowDefinition Height="46"/><RowDefinition Height="*"/></Grid.RowDefinitions>

    <!-- Barre de titre -->
    <DockPanel Margin="18,0,0,0">
      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
        <Button Name="Maj" Style="{StaticResource Btn}" Visibility="Collapsed" Margin="0,0,10,0" Padding="14,5" Background="#4ADE80" Foreground="#0E1116"
                FontWeight="Bold" WindowChrome.IsHitTestVisibleInChrome="True" VerticalAlignment="Center"/>
        <Button Name="Min" Style="{StaticResource Chrome}" Content="&#xE921;" ToolTip="Réduire"/>
        <Button Name="Close" Style="{StaticResource Chrome}" Content="&#xE8BB;" ToolTip="Fermer"/>
      </StackPanel>
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
        <TextBlock FontFamily="Segoe MDL2 Assets" Text="&#xE945;" Foreground="#4ADE80" FontSize="16" VerticalAlignment="Center"/>
        <TextBlock Text="Jmb Optimizer" FontWeight="SemiBold" Margin="10,0,0,0" VerticalAlignment="Center"/>
        <TextBlock Name="Version" Style="{StaticResource Muted}" FontSize="12" Margin="8,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
    </DockPanel>

    <Grid Grid.Row="1" Margin="22,6,22,22">
      <Grid.ColumnDefinitions><ColumnDefinition Width="340"/><ColumnDefinition Width="22"/><ColumnDefinition Width="*"/><ColumnDefinition Width="22"/><ColumnDefinition Width="400"/></Grid.ColumnDefinitions>

      <!-- Colonne 1 : santé, boutons, boost, PC -->
      <StackPanel>
        <Border Style="{StaticResource Card}" Padding="22,20"><StackPanel>
          <Grid Width="210" Height="210" Margin="0,0,0,18">
            <Ellipse Stroke="#222A35" StrokeThickness="14"/>
            <Ellipse Name="Ring" Stroke="#4ADE80" StrokeThickness="14" StrokeDashArray="0 1000" StrokeDashCap="Round" RenderTransformOrigin="0.5,0.5">
              <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
            <Ellipse Name="Spinner" Margin="-8" Stroke="#4ADE80" StrokeThickness="3" StrokeDashArray="1 5" Opacity="0.6" Visibility="Collapsed" RenderTransformOrigin="0.5,0.5">
              <Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform>
              <Ellipse.Triggers><EventTrigger RoutedEvent="Loaded"><BeginStoryboard><Storyboard>
                <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:2.5" RepeatBehavior="Forever"/>
              </Storyboard></BeginStoryboard></EventTrigger></Ellipse.Triggers></Ellipse>
            <StackPanel VerticalAlignment="Center">
              <TextBlock Name="Score" Text="?" FontSize="56" FontWeight="Bold" HorizontalAlignment="Center"/>
              <TextBlock Name="ScoreLabel" Text="Lance une analyse" Style="{StaticResource Muted}" HorizontalAlignment="Center"/>
            </StackPanel>
          </Grid>
          <Button Name="Analyse" Style="{StaticResource Pill}" Content="ANALYSER" Background="#4ADE80" Foreground="#0E1116"/>
          <Button Name="Lancer" Style="{StaticResource Pill}" Content="NETTOYER ET OPTIMISER" Background="Transparent" Foreground="#4ADE80" BorderBrush="#4ADE80" BorderThickness="2"/>          <TextBlock Name="Status" Text="Analyser ne change rien : c'est un aperçu." Style="{StaticResource Muted}" TextWrapping="Wrap" TextAlignment="Center"/>
        </StackPanel></Border>

        <Border Style="{StaticResource Card}"><DockPanel>
          <CheckBox Name="Boost" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
          <StackPanel>
            <TextBlock Text="Mode Boost" FontSize="16" FontWeight="SemiBold"/>
            <TextBlock Name="BoostInfo" Style="{StaticResource Muted}" TextWrapping="Wrap"/>
          </StackPanel>
        </DockPanel></Border>

        <Border Style="{StaticResource Card}"><StackPanel>
          <TextBlock Text="Ton PC" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,6"/>
          <TextBlock Name="Cpu" Style="{StaticResource Muted}" Margin="0,2"/>
          <TextBlock Name="Gpu" Style="{StaticResource Muted}" Margin="0,2"/>
          <TextBlock Name="Ram" Style="{StaticResource Muted}" Margin="0,2"/>
          <TextBlock Name="Disk" Style="{StaticResource Muted}" Margin="0,2"/>
        </StackPanel></Border>
      </StackPanel>

      <!-- Colonne 2 : options de NETTOYER -->
      <DockPanel Grid.Column="2">
        <StackPanel DockPanel.Dock="Top" Margin="2,0,0,12">
          <TextBlock Text="Ton PC, propre et rapide" FontSize="26" FontWeight="Bold"/>
          <TextBlock Text="Choisis ce que fait « Nettoyer et optimiser »." Style="{StaticResource Muted}" FontSize="14"/>
        </StackPanel>
        <ScrollViewer VerticalScrollBarVisibility="Hidden"><StackPanel>
$($cartes -join "`n")
        </StackPanel></ScrollViewer>
      </DockPanel>

      <!-- Colonne 3 : résultats et activité -->
      <DockPanel Grid.Column="4">
        <UniformGrid DockPanel.Dock="Top" Columns="2" Margin="-6,0,-6,8">
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="Fichiers inutiles" Style="{StaticResource Muted}"/><TextBlock Name="TJunk" Style="{StaticResource TileVal}"/></StackPanel></Border>
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="Mises à jour" Style="{StaticResource Muted}"/><TextBlock Name="TDrv" Style="{StaticResource TileVal}"/></StackPanel></Border>
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="DNS le plus rapide" Style="{StaticResource Muted}"/><TextBlock Name="TDns" Style="{StaticResource TileVal}" FontSize="17"/></StackPanel></Border>
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="Menaces" Style="{StaticResource Muted}"/><TextBlock Name="TVir" Style="{StaticResource TileVal}"/></StackPanel></Border>
        </UniformGrid>
        <Button Name="ToutMaj" DockPanel.Dock="Top" Style="{StaticResource Pill}" Content="TOUT METTRE À JOUR" Height="44" FontSize="14" Margin="0,0,0,14"
                Background="Transparent" Foreground="#4ADE80" BorderBrush="#4ADE80" BorderThickness="2"
                ToolTip="Montre les mises à jour Windows, pilotes et logiciels avec leur poids : tu coches ce que tu veux installer."/>
        <Button Name="Turbo" DockPanel.Dock="Top" Style="{StaticResource Pill}" Content="TURBO" Height="44" FontSize="14" Margin="0,0,0,14" Background="#4ADE80" Foreground="#0E1116"
                ToolTip="Analyse tout ce qui se lance avec Windows (Defender compris) et te laisse choisir quoi couper. Rien ne change sans ton accord."/>
        <WrapPanel DockPanel.Dock="Bottom" Margin="0,12,0,0">
          <Button Name="Desinstaller" Style="{StaticResource Btn}" Content="Désinstaller proprement"/>
          <Button Name="GrosFichiers" Style="{StaticResource Btn}" Content="Gros fichiers"/>
          <Button Name="Demarrage" Style="{StaticResource Btn}" Content="Programmes au démarrage"/>
          <Button Name="AnnulerTurbo" Style="{StaticResource Btn}" Content="Annuler le Turbo" Visibility="Collapsed"/>
          <Button Name="Journal" Style="{StaticResource Btn}" Content="Voir le journal"/>
        </WrapPanel>
        <Border Style="{StaticResource Card}" Margin="0" Padding="14,12"><DockPanel>
          <TextBlock DockPanel.Dock="Top" Text="Activité" FontWeight="SemiBold" Margin="0,0,0,8"/>
          <TextBox Name="Log" IsReadOnly="True" Background="Transparent" BorderThickness="0" Foreground="#9FB0C3" FontFamily="Cascadia Mono, Consolas"
                   FontSize="12" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Text="Prêt."/>
        </DockPanel></Border>
      </DockPanel>
    </Grid>
  </Grid>
</Window>
"@

$win = [Windows.Markup.XamlReader]::Parse($xaml)
# OnLoad : l'icône est lue puis le fichier relâché ; sinon il reste verrouillé et la mise à jour ne peut pas le remplacer.
if (Test-Path "$dir\icone.ico") { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]"$dir\icone.ico", 'None', 'OnLoad') }
$el = @{}
foreach ($n in 'Maj', 'Version', 'Min', 'Close', 'Ring', 'Spinner', 'Score', 'ScoreLabel', 'Analyse', 'Lancer', 'ToutMaj', 'Status', 'Boost', 'BoostInfo', 'Cpu', 'Gpu', 'Ram', 'Disk',
               'TJunk', 'TDrv', 'TDns', 'TVir', 'Demarrage', 'Desinstaller', 'GrosFichiers', 'Journal', 'Log', 'Turbo', 'AnnulerTurbo') { $el[$n] = $win.FindName($n) }
$cases = foreach ($g in $groupes) { foreach ($l in $g.L) { $win.FindName('opt_' + ($l -split '\|')[0]) } }
$couleur = { param($hex) (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) }

# --- Infos du PC
$el.Cpu.Text = 'Processeur : ' + ((Get-CimInstance Win32_Processor).Name -replace '\s+\d+-Core Processor', '').Trim()
$el.Gpu.Text = 'Carte graphique : ' + (Get-CimInstance Win32_VideoController | Where-Object Name -notmatch 'Parsec|Virtual|Basic|Remote' | Select-Object -First 1).Name
$el.Ram.Text = 'Mémoire : {0} Go' -f [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
$c = Get-Volume C
$el.Disk.Text = 'Disque C : {0:N0} Go libres sur {1:N0} Go' -f ($c.SizeRemaining / 1GB), ($c.Size / 1GB)

# --- Mode Boost : mode d'alimentation « Performances optimales » (ou « Haute performance »), sinon « Utilisation normale ».
$plans = powercfg /list
$normal = '381b4222-f694-41f0-9685-ff5bb260df2e'
$boostGuid = ($plans | Select-String '([0-9a-f-]{36})\s+\((Performances optimales|Ultimate Performance)\)' | Select-Object -First 1).Matches.Groups[1].Value
if (-not $boostGuid) { $boostGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }  # Haute performance, présent partout
function Update-Boost {
    $actif = (powercfg /getactivescheme) -replace '.*\(([^)]+)\).*', '$1'
    $el.BoostInfo.Text = "Alimentation : $actif. Activé, le processeur reste à pleine vitesse (jeux plus fluides, un peu plus de consommation)."
}
$el.Boost.IsChecked = (powercfg /getactivescheme) -notmatch "$normal|a1841308-3541-4fab-bc81-f71556f20b4a"
Update-Boost
$el.Boost.Add_Click({ powercfg /setactive $(if ($el.Boost.IsChecked) { $boostGuid } else { $normal }); Update-Boost })

# --- Lancement de Nettoyage.ps1 et lecture de sa sortie en direct
$script:proc = $null
$timer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(120) }
$anim = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(15) }

function Set-Ring([double]$pct) {
    $long = ($pct / 100) * [math]::PI * (210 - 14) / 14  # longueur de l'arc, en épaisseurs de trait (unité de StrokeDashArray)
    $el.Ring.StrokeDashArray = New-Object Windows.Media.DoubleCollection (, [double[]]@($long, 1000))
}
$anim.Add_Tick({
    $script:affiche = [math]::Min($script:affiche + 1, $script:note)
    $el.Score.Text = $script:affiche; Set-Ring $script:affiche
    if ($script:affiche -ge $script:note) { $anim.Stop() }
})

# Poids de chaque étape pour le pourcentage (≈ secondes) ; les étapes hors simulation ne comptent pas à l'analyse.
$poids = @{ temp = 3; navig = 3; crash = 2; minia = 1; logs = 1; amd = 1; cookies = 1; wu = 4; corbeille = 2; dism = 300; optim = 10; sfc = 300; antivirus = 120; sante = 2; pilotes = 25; logiciels = 25; dns = 30 }
$horsSimu = 'wu', 'corbeille', 'dism', 'optim', 'sfc', 'antivirus'
function Taille($o) { if (-not $o) { 'taille inconnue' } elseif ($o -ge 1GB) { '{0:N1} Go' -f ($o / 1GB) } else { '{0:N0} Mo' -f [math]::Max(1, $o / 1MB) } }
$script:majListe = New-Object Collections.ArrayList; $script:majPret = $false; $script:job = $null; $script:prog = $null
function Start-Tache([string]$ids, [bool]$sim, [string]$sel = '') {
    if (-not $ids) { $el.Status.Text = 'Active au moins une option.'; return }
    if ($script:job -or $script:prog) { $el.Status.Text = 'Attends la fin de la recherche ou de la désinstallation en cours.'; $script:apres = $null; return }
    $etapes = @(($ids -split ',') -replace '^majpilotes$', 'pilotes' | Where-Object { $poids[$_] -and -not ($sim -and $_ -in $horsSimu) } | Select-Object -Unique)
    $script:poidsTotal = [math]::Max(1, ($etapes | ForEach-Object { $poids[$_] } | Measure-Object -Sum).Sum); $script:poidsFait = 0
    # Une analyse qui vérifie pilotes ET logiciels remplit la liste de « Tout mettre à jour » ; une installation la rend périmée.
    $script:collecte = $sim -and 'pilotes' -in $etapes -and 'logiciels' -in $etapes; $script:installe = [bool]$sel
    if ($script:collecte) { $script:majListe.Clear() }
    $el.Ring.Stroke = & $couleur '#4ADE80'; Set-Ring 0
    $psi = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dir\Nettoyage.ps1`" -Fenetre -Choix $ids" + $(if ($sim) { ' -Simulation' }) + $(if ($sel) { " -Selection `"$sel`"" })
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $script:sim = $sim; $script:r = @{ Go = 0.0; Drv = 0; Vir = 0; Logi = 0; DnsLent = $false; Reboot = $false; Disque = $false }; $script:dnsSuivant = $false
    $script:proc = [Diagnostics.Process]::Start($psi); $script:finiA = $null
    $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    $el.Log.Clear(); $el.Spinner.Visibility = 'Visible'; $el.Analyse.IsEnabled = $el.Lancer.IsEnabled = $el.ToutMaj.IsEnabled = $el.Turbo.IsEnabled = $el.AnnulerTurbo.IsEnabled = $false
    foreach ($x in $cases) { $x.IsEnabled = $false }
    $el.Status.Text = if ($sim) { 'Analyse en cours… (environ 1 minute)' } else { 'Nettoyage en cours… ne ferme pas l''appli.' }
    $el.Score.Text = '0%'; $el.ScoreLabel.Text = if ($sim) { 'Analyse' } else { 'En cours' }
    $timer.Start()
}

function Update-TMaj {
    $n = $script:r.Drv + $script:r.Logi
    $el.TDrv.Text = if ($n) { "$n à faire" } else { 'Tout est à jour' }; $el.TDrv.Foreground = & $couleur $(if ($n) { '#FBBF24' } else { '#4ADE80' })
}
function Read-Ligne([string]$l) {
    if ($l -match '^##maj\|') {  # mise à jour proposée : genre|id|nom|octets
        $a = $l -split '\|', 5
        if ($script:collecte) { [void]$script:majListe.Add([pscustomobject]@{ Genre = $a[1]; Id = $a[2]; Nom = $a[3]; Octets = [double]("0$($a[4])" -replace ',', '.') }) }
    }
    elseif ($l -match '^=== Libéré : ([\d\s,\.]+) Go') { $script:r.Go = [double](($Matches[1] -replace '\s', '') -replace ',', '.'); $el.TJunk.Text = '{0:N2} Go' -f $script:r.Go }
    elseif ($l -match '^(\d+) mise\(s\) à jour Windows') { $script:r.Drv = [int]$Matches[1]; Update-TMaj }
    elseif ($l -match '^(\d+) logiciel\(s\) à mettre à jour') { $script:r.Logi = [int]$Matches[1]; Update-TMaj }  # seulement ceux à version connue
    elseif ($l -match '^(Windows Update|Logiciels) : tout est à jour') { Update-TMaj }
    elseif ($l -match 'ATTENTION : (\d+) menace') { $script:r.Vir = [int]$Matches[1]; $el.TVir.Text = $Matches[1]; $el.TVir.Foreground = & $couleur '#F87171' }
    elseif ($l -match 'Aucune menace') { $el.TVir.Text = '0'; $el.TVir.Foreground = & $couleur '#4ADE80' }
    elseif ($l -match '^Antivirus : ') { $el.TVir.Text = '?'; $el.TVir.Foreground = & $couleur '#FBBF24' }  # pas analysé (autre antivirus ou erreur)
    elseif ($l -match '^  Redémarrage en attente') { $script:r.Reboot = $true }
    elseif ($l -match '^  Disque .*PROBLÈME') { $script:r.Disque = $true }
    elseif ($l -match '^Test des DNS') { $script:dnsSuivant = $true }
    elseif ($script:dnsSuivant -and $l -match '^\s{2}(\S.*?)\s{2,}(\d+ ms)') {
        $script:dnsSuivant = $false; $script:r.DnsLent = $Matches[1] -notlike 'Actuel*'
        $el.TDns.Text = '{0} · {1}' -f ($Matches[1] -replace ' \(.*', ''), $Matches[2]
    }
}

$timer.Add_Tick({
    # On ne redescend en bas que si tu y étais déjà : remonter pour lire les lignes d'avant reste possible pendant l'analyse.
    $enBas = $el.Log.VerticalOffset + $el.Log.ViewportHeight -ge $el.Log.ExtentHeight - 4; $nouveau = $false
    while ($script:lecture -and $script:lecture.IsCompleted) {
        # Fin de la sortie ($null) ou lecture en échec (IsFaulted) : on arrête de lire, sinon la boucle tournerait sans fin.
        if ($script:lecture.Status -ne 'RanToCompletion' -or $null -eq $script:lecture.Result) { $script:lecture = $null; break }
        $ligne = $script:lecture.Result
        if ($ligne -like '@@*') {  # étape finie : on avance le pourcentage, sans l'afficher dans l'activité
            $script:poidsFait += [int]$poids[$ligne.Substring(2)]
            $pct = [math]::Min(99, [int](100 * $script:poidsFait / $script:poidsTotal))  # 100 % seulement quand le script est vraiment fini
            $el.Score.Text = "$pct%"; Set-Ring $pct
        } else {
            Read-Ligne $ligne
            if ($ligne -notlike '##*') { $el.Log.AppendText("$ligne`n"); $nouveau = $true }  # ## = données pour l'appli, pas pour toi
        }
        $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    }
    if ($nouveau -and $enBas) { $el.Log.ScrollToEnd() }

    # Terminé : script sorti et sortie fermée, ou script sorti depuis 2 s (un installeur lancé par winget, qui relance l'appli,
    # peut garder la sortie ouverte). Pas de WaitForExit ici : il gèlerait la fenêtre.
    if (-not $script:proc.HasExited) { return }
    if ($script:lecture) {
        if (-not $script:finiA) { $script:finiA = Get-Date }
        if (((Get-Date) - $script:finiA).TotalSeconds -lt 2) { return }  # laisse le temps de lire les dernières lignes
    }
    $timer.Stop(); $script:proc = $null; $script:lecture = $null; $script:finiA = $null
    $el.Spinner.Visibility = 'Collapsed'; $el.Analyse.IsEnabled = $el.Lancer.IsEnabled = $el.ToutMaj.IsEnabled = $el.Turbo.IsEnabled = $el.AnnulerTurbo.IsEnabled = $true
    if ($script:collecte) {
        $script:majPret = $true
        $el.ToutMaj.Content = if ($script:majListe.Count) { "TOUT METTRE À JOUR : $($script:r.Drv) WINDOWS/PILOTE(S), $($script:r.Logi) LOGICIEL(S)" } else { 'TOUT EST À JOUR' }
    }
    if ($script:installe) { $script:majPret = $false; $el.ToutMaj.Content = 'TOUT METTRE À JOUR' }
    foreach ($x in $cases) { $x.IsEnabled = $true }
    # Note de santé : fichiers inutiles (seulement à l'analyse), mises à jour en retard, DNS pas optimal, menaces, disque malade, redémarrage en attente.
    $go = if ($script:sim) { $script:r.Go } else { 0 }
    $script:note = [int][math]::Max(0, 100 - [math]::Min(35, $go * 10) - [math]::Min(25, ($script:r.Drv + $script:r.Logi) * 2) - $(if ($script:r.DnsLent) { 10 } else { 0 }) - 30 * $script:r.Vir - $(if ($script:r.Disque) { 40 } else { 0 }) - $(if ($script:r.Reboot) { 5 } else { 0 }))
    $el.ScoreLabel.Text = if ($script:note -ge 90) { 'Excellent' } elseif ($script:note -ge 75) { 'Bon état' } elseif ($script:note -ge 50) { 'À optimiser' } else { 'À nettoyer vite' }
    $el.Ring.Stroke = & $couleur $(if ($script:note -ge 75) { '#4ADE80' } elseif ($script:note -ge 50) { '#FBBF24' } else { '#F87171' })
    $el.Status.Text = if ($script:sim) { 'Analyse terminée. Clique sur « Nettoyer et optimiser ».' } else { 'Terminé !' }
    $script:affiche = 0; $anim.Start()
    if ($enBas) { $el.Log.ScrollToEnd() }
    if ($script:apres -eq 'choix') { $script:apres = $null; Show-ChoixMaj }  # « Tout mettre à jour » sans analyse avant : la liste est prête
})

# --- Fenêtre de choix (mises à jour, gros fichiers, désinstallation, restes) : liste à cocher, renvoie les éléments cochés.
# Chaque élément : Texte, Detail, Valeur, Coche, et Octets (facultatif : affiche le poids total de ce qui est coché).
function Show-Choix([string]$titre, [string]$info, $items, [string]$bouton, [switch]$Recherche) {
    $d = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="780" Height="660" WindowStartupLocation="CenterOwner"
        Background="#0E1116" Foreground="#E6EDF3" FontFamily="Segoe UI" FontSize="14" ShowInTaskbar="False">
  <DockPanel Margin="22">
    <TextBlock Name="Titre" DockPanel.Dock="Top" FontSize="22" FontWeight="Bold"/>
    <TextBlock Name="Info" DockPanel.Dock="Top" Foreground="#8B95A7" TextWrapping="Wrap" Margin="0,4,0,12"/>
    <TextBox Name="Filtre" DockPanel.Dock="Top" Margin="0,0,0,12" Padding="10,7" Background="#161B22" Foreground="#E6EDF3" BorderBrush="#222A35" CaretBrush="#E6EDF3" ToolTip="Rechercher"/>
    <DockPanel DockPanel.Dock="Bottom" Margin="0,14,0,0">
      <Button Name="Ok" DockPanel.Dock="Right" Style="{DynamicResource Btn}" Background="#4ADE80" Foreground="#0E1116" FontWeight="Bold" Margin="8,0,0,0"/>
      <Button Name="Annuler" DockPanel.Dock="Right" Style="{DynamicResource Btn}" Content="Annuler" Margin="0"/>
      <Button Name="Tout" Style="{DynamicResource Btn}" Content="Tout cocher" Margin="0,0,8,0"/>
      <Button Name="Max" Style="{DynamicResource Btn}" Content="Mode MAX" Foreground="#FBBF24" Margin="0,0,8,0" Visibility="Collapsed" ToolTip="Coche aussi les lignes orange, sauf les applis à désinstaller"/>
      <Button Name="Rien" Style="{DynamicResource Btn}" Content="Tout décocher" Margin="0,0,12,0"/>
      <TextBlock Name="Total" Foreground="#8B95A7" VerticalAlignment="Center"/>
    </DockPanel>
    <Border Style="{DynamicResource Card}" Margin="0"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Name="Liste"/></ScrollViewer></Border>
  </DockPanel>
</Window>
'@)
    $d.Resources.MergedDictionaries.Add($win.Resources); if ($win.IsLoaded) { $d.Owner = $win }; $d.Title = $titre; $script:dlg = $d
    foreach ($n in 'Titre', 'Info', 'Filtre', 'Ok', 'Annuler', 'Tout', 'Max', 'Rien', 'Total', 'Liste') { Set-Variable "c_$n" $d.FindName($n) -Scope Script }
    $c_Titre.Text = $titre; $c_Info.Text = $info; $c_Ok.Content = $bouton
    if (-not $Recherche) { $c_Filtre.Visibility = 'Collapsed' }
    $gris = & $couleur '#8B95A7'
    $niveaux = [bool]($items | Where-Object { $_.Niveau }); $groupe = ''  # Turbo : titres de groupe, texte vert ou orange
    if ($niveaux) { $c_Tout.Content = 'Cocher les verts'; $c_Max.Visibility = 'Visible' }
    foreach ($i in $items) {
        if ($i.Groupe -and $i.Groupe -ne $groupe) {
            $groupe = $i.Groupe
            [void]$c_Liste.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $groupe; FontSize = 16; FontWeight = 'SemiBold'; Margin = '0,14,0,4' }))
        }
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $i.Texte; TextWrapping = 'Wrap'; Foreground = $(& $couleur $(if ($i.Niveau -eq 'vert') { '#4ADE80' } elseif ($i.Niveau) { '#FBBF24' } else { '#C9D1DC' })) }))
        if ($i.Detail) { [void]$sp.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $i.Detail; TextWrapping = 'Wrap'; FontSize = 12; Foreground = $gris })) }
        $cb = New-Object Windows.Controls.CheckBox -Property @{ Content = $sp; IsChecked = [bool]$i.Coche; Tag = $i; Margin = '0,6' }
        $cb.SetResourceReference([Windows.FrameworkElement]::StyleProperty, 'Toggle')
        $cb.Add_Click({ Update-Total })
        [void]$c_Liste.Children.Add($cb)
    }
    function script:Update-Total {
        $coches = @($c_Liste.Children | Where-Object IsChecked)
        $o = ($coches | ForEach-Object { $_.Tag.Octets } | Measure-Object -Sum).Sum
        $c_Total.Text = "$($coches.Count) coché(s)" + $(if ($o) { " · $(Taille $o)" })
    }
    Update-Total
    $c_Filtre.Add_TextChanged({
        $f = $c_Filtre.Text.Trim()
        foreach ($cb in $c_Liste.Children) { $cb.Visibility = if (-not $f -or ($cb.Tag -and "$($cb.Tag.Texte) $($cb.Tag.Detail)".IndexOf($f, [StringComparison]::OrdinalIgnoreCase) -ge 0)) { 'Visible' } else { 'Collapsed' } }
    })
    $c_Tout.Add_Click({ foreach ($cb in $c_Liste.Children) { if ($cb.Tag -and $cb.Visibility -eq 'Visible' -and $cb.Tag.Niveau -ne 'orange') { $cb.IsChecked = $true } }; Update-Total })
    $c_Max.Add_Click({  # tout ce qui se remet avec « Annuler le Turbo » : pas les applis désinstallées, ni les choix de sécurité en orange
        foreach ($cb in $c_Liste.Children) { if ($cb.Tag -and $cb.Visibility -eq 'Visible' -and ($cb.Tag.Niveau -ne 'orange' -or $cb.Tag.Cat -notin 'appli', 'securite')) { $cb.IsChecked = $true } }
        $c_Info.Text = 'Mode MAX : les lignes orange sont cochées aussi. Relis-les et décoche ce que tu utilises (OneDrive, logiciel de souris ou de clavier, VPN, impression, notifications des applis du Store). Tout se remet avec « Annuler le Turbo ».'
        Update-Total
    })
    $c_Rien.Add_Click({ foreach ($cb in $c_Liste.Children) { if ($cb.Tag) { $cb.IsChecked = $false } }; Update-Total })
    $c_Ok.Add_Click({ $script:dlg.DialogResult = $true })
    $c_Annuler.Add_Click({ $script:dlg.DialogResult = $false })
    if ($d.ShowDialog()) { $c_Liste.Children | Where-Object IsChecked | ForEach-Object Tag }
}

# --- Tout mettre à jour : tu coches ce que tu installes, avec le poids de chaque téléchargement.
function Show-ChoixMaj {
    if (-not $script:majListe.Count) { $el.Status.Text = 'Tout est à jour.'; return }
    $genres = @{ windows = 'Windows'; pilote = 'Pilote (point de restauration créé avant)'; gpu = 'Carte graphique : déconseillé, passe par AMD Adrenalin ou NVIDIA App'; logiciel = 'Logiciel'
                 inconnu = 'Logiciel à version inconnue : peut juste réinstaller la même version (souvent il se met à jour tout seul)' }
    $ordre = @{ windows = 0; pilote = 1; gpu = 2; logiciel = 3; inconnu = 4 }
    $items = foreach ($m in $script:majListe | Sort-Object { $ordre[$_.Genre] }, Nom) {
        [pscustomobject]@{ Texte = "$($m.Nom)   ·   $(Taille $m.Octets)"; Detail = $genres[$m.Genre]; Valeur = $m.Id; Coche = $m.Genre -notin 'gpu', 'inconnu'; Octets = $m.Octets }
    }
    $choix = @(Show-Choix 'Choisis les mises à jour' 'Décoche ce que tu ne veux pas installer. Ferme les logiciels concernés avant (sinon leur mise à jour peut échouer).' $items 'METTRE À JOUR' -Recherche)
    if ($choix) { Start-Tache 'majpilotes,logiciels' $false (($choix | ForEach-Object Valeur) -join ',') }
}

# --- Corbeille : on peut récupérer ce qui a été supprimé par erreur.
Add-Type -AssemblyName Microsoft.VisualBasic
function Remove-VersCorbeille([string]$p) {
    if (Test-Path -LiteralPath $p -PathType Container) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($p, 'OnlyErrorDialogs', 'SendToRecycleBin') }
    else { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($p, 'OnlyErrorDialogs', 'SendToRecycleBin') }
}

# --- Gros fichiers : recherche en arrière-plan (l'appli ne gèle pas), puis tu coches ce qui part à la corbeille.
$jobTimer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(400) }
$jobTimer.Add_Tick({
    if ($script:job.State -eq 'Running') { return }
    $jobTimer.Stop(); $fichiers = @(Receive-Job $script:job -ErrorAction SilentlyContinue); Remove-Job $script:job -Force; $script:job = $null
    $el.Spinner.Visibility = 'Collapsed'
    if (-not $fichiers) { $el.Status.Text = 'Aucun fichier de plus de 500 Mo dans ton dossier.'; return }
    $el.Status.Text = "$($fichiers.Count) gros fichier(s) trouvé(s)."
    $items = foreach ($f in $fichiers) {
        [pscustomobject]@{ Texte = "$(Split-Path $f.FullName -Leaf)   ·   $(Taille $f.Length)"; Detail = '{0}   ·   modifié le {1:dd/MM/yyyy}' -f (Split-Path $f.FullName), $f.LastWriteTime; Valeur = $f.FullName; Coche = $false; Octets = $f.Length }
    }
    $choix = @(Show-Choix 'Gros fichiers' 'Les plus gros fichiers de ton dossier utilisateur (plus de 500 Mo). Coche ce que tu veux supprimer.' $items 'METTRE À LA CORBEILLE' -Recherche)
    if (-not $choix) { return }
    $o = ($choix | Measure-Object Octets -Sum).Sum
    $msg = "Mettre $($choix.Count) fichier(s) ($(Taille $o)) à la corbeille ?`n`nUn fichier trop gros pour la corbeille est supprimé définitivement."
    if ([Windows.MessageBox]::Show($win, $msg, 'Jmb Optimizer', 'YesNo', 'Warning') -ne 'Yes') { return }
    $ok = 0; foreach ($c in $choix) { try { Remove-VersCorbeille $c.Valeur; $ok++ } catch {} }
    $el.Status.Text = "$ok fichier(s) supprimé(s) ($(Taille $o)). Vide la corbeille pour récupérer la place."
})
$el.GrosFichiers.Add_Click({
    if ($script:proc -or $script:job -or $script:prog) { $el.Status.Text = 'Attends la fin de ce qui est en cours.'; return }
    $el.Status.Text = 'Recherche des gros fichiers… (1 à 2 minutes, tu peux continuer à utiliser l''appli)'; $el.Spinner.Visibility = 'Visible'
    $script:job = Start-Job -ArgumentList $env:USERPROFILE {
        param($u)
        # Pas AppData (caches gérés par le nettoyage) ni les fichiers OneDrive « en ligne seulement » (les supprimer les effacerait du cloud).
        Get-ChildItem $u -Directory -Force -Attributes !ReparsePoint -ErrorAction SilentlyContinue | Where-Object Name -ne 'AppData' |
            Get-ChildItem -Recurse -File -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Length -gt 500MB -and -not ([int]$_.Attributes -band 0x441000) } |
            Sort-Object FullName -Unique | Sort-Object Length -Descending | Select-Object -First 60 FullName, Length, LastWriteTime
    }
    $jobTimer.Start()
})

# --- Désinstaller proprement : le désinstalleur officiel d'abord, puis recherche des restes (dossiers, registre, raccourcis,
# tâches planifiées, services) que tu valides. Dossiers et raccourcis vont à la corbeille ; le registre est sauvegardé en .reg avant.
$cleUninstall = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
function Get-Programmes {
    Get-ItemProperty $cleUninstall -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -and $_.UninstallString -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName -and -not $_.ReleaseType } | Sort-Object DisplayName -Unique
}
$desTimer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromSeconds(1) }
$desTimer.Add_Tick({ if (-not (Test-Path -LiteralPath $script:prog.PSPath)) { Find-Restes } })  # entrée disparue = désinstalleur fini

function Start-Desinstall {
    if (-not $script:file.Count) { $script:prog = $null; $el.Desinstaller.Content = 'Désinstaller proprement'; return }
    $script:prog = $script:file.Dequeue()
    $s = $script:prog.UninstallString -replace '(?i)^msiexec(\.exe)?\s+/i', 'MsiExec.exe /X'  # MSI : /I ouvre « modifier », /X désinstalle
    if ($s -notmatch '^"' -and $s -match '^(.+?\.exe)(.*)$' -and (Test-Path -LiteralPath $Matches[1])) { $s = "`"$($Matches[1])`"$($Matches[2])" }  # chemin avec espaces sans guillemets
    $el.Status.Text = "Désinstallation de $($script:prog.DisplayName) : suis sa fenêtre. Les restes seront cherchés à la fin."
    $el.Desinstaller.Content = 'Chercher les restes maintenant'
    try { Start-Process cmd.exe "/c `"$s`"" -WindowStyle Hidden } catch { $el.Status.Text = "Impossible de lancer le désinstalleur : $($_.Exception.Message)" }
    $desTimer.Start()
}

function Find-Restes {
    $desTimer.Stop()
    $p = $script:prog
    $encore = Test-Path -LiteralPath $p.PSPath
    $sansVersion = { param($n) ("$n" -replace '\s*\(.*?\)', '' -replace '\s+v?\d+(\.\d+)+.*$', '').Trim() }
    $nom = & $sansVersion $p.DisplayName
    $pub = "$($p.Publisher)".Trim(); $pub1 = ($pub -split '[\s,]')[0]
    $generiques = 'Microsoft', 'Windows', 'Classes', 'Policies', 'Clients', 'WOW6432Node', 'Common Files', 'Intel', 'AMD', 'NVIDIA', 'Google', 'Program Files', 'Packages', 'Temp'
    # Nom complet pour chercher par nom ; nom sans l'éditeur (« Mozilla Firefox » -> « Firefox ») seulement sous le dossier de l'éditeur,
    # sinon « Telegram Desktop » -> « Desktop » attraperait les desktop.ini.
    $noms = @($nom) | Where-Object { $_.Length -ge 3 -and $_ -notin $generiques }
    $court = $nom -replace "^$([regex]::Escape($pub1))\s+", ''
    $pubs = @($pub, $pub1) | Where-Object { $_.Length -ge 2 -and $_ -notin $generiques } | Sort-Object -Unique
    $sousEditeur = @($noms) + $court | Where-Object { $_.Length -ge 2 } | Sort-Object -Unique
    $progs = @(Get-Programmes | Where-Object { $_.PSPath -ne $p.PSPath })
    # Autre version encore installée (Python 3.11 et 3.12...) : le nom attraperait ses dossiers et raccourcis. On ne garde alors que
    # le dossier d'installation et ce qui pointe dedans.
    if ($progs | Where-Object { (& $sansVersion $_.DisplayName) -eq $nom }) { $noms = @(); $sousEditeur = @() }

    # Dossiers : emplacement d'installation, dossier du désinstalleur, et <racine>\<nom> ou <racine>\<éditeur>\<nom>.
    $racines = $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:APPDATA, $env:LOCALAPPDATA, "$env:USERPROFILE\AppData\LocalLow", "$env:LOCALAPPDATA\Programs"
    $dossiers = @($p.InstallLocation)
    # Dossier du désinstalleur, seulement si c'est un vrai désinstalleur (pas steam.exe d'un jeu Steam, qui pointerait vers tout Steam).
    if ($p.UninstallString -match '^"?([a-z]:\\[^"]+?)\\((unins|uninst|remove|update)[^\\"]*\.exe)') { $dossiers += $Matches[1] }
    foreach ($r in $racines) { foreach ($n in $noms) { $dossiers += "$r\$n" }; foreach ($e in $pubs) { foreach ($n in $sousEditeur) { $dossiers += "$r\$e\$n" } } }
    # Jamais : une racine, Windows, ton dossier, l'appli elle-même, ni un dossier qui contient un autre programme installé.
    $interdits = @($racines + $env:windir, $env:USERPROFILE, $env:SystemDrive, "$env:ProgramFiles\Common Files", "${env:ProgramFiles(x86)}\Common Files") | ForEach-Object { "$_".TrimEnd('\') }
    $autres = @($progs | Where-Object { $_.InstallLocation } | ForEach-Object { "$($_.InstallLocation)".TrimEnd('\') + '\' })
    $dossiers = @($dossiers | Where-Object { $_ } | ForEach-Object { "$_".Trim('"').TrimEnd('\') } | Sort-Object -Unique | Where-Object {
        $d = $_
        (Test-Path -LiteralPath $d -PathType Container) -and $d -notin $interdits -and ($d -split '\\').Count -ge 3 -and
        -not "$d\".StartsWith("$env:windir\", 'OrdinalIgnoreCase') -and -not "$dir\".StartsWith("$d\", 'OrdinalIgnoreCase') -and
        -not ($autres | Where-Object { $_.StartsWith("$d\", 'OrdinalIgnoreCase') })
    })
    $dans = { param($chemin) $chemin = [Environment]::ExpandEnvironmentVariables("$chemin").Trim('"'); [bool]($dossiers | Where-Object { $chemin.StartsWith("$_\", 'OrdinalIgnoreCase') }) }
    # Mot entier : « Git » trouve « Git Bash » mais pas « GitHub Desktop ».
    $aNom = { param($t) [bool]($noms | Where-Object { "$t" -match "(?i)(^|\W)$([regex]::Escape($_))(\W|$)" }) }

    $items = @()
    foreach ($s in Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object { & $dans $_.PathName }) {
        $items += [pscustomobject]@{ Texte = "Service : $($s.DisplayName)"; Detail = $s.PathName; Valeur = @{ T = 'service'; P = $s.Name }; Coche = $true }
    }
    foreach ($t in Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -notlike '\Microsoft\*' -and ((& $aNom $_.TaskName) -or ($_.Actions | Where-Object { & $dans $_.Execute })) }) {
        $items += [pscustomobject]@{ Texte = "Tâche planifiée : $($t.TaskName)"; Detail = $t.TaskPath; Valeur = @{ T = 'tache'; P = $t.TaskName; C = $t.TaskPath }; Coche = $true }
    }
    $dossiers = @($dossiers | Where-Object { $d = $_; -not ($dossiers | Where-Object { $d.StartsWith("$_\", 'OrdinalIgnoreCase') }) })  # sous-dossier d'un dossier déjà listé : inutile
    foreach ($d in $dossiers) {
        # Gros dossier (jeux Steam/Epic, sauvegardes...) ou dossier de l'éditeur (peut contenir ses autres produits) : décoché, à toi de voir.
        $o = (Get-ChildItem -LiteralPath $d -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $editeur = $pubs | Where-Object { (Split-Path $d -Leaf) -eq $_ -or $_.StartsWith((Split-Path $d -Leaf) + ' ', 'OrdinalIgnoreCase') -or $_.StartsWith((Split-Path $d -Leaf) + ',', 'OrdinalIgnoreCase') }
        $prudence = if ($editeur) { " · dossier de l'éditeur : peut contenir ses autres programmes ou jeux, vérifie" } elseif ($o -gt 1GB) { ' · gros dossier : vérifie (jeux, sauvegardes ?)' }
        $items += [pscustomobject]@{ Texte = "Dossier : $d"; Detail = "$(if ($o) { Taille $o } else { 'vide' }) · va à la corbeille$prudence"; Valeur = @{ T = 'dossier'; P = $d }; Coche = -not $prudence; Octets = $o }
    }
    $shell = New-Object -ComObject WScript.Shell
    $menus = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs", [Environment]::GetFolderPath('Desktop'), "$env:PUBLIC\Desktop"
    foreach ($l in Get-ChildItem -LiteralPath $menus -Force -ErrorAction SilentlyContinue) {
        $cible = if ($l.Extension -eq '.lnk') { $shell.CreateShortcut($l.FullName).TargetPath }
        if ($l.Name -eq 'desktop.ini') { continue }
        if ((& $aNom $l.BaseName) -or ($cible -and (& $dans $cible))) { $items += [pscustomobject]@{ Texte = "Raccourci : $($l.Name)"; Detail = Split-Path $l.FullName; Valeur = @{ T = 'lien'; P = $l.FullName }; Coche = $true } }
    }
    $cles = @(if ($encore) { $p.PSPath })
    foreach ($b in 'HKCU:\Software', 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node') { foreach ($n in $noms) { $cles += "$b\$n" }; foreach ($e in $pubs) { foreach ($n in $sousEditeur) { $cles += "$b\$e\$n" } } }
    foreach ($k in $cles | Where-Object { Test-Path -LiteralPath $_ } | Sort-Object -Unique) {
        $items += [pscustomobject]@{ Texte = "Registre : $($k -replace '^.*::', '')"; Detail = 'sauvegardé en .reg avant suppression'; Valeur = @{ T = 'cle'; P = $k }; Coche = $true }
    }

    if (-not $items) { $el.Status.Text = "$($p.DisplayName) : aucun reste trouvé, c'est propre."; Start-Desinstall; return }
    $info = if ($encore) { "ATTENTION : $($p.DisplayName) est encore installé (désinstalleur annulé ou en cours). Supprimer ces éléments l'enlève de force." }
            else { "Le désinstalleur a laissé ces restes. Décoche ce que tu veux garder (par exemple tes sauvegardes de jeu)." }
    $choix = @(Show-Choix "Restes de $($p.DisplayName)" $info $items 'SUPPRIMER LES RESTES')
    if ($choix) {
        $sauve = Join-Path $dir ('Sauvegardes\{0:yyyy-MM-dd HHmm} {1}' -f (Get-Date), ($nom -replace '[\\/:*?"<>|]', ''))
        $ordre = @{ service = 0; tache = 1; dossier = 2; lien = 3; cle = 4 }  # arrêter ce qui tourne avant de supprimer ses fichiers
        $erreurs = @()
        foreach ($c in $choix | Sort-Object { $ordre[$_.Valeur.T] }) {
            $v = $c.Valeur
            try {
                switch ($v.T) {
                    'service' { Stop-Service $v.P -Force -ErrorAction SilentlyContinue; sc.exe delete $v.P | Out-Null }
                    'tache'   { Unregister-ScheduledTask -TaskName $v.P -TaskPath $v.C -Confirm:$false -ErrorAction Stop }
                    'dossier' { Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith("$($v.P)\", 'OrdinalIgnoreCase') } | Stop-Process -Force -ErrorAction SilentlyContinue; Remove-VersCorbeille $v.P }
                    'lien'    { Remove-VersCorbeille $v.P }
                    'cle'     {
                        $null = New-Item $sauve -ItemType Directory -Force
                        $reg = $v.P -replace '^.*::', '' -replace '^HKCU:', 'HKEY_CURRENT_USER' -replace '^HKLM:', 'HKEY_LOCAL_MACHINE'
                        reg.exe export $reg "$sauve\$([guid]::NewGuid().ToString('N').Substring(0, 8)).reg" /y | Out-Null
                        if ($LASTEXITCODE) { throw 'sauvegarde impossible' }  # pas de sauvegarde = on ne supprime pas
                        Remove-Item -LiteralPath $v.P -Recurse -Force -ErrorAction Stop
                    }
                }
            } catch { $erreurs += $c.Texte }
        }
        $el.Log.AppendText("Restes de $($p.DisplayName) : $($choix.Count - $erreurs.Count) supprimé(s).$(if ($erreurs) { "`n  Pas pu (fichier utilisé ? redémarre et recommence) : $($erreurs -join ' ; ')" })`n")
        $el.Status.Text = "$($p.DisplayName) enlevé. Fichiers dans la corbeille, registre sauvegardé dans le dossier Sauvegardes."
    }
    Start-Desinstall
}

$el.Desinstaller.Add_Click({
    if ($script:prog) { Find-Restes; return }  # bouton « Chercher les restes maintenant » pendant une désinstallation
    if ($script:proc -or $script:job) { $el.Status.Text = 'Attends la fin de ce qui est en cours.'; return }
    $items = foreach ($p in Get-Programmes) {
        $taille = if ($p.EstimatedSize) { Taille ([double]$p.EstimatedSize * 1KB) }
        [pscustomobject]@{ Texte = $p.DisplayName; Detail = (@($p.Publisher, $(if ($p.DisplayVersion) { "v$($p.DisplayVersion)" }), $taille) | Where-Object { $_ }) -join '   ·   '; Valeur = $p; Coche = $false }
    }
    $choix = @(Show-Choix 'Désinstaller proprement' "Coche les programmes à enlever. Leur désinstalleur se lance, puis l'appli cherche les restes (dossiers, registre, raccourcis, tâches, services) et te les montre avant de supprimer." $items 'DÉSINSTALLER' -Recherche)
    $script:file = New-Object Collections.Queue
    foreach ($c in $choix) { $script:file.Enqueue($c.Valeur) }
    Start-Desinstall
})

# --- Turbo : Turbo.ps1 analyse, tu coches, puis il applique. Tout est sauvegardé dans le dossier Turbo pour « Annuler le Turbo ».
function Update-Turbo { $el.AnnulerTurbo.Visibility = if (Test-Path "$dir\Turbo\etat.xml") { 'Visible' } else { 'Collapsed' } }
Update-Turbo
$turboTimer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(120) }
function Start-Turbo([string]$mode) {
    if ($script:proc -or $script:job -or $script:prog) { $el.Status.Text = 'Attends la fin de ce qui est en cours.'; return }
    $psi = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dir\Turbo.ps1`" -Mode $mode"
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $anim.Stop(); $script:turboMode = $mode
    $script:proc = [Diagnostics.Process]::Start($psi); $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    $el.Log.Clear(); $el.Spinner.Visibility = 'Visible'; $el.Turbo.IsEnabled = $el.AnnulerTurbo.IsEnabled = $el.Analyse.IsEnabled = $el.Lancer.IsEnabled = $el.ToutMaj.IsEnabled = $false
    $el.Ring.Stroke = & $couleur '#4ADE80'; Set-Ring 0; $el.Score.Text = '0%'; $el.ScoreLabel.Text = 'Turbo'
    $el.Status.Text = switch ($mode) { 'Scan' { 'Analyse complète du PC… (1 à 2 minutes, rien n''est changé)' } 'Appliquer' { 'Turbo en cours… ne ferme pas l''appli.' } default { 'Remise des réglages d''avant…' } }
    $turboTimer.Start()
}
$turboTimer.Add_Tick({
    while ($script:lecture -and $script:lecture.IsCompleted) {
        if ($script:lecture.Status -ne 'RanToCompletion' -or $null -eq $script:lecture.Result) { $script:lecture = $null; break }
        $ligne = $script:lecture.Result
        if ($ligne -match '^@@(\d+)$') { $el.Score.Text = "$($Matches[1])%"; Set-Ring ([int]$Matches[1]) } else { $el.Log.AppendText("$ligne`n") }
        $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    }
    if ($script:lecture -or -not $script:proc.HasExited) { return }
    $turboTimer.Stop(); $rate = $script:proc.ExitCode -ne 0; $script:proc = $null
    $el.Spinner.Visibility = 'Collapsed'; $el.Turbo.IsEnabled = $el.AnnulerTurbo.IsEnabled = $el.Analyse.IsEnabled = $el.Lancer.IsEnabled = $el.ToutMaj.IsEnabled = $true
    Update-Turbo
    if ($rate) { $el.Score.Text = '!'; $el.Status.Text = 'Le Turbo s''est arrêté sur une erreur : regarde l''activité à droite.'; return }
    Set-Ring 100; $el.Score.Text = 'OK'
    if ($script:turboMode -ne 'Scan') { $el.Status.Text = 'Terminé ! Redémarre ton PC pour que tout soit pris en compte.'; $el.Log.ScrollToEnd(); return }
    $scan = Import-Clixml "$dir\Turbo\scan.xml"
    $items = @($scan.Items | Where-Object { $_ })
    $bilan = if ($scan.Avant) { "Depuis ton Turbo : $($scan.Avant.Processus) → $($scan.Mesure.Processus) processus, $(Taille $scan.Avant.Ram) → $(Taille $scan.Mesure.Ram) de RAM. " } else { '' }
    if (-not $items) { $el.Status.Text = "${bilan}Rien à couper : ton PC est déjà au top."; return }
    $el.Status.Text = "$bilan$($items.Count) élément(s) trouvé(s). Le détail est dans l'activité."
    $info = 'Vert = sans risque (déjà coché). Orange = ça dépend de toi, lis la ligne avant de cocher. Tout peut être remis avec « Annuler le Turbo », sauf les applis à réinstaller depuis le Store.'
    $choix = @(Show-Choix 'Turbo : choisis quoi changer' $info $items 'LANCER LE TURBO' -Recherche)
    if (-not $choix) { $el.Status.Text = "${bilan}Rien n'a été changé."; return }
    $choix | Export-Clixml "$dir\Turbo\choix.xml" -Depth 6 -Encoding UTF8
    Start-Turbo 'Appliquer'
})
$el.Turbo.Add_Click({ Start-Turbo 'Scan' })
$el.AnnulerTurbo.Add_Click({
    if ([Windows.MessageBox]::Show($win, "Remettre tous les réglages d'avant le Turbo ?`n`nLes protections rallumées restent actives.", 'Jmb Optimizer', 'YesNo', 'Question') -eq 'Yes') { Start-Turbo 'Annuler' }
})

# --- Boutons
$el.Analyse.Add_Click({ Start-Tache $analyse $true })
$el.ToutMaj.Add_Click({
    if ($script:majPret) { Show-ChoixMaj }
    else { $script:apres = 'choix'; Start-Tache 'pilotes,logiciels' $true; $el.Status.Text = 'Recherche des mises à jour… (environ 1 minute)' }
})
$el.Lancer.Add_Click({
    $ids = @($cases | Where-Object IsChecked | ForEach-Object { $_.Name.Substring(4) })
    if ('dnsauto' -in $ids -and 'dns' -notin $ids) { $ids += 'dns' }
    Start-Tache ($ids -join ',') $false
})
$el.Min.Add_Click({ $win.WindowState = 'Minimized' })
$el.Close.Add_Click({ $win.Close() })
$el.Demarrage.Add_Click({ Start-Process 'ms-settings:startupapps' })
$el.Journal.Add_Click({ if (Test-Path "$dir\journal.txt") { notepad "$dir\journal.txt" } })

# --- Mise à jour : compare version.txt à la dernière release GitHub ; le bouton n'apparaît que s'il y a plus récent.
# Le code téléchargé tourne en administrateur chez tes potes : protège le compte GitHub avec la double authentification.
$depot = 'Triplex78654/jmb-optimizer'
$locale = "$(Get-Content "$dir\version.txt" -ErrorAction SilentlyContinue | Select-Object -First 1)".Trim()
$el.Version.Text = if ($locale) { "v$locale" } else { '' }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.Net.Http
$http = New-Object Net.Http.HttpClient
$http.DefaultRequestHeaders.UserAgent.ParseAdd('JmbOptimizer')
$script:verif = $http.GetStringAsync("https://api.github.com/repos/$depot/releases/latest")
$script:zipUrl = $null
$majTimer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(500) }
$majTimer.Add_Tick({
    if (-not $script:verif.IsCompleted) { return }
    $majTimer.Stop()
    if ($script:verif.Status -ne 'RanToCompletion') { return }  # pas d'internet ou pas encore de release : on se tait
    try {
        $rel = $script:verif.Result | ConvertFrom-Json
        $distante = $rel.tag_name.TrimStart('v')
        $zip = $rel.assets | Where-Object name -like '*.zip' | Select-Object -First 1
        $script:zipUrl = $zip.browser_download_url; $script:zipSha = "$($zip.digest)" -replace '^sha256:', ''
        if ($script:zipUrl -and (-not $locale -or [version]$distante -gt [version]$locale)) {
            $el.Maj.Content = "Mise à jour $distante"; $el.Maj.ToolTip = "Tu as la version $locale. Clique pour passer à la $distante."; $el.Maj.Visibility = 'Visible'
        }
    } catch {}
})
$majTimer.Start()
$el.Maj.Add_Click({
    if ($script:proc) { $el.Status.Text = 'Attends la fin du nettoyage avant de mettre à jour.'; return }
    $el.Maj.IsEnabled = $false; $el.Status.Text = 'Téléchargement de la mise à jour…'
    $tmp = Join-Path $env:TEMP "jmb-maj-$([guid]::NewGuid().ToString('N'))"  # nom imprévisible : personne ne peut préparer un piège à cet endroit
    try {
        if ("$script:zipUrl" -notlike "https://github.com/$depot/releases/download/*") { throw 'adresse de téléchargement inattendue' }
        Invoke-WebRequest $script:zipUrl -OutFile "$tmp.zip" -UseBasicParsing -ErrorAction Stop
        # Empreinte donnée par GitHub : un zip abîmé ou remplacé en route n'est jamais installé.
        if ($script:zipSha -notmatch '^[0-9a-fA-F]{64}$' -or (Get-FileHash "$tmp.zip" -Algorithm SHA256).Hash -ne $script:zipSha) { throw 'empreinte du zip incorrecte, rien n''a été installé' }
        Expand-Archive "$tmp.zip" $tmp -Force -ErrorAction Stop
        if (-not (Test-Path "$tmp\Interface.ps1")) { throw 'zip incomplet' }  # zip cassé : on ne touche à rien
        Get-ChildItem $tmp -Recurse -File | Unblock-File
        Copy-Item "$tmp\*" $dir -Recurse -Force -ErrorAction Stop  # journal.txt n'est pas dans le zip : il est gardé
        Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dir\Interface.ps1`""
        $win.Close()
    } catch {
        $el.Status.Text = "Mise à jour impossible ($($_.Exception.Message)). Réessaie plus tard."; $el.Maj.IsEnabled = $true
    } finally { Remove-Item "$tmp.zip", $tmp -Recurse -Force -ErrorAction SilentlyContinue }
})

$win.Add_Closing({ if ($script:proc) { $_.Cancel = $true; $el.Status.Text = 'Attends la fin avant de fermer (sinon le nettoyage serait coupé).' } })

if ($env:JMB_TEST) { . $env:JMB_TEST; return }
[void]$win.ShowDialog()
