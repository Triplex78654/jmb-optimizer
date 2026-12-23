# Jmb Optimizer

Optimiseur de PC Windows en PowerShell, sans installation. Dépôt public, utilisé par des amis du propriétaire. Tout est en français.

## Fichiers
- `Jmb Optimizer.bat` lance `Interface.ps1` en administrateur.
- `Interface.ps1` : fenêtre WPF. Écran simple (un seul gros bouton jaune par écran, mots de tous les jours, seulement ce qui est sans risque) et « Options avancées » (tout le reste). Dessinée en 1240 x 800, réduite d'un bloc sur petit écran.
- `polices/` : polices de l'interface (OFL). Une police modifiée doit changer de nom de fichier (l'ancienne est verrouillée pendant la mise à jour).
- `Nettoyage.ps1` : analyse, nettoyage, mises à jour. `Turbo.ps1` : démarrage, services, applis préinstallées, avec annulation.

## Règles de sécurité
- Montrer avant de supprimer, et laisser l'utilisateur choisir.
- Tout réglage modifié doit pouvoir être annulé. Fichiers vers la corbeille, registre sauvegardé dans `Sauvegardes`.
- Ne jamais couper l'antivirus, le pare-feu, Windows Update ni les anti-cheats.
- Pas de nettoyeur de registre, pas de vidage des caches de shaders.

## Technique
- Doit marcher avec Windows PowerShell 5.1 (celui de Windows) : pas de `??`, `?.`, ternaire ni `ForEach-Object -Parallel`.
- Garder les `.ps1` en **UTF-8 avec BOM**, sinon les accents cassent sous PowerShell 5.1.

## Tests (Windows)
- `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Logiciels.ps1` : sans risque.
- `tests\Test-Turbo.ps1` : **change de vrais réglages** puis les remet. Seulement avec l'accord du propriétaire.

## Publication
`.\Publier.ps1 <version> "<notes>"` : change `version.txt`, pousse le tag, puis `.github/workflows/publier.yml` teste sur Windows et crée la release, que les utilisateurs reçoivent. Uniquement avec accord.
