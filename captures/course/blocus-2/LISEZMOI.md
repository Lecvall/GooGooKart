# Le Blocus 2 · Contrôles de la refonte

Godot 4.7.2, Compatibility, 1 152 × 648 px. La caméra se situe à 1,48 m au-dessus de la piste, avec un champ vertical de 69°. La scène seule est chargée, sans HUD. Les repères de caméra restent attachés aux mêmes points du tracé entre facbfb5 et la refonte. Les mesures de rendu incluent les ombres et ne prédisent pas la fréquence d’images dans un navigateur.

| Secteur | Avant | Après | Appels de dessin avant → après |
| --- | --- | --- | --- |
| Grille | ![Grille avant](avant/grille.jpg) | ![Grille après](apres/grille.jpg) | 172 → 133 |
| Entrée du S3 | ![Entrée du S3 avant](avant/s3.jpg) | ![Entrée du S3 après](apres/s3.jpg) | 145 → 116 |
| Passerelle | ![Passerelle avant](avant/dessus.jpg) | ![Passerelle après](apres/dessus.jpg) | 131 → 107 |
| Descente du S2 | ![Descente du S2 avant](avant/s2.jpg) | ![Descente du S2 après](apres/s2.jpg) | 109 → 87 |
| Épingle | ![Épingle avant](avant/virage.jpg) | ![Épingle après](apres/virage.jpg) | 130 → 102 |
| Approche de la passerelle | ![Approche de la passerelle avant](avant/approche.jpg) | ![Approche de la passerelle après](apres/approche.jpg) | 225 → 155 |
| Passage bas | ![Passage bas avant](avant/dessous.jpg) | ![Passage bas après](apres/dessous.jpg) | 221 → 135 |
| Amphi | ![Amphi avant](avant/amphi.jpg) | ![Amphi après](apres/amphi.jpg) | 194 → 125 |
| Parvis de la BU | ![Parvis de la BU avant](avant/entree.jpg) | ![Parvis de la BU après](apres/entree.jpg) | 170 → 109 |
| Rayonnages | ![Rayonnages avant](avant/bu.jpg) | ![Rayonnages après](apres/bu.jpg) | 162 → 105 |
| S1 | ![S1 avant](avant/s1.jpg) | ![S1 après](apres/s1.jpg) | 165 → 93 |
| Parking | ![Parking avant](avant/parking.jpg) | ![Parking après](apres/parking.jpg) | 183 → 114 |
| Vélos | ![Vélos avant](avant/velos.jpg) | ![Vélos après](apres/velos.jpg) | 166 → 98 |

## Défauts reproduits et corrections

- Avec la subdivision initiale de 0,85 m, quatre sections inversaient localement un triangle à 228,60, 290,64, 291,49 et 292,34 m. Le contrôle complémentaire à 0,40 m donnait neuf inversions de rive. Les tangentes de sortie du S2 et des deux courbes ont été reprises. L’intérieur du trottoir se resserre dans l’épingle.
- Les rayons trouvaient déjà du support sur la version initiale. En revanche, la différence de hauteur entre le plan du ruban et la courbe atteignait 6,1 cm. Le profil de rampe, la subdivision longitudinale et la découpe transversale du maillage commun au rendu et à la collision ramènent cet écart à 1 cm sur les lignes mesurées. La pente maximale mesurée passe de 14,35° à 12,81°.
- À droite, la capsule rencontrait une aile du pont à +3,8 m entre 193,52 et 195,92 m et à +5,3 m entre 190,72 et 196,72 m. Les barrages empiétaient aussi à −5,3 m vers 122 m et à +5,3 m vers 204 et 583 m. Les ailes, les appuis et les obstacles ont été dégagés. Le panneau partiellement caché par la façade a été avancé.
- Les marquages génériques jaunes des checkpoints ont été masqués sur cette scène. Les portes restent actives. Les places de parking suivent la route et les hachures identifient le côté occupé. Les trois voitures et les cinq vélos sur le bord de piste restent fixes.

## Vérification finale

- 2 331 profils espacés de 40 cm au plus, 17 lignes de −6,28 à +6,28 m, soit 39 627 rayons et autant de requêtes avec la capsule de kart. Aucun support manquant, aucun obstacle hors des quatre groupes prévus au parking. Cinq lignes dégagées sur toute la boucle à 0, ±1,20 et ±2,35 m. Les huit places de la grille sont libres et portent sur la chaussée.
- Aucun triangle inversé sur les 13 816 triangles de chaussée, les 11 894 de peinture et les 15 136 des abords. Aucune intrusion dans le gabarit visuel contrôlé à partir des boîtes des décors sur 12,74 m de large, 5,90 m au parking, entre 9 cm et 2,49 m de hauteur.
- Les deux bots de la partie solo terminent les trois tours de 932,2 m et leurs 45 portes en 331,6 et 331,8 secondes simulées. À chaque tour le test vérifie les passages au sol à 7,80 m puis 0 m. Aucun pilotage externe.
- Les captures donnent 87 à 155 appels de dessin avec les lots MultiMesh par région. Le pic sur ces vues est de 604 292 primitives contre 720 754 auparavant. Aucun export Web réalisé.

## Reproduire depuis la racine

```sh
godot --headless --path goo-goo-kart -s res://tests/essai_blocus_2.gd -- --audit
godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_blocus_2.gd -- --mode course --piste res://modes/course/blocus_2/blocus_2.tscn --bots 2
godot --rendering-method gl_compatibility --resolution 1152x648 --path goo-goo-kart -s res://tests/essai_blocus_2.gd -- --vues /tmp/blocus
```
