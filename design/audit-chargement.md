# Pourquoi GooGooKart charge vite chez certains et lentement chez d’autres

Quand le navigateur a déjà le pack de cette version, il évite **59,46 Mo** de transfert. À 20 Mbit/s simulés, le même Chromium Linux avec la même carte graphique affiche le menu en **29,2 s à froid et 2,4 s à chaud**. Dès qu’une mise en ligne change l’empreinte du pack, les visiteurs doivent le reprendre en entier. Si le moteur ne change pas, ses 6,90 Mo peuvent rester en cache. **Sur Firefox testé, le fichier dépasse la limite de taille du cache disque et repart même à la deuxième visite.** Le prototype allégé rétablit sa mise en cache.

Le poste compte encore une fois les fichiers reçus. Sur ce Linux, à 100 Mbit/s simulés et avec les fichiers en cache, le menu arrive en **2,6 s sur la Radeon** et monte **jusqu’à 7,8 s dans un essai en rendu logiciel**. À cache chaud, le ralentissement CPU ×6 donne aussi **11,4 s** avec la Radeon. Après le menu, la préparation des scènes et des shaders peut à nouveau prendre plusieurs secondes. La première bataille au Palais prend **4,8 s en matériel et 14,7 s en logiciel** lors des essais locaux. Le Pi et le tunnel peuvent ajouter du délai, surtout à plusieurs après une mise en ligne. Les téléchargements publics observés sont cependant rapides et le test local reproduit un gros écart sans eux. Windows/Direct3D reste à mesurer.

**À faire en premier** : rendre les binaires à empreinte éligibles au cache Cloudflare, sortir les trajectoires du téléchargement obligatoire, puis traiter le gel du préchauffage des effets, avec des relevés joueurs pour vérifier le gain selon le navigateur.

## Chronométrage par étape

Audit du 17 décembre 2026, révision `b8e83fa`. Linux, Ryzen 7 5800X3D, Radeon RX 6750 XT, Chromium 160, 1 280 × 720, audio coupé. Export Godot 4.7.2 Web mono-thread du worktree, servi sur la boucle locale avec Brotli et les mêmes règles de cache navigateur que le site. Le pack local fait environ 59,4 Mo transférés, contre 59,46 Mo en ligne, et le moteur a la même empreinte. Un profil Chromium neuf par scénario, puis une nouvelle page du même profil sans vider le cache. Une paire par scénario. Le réseau limité et le ralentissement CPU sont des **simulations**. Le rendu logiciel est réel sur ce poste.

### Ouverture du site jusqu’au menu

Temps en secondes depuis l’ouverture, repérés à la fin de chaque étape. « Révélé » correspond au signal envoyé à la page d’accueil, suivi d’un fondu HTML de 0,25 s. Le banc observe aussi les gels de plus de 50 ms après ce signal. 30 ms de latence ajoutée dans les lignes à débit limité. Un débit nul dans le banc signifie débit local non limité.

| Scénario Chromium | Wasm reçu | Pack reçu | Début scène Godot | Menu dessiné | Menu révélé |
|---|---:|---:|---:|---:|---:|
| Radeon, 100 Mbit/s, froid | 1,35 | 7,15 | 7,85 | 8,76 | 8,89 |
| Radeon, 100 Mbit/s, chaud | 0,25 | 0,54 | 1,18 | 2,43 | 2,57 |
| Radeon, 20 Mbit/s, froid | 5,67 | 27,38 | 28,12 | 29,06 | 29,20 |
| Radeon, 20 Mbit/s, chaud | 0,29 | 0,55 | 1,20 | 2,24 | 2,38 |
| Radeon, 5 Mbit/s, froid | 22,23 | 106,47 | 107,14 | 108,07 | 108,20 |
| Radeon, 5 Mbit/s, chaud | 0,27 | 0,51 | 1,09 | 1,98 | 2,13 |
| Radeon, CPU ×4, froid | 1,03 | 1,49 | 3,90 | 7,52 | 7,68 |
| Radeon, CPU ×4, chaud | 1,52 | 1,45 | 3,82 | 7,26 | 7,42 |
| Radeon, CPU ×6, froid | 1,27 | 2,22 | 5,71 | 10,93 | 11,09 |
| Radeon, CPU ×6, chaud | 1,67 | 1,51 | 5,35 | 11,28 | 11,45 |
| Rendu logiciel forcé, débit local, froid | 0,70 | 1,15 | 2,37 | 4,00 | 8,40 |
| Rendu logiciel forcé, débit local, chaud | 0,38 | 0,66 | 1,26 | 2,19 | 2,66 |
| Rendu logiciel, 100 Mbit/s, froid | 1,61 | 9,90 | 11,05 | 12,69 | 17,80 |
| Rendu logiciel, 100 Mbit/s, chaud | 0,40 | 0,83 | 1,75 | 2,84 | 7,84 |

Les temps « reçu » à chaud incluent les lectures et la préparation du corps en cache. À 100 et 20 Mbit/s, le navigateur reprend environ 66,4 Mo au premier passage et environ 0,4 Ko seulement avant le menu au second. L’état chaud couvre aussi les caches du navigateur pour le code et les programmes graphiques. Cette comparaison ne permet pas de mesurer l’effet individuel de chacun.

À 5 Mbit/s, **106,47 s des 108,21 s** sont déjà écoulées quand le pack arrive. Avec débit local et CPU ×4 ou ×6, le dernier gel observé dans les cinq secondes après révélation survient à **9,2–9,7 s** ou **13,6–14,2 s** depuis l’ouverture. En logiciel forcé, il survient à 12,9 s à froid et à 2,9 s à chaud. Ce repère se fonde sur les intervalles entre images, sans mesurer la réaction à un clic.

### Menu jusqu’au salon ou à la bataille

Serveurs Godot dédiés sur le poste, trois bots par arène. L’essai déclenche la même fonction de connexion que le menu avec un salon déjà connu. Les temps commencent à « rejoindre », après la sélection du pilote. Le temps de réponse HTTP de la liste des salons et le lancement du processus sont relevés à part. La première bataille après l’ouverture et les batailles suivantes dans la même page réutilisent des ressources différentes.

| Cache et ordre des visites | Arène | Serveur lancé | Préparation avant socket | Authentifié | Kart reçu | Bataille visible | Programmes liés |
|---|---|---:|---:|---:|---:|---:|---:|
| Même page, après l’ouverture | Palais | 1,50 | 4,46 | 4,51 | 4,68 | 4,83 | 234 |
| Même page, après l’ouverture | Docks | 1,44 | 1,56 | 1,62 | 1,77 | 1,92 | 61 |
| Même page, après l’ouverture | Mine | 1,30 | 2,54 | 2,60 | 2,74 | 2,84 | 97 |
| Nouvelle page, pack en cache | Palais | 1,50 | 4,53 | 4,58 | 4,78 | 4,96 | 234 |
| Nouvelle page, pack en cache | Docks | 1,44 | 3,82 | 3,88 | 4,05 | 4,23 | 231 |
| Nouvelle page, pack en cache | Mine | 1,30 | 4,14 | 4,19 | 4,37 | 4,48 | 267 |

« Serveur lancé » mesure du lancement de Godot jusqu’à l’écoute WebSocket, hors du parcours de connexion. Sur les autres colonnes, l’horloge part de « rejoindre ». Une nouvelle page avec le pack déjà en cache prend encore **4,23 à 4,96 s** jusqu’à la bataille. Une fois la partie visible, les trois premières secondes sans action de jeu n’ont présenté aucun intervalle entre images supérieur à 50 ms après les six entrées. En SwiftShader forcé, le Palais passe à **14,68 s** à la première ouverture et **11,06 s** avec le pack déjà en cache dans une nouvelle page. Les appels WebGL suivis pendant la première entrée représentent 9,48 s. L’entrée solo directe (`?solo=1`, Palais, profil neuf) affiche une partie jouable à **6,78 s** depuis l’ouverture, dont **4,78 s** depuis le début de la scène de menu. Retour au menu en **0,46 à 0,52 s** dans le parcours qui enchaîne les trois arènes.

### Création d’un contre-la-montre jusqu’au départ

Vrai `POST /api/salons` sur l’annuaire local et vrai processus dédié pour chaque piste, invité, 300 cc, quatre fantômes, zéro seconde de balade. Le banc appelle la fonction du bouton de création et observe le décompte puis son expiration. Un profil partagé, une page par circuit, première visite froide sur La Voie Lardon. Les temps du tableau partent de la demande de création. « Godot prêt » est le temps depuis le lancement du processus jusqu’au premier statut prêt.

| Circuit | POST 201 | Godot prêt | Prêt vu par le menu | Socket et authentification | Kart reçu | Tableau de départ dessiné | Départ |
|---|---:|---:|---:|---:|---:|---:|---:|
| La Voie Lardon | 0,04 | 1,64 | 1,88 | 3,00 | 8,23 | 9,04 | 11,26 |
| Maison de Hmigo | 0,04 | 1,78 | 1,88 | 3,13 | 7,43 | 7,92 | 10,45 |
| Le Grand Tirage | 0,03 | 1,37 | 1,89 | 2,82 | 6,77 | 7,49 | 9,82 |

Le `201` confirme la création avant que Godot soit prêt. Le menu relève le statut à intervalles de 0,5 s, en pratique environ 0,6 s sur ces essais. Le décompte côté serveur dure 3 s. Selon la piste, sa première phase est déjà en cours quand le client finit les dernières images et révèle la course. Le départ désigne le passage à « en cours » reçu par le client. Le test s’arrête à ce repère.

## Ce qui explique les écarts

### Le débit et les deux caches

Deux GET successifs par binaire public, en Brotli et sans simultanéité. Le site répond `200`, `Cache-Control: public, max-age=31536000, immutable`, `Vary: Accept-Encoding` et **`CF-Cache-Status: DYNAMIC`** à chaque fois pour le pack et le Wasm, sans `Age`. Le pack prend 1,08 à 1,09 s (premier octet à 50–58 ms), le Wasm 0,15 à 0,17 s. Le débit du corps du pack atteint environ **460 Mbit/s sur ces deux trajets**. Trois lectures de l’annuaire public renvoient 524 octets en 67–70 ms. Les résultats décrivent un point de mesure et un instant.

Cloudflare classe ces URL comme inéligibles avant sa recherche en cache. Les extensions `.pck` et `.wasm` ne figurent pas dans sa liste par défaut. Les tailles observées sont sous la limite de 512 Mo des offres Free, Pro et Business, même en comptant la version brute de 67,94 Mo. Une règle ciblée peut rendre ces objets éligibles. L’observation publique ne donne pas accès aux règles effectivement configurées. [Comportement du cache Cloudflare](https://developers.cloudflare.com/cache/concepts/default-cache-behavior/), [signification de DYNAMIC](https://developers.cloudflare.com/cache/concepts/cache-responses/).

Avec 66,36 Mo de pack et de moteur, les planchers de transfert sont **5,31 / 26,55 / 106,18 s** à 100 / 20 / 5 Mbit/s. Une mise à jour qui renouvelle seulement le pack impose encore **4,76 / 23,78 / 95,14 s**. Ces calculs excluent les échanges HTTP et le travail du navigateur.

**Hypothèse de partage** : si l’envoi de la maison plafonnait à 20 Mbit/s au total, deux téléchargements égaux recevraient chacun environ 10 Mbit/s. Le pack seul passerait alors d’environ 24 à 48 s par joueur. Le débit réellement disponible en soirée, la charge du Pi, le tunnel et l’effet des arrivées simultanées restent inconnus. Un `HIT` Cloudflare retirerait ce trajet pour l’objet déjà en cache au point de présence, tout en laissant au joueur ses propres limites de débit et de latence.

### Firefox peut retélécharger le pack à chaque visite

Firefox 162 a reçu deux fois **59,42 Mo** pour le même pack immuable (Brotli). La deuxième page du même profil a reçu **0 octet** pour le Wasm. Firefox applique par défaut un plafond de **50 Mio par entrée** du cache disque, avec aussi une limite liée à la capacité totale. Deux contrôles locaux sans limitation de débit confirment l’effet de la taille. [Réglage par défaut de Firefox](https://raw.githubusercontent.com/mozilla/gecko-dev/master/modules/libpref/init/StaticPrefList.yaml), [calcul du plafond](https://searchfox.org/firefox-main/source/netwerk/cache2/CacheObserver.cpp).

| Firefox 162 Linux, même scénario | Pack transféré à froid | Pack transféré à chaud | Menu froid / chaud |
|---|---:|---:|---:|
| Pack actuel, réglages par défaut | 59,42 Mo | 59,42 Mo | 2,50 / 2,15 s |
| Même pack, plafond relevé à 128 Mio dans un profil de test | 59,42 Mo | 0 octet | 2,52 / 2,54 s |
| Prototype sans les trajectoires, réglages par défaut | 43,20 Mo | 0 octet | 2,47 / 2,32 s |

Le test montre le changement de cache, même si les écarts de temps restent faibles sur la boucle locale. À débit de joueur, éviter le pack actuel lors d’une revisite représente déjà **23,8 s à 20 Mbit/s** ou **95,1 s à 5 Mbit/s** de transfert. L’allègement bénéficie donc aussi aux visites suivantes sur Firefox. Les chiffres dépendent de la politique de cache du navigateur et des réglages du profil.

### Travail du navigateur

- **Wasm et décompression.** Godot lance `instantiateStreaming` et le téléchargement du pack en parallèle. Sur Radeon à 100 Mbit/s, le Wasm finit de s’instancier à 1,39 s, environ 40 ms après ses derniers octets. À 20 Mbit/s, il finit à 5,71 s, bien avant le pack à 27,38 s. Cela confirme le recouvrement, sans isoler le coût total de compilation. À chaud, l’instanciation prend environ 0,24–0,26 s sur ces deux essais. Le cache HTTP conserve les octets et Chromium peut aussi conserver du code compilé. Le jeu prépare ensuite le système de fichiers en mémoire, initialise Godot et charge les scènes. Une décompression Brotli hors navigateur sur le même poste prend 205–207 ms pour le pack et 96–118 ms pour le Wasm. Ces mesures n’incluent ni le réseau ni les allocations du jeu. [Cache et compilation du Wasm dans V8](https://v8.dev/docs/wasm-compilation-pipeline).
- **Graphismes.** L’export public contient 34 fichiers `.gdshader` et un `.gdshaderinc`. Le banc observe **23 appels à `linkProgram` jusqu’au menu**, dont 20 avant le marqueur moteur, puis **280 à 294** sur les trois premières entrées en contre-la-montre. Un fichier peut donner plusieurs variantes et un lien peut réutiliser du code déjà compilé. Dans les courses testées, les appels WebGL chronométrés de compilation et de consultation des résultats représentent **2,9 à 4,0 s**, avec de possibles attentes du pilote. `prechauffage.gd` dessine les matériaux de la carte, chaque pilote, les effets et des variantes d’éclairage pour éviter des gels après le départ. La compilation peut être reportée jusqu’au premier dessin. Un préchauffage supprimé doit être évalué jusqu’aux premières secondes jouables.
- **Écart logiciel, pilotes et navigateurs.** Le banc a relevé le moteur WebGL effectif. La paire logicielle à 100 Mbit/s est une bascule automatique vers SwiftShader malgré ANGLE demandé en OpenGL en mode sans fenêtre. La référence matérielle utilise ANGLE/Vulkan. En SwiftShader forcé sans limite de débit, le menu passe de 8,4 s à froid à 2,7 s à chaud. Les deux modes logiciels montrent que la préparation peut varier fortement entre visites. Un essai avec fenêtre a identifié OpenGL sur la Radeon. Sur Windows, ANGLE peut traduire vers Direct3D et les compilations dépendent du pilote et des caches. Cette différence est plausible, sans chiffre Windows dans cet audit. Firefox et Safari ont leurs propres moteurs Wasm et voies graphiques. Safari réel reste à mesurer et la tentative de lancer WebKit sous Linux a échoué sur une bibliothèque système manquante. Les ralentissements Chromium affectent le fil principal et ne simulent ni un autre GPU, ni un ordinateur à court de mémoire. [Moteurs graphiques pris en charge par ANGLE](https://chromium.googlesource.com/angle/angle.git/+/main).
- **Textures et mémoire.** Le Wasm fait 39,51 Mo décompressés et le pack 67,94 Mo. La mémoire linéaire du Wasm est de 32 Mio à l’instanciation dans les mesures instrumentées. Ces tailles ne donnent pas la RAM de pointe. Les données en mémoire virtuelle, scènes instanciées et textures GPU s’ajoutent, selon le navigateur et la machine. Le menu charge notamment **48 images** de la route et du kart en une seule passe synchrone. La construction du menu, de `menu_debut` à `menu_construit`, prend 0,38–0,53 s sur les références Radeon à 100 et 20 Mbit/s. Les ~0,1 s mesurées dans les appels WebGL du menu ne couvrent pas les décodages, la simulation, les tâches asynchrones ni la présentation des images.

### Pourquoi « Préparation des effets… 70 % » fige l’écran

Le relevé transmis sur la version `8a715e4` signale environ 16 s de chargement après le choix du kart sur un poste chargé, avec le palier 70 % affiché au Palais et sur La Voie Lardon en Course et Speedrun. Les mesures suivantes utilisent l’export local instrumenté de `b8e83fa`, Chromium/Radeon à 1 152 × 648, débit local. Le code de préchauffage des effets est identique entre les deux révisions. La révision `8a715e4` ajoute en Speedrun une attente du premier état jouable **après** la dernière passe de rendu. Cette attente peut allonger l’affichage du dernier palier et doit avoir son propre repère. Le relevé à 16 s reste une observation externe à l’essai local.

`prechauffage.gd` ouvre un petit viewport de 128 × 96. Le palier 40 prépare les matériaux du décor. Le 55 instancie tous les pilotes et les piétons. Le 70 instancie **35 formes, cinq effets d’écran, les images de mèmes, le brouillage**, puis l’aspiration, le HUD, le cube, l’éclat, la visée et la balise du Vénérarbre. Trois images sont soumises avant une éventuelle passe supplémentaire d’éclairage. Les formes sont toutes préparées même en Speedrun, où les activations de pouvoirs et les tirages d’armes sont désactivés.

| Parcours dans le même onglet | Décor 40 % | Pilotes 55 % | Effets 70 % | Création des effets | Première image des effets | Appels GL suivis / programmes liés |
|---|---:|---:|---:|---:|---:|---:|
| Palais, bataille, 1er passage | 0,75 | 1,63 | 1,34 | 0,14 | 1,16 | 0,92 s / 79 |
| Palais, bataille, 2e passage | 0,10 | 0,04 | 0,19 | 0,08 | 0,09 | 0,04 s / 10 |
| Voie Lardon, Course, 1er passage | 0,47 | 1,31 | 1,51 | 0,10 | 1,36 | 1,08 s / 114 |
| Voie Lardon, Course, 2e passage | 0,08 | 0,04 | 0,23 | 0,10 | 0,11 | 0,04 s / 16 |
| Voie Lardon, Speedrun, 1er passage | 0,47 | 1,53 | 1,89 | 0,14 | 1,68 | 1,32 s / 114 |
| Voie Lardon, Speedrun, 2e passage | 0,09 | 0,03 | 0,25 | 0,10 | 0,12 | 0,07 s / 16 |
| Palais, bataille, CPU ×4, 1er passage | 1,17 | 2,60 | 2,14 | 0,35 | 1,70 | 0,90 s / 79 |
| Palais, bataille, CPU ×4, 2e passage | 0,17 | 0,13 | 0,56 | 0,26 | 0,25 | 0,04 s / 10 |

Les durées de création et de première image sont incluses dans le palier 70. Après le menu, chaque test fait deux entrées sur la même carte et dans la même page, avec retour au menu entre les entrées. La Course standard mesure l’entrée dans le salon, le Speedrun la création du salon puis le départ. Les appels GL suivis comprennent les compilations, les liaisons et les consultations d’état qui bloquent sur leur résultat. Au premier Palais, la création synchrone dure environ 0,14 s et le premier dessin **1,16 s**. Les 79 liaisons arrivent sur cette image. La Voie Lardon lie 114 programmes sur le premier dessin, avec 1,08 s dans les appels suivis en Course et 1,32 s en Speedrun. Une capture retardée est donc cohérente avec l’attente du fil principal sur ce dessin. À CPU ×4, le Palais reste 2,14 s au palier 70, sur 9,88 s au total depuis « rejoindre ».

Dans le même onglet et sur la même carte, le jeu reconstruit encore son viewport et ses effets à chaque nouvelle partie. Le moteur réemploie toutefois la majorité des programmes. Sur la deuxième bataille au Palais, les 10 liaisons du palier 70 portent toutes sur des paires de sources déjà vues, avec 40 ms dans les appels suivis. En Speedrun sur La Voie Lardon, les 16 liaisons restantes réemploient aussi des sources déjà vues, avec 65 ms dans ces appels. Une liaison avec les mêmes sources peut profiter des caches du moteur et du pilote. Un nouveau chargement de page, même avec pack et Wasm en cache, perd les objets WebGL de l’onglet précédent.

**Prototype jetable, premiers passages au Palais.** Répartir les formes par lots de six, avec un dessin intermédiaire entre les lots, ramène la plus longue interruption observée au palier 70 de **1 083 ms à 400 ms (−63 %)**. Le palier reste proche de **1,2–1,3 s**, avec **79 liaisons** dans les deux essais et aucun intervalle supérieur à 50 ms pendant les trois secondes d’observation après révélation. Le bénéfice mesuré est un gel plus court pendant le chargement. Cet essai laisse les effets en préchauffage et n’éprouve pas une activation réelle de chacun en jeu.

Pour gagner du temps total, préparer une seule fois par contexte WebGL les variantes communes validées, pendant les pauses du menu ou pendant la connexion, puis terminer les variantes propres aux matériaux et lumières avant la première image jouable. Adapter le préchauffage au mode en excluant les armes impossibles en Speedrun seulement après vérification des effets passifs et du HUD. Conserver un nouveau préchauffage si le contexte, la qualité ou les variantes de lumière changent. Le budget à déplacer ou éviter au premier passage est de l’ordre de **1–2 s** sur les scènes mesurées, selon le temps passé dans le menu. Contrôler après démarrage le pire intervalle d’image au premier usage de chaque pouvoir, bonus et effet de piste. Le lotissement se teste séparément du retrait de variantes.

### Attentes du jeu

| Portion | Ce que montre le code ou la mesure |
|---|---|
| Révélation du menu | Après le premier dessin, le jeu exige 10 images de suite espacées de moins de 50 ms, avec un plafond de 5 s vérifié entre images. L’écart mesuré est de 0,13–0,14 s sur Radeon à 100/20 Mbit/s, contre environ 5 s en logiciel. |
| Préchargement des vignettes | Après 1,5 s, `_precharger` charge un portrait ou une vignette par image. Cette tâche peut donc tomber avant la révélation sur une machine lente. À 100 Mbit/s en logiciel, elle dure environ 2,24 s à froid et s’effectue pendant l’attente de révélation. Sur Radeon à 100 Mbit/s, elle commence environ 1,25 s après la révélation. |
| Musiques | Le préchargement commence 2 s après le menu, en arrière-plan et une musique à la fois. Les appels avant la socket lancent le téléchargement ou le décodage sans attendre le réseau. Une musique en cache peut être décodée sur place. Une première connexion rapide à débit faible peut partager le débit avec ces requêtes. |
| Entrée en partie | `_etape` cède deux images par étape, ce qui coûte environ 33 ms par étape à 60 images/s et davantage si les images sont lentes. Un fondu audio de 1 s commence au départ du menu et peut encore bloquer la révélation s’il reste du temps. Le jeu attend aussi deux pas de physique, le premier état des karts présents (plafond de 1 s) et trois images de préparation du HUD. |
| Création et connexion | Le lobby lance un Godot par salon. Pour une bataille connue, le préchauffage se fait avant la socket. Pour une course, le serveur envoie la piste lors de l’inscription, puis le client la charge et la préchauffe. Sur un serveur officiel, la restauration du compte ou le ticket peuvent retarder l’inscription après l’authentification de version. Le délai HTTP par requête de compte est de 8 s. Ces étapes de compte sont hors de l’essai invité local. |
| Départ de course | Le décompte de 3 s fait partie du départ. Le contre-la-montre privé a une durée de balade de 0 s. Il est donc possible de gagner sur le chargement tout en gardant le décompte. |

Les anciens essais du 11 décembre relevaient 0,65–0,69 s pour le démarrage d’un salon de bataille sur le Pi. Ils portaient sur une autre version et une autre arène. Ils ne mesurent pas la préparation d’un contre-la-montre avec quatre fantômes aujourd’hui. [Mesures précédentes](../captures/perf/chargement.md).

## Contenu du pack public

67,94 Mo décompressés, **1 566 entrées**, avec vérification de leur empreinte individuelle. Les tailles par dossier et type sont des tailles dans le PCK avant Brotli. Les fichiers importés sont rattachés au chemin source lorsque leur table de remappage le permet.

| Dossier ou famille | Taille brute | Accès au démarrage |
|---|---:|---|
| `bots/` | 20,17 Mo | Scripts et données distincts. Les 17,89 Mo de `bots/trajectoires/` servent aux fantômes hors affichage du menu. |
| `ui/refonte/` | 17,52 Mo | `depart/` fait environ 10,8 Mo, dont 7,83 Mo pour le décor et les 48 images de route, chargés par l’accueil. Les sélections, l’interface de jeu et le profil ont aussi leurs ressources dans ce dossier. |
| `assets/arenes/` | 6,77 Mo | Géométrie et textures des arènes chargées à l’entrée. Mine 1,77 Mo, Docks 1,45 Mo, Casino 1,37 Mo. |
| `modes/course/` | 5,73 Mo | Circuits et code de course. Alpinus 1,96 Mo, Hmigo 1,67 Mo et Voie Lardon 1,09 Mo. |
| `assets/pilotes/` | 5,55 Mo | Modèles utilisés en jeu. Le menu affiche des images et charge aussi 3,57 Mo de ressources de pilotes par ses dépendances, d’après la trace locale. |
| `assets/decors/` | 2,25 Mo | Presque entièrement le modèle de l’arbre du Vénérarbre, utilisé en jeu. |
| `sons/` et `ui/musique/` | 3,14 Mo | Bruitages et musique d’accueil (1,02 Mo). Les musiques de partie sont hors pack. |
| `ui/vitrine/` | 2,12 Mo | Surtout des vignettes et portraits, préchargés après construction du menu. |

Les principaux formats sont les textures Godot `.ctex` (23,70 Mo), les ressources binaires `.res` (20,88 Mo), les scènes compilées ou importées `.scn` (17,11 Mo), l’audio Vorbis (3,12 Mo), les scripts compilés `.gdc` (1,07 Mo), les polices (0,89 Mo) et le JSON (0,83 Mo).

Les plus gros fichiers individuels sont `arbre_meme.glb` importé (2,25 Mo), `alpinus/club.glb` (1,95 Mo), deux images identiques `fond-base.webp` (1,93 Mo chacune), `hmigo/maison.glb` (1,67 Mo), `route/decor.webp` (1,54 Mo), `mine/cuvette.glb` (1,21 Mo), `personnel/commandes.webp` (1,04 Mo) et `accueil.ogg` (1,02 Mo).

- **Doublons confirmés** : 26 groupes d’entrées identiques, 3,68 Mo bruts excédentaires. Le plus gros est le fond commun à `depart` et `en_jeu`. Plusieurs portraits, images de sélection et icônes de médailles sont aussi identiques. Dans une expérience de suppression brute et recompression, le pack augmente de 0,04 Mo. Brotli absorbe déjà une partie des répétitions et modifier les positions des fichiers change ses résultats. La mesure ne chiffre pas un gain de réutilisation des textures en mémoire.
- **Développement embarqué** : `bots/tas/pont_depart/mesures.json` fait 472 Ko, `bots/mesures_medailles/` environ 290 Ko. Le niveau `piste_test` est également présent. Ces dossiers JSON et cette scène d’essai n’ont pas de référence de jeu trouvée. Des scripts d’essai sont encore référencés sous conditions, par exemple `pilote_essai.gd`. Les dossiers `tests/` et `sons/enregistrements/` sont exclus. Le modèle du Vénérarbre est une ressource de jeu, même s’il est absent du pack Linux serveur.
- **Avant le menu** : Godot exige les 67,94 Mo du fichier pack entier avant de lancer sa scène principale. La construction du menu accède au thème, aux polices, aux ressources des autoloads, à la musique d’accueil, au logo, à l’image du pilote sélectionné et au décor animé. Les portraits et vignettes suivants sont lus après le délai de préchargement. Le transfert impose aussi les circuits, les gros modèles d’arènes et les trajectoires avant tout clic. Avec `--verbose`, 233 entrées PCK sont identifiables dans les chargements jusqu’au menu révélé, pour **18,57 Mo bruts** sur les 67,92 Mo locaux, dont 10,95 Mo dans `ui/refonte/`. Les vignettes ajoutent 1,98 Mo ensuite dans cette trace. Les trajectoires, arènes et géométries de circuits n’apparaissent pas dans ces chargements. Le journal de ressources rend compte des entrées reconnues, avec des accès directs au pack qui peuvent lui échapper.

## Améliorations classées

Les prototypes ci-dessous retranchent des entrées au PCK public et recompressent au même niveau Brotli. Le contrôle reconstruit produit le PCK public à l’octet près. Les gains de temps réseau sont calculés à débit constant. Ils ne sont pas cumulables avec un gain CDN portant sur le même transfert.

| Priorité | Changement | Gain mesuré ou estimé | Effort et risque | Joueurs concernés |
|---|---|---|---|---|
| **1** | Rendre éligibles au cache Cloudflare uniquement le pack, le moteur et les autres fichiers statiques à empreinte. Vérifier deux GET successifs, `MISS` puis `HIT` et `Age`, puis l’ouverture web après mise en ligne. | **Mesure actuelle** : deux `DYNAMIC`. **Gain potentiel** : ~66 Mo de lecture à l’origine en moins par première visite complète servie en `HIT`, ~59 Mo si seul le pack change. Gain joueur variable selon l’origine et le débit. | 0,5 j, faible. Tester contenu, MIME, Brotli et une nouvelle empreinte. Limiter la règle aux URL statiques. | Nouveaux joueurs, retours après mise à jour et arrivées en groupe. |
| **2** | Mettre les trajectoires en pack distinct, conservé côté serveur et monté à la demande côté web pour les modes hors ligne ou les revues qui en ont besoin. Conserver les données de gameplay. | **Prototype de poids** : 59,46 → 43,24 Mo Brotli, soit **−16,22 Mo** et **1,30 / 6,49 / 25,96 s** de transfert à 100 / 20 / 5 Mbit/s. Le prototype local passe en cache dans Firefox, qui reprenait 59,42 Mo à chaque visite. Délai déplacé vers les seuls modes qui lisent ces ressources, à mutualiser et mettre en cache. | 1–3 j, moyen. Vérifier les revues locales, le solo, les fantômes en réseau et les erreurs de chargement. | Premières visites, mises à jour et revisites sur Firefox. |
| **3** | Fractionner le préchauffage des effets avant la première image jouable, puis préparer les variantes communes pendant le menu ou la connexion. Garder les variantes de la carte et du mode jusqu’à leur premier dessin. | **Mesuré** : interruption maximale au Palais de 1 083 à 400 ms, à durée totale équivalente. **Estimé** : 1–2 s de travail à éviter ou à recouvrir au premier passage. | 0,5–1 j pour les lots, 2–4 j pour la réutilisation et la sélection. Risque moyen sur la fluidité au premier effet joué. | Première bataille ou course dans l’onglet, surtout pilotes et GPU lents. |
| 4 | Afficher un diagnostic local facultatif `/?diagnostic=1` et recueillir des relevés volontaires, en particulier aux paliers du préchauffage. | **Diagnostic** : situe l’écart entre transfert, démarrage, préchauffage, dessin réel et attente du départ. | 1 j pour le menu, +0,5–1 j pour salon/course. Faible, option inactive par défaut. | Joueurs lents, dont Windows, Safari et configurations en logiciel. |
| 5 | Afficher les contrôles avec une seule image du kart puis charger les images suivantes par lots. Déclencher le préchargement des vignettes après révélation ou au premier écran utile. | **Budget observé** : 0,38–0,53 s de construction complète sur Radeon, 2,24 s de préchargement des vignettes dans un démarrage logiciel. Le rendu logiciel peut toujours buter sur le seuil des 50 ms. | 0,5–1,5 j, faible à moyen. Vérifier le premier clic et la fluidité de l’animation. | CPU et GPU lents, y compris avec cache chaud. |
| 6 | Raccourcir la notification « prêt » du contre-la-montre et lancer en parallèle les préparatifs locaux indépendants de l’authentification. | **Mesure** : statut réel prêt avant la détection du menu de l’ordre de 0,1–0,5 s. Préparation client avant la socket ~0,9–1,25 s, à mesurer pour trouver ce qui peut se recouvrir. | 1–2 j, moyen. Préserver l’annulation, les erreurs, et l’inscription. | Créateurs d’un contre-la-montre, particulièrement si l’annuaire répond lentement. |
| 7 | Filtrer les fichiers de mesures et les scènes de développement à l’export puis réutiliser les images réellement communes. | **Prototype** : le seul JSON du pont et le niveau d’essai en moins économisent 0,03 Mo Brotli. La déduplication brute des 26 groupes n’économise rien à ce niveau de compression. | 0,5–1 j, faible si les références sont testées. | Entretien du pack et RAM éventuelle, peu de secondes gagnées sur le réseau. |
| 8 | Évaluer un gabarit Wasm allégé et un binaire Linux arm64 dédié pour le Pi. | **Estimation précédente** : −2,2 à −2,6 Mo Brotli pour le moteur. Le gain d’un binaire serveur dépend de la part de lancement Godot dans le temps total et doit être mesuré sur le Pi. | 1–3 j, moyen. Valider physique, rendu et audio du gabarit. | Première visite web pour le moteur, créateurs de salons pour le serveur. |

### Diagnostic proposé aux joueurs

Ouvrir `/?diagnostic=1`, relever le menu, puis recharger normalement dans le même onglet et relever à nouveau. Pour un relevé à froid, utiliser une fenêtre privée fraîche. Le panneau peut rester disponible dans le menu puis après l’entrée en partie, avec un bouton « Copier les temps ». Les phases à exposer sont les octets transférés du Wasm et du pack, les fins de réception, l’instanciation Wasm, le moteur, le premier dessin et le menu révélé. Pour une course, ajouter la création, le statut prêt, la socket, la réception du kart et le départ. Séparer la construction des effets du premier dessin au palier 70, puis la dernière image et l’attente de phase Speedrun.

Utiliser les temps relatifs en millisecondes et les quantités d’octets, avec le nom du navigateur, son numéro majeur et une indication `matériel` / `logiciel` / `inconnu`. Éviter la chaîne complète du GPU et des identifiants. Le panneau enregistre et affiche tout dans l’onglet, sans envoi automatique, pseudo, adresse, compte, cookie ni identifiant persistant dans le résultat. Des volontaires Windows peuvent comparer un premier et un second lancement sur Chrome ou Edge, puis reproduire le même parcours sur Firefox. Les relevés aident à séparer les minutes de transfert des secondes de rendu à chaud.

## Reproduire les mesures

Avec Node 24, Playwright installé et un Chromium disponible, relancer le banc sur un export optimisé par `outils/optimiser_web.cjs`. Pointer `XDG_DATA_HOME` sur un dossier temporaire et conserver la même version du navigateur.

```sh
BANC_ANGLE=vulkan node outils/banc_chargement_web.cjs /chemin/export-web \
  --menu-seul 1 --debit 20 --latence 30 --sortie /tmp/ggk-menu-20.json
BANC_ANGLE=vulkan node outils/banc_chargement_web.cjs /chemin/export-web \
  --menu-seul 1 --cpu 6 --sortie /tmp/ggk-menu-cpu6.json
BANC_ANGLE=swiftshader node outils/banc_chargement_web.cjs /chemin/export-web \
  --menu-seul 1 --sortie /tmp/ggk-menu-logiciel.json
BANC_ANGLE=vulkan node outils/banc_chargement_web.cjs /chemin/export-web \
  --pck-serveur /chemin/goo.pck --sortie /tmp/ggk-batailles.json
```

Utiliser le champ `rendu` pour savoir si l’accélération graphique a réellement été utilisée. Les repères temporaires de partie ont servi aux essais de l’annuaire local, aux deux passages successifs et au prototype par lots. Le site public a uniquement servi aux lectures d’en-têtes, aux deux téléchargements complets du pack, aux deux téléchargements du moteur et aux trois consultations de l’annuaire.

## Fait

Comparaison locale sur la base `81d1242`, Godot 4.7.2, Chromium 160 avec ANGLE/Vulkan sur Radeon RX 6750 XT et Firefox 162 avec son cache disque par défaut. Les essais utilisent un profil neuf puis une seconde page du même profil, le son coupé et des serveurs sur la boucle locale.

1. **Trajectoires.** Cinq packs immuables, un par circuit. Le navigateur monte le pack quand il héberge une course avec les fantômes concernés ou une revue. Une revue humaine utilise sa propre trace et les références du circuit. Dans un salon réseau, le serveur choisit les références. Le montage précède la validation image par image de `81d1242`. Un pack indisponible déclenche un message avec nouvel essai. La fermeture annule la requête.
2. **Effets.** La préparation dessine quatre formes par image, puis prépare les effets d’écran, les accessoires et les particules. Le flash du drone est réactivé pour préserver sa préparation avec les variantes d’éclairage. Les formes sont toutes conservées en contre-la-montre. Au sein d’une partie, la carte déjà préparée reste réutilisée. Le prototype du plateau déplacé après l’affichage a gagné 0,18 s sur la révélation à froid, puis introduit une pause visible de 233 ms. Le plateau reste préparé avant la révélation.
3. **Cartes.** L’export détecte les scènes `<id>/<id>.tscn` des arènes et circuits. Il recense leurs dépendances Godot et les chemins littéraux chargés par les scripts. Les dépendances communes, les réglages et les vignettes restent accessibles dès le menu. Le Vénérarbre et le décor animé de l’accueil restent communs. La carte confirmée démarre pendant le choix du pilote et du kart. Pour une adresse directe, le salon attend le montage de la carte annoncée avant d’envoyer sa scène et son décor. Le préchargement commence après la file des musiques, une carte à la fois, quand le navigateur signale une période d’inactivité. Il respecte `saveData` et cède à une demande du joueur. Les salons actuels gardent une carte fixe.

Les fichiers de mesures du pont et des médailles sortent du Web. `piste_test.tscn` reste la piste de repli du mode course en ligne de commande. Les exports PC et serveur contiennent toujours les 60 trajectoires. Les douze du Grand Tirage restent soumises au contrôle de géométrie après le changement de ses murs.

### Transfert jusqu’au menu

| Navigateur | Octets des ressources à froid avant → après | Octets à chaud avant → après | Menu froid avant → après | Menu chaud avant → après |
|---|---:|---:|---:|---:|
| Chromium 160 | 67 597 271 → 39 021 659 | 212 → 212 | 2,48 → 2,37 s | 2,70 → 2,57 s |
| Firefox 162 | 67 610 273 → 39 033 024 | 60 628 842 → 0 | 2,43 → 2,36 s | 2,16 → 2,25 s |

Firefox compte **32 051 593 octets transférés** pour le nouveau PCK, en-têtes compris, et **36 637 052 octets décompressés**, contre 60 628 842 et 69 019 364 avant. Le PCK et le Wasm ont chacun un transfert nul à la seconde visite. La colonne Firefox utilise Resource Timing pour les ressources et omet le document HTML. Les trajectoires seules faisaient déjà passer le pack à 50 365 896 octets décompressés sur la base précédente `5ad7d8a`.

| Débit simulé et latence de 30 ms | Menu froid avant → après | Menu chaud avant → après | Première Voie Lardon en solo direct, profil neuf |
|---|---:|---:|---:|
| 20 Mbit/s | 32,16 → 20,89 s | 2,21 → 2,21 s | 35,16 → 22,39 s |
| 5 Mbit/s | 111,70 → 64,92 s | 4,13 → 2,37 s | 114,17 → 70,02 s |

La colonne solo mesure l’ouverture de la page jusqu’à la première image jouable sans passer par le menu. Ces paires utilisent l’export avant l’anticipation du téléchargement depuis le bouton de création d’un contre-la-montre. Ce bouton est extérieur aux trajets chronométrés.

### Préparation et premier usage

| Trajet Chromium | Chargement avant → après | Plus long intervalle durant le chargement | Plus long intervalle du palier effets |
|---|---:|---:|---:|
| Palais, salon local | 3,99 → 3,82 s | 1 167 → 1 167 ms | 1 000 → 243 ms |
| Circuit GooGoo, solo | 4,88 → 4,71 s | 2 350 → 2 050 ms | 1 133 → 233 ms |
| La Voie Lardon, solo | 4,50 → 4,42 s | 1 800 → 1 633 ms | 1 050 → 226 ms |

Le relevé du palier commence au changement de la barre vers 70 %. Le chargement inclut aussi le décor et les pilotes, où persistent les plus longs intervalles. Aucun nouveau lien WebGL n’apparaît durant les trois secondes après la révélation de ces parties.

Le banc de jeu a ensuite forcé deux salves de mine et de bouclier par partie. Sur huit secondes jouables, le plus long intervalle est resté à 16,8 ms sur les trois cartes. Liens WebGL relevés au Palais 0 → 0, à GooGoo 0 → 1 et à La Voie Lardon 5 → 6. Aucun de ces appels n’a dépassé 5 ms dans cet échantillon. La préparation garde les effets des autres armes et pouvoirs.

### Poids des cartes

| Carte | Décompressée, octets | Brotli, octets |
|---|---:|---:|
| Casino | 1 434 384 | 1 220 789 |
| Docks | 1 476 208 | 1 234 122 |
| Lac | 669 440 | 594 029 |
| Mine | 1 784 992 | 1 692 637 |
| Palais | 822 912 | 724 152 |
| Toits | 816 128 | 795 279 |
| Grand Tirage | 1 775 356 | 1 775 361 |
| Club Alpinus | 1 614 028 | 1 468 410 |
| Blocus 2 | 42 104 | 38 301 |
| Circuit GooGoo | 461 936 | 458 030 |
| Maison de Hmigo | 1 732 932 | 1 647 964 |
| La Voie Lardon | 1 107 828 | 1 030 767 |

Les douze noms de packs de carte sont identiques entre deux exports qui modifient seulement du code commun. Une référence à une ressource absente ajoutée au Palais fait échouer la construction. Le contre-la-montre local à 300 cc a chargé seulement La Voie Lardon côté navigateur et atteint le départ 7,60 s après la demande de connexion. Deux revues du record de Camille à Hmigo dans la même page ont utilisé une requête pour la carte et une pour ses trajectoires. Le solo avec fantômes a demandé seulement les références de sa piste. Un HTTP 404 sur les trajectoires a affiché le message puis l’option Réessayer a permis le départ. L’annulation pendant le téléchargement a ramené au menu. Les 24 essais Python du bot et les 20 essais de l’annuaire et des fantômes passent.

La construction locale à cache chaud a pris environ 15 s, contre 14 s avant. Le transfert vers le Pi reste à chronométrer. Le déploiement manuel et le bot publient les fichiers à empreinte avant les pages qui les référencent. Le manifeste contrôle les noms, les tailles des cartes et les empreintes des fichiers. Les règles nginx existantes servent les nouveaux `.pck` avec Brotli et un cache immuable. Le bot installé est compatible avec le même format d’artefact.

Construire l’export complet avec `bash outils/construire_jeu.sh /chemin/de/sortie`. Le banc accepte `--navigateur firefox --menu-seul 1` pour le cache, `--arenes palais --pistes googoo,voie_lardon` pour les intervalles en chargement et `--course-seule 1 --pistes voie_lardon --debit 5 --latence 30` pour la première course à débit limité.
