# Fusion Speedrun, Empire Balzamik et karts médailles

Les deux travaux étaient restés dans des worktrees antérieurs à la refonte. Le confort a été raccordé aux écrans actuels, puis Empire au catalogue et à l’annuaire. Les karts médailles ont ensuite reçu une règle de déblocage commune.

## 1. Confort Speedrun

- **Code** dans `goo-goo-kart/` · `core/sons.gd`, `karts/kart_rig.gd`, `karts/livrees/fantome_visuel.gd`, `karts/livrees/joueur.gd`, `modes/course/{affichage,course,record_personnel,trace_course}.gd`, `partie/{bruitages,partie}.gd`, `ui/{grille_depart,hud,menu}.gd`, `ui/refonte/en_jeu/pause.gd` et `ui/refonte/selections/karts.gd`.
- **Service** · `salons/comptes.py` et `salons/lobby.py` pour la livrée et la couleur des traces. Les traces anciennes conservent leurs données et utilisent la livrée standard par défaut.
- **Essais** · `goo-goo-kart/tests/{essai_navigation_menu,essai_grille_depart,essai_redemarrage_speedrun,essai_redemarrage_reseau}.gd` et `outils/essai_redemarrage_speedrun.py`. Navigation avec 52 contrôles réussis, parcours tactile et manette réussis, appui court sans relance, maintien de 0,4 s avec une seule relance et refus côté serveur dès qu’un second joueur est présent.
- **Captures** · Kart solo [avant](../captures/confort-speedrun/kart-avant.jpg) et [après](../captures/confort-speedrun/kart-apres.jpg). Contre-la-montre [avant](../captures/confort-speedrun/record-avant.jpg) et [avec Mon record](../captures/confort-speedrun/record-apres.jpg), sur un compte local avec une trace de démonstration.

## 2. Empire Balzamik

- **Fichiers** · `goo-goo-kart/modes/course/empire/`, `goo-goo-kart/ui/vitrine/arenes/empire.webp`, `design/courses/empire/` et `captures/course/empire/`. Catalogue dans `goo-goo-kart/ui/grille_depart.gd` et `salons/lobby.py`. Couverture dans `goo-goo-kart/tests/{audit_conduite,audit_sols,essai_cylindrees,essai_grille_depart,essai_fantomes_hybrides,verifier_trajectoires}.gd`.
- **Conduite** · À 300, 500 et 1 000 cc, le bot ordinaire a franchi 134 portes sur 134 en 123,03 s, 97,77 s et 69,47 s, sans replacement. Les quatre médailles ont bouclé un tour à chaque cylindrée en physique. Un contact avec le mur a été relevé pour Argent à 1 000 cc, après sa ligne d’arrivée, en `(138,72 ; 18,97 ; -1,73)`. La simulation a terminé dans les trois cas, avec des avertissements de libération des ressources à l’extinction du banc à 300 et 500 cc.
- **Sols et réseau** · 335 011 sondes hors des quatre vides prévus, 142 appuis de grille et de replacement, 39 plaques et aucune intrusion. Le contrôle des références a validé 148 vérifications. Un salon Speedrun privé en boucle locale a chargé Empire à 500 cc avec les quatre médailles et est passé du décompte à la course.
- **Web** · PCK Brotli de 60 617 910 octets sur la base locale à 63 734 512 après les deux intégrations, soit +3,12 Mo. Le GLB de 12,36 Mo reste celui de la source. Le travail de téléchargement à la demande reste dans son worktree. Son séparateur détecte la scène Empire à partir du chemin de la carte.
- **Chromium** · À 1 152 × 648 avec la Radeon RX 6750 XT, 5,91 s jusqu’à l’état jouable sur Empire contre 6,47 s sur La Voie Lardon, sur un lancement à froid par export. Au premier passage dans la montée, environ 1,9 s après l’entrée d’accélération, intervalle médian de 16,7 ms, 95e centile de 16,8 ms et aucune pause supérieure à 150 ms pendant l’échantillon après le décompte. En rendu logiciel, Empire a chargé en 18,0 s et le 95e centile monte à 517 ms.
- **Captures** · Menus [avant](../captures/course/empire/empire-avant.jpg) et [après](../captures/course/empire/empire-apres.jpg). Circuit [avant intégration](../captures/course/empire/bunker.jpg) et [dans Chromium](../captures/course/empire/empire-en-jeu.jpg). Cinq captures Empire totalisent 647 535 octets.

## 3. Karts médailles

- **Code** dans `goo-goo-kart/` · `karts/livrees/joueur.gd`, `modes/course/{affichage,course}.gd`, `partie/partie.gd`, `ui/{grille_depart,menu}.gd`, `ui/refonte/selections/{karts,pilotes}.gd` et `ui/refonte/en_jeu/notifications.gd`.
- **Service et documentation** · `salons/{comptes,comptes_admin,lobby}.py` et `salons/{COMPTES,SPEEDRUN}.md`. La colonne `medaille` identifie les anciennes victoires comme Or. La migration inscrit les comptes ayant remporté les cinq défis historiques dans `karts_medailles`, qui conserve les droits acquis indépendamment du catalogue. Les nouveaux droits requièrent les sept pistes, Grand Tirage et Empire compris.
- **Règle** · À 1 000 cc, le serveur compare la fin du joueur aux bots présents dès le départ. Une arrivée avant un bot valide sa médaille, même s’il roule encore à cet instant. Égalités et remplacements de bots sont exclus. Un joueur qui devance plusieurs bots valide chaque victoire constatée. La base conserve une victoire par compte, piste et médaille. Le ticket et l’annuaire autorisent la livrée en réseau, y compris dans les traces.
- **Essais** · `salons/test_lobby.py`, `outils/essai_compte_reseau.py` et `goo-goo-kart/tests/{essai_compte_reseau,essai_or,essai_aleatoire_karts,essai_fantomes_hybrides}.gd`. Sept essais Python ciblés ont vérifié la migration, les anciens rattachements, les invités, les droits et les traces. Le parcours Godot a vérifié les cadenas, la progression, la présélection Or, le refus d’une livrée verrouillée en réseau et les notifications multiples.

`massif.glb.import` provient du travail source et conserve son réglage de matériau. Aucun fichier de trajectoire de bot ni `alpinus.tscn` ne figure dans les modifications.
