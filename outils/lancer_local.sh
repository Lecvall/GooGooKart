#!/usr/bin/env bash
set -euo pipefail

if [[ $# -gt 1 || ! ${1:-2} =~ ^[1-8]$ ]]; then
    echo "Usage : $0 [nombre de clients, de 1 à 8]" >&2
    exit 2
fi

projet="$(cd -- "$(dirname -- "$0")/../goo-goo-kart" && pwd)"
journal="$(mktemp)"
processus=()

nettoyer() {
    kill "${processus[@]}" 2>/dev/null || true
    wait || true
    rm -f -- "$journal"
}
trap nettoyer EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

godot --headless --audio-driver Dummy --path "$projet" -- --serveur >"$journal" 2>&1 &
serveur=$!
processus+=("$serveur")
for ((tentative = 0; tentative < 100; tentative++)); do
    if grep -q "Serveur WebSocket" "$journal"; then
        break
    fi
    kill -0 "$serveur" 2>/dev/null || break
    sleep 0.1
done
cat "$journal"
grep -q "Serveur WebSocket" "$journal" || exit 1

clients=()
for ((indice = 1; indice <= ${1:-2}; indice++)); do
    godot --path "$projet" -- --rejoindre 127.0.0.1 --pseudo "Pilote $indice" &
    clients+=("$!")
    processus+=("$!")
done
wait "${clients[@]}"
