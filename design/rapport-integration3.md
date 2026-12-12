# Intégration du 12 décembre 2026

Branche : `kitoutou999/integration3`, dans son worktree Orca dédié.
Base remise à `main` local (`f3461f8`, documentation admin conservée).
Le `git fetch origin` ne révèle aucune avance : `origin/main` reste à `cc8a34b` et est déjà ancêtre de la branche.

## Fusions

Les branches ont été fusionnées dans l'ordre demandé, avec des commits de fusion distincts :

1. `kitoutou999/admin2` (`58702fc`) → `fe6730d`.
2. `kitoutou999/bots-ven` (`e15ae7c`) → `8d035a2`.
3. `kitoutou999/popups3` (`336fa90`) → `b059107`.
4. `kitoutou999/margeniol-ctrl` (`b953589`) → `a0caadd`.
5. `kitoutou999/ven-web` (`3b11dd1`) → `d0ad9bf`.

Seul conflit explicite : `partie/venerarbre.gd`, lors de la fusion des bots.
La résolution conserve les charges et transformations admin en attente, aux scores et en Course,
réserve les apparitions naturelles à la Bataille en cours, applique le délai d'activation selon
la difficulté des bots et utilise leur nouveau cerveau en excluant les admins invisibles.

Les autres fichiers ont fusionné automatiquement. Dans `ui/venerarbre_controles.gd`,
le déblocage admin aux scores et la lecture des mouvements via `ggkVisee` sont tous deux présents.
`ui/menu.gd` conserve `$Menu.hide()` dans `_fermer_accueil()` ; l'essai réel des entrées
Margeniol vérifie que le Control plein écran ne capture plus les clics et les taps.

## Corrections des essais

- `essai_venerarbre` attend désormais le délai d'activation des bots ; les assertions de
  décision et les essais dédiés remplacent l'attente obsolète d'un tir immédiat.
  Une garde termine aussi l'essai en échec si l'activation manque, au lieu de rester bloqué
  après un accès invalide au dictionnaire.
- La fixture de `essai_gameplay` fournit les vrais gestionnaires `Venerarbre` et `Admin`,
  avec leur simulation automatique désactivée.
- La fixture de `essai_margeniol` fournit aussi le gestionnaire `Admin` consulté par les dégâts.
- `essai_difficulte_venerarbre` vérifie maintenant le vrai sélecteur serveur : perte
  d'une cible admin devenue invisible, arrêt du tir et réacquisition après désactivation
  de l'invisibilité, avec le délai de réaction.
- Les deux UID manquants des nouveaux scripts réseau admin sont ajoutés.

## Validation

Tous les lancements de Godot utilisent `--audio-driver Dummy`.
Deux imports `--headless --path goo-goo-kart --import` ont été effectués ; les fichiers
`.import` parasites ont été restaurés individuellement, également après l'export.
Les essais suivants se terminent tous avec le code 0 après les corrections ciblées :

| Essai | Résultat |
| --- | --- |
| `essai_admin.gd` | 0 échec ; activation seul en attente, commandes et transformation en Course |
| `outils/essai_admin_reseau.py` / `essai_admin_reseau.gd` | Serveur et deux clients, trois codes 0, aucune erreur RPC/script |
| `essai_venerarbre.gd` | 0 échec, collecte, activation différée, dégâts, expiration et score |
| `essai_venerarbre_fluidite.gd` | 0 échec ; pas caméra de 0,0375 à 0,0500 m à 120 images/s, aucune image immobile |
| `essai_venerarbre_tactile.gd` | 0 erreur |
| `essai_margeniol.gd` | Dégâts serveur, cadence, protections, bots, arrêt et drone validés |
| `essai_entrees_margeniol.gd` sous Xvfb | 0 échec ; menu fermé, souris, clavier, manette et tactile |
| `essai_gameplay.gd -- --essai-popups` | Pop-ups OK |
| `essai_difficulte_venerarbre.gd` | Précision facile 2,42 %, normale 29,23 %, difficile 57,47 % ; collecte, suivi et invisibilité OK |
| `essai_bot_venerarbre.gd` | Bot actif, parcours 10,08 m, trois tirs, cible à 92 PV |
| `essai_hash_version.gd` | Empreintes Python/GDScript et messages web/natif cohérents |
| `essai_kart.gd` | Avance de 18,67 m en deux secondes, reste au sol |
| `essai_gameplay.gd` complet | Gameplay OK, y compris les pop-ups et les bots |
| `outils/essai_venerarbre_reseau.py` | Serveur et huit clients, neuf codes 0, aucune erreur RPC/script |

`essai_admin` et `essai_entrees_margeniol` signalent à la fermeture 12 instances ObjectDB
retenues et six ressources encore utilisées, malgré leurs assertions réussies et leur code 0.
Ces messages de fermeture restent à traiter ; les essais réseau n'en présentent aucun.

Export de contrôle réussi, sans erreur ni avertissement :

```sh
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web /tmp/googookart-integration3/web/index.html
```

La coquille exportée contient `ggkVisee` ; cet export contrôle la génération web,
sans constituer un nouvel essai de visée dans un navigateur.
Journaux locaux : `/tmp/googookart-integration3/` ; les reprises corrigées portent
les suffixes `-reprise.log` et `-final.log`.
Vérification finale : `git diff --check` sans erreur.
Aucun push, aucune fusion dans `main`, aucun déploiement.
