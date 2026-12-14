# GooGoo Times en Course

| Perso | Ulti actuel et recharge | Problème en Course | Variante proposée |
|---|---|---|---|
| GooGoo | Flaque de vomi · 24 s | Jet horizontal, direction inversée 3 s | Flaques sur la piste, ralentissement seul |
| Aléatoire | Tirage au sort · 30 s | Hérite des défauts du tirage | Garder le tirage, emprunter la version Course |
| Hmigo | Hmigooo · 30 s | Paralysie de 2,5 s en plein dépassement | Garder les bras, raccourcir la paralysie |
| Rémy Gerbe-bille | Rémy à tête chercheuse · 30 s | Conduite imposée pendant 6 s | Un seul ordre de lever le pied |
| Margeniol-Gardenwarfer II | Frappe aérienne · 30 s | Lanceur arrêté, visée verticale | Trois impacts annoncés en roulant |
| Vinaigre Balzamik | Les sbires · 30 s | Tortues horizontales sur piste inclinée | Garder le ralentissement Course, suivre le sol |
| Carbo-man | Ventre-glisse · 30 s | Double multiplicateur et paralysie au contact | Turbo standard court, contact allégé |
| DJ Alpinus | Onde de choc · 30 s | Brouillage peu utile sans cubes, portée entre étages | Onde locale qui fait danser et ralentit |

Audit par lecture du code. Les huit ultis sont jouables, aucun n’est indiqué « à concevoir ». Ils sont prêts au départ. **Conserver les recharges et la Bataille**, puis essayer les valeurs ci-dessous en Course sans cubes. Aucun changement aux objets.

## Ce qui décide d’une course

- **Classement.** Dans `modes/course/course.gd`, le serveur valide la prochaine porte franchie dans le bon sens. Il classe les arrivés au temps, puis les concurrents encore en lice par tour, porte et distance bornée entre deux portes. Aucun ulti ne valide directement une porte. Une sortie peut en revanche coûter tout le trajet depuis la dernière porte.
- **Dégâts.** Dans `partie/combat.gd`, à zéro PV le kart retrouve 100 PV et reste bloqué sur place 2 s par défaut. Aucune élimination ne rapporte de points. Pour éviter qu’un même coup ajoute cet arrêt à une perte de contrôle, les variantes proposées ne retirent aucun PV.
- **Vitesse.** `partie/partie.gd` change l’apparence du pilote. Tous héritent du kart standard de `karts/kart.tscn`, soit **14 m/s et 17,5 m/s² au départ** sur le plat. Les profils léger (13,25 et 18) et lourd (15,25 et 17) ne sont attribués à personne. Garder cette base commune. Les pourcentages ci-dessous modifient la vitesse maximale, avec transition progressive dans `karts/kart.gd`.
- **Bots.** Dans `bots/conduite.gd`, ils visent environ 6 m devant eux, suivent le repère magnétique ou la branche du pont et mettent 60 % des gaz (cible de 8,4 m/s sur le plat). Ils quittent `lire` avant `decider`, donc ne lancent spontanément aucun ulti. Comparer les pilotes à gaz égaux avant de régler les pouvoirs.

## GooGoo

Jusqu’à trois flaques devant ou derrière, rayon maximal 3 m, durée 10 s. Une touche enlève 18 PV, inverse le braquage et réduit la vitesse de 30 % pendant 3 s, sans cumul au chevauchement. Le jet aplati et les sondes verticales échouent sur la portion inversée de La Voie Lardon.

**Course.** Garder le jet et les trois dépôts possibles, orientés selon la chaussée. Limiter leur durée à 6 s et appliquer −30 % pendant 1,5 s, une fois par salve et par cible. Le pilote garde le choix de sa trajectoire à la fourche.

## Aléatoire

Le serveur annonce l’un des sept autres ultis et prépare le suivant après activation. Vitesse et effets sur autrui dépendent du tirage. La recharge reste celle d’Aléatoire, même pour GooGoo.

**Course.** Garder les sept possibilités et l’annonce. Résoudre le mode après le tirage suffit pour éviter tout emprunt à la Bataille.

## Hmigo

Les bras s’étendent en 0,5 s jusqu’à 7 m de chaque côté, sur 1,2 s au total. Ils suivent déjà le repère du kart. Chaque rival touché perd 35 PV et freine jusqu’à l’arrêt, commandes coupées pendant 2,5 s. À 14 m/s, un autre kart parcourt 35 m dans ce délai.

**Course.** Conserver la portée et l’animation. Réduire la paralysie à 0,5 s, une fois par rival. Hmigo peut défendre sa place au coude-à-coude sans bloquer longuement la sortie du pont.

## Rémy Gerbe-bille

Le projectile (18 m/s, 5 s maximum) poursuit le plus proche dans le demi-espace avant ou arrière, même sur une autre branche. Au contact, un ordre toutes les 1,5 s pendant 6 s impose gauche, frein ou tout droit, voire l’usage d’un objet disponible ou d’un ulti prêt. Le frein peut aller jusqu’à la marche arrière. Aucun dégât direct.

**Course.** Garder la poursuite avant ou arrière sur la même branche, interrompue par un obstacle. À l’accroche, Rémy crie « Lève le pied ! » et limite la vitesse à 65 % pendant 1,5 s. La victime conserve le volant et ses activations.

## Margeniol-Gardenwarfer II

La vue aérienne immobilise et protège le lanceur contre les attaques jusqu’au troisième tir ou pendant 8 s, soit jusqu’à 112 m laissés aux concurrents à pleine vitesse. Trois bouteilles infligent chacune jusqu’à 40 dégâts, dégressifs sur 4 m. La visée depuis le haut du monde peut sélectionner le mauvais étage. Le maintien forcé en position risque aussi de contrarier le replacement lors de la fonte du pont.

**Course.** En roulant, marquer à l’activation trois points à 16, 24 et 32 m devant soi sur la branche empruntée. Après 0,9 s d’avertissement, les bouteilles tombent ensemble selon la normale locale. Rayon de 3 m, −35 % pendant 1,5 s au plus par rival pour toute la salve. Les marques fixes permettent d’esquiver.

## Vinaigre Balzamik

Six tortues rebondissent à 14 m/s pendant 6 s. En Bataille, elles repoussent et enlèvent 22 PV par contact. En Course, elles appliquent déjà −45 % pendant 1 s, avec un délai de 1 s par tortue et par cible. Les rebonds ignorent la composante verticale et les sondes cherchent le sol vers le bas du monde.

**Course.** Garder ces valeurs. Orienter départ, rebonds et contacts dans le plan local, retirer les tortues qui perdent le sol. À vitesse égale au kart standard, elles servent surtout dans le peloton et en défense.

## Carbo-man

Pendant 4 s, la glisse déclenche le turbo et multiplie encore son plafond. Sur la ligne droite du retour du Blocus 2, cela donne théoriquement **14 × 1,32 × 1,65 = 30,49 m/s** sur le plat, avec +60 m/s² de poussée turbo. Le turbo ignore aussi les zones lentes. Chaque rival heurté est paralysé 2 s et perd 45 PV, y compris en Course malgré le texte de la fiche.

**Course.** Garder la glisse avec le seul turbo standard pendant 2 s (18,48 m/s). Un contact réduit la vitesse adverse de 25 % pendant 1 s, une fois par rival. Dans `retirer`, laisser expirer le turbo naturellement pour préserver un éventuel bonus de plaque ou de dérapage.

## DJ Alpinus

L’onde atteint 18 m en 0,6 s, enlève 20 PV, repousse vers l’extérieur et vers le haut, puis fait danser pendant 7 s avec déclenchement aléatoire des objets disponibles toutes les 2 s. Sans cubes, le brouillage ne freine personne. La distance horizontale ignore l’étage au croisement de La Voie Lardon.

**Course.** Limiter l’onde à 10 m sur la même branche et faire danser les victimes pendant 1,5 s. Pendant la danse, appliquer −25 % à la place de la poussée et du brouillage. Une seule touche par rival, sans projection hors piste.

## Architecture proposée

1. **Choix unique côté serveur.** Dans `partie/pouvoirs.gd`, après les contrôles de `activer_pour`, lire `prochain[id]` et choisir la variante si `get_parent().course` existe. Garder le comportement actuel par défaut et la recharge du pilote réel après lancement réussi. Conserver les RPC de création et de retrait. Pour les effets partagés, appliquer les paramètres Course aussi dans `impact`, `creer` et `_physics_process`, notamment pour supprimer le facteur ×1,65 sur le kart qui simule Carbo.
2. **Effets communs.** Réutiliser la paralysie et généraliser le ralentissement des sbires avec une durée et un facteur transmis aux clients. Garder le facteur le plus faible en cas de cumul. Conserver les contrôles `course.actif` et `vulnerable`. Dans `partie/frappe_aerienne.gd`, séparer la salve automatique de la visée immobile. Adapter les visuels dans `partie/formes_pouvoirs.gd`.
3. **Piste.** Réutiliser `piste.repere` et `abscisse_locale` autour de la position connue pour distinguer les branches du huit. Dans `partie/pose_sol.gd`, accepter une normale locale facultative. Sur Circuit GooGoo, consulter `modes/course/googoo/variante.gd` pour la passerelle entre les portes 7 et 8. Quand le premier entame son troisième tour, la fermeture peut commencer après 3 s. Retirer les effets sans support à la fonte et laisser le serveur replacer les retardataires encore sur le pont après 13 s. Ne modifier ni les portes ni le classement.
4. **Présentation et bots.** Dans `karts/pilotes.gd`, prévoir un texte Course facultatif lu par `ui/grille_depart.gd` et `ui/hud.gd`, tirage compris. Dans `bots/conduite.gd`, avant le retour de la branche Course, appeler périodiquement `activer_pour` si la recharge est prête et qu’un rival est à portée, ou en ligne droite pour Carbo. Conserver la conduite de piste sans lancer la recherche de cubes.
