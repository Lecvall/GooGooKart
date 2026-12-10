#!/usr/bin/env bash
set -euo pipefail

projet="$(cd -- "$(dirname -- "$0")/../goo-goo-kart" && pwd)"
pi=tomda@100.99.220.75
dossier="$(mktemp -d)"
trap 'rm -rf -- "$dossier"' EXIT

godot --headless --audio-driver Dummy --path "$projet" --import
godot --headless --audio-driver Dummy --path "$projet" --export-pack "Serveur Linux" "$dossier/goo.pck"
ssh "$pi" 'test -x ~/googookart/godot && systemctl --user cat googookart.service >/dev/null'
rsync -ac -- "$dossier/goo.pck" "$pi:googookart/goo.pck"
ssh "$pi" 'systemctl --user restart googookart.service && systemctl --user is-active googookart.service'
