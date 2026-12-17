# DJ Alpinus dans Blender et Godot

Depuis la racine du dépôt, ouvrir la source ou lancer l’atelier.

```sh
/snap/bin/blender design/persos/dj_alpinus/dj_alpinus.blend
/home/tomda/.local/bin/godot --path goo-goo-kart res://tests/atelier_dj_alpinus_rig.tscn
```

**1** montre la T-pose, **2** la marche, **3** la conduite et **4 / 5** les virages. **S** affiche le squelette et **K** masque le kart pour examiner les articulations. **Espace** fige le mouvement. Glisser pour tourner, utiliser la molette pour zoomer et **R** pour recadrer.

## Retoucher le pilote

L’armature `Alpinus` est sélectionnée au repos, pieds au sol et regard vers −Y. Le personnage est orienté vers −Z dans Godot par une rotation de 180° de l’instance. Les couleurs sont peintes dans l’attribut de coins `Color`. Conserver son nom et celui des matériaux pour le raccord aux ressources Godot.

Le dos, les bras à mèches et les cuisses sont construits autour des articulations. Le visage, les lunettes, le skateboard et la chaîne proviennent de l’ancien `pilote.glb`. Les trois premiers suivent `Tete`, la chaîne et le pendentif suivent `Colonne`. Le pelage reprend les trois bruns du modèle historique, de [la référence](reference.webp) et du portrait. La texture `pelage.png` est empaquetée dans la source et le GLB, avec une couche UV `Pelage`. L’import Godot utilise les quatre ressources externes `pelage.tres` (projection triplanaire), `peau.tres`, `verres.tres` et `or.tres`.

Passer en mode Pose avec Ctrl+Tab et choisir l’action dans l’éditeur sous la vue 3D. Les quatre actions couvrent les images 1 à 25 à 24 i/s. `Conduite` donne l’assise, `Gauche` et `Droite` progressent du centre au braquage maximal et `Marche-loop` devient `Marche` en boucle à l’import. Pour retrouver le repos, dissocier l’action et réinitialiser les poses avec A puis Alt+G, Alt+R et Alt+S.

Animer les chaînes `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` en rotation locale, suffixées `.L` ou `.R`. Les os de la collection masquée **Plis** suivent la moitié de la flexion aux coudes et aux genoux. Garder les groupes de sommets, les contraintes, le modificateur d’armature et jusqu’à quatre influences normalisées par sommet.

## Réexporter après enregistrement

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 design/persos/dj_alpinus/dj_alpinus.blend -P outils/blender/dj_alpinus/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock /home/tomda/.local/bin/godot --headless --path goo-goo-kart --import
```

L’export fusionne les pièces en mémoire et remplace uniquement `goo-goo-kart/assets/pilotes/dj_alpinus/pilote_rig.glb`. Le fichier Blender et les modèles historiques restent en place. Pour reconstruire la toute première source, la commande suivante refuse d’écraser un fichier existant sauf ajout explicite de `-- --remplacer-source`, qui efface les retouches.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 -P outils/blender/dj_alpinus/modele_rig.py
```

## Dans le kart

La scène `modele_dj_alpinus.tscn` instancie `pilote_dj_alpinus_rig.tscn`. L’adaptateur `pilote_remy_dj.gd` compense le roulis déjà présent dans l’action et applique le regard et l’échelle de `Body/Driver/Head` à l’os de tête. Le tic reprend les deux oscillations amorties de 0,19 s toutes les 4,7 s autour du pivot animé.

Pour le montage rigide indépendant à pied, instancier `res://karts/visual/modele_dj_alpinus_rigide.tscn` et prélever `Body/Driver/Head` ainsi que `Body/Driver/Bijou`, à rattacher au torse. Le nouveau `Head` de conduite est un repère. Voir le [rapport de validation](../../../captures/dj_alpinus-rig/validation.md).
