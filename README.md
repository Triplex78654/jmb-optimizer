# Jmb Optimizer

Nettoie et optimise ton PC Windows en un clic.

**En un bouton** : ouvre l'appli et appuie sur le gros bouton jaune. Elle regarde ton PC, te montre ce qui le ralentit (tu peux décocher), règle tout, puis te propose de redémarrer. Rouvre-la après pour voir l'avant / après. Elle ne fait que ce qui est sans risque, et tu peux l'arrêter à tout moment.

**À quoi s'attendre** : un démarrage plus rapide, de la place en plus, et moins de ralentissements si ton PC a peu de mémoire. Avec 16 Go ou plus, ça change peu les images par seconde. Ce qui aide vraiment les jeux, c'est souvent une RAM ou un écran mal réglés : l'appli les repère et te montre comment faire, étape par étape.

**Options avancées** (lien en haut), pour choisir toi-même :

- **Analyser** : montre ce qui peut être nettoyé, sans rien changer.
- **Lancer ce qui est coché** : fichiers temporaires, caches des navigateurs et de Discord, rapports de plantage, corbeille, TRIM des SSD…
- **Tout mettre à jour** : liste les mises à jour Windows, pilotes et logiciels avec leur poids ; tu coches ce que tu installes. Point de restauration avant d'installer. La carte graphique est décochée par défaut (passe par AMD Adrenalin ou NVIDIA App).
- **Turbo détaillé** : fouille tout ce qui se lance avec Windows (programmes, services, tâches, applis préinstallées, Defender) et montre quoi couper. Vert = sans risque, orange = à toi de voir. **Mode MAX** coche aussi les lignes orange (services regroupés, Bluetooth ou Wi-Fi si ton PC n'en a pas, Xbox…). Après un redémarrage, reclique sur Turbo pour voir l'avant / après. Ne coupe jamais l'antivirus, le pare-feu, Windows Update ni les anti-cheats. **Annuler le Turbo** remet les réglages d'avant (une appli désinstallée peut être à reprendre dans le Store).
- **Restauration Windows** : ouvre l'outil de Windows pour revenir en arrière, mises à jour et pilotes compris.
- **Désinstaller proprement** : lance le désinstalleur du programme, puis montre ses restes (dossiers, registre, raccourcis, tâches, services) avant de les supprimer. Les fichiers vont à la corbeille, le registre est sauvegardé dans `Sauvegardes`.
- **Gros fichiers** : trouve les fichiers de plus de 500 Mo de ton dossier et te laisse choisir quoi mettre à la corbeille.
- **Santé** : état des disques, place libre, redémarrage en attente.
- **DNS** : teste 20 serveurs DNS et peut passer sur le plus rapide.
- **Mode Boost** : passe l'alimentation en haute performance.
- **Antivirus** : analyse rapide avec Windows Defender (prévient si un autre antivirus est actif).

Pas de « nettoyeur de registre », et les caches de shaders ne sont pas vidés, pour que les jeux ne saccadent pas.

## Installer

1. Télécharge **[JmbOptimizer.zip](https://github.com/Triplex78654/jmb-optimizer/releases/latest/download/JmbOptimizer.zip)**.
2. Clic droit sur le zip > **Extraire tout**.
3. Double-clique sur **Jmb Optimizer.bat** et accepte la fenêtre administrateur.
   Si Windows affiche « Windows a protégé votre ordinateur », clique sur **Informations complémentaires** puis **Exécuter quand même** : l'appli n'est pas signée (un certificat est payant).
4. L'appli s'installe dans `Program Files`, où seul un administrateur peut modifier ses fichiers, et met une icône sur ton bureau. Tu peux supprimer le dossier téléchargé.

Pour l'enlever : Paramètres > Applications > Applications installées > **Jmb Optimizer** > Désinstaller. Elle propose de remettre tes réglages d'avant.

## Mises à jour

Quand une nouvelle version sort, un bouton **Mise à jour** apparaît en haut de l'appli. Un clic suffit : rien à retélécharger.
