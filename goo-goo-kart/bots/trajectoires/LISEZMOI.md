# Références physiques hybrides

60 courses physiques homologuées : Hmigo, Blocus 2, Alpinus, Voie Lardon et Le Grand Tirage,
300/500/1000 cc, Diamant/Or/Argent/Bronze. GooGoo n'a aucune trajectoire :
son pont conserve toujours les pilotes physiques. Le Grand Tirage utilise la piste fixe `aleatoire`.

`provenance.json` contient les 15 captures communes, leurs mesures par pas,
les hashes SHA256 et le poids des 60 ressources compressées. Chaque ressource
embarque aussi ses sources physiques hachées, le moteur, les passages et
l'empreinte géométrique de la piste. Les valeurs d'horloge des captures accélérées
sont explicitement nommées non-références : elles ne constituent pas le catalogue
réel de `temps_medailles.gd`.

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

Régénération muette et séquentielle sur copie isolée :

```sh
python3 outils/generer_trajectoires.py --sortie /tmp/ggk-nouvelles-trajectoires --installer
```

Par défaut, l'outil régénère les 48 historiques (12 quatuors). `--pistes aleatoire`
sélectionne les 12 références du Grand Tirage ; l'installation ciblée conserve
les autres fichiers et leur provenance après vérification des SHA.
`--reprendre` conserve les captures déjà validées de la même copie. Il n'écrit
jamais les temps de classement. Le profil de chaque processus est isolé ;
`--fantomes-physiques` force les captures physiques. Tous les Godot, imports inclus,
sont lancés avec `--audio-driver Dummy` avant `--`.

Les vingt temps historiques sont conservés dans le catalogue cumulatif ; les quatre
temps réels du Grand Tirage sont aussi documentés dans `temps_aleatoire_1000cc.json`.
Voir `design/rapport-grand-tirage-trajectoires.md` pour les 24 références et leur validation.
