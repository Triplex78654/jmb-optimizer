# construit la vraie fenêtre, la photographie, fait un vrai cycle Turbo > choix
$out = $env:JMB_OUT
function Photo($w, $f) { $w.UpdateLayout(); $b = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$w.ActualWidth), ([int]$w.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32); $b.Render($w); $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($b)); $s = [IO.File]::Create("$out\$f"); $e.Save($s); $s.Close() }
$script:t0 = Get-Date; $script:vu = $false; $script:pas = 0
$chien = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromSeconds(1) }
$chien.Add_Tick({
  try {
    if ($script:pas -eq 0) { $script:pas = 1; Photo $win 'accueil.png'; $el.Turbo.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Button]::ClickEvent))); return }
    if ($script:dlg -and $script:dlg.IsVisible -and $script:pas -eq 1) {
      $script:pas = 2; Photo $script:dlg 'choix.png'
      $clic = { param($b) $b.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Button]::ClickEvent))) }
      $c_Filtre.Text = 'tele'; $c_Filtre.Text = ''; & $clic $c_Rien; "rien: $($c_Total.Text)" >> "$out\ui.txt"; & $clic $c_Max; "max: $($c_Total.Text) / total $(@($c_Liste.Children | Where-Object Tag).Count)" >> "$out\ui.txt"
      "max laisse decoche: $(@($c_Liste.Children | Where-Object { $_.Tag -and -not $_.IsChecked } | ForEach-Object { "$($_.Tag.Cat)/$($_.Tag.Niveau)" } | Sort-Object -Unique) -join ', ')" >> "$out\ui.txt"
      Photo $script:dlg 'max.png'; & $clic $c_Rien; & $clic $c_Tout; "verts: $($c_Total.Text)" >> "$out\ui.txt"
      & $clic $c_Ok; return }
    if ($script:pas -eq 2 -and -not $script:proc) { $script:pas = 3; Photo $win 'fini.png'; "fini: $($el.Status.Text) / annuler=$($el.AnnulerTurbo.Visibility)" >> "$out\ui.txt"; $el.Log.Text >> "$out\ui.txt"; "maj lue: $($script:zipUrl) / $($script:zipSha)" >> "$out\ui.txt"; 
      # avant / après : on fait croire que le Turbo date d'avant le dernier démarrage
      $e = Import-Clixml "$dir\Turbo\etat.xml"; $e.Date = (Get-Date).AddDays(-1); $e | Export-Clixml "$dir\Turbo\etat.xml" -Depth 6 -Encoding UTF8
      & { param($b) $b.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Button]::ClickEvent))) } $el.Turbo; return }
    if ($script:pas -eq 3 -and -not $script:proc) {
      $script:pas = 4; "bilan: $($el.Status.Text)" >> "$out\ui.txt"; $win.UpdateLayout(); Photo $win 'bilan.png'; $chien.Stop()
      if ($script:dlg.IsVisible) { $script:dlg.DialogResult = $false }; $win.Dispatcher.BeginInvoke([Action]{ $win.Close() }) | Out-Null }
    if (((Get-Date) - $script:t0).TotalSeconds -gt 600) { "DELAI pas=$($script:pas) $($el.Status.Text) $($el.Log.Text)" >> "$out\ui.txt"; $chien.Stop(); [Environment]::Exit(3) }
  } catch { "ERREUR UI $_ $($_.ScriptStackTrace)" >> "$out\ui.txt"; [Environment]::Exit(4) }
})
$rx = Invoke-RestMethod "https://api.github.com/repos/$depot/releases/latest" -UseBasicParsing; $zz = $rx.assets[0]; Invoke-WebRequest $zz.browser_download_url -OutFile "$env:TEMP\v.zip" -UseBasicParsing
"empreinte GitHub reconnue: $((Get-FileHash "$env:TEMP\v.zip" -Algorithm SHA256).Hash -eq ($zz.digest -replace '^sha256:',''))" >> "$out\ui.txt"
$chien.Start(); [void]$win.ShowDialog()
"erreurs: $($Error | Select-Object -First 15 | Out-String)" >> "$out\ui.txt"
