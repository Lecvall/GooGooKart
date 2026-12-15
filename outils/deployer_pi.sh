#!/usr/bin/env bash
set -euo pipefail

projet="$(cd -- "$(dirname -- "$0")/../goo-goo-kart" && pwd)"
pi=tomda@100.99.220.75
dossier="$(mktemp -d)"
trap 'rm -rf -- "$dossier"' EXIT

python3 "$projet/../outils/generer_version.py"
godot --headless --audio-driver Dummy --path "$projet" --import
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Serveur Linux" "$dossier/goo.pck"
mkdir "$dossier/web"
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Client Linux" "$dossier/web/GooGooKart-PC.pck"
godot --headless --audio-driver Dummy --path "$projet" --export-release Web "$dossier/web/index.html"
# Empreintes (cache immutable) et brotli : voir outils/optimiser_web.cjs.
node "$projet/../outils/optimiser_web.cjs" "$dossier/web"
grep -Eq 'src="index-[0-9a-f]{16}\.js"' "$dossier/web/index.html"
ssh "$pi" 'test -x ~/googookart/godot && systemctl --user cat googookart.service >/dev/null'
rsync -ac -- "$projet"/../outils/studio-sons/{studio.py,index.html,studio.js,micro.js,studio.css,studio-sons.service} \
    "$projet/ui/polices/Nunito-Italic.ttf" "$pi:googookart/studio/"
rsync -ac -- "$dossier/goo.pck" "$pi:googookart/goo.pck"
# Les fichiers à empreinte arrivent avant la page qui les nomme ; les anciens partent après.
rsync -ac --chmod=D755,F644 --exclude=statut.json --exclude=statut.json.tmp --exclude=bot-or/ --exclude=club-alpinus-bot-or-1000cc-afadbe9.mp4 --exclude=index.html -- "$dossier/web/" "$pi:googookart/web/"
rsync -ac --chmod=D755,F644 --exclude=statut.json --exclude=statut.json.tmp --exclude=bot-or/ --exclude=club-alpinus-bot-or-1000cc-afadbe9.mp4 --delete -- "$dossier/web/" "$pi:googookart/web/"
rsync -ac -- "$projet"/../salons/{lobby.py,comptes.py,comptes_admin.py,COMPTES.md,googookart.service,googookart.nginx,installer_pi.sh} "$pi:googookart/"
ssh "$pi" 'bash ~/googookart/installer_pi.sh'
