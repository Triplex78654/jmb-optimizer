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
    @{ T = 'Optimisation'; I = '&#xE945;'; L = 'dism|Composants Windows obsolètes (lent)', 'optim|Optimiser les SSD (TRIM)' }
    @{ T = 'Pilotes et logiciels'; I = '&#xE964;'; L = 'pilotes|Vérifier les pilotes', 'majpilotes|Installer les pilotes (sauf carte graphique)', 'logiciels|Mettre à jour les logiciels (winget)' }
    @{ T = 'Sécurité'; I = '&#xEA18;'; L = 'antivirus|Analyse antivirus rapide' }
    @{ T = 'Internet'; I = '&#xE774;'; L = 'dns|Tester les 20 DNS', 'dnsauto|Passer sur le DNS le plus rapide' }
)
$decoches = 'cookies', 'majpilotes', 'logiciels', 'dns', 'dnsauto'  # ce qui change des réglages ou te déconnecte : à activer toi-même
# ANALYSER regarde tout ce qui se mesure sans rien changer.
$analyse = 'temp,navig,crash,minia,logs,amd,pilotes,dns,logiciels'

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
          <Button Name="Lancer" Style="{StaticResource Pill}" Content="NETTOYER ET OPTIMISER" Background="Transparent" Foreground="#4ADE80" BorderBrush="#4ADE80" BorderThickness="2"/>
          <TextBlock Name="Status" Text="Analyser ne change rien : c'est un aperçu." Style="{StaticResource Muted}" TextWrapping="Wrap" TextAlignment="Center"/>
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
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="Pilotes à jour" Style="{StaticResource Muted}"/><TextBlock Name="TDrv" Style="{StaticResource TileVal}"/></StackPanel></Border>
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="DNS le plus rapide" Style="{StaticResource Muted}"/><TextBlock Name="TDns" Style="{StaticResource TileVal}" FontSize="17"/></StackPanel></Border>
          <Border Style="{StaticResource Card}" Margin="6"><StackPanel><TextBlock Text="Menaces" Style="{StaticResource Muted}"/><TextBlock Name="TVir" Style="{StaticResource TileVal}"/></StackPanel></Border>
        </UniformGrid>
        <WrapPanel DockPanel.Dock="Bottom" Margin="0,12,0,0">
          <Button Name="Demarrage" Style="{StaticResource Btn}" Content="Programmes au démarrage"/>
          <Button Name="Desinstaller" Style="{StaticResource Btn}" Content="Désinstaller des programmes"/>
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
if (Test-Path "$dir\icone.ico") { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]"$dir\icone.ico") }
$el = @{}
foreach ($n in 'Maj', 'Version', 'Min', 'Close', 'Ring', 'Spinner', 'Score', 'ScoreLabel', 'Analyse', 'Lancer', 'Status', 'Boost', 'BoostInfo', 'Cpu', 'Gpu', 'Ram', 'Disk',
               'TJunk', 'TDrv', 'TDns', 'TVir', 'Demarrage', 'Desinstaller', 'Journal', 'Log') { $el[$n] = $win.FindName($n) }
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

function Start-Tache([string]$ids, [bool]$sim) {
    if (-not $ids) { $el.Status.Text = 'Active au moins une option.'; return }
    $psi = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dir\Nettoyage.ps1`" -Fenetre -Choix $ids" + $(if ($sim) { ' -Simulation' })
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $script:sim = $sim; $script:r = @{ Go = 0.0; Drv = 0; Vir = 0; DnsLent = $false }; $script:dnsSuivant = $false
    $script:proc = [Diagnostics.Process]::Start($psi)
    $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    $el.Log.Clear(); $el.Spinner.Visibility = 'Visible'; $el.Analyse.IsEnabled = $el.Lancer.IsEnabled = $false
    foreach ($x in $cases) { $x.IsEnabled = $false }
    $el.Status.Text = if ($sim) { 'Analyse en cours… (environ 1 minute)' } else { 'Nettoyage en cours… ne ferme pas l''appli.' }
    $el.Score.Text = '…'; $el.ScoreLabel.Text = if ($sim) { 'Analyse' } else { 'Nettoyage' }
    $timer.Start()
}

function Read-Ligne([string]$l) {
    if ($l -match '^=== Libéré : ([\d\s,\.]+) Go') { $script:r.Go = [double](($Matches[1] -replace '\s', '') -replace ',', '.'); $el.TJunk.Text = '{0:N2} Go' -f $script:r.Go }
    elseif ($l -match '^(\d+) pilote\(s\) à mettre à jour') { $script:r.Drv = [int]$Matches[1]; $el.TDrv.Text = "$($Matches[1]) à faire"; $el.TDrv.Foreground = & $couleur '#FBBF24' }
    elseif ($l -match 'tout est à jour') { $el.TDrv.Text = 'Oui'; $el.TDrv.Foreground = & $couleur '#4ADE80' }
    elseif ($l -match 'ATTENTION : (\d+) menace') { $script:r.Vir = [int]$Matches[1]; $el.TVir.Text = $Matches[1]; $el.TVir.Foreground = & $couleur '#F87171' }
    elseif ($l -match 'Aucune menace') { $el.TVir.Text = '0'; $el.TVir.Foreground = & $couleur '#4ADE80' }
    elseif ($l -match '^Test des DNS') { $script:dnsSuivant = $true }
    elseif ($script:dnsSuivant -and $l -match '^\s{2}(\S.*?)\s{2,}(\d+ ms)') {
        $script:dnsSuivant = $false; $script:r.DnsLent = $Matches[1] -notlike 'Actuel*'
        $el.TDns.Text = '{0} · {1}' -f ($Matches[1] -replace ' \(.*', ''), $Matches[2]
    }
}

$timer.Add_Tick({
    while ($script:lecture.IsCompleted) {
        $ligne = $script:lecture.Result
        if ($null -eq $ligne) {  # fin de la sortie : le script est terminé
            $timer.Stop(); $script:proc.WaitForExit(); $script:proc = $null
            $el.Spinner.Visibility = 'Collapsed'; $el.Analyse.IsEnabled = $el.Lancer.IsEnabled = $true
            foreach ($x in $cases) { $x.IsEnabled = $true }
            # Note de santé : fichiers inutiles (seulement à l'analyse), pilotes en retard, DNS pas optimal, menaces.
            $go = if ($script:sim) { $script:r.Go } else { 0 }
            $script:note = [int][math]::Max(0, 100 - [math]::Min(35, $go * 10) - [math]::Min(25, $script:r.Drv * 5) - $(if ($script:r.DnsLent) { 10 } else { 0 }) - 30 * $script:r.Vir)
            $el.ScoreLabel.Text = if ($script:note -ge 90) { 'Excellent' } elseif ($script:note -ge 75) { 'Bon état' } elseif ($script:note -ge 50) { 'À optimiser' } else { 'À nettoyer vite' }
            $el.Ring.Stroke = & $couleur $(if ($script:note -ge 75) { '#4ADE80' } elseif ($script:note -ge 50) { '#FBBF24' } else { '#F87171' })
            $el.Status.Text = if ($script:sim) { 'Analyse terminée. Clique sur « Nettoyer et optimiser ».' } else { 'Terminé !' }
            $script:affiche = 0; $anim.Start()
            return
        }
        Read-Ligne $ligne
        $el.Log.AppendText("$ligne`n")
        $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    }
    $el.Log.ScrollToEnd()
})

# --- Boutons
$el.Analyse.Add_Click({ Start-Tache $analyse $true })
$el.Lancer.Add_Click({
    $ids = @($cases | Where-Object IsChecked | ForEach-Object { $_.Name.Substring(4) })
    if ('dnsauto' -in $ids -and 'dns' -notin $ids) { $ids += 'dns' }
    Start-Tache ($ids -join ',') $false
})
$el.Min.Add_Click({ $win.WindowState = 'Minimized' })
$el.Close.Add_Click({ $win.Close() })
$el.Demarrage.Add_Click({ Start-Process 'ms-settings:startupapps' })
$el.Desinstaller.Add_Click({ Start-Process 'ms-settings:appsfeatures' })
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
        $script:zipUrl = ($rel.assets | Where-Object name -like '*.zip' | Select-Object -First 1).browser_download_url
        if ($script:zipUrl -and (-not $locale -or [version]$distante -gt [version]$locale)) {
            $el.Maj.Content = "Mise à jour $distante"; $el.Maj.ToolTip = "Tu as la version $locale. Clique pour passer à la $distante."; $el.Maj.Visibility = 'Visible'
        }
    } catch {}
})
$majTimer.Start()
$el.Maj.Add_Click({
    if ($script:proc) { $el.Status.Text = 'Attends la fin du nettoyage avant de mettre à jour.'; return }
    $el.Maj.IsEnabled = $false; $el.Status.Text = 'Téléchargement de la mise à jour…'
    $tmp = Join-Path $env:TEMP "jmb-maj-$PID"
    try {
        Invoke-WebRequest $script:zipUrl -OutFile "$tmp.zip" -UseBasicParsing -ErrorAction Stop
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

[void]$win.ShowDialog()
