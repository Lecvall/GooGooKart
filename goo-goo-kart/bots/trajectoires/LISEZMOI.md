# Références physiques hybrides

Les 64 trajectoires couvrent les quatre médailles sur Hmigo, Blocus 2, Alpinus,
Voie Lardon et Le Grand Tirage en 300, 500 et 1000 cc, ainsi que sur Empire
Balzamik en 1000 cc. GooGoo conserve ses pilotes physiques à cause du pont.
Le Grand Tirage utilise la piste fixe `aleatoire`.

`provenance.json` contient les résultats des 16 couples piste et cylindrée,
les empreintes SHA-256 et le poids des 64 ressources compressées. Quand seule
la trajectoire Diamant a changé, `quatuor_source_diamant_pas` indique les
arrivées de sa capture physique. Chaque ressource contient les empreintes des
sources, le moteur, les passages et la signature géométrique de la piste.
Seuls les chronos réels servent au classement de `temps_medailles.gd`.

API : `preload("res://bots/trajectoire.gd").charger(circuit, cc, medaille)` renvoie
une ressource validée ou null. `compatible(piste, tours)` vérifie la scène, le
nombre de tours et la géométrie en mémoire. `nombre_pas()` compte les états ;
`appliquer(kart, pas)` borne l'index entre 0 et `nombre_pas()-1`. Pas 0 : feu vert
avant mouvement ; pas 1 : après le premier mouvement. La course serveur mesure
les portes et l'arrivée normalement, sans temps injecté par le lecteur.

Format Resource v1 : 144 octets/pas à 60 Hz. Transform3D et vitesse sont en
float32 (précision native des Vector3), commandes et états scalaires float32,
flags de dérive/sol/appui/figure et événements saut/atterrissage, palier, table
compacte des messages d'aura. Validation : identité, fréquence, taille, durée,
portes, tours, SHA256, provenance physique, valeurs finies et bornées, repère
orthonormal. Les états scalaires ont une précision mesurée meilleure que 0,000004 ;
la pose et les vecteurs natifs sont restitués à l'identique.

La signature géométrique utilise les valeurs en mémoire pour fonctionner aussi
en export PCK/Web. Elle inclut courbe, grille, portes, collisions statiques, formes
et paramètres des zones. Les repères calculés des pistes à gravité sont arrondis
au millième pour la stabilité Web/natif. Les positions instantanées des tabliers
mobiles et les rampes procédurales asynchrones sont exclues de la signature stricte ;
leurs sources font partie de la provenance de capture. Après modification de leur
logique, de la physique, des statistiques ou des pilotes, régénérer et revalider.

Régénération muette sur copie isolée :

```sh
python3 outils/generer_trajectoires.py --sortie /tmp/ggk-nouvelles-trajectoires --installer
```

Par défaut, l'outil régénère les 48 historiques (12 quatuors). `--pistes aleatoire`
sélectionne les 12 références du Grand Tirage et `--pistes empire --cc 1000`
les quatre d’Empire Balzamik. L’installation ciblée conserve
les autres fichiers et leur provenance après vérification des SHA.
`--reprendre` conserve les captures déjà validées de la même copie. Il n'écrit
jamais les temps de classement. Le profil de chaque processus est isolé ;
`--fantomes-physiques` force les captures physiques. Tous les Godot, imports inclus,
sont lancés avec `--audio-driver Dummy` avant `--`.

Les 28 temps du classement proviennent des départs réels consignés dans
`temps_1000cc.json`. Le détail du Grand Tirage figure dans `temps_aleatoire_1000cc.json`.
