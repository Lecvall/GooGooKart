#!/usr/bin/env bash
set -euo pipefail

projet="$(cd -- "$(dirname -- "$0")/../goo-goo-kart" && pwd)"
pi=tomda@100.99.220.75
dossier="$(mktemp -d)"
trap 'rm -rf -- "$dossier"' EXIT

godot --headless --audio-driver Dummy --path "$projet" --import
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Serveur Linux" "$dossier/goo.pck"
mkdir "$dossier/web"
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Client Linux" "$dossier/web/GooGooKart-PC.pck"
godot --headless --audio-driver Dummy --path "$projet" --export-release Web "$dossier/web/index.html"
empreinte=$(sha256sum "$dossier/web/index.js" | cut -c1-16)
sed -i "s/src=\"index\.js\"/src=\"index.js?v=$empreinte\"/" "$dossier/web/index.html"
grep -Fq "src=\"index.js?v=$empreinte\"" "$dossier/web/index.html"
ssh "$pi" 'test -x ~/googookart/godot && systemctl --user cat googookart.service >/dev/null'
rsync -ac -- "$dossier/goo.pck" "$pi:googookart/goo.pck"
rsync -ac --chmod=D755,F644 --exclude=statut.json --exclude=statut.json.tmp --delete -- "$dossier/web/" "$pi:googookart/web/"
rsync -ac -- "$projet"/../salons/{lobby.py,googookart.service,googookart.nginx,installer_pi.sh} "$pi:googookart/"
ssh "$pi" 'bash ~/googookart/installer_pi.sh'
