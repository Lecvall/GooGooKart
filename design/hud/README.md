# Maquettes de HUD GooGooKart

Ouvrir la [galerie](galerie.html) pour comparer les rendus Bataille, Course et les planches d’états. Chaque PNG est en 1920 × 1080.

| Direction | Intention, palette et police | Point fort | Compromis |
| --- | --- | --- | --- |
| [Grille de départ](grille/course.png) | Prolonge les menus par des panneaux arrondis, des bandeaux inclinés à damier et un accent citron. Vert sombre `#173934`, vert `#007A68`, citron `#D6FF4B`. Liberation Sans gras, italique pour les titres et les chiffres principaux. | Le citron relie la ligne du joueur, les PV et le pouvoir prêt. | Les aplats verts occupent davantage de surface que les cartouches Minimal. |
| [Arcade](arcade/bataille.png) | Évoque une borne avec des chiffres surdimensionnés, des ombres dures et des plaques de rang inclinées. Aubergine `#221432`, violet `#5B2CA2`, ambre `#FFBE50`. Liberation Sans Narrow gras et italique. | Les PV et la place se repèrent vite en vision périphérique. | Les bordures, le bandeau et l’alerte inclinée attirent simultanément le regard. |
| [Minimal](minimal/course.png) | Réduit l’emprise avec une liste compacte, un filet latéral pour le joueur local et des cartouches fins. Ardoise `#131E28`, bleu-gris `#1C2B37`, bleu glace `#A9EAFF`. Liberation Sans droite. | Dégage le plus de décor et conserve les huit portraits. | La ligne du joueur et la jauge de PV ont moins de présence en vision périphérique. |

**Recommandation.** Retenir **Grille de départ**. Les panneaux reprennent la DA des menus et la ligne citron reste identifiable au milieu des huit joueurs. La version Minimal donne une référence pour réduire l’emprise du classement si nécessaire en jeu.

## Disposition et états

Le classement et les portraits occupent le coin supérieur gauche. L’objet et le fil des éliminations partagent le bord droit, avec le fil sous l’objet. Les PV en Bataille et la place en Course occupent le coin inférieur gauche. Le pouvoir et son portrait occupent le coin inférieur droit. Le temps restant ou le groupe tour, temps de course et meilleur tour se lit le long du bord supérieur. Les messages temporaires d’effets apparaissent au centre, au-dessus du kart.

Le pouvoir à 40 % indique 18 s avant disponibilité sur une recharge de 30 s. À 100 %, l’anneau complet, le halo et le libellé « Prêt » signalent la disponibilité. Les planches figent les deux phases du clignotement des PV critiques en rouge et présentent les cartouches sur fonds clair et sombre. Le contrôle visuel à 1280 × 720 est effectué à partir des PNG mis à l’échelle.

## Sources des visuels

Deux captures Godot en 1920 × 1080 de l’arène d’essai, avec les modèles de kart, les cubes bonus et la caméra de poursuite du projet. Le cadrage Course montre les karts en file dans cette même arène. Les positions, scores, chronos et alertes sont des données de démonstration. Les huit portraits viennent de `goo-goo-kart/ui/vitrine/pilotes/`.

Les cinq icônes, les trois cadres et le médaillon de tête ont été générés avec ImageGen intégré. La consigne demandait un atlas transparent 3 × 3, des silhouettes de jouets lisibles à 64 px, aucun texte, les cinq objets isolés, trois cadres creux vert et citron, violet et orange, ardoise et bleu glace, et un médaillon or à damier. Les libellés, chiffres, jauges et panneaux ont été composés en HTML/CSS puis rendus en PNG dans Chromium.
