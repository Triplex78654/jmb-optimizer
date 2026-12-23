# parcours complet dans la vraie fenêtre, avec photos
$out = $env:JMB_OUT
function Note($t) { [IO.File]::AppendAllText("$out\ui.txt", "$t`r`n", [Text.Encoding]::UTF8) }
function Photo($w, $f) { $w.UpdateLayout(); $b = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$w.ActualWidth), ([int]$w.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32); $b.Render($w); $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($b)); $s = [IO.File]::Create("$out\$f.png"); $e.Save($s); $s.Close() }
function Clic($b) { $script:aCliquer = $b; [void]$win.Dispatcher.BeginInvoke([Action]{ $script:aCliquer.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }) }
function Ecran { "[$(foreach ($n in 'PAccueil', 'PListe', 'PApres') { if ($el[$n].IsVisible) { $n } })] $($el.AccTitre.Text -replace "`n", ' / ') | $($el.LisTitre.Text) | $($el.LisSous.Text) | GROS=$(if ($el.Gros.IsVisible) { "$($el.GrosTitre.Text) / $($el.GrosSous.Text) / actif=$($el.Gros.IsEnabled)" }) | BARRE=$(if ($el.Barre.IsVisible) { "$($el.BarreTitre.Text) $($el.BarreSous.Text)" }) | LIEN=$($el.Lien.Content)" }
function Lignes { foreach ($i in 0..2) { if ($el["L$i"].Visibility -eq 'Visible') { "   L$i coche=$($el["L$i"].IsChecked) tag=$($el["L$i"].Tag) | $($el["L${i}Nom"].Text) | $($el["L${i}Quoi"].Text) | $($el["L${i}Gain"].Text)" } } }
function Start-Redemarrage { Note 'REDEMARRAGE DEMANDÉ (simulé)' }
$script:t0 = Get-Date; $script:pas = 0; $script:vus = @{}
$chien = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(700) }
$chien.Add_Tick({
  try {
    switch ($script:pas) {
      0 { Note "fenêtre $($win.ActualWidth) x $($win.ActualHeight), échelle $echelle"; Note (Ecran); Photo $win '1-accueil'; $script:pas = 1; Clic $el.Gros }
      1 { if ($script:avance -ge 20 -and -not $script:vus.r) { $script:vus.r = 1; Note (Ecran); Photo $win '2-regarde' }
          if ($el.PListe.IsVisible -and $el.Gros.IsVisible) { Note (Ecran); Note ((Lignes) -join "`r`n"); Photo $win '3-trouve'; $script:pas = 2; Clic $el.L0Liste }
          elseif ($el.PAccueil.IsVisible -and $el.Gros.IsVisible -and $script:vus.r) { Note "RIEN TROUVÉ ? $(Ecran)"; $script:pas = 90 } }
      2 { if ($script:dlg -and $script:dlg.IsVisible) { Photo $script:dlg '4-liste'; Note "liste : $($c_Total.Text)"
            $cb = @($c_Liste.Children | Where-Object Tag)[0]; $cb.IsChecked = $false; $script:pas = 3; Clic $c_Ok } }
      3 { if (-not $script:dlg.IsVisible) { Note "après avoir décoché 1 élément :"; Note ((Lignes) -join "`r`n")
            foreach ($c in $script:choses) { if ($c.Id -eq 'maj') { $el["L$($c.L)"].IsChecked = $false } }; Update-Choses; Note (Ecran); Photo $win '5-decoche'
            foreach ($c in $script:choses) { $el["L$($c.L)"].Tag = $el["L$($c.L)"].IsChecked; $el["L$($c.L)"].IsChecked = $false }; Update-Choses; Note "tout décoché : $(Ecran)"
            foreach ($c in $script:choses) { $el["L$($c.L)"].IsChecked = $el["L$($c.L)"].Tag; $el["L$($c.L)"].Tag = $null }; Update-Choses
            $script:pas = 4; Clic $el.Gros } }
      4 { if ($el.Barre.IsVisible -and $script:avance -ge 1 -and -not $script:vus.e) { $script:vus.e = 1; Note (Ecran); Note ((Lignes) -join "`r`n"); Photo $win '6-encours' }
          if ($el.PListe.IsVisible -and $el.Gros.IsVisible) { Note (Ecran); Note ((Lignes) -join "`r`n"); Photo $win '7-fini'; $script:pas = 5; Clic $el.Gros } }
      5 { Note "à voir avant redémarrage : [$(Get-TurboAVoir)]"
          $e = Import-Clixml "$dir\Turbo\etat.xml"; $e.Date = (Get-Date).AddDays(-1); $e | Export-Clixml "$dir\Turbo\etat.xml" -Depth 6 -Encoding UTF8
          $d = Get-TurboAVoir; Note "à voir après redémarrage simulé : [$d]"; $script:pas = 6; Start-Comparer $d }
      6 { if ($el.PApres.IsVisible) { Note "$($el.ApTitre.Text) | $($el.ApNote.Text)"; Note "à voir une 2e fois : [$(Get-TurboAVoir)]"; Photo $win '8-apres'
            Show-Apres @{ Avant = @{ Boot = 41; Ram = 8375186227; Processus = 154 }; Mesure = @{ Boot = 24; Ram = 6012954214; Processus = 121; BootDate = Get-Date } }; Note "exemple : $($el.ApTitre.Text)"; Photo $win '9-apres-exemple'
            Show-Accueil; $script:pas = 7; Clic $el.Lien } }
      7 { Photo $win '10-avancees'; Note "avancées visibles=$($el.VueAvancee.IsVisible) lien=$($el.Lien.Content)"; $script:dlg = $null; $script:pas = 8; Clic $el.Turbo }
      8 { if ($script:dlg -and $script:dlg.IsVisible) { Clic $c_Max; $script:pas = 9 } }
      9 { Photo $script:dlg '11-turbo-detail'; Note "turbo détaillé max : $($c_Total.Text)"; $script:pas = 10; Clic $c_Annuler }
      10 { if (-not $script:proc) { Photo $win '12-avancees-apres'; Note "statut : $($el.Status.Text)"; $script:pas = 11; Start-Turbo 'Annuler' } }
      11 { if (-not $script:proc) { Note "annulé : $($el.Status.Text) reste=$(Test-Path "$dir\Turbo\etat.xml")"; $script:pas = 12; Clic $el.Analyse } }
      12 { if ($script:proc -and -not $script:vus.a) { $script:vus.a = 1; Clic $el.Lien }
           if ($script:vus.a -and -not $script:proc) { Note "retour refusé pendant l'analyse, puis : $($el.Status.Text) score=$($el.Score.Text) $($el.ScoreLabel.Text) | $($el.TJunk.Text) | $($el.TDrv.Text) | $($el.TDns.Text) | maj=$($el.ToutMaj.Content)"; $script:pas = 13 } }
      13 { Photo $win '13-avancees-analyse'; $script:pas = 14; Clic $el.Lien }
      14 { Note "retour : $(Ecran)"
           $src = Join-Path $env:TEMP 'jmb copie'; Remove-Item $src -Recurse -Force -ErrorAction SilentlyContinue; $null = New-Item "$src\polices", "$src\neuf" -ItemType Directory -Force
           Copy-Item "$dir\polices\*" "$src\polices"; Set-Content "$src\neuf\essai.txt" 'x'; Copy-Item "$dir\version.txt" $src
           try { Copy-Nouveau $src $dir; Note "mise à jour avec polices ouvertes : ok, nouveau fichier=$(Test-Path "$dir\neuf\essai.txt")" } catch { Note "ÉCHEC copie : $_" }
           try { Copy-Item "$src\polices\*" "$dir\polices" -Force -ErrorAction Stop; Note '(polices non verrouillées)' } catch { Note '(polices bien verrouillées : la copie intelligente est utile)' }
           $script:pas = 99 }
      90 { $script:pas = 99 }
      99 { $chien.Stop(); $win.Close() }
    }
    if (((Get-Date) - $script:t0).TotalSeconds -gt 900) { Note "DELAI pas=$($script:pas) $(Ecran) $($el.Status.Text)"; Photo $win 'delai'; [Environment]::Exit(3) }
  } catch { Note "ERREUR UI pas=$($script:pas) $_ $($_.ScriptStackTrace)"; [Environment]::Exit(4) }
})
$chien.Start(); [void]$win.ShowDialog()
Note "erreurs PowerShell : $($Error.Count)`r`n$(($Error | Select-Object -First 12 | ForEach-Object { "$_ @ $($_.InvocationInfo.ScriptLineNumber)" }) -join "`r`n")"
