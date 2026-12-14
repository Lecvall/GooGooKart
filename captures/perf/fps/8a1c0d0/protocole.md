# Refaire les mesures Course et Bataille

Les fichiers JSON contiennent une ligne par manche. `base` désigne `8a1c0d0` avec la sonde de cette révision. `apres` utilise le même banc et les deux optimisations. Chaque passage ouvre un nouveau navigateur. Garder les machines, pilotes, préférences, fenêtres et processus en arrière-plan aussi constants que possible. Répéter en inversant l’ordre pour quantifier le bruit.

## Préparation

Partir du commit du rapport, avec Godot 4.7.2 et ses modèles d’export, Node, Python 3, Playwright et Chromium installés. Renseigner `NODE_PATH` si nécessaire et `DOCKS_CHROMIUM` pour imposer le binaire headless. Vérifier `raf.renderer` dans les JSON pour écarter un rendu logiciel. Le serveur du banc sert les fichiers locaux sans Brotli. Le script de préparation reste nécessaire pour la musique et la version du pont audio.

```bash
set -e
d=$(mktemp -d)
git worktree add --detach "$d/ref" 8a1c0d0
cp goo-goo-kart/core/banc_jeu.gd "$d/ref/goo-goo-kart/core/"
for version in base apres; do
  racine=$PWD
  if [ "$version" = base ]; then racine="$d/ref"; fi
  projet="$racine/goo-goo-kart"
  mkdir "$d/$version"
  godot --headless --path "$projet" --import
  godot --headless --path "$projet" --export-release Web "$d/$version/index.html"
  node "$racine/outils/optimiser_web.cjs" "$d/$version"
done
node outils/essai_audio_web.cjs "$d/base"/index-????????????????.js "$d/apres"/index-????????????????.js
```

## Comparaisons

```bash
banc() { nice -n 10 node outils/banc_jeu.cjs "$@" --resolution 900x540; }
deux_cartes() {
  banc "$@" --pistes blocus_2
  banc "$@" --arenes docks
}
for version in base apres; do
  projet=goo-goo-kart
  if [ "$version" = base ]; then projet="$d/ref/goo-goo-kart"; fi
  deux_cartes web 25 "$d/$version" --qualite 2 --cpu-lent 2 > "$d/$version-modeste.json"
  deux_cartes web 25 "$d/$version" --qualite haute > "$d/$version-reference.json"
  deux_cartes natif 20 --projet "$projet" --qualite 2 > "$d/$version-natif.json"
  deux_cartes natif 20 --projet "$projet" --qualite haute > "$d/$version-haute.json"
  deux_cartes web 3 "$d/$version" --qualite 2 --captures "$d/$version-photos" > /dev/null
  banc natif 16 --projet "$projet" --qualite 2 --pistes googoo > "$d/$version-googoo.json"
done
for serie in modeste reference natif haute googoo; do
  python3 outils/tableau_fps.py "avant=$d/base-$serie.json" "après=$d/apres-$serie.json"
done
```

## Diagnostic et tests

Les chronos changent les priorités de traitement. Les captures et profils ont donc chacun leur propre passage. Le premier profil Docks a précédé l’ajout de la conduite Course à la sonde, avec la même conduite Bataille.

```bash
banc web 18 "$d/base" --qualite haute --pistes blocus_2,voie_lardon,googoo
banc web 18 "$d/base" --qualite haute --pistes blocus_2 --variante sans_appoint
banc web 24 "$d/apres" --pistes blocus_2 --cpu-lent 2 --qualite auto
banc web 24 "$d/apres" --pistes blocus_2 --cpu-lent 4 --qualite auto
for version in base apres; do
  banc web 23 "$d/$version" --arenes docks --variante chronos --qualite haute --profil "$d/profil-$version"
  python3 outils/profil_web.py "$d/profil-$version-docks.cpuprofile" 10
done
for test in qualite kart course_magnetique; do
  godot --headless --fixed-fps 60 --path goo-goo-kart -s "res://tests/essai_$test.gd"
done
for piste in blocus_2 googoo; do
  bots=2
  if [ "$piste" = googoo ]; then bots=1; fi
  godot --headless --fixed-fps 60 --path goo-goo-kart -s "res://tests/essai_$piste.gd" -- \
    --mode course --piste "res://modes/course/$piste/$piste.tscn" --bots "$bots"
done
python3 outils/essai_reseau.py
python3 outils/essai_partie.py
# Le scénario à deux joueurs attend zéro bot, y compris au classement.
sed 's/"--bots", "7"/"--bots", "0"/g' outils/essai_course.py > "$d/course_deux.py"
GOOGOO_PORT=24857 PYTHONPATH="$PWD/outils" python3 "$d/course_deux.py"
```

## Reprises inversées et contrôle visuel au même tick

La série `isole` répète les deux commandes Docks de la série `reprise` sans exécuter de test réseau simultané.

```bash
for version in apres base; do
  banc web 25 "$d/$version" --qualite 2 --cpu-lent 2 --arenes docks > "$d/$version-reprise.json"
  projet=goo-goo-kart
  if [ "$version" = base ]; then projet="$d/ref/goo-goo-kart"; fi
  for niveau in 2 haute; do
    godot --disable-vsync --path "$projet" --display-driver x11 --audio-driver Dummy --fixed-fps 60 --resolution 900x540 \
      -s "$PWD/outils/capturer_grille.gd" -- --mode course --piste res://modes/course/blocus_2/blocus_2.tscn \
      --bots 7 --qualite "$niveau" "$d/grille-$version-$niveau.png"
  done
done
sha256sum "$d"/grille-*.png
```

Pour la série `haute2`, rejouer les deux commandes natives en élevée, version corrigée puis version de référence, en attendant la fin des autres processus Godot avant chaque lancement. Le premier passage en élevée a coïncidé avec d’autres rendus 3D sur cette machine.
