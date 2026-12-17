# Modifier un circuit dans Godot 4.7.2

Ouvrez `goo-goo-kart/project.godot`, puis double-cliquez sur **`res://modes/course/alpinus/alpinus.tscn`** dans le panneau **Système de fichiers**. Passez en **3D**.

## Déplacer un virage du Club Alpinus

1. Dans **Scène**, ouvrez **Bifurcation > Pièces > 11 Festival** ou tapez `virage` dans le filtre. Cliquez sur **Virage droit 56**. Placez la souris dans la vue 3D et appuyez sur **F** pour le cadrer. [Voir la sélection](../captures/course/alpinus/edition/virage-editeur.png).
2. **W** déplace la pièce avec les flèches, **E** la tourne et **R** change sa taille. **Ctrl+D** crée une [copie](../captures/course/alpinus/edition/duplication.png) au même endroit. Déplacez-la. **Suppr** enlève la pièce et sa collision. L’œil ne fait que la cacher. **Ctrl+Z** annule.
3. Pour ajouter une pièce neuve, glissez `mur_droit.tscn`, `mur_courbe.tscn`, `bordure.tscn` ou `pilier.tscn` depuis `alpinus/pieces/` sur la zone voulue dans **Scène**. Dans **Inspecteur**, réglez **Rayon**, **Angle** et **Hauteur** du mur courbe. À 0°, réglez **Longueur**. Les murs en dévers gardent le profil de leur pente.
4. Cliquez sur la racine **ClubAlpinus**, puis **Afficher / masquer les collisions** dans l’inspecteur. Les [traits verts](../captures/course/alpinus/edition/collisions.png) montrent les surfaces de contact, y compris la protection invisible au-dessus des murs. Réactivez l’aperçu après un ajout.
5. Enregistrez avec **Ctrl+S**. Le jeu lit les positions et calcule les collisions au chargement. Aucun passage par Blender n’est nécessaire.

## Essayer tout de suite

Depuis la racine du dépôt, lancez cette commande, puis appuyez sur **Tab** pour [rouler en balade](../captures/course/alpinus/edition/balade.png) ou **E** pour vous déclarer prêt.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --path goo-goo-kart -- --solo --mode course --piste res://modes/course/alpinus/alpinus.tscn --bots 0
```

## Tracé, départ et animations

- Sur **ClubAlpinus**, déplacez les points de la courbe `trace.tres` dans la vue 3D. Le premier marque l’arrivée. Réglez **Espacement** pour les portes ou remplissez **Ancrages Portes** avec leurs positions dans l’ordre du tour. **Recul Grille** et **Pas Grille** règlent les huit départs. **Régénérer les repères** actualise les marqueurs. Le sol et ses bandes peintes restent à leur place.
- Sous **Bifurcation > Animations**, déplacez **Batteur**, **Caisson** ou les points de chute dans **Impacts**. **Cible** est le premier impact. Sous **Pont**, déplacez chaque rampe entière avec ses collisions.
- Gardez les noms et la structure des groupes animés. Ne modifiez pas `modeles.res` ni les scripts pour déplacer une pièce. Après une modification de piste, vérifiez les fantômes avant de les réutiliser.

[Comparaisons avant et après, performances et arrêts encore observés](courses/dj-alpinus/README.md#contrôle-de-la-conversion).

## Autres circuits

| Circuit | Déjà accessible | Travail à prévoir pour séparer les pièces |
|---|---|---|
| `googoo` | Tracé, passerelle et trois turbos sous **Variante > Jardin** | Important pour le jardin, les obstacles et le pont qui s’effrite. |
| `hmigo` | Courbe, siphons, turbos et volumes sous **Collisions** | Important pour découper la maison et rattacher chaque volume à son objet visible. |
| `voie_lardon` | Tracé magnétique, chaussée en bloc et décor | Moyen à important pour séparer les tronçons en conservant la gravité. Le générateur écrase la chaussée. |
| `blocus_2` | Courbe et soleil | Important pour rendre indépendants les bâtiments et collisions créés par **Campus**. |
| `aleatoire` | Courbe et paramètres du viaduc généré | Important pour conserver les retouches entre deux tirages. Circuit laissé intact. |
