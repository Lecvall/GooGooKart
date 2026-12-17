#!/usr/bin/env bash
set -euo pipefail

projet="$(cd -- "$(dirname -- "$0")/../goo-goo-kart" && pwd)"
dossier="$(realpath -- "${1:?Indiquer un dossier de sortie vide et existant}")"

python3 "$projet/../outils/generer_version.py"
godot --headless --audio-driver Dummy --path "$projet" --import
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Serveur Linux" "$dossier/goo.pck"
mkdir "$dossier/web"
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Client Linux" "$dossier/web/GooGooKart-PC.pck"
godot --headless --audio-driver Dummy --path "$projet" --export-release Web "$dossier/web/index.html"
godot --headless --audio-driver Dummy --path "$projet" --script "$projet/../outils/empaqueter_trajectoires.gd" -- "$dossier/web"
# Empreintes (cache immutable) et brotli : voir outils/optimiser_web.cjs.
node "$projet/../outils/optimiser_web.cjs" "$dossier/web" --cartes
grep -Eq 'src="index-[0-9a-f]{16}\.js"' "$dossier/web/index.html"
