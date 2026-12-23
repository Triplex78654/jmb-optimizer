# Jmb Optimizer

Optimiseur de PC Windows en PowerShell. Dépôt public, utilisé par des amis du propriétaire. Tout est en français.

## Fichiers
- `Jmb Optimizer.bat` lance `Interface.ps1` en administrateur.
- `Interface.ps1` : fenêtre WPF. Écran simple (un seul gros bouton jaune par écran, mots de tous les jours, seulement ce qui est sans risque) et « Options avancées » (tout le reste). Dessinée en 1240 x 800, réduite d'un bloc sur petit écran.
- `Installer.ps1` : copie l'appli dans `Program Files\Jmb Optimizer` au premier lancement, raccourcis, désinstallation. L'appli tourne en administrateur : ses fichiers ne doivent jamais être modifiables par un simple programme. Un nouveau fichier livré s'ajoute dans `$nomsAppli` **et** dans le zip de `publier.yml`.
- `polices/` : polices de l'interface (OFL). Une police modifiée doit changer de nom de fichier (l'ancienne est verrouillée pendant la mise à jour).
- `Nettoyage.ps1` : analyse, nettoyage, mises à jour. `Turbo.ps1` : démarrage, services, applis préinstallées, avec annulation.

## Règles de sécurité
- Montrer avant de supprimer, et laisser l'utilisateur choisir.
- Tout réglage modifié doit pouvoir être annulé. Fichiers vers la corbeille, registre sauvegardé dans `Sauvegardes`.
- « Arrêter » pose `arret.flag` : tout nouveau travail long doit le vérifier entre deux étapes.
- Lancer les programmes de Windows par leur chemin complet, pas par le PATH.
- Pas de promesse de FPS. Ce que l'appli ne peut pas faire elle-même (RAM, écran) passe par `Add-Conseil`, avec la marche à suivre.
- Ne jamais couper l'antivirus, le pare-feu, Windows Update ni les anti-cheats.
- Pas de nettoyeur de registre, pas de vidage des caches de shaders.

## Technique
- Doit marcher avec Windows PowerShell 5.1 (celui de Windows) : pas de `??`, `?.`, ternaire ni `ForEach-Object -Parallel`.
- Garder les `.ps1` en **UTF-8 avec BOM**, sinon les accents cassent sous PowerShell 5.1.

## Tests (Windows)
- `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Base.ps1` : sans risque.
- `tests\Test-Turbo.ps1` et `tests\Test-Interface.ps1` : **changent de vrais réglages** puis les remettent. Seulement avec l'accord du propriétaire.
- Une branche `test-…` poussée sur GitHub lance tout sur trois Windows (`tests.yml`), avec des photos de chaque écran.
- Le crochet de test (`parcours.ps1`) est injecté dans une copie : ne jamais en laisser un dans `Interface.ps1`.

## Publication
`.\Publier.ps1 <version> "<notes>"` : change `version.txt`, pousse le tag, puis `.github/workflows/publier.yml` teste sur trois Windows et crée la release, que les utilisateurs reçoivent. Uniquement avec accord.
