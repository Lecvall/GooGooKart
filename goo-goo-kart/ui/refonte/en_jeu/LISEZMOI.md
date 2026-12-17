# Interface en jeu

Contrôles Godot natifs adaptatifs pour le salon de course, les HUD course et bataille, la pause, les résultats, la revue et les notifications de récompenses. Les points d'entrée existants du HUD, des effets, des commandes tactiles et des résultats restent utilisés. Aucun écran n'est une capture de maquette.

## Organisation

- `conduite.gd` : position, tours, chrono répliqué, classement proche, objets, recharge, alertes et fil des éliminations ; point d'entrée conservé dans `ui/hud/grille.gd`.
- `salon.gd` : liste des vrais karts, états prêts répliqués, jauge des joueurs humains et aperçu du circuit sur le fond animé des menus. Le bouton prêt appelle l'action RPC existante de la course, avec ses contrôles serveur. La touche de scores alterne salon et balade.
- `pause.gd` : dégradé, damier, icônes et chronomètre de pause. Le menu appelle les mêmes paramètres que l’accueil via `ui/refonte/personnel/options.gd`. Les confirmations et les actions de jeu restent dans `ui/hud/menu_pause.gd`.
- `resultats.gd` : présentation du tableau spécialisé existant, y compris Humpty, invités, erreurs et cas non classés. Aucun vainqueur n'est annoncé si personne n'a terminé la course.
- `podium.gd` : un modèle 3D par vainqueur dans une vue isolée. Deux ex æquo apparaissent ensemble. À partir de trois, le tableau identifie tous les premiers et le podium indique leur nombre.
- `revue.gd` et `entrees_revue.gd` : présentation et commandes natives de la simulation existante ; les poses, caméras, vitesses, arrivées et la bande de rembobinage restent dans `ui/hud/revue.gd`.
- `notifications.gd` : affiche uniquement les confirmations du contrat de résultats, sans API ni sauvegarde supplémentaire.
- `style.gd` : palette citron, vert, sombre et crème ; police Nunito gras italique existante `ui/polices/titre.tres`.

## Récompenses

La notification or exige simultanément `course.recompense.nouveau_deblocage == true`, `enregistree == true` et l'absence d'état invité, erreur ou session expirée. Le champ `nouveau_deblocage` est transmis par le travail du coordinateur dans le contrat serveur ; une simple victoire enregistrée ne suffit jamais.

La notification de record exige une course Speedrun, `course.bilan.record == true`, un temps strictement positif et l'absence d'état invité, erreur ou session expirée. Les temps, meilleur tour et rang viennent du bilan reçu.

Les deux confirmations sont mises en file, or puis record lorsqu'elles sont reçues ensemble. Chaque type est présenté au plus une fois par manche. Fermer une notification conserve le tableau et permet de présenter la suivante. Aucun déblocage n'est inventé ou mémorisé par cette interface.

## Ressources

Les portraits `tetes/*.png` sont extraits sans transformation des PNG incorporés dans `design/refonte-ui/hud/index.html`, tableau `faces`, dans l'ordre des huit pilotes du catalogue. `style.gd` privilégie `ui/refonte/selections/tetes/` lorsqu'il existe, puis ces copies locales. `kart-or.png` est l'illustration existante incorporée dans `design/refonte-ui/recompenses/index.html`, sans vidéo ni donnée de démonstration. Les fonds sont des copies des ressources existantes du lot départ, uniquement dans ce dossier. Objets, polices, modèles et matériaux viennent du jeu existant.

## Validation ciblée

Copie de travail : `/tmp/ggk-refonte-en-jeu/projet`. Godot 4.7.2 lancé exclusivement sur cette copie avec `--audio-driver Dummy`. Profil isolé par `XDG_DATA_HOME=/tmp/ggk-refonte-en-jeu/donnees`. Aucun appel API, navigateur, compte réel ou sauvegarde réelle utilisé.

Captures : `/tmp/ggk-refonte-en-jeu/captures`, PC 1280 × 720 et paysage 844 × 390. Les captures `notification_*_contrat_*` proviennent de fixtures de réception locales et ne prouvent aucun gain réel de compte. Elles vérifient l'affichage, les gardes et la file de notifications ; la preuve serveur du premier déblocage relève du contrat testé par le coordinateur.

Le bilan détaillé et les journaux sont dans `/tmp/ggk-refonte-en-jeu/rapport.md`. Les essais couvrent les trois groupes d'écrans, les appuis et relâchements tactiles, les événements clavier et manette, la revue simulée, les cas particuliers de résultats et le préchauffage. Aucune suite complète n'a été exécutée.
