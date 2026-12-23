# Appli « Jmb Optimizer » en WPF (intégré à Windows, rien à installer). Le travail est fait par Nettoyage.ps1, dont la sortie s'affiche en direct.
# -Desinstaller : appelé par « Applications installées » de Windows. -Nouveau : première ouverture après l'installation.
param([switch]$Desinstaller, [switch]$Nouveau)
$dir = $PSScriptRoot; $sys = [Environment]::SystemDirectory; $ps = "$sys\WindowsPowerShell\v1.0\powershell.exe"
# Seulement les modules et les chemins réservés à l'administrateur : un module ou un programme piégé posé dans le dossier de l'utilisateur serait sinon lancé en administrateur.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
$env:PSModulePath = "$sys\WindowsPowerShell\v1.0\Modules;$([Environment]::GetFolderPath('ProgramFiles'))\WindowsPowerShell\Modules"
. "$dir\Installer.ps1"
function Open-Appli([string]$d, [string]$plus = '', [switch]$Admin) {
    $o = @{ FilePath = $ps; WindowStyle = 'Hidden'; ArgumentList = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$d\Interface.ps1`"$plus" }
    if ($Admin) { $o.Verb = 'RunAs' }; Start-Process @o
}
# Déjà installée dans Program Files, même version ou plus récente : c'est elle qu'on ouvre, même en cliquant dans l'ancien dossier.
$protege = Get-DossierProtege; $installee = Test-Path -LiteralPath "$protege\Interface.ps1"
$cible = if ($installee -and (Get-VersionDe $protege) -ge (Get-VersionDe $dir)) { $protege } else { $dir }
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { try { Open-Appli $cible $(if ($Desinstaller) { ' -Desinstaller' }) -Admin } catch {}; exit }  # UAC refusé : on ne fait rien
if ($Desinstaller) { Uninstall-Appli; exit }
if ($cible -ne $dir) { Open-Appli $cible; exit }
if ($dir -ne $protege) {
    try { Install-Appli $dir; Open-Appli $protege $(if (-not $installee) { ' -Nouveau' }); exit }
    catch { $pasInstallee = $_.Exception.Message }  # copie impossible : l'appli marche quand même depuis ce dossier
}
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# Options de « NETTOYER » : "id|libellé" (id = ce que comprend Nettoyage.ps1 -Choix).
$groupes = @(
    @{ T = 'Nettoyage'; L = 'temp|Fichiers temporaires', 'navig|Caches des navigateurs et de Discord', 'crash|Rapports de plantage',
        "minia|Miniatures de l'explorateur", 'logs|Journaux Windows', "amd|Restes d'installation AMD", 'wu|Téléchargements Windows Update',
        'corbeille|Vider la corbeille', 'cookies|Cookies (te déconnecte des sites)' }
    @{ T = 'Optimisation'; L = 'dism|Composants Windows obsolètes (lent)', 'optim|Optimiser les SSD (TRIM)', 'sfc|Réparer Windows (sfc, très lent)' }
    @{ T = 'Mises à jour'; L = 'pilotes|Vérifier Windows Update et les pilotes', 'logiciels|Vérifier les logiciels (winget)' }
    @{ T = 'Sécurité et santé'; L = 'antivirus|Analyse antivirus rapide', 'sante|Santé des disques, place libre' }
    @{ T = 'Internet'; L = 'dns|Tester les 20 DNS', 'dnsauto|Passer sur le DNS le plus rapide' }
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
  <TextBlock Text="$($g.T)" FontSize="17" FontWeight="Bold" Margin="0,0,0,5"/>
  $($lignes -join "`n  ")
</StackPanel></Border>
"@
}
# Écran simple : 4 lignes au plus (programmes, fichiers, mises à jour, conseil à faire soi-même), et 2 comparaisons avant / après.
$rangs = foreach ($i in 0..3) { @"
<CheckBox Name="L$i" Style="{StaticResource Ligne}"><DockPanel>
  <TextBlock Name="L${i}Gain" DockPanel.Dock="Right" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="24" VerticalAlignment="Center" Margin="22,0,0,0"/>
  <Button Name="L${i}Liste" DockPanel.Dock="Right" Style="{StaticResource LienBtn}" Background="#1B444C" Foreground="#F3F8F6" Content="Voir la liste" VerticalAlignment="Center"/>
  <StackPanel VerticalAlignment="Center">
    <TextBlock Name="L${i}Nom" FontSize="25" FontWeight="Bold" TextTrimming="CharacterEllipsis"/>
    <TextBlock Name="L${i}Quoi" FontSize="18" Foreground="#BFD9D6" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
  </StackPanel>
</DockPanel></CheckBox>
"@ }
$compare = foreach ($i in 0..1) { @"
<StackPanel Name="A$i" Grid.Column="$($i * 2)">
  <TextBlock Name="A${i}Nom" FontSize="24" FontWeight="Bold" Margin="0,0,0,14"/>
  <Border Name="A${i}Barre0" Height="84" CornerRadius="10" Background="#25535C" HorizontalAlignment="Left" Padding="22,0"><DockPanel>
    <TextBlock Name="A${i}Val0" DockPanel.Dock="Right" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="36" VerticalAlignment="Center"/>
    <TextBlock Text="Avant" FontSize="20" Foreground="#CFE0DD" VerticalAlignment="Center"/></DockPanel></Border>
  <Border Name="A${i}Barre1" Height="84" CornerRadius="10" Background="#F3F8F6" HorizontalAlignment="Left" Padding="22,0" Margin="0,10,0,0"><DockPanel>
    <TextBlock Name="A${i}Val1" DockPanel.Dock="Right" FontFamily="{DynamicResource Titre}" FontWeight="Bold" FontSize="36" Foreground="#0B2226" VerticalAlignment="Center"/>
    <TextBlock Text="Maintenant" FontSize="20" FontWeight="SemiBold" Foreground="#0B2226" VerticalAlignment="Center"/></DockPanel></Border>
</StackPanel>
"@ }
# Tout est dessiné en 1240 x 800 puis réduit d'un bloc si l'écran est plus petit : aucun texte coupé.
$zone = [Windows.SystemParameters]::WorkArea
$echelle = [math]::Min([double]1, [math]::Min([double]$zone.Width / 1240, [double]$zone.Height / 800))  # [double] : sinon PowerShell arrondit à l'entier

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Jmb Optimizer" Width="$([math]::Floor(1240 * $echelle))" Height="$([math]::Floor(800 * $echelle))" WindowStartupLocation="CenterScreen" ResizeMode="CanMinimize"
        Background="#12343B" Foreground="#F3F8F6" FontFamily="{DynamicResource Texte}" FontSize="15" UseLayoutRounding="True">
  <WindowChrome.WindowChrome><WindowChrome CaptionHeight="$([math]::Floor(56 * $echelle))" GlassFrameThickness="0" ResizeBorderThickness="0" CornerRadius="0"/></WindowChrome.WindowChrome>
  <Window.Resources>
    <Style x:Key="Cadre"><Setter Property="Control.Template"><Setter.Value><ControlTemplate><Rectangle Stroke="#F3F8F6" StrokeThickness="3" RadiusX="12" RadiusY="12" Margin="-4"/></ControlTemplate></Setter.Value></Setter></Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="12"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar"><Grid Background="Transparent"><Track x:Name="PART_Track" IsDirectionReversed="True">
        <Track.DecreaseRepeatButton><RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0"/></Track.DecreaseRepeatButton>
        <Track.IncreaseRepeatButton><RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0"/></Track.IncreaseRepeatButton>
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#3C7A80" Margin="2,0"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
      </Track></Grid></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#0B2529"/><Setter Property="CornerRadius" Value="12"/><Setter Property="Padding" Value="20,13"/><Setter Property="Margin" Value="0,0,0,12"/>
    </Style>
    <Style x:Key="Muted" TargetType="TextBlock"><Setter Property="Foreground" Value="#A9C6C4"/><Setter Property="FontSize" Value="14"/></Style>
    <Style x:Key="Toggle" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#DCE9E7"/><Setter Property="Margin" Value="0,4"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FocusVisualStyle" Value="{StaticResource Cadre}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <DockPanel Background="Transparent">
          <Border x:Name="Track" DockPanel.Dock="Right" Width="44" Height="24" CornerRadius="6" Background="#3B656C" Margin="12,0,0,0">
            <Border x:Name="Knob" Width="18" Height="18" CornerRadius="3" Background="#A9C6C4" HorizontalAlignment="Left" Margin="3,0,0,0">
              <Border.RenderTransform><TranslateTransform/></Border.RenderTransform></Border>
          </Border>
          <ContentPresenter VerticalAlignment="Center"/>
        </DockPanel>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True">
            <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="Knob" Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.X)" To="20" Duration="0:0:0.15"/></Storyboard></BeginStoryboard></Trigger.EnterActions>
            <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="Knob" Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.X)" To="0" Duration="0:0:0.15"/></Storyboard></BeginStoryboard></Trigger.ExitActions>
            <Setter TargetName="Track" Property="Background" Value="#F5C945"/><Setter TargetName="Knob" Property="Background" Value="#0B2226"/>
          </Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#FFFFFF"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#F3F8F6"/><Setter Property="Background" Value="#25535C"/><Setter Property="Padding" Value="14,10"/><Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,8,8"/><Setter Property="FontSize" Value="14"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="BorderThickness" Value="2"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource Cadre}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.85"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="LienBtn" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#BFD9D6"/><Setter Property="FontSize" Value="15"/><Setter Property="Margin" Value="0"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
    </Style>
    <Style x:Key="Chrome" TargetType="Button" BasedOn="{StaticResource LienBtn}">
      <Setter Property="FontFamily" Value="Segoe MDL2 Assets"/><Setter Property="FontSize" Value="11"/><Setter Property="FontWeight" Value="Normal"/><Setter Property="Foreground" Value="#F3F8F6"/><Setter Property="Width" Value="48"/><Setter Property="Height" Value="48"/>
    </Style>
    <!-- Le gros bouton jaune : un seul par écran, toujours au même endroit. Il s'enfonce quand on appuie. -->
    <Style x:Key="GrosBtn" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="#0B2226"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="FocusVisualStyle" Value="{StaticResource Cadre}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Grid Background="Transparent">
          <Border CornerRadius="16" Background="#B4860F" Margin="0,10,0,0"/>
          <Border x:Name="Face" CornerRadius="16" Background="#F5C945" Margin="0,0,0,10" Padding="48,0"><ContentPresenter VerticalAlignment="Center"/></Border>
        </Grid>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Face" Property="Background" Value="#FFD95F"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="Face" Property="Margin" Value="0,8,0,2"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <!-- Une chose à régler. Tag : « ici » = en cours, « rate » = pas pu, « conseil » = à faire soi-même (pas de case). -->
    <Style x:Key="Ligne" TargetType="CheckBox">
      <Setter Property="Height" Value="108"/><Setter Property="Margin" Value="0,0,0,10"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="#F3F8F6"/><Setter Property="FocusVisualStyle" Value="{StaticResource Cadre}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="Fond" Background="#183E46" BorderBrush="Transparent" BorderThickness="2" CornerRadius="12" Padding="26,0"><DockPanel>
          <Border x:Name="Carre" DockPanel.Dock="Left" Width="38" Height="38" CornerRadius="6" BorderThickness="3" BorderBrush="#7FA3A3" Background="Transparent" VerticalAlignment="Center" Margin="0,0,26,0">
            <Grid><Path x:Name="Coche" Visibility="Collapsed" Data="M0,7 L6,13 L17,0" Stroke="#0B2226" StrokeThickness="4.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              <Path x:Name="Excl" Visibility="Collapsed" Data="M0,0 L0,13 M0,20 L0,20.1" Stroke="#F5C945" StrokeThickness="5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid></Border>
          <ContentPresenter/>
        </DockPanel></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True">
            <Setter TargetName="Fond" Property="Background" Value="#25535C"/><Setter TargetName="Carre" Property="Background" Value="#F5C945"/><Setter TargetName="Carre" Property="BorderThickness" Value="0"/><Setter TargetName="Coche" Property="Visibility" Value="Visible"/>
          </Trigger>
          <Trigger Property="Tag" Value="ici"><Setter TargetName="Fond" Property="Background" Value="#25535C"/><Setter TargetName="Carre" Property="BorderBrush" Value="#F5C945"/></Trigger>
          <Trigger Property="Tag" Value="conseil"><Setter TargetName="Carre" Property="BorderBrush" Value="Transparent"/><Setter TargetName="Excl" Property="Visibility" Value="Visible"/></Trigger>
          <Trigger Property="Tag" Value="rate"><Setter TargetName="Carre" Property="BorderBrush" Value="#F4A05D"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Fait" TargetType="TextBlock"><Setter Property="FontWeight" Value="Bold"/><Setter Property="FontSize" Value="15"/><Setter Property="Text" Value="?"/><Setter Property="TextTrimming" Value="CharacterEllipsis"/><Setter Property="HorizontalAlignment" Value="Right"/></Style>
  </Window.Resources>

  <Viewbox Stretch="Uniform"><Grid Width="1240" Height="800">
    <Grid.RowDefinitions><RowDefinition Height="56"/><RowDefinition Height="*"/></Grid.RowDefinitions>

    <!-- Barre de titre -->
    <DockPanel Margin="32,0,4,0">
      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
        <Button Name="Maj" Style="{StaticResource LienBtn}" Visibility="Collapsed" Margin="0,0,10,0" Padding="14,7" Background="#F3F8F6" Foreground="#0B2226"/>
        <Button Name="Lien" Style="{StaticResource LienBtn}" Content="Options avancées" Margin="0,0,6,0"/>
        <Button Name="Min" Style="{StaticResource Chrome}" Content="&#xE921;" ToolTip="Réduire"/>
        <Button Name="Close" Style="{StaticResource Chrome}" Content="&#xE8BB;" ToolTip="Fermer"/>
      </StackPanel>
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
        <TextBlock Text="Jmb Optimizer" FontFamily="{DynamicResource Titre}" FontWeight="Bold" FontSize="18" VerticalAlignment="Center"/>
        <TextBlock Name="Version" Style="{StaticResource Muted}" Margin="10,2,0,0" VerticalAlignment="Center"/>
      </StackPanel>
    </DockPanel>

    <!-- ===== Écran simple ===== -->
    <Grid Name="VueSimple" Grid.Row="1" Margin="32,0,32,32">
      <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="198"/></Grid.RowDefinitions>

      <StackPanel Name="PAccueil" Margin="0,40,0,0">
        <TextBlock Name="AccTitre" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="78" LineHeight="84" LineStackingStrategy="BlockLineHeight"/>
        <Grid Name="Etapes" Margin="0,66,0,0">
          <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
          <StackPanel Orientation="Horizontal"><TextBlock Text="1" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="64" Foreground="#F5C945" Margin="0,-14,18,0"/>
            <StackPanel><TextBlock Text="L'appli regarde ton PC" FontSize="26" FontWeight="Bold"/><TextBlock Text="2 minutes, rien ne change" FontSize="20" Foreground="#BFD9D6"/></StackPanel></StackPanel>
          <StackPanel Orientation="Horizontal" Grid.Column="1"><TextBlock Text="2" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="64" Foreground="#F5C945" Margin="0,-14,18,0"/>
            <StackPanel><TextBlock Text="Tu dis oui" FontSize="26" FontWeight="Bold"/><TextBlock Text="Tout est déjà coché pour toi" FontSize="20" Foreground="#BFD9D6"/></StackPanel></StackPanel>
          <StackPanel Orientation="Horizontal" Grid.Column="2"><TextBlock Text="3" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="64" Foreground="#F5C945" Margin="0,-14,18,0"/>
            <StackPanel><TextBlock Text="Tu redémarres" FontSize="26" FontWeight="Bold"/><TextBlock Text="Et c'est fini" FontSize="20" Foreground="#BFD9D6"/></StackPanel></StackPanel>
        </Grid>
        <TextBlock Name="AccSous" FontSize="24" LineHeight="34" Foreground="#BFD9D6" TextWrapping="Wrap" Margin="0,34,0,0" Visibility="Collapsed"/>
      </StackPanel>

      <StackPanel Name="PListe" Margin="0,14,0,0" Visibility="Collapsed">
        <TextBlock Name="LisTitre" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="52" LineHeight="60" LineStackingStrategy="BlockLineHeight"/>
        <TextBlock Name="LisSous" FontSize="20" Foreground="#BFD9D6" TextWrapping="Wrap" Margin="0,4,0,20"/>
$($rangs -join "`n")
      </StackPanel>

      <!-- Marche à suivre pour ce que l'appli ne peut pas faire à ta place (RAM, écran...) -->
      <StackPanel Name="PGuide" Margin="0,14,0,0" Visibility="Collapsed">
        <TextBlock Name="GuTitre" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="52" LineHeight="60" LineStackingStrategy="BlockLineHeight"/>
        <TextBlock Name="GuQuoi" FontSize="20" Foreground="#BFD9D6" TextWrapping="Wrap" Margin="0,4,0,20"/>
        <StackPanel Name="GuEtapes"/>
      </StackPanel>

      <StackPanel Name="PApres" Margin="0,14,0,0" Visibility="Collapsed">
        <TextBlock Name="ApTitre" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="60" LineHeight="68" LineStackingStrategy="BlockLineHeight"/>
        <Grid Margin="0,32,0,0">
          <Grid.ColumnDefinitions><ColumnDefinition Width="560"/><ColumnDefinition Width="56"/><ColumnDefinition Width="560"/></Grid.ColumnDefinitions>
$($compare -join "`n")
        </Grid>
        <TextBlock Name="ApNote" FontSize="20" Foreground="#BFD9D6" Margin="0,28,0,0"/>
      </StackPanel>

      <Button Name="Gros" Grid.Row="1" Style="{StaticResource GrosBtn}"><DockPanel>
        <Path Name="GrosIcone" DockPanel.Dock="Right" Width="76" Height="76" Stroke="#0B2226" StrokeThickness="9" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" VerticalAlignment="Center"/>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Name="GrosTitre" FontFamily="{DynamicResource Titre}" FontWeight="Bold" FontSize="66" LineHeight="74" LineStackingStrategy="BlockLineHeight"/>
          <TextBlock Name="GrosSous" FontSize="20" FontWeight="SemiBold" Margin="0,2,0,0"/>
        </StackPanel></DockPanel></Button>
      <Grid Name="Barre" Grid.Row="1" Margin="0,0,0,10" Visibility="Collapsed">
        <Border CornerRadius="16" Background="#25535C"/>
        <Border Name="BarreFond" CornerRadius="16" Background="#3C7A80" HorizontalAlignment="Left" Width="32">
          <Border.Triggers><EventTrigger RoutedEvent="Loaded"><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="Opacity" From="1" To="0.6" Duration="0:0:1.1" AutoReverse="True" RepeatBehavior="Forever"/></Storyboard></BeginStoryboard></EventTrigger></Border.Triggers></Border>
        <StackPanel VerticalAlignment="Center" Margin="48,0">
          <TextBlock Name="BarreTitre" FontFamily="{DynamicResource Titre}" FontWeight="Bold" FontSize="66" LineHeight="74" LineStackingStrategy="BlockLineHeight"/>
          <TextBlock Name="BarreSous" FontSize="20" FontWeight="SemiBold" Margin="0,2,0,0"/>
        </StackPanel>
      </Grid>
    </Grid>

    <!-- ===== Options avancées : tout le reste ===== -->
    <Grid Name="VueAvancee" Grid.Row="1" Margin="32,4,32,24" Visibility="Collapsed">
      <Grid.ColumnDefinitions><ColumnDefinition Width="372"/><ColumnDefinition Width="16"/><ColumnDefinition Width="372"/><ColumnDefinition Width="28"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

      <StackPanel Grid.ColumnSpan="3" Margin="0,0,0,12">
        <TextBlock Text="Options avancées" FontFamily="{DynamicResource Titre}" FontWeight="SemiBold" FontSize="34"/>
        <TextBlock Text="Coche ce que tu veux, puis appuie sur le bouton jaune." Style="{StaticResource Muted}" FontSize="16"/>
      </StackPanel>

      <StackPanel Grid.Row="1">
$($cartes[0..1] -join "`n")
      </StackPanel>
      <StackPanel Grid.Row="1" Grid.Column="2">
$($cartes[2..4] -join "`n")
        <Border Style="{StaticResource Card}"><StackPanel>
          <CheckBox Name="Boost" Style="{StaticResource Toggle}" Margin="0,0,0,2"><TextBlock Text="Mode Boost" FontSize="17" FontWeight="Bold"/></CheckBox>
          <TextBlock Name="BoostInfo" Style="{StaticResource Muted}" TextWrapping="Wrap"/>
        </StackPanel></Border>
      </StackPanel>

      <DockPanel Grid.Row="2" Grid.ColumnSpan="3">
        <Button Name="Arret" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Arrêter" FontSize="17" Padding="22,14" Margin="8,0,0,0" Visibility="Collapsed" ToolTip="Finit l'étape en cours, puis s'arrête."/>
        <Button Name="Lancer" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Lancer ce qui est coché" Background="#F5C945" Foreground="#0B2226" FontSize="17" FontWeight="Bold" Padding="22,14" Margin="8,0,0,0"/>
        <Button Name="Analyse" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Analyser" FontSize="17" Padding="22,14" Margin="12,0,0,0" ToolTip="Montre ce qui peut être nettoyé, sans rien changer."/>
        <StackPanel VerticalAlignment="Center">
          <StackPanel Orientation="Horizontal">
            <Ellipse Name="Spinner" Width="18" Height="18" Margin="0,0,10,0" Stroke="#F5C945" StrokeThickness="3" StrokeDashArray="3 2" Visibility="Collapsed" RenderTransformOrigin="0.5,0.5">
              <Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform>
              <Ellipse.Triggers><EventTrigger RoutedEvent="Loaded"><BeginStoryboard><Storyboard>
                <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:1.6" RepeatBehavior="Forever"/>
              </Storyboard></BeginStoryboard></EventTrigger></Ellipse.Triggers></Ellipse>
            <TextBlock Name="Score" FontFamily="{DynamicResource Titre}" FontWeight="Bold" FontSize="22"/>
            <TextBlock Name="ScoreLabel" FontSize="16" FontWeight="SemiBold" Margin="8,5,0,0"/>
          </StackPanel>
          <TextBlock Name="Status" Text="Analyser ne change rien : c'est un aperçu." Style="{StaticResource Muted}" TextWrapping="Wrap" MaxHeight="40"/>
          <Grid Height="4" Width="330" HorizontalAlignment="Left" Margin="0,5,0,0"><Border Background="#25535C" CornerRadius="2"/><Border Name="AvBarre" Background="#F5C945" CornerRadius="2" HorizontalAlignment="Left" Width="0"/></Grid>
        </StackPanel>
      </DockPanel>

      <DockPanel Grid.Column="4" Grid.RowSpan="3" Margin="0,6,0,0">
        <TextBlock DockPanel.Dock="Top" Text="Outils" FontSize="17" FontWeight="Bold" Margin="0,0,0,8"/>
        <UniformGrid DockPanel.Dock="Top" Columns="2" Margin="0,0,-8,4">
          <Button Name="Turbo" Style="{StaticResource Btn}" Content="Turbo détaillé" Padding="4,10" ToolTip="Montre tout ce qui se lance avec Windows et te laisse choisir quoi couper. Rien ne change sans ton accord."/>
          <Button Name="AnnulerTurbo" Style="{StaticResource Btn}" Content="Annuler le Turbo" Padding="4,10" ToolTip="Remet les réglages d'avant le Turbo."/>
          <Button Name="ToutMaj" Style="{StaticResource Btn}" Content="Tout mettre à jour" Padding="4,10" ToolTip="Montre les mises à jour Windows, pilotes et logiciels avec leur poids : tu coches ce que tu veux installer."/>
          <Button Name="Desinstaller" Style="{StaticResource Btn}" Content="Désinstaller proprement" Padding="4,10"/>
          <Button Name="GrosFichiers" Style="{StaticResource Btn}" Content="Gros fichiers" Padding="4,10"/>
          <Button Name="Demarrage" Style="{StaticResource Btn}" Content="Programmes au démarrage" FontSize="13" Padding="2,10"/>
          <Button Name="Journal" Style="{StaticResource Btn}" Content="Voir le journal" Padding="4,10"/>
          <Button Name="Restaurer" Style="{StaticResource Btn}" Content="Restauration Windows" FontSize="13" Padding="2,10" ToolTip="Ouvre l'outil de Windows pour revenir à un point de restauration : annule aussi les mises à jour et les pilotes."/>
        </UniformGrid>
        <Border DockPanel.Dock="Top" Style="{StaticResource Card}"><StackPanel>
          <Grid Margin="0,2"><TextBlock Text="Fichiers inutiles" Style="{StaticResource Muted}"/><TextBlock Name="TJunk" Style="{StaticResource Fait}"/></Grid>
          <Grid Margin="0,2"><TextBlock Text="Mises à jour" Style="{StaticResource Muted}"/><TextBlock Name="TDrv" Style="{StaticResource Fait}"/></Grid>
          <Grid Margin="0,2"><TextBlock Text="DNS le plus rapide" Style="{StaticResource Muted}"/><TextBlock Name="TDns" Style="{StaticResource Fait}"/></Grid>
          <Grid Margin="0,2"><TextBlock Text="Menaces" Style="{StaticResource Muted}"/><TextBlock Name="TVir" Style="{StaticResource Fait}"/></Grid>
        </StackPanel></Border>
        <StackPanel DockPanel.Dock="Bottom" Margin="0,10,0,0">
          <TextBlock Name="Cpu" Style="{StaticResource Muted}" FontSize="13" TextTrimming="CharacterEllipsis"/>
          <TextBlock Name="Gpu" Style="{StaticResource Muted}" FontSize="13" TextTrimming="CharacterEllipsis"/>
          <TextBlock Name="Ram" Style="{StaticResource Muted}" FontSize="13"/>
          <TextBlock Name="Disk" Style="{StaticResource Muted}" FontSize="13"/>
        </StackPanel>
        <Border Style="{StaticResource Card}" Margin="0" Padding="16,12"><DockPanel>
          <TextBlock DockPanel.Dock="Top" Text="Activité" FontSize="17" FontWeight="Bold" Margin="0,0,0,6"/>
          <TextBox Name="Log" IsReadOnly="True" Background="Transparent" BorderThickness="0" Foreground="#BFD9D6" FontFamily="Cascadia Mono, Consolas"
                   FontSize="12" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Text="Prêt."/>
        </DockPanel></Border>
      </DockPanel>
    </Grid>
  </Grid></Viewbox>
</Window>
"@

$win = [Windows.Markup.XamlReader]::Parse($xaml)
# Polices fournies avec l'appli (dossier polices, licence OFL). Absentes : Segoe UI, celle de Windows.
$win.Resources.Add('Titre', [Windows.Media.FontFamily]::new([Uri]"$dir\polices\", './#Jmb Titre, Segoe UI'))
$win.Resources.Add('Texte', [Windows.Media.FontFamily]::new([Uri]"$dir\polices\", './#Jmb Texte, Segoe UI'))
# OnLoad : l'icône est lue puis le fichier relâché ; sinon il reste verrouillé et la mise à jour ne peut pas le remplacer.
if (Test-Path "$dir\icone.ico") { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]"$dir\icone.ico", 'None', 'OnLoad') }
$el = @{}
foreach ($n in 'Maj', 'Version', 'Lien', 'Min', 'Close', 'AvBarre', 'Spinner', 'Score', 'ScoreLabel', 'Analyse', 'Lancer', 'ToutMaj', 'Status', 'Boost', 'BoostInfo', 'Cpu', 'Gpu', 'Ram', 'Disk',
               'TJunk', 'TDrv', 'TDns', 'TVir', 'Demarrage', 'Desinstaller', 'GrosFichiers', 'Journal', 'Restaurer', 'Arret', 'Log', 'Turbo', 'AnnulerTurbo',
               'VueSimple', 'VueAvancee', 'PAccueil', 'AccTitre', 'AccSous', 'Etapes', 'PListe', 'LisTitre', 'LisSous', 'PGuide', 'GuTitre', 'GuQuoi', 'GuEtapes', 'PApres', 'ApTitre', 'ApNote',
               'Gros', 'GrosTitre', 'GrosSous', 'GrosIcone', 'Barre', 'BarreFond', 'BarreTitre', 'BarreSous') { $el[$n] = $win.FindName($n) }
foreach ($i in 0..3) { foreach ($n in '', 'Nom', 'Quoi', 'Gain', 'Liste') { $el["L$i$n"] = $win.FindName("L$i$n") } }
foreach ($i in 0..1) { foreach ($n in '', 'Nom', 'Barre0', 'Val0', 'Barre1', 'Val1') { $el["A$i$n"] = $win.FindName("A$i$n") } }
$cases = foreach ($g in $groupes) { foreach ($l in $g.L) { $win.FindName('opt_' + ($l -split '\|')[0]) } }
$couleur = { param($hex) (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) }

# --- Mode Boost : mode d'alimentation « Performances optimales » (ou « Haute performance »), sinon « Utilisation normale ».
function Update-Boost {
    $actif = (powercfg /getactivescheme) -replace '.*\(([^)]+)\).*', '$1'
    $el.BoostInfo.Text = "Alimentation : $actif. Activé, le processeur reste à pleine vitesse (jeux plus fluides, un peu plus de consommation)."
}
# Infos du PC et mode d'alimentation : lus à la première ouverture des options avancées, pour que l'appli s'ouvre plus vite.
$script:avanceesPret = $false
function Initialize-Avancees {
    if ($script:avanceesPret) { return }; $script:avanceesPret = $true
    $el.Cpu.Text = 'Processeur : ' + ((Get-CimInstance Win32_Processor).Name -replace '\s+\d+-Core Processor', '').Trim()
    $el.Gpu.Text = 'Carte graphique : ' + (Get-CimInstance Win32_VideoController | Where-Object Name -notmatch 'Parsec|Virtual|Basic|Remote' | Select-Object -First 1).Name
    $el.Ram.Text = 'Mémoire : {0} Go' -f [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $c = Get-Volume C
    $el.Disk.Text = 'Disque C : {0:N0} Go libres sur {1:N0} Go' -f ($c.SizeRemaining / 1GB), ($c.Size / 1GB)
    $plans = powercfg /list
    $script:normal = '381b4222-f694-41f0-9685-ff5bb260df2e'
    $script:boostGuid = if ("$plans" -match '([0-9a-f-]{36})\s+\((Performances optimales|Ultimate Performance)\)') { $Matches[1] }
    if (-not $script:boostGuid) { $script:boostGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }  # Haute performance, présent partout
    $el.Boost.IsChecked = (powercfg /getactivescheme) -notmatch "$normal|a1841308-3541-4fab-bc81-f71556f20b4a"
    Update-Boost
    $el.Boost.Add_Click({ powercfg /setactive $(if ($el.Boost.IsChecked) { $boostGuid } else { $normal }); Update-Boost })
}

# --- Lancement de Nettoyage.ps1 et lecture de sa sortie en direct
$script:proc = $null
$timer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(120) }
$anim = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(15) }

function Set-Ring([double]$pct) { $el.AvBarre.Width = 3.3 * $pct; Set-Avance $pct }  # avancement, sur les deux écrans

# Boutons bloqués pendant un travail ; « Arrêter » prend la place de « Lancer ».
function Set-Occupe([bool]$oui, [bool]$stop = $true) {
    $el.Spinner.Visibility = if ($oui) { 'Visible' } else { 'Collapsed' }
    foreach ($b in 'Analyse', 'Lancer', 'ToutMaj', 'Turbo', 'AnnulerTurbo') { $el[$b].IsEnabled = -not $oui }
    foreach ($x in $cases) { $x.IsEnabled = -not $oui }
    $el.Arret.IsEnabled = $true
    $el.Arret.Visibility = if ($oui -and $stop) { 'Visible' } else { 'Collapsed' }; $el.Lancer.Visibility = if ($oui -and $stop) { 'Collapsed' } else { 'Visible' }
}
# « Arrêter » : une analyse ne change rien, on la coupe net. Sinon arret.flag demande au script de finir l'étape en cours puis de s'arrêter.
$fArret = "$dir\arret.flag"; $script:arret = $false; $script:sansRisque = $true; $script:stopPossible = $true
function Reset-Arret([bool]$sansRisque, [bool]$stop = $true) { $script:arret = $false; $script:sansRisque = $sansRisque; $script:stopPossible = $stop; Remove-Item -LiteralPath $fArret -ErrorAction SilentlyContinue }
function Stop-Travail {
    if (-not $script:proc -or $script:arret -or -not $script:stopPossible) { return }
    $script:arret = $true; $el.Arret.IsEnabled = $false; if ($el.VueSimple.Visibility -eq 'Visible') { Set-Lien '' }
    if ($script:sansRisque) { $null = & "$sys\taskkill.exe" /PID $script:proc.Id /T /F 2>&1 }
    else { Set-Content -LiteralPath $fArret 'x'; $el.Status.Text = $el.BarreSous.Text = "On finit l'étape en cours, puis on s'arrête" }
}
# Fin d'un travail arrêté. $false = rien à faire de spécial (pas arrêté, ou écran simple en train de régler : Start-Chose s'en occupe).
function Complete-Arret {
    Remove-Item -LiteralPath $fArret -ErrorAction SilentlyContinue
    if (-not $script:arret -or ($script:suite -and -not $script:sansRisque)) { return $false }
    $script:arret = $false; $script:apres = $null; Set-Ring 0; $el.Score.Text = ''; $el.ScoreLabel.Text = 'Arrêté'
    $el.Status.Text = if ($script:sansRisque) { "Rien n'a été changé." } else { 'Ce qui était déjà fait reste fait.' }
    if ($script:suite) { $script:suite = $null; Show-Accueil 'Arrêté.' "Rien n'a été changé. Tu peux recommencer quand tu veux." }
    $true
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
    $anim.Stop(); Set-Ring 0; Reset-Arret $sim
    $psi = New-Object Diagnostics.ProcessStartInfo $ps
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dir\Nettoyage.ps1`" -Fenetre -Choix $ids" + $(if ($sim) { ' -Simulation' }) + $(if ($sel) { " -Selection `"$sel`"" })
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $script:sim = $sim; $script:r = @{ Go = 0.0; Drv = 0; Vir = 0; Logi = 0; DnsLent = $false; Reboot = $false; Disque = $false; Illisible = $false; Bons = 0; Rates = 0 }; $script:dnsSuivant = $false
    $script:proc = [Diagnostics.Process]::Start($psi); $script:finiA = $null
    $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    $el.Log.Clear(); Set-Occupe $true
    $el.Status.Text = if ($sim) { 'Analyse en cours… (environ 1 minute)' } else { 'Nettoyage en cours… ne ferme pas l''appli.' }
    $el.Score.Text = '0%'; $el.ScoreLabel.Text = if ($sim) { 'Analyse' } else { 'En cours' }
    $timer.Start()
}

function Update-TMaj {
    $n = $script:r.Drv + $script:r.Logi
    $el.TDrv.Text = if ($n) { "$n à faire" } else { 'Tout est à jour' }; $el.TDrv.Foreground = & $couleur $(if ($n) { '#F4A05D' } else { '#8EE3B4' })
}
function Read-Ligne([string]$l) {
    if ($l -match '^##maj\|') {  # mise à jour proposée : genre|id|nom|octets
        $a = $l -split '\|', 5
        if ($script:collecte) { [void]$script:majListe.Add([pscustomobject]@{ Genre = $a[1]; Id = $a[2]; Nom = $a[3]; Octets = [double]("0$($a[4])" -replace ',', '.') }) }
    }
    elseif ($l -match '^##bilan\|(\d+)\|(\d+)') { $script:r.Bons = [int]$Matches[1]; $script:r.Rates = [int]$Matches[2] }
    elseif ($l -eq '##illisible') { $script:r.Illisible = $true; $el.TDrv.Text = 'Pas pu lire'; $el.TDrv.Foreground = & $couleur '#F4A05D' }
    elseif ($l -match '^=== Libéré : ([\d\s,\.]+) Go') { $script:r.Go = [double](($Matches[1] -replace '\s', '') -replace ',', '.'); $el.TJunk.Text = '{0:N2} Go' -f $script:r.Go }
    elseif ($l -match '^(\d+) mise\(s\) à jour Windows') { $script:r.Drv = [int]$Matches[1]; Update-TMaj }
    elseif ($l -match '^(\d+) logiciel\(s\) à mettre à jour') { $script:r.Logi = [int]$Matches[1]; Update-TMaj }  # seulement ceux à version connue
    elseif ($l -match '^(Windows Update|Logiciels) : tout est à jour') { Update-TMaj }
    elseif ($l -match 'ATTENTION : (\d+) menace') { $script:r.Vir = [int]$Matches[1]; $el.TVir.Text = $Matches[1]; $el.TVir.Foreground = & $couleur '#FF9A8A' }
    elseif ($l -match 'Aucune menace') { $el.TVir.Text = '0'; $el.TVir.Foreground = & $couleur '#8EE3B4' }
    elseif ($l -match '^Antivirus : ') { $el.TVir.Text = '?'; $el.TVir.Foreground = & $couleur '#F4A05D' }  # pas analysé (autre antivirus ou erreur)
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
        if ($ligne -like '@@pas|*') {  # avancement à l'intérieur d'une étape : @@pas|étape|%|texte|ID du logiciel
            $a = $ligne -split '\|', 5
            $pct = [math]::Min(99, [int](100 * ($script:poidsFait + $poids[$a[1]] * [double]$a[2] / 100) / $script:poidsTotal)); $el.Score.Text = "$pct%"; Set-Ring $pct
            $nom = "$(($script:majListe | Where-Object Id -eq $a[4] | Select-Object -First 1).Nom)" -replace ' \S+ → .*$', ''
            if (-not $script:arret) { $el.Status.Text = $el.BarreSous.Text = $a[3] + $(if ($nom) { " : $nom" }) }
        } elseif ($ligne -like '@@*') {  # étape finie : on avance le pourcentage, sans l'afficher dans l'activité
            $script:poidsFait += [int]$poids[$ligne.Substring(2)]
            $pct = [math]::Min(99, [int](100 * $script:poidsFait / $script:poidsTotal))  # 100 % seulement quand le script est vraiment fini
            $el.Score.Text = "$pct%"; Set-Ring $pct
            if ($ligne -eq '@@amd' -and $script:sim) { $el.BarreSous.Text = 'On cherche les mises à jour' }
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
    $timer.Stop(); $ok = $script:proc.ExitCode -eq 0; $script:proc = $null; $script:lecture = $null; $script:finiA = $null
    Set-Occupe $false
    if ($script:installe) { $script:majPret = $false; $el.ToutMaj.Content = 'Tout mettre à jour' }
    if (Complete-Arret) { return }
    if ($script:collecte) {
        $script:majPret = $true
        $el.ToutMaj.Content = if ($script:majListe.Count) { "Mettre à jour ($($script:majListe.Count))" } elseif ($script:r.Illisible) { $script:majPret = $false; 'Tout mettre à jour' } else { 'Tout est à jour' }
    }
    # Note de santé : fichiers inutiles (seulement à l'analyse), mises à jour en retard, DNS pas optimal, menaces, disque malade, redémarrage en attente.
    $go = if ($script:sim) { $script:r.Go } else { 0 }
    $script:note = [int][math]::Max(0, 100 - [math]::Min(35, $go * 10) - [math]::Min(25, ($script:r.Drv + $script:r.Logi) * 2) - $(if ($script:r.DnsLent) { 10 } else { 0 }) - 30 * $script:r.Vir - $(if ($script:r.Disque) { 40 } else { 0 }) - $(if ($script:r.Reboot) { 5 } else { 0 }))
    $el.ScoreLabel.Text = if ($script:note -ge 90) { 'Excellent' } elseif ($script:note -ge 75) { 'Bon état' } elseif ($script:note -ge 50) { 'À optimiser' } else { 'À nettoyer vite' }
    $el.Status.Text = if ($script:sim) { 'Analyse terminée. Appuie sur « Lancer ce qui est coché ».' } elseif ($script:r.Rates) { "$($script:r.Bons) mise(s) à jour faite(s), $($script:r.Rates) ratée(s). Ferme tes logiciels et réessaie." } else { 'Terminé !' }
    if ($script:suite) { $s = $script:suite; $script:suite = $null; & $s $ok; return }  # écran simple : étape suivante
    $script:affiche = 0; $anim.Start()
    if ($enBas) { $el.Log.ScrollToEnd() }
    if ($script:apres -eq 'choix') { $script:apres = $null; Show-ChoixMaj }  # « Tout mettre à jour » sans analyse avant : la liste est prête
})

# --- Fenêtre de choix (mises à jour, gros fichiers, désinstallation, restes) : liste à cocher, renvoie les éléments cochés.
# Chaque élément : Texte, Detail, Valeur, Coche, et Octets (facultatif : affiche le poids total de ce qui est coché).
function Show-Choix([string]$titre, [string]$info, $items, [string]$bouton, [switch]$Recherche) {
    $d = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="780" Height="660" WindowStartupLocation="CenterOwner"
        Background="#12343B" Foreground="#F3F8F6" FontFamily="{DynamicResource Texte}" FontSize="15" ShowInTaskbar="False">
  <DockPanel Margin="22">
    <TextBlock Name="Titre" DockPanel.Dock="Top" FontFamily="{DynamicResource Titre}" FontSize="28" FontWeight="SemiBold"/>
    <TextBlock Name="Info" DockPanel.Dock="Top" Foreground="#A9C6C4" TextWrapping="Wrap" Margin="0,4,0,12"/>
    <TextBox Name="Filtre" DockPanel.Dock="Top" Margin="0,0,0,12" Padding="10,7" Background="#0B2529" Foreground="#F3F8F6" BorderBrush="#25535C" CaretBrush="#F3F8F6" ToolTip="Rechercher"/>
    <DockPanel DockPanel.Dock="Bottom" Margin="0,14,0,0">
      <Button Name="Ok" DockPanel.Dock="Right" Style="{DynamicResource Btn}" Background="#F5C945" Foreground="#0B2226" FontWeight="Bold" Margin="8,0,0,0"/>
      <Button Name="Annuler" DockPanel.Dock="Right" Style="{DynamicResource Btn}" Content="Annuler" Margin="0"/>
      <Button Name="Tout" Style="{DynamicResource Btn}" Content="Tout cocher" Margin="0,0,8,0"/>
      <Button Name="Max" Style="{DynamicResource Btn}" Content="Mode MAX" Foreground="#F4A05D" Margin="0,0,8,0" Visibility="Collapsed" ToolTip="Coche aussi les lignes orange, sauf les applis à désinstaller"/>
      <Button Name="Rien" Style="{DynamicResource Btn}" Content="Tout décocher" Margin="0,0,12,0"/>
      <TextBlock Name="Total" Foreground="#A9C6C4" VerticalAlignment="Center"/>
    </DockPanel>
    <Border Style="{DynamicResource Card}" Margin="0"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Name="Liste" Margin="0,0,14,0"/></ScrollViewer></Border>
  </DockPanel>
</Window>
'@)
    $d.Resources.MergedDictionaries.Add($win.Resources); if ($win.IsLoaded) { $d.Owner = $win }; $d.Title = $titre; $script:dlg = $d
    foreach ($n in 'Titre', 'Info', 'Filtre', 'Ok', 'Annuler', 'Tout', 'Max', 'Rien', 'Total', 'Liste') { Set-Variable "c_$n" $d.FindName($n) -Scope Script }
    $c_Titre.Text = $titre; $c_Info.Text = $info; $c_Ok.Content = $bouton
    if (-not $Recherche) { $c_Filtre.Visibility = 'Collapsed' }
    $gris = & $couleur '#A9C6C4'
    $niveaux = [bool]($items | Where-Object { $_.Niveau }); $groupe = ''  # Turbo : titres de groupe, texte vert ou orange
    if ($items | Where-Object Niveau -eq 'orange') { $c_Tout.Content = 'Cocher les verts'; $c_Max.Visibility = 'Visible' }
    foreach ($i in $items) {
        if ($i.Groupe -and $i.Groupe -ne $groupe) {
            $groupe = $i.Groupe
            [void]$c_Liste.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $groupe; FontSize = 16; FontWeight = 'SemiBold'; Margin = '0,14,0,4' }))
        }
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $i.Texte; TextWrapping = 'Wrap'; Foreground = $(& $couleur $(if ($i.Niveau -eq 'vert') { '#8EE3B4' } elseif ($i.Niveau) { '#F4A05D' } else { '#DCE9E7' })) }))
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
    $script:valide = [bool]$d.ShowDialog()
    if ($script:valide) { $c_Liste.Children | Where-Object IsChecked | ForEach-Object Tag }
}

# --- Tout mettre à jour : tu coches ce que tu installes, avec le poids de chaque téléchargement.
function Get-ItemsMaj {
    $genres = @{ windows = 'Windows'; pilote = 'Pilote (point de restauration créé avant)'; gpu = 'Carte graphique : déconseillé, passe par AMD Adrenalin ou NVIDIA App'; logiciel = 'Logiciel'
                 inconnu = 'Logiciel à version inconnue : peut juste réinstaller la même version (souvent il se met à jour tout seul)' }
    $ordre = @{ windows = 0; pilote = 1; gpu = 2; logiciel = 3; inconnu = 4 }
    foreach ($m in $script:majListe | Sort-Object { $ordre[$_.Genre] }, Nom) {
        [pscustomobject]@{ Texte = "$($m.Nom)   ·   $(Taille $m.Octets)"; Detail = $genres[$m.Genre]; Valeur = $m.Id; Coche = $m.Genre -notin 'gpu', 'inconnu'; Octets = $m.Octets }
    }
}
$infoMaj = 'Décoche ce que tu ne veux pas installer. Ferme les logiciels concernés avant (sinon leur mise à jour peut échouer).'
function Show-ChoixMaj {
    if (-not $script:majListe.Count) { $el.Status.Text = if ($script:r.Illisible) { "Les logiciels n'ont pas pu être vérifiés. Réessaie, ou passe par le Microsoft Store." } else { 'Tout est à jour.' }; return }
    $choix = @(Show-Choix 'Choisis les mises à jour' $infoMaj @(Get-ItemsMaj) 'METTRE À JOUR' -Recherche)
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
        Where-Object { $_.DisplayName -and $_.UninstallString -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName -and -not $_.ReleaseType -and $_.PSChildName -ne 'JmbOptimizer' } | Sort-Object DisplayName -Unique
}
$desTimer = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromSeconds(1) }
$desTimer.Add_Tick({ if (-not (Test-Path -LiteralPath $script:prog.PSPath)) { Find-Restes } })  # entrée disparue = désinstalleur fini

function Start-Desinstall {
    if (-not $script:file.Count) { $script:prog = $null; $el.Desinstaller.Content = 'Désinstaller proprement'; return }
    $script:prog = $script:file.Dequeue()
    $s = $script:prog.UninstallString -replace '(?i)^msiexec(\.exe)?\s+/i', 'MsiExec.exe /X'  # MSI : /I ouvre « modifier », /X désinstalle
    if ($s -notmatch '^"' -and $s -match '^(.+?\.exe)(.*)$' -and (Test-Path -LiteralPath $Matches[1])) { $s = "`"$($Matches[1])`"$($Matches[2])" }  # chemin avec espaces sans guillemets
    $el.Status.Text = "Désinstallation de $($script:prog.DisplayName) : suis sa fenêtre. Les restes seront cherchés à la fin."
    $el.Desinstaller.Content = 'Chercher les restes'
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
    if ($script:prog) { Find-Restes; return }  # bouton « Chercher les restes » pendant une désinstallation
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
    Reset-Arret ($mode -in 'Scan', 'Mesure') ($mode -ne 'Annuler')
    $psi = New-Object Diagnostics.ProcessStartInfo $ps
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$dir\Turbo.ps1`" -Mode $mode"
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $anim.Stop(); $script:turboMode = $mode
    $script:proc = [Diagnostics.Process]::Start($psi); $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    $el.Log.Clear(); Set-Occupe $true $script:stopPossible
    Set-Ring 0; $el.Score.Text = '0%'; $el.ScoreLabel.Text = 'Turbo'
    $el.Status.Text = switch ($mode) { 'Scan' { 'Analyse complète du PC… (1 à 2 minutes, rien n''est changé)' } 'Appliquer' { 'Turbo en cours… ne ferme pas l''appli.' } default { 'Remise des réglages d''avant…' } }
    $turboTimer.Start()
}
$turboTimer.Add_Tick({
    while ($script:lecture -and $script:lecture.IsCompleted) {
        if ($script:lecture.Status -ne 'RanToCompletion' -or $null -eq $script:lecture.Result) { $script:lecture = $null; break }
        $ligne = $script:lecture.Result
        if ($ligne -match '^@@(\d+)$') { $el.Score.Text = "$($Matches[1])%"; Set-Ring ([int]$Matches[1]) } else { $el.Log.AppendText("$ligne`n"); if ($ligne -match '^  Fait : (.+)' -and -not $script:arret) { $el.BarreSous.Text = "Fait : $($Matches[1])" } }
        $script:lecture = $script:proc.StandardOutput.ReadLineAsync()
    }
    if ($script:lecture -or -not $script:proc.HasExited) { return }
    $turboTimer.Stop(); $rate = $script:proc.ExitCode -ne 0; $script:proc = $null
    Set-Occupe $false; Update-Turbo
    if (Complete-Arret) { return }
    if ($script:suite) { $s = $script:suite; $script:suite = $null; & $s (-not $rate); return }  # écran simple : étape suivante
    if ($rate) { $el.Score.Text = '!'; $el.Status.Text = 'Le Turbo s''est arrêté sur une erreur : regarde l''activité.'; return }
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

# ================= ÉCRAN SIMPLE =================
# Un seul gros bouton jaune par écran, toujours au même endroit. Parcours : regarder > montrer > régler > redémarrer > comparer.
# Il ne propose que ce qui est sans risque (lignes vertes du Turbo) ; la corbeille, les cookies et le reste sont dans les options avancées.
$rapide = 'temp,navig,crash,minia,logs,amd'
$icones = @{ fleche = 'M10,38 L64,38 M42,14 L66,38 L42,62'; redemarrer = 'M60,24 A27,27 0 1 0 65,38 M62,6 L62,25 L43,25'; coche = 'M12,40 L30,58 L64,20' }
$script:suite = $null; $script:plage = $null; $script:avance = 0
function Nb([int]$n, [string]$un, [string]$plusieurs) { if ($n -gt 1) { "$n $plusieurs" } else { "$n $un" } }
function Show-Page([string]$p) { foreach ($n in 'PAccueil', 'PListe', 'PGuide', 'PApres') { $el[$n].Visibility = if ($n -eq $p) { 'Visible' } else { 'Collapsed' } } }
function Set-Lien([string]$texte, $action) { $el.Lien.Content = $texte; $el.Lien.Visibility = if ($texte) { 'Visible' } else { 'Collapsed' }; $script:lienAction = $action }
function Set-Gros([string]$titre, [string]$sous, [string]$icone, $action) {
    $script:plage = $null; $script:grosAction = $action
    $el.GrosTitre.Text = $titre; $el.GrosSous.Text = $sous; $el.GrosIcone.Data = [Windows.Media.Geometry]::Parse($icones[$icone])
    $el.Barre.Visibility = 'Collapsed'; $el.Gros.IsEnabled = $true; $el.Gros.Visibility = 'Visible'; [void]$el.Gros.Focus()
}
function Set-Barre([string]$sous, [switch]$SansArret) {
    $script:avance = 0; $el.BarreTitre.Text = '0 %'; $el.BarreFond.Width = 32; $el.BarreSous.Text = $sous
    $el.Gros.Visibility = 'Collapsed'; $el.Barre.Visibility = 'Visible'
    if ($SansArret) { Set-Lien '' } else { Set-Lien 'Arrêter' { Stop-Travail } }
}
# $script:plage : part de la barre occupée par l'étape en cours (0 à 60 %, puis 60 à 100 %...). Elle ne recule jamais.
function Set-Avance([double]$pct) {
    if (-not $script:plage) { return }
    $p = [int]($script:plage[0] + ($script:plage[1] - $script:plage[0]) * $pct / 100)
    if ($p -lt $script:avance) { return }
    $script:avance = $p; $el.BarreTitre.Text = "$p %"; $el.BarreFond.Width = [math]::Max([double]32, 11.76 * $p)
}
function Show-Accueil([string]$titre = "Ton PC est lent ?`nAppuie sur le bouton jaune.", [string]$sous = '') {
    Show-Page 'PAccueil'; $el.AccTitre.Text = $titre; $el.AccSous.Text = $sous
    $el.AccSous.Visibility = if ($sous) { 'Visible' } else { 'Collapsed' }; $el.Etapes.Visibility = if ($sous) { 'Collapsed' } else { 'Visible' }
    Set-Lien 'Options avancées' { Show-Avancees }
    Set-Gros 'Vérifier mon PC' "L'appli te demande avant de changer quoi que ce soit" 'fleche' { Start-Examen }
}
function Show-Avancees {
    $el.VueSimple.Visibility = 'Collapsed'; $el.VueAvancee.Visibility = 'Visible'
    [void]$win.Dispatcher.BeginInvoke([Action]{ Initialize-Avancees }, [Windows.Threading.DispatcherPriority]::Background)
    Set-Lien 'Retour' {
        if ($script:proc -or $script:job -or $script:prog) { $el.Status.Text = 'Attends la fin de ce qui est en cours.'; return }
        $el.VueAvancee.Visibility = 'Collapsed'; $el.VueSimple.Visibility = 'Visible'; Show-Accueil
    }
}

# 1. Regarder : rien ne change.
function Start-Examen {
    Show-Page 'PAccueil'; $el.AccTitre.Text = "Attends 2 minutes,`non regarde ton PC."; $el.AccSous.Visibility = 'Collapsed'; $el.Etapes.Visibility = 'Visible'
    Set-Barre 'On cherche les fichiers inutiles'; $script:plage = 0, 60
    $script:suite = { param($ok)
        $script:netOk = $ok; $script:plage = 60, 100; $el.BarreSous.Text = "On regarde ce qui s'ouvre tout seul"
        $script:suite = { param($ok) Show-Trouve $ok }
        Start-Turbo 'Scan'
    }
    Start-Tache "$rapide,pilotes,logiciels" $true
}

# 2. Montrer : trois lignes au plus, déjà cochées. « Voir la liste » montre le détail et permet de décocher.
function Show-Trouve([bool]$turboOk) {
    $scan = if ($turboOk) { Import-Clixml "$dir\Turbo\scan.xml" }
    $script:verts = @($scan.Items | Where-Object { $_ -and $_.Niveau -eq 'vert' -and $_.Cat -ne 'appli' })
    $script:majs = @(Get-ItemsMaj)
    $script:conseils = @($scan.Conseils | Where-Object { $_ })
    $script:choses = @()
    if (Get-Coches 'verts') {
        $script:choses += @{ Id = 'prog'; Poids = 10; Fait = 'On coupe ce qui ne sert à rien'
            Liste = { Select-Liste 'verts' 'Ce qui sera coupé ou réglé' 'Décoche ce que tu veux garder. Tout se remet ensuite, sauf les protections rallumées, qui restent actives.' } }
    }
    if ($script:netOk -and $script:r.Go -ge 0.05) {
        $script:choses += @{ Id = 'fichiers'; Poids = 15; Fait = 'On supprime les fichiers inutiles'; Nom = 'Des fichiers inutiles prennent de la place'; Gain = '{0:N1} Go à libérer' -f $script:r.Go
            Quoi = 'Windows les recrée si besoin. Tes photos, tes documents et tes jeux restent là.' }
    }
    if (Get-Coches 'majs') {
        $script:choses += @{ Id = 'maj'; Poids = 75; Fait = 'On installe les mises à jour, ça peut être long'; Quoi = "C'est le plus long. Ferme tes logiciels avant."
            Liste = { Select-Liste 'majs' 'Mises à jour' $infoMaj } }
    }
    if (-not $script:choses -and -not $script:conseils) {
        if (-not $turboOk -and -not $script:netOk) {
            Show-Accueil "L'analyse n'a pas marché." "Redémarre ton PC et réessaie. Le détail est dans les options avancées, bouton « Voir le journal »."
            $el.GrosTitre.Text = 'Réessayer'; return
        }
        if ($script:r.Illisible -or -not $script:netOk) { Show-Accueil 'Rien à régler.' "Les mises à jour n'ont pas pu être vérifiées. Réessaie plus tard, ou regarde dans Paramètres > Windows Update et dans le Microsoft Store." }
        else { Show-Accueil 'Ton PC est déjà au top.' 'Rien à couper, rien à nettoyer, tout est à jour.' }
        Set-Gros "C'est bon, fermer" 'Tu peux jouer' 'coche' { $win.Close() }; return
    }
    $script:ligneConseil = if ($script:conseils) { $script:choses.Count } else { -1 }
    $n = $script:choses.Count + [int][bool]$script:conseils
    foreach ($i in 0..3) {
        $c = $script:choses[$i]; $l = $el["L$i"]; $l.Height = if ($n -gt 3) { 78 } else { 108 }
        $l.Visibility = if ($c) { 'Visible' } else { 'Collapsed' }; if (-not $c) { continue }
        $c.L = $i; $l.Tag = $null; $l.IsChecked = $true; $l.IsHitTestVisible = $l.Focusable = $true
        $el["L${i}Liste"].Content = 'Voir la liste'; $el["L${i}Liste"].Visibility = if ($c.Liste) { 'Visible' } else { 'Collapsed' }
    }
    Show-Choses
}
function Show-Choses {
    Show-Page 'PListe'; Set-Lien 'Retour' { Show-Accueil }; Show-LigneConseil; $script:retourGuide = { Show-Choses }
    $n = $script:choses.Count + [int][bool]$script:conseils
    $el.LisTitre.Text = if ($n -gt 1) { "$n choses ralentissent ton PC" } else { '1 chose ralentit ton PC' }
    if (-not $script:choses) {
        $el.LisSous.Text = "Le reste est bon. L'appli ne peut pas faire ce réglage à ta place, mais elle te montre comment."
        Set-Gros 'Voir comment faire' 'Quelques minutes, étape par étape' 'fleche' { Show-Conseil 0 }; return
    }
    # Pas de promesse exagérée : couper des programmes aide surtout le démarrage, et les jeux seulement quand la mémoire manque.
    $go = [math]::Round((New-Object Microsoft.VisualBasic.Devices.ComputerInfo).TotalPhysicalMemory / 1GB)
    $el.LisSous.Text = "Appuie sur le bouton jaune, ou décoche une ligne si tu n'en veux pas.`n" + $(if ($go -ge 15) { "À quoi t'attendre : un démarrage plus rapide et plus de place. Avec $go Go de mémoire, peu de différence dans les jeux." } else { "À quoi t'attendre : un démarrage plus rapide, et moins de ralentissements en jeu avec tes $go Go de mémoire." })
    Set-Gros '' '' 'fleche' { Start-Regler }; Update-Choses
}
# Ce que l'appli ne peut pas faire à ta place : une ligne sans case, qui ouvre la marche à suivre.
function Show-LigneConseil {
    $i = $script:ligneConseil; if ($i -lt 0) { return }
    $c = $script:conseils[0]; $n = $script:conseils.Count; $l = $el["L$i"]
    $l.Visibility = 'Visible'; $l.Tag = 'conseil'; $l.IsChecked = $false; $l.IsHitTestVisible = $l.Focusable = $true
    $el["L${i}Nom"].Text = $c.Titre; $el["L${i}Quoi"].Text = "À faire toi-même. $($c.Quoi)"; $el["L${i}Gain"].Visibility = 'Collapsed'
    $el["L${i}Liste"].Content = if ($n -gt 1) { "Voir les $n conseils" } else { 'Comment faire' }; $el["L${i}Liste"].Visibility = 'Visible'
}
$guides = @{
    bios      = @('Redémarrer dans le BIOS', "Enregistre d'abord ce que tu as d'ouvert", 'redemarrer', { Start-Bios })
    affichage = @('Ouvrir les réglages', "La page d'affichage de Windows", 'fleche', { Start-Process 'ms-settings:display-advanced' })
    barre     = @('Ouvrir les réglages', 'La page de la barre des tâches de Windows', 'fleche', { Start-Process 'ms-settings:taskbar' })
    gros      = @('Voir mes gros fichiers', "Rien n'est supprimé sans ton accord", 'fleche', { Show-Avancees; $el.GrosFichiers.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
    lire      = @("J'ai compris", '', 'coche', { & $script:retourGuide })
}
function Show-Conseil([int]$k) {
    $script:conseilVu = $k; $c = $script:conseils[$k]; $n = $script:conseils.Count
    $el.GuTitre.Text = $c.Titre; $el.GuQuoi.Text = $c.Quoi; $el.GuEtapes.Children.Clear(); $num = 0
    foreach ($e in $c.Etapes) {
        $num++; $d = New-Object Windows.Controls.DockPanel -Property @{ Margin = '0,0,0,12' }
        $t = New-Object Windows.Controls.TextBlock -Property @{ Text = "$num"; Width = 46; FontSize = 34; LineHeight = 34; LineStackingStrategy = 'BlockLineHeight'; FontWeight = 'SemiBold'; Foreground = (& $couleur '#F5C945'); VerticalAlignment = 'Top' }
        $t.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, 'Titre')
        [void]$d.Children.Add($t); [void]$d.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $e; FontSize = 21; TextWrapping = 'Wrap'; VerticalAlignment = 'Center' })); [void]$el.GuEtapes.Children.Add($d)
    }
    Show-Page 'PGuide'
    if ($k + 1 -lt $n) { Set-Lien "Conseil suivant ($($k + 2) sur $n)" { Show-Conseil ($script:conseilVu + 1) } } else { Set-Lien 'Retour' { & $script:retourGuide } }
    $g = $guides[$(if ($c.Action) { "$($c.Action)" } else { 'lire' })]; Set-Gros $g[0] $g[1] $g[2] $g[3]
}
function Start-Bios {
    $null = & "$sys\shutdown.exe" /r /fw /t 0 2>&1
    if (-not $LASTEXITCODE) { return }
    $el.GuQuoi.Text = "Ton PC ne sait pas ouvrir le BIOS tout seul : redémarre, puis appuie plusieurs fois sur la touche indiquée."
    Set-Gros 'Redémarrer mon PC' "Enregistre d'abord ce que tu as d'ouvert" 'redemarrer' { Start-Redemarrage }
}
function Update-Choses {
    foreach ($c in $script:choses) {
        if ($c.Id -eq 'prog') {
            $v = @(Get-Coches 'verts'); $d = @($v | Where-Object Cat -eq 'demarrage'); $a = $v.Count - $d.Count
            $ram = ($d | Measure-Object Ram -Sum).Sum
            $c.Gain = if ($ram -ge 50MB) { "$(Taille $ram) de mémoire" } else { '' }
            if ($d) {
                $c.Nom = Nb $d.Count "programme s'ouvre pour rien" "programmes s'ouvrent pour rien"
                $c.Quoi = (($d | Select-Object -First 3 | ForEach-Object Texte) -join ', ') + $(if ($d.Count -gt 3) { '… ' } else { '. ' }) + $(if ($a) { "Et $(Nb $a 'réglage' 'réglages') de Windows." } else { 'Tu pourras les ouvrir toi-même.' })
            } else { $c.Nom = Nb $a 'réglage de Windows à corriger' 'réglages de Windows à corriger'; $c.Quoi = (($v | Sort-Object { $_.Texte -notmatch ' ' } | Select-Object -First 3 | ForEach-Object Texte) -join ', ') + $(if ($a -gt 3) { '…' }) }
        }
        if ($c.Id -eq 'maj') {
            $v = @(Get-Coches 'majs'); $o = ($v | Measure-Object Octets -Sum).Sum
            $c.Nom = Nb $v.Count 'mise à jour attend' 'mises à jour attendent'; $c.Gain = if ($o) { "$(Taille $o) à télécharger" } else { '' }
        }
        $i = $c.L; $el["L${i}Nom"].Text = $c.Nom; $el["L${i}Quoi"].Text = $c.Quoi; $el["L${i}Gain"].Text = $c.Gain
        $el["L${i}Gain"].Visibility = if ($c.Gain) { 'Visible' } else { 'Collapsed' }
    }
    $n = @($script:choses | Where-Object { $el["L$($_.L)"].IsChecked }).Count
    $el.Gros.IsEnabled = $n -gt 0
    $el.GrosTitre.Text = if (-not $n) { 'Coche une ligne' } elseif ($n -eq $script:choses.Count) { if ($n -gt 1) { 'Tout régler' } else { 'Régler ça' } } elseif ($n -gt 1) { "Régler ces $n choses" } else { 'Régler cette chose' }
    $el.GrosSous.Text = if ($n) { 'Laisse ton PC allumé pendant ce temps' } else { '' }
}
# Détail d'une ligne : $nom = 'verts' ou 'majs'. Annuler la fenêtre ne change rien ; tout décocher décoche la ligne.
function Get-Coches([string]$nom) { (Get-Variable $nom -Scope Script).Value | Where-Object { $_.Coche } }
function Select-Liste([string]$nom, [string]$titre, [string]$info) {
    $tous = @((Get-Variable $nom -Scope Script).Value)
    $choix = @(Show-Choix $titre $info $tous 'VALIDER' -Recherche)
    if (-not $script:valide) { return }
    $id = if ($nom -eq 'verts') { 'prog' } else { 'maj' }
    if ($choix) { foreach ($x in $tous) { $x.Coche = $choix -contains $x } }
    foreach ($c in $script:choses) { if ($c.Id -eq $id) { $el["L$($c.L)"].IsChecked = [bool]$choix } }
    Update-Choses
}

# 3. Régler : une chose après l'autre, chaque ligne montre où ça en est.
function Start-Regler {
    $script:file3 = New-Object Collections.Queue; $script:faites = @(); $script:ratees = 0
    $script:arret = $false; if ($script:ligneConseil -ge 0) { $el["L$($script:ligneConseil)"].IsHitTestVisible = $false; $el["L$($script:ligneConseil)Liste"].Visibility = 'Collapsed' }
    $total = 0; foreach ($c in $script:choses) { if ($el["L$($c.L)"].IsChecked) { $script:file3.Enqueue($c); $total += $c.Poids } else { $el["L$($c.L)"].Visibility = 'Collapsed' } }
    if (-not $total) { return }
    $fait = 0
    foreach ($c in $script:file3) {
        $i = $c.L; $c.Plage = @((100 * $fait / $total), (100 * ($fait + $c.Poids) / $total)); $fait += $c.Poids
        $el["L$i"].IsChecked = $false; $el["L$i"].IsHitTestVisible = $el["L$i"].Focusable = $false
        $el["L${i}Liste"].Visibility = 'Collapsed'; $el["L${i}Gain"].Text = 'Après'; $el["L${i}Gain"].Visibility = 'Visible'
    }
    $el.LisTitre.Text = "On s'en occupe"; $el.LisSous.Text = "Tu n'as rien à faire. Laisse ton PC allumé."
    Set-Barre ''; Start-Chose
}
function Start-Chose {
    if ($script:arret) {  # « Arrêter » : le reste n'est pas lancé
        foreach ($c in $script:file3) { $el["L$($c.L)Gain"].Text = 'Pas fait' }; $script:file3.Clear(); Show-Fini; return
    }
    if (-not $script:file3.Count) { Show-Fini; return }
    $script:chose = $c = $script:file3.Dequeue(); $i = $c.L
    $el["L$i"].Tag = 'ici'; $el["L${i}Gain"].Text = 'En cours'; $el.BarreSous.Text = $c.Fait; $script:plage = $c.Plage
    $script:suite = { param($ok)
        $b = $script:r.Bons; $x = $script:r.Rates; $maj = $script:chose.Id -eq 'maj'
        if ($maj -and $x -and -not $b) { $ok = $false }  # aucune mise à jour n'est passée : ce n'est pas « Fait »
        $i = $script:chose.L; $el["L$i"].Tag = if ($ok) { $null } else { 'rate' }; $el["L$i"].IsChecked = $ok -and -not $script:arret; $el["L${i}Gain"].Text = if (-not $ok) { 'Pas pu' } elseif ($script:arret) { 'Arrêté' } elseif ($maj -and $x) { "$b sur $($b + $x)" } else { 'Fait' }
        if ($ok) { $script:faites += $script:chose.Id }; if (-not $ok -or ($maj -and $x)) { $script:ratees++ }
        Start-Chose
    }
    switch ($c.Id) {
        'prog'     { Get-Coches 'verts' | Export-Clixml "$dir\Turbo\choix.xml" -Depth 6 -Encoding UTF8; Start-Turbo 'Appliquer' }
        'fichiers' { Start-Tache $rapide $false }
        'maj'      { Start-Tache 'majpilotes,logiciels' $false ((Get-Coches 'majs' | ForEach-Object Valeur) -join ',') }
    }
}
function Start-Redemarrage { & "$sys\shutdown.exe" /r /t 0 }  # sans /f : un logiciel avec un travail non enregistré peut encore l'arrêter
function Show-Fini {
    Show-Page 'PListe'; Show-LigneConseil; $script:retourGuide = { Show-Fini }
    $redemarrer = 'prog' -in $script:faites -or 'maj' -in $script:faites
    $el.LisTitre.Text = if ($script:arret) { "C'est arrêté$(if ($redemarrer) { ', redémarre ton PC' })" } elseif (-not $script:faites) { "Ça n'a pas marché" } elseif ($redemarrer) { "C'est fait, redémarre ton PC" } else { "C'est fait" }
    $el.LisSous.Text = if ($script:arret) { 'Ce qui était déjà fait reste fait. Relance l''appli quand tu veux pour la suite.' }
                       elseif ($script:ratees) { 'Une partie a raté : redémarre et recommence. Le détail est dans les options avancées, bouton « Voir le journal ».' }
                       elseif ('prog' -in $script:faites) { "Rouvre l'appli après le redémarrage : tu verras la différence." } else { 'Tout est réglé.' }
    if ($script:ligneConseil -ge 0) { $el.LisSous.Text += "`nIl te reste un réglage à faire toi-même : regarde la dernière ligne avant de redémarrer." }
    if ($redemarrer) {
        Set-Lien 'Redémarrer plus tard' { Show-Accueil }
        Set-Gros 'Redémarrer mon PC' "Enregistre d'abord ce que tu as d'ouvert" 'redemarrer' { Start-Redemarrage }
    } else { Set-Lien 'Retour' { Show-Accueil }; Set-Gros "C'est bon, fermer" 'Tu peux jouer' 'coche' { $win.Close() } }
}

# 4. Comparer : au premier lancement après le redémarrage. Turbo\vu.txt retient le Turbo déjà montré.
function Get-TurboAVoir {
    if (-not (Test-Path "$dir\Turbo\etat.xml")) { return }
    $d = [datetime](Import-Clixml "$dir\Turbo\etat.xml").Date
    if ((Get-CimInstance Win32_OperatingSystem).LastBootUpTime -gt $d -and "$(Get-Content "$dir\Turbo\vu.txt" -ErrorAction SilentlyContinue)" -ne "$($d.Ticks)") { $d }
}
function Start-Comparer($date) {
    Show-Page 'PAccueil'; $el.AccTitre.Text = "Attends un instant,`non compare avec avant."; $el.Etapes.Visibility = 'Hidden'
    Set-Barre 'On mesure ton PC'; $script:plage = 0, 100; $script:dateTurbo = $date
    $script:suite = { param($ok) if ($ok) { Show-Apres (Import-Clixml "$dir\Turbo\mesure.xml") } else { Show-Accueil } }
    Start-Turbo 'Mesure'
}
function Show-Apres($x) {
    Set-Content "$dir\Turbo\vu.txt" "$($script:dateTurbo.Ticks)"
    $a = $x.Avant; $m = $x.Mesure; $paires = @()
    if ($a.Boot -and $m.Boot -and $m.BootDate -gt $script:dateTurbo) { $paires += , @('Temps pour démarrer', $a.Boot, $m.Boot, { param($v) '{0:N0} s' -f $v }) }
    $paires += , @('Mémoire prise', $a.Ram, $m.Ram, { param($v) Taille $v })
    $paires += , @('Programmes et services actifs', $a.Processus, $m.Processus, { param($v) "$v" })
    foreach ($i in 0..1) {
        $p = $paires[$i]; $max = [math]::Max([double]1, [math]::Max([double]$p[1], [double]$p[2]))
        $el["A${i}Nom"].Text = $p[0]
        foreach ($k in 0, 1) { $v = $p[$k + 1]; $el["A${i}Val$k"].Text = & $p[3] $v; $el["A${i}Barre$k"].Width = [math]::Max([double]250, 560 * $v / $max) }
    }
    $s = if ($a.Boot -and $paires[0][0] -like 'Temps*') { [int]$a.Boot - [int]$m.Boot } else { 0 }
    $el.ApTitre.Text = if ($s -ge 1) { "Ton PC démarre $(Nb $s 'seconde' 'secondes') plus vite" }
                       elseif ($a.Ram - $m.Ram -ge 100MB) { "$(Taille ($a.Ram - $m.Ram)) de mémoire libérée" }
                       elseif ($a.Processus -gt $m.Processus) { "$(Nb ($a.Processus - $m.Processus) 'programme' 'programmes') de moins en fond" } else { 'Ton PC est réglé' }
    $el.ApNote.Text = if ($el.ApTitre.Text -eq 'Ton PC est réglé') { 'Pas de vraie différence mesurée : ton PC était déjà en bon état.' } else { 'Refais-le une fois par mois, ou quand ton PC redevient lent.' }
    Show-Page 'PApres'
    Set-Lien 'Remettre mes programmes comme avant' {
        if ([Windows.MessageBox]::Show($win, "Remettre tous les réglages d'avant le Turbo ?`n`nLes protections rallumées restent actives.", 'Jmb Optimizer', 'YesNo', 'Question') -ne 'Yes') { return }
        Show-Page 'PAccueil'; $el.AccTitre.Text = "Attends un instant,`non remet tout comme avant."; $el.Etapes.Visibility = 'Hidden'; Set-Barre 'On remet tes réglages' -SansArret; $script:plage = 0, 100
        $script:suite = { param($ok)
            if (-not $ok) { Show-Accueil "Ça n'a pas marché." 'Réessaie avec « Annuler le Turbo » dans les options avancées.'; return }
            Show-Accueil "C'est remis comme avant.`nRedémarre ton PC." 'Les réglages reviennent après le redémarrage.'
            Set-Gros 'Redémarrer mon PC' "Enregistre d'abord ce que tu as d'ouvert" 'redemarrer' { Start-Redemarrage }
        }
        Start-Turbo 'Annuler'
    }
    Set-Gros "C'est bon, fermer" 'Ton PC est prêt, tu peux jouer' 'coche' { $win.Close() }
}
$el.Gros.Add_Click({ if (-not $script:proc) { & $script:grosAction } })
$el.Lien.Add_Click({ & $script:lienAction })
foreach ($i in 0..3) {
    $el["L$i"].Add_Click({ if ($this.Tag -eq 'conseil') { $this.IsChecked = $false; Show-Conseil 0 } else { Update-Choses } })
    $el["L${i}Liste"].Add_Click({ $k = [int]$this.Name.Substring(1, 1); if ($el["L$k"].Tag -eq 'conseil') { Show-Conseil 0 } else { & $script:choses[$k].Liste } })
}
Show-Accueil
$aVoir = Get-TurboAVoir
if ($aVoir) { Start-Comparer $aVoir }
if ($Nouveau) { $win.Add_ContentRendered({ [void][Windows.MessageBox]::Show($win, "Jmb Optimizer est installé dans un dossier protégé.`n`nLa prochaine fois, ouvre-le avec son icône sur ton bureau. Tu peux supprimer le dossier téléchargé.", 'Jmb Optimizer') }) }
if ($pasInstallee) { $el.Status.Text = "L'appli n'a pas pu s'installer dans Program Files ($pasInstallee). Elle marche quand même depuis ce dossier." }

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
$el.Arret.Add_Click({ Stop-Travail })
$el.Restaurer.Add_Click({ Start-Process "$sys\rstrui.exe" })
$el.Demarrage.Add_Click({ Start-Process 'ms-settings:startupapps' })
$el.Journal.Add_Click({ if (Test-Path "$dir\journal.txt") { & "$sys\notepad.exe" "$dir\journal.txt" } })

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
    $el.Maj.IsEnabled = $false; $el.Status.Text = $el.Maj.Content = 'Téléchargement de la mise à jour…'
    $win.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Background)  # affiche le texte avant de télécharger
    $tmp = Join-Path $dir "maj-$([guid]::NewGuid().ToString('N'))"  # dans le dossier protégé : rien ne peut changer les fichiers entre la vérification et la copie
    try {
        if ("$script:zipUrl" -notlike "https://github.com/$depot/releases/download/*") { throw 'adresse de téléchargement inattendue' }
        Invoke-WebRequest $script:zipUrl -OutFile "$tmp.zip" -UseBasicParsing -ErrorAction Stop
        # Empreinte donnée par GitHub : un zip abîmé ou remplacé en route n'est jamais installé.
        if ($script:zipSha -notmatch '^[0-9a-fA-F]{64}$' -or (Get-FileHash "$tmp.zip" -Algorithm SHA256).Hash -ne $script:zipSha) { throw 'empreinte du zip incorrecte, rien n''a été installé' }
        Expand-Archive "$tmp.zip" $tmp -Force -ErrorAction Stop
        if (-not (Test-Path "$tmp\Interface.ps1")) { throw 'zip incomplet' }  # zip cassé : on ne touche à rien
        Get-ChildItem $tmp -Recurse -File | Unblock-File
        Copy-Nouveau $tmp $dir; if ($dir -eq $protege) { Register-Appli }  # journal.txt n'est pas dans le zip : il est gardé
        Open-Appli $dir
        $win.Close()
    } catch {
        $el.Status.Text = "Mise à jour impossible ($($_.Exception.Message)). Réessaie plus tard."; $el.Maj.IsEnabled = $true; $el.Maj.Content = 'Mise à jour'
        [void][Windows.MessageBox]::Show($win, $el.Status.Text, 'Jmb Optimizer', 'OK', 'Warning')
    } finally { Remove-Item "$tmp.zip", $tmp -Recurse -Force -ErrorAction SilentlyContinue }
})

$win.Add_Closing({ if ($script:proc) { $_.Cancel = $true; $el.Status.Text = $el.BarreSous.Text = if ($script:stopPossible) { 'Appuie d''abord sur « Arrêter » pour fermer sans rien casser' } else { 'Attends la fin avant de fermer, sinon le travail serait coupé' } } })

[void]$win.ShowDialog()
