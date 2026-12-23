# Chargé par Test-Interface.ps1 à la place de l'affichage de la fenêtre : clique partout, vérifie et prend des photos.
$out = $env:JMB_OUT
function Note($t) { [IO.File]::AppendAllText("$out\ui.txt", "$t`r`n", [Text.Encoding]::UTF8) }
function Verif($ok, $quoi) { Note "$(if ($ok) { 'ok' } else { 'ÉCHEC' }) : $quoi" }
function Photo($w, $f) { $w.UpdateLayout(); $b = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$w.ActualWidth), ([int]$w.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32); $b.Render($w); $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($b)); $s = [IO.File]::Create("$out\$f.png"); $e.Save($s); $s.Close() }
# Clic en différé : un clic qui ouvre une fenêtre de choix bloquerait sinon le minuteur du test.
function Clic($b) { $script:aCliquer = $b; [void]$win.Dispatcher.BeginInvoke([Action]{ $script:aCliquer.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }) }
function Ecran { "[$(foreach ($n in 'PAccueil', 'PListe', 'PGuide', 'PApres') { if ($el[$n].IsVisible) { $n } })] $($el.AccTitre.Text -replace "`n", ' / ') | $($el.LisTitre.Text) | $($el.LisSous.Text -replace "`n", ' / ') | GROS=$(if ($el.Gros.IsVisible) { "$($el.GrosTitre.Text) / $($el.GrosSous.Text) / actif=$($el.Gros.IsEnabled)" }) | BARRE=$(if ($el.Barre.IsVisible) { "$($el.BarreTitre.Text) $($el.BarreSous.Text)" }) | LIEN=$(if ($el.Lien.IsVisible) { $el.Lien.Content })" }
function Lignes { ($(foreach ($i in 0..3) { if ($el["L$i"].Visibility -eq 'Visible') { "   L$i coche=$($el["L$i"].IsChecked) tag=$($el["L$i"].Tag) | $($el["L${i}Nom"].Text) | $($el["L${i}Quoi"].Text) | $($el["L${i}Gain"].Text)" } }) -join "`r`n") }
function Start-Redemarrage { Note 'REDEMARRAGE DEMANDÉ (simulé)' }
$script:etape = 'debut'; $script:t0 = Get-Date; $script:vus = @{}; $script:tour = 0
function Va($e) { $script:etape = $e }
$chien = New-Object Windows.Threading.DispatcherTimer -Property @{ Interval = [TimeSpan]::FromMilliseconds(400) }
$chien.Add_Tick({
  try {
    $libre = $el.Gros.IsVisible -and -not $script:proc
    switch ($script:etape) {
      'debut' { Note "fenêtre $($win.ActualWidth) x $($win.ActualHeight), échelle $echelle"; Note (Ecran); Photo $win '01-accueil'; Verif ($dir -eq $protege) "ouverte depuis $dir"; Clic $el.Gros; Va 'arret-analyse' }
      'arret-analyse' { if ($script:proc -and $script:avance -ge 1) { Verif ($el.Lien.Content -eq 'Arrêter') 'lien Arrêter pendant l''analyse'; $script:quand = Get-Date; Clic $el.Lien; Va 'arrete-analyse' } }
      'arrete-analyse' { if ($libre) { Verif ($el.AccTitre.Text -eq 'Arrêté.') "analyse arrêtée en $([int]((Get-Date) - $script:quand).TotalSeconds) s"; Photo $win '02-arrete'; Clic $el.Gros; Va 'regarde' } }
      'regarde' {
          if ($script:avance -ge 20 -and -not $script:vus.r) { $script:vus.r = 1; Note (Ecran); Photo $win '03-regarde' }
          if ($libre -and $el.PListe.IsVisible) {
              Note (Ecran); Note (Lignes); Photo $win "04-trouve-$($script:tour)"
              if ($script:tour) {  # jamais les mises à jour : des heures, et la machine de test redémarrerait
                  foreach ($c in $script:choses) { if ($c.Id -eq 'maj') { $el["L$($c.L)"].IsChecked = $false } }; Update-Choses; Clic $el.Gros; Va 'regle' }
              else {  # conseils d'un PC inventé : la machine de test n'en a pas
                  $s = Import-Clixml "$dir\Turbo\scan.xml"; $s.Conseils = @(Import-Clixml "$out\conseils.xml"); $s | Export-Clixml "$dir\Turbo\scan.xml" -Depth 6 -Encoding UTF8
                  Show-Trouve $true; Note (Ecran); Note (Lignes); Photo $win '05-conseils'; $k = $script:ligneConseil
                  Verif ($k -eq $script:choses.Count -and $el["L$k"].Tag -eq 'conseil' -and $el["L${k}Nom"].Text -eq 'Ta RAM tourne au ralenti') 'conseil RAM en dernière ligne'
                  Clic $el["L${k}Liste"]; $script:guide = 0; Va 'guide'
              }
          } elseif ($libre -and $el.PAccueil.IsVisible) { Note "ÉCHEC : rien trouvé ? $(Ecran)"; Va 'fin' } }
      'guide' { if ($el.PGuide.IsVisible -and $script:conseilVu -eq $script:guide) {
            Note "guide : $($el.GuTitre.Text) | $($el.GuQuoi.Text) | $($el.GuEtapes.Children.Count) étapes | $($el.GrosTitre.Text) | $($el.Lien.Content)"; Photo $win "06-guide-$($script:guide)"
            $bas = $el.GuEtapes.TranslatePoint((New-Object Windows.Point 0, $el.GuEtapes.ActualHeight), $el.VueSimple).Y; Verif ($bas -le 526) "les étapes tiennent au-dessus du bouton ($([int]$bas) sur 514)"
            $script:guide++; if ($script:guide -ge $script:conseils.Count) { Va 'retour-guide' }; Clic $el.Lien } }
      'retour-guide' { if ($el.PListe.IsVisible) { Verif ($el.Gros.IsVisible -and $el.L0.IsChecked) 'retour à la liste, cases gardées'; $script:dlg = $null; Clic $el.L0Liste; Va 'liste' } }
      'liste' { if ($script:dlg -and $script:dlg.IsVisible) { Photo $script:dlg '07-liste'; $cb = @($c_Liste.Children | Where-Object Tag)[0]; $cb.IsChecked = $false; Clic $c_Ok; Va 'decoche' } }
      'decoche' { if (-not $script:dlg.IsVisible) {
            Note 'après avoir décoché 1 élément :'; Note (Lignes)
            foreach ($c in $script:choses) { if ($c.Id -eq 'maj') { $el["L$($c.L)"].IsChecked = $false } }; Update-Choses; Note (Ecran)
            Clic $el.Gros; Va 'arret-regle' } }
      'arret-regle' { if ($el.Barre.IsVisible -and $script:proc) { Photo $win '08-encours'; Note (Lignes); Clic $el.Lien; Va 'arrete-regle' } }
      'arrete-regle' {
          if ($script:proc -and -not $script:vus.f) { $script:vus.f = 1; Note (Ecran); Verif (Test-Path $fArret) 'arrêt propre demandé' }
          if ($libre) { Note (Ecran); Note (Lignes); Photo $win '09-arrete'; Verif ($el.LisTitre.Text -like "C'est arrêté*" -and -not (Test-Path $fArret)) 'réglage arrêté proprement'
              $script:tour = 1; Show-Accueil; Clic $el.Gros; Va 'regarde' } }
      'regle' { if ($script:tour -eq 1 -and $el.Barre.IsVisible) { $script:tour = 2 }
          if ($script:tour -eq 2 -and $script:avance -ge 5 -and -not $script:vus.e) { $script:vus.e = 1; Note (Ecran); Photo $win '10-encours' }
          if ($script:tour -eq 2 -and $libre) { Note (Ecran); Note (Lignes); Photo $win '11-fini'; Verif ($script:faites.Count -and -not $script:ratees) "réglé : $($script:faites -join ', ')"; Clic $el.Gros; Va 'compare' } }
      'compare' { Verif (-not (Get-TurboAVoir)) 'pas de comparaison avant le redémarrage'
          $e = Import-Clixml "$dir\Turbo\etat.xml"; $e.Date = (Get-Date).AddDays(-1); $e | Export-Clixml "$dir\Turbo\etat.xml" -Depth 6 -Encoding UTF8
          $d = Get-TurboAVoir; Verif $d 'comparaison proposée après le redémarrage'; Start-Comparer $d; Va 'apres' }
      'apres' { if ($el.PApres.IsVisible) { Note "$($el.ApTitre.Text) | $($el.ApNote.Text)"; Verif (-not (Get-TurboAVoir)) 'comparaison montrée une seule fois'; Photo $win '12-apres'; Show-Accueil; Clic $el.Lien; Va 'avancees' } }
      'avancees' { if ($el.Cpu.Text -and $el.BoostInfo.Text) { Photo $win '13-avancees'; Note "$($el.Cpu.Text) | $($el.Ram.Text) | $($el.Disk.Text) | $($el.BoostInfo.Text)"; $script:dlg = $null; Clic $el.Turbo; Va 'detail' } }
      'detail' { if ($script:dlg -and $script:dlg.IsVisible) { Clic $c_Max; Va 'detail-max' } }
      'detail-max' { Photo $script:dlg '14-turbo-detail'; Note "turbo détaillé : $($c_Total.Text)"; Clic $c_Annuler; Va 'annule' }
      'annule' { if (-not $script:proc -and -not $script:dlg.IsVisible) { Start-Turbo 'Annuler'; Verif (-not $el.Arret.IsVisible) 'annuler ne peut pas être coupé'; Va 'annulee' } }
      'annulee' { if (-not $script:proc) { Verif (-not (Test-Path "$dir\Turbo\etat.xml")) 'réglages remis comme avant'; Clic $el.Analyse; Va 'arret-avance' } }
      'arret-avance' { if ($script:proc -and $el.Arret.IsVisible) { Photo $win '15-avancees-encours'; Clic $el.Arret; Va 'arrete-avance' } }
      'arrete-avance' { if (-not $script:proc) { Verif ($el.Status.Text -eq "Rien n'a été changé." -and $el.Lancer.IsVisible -and $el.Lancer.IsEnabled) 'analyse avancée arrêtée'; Clic $el.Analyse; Va 'analyse' } }
      'analyse' { if ($script:proc) { $script:vus.a = 1 } elseif ($script:vus.a) { Note "analyse : $($el.Status.Text) note=$($el.Score.Text) $($el.ScoreLabel.Text) | $($el.TJunk.Text) | $($el.TDrv.Text) | $($el.TDns.Text) | $($el.ToutMaj.Content)"; Photo $win '16-avancees-analyse'; Clic $el.Lien; Va 'polices' } }
      'bilan' {  # mises à jour à moitié ratées : l'écran doit le dire
          $script:choses = @(@{ Id = 'maj'; L = 0; Fait = 'x'; Plage = 0, 100 }); $script:file3 = New-Object Collections.Queue; $script:faites = @(); $script:ratees = 0; $script:ligneConseil = -1
          function Start-Tache { }; function Show-Fini { }
          foreach ($cas in @(5, 0, 'Fait', 0), @(3, 2, '3 sur 5', 1), @(0, 4, 'Pas pu', 2)) {
              $script:file3.Enqueue($script:choses[0]); Start-Chose; Read-Ligne "##bilan|$($cas[0])|$($cas[1])"; $s = $script:suite; $script:suite = $null; & $s $true
              Verif ($el.L0Gain.Text -eq $cas[2] -and $script:ratees -eq $cas[3]) "bilan $($cas[0]) / $($cas[1]) : $($el.L0Gain.Text)"
          }
          Va 'fin' }
      'polices' { Verif $el.VueSimple.IsVisible 'retour à l''écran simple'
          $src = Join-Path $env:TEMP 'jmb copie'; Remove-Item $src -Recurse -Force -ErrorAction SilentlyContinue; $null = New-Item "$src\polices", "$src\neuf" -ItemType Directory -Force
          Copy-Item "$dir\polices\*" "$src\polices"; Set-Content "$src\neuf\essai.txt" 'x'
          try { Copy-Nouveau $src $dir; Verif (Test-Path "$dir\neuf\essai.txt") 'mise à jour possible avec l''appli ouverte' } catch { Note "ÉCHEC : copie $_" }
          Va 'bilan' }
      'fin' { $chien.Stop(); $win.Close() }
    }
    if (((Get-Date) - $script:t0).TotalSeconds -gt 1100) { Note "ÉCHEC : trop long, bloqué à $($script:etape) $(Ecran) $($el.Status.Text)"; Photo $win 'bloque'; [Environment]::Exit(3) }
  } catch { Note "ERREUR à $($script:etape) : $_ $($_.ScriptStackTrace)"; [Environment]::Exit(4) }
})
$chien.Start(); [void]$win.ShowDialog()
Note "PARCOURS FINI. Erreurs PowerShell rencontrées : $($Error.Count)`r`n$(($Error | Select-Object -First 12 | ForEach-Object { "$_ @ $($_.InvocationInfo.ScriptName) $($_.InvocationInfo.ScriptLineNumber)" }) -join "`r`n")"
