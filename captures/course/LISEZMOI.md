# Vérification du mode Course

Le serveur choisit la piste à l’inscription, mesure les passages et publie le classement dix fois par seconde. Chaque kart conserve son autorité de conduite. Le serveur vérifie le franchissement du rectangle du prochain checkpoint dans le bon sens entre deux positions successives. Il compte le tour au franchissement de la ligne après le dernier checkpoint. Les temps proviennent d’une horloge monotone commune. La caméra d’un pilote arrivé suit le premier kart encore en course.

Les cinq objets et les pouvoirs de Bataille sont disponibles. La salve et le ciblage initial du drone sélectionnent les concurrents devant le lanceur. Le transfert du drone par contact est conservé. Un kart détruit s’arrête sur place, retrouve ses PV et reprend après le délai de gel. Les arrivés cessent de participer aux collisions entre karts.

## Intégration dans mvp

Le dossier [modes/course](../../goo-goo-kart/modes/course) contient l’outil de piste, la boucle d’essai, les zones, l’arbitrage, le HUD et le pilote d’essai. Le [guide de création](../../goo-goo-kart/modes/course/LISEZMOI.md) explique les réglages. Par défaut, la partie comporte trois tours, trois secondes de décompte, trente secondes pour rejoindre le premier arrivé, deux secondes d’arrêt après destruction et dix secondes de résultats. Le barème est 10-8-6-5-4-3-2-1. La pondération des objets est désactivée.

Fusionner la branche complète. Les raccords à vérifier en cas de conflit concernent l’inscription, les transitions et le statut dans `partie/partie.gd`, les PV et les objets dans `partie/combat.gd`, le ciblage dans `partie/pouvoirs.gd`, les marqueurs dans `partie/cubes.gd`, le gel dans `karts/kart.gd` et les trois lignes de délégation dans `ui/hud.gd`. La fabrique des effets de kart réutilise désormais les textures, les courbes et les quads des particules pour tenir le budget Web lors des apparitions. Chaque émetteur conserve son matériau de simulation individuel. Le banc Web existant accepte l’option `--course`. Le mode se lance avec les arguments serveur. Aucun écran de menu ni fichier de déploiement ne fait partie de la fusion.

Pour une vraie piste, dessiner la trajectoire, construire la chaussée et les collisions, puis régler la largeur des passages, les rangées et les zones en roulant. La mesure par projection sur la courbe demande un essai spécifique aux croisements, aux branches très proches et aux fortes pentes. Le pilote de test place son kart le long du Path3D pour reproduire des passages précis. Il exerce la synchronisation et l’arbitrage. Le comportement de conduite sur un futur décor devra être essayé au volant.

## Exécuter les vérifications

Depuis la racine du dépôt, avec Godot 4.7.2 et Python 3 :

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --headless --audio-driver Dummy --path goo-goo-kart --quit-after 300
for test in goo-goo-kart/tests/*.gd; do
    godot --headless --audio-driver Dummy --path goo-goo-kart -s "res://tests/${test##*/}" || exit 1
done
python3 outils/essai_course.py
for test in reseau combat cubes partie bonus; do
    python3 "outils/essai_${test}.py" || exit 1
done
xvfb-run -a python3 outils/essai_course.py --captures captures/course
```

Le test Course lance deux parties. Dans la première, les deux clients accélèrent pendant le décompte et vérifient que leur position reste fixe. L’un recule, franchit le dernier checkpoint puis la ligne en sautant les précédents, vérifie que le serveur maintient le tour 1, puis termine ses deux tours. Les deux clients vérifient les trois chiffres du HUD et le tableau final. Le test lit les états publiés, examine les tirs des deux rangs et attend la relance. Dans la deuxième partie, un joueur reste sur la grille. Le serveur applique un délai d’une seconde et un barème personnalisé. Le vainqueur se déconnecte après son arrivée et conserve ses points.

Le validateur a affiché `OK : boucle, ordre, arrivée, huit places, deux rangées et régénération.`

Les essais Bataille ont retrouvé le déplacement distant (23,88 m, écart moyen 0,42 m), les dégâts et la réapparition (2,99 s), le retour du cube (10,01 s), les scores et la relance. Les onze scénarios de bonus sont passés, dont le transfert du drone à trois clients. Le lancement de 300 images et l’import se sont terminés sans erreur de script.

Sortie du test réseau headless sur la boucle à deux tours :

```text
Salves des deux rangs vérifiées · 2 effets devant le lanceur
B 8839 ms · meilleur tour 4306 ms · 10 points
A 10088 ms · meilleur tour 3450 ms · 8 points
OK : grille immobile, départ, raccourci refusé, mauvais sens, deux tours, résultats et relance.
OK : délai de clôture, abandon et victoire conservée après déconnexion, barème 20/0.
```

## Mesure Web sans threads

Avec Playwright et Chromium installés et accessibles à Node.js :

```sh
mkdir -p /tmp/googookart-course-web
godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web /tmp/googookart-course-web/index.html
xvfb-run -a node outils/banc_bonus_web.cjs /tmp/googookart-course-web --course
```

Le banc sert les fichiers sur l’interface locale, mesure les intervalles entre callbacks d’affichage de Chromium depuis l’ouverture du WebSocket jusqu’après les résultats, chargement de la piste et apparition des deux karts compris, puis ferme les processus. Le lancement du navigateur et le chargement du projet précèdent cette fenêtre. Les mesures dépendent du matériel et de la piste.

Sortie de la mesure de l’export final, sur la boucle à deux tours :

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
course 942 33.5 0
```

## Captures

| Vue | Preuve |
| --- | --- |
| Grille en quinconce et décompte | [Grille](grille.png) |
| Position, tour et chronos | [HUD](hud.png) |
| Inversion du sens de marche | [Mauvais sens](mauvais-sens.png) |
| Rang, temps, meilleur tour et points | [Résultats](resultats.png) |
| Boucle à plat et checkpoints | [Vue du dessus](piste.png) |
| Racine Path3D et réglages de génération | [Éditeur Godot](editeur.png) |
