# Livrées des fantômes argent et bronze

Modifications locales livrées le 15 décembre 2026. Dix captures natives et six captures Chromium WebGL de 1920 × 1080 sont fournies, prises sur le Circuit GooGoo avec son éclairage réel, sous Godot 4.7.2. Aucun import global dans le dépôt partagé, commit, push ni déploiement n'a été exécuté.

## Résultat visuel

- **Argent — Cryo-rallye** : métal argent froid brossé, deux bandes bleu nuit séparées par une nervure argent, filets glacés, chevrons latéraux, rivets et cartouche de rang II sur le nez.
- **Bronze — Fonderie** : bronze cuivré chaud, bande centrale chocolat, filets vert-de-gris, patine irrégulière, sillons diagonaux, rivets et cartouche de rang III.

Les motifs sont calculés dans les coordonnées de la carrosserie, indépendamment des UV de la palette d'origine. Le shader spatial partage son programme entre les deux livrées ; il ne charge aucune texture supplémentaire, ne lit pas l'écran et n'utilise aucune boucle. Le grain fin est filtré selon les dérivées pour limiter le scintillement à distance. Les couleurs, la métallicité, la rugosité et une faible émission maintiennent la lisibilité sous l'éclairage du jeu.

Seules les surfaces originales `Paint` et `Accent` reçoivent la livrée. Les matériaux des pilotes, des pneus et des détails mécaniques conservent leurs couleurs et textures. L'or continue d'utiliser `karts/or.tres`, sans changement de teinte, métallicité, rugosité ou émission ; les joueurs normaux et les karts or des joueurs restent inchangés.

## Contrat et superposition des fantômes

`KartRig` expose `var medaille: String = ""`. Les valeurs `"argent"` et `"bronze"`, renseignées avant `ready`, sont prioritaires sur `dore`. La livrée est réappliquée après une mise à jour de couleur et après `charger_skin`.

À la demande complémentaire du coordinateur, `KartRig` gère aussi toute l'opacité des karts dont `fantome == true`, sur des copies locales des matériaux et sur les sprites des pilotes. L'alpha au loin vaut **0,78**, correspondant à une transparence de **0,22**. Cela corrige la limitation de `GeometryInstance3D.transparency`, ignorée par Compatibility et Mobile ([documentation Godot](https://docs.godotengine.org/en/4.4/classes/class_geometryinstance3d.html)). L'intégration a retiré l'ancien bloc d'opacité de `partie.gd` ; ce fichier n'a pas été modifié par ce worker.

L'alpha descend progressivement avec la distance jusqu'à **0,045** à moins de 0,8 m du joueur, retrouve 0,78 à 3,2 m et s'atténue aussi dans le couloir entre la caméra courante et le joueur, ou très près de la caméra. Le retour est lissé dans le temps. Aucun fantôme n'est masqué avec `hide()` ; aucune position, collision, commande ou propriété physique n'est changée. La caméra utilisée est la vraie `KartCamera` du joueur, sans modification de son comportement.

`etiquette.gd` affiche le vrai nom suivi de ` · Fantôme`. La largeur maximale des seules étiquettes fantômes passe à 280 px afin que `Bot bronze · Fantôme` reste complet. Les couleurs et les décalages verticaux viennent de la vraie fabrique `Partie._creer_kart` et sont vérifiés dans le test de rendu.

## Fichiers

| Fichier | Modification |
| --- | --- |
| `goo-goo-kart/karts/kart_rig.gd` | Contrat `medaille`, priorité visuelle, gestion de l'opacité des fantômes |
| `goo-goo-kart/karts/etiquette.gd` | Vrais noms, largeur des étiquettes fantômes et réduction/atténuation près de la caméra |
| `goo-goo-kart/karts/livrees/medailles.gd` | Application locale aux surfaces de carrosserie |
| `goo-goo-kart/karts/livrees/medaille.gdshader` | Deux dessins et finitions procédurales |
| `goo-goo-kart/karts/livrees/argent.tres` | Palette et matériau argent |
| `goo-goo-kart/karts/livrees/bronze.tres` | Palette et matériau bronze |
| `goo-goo-kart/karts/livrees/fantome_visuel.gd` | Copies des matériaux, alpha réel, proximité, axe caméra et restitution |
| `goo-goo-kart/tests/essai_livrees_medailles.gd` | Régressions sur les huit pilotes et le modèle par défaut |
| `goo-goo-kart/tests/essai_fantomes_visuels.gd` | Alpha, proximité, caméra, retour et isolation des ressources |
| `goo-goo-kart/tests/capturer_livrees_medailles.gd` | Rendu et conduite réels, captures et contrôles des étiquettes |
| `goo-goo-kart/tests/livrees_medailles_web.gd` et `.tscn` | Banc local utilisant la vraie fabrique de Partie et la vraie caméra dans l'export Web |
| `goo-goo-kart/tests/valider_livrees_chromium.py` | Contrôles et captures des six vues via Chromium Orca |
| `goo-goo-kart/tests/essai_etiquettes_fantomes.gd` | Régression de la taille et de l'opacité des étiquettes, joueurs normaux inclus |

## Validation

**934 contrôles réussis, aucun échec** : 422 pour les livrées, 501 pour les fantômes et 11 pour les étiquettes. Les huit pilotes sont couverts : GooGoo, Aléatoire, Hmigo, Rémy, Margeniol II, Vinaigre, Carbo-man et DJ Alpinus. La vérification inclut les surfaces du pilote et des roues, les sprites d'Aléatoire, la conservation de la palette et du repère du shader après duplication, les recolorations répétées sans cumul d'alpha, le rechargement du skin, les ressources partagées et les collisions. Le dernier test vérifie la lisibilité au départ, la réduction des seules étiquettes fantômes à proximité de la caméra, leur restauration après éloignement et l'absence de changement sur les étiquettes des joueurs normaux.

Le test de rendu s'est terminé avec le **code 0**, dix captures enregistrées et aucun échec. La conduite réelle donne le même déplacement de **11,393 m**, la même vitesse de **9,1 m/s** et le contact au sol pour or, argent et bronze. La séquence de départ commun utilise la vraie fabrique de Partie et la vraie caméra de poursuite ; elle contrôle exactement `Bot or · Fantôme`, `Bot argent · Fantôme`, `Bot bronze · Fantôme`, les trois couleurs et les trois hauteurs. Elle vérifie ensuite l'atténuation à la superposition et le retour à l'alpha normal après éloignement.

Les cinq fichiers `.import` déjà modifiés avant le travail sont **strictement identiques à leur état initial** selon leurs SHA-256. Le détail est dans `imports-preserves.json`. Aucun fichier de physique, de pilote importé, de compte, de bot, de réseau, de `partie/` ou de projet n'a été édité par ce worker.

Le rendu natif a été complété par un véritable export Web exécuté dans Chromium, détaillé ci-dessous.

Commandes de reproduction, depuis la racine du dépôt :

```bash
godot --headless --path goo-goo-kart --script res://tests/essai_livrees_medailles.gd
godot --headless --path goo-goo-kart --script res://tests/essai_fantomes_visuels.gd
godot --headless --path goo-goo-kart --script res://tests/essai_etiquettes_fantomes.gd
xvfb-run -a godot --path goo-goo-kart --audio-driver Dummy --resolution 1920x1080 --fixed-fps 60 --script res://tests/capturer_livrees_medailles.gd -- /chemin/absolu/vers/captures
```

## Captures

| Capture | Contenu |
| --- | --- |
| [01-comparatif-carbo.png](01-comparatif-carbo.png) | Les trois finitions, même lumière et transparence réelle 0,22 |
| [02-or-carbo.png](02-or-carbo.png) | Référence or |
| [02-argent-carbo.png](02-argent-carbo.png) | Argent, gros plan en piste |
| [02-bronze-carbo.png](02-bronze-carbo.png) | Bronze, gros plan en piste |
| [03-poursuite-carbo.png](03-poursuite-carbo.png) | Arrière des deux nouvelles livrées |
| [04-argent-tous-pilotes.png](04-argent-tous-pilotes.png) | Les huit modèles en argent |
| [04-bronze-tous-pilotes.png](04-bronze-tous-pilotes.png) | Les huit modèles en bronze |
| [05-course-reelle-carbo.png](05-course-reelle-carbo.png) | Après une accélération réelle avec la physique standard |
| [06-depart-commun-joueur-degage.png](06-depart-commun-joueur-degage.png) | Trois fantômes exactement superposés au joueur, caméra et kart dégagés, trois noms complets |
| [07-trois-fantomes-vue-joueur.png](07-trois-fantomes-vue-joueur.png) | Les trois fantômes après éloignement, vue du joueur |

![Trois livrées sur Carbo](01-comparatif-carbo.png)

![Départ commun et noms complets](06-depart-commun-joueur-degage.png)

## Validation dans Chromium sur un véritable export Web local

La version commune du projet a été copiée, cache compris, dans `/tmp/ggk-livrees-web-m4oz91_8/project`. Seule cette copie a reçu un autre `run/main_scene` et un preset incluant les tests. La scène de test conserve la coquille HTML du jeu, ses interfaces JavaScript, la vraie fabrique `Partie._creer_kart`, les matériaux et la caméra de poursuite. L'export est un vrai paquet Godot Web (`index.pck`, 27 Mo), exécuté par le moteur WebAssembly (`index.wasm`, 37 Mo), sans threads. Leurs SHA-256 sont conservés dans [verification-isolation.json](web/verification-isolation.json).

Le serveur HTTP était lié uniquement à `127.0.0.1:35641`, avec une politique `connect-src 'self' blob: data:` bloquant toute connexion distante. Toutes les requêtes capturées sont locales, sans erreur HTTP. Aucun service de production n'a été contacté. Les **277 fichiers `.import` du projet partagé sont inchangés** pendant cette validation ; les **65 fichiers de `karts/` de l'export sont identiques** à ceux du projet partagé, selon leurs SHA-256.

Navigateur : **Chromium 156.0.8078.129**, intégré à Orca via Electron 45.6.1 sous Linux. Le contexte réellement ouvert est **`WebGL 2.0 (OpenGL ES 3.0 Chromium)`**, avec `crossOriginIsolated == true` et `gl.getError() == 0`. Les mesures, la version du navigateur et les états de chaque vue sont enregistrés dans [resultats.json](web/resultats.json).

Les **six vues passent**, avec **aucune erreur de console ni de compilation shader** dans le lancement final. Les noms complets `Bot or · Fantôme`, `Bot argent · Fantôme` et `Bot bronze · Fantôme`, leurs couleurs et leurs trois hauteurs sont contrôlés à chaque vue. Le joueur conserve un alpha de 1. Les captures ont également été inspectées visuellement à leur résolution de 1920 × 1080.

| Vue Web | Résultat et capture |
| --- | --- |
| Comparatif des trois livrées | Alpha 0,78 pour les trois, dessins et noms distincts : [01-comparatif.png](web/01-comparatif.png) |
| Gros plan argent | Métal froid brossé, doubles bandes et rang II lisibles : [02-argent.png](web/02-argent.png) |
| Gros plan bronze | Cuivre, bande sombre, patine et rang III lisibles : [03-bronze.png](web/03-bronze.png) |
| Trois fantômes exactement superposés au joueur | Alpha 0,045 pour les trois ; le joueur reste visible et opaque, noms complets séparés : [04-superposition.png](web/04-superposition.png) |
| Éloignement après superposition | Retour des trois alphas à 0,78 ; aucun masquage durable : [05-distance.png](web/05-distance.png) |
| Trois fantômes entre la caméra et le joueur | Alpha 0,045 pour les trois ; vue du joueur dégagée : [06-axe_camera.png](web/06-axe_camera.png) |

L'inspection WebGL a révélé un défaut réel à proximité immédiate de la caméra : les corps des fantômes s'atténuaient correctement, mais leurs étiquettes devenaient très grandes et couvraient la piste. `etiquette.gd` réduit maintenant la taille des seules étiquettes fantômes en dessous de 5 m et leur alpha entre 4,5 et 2,4 m (minimum 0,12). Le départ commun reste à pleine lisibilité et l'éloignement rétablit la taille et l'opacité normales. La couleur et le nom complet restent conservés. Comparer [avant correction](web/06-axe_camera-avant-correction.png) et [après correction](web/06-axe_camera.png). Les six vues ont été rejouées sur un nouvel export après cette correction.

Le premier essai du banc utilisait aussi la page HTML standard de Godot et signalait l'absence de l'interface `ggkVisee` ; le banc final utilise la coquille du jeu et ces erreurs ont disparu.

Preuves : [console Chromium](web/console.json), [requêtes réseau](web/reseau.json), [journal de validation](web/validation.log), [journal d'export](web/export.log), [vérification de l'isolation et des empreintes](web/verification-isolation.json). Cette seconde validation ajoute les deux fichiers de scène Web, le pilote de validation Python, le test des étiquettes, les captures et ce complément de rapport ; le seul fichier produit modifié est `karts/etiquette.gd` pour corriger l'encombrement près de la caméra. Les deux tests précédents ont été relancés avec succès après ce correctif.

Pour relancer l'export temporaire conservé :

```bash
godot --headless --path /tmp/ggk-livrees-web-m4oz91_8/project --export-debug Web /tmp/ggk-livrees-web-m4oz91_8/public/index.html
python3 /tmp/ggk-livrees-web-m4oz91_8/serve.py
```

Le serveur de validation et l'onglet créé pour ce banc ont été fermés après les captures ; la copie temporaire et l'export restent disponibles. Le serveur affiche un nouveau port local au redémarrage. Après ouverture de `http://127.0.0.1:PORT/index.html` dans un onglet Chromium Orca réglé sur 1920 × 1080 :

```bash
python3 goo-goo-kart/tests/valider_livrees_chromium.py --page ID_ONGLET --captures /chemin/vers/captures-web
```

Le banc expose aussi `window.ggkVue("comparatif")`, `"argent"`, `"bronze"`, `"superposition"`, `"distance"` et `"axe_camera"` pour une inspection manuelle locale.

![Comparatif WebGL dans Chromium](web/01-comparatif.png)

![Superposition WebGL avec joueur dégagé](web/04-superposition.png)
