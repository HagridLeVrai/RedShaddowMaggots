# Project Mercenaries (titre provisoire)

Fan game gratuit : combats au tour par tour en 3D, avec les personnages, les objets et les cartes officiels de Team Fortress 2.
Vingt et un combattants loufoques (corps étirés, cosmétiques posés n'importe où), les neuf classes d'origine, et deux combats de boss à trois contre un.

Code, règles, noms et textes écrits pour ce projet. Modèles, animations, textures, armes, chapeaux, cartes, voix, bruitages, musiques et polices : Valve.
Les fichiers officiels ne sont pas retouchés : seuls leur format et leur unité de mesure changent, et le jeu étire les corps pendant la partie.
Personnages loufoques inspirés des vidéos d'Eltorro64Rus et de STBlackST, à créditer partout où le jeu est montré.
La tête de Pootis est un cosmétique officiel du Heavy, le « Chicken Kiev », créé sur le Workshop par Psyke, The Heartsman, Lintu et The Ronin.
Saxton Hale vient du mode Versus Saxton Hale livré avec TF2 : modèle de Maxxy, voix de MegapiemanPHD, mode de LizardOfOz. À créditer aussi.
Miss Pauling est un modèle de fan de Crazyb2000 (Alfred Turner), « Miss Pauling HWM », Steam Workshop 297189835, sans licence indiquée : à créditer partout. Son scooter et ses mouvements sont ceux de la provocation officielle du Scout.

Trois autres modèles de fans, venus du Workshop de Source Filmmaker, aux mêmes conditions : Buff Soldier, torse nu (3618625017, American Badass) ; Muscly Pyro (216023500, modèle et textures de Constructor, squelette de MaxL, idée de Py-Bun et Uberchain) ; Female Pyro (2858113067, Alaxe).

Tout ce que voit le joueur est en anglais : fiches, menus, combat, écran de chargement. Le code et ce fichier restent en français.

## Ouvrir
Godot 4.8 (gratuit, godotengine.org), « Importer », choisir `project.godot`, puis F5.

## Dossiers
- `coeur/` : les règles, sans image. Les fiches, textes et chiffres sont dans `loufoques.gd` et `mercenaires.gd`, les réglages de difficulté dans `partie.gd`.
- `vue/` : ce qui se voit et s'entend.
  - `silhouettes.gd` et `loufoque.gd` : la recette de chaque loufoque (étirements, objets, grimaces) et ce qui l'applique au modèle officiel.
  - `combat_3d.gd` met en scène, `gags.gd` contient les actions absurdes, `camera_combat.gd` les plans de caméra.
  - `accueil.gd` : le choix de l'équipe. `scene.gd` et `carte.gd` : le décor et sa lumière.
- `cartes/` : 2Fort, Badwater et Gold Rush, réduites à ce que la caméra peut voir.
- `modeles/`, `sons/`, `polices/`, `interface/` : fichiers officiels convertis, et portraits fabriqués par le jeu.
- `outils/` : les convertisseurs et l'export. `web/` : la page de la version navigateur.
- `tests/` : vérifications automatiques et captures.

## Ajouter un loufoque
1. Sa fiche dans `coeur/loufoques.gd` (rôle, points de vie, trois actions), et son nom dans `ORDRE`.
2. Sa recette dans `vue/silhouettes.gd`.
3. S'il lui faut un objet de plus : l'ajouter dans `outils/convertir_tout.py`, puis relancer ce script.
4. `outils/portraits.sh`, puis les tests ci-dessous.

Recettes : `objet` remplace tout le corps par des accessoires, `seul` ne garde qu'un membre, `teinte` recolore, `dorure` change tout en or, `voix_a_lui` coupe les répliques de sa classe.
`RESERVE` garde les personnages mis de côté. Leurs modèles, textures et portraits sont exclus de la version navigateur dans `export_presets.cfg` : les en retirer s'ils reviennent dans `ORDRE`.

## Les boss
`BOSS`, dans `coeur/loufoques.gd`, dit qui peut se battre seul. La ligne `boss` de sa fiche multiplie ses points de vie et sa vitesse.
`Combattant.promouvoir()` en fait un boss : il ne perd jamais son tour, le feu et les soins en pourcentage marchent moins sur lui, et il s'énerve à la moitié de ses points de vie.

## Un modèle de fan sans animations
`outils/greffe.py` prête les mouvements d'une classe officielle à un modèle qui a le squelette de TF2 (`bip_…`) mais aucune animation. Voir Miss Pauling dans `SPECIAUX`, au début de `outils/convertir_tout.py` : donneur, monture, recettes de mouvements. Côté jeu, `roue` dans sa recette dit quelle roue touche le sol, et `haut` la hauteur qu'elle prend en se redressant.

La clé `modele` d'une recette met un modèle de fan à la place du corps officiel ; la classe garde sa voix et ses armes. Si le modèle a exactement le squelette de la classe (les deux Pyros), il n'embarque aucune animation et emprunte les siennes. `REGLAGES`, dans `outils/convertir_tout.py`, choisit les morceaux du corps, l'habillage BLU et l'allègement des triangles (`outils/alleger.mjs`, qui demande `npm install meshoptimizer` et la variable NODE_MODULES_JEU). Avec `hache`, il tient la hache du Pyro à deux mains partout : le geste complet de victoire la couche à travers son épaule, `hache_crie` ne lève que le bras gauche. Les crédits du menu sont dans la constante `CREDITS` de `vue/accueil.gd`.

## Refaire les fichiers officiels
Un son tenu (minigun, flammes) passe par `Son.tenir`, jamais par `Son.bruit` : sinon chaque rafale s'ajoute à la précédente.

Il faut les dossiers `models`, `materials`, `sound`, `resource` et `maps` extraits de ton TF2.
Pour un seul fichier, `python3 -I outils/vpk.py <archive _dir.vpk> <motif>` dit dans quel morceau il est, puis `-x <dossier des morceaux> <sortie>` l'extrait.
Pour Miss Pauling : le contenu de son modèle du Workshop (`models/player/hwm/misspauling.*` et `materials/models/crazyb2000`), copié dans les mêmes dossiers.
Pour Buff Soldier, Muscly Pyro et Female Pyro : pareil, `models/soldier_casual`, `models/player/buffpyro.*`, `models/alaxe/tf2/actors/female_pyro.*` et leurs matières.
Pour le robot, Miss Pauling et Saxton Hale : aussi `models/bots`, `sound/vo/mvm`, `sound/vo/pauling`, et le contenu d'une carte `vsh_` (ses `models` et `materials` mélangés aux autres, le tout copié aussi dans un dossier `vsh`).

    python3 -I outils/convertir_tout.py <racine tf>      # modèles, animations, objets
    python3 -I outils/convertir_sons.py <racine tf>      # sons

`outils/tf2_vers_glb.py <racine> <modèle.mdl> --lister` montre toutes les animations d'un modèle.

### Tout d'un coup
`outils/preparer.sh <racine tf>` enchaîne polices, sons, modèles, cartes et portraits.

### Cartes
    outils/cartes.sh <racine tf> [2fort|badwater|goldrush]

Une carte ne garde que ce que montrent les caméras notées dans `outils/vues.json`. À refaire dès qu'un plan de caméra change, sinon il peut manquer un mur. D'abord noter tout ce que la caméra montre :

    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_complet.gd -- 1 15 vues/a.json
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_manuel.gd -- 1 6 vues/b.json
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/accueil.gd -- vues/c.json
    VUES=vues/d.json godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/cadrage.gd -- 0 1   # toutes les attaques

Puis réunir ces relevés (des listes JSON de cadrages) dans `outils/vues.json` et relancer `outils/cartes.sh`. Garder les fichiers `.glb.import` existants.
Pour une nouvelle carte, ajouter aussi son nom dans `CARTES`, dans `vue/scene.gd`, et ses réglages dans `outils/cartes.sh`.

## Vérifier
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/cadrage.gd -- 0 1            # la caméra montre chaque attaque en entier (« perdu » proche de 0)
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/minigun.gd                   # le son du minigun s'arrête toujours
    godot --headless --path . -s tests/test_coeur.gd                                                    # règles, 3 900 combats
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_complet.gd -- 1 5     # 5 combats automatiques dans la vue 3D
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_manuel.gd -- 1 5      # 5 combats joués à la souris et au clavier
    godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/accueil.gd                   # l'écran d'accueil, clic par clic
    outils/captures.sh combat_3d 4,6,8 /tmp/captures                                                    # images

## Exporter
    outils/exporter_web.sh <dossier>     # navigateur : 64 Mio au plus en tout, 32 par fichier pour la mise en ligne privée
    godot --headless --path . --export-release Windows <dossier>/ProjetMercenaires.exe
