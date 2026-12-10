# Arbre mème dans l’arène web

Le tronc est centré derrière le mur nord en `(0, 0, -40)`, avec le visage tourné vers le centre (+Z). L’échelle uniforme de 3 porte la hauteur à 20,55 m, soit 6,85 fois celle du mur. Le bord du feuillage le plus proche reste à 0,85 m de la face externe du mur. L’arbre n’a pas de collision et ne projette pas d’ombre sur la piste. La caméra de poursuite conserve son cadrage et son comportement au contact des murs.

## Captures Chromium

Les captures ont été prises sous Xvfb à 1 152 × 648 avec la caméra de poursuite du kart. Le visage, l’écorce et les feuilles sont texturés.

| Départ | Observation |
| --- | --- |
| [1](depart-1.png) | L’arbre se voit de face en roulant droit vers le centre. |
| [2](depart-2.png) | Le cap initial vise l’est. L’arbre entre par la gauche [au premier virage](depart-2-virage.png). |
| [4](depart-4.png) | Le visage se voit de trois quarts. La couronne dépasse du cadre depuis ce côté proche du mur. |
| [6](depart-6.png) | Le kart part vers le sud, dos à l’arbre. Le visage revient dans le champ [après avoir tourné](depart-6-virage.png). |

Les départs qui font face au sud gardent naturellement l’arbre derrière la caméra tant que le pilote conserve son cap.

## Coût et déploiement

Le GLB contient 104 984 triangles à pleine résolution et cinq surfaces, soit jusqu’à cinq appels de dessin par passage de couleur. L’import conserve les niveaux de détail générés par Godot et désactive la géométrie d’ombre du modèle. La vue de préchauffage dessine l’arbre pendant deux images avant la connexion WebSocket. L’export dédié exclut le modèle et le serveur headless ne l’instancie pas.

Le PCK web est passé de **113 372 octets** à **8 082 020 octets** (+7 968 648 octets, soit +7,60 Mio). Le PCK dédié déployé pèse 114 704 octets. L’empreinte SHA-256 du PCK web sur le Pi correspond à celle de l’export local. Le script `outils/deployer_pi.sh` a redéployé le jeu et le service dédié est actif. Deux clients Chromium ont rejoint le site public et vu les arrivées en jeu. [Capture en ligne](en-ligne.png).

Les deux tests Godot et les quatre essais Python existants passent.

## Mesure en conduite

Le [banc précédent](../diagnostic-web/mesures.md) a exécuté ses 20 cycles de conduite sur le site public avec `?diag_images=1`, avec Chromium sous Xvfb et ANGLE/OpenGL sur AMD Radeon Renoir. D’autres clients ont été présents pendant une partie du parcours.

| Durée | Intervalles rAF | Intervalles > 50 ms | Maximum rAF | Maximum Godot |
| ---: | ---: | ---: | ---: | ---: |
| 122,46 s | 7 348 | 0 | 16,8 ms | 20,7 ms |

Godot a relevé 49 à 215 appels de dessin par image pour la scène entière, avec 20 sauts, 17 dérapages et 6 turbos. Aucun appel WebGL suivi n’a dépassé 5 ms pendant la conduite. Le plus long intervalle rAF avant la conduite était de 2,15 s. Le diagnostic Godot a également relevé 91,2 ms pendant la fermeture du navigateur, après le dernier échantillon de conduite.

## Optimisation du modèle web

Le maillage simplifié conserve les cinq surfaces et passe de **104 984 à 35 486 triangles** à pleine résolution (−66 %). La texture couleur du visage passe de 1 536 × 1 024 à 768 × 512 pixels. L’import Godot compresse les six textures intégrées en Basis Universal. L’échelle, la silhouette générale et les détails du visage restent lisibles depuis la caméra de poursuite. Les textures sont un peu plus douces de près. [Avant](avant-optimisation.png) · [Après](apres-optimisation.png) · [Import glTF dans Godot](https://docs.godotengine.org/en/4.7/classes/class_gltfstate.html#enum-gltfstate-handlebinaryimagemode).

| Fichier | Avant | Après | Réduction |
| --- | ---: | ---: | ---: |
| GLB | 3 842 212 octets | 1 620 076 octets | 58 % |
| PCK web | 8 082 020 octets | 2 366 852 octets | 71 % |

La source haute définition est conservée dans le commit `8c86bdf`. Reproduction avec glTF Transform 4.5.1, à partir de cette source.

```sh
npx --yes @gltf-transform/cli@4.5.1 weld original.glb soude.glb
npx --yes @gltf-transform/cli@4.5.1 simplify soude.glb simplifie.glb --ratio 0.30 --error 0.003
npx --yes @gltf-transform/cli@4.5.1 resize simplifie.glb arbre_meme.glb --pattern Ecorce_du_visage --width 768 --height 768
```

Après redéploiement, deux clients Chromium ont rejoint la même partie sur le site public. Les six tests existants passent. Sur huit cycles du banc de conduite (48,99 s, 2 939 intervalles rAF), aucun intervalle n’a dépassé 50 ms. Le maximum était de 16,8 ms côté navigateur et de 18,4 ms dans Godot.
