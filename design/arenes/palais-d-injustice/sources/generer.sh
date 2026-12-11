#!/usr/bin/env bash
# Régénère les images du design à partir de donnees.mjs.
# Besoin de : node, npm, python3, Google Chrome (ou CHROME=chemin) et Internet.
set -euo pipefail
cd "$(dirname "$0")"
export CHROME=${CHROME:-$(command -v google-chrome)}
port=${PORT:-8741}
tmp=$(mktemp -d)
export MODULES=$tmp
npm i --prefix "$tmp" --silent --no-audit --no-fund puppeteer-core@23
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$(git rev-parse --show-toplevel)" >/dev/null 2>&1 &
serveur=$!
trap 'kill $serveur; rm -rf "$tmp"' EXIT
sleep 1
node verifier.mjs
node coupe.mjs
node plan.mjs "$tmp"
url="http://127.0.0.1:$port/design/arenes/palais-d-injustice/sources/scene.html"
node capture.mjs "file://$tmp/plan.html" ../plan.png 1000 1000
node capture.mjs "$url" ../heros.png 1920 1080
node capture.mjs "$url?ech=1&moi=1&m=.3&pos=3,2.4,33.6&vis=.8,2.5,16&fov=66" ../poursuite.png 1920 1080
