#!/usr/bin/env bash
set -euo pipefail

projet="$(cd -- "$(dirname -- "$0")/../goo-goo-kart" && pwd)"
pi=tomda@100.99.220.75
dossier="$(mktemp -d)"
bot=0
# Le bot repart même si la mise en ligne échoue en route.
trap 'rm -rf -- "$dossier"; [[ $bot == 0 ]] || ssh "$pi" "systemctl --user start googookart-bot"' EXIT

forcer=0
convertir=0
for option in "$@"; do
    case "$option" in
        --forcer) forcer=1 ;;
        --convertir-classements) convertir=1 ;;
        *) echo "Usage : $0 [--forcer] [--convertir-classements]" >&2; exit 2 ;;
    esac
done

# La mise en ligne redémarre le jeu : ne pas éjecter quelqu'un, sauf avec --forcer.
if [[ $forcer == 0 ]] && ssh "$pi" "curl -s localhost:9099/api/salons | grep -Eq '\"joueurs\": *[1-9]'"; then
    echo "Des joueurs sont connectés. Relancer plus tard, ou avec --forcer." >&2
    exit 1
fi
commit="$(git -C "$projet" rev-parse HEAD)"
git -C "$projet" diff --quiet HEAD -- . ../salons ../outils || echo "Attention : modifications non enregistrées, le bot retiendra le commit $commit." >&2
bash "$projet/../outils/construire_jeu.sh" "$dossier"
build="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["build"])' "$projet/reseau/version.json")"
ssh "$pi" 'test -x ~/googookart/godot && systemctl --user cat googookart.service >/dev/null'
# Le bot de déploiement Discord se met en pause : il ne doit pas installer en même temps.
if ssh "$pi" 'systemctl --user is-active --quiet googookart-bot'; then
    bot=1
    ssh "$pi" 'systemctl --user stop googookart-bot'
fi
rsync -ac -- "$projet"/../outils/studio-sons/{studio.py,index.html,studio.js,micro.js,studio.css,studio-sons.service} \
    "$projet/ui/polices/Nunito-Italic.ttf" "$pi:googookart/studio/"
if [[ $convertir == 1 ]]; then
    ssh "$pi" 'systemctl --user stop googookart.service'
fi
rsync -ac -- "$dossier/goo.pck" "$pi:googookart/goo.pck"
if [[ $convertir == 1 ]]; then
    rsync -ac -- "$projet/../outils/convertir_classements.py" "$pi:googookart/"
    ssh "$pi" 'python3 ~/googookart/convertir_classements.py --appliquer ~/.local/share/googookart/speedrun.sqlite3'
fi
# Les fichiers à empreinte arrivent avant la page qui les nomme ; les anciens partent après.
exclusions=(--exclude=statut.json --exclude=statut.json.tmp --exclude=GooGooKart-PC.pck
    --exclude=bot-or/ --exclude=club-alpinus-bot-or-1000cc-afadbe9.mp4)
rsync -ac --chmod=D755,F644 "${exclusions[@]}" --exclude=index.html --exclude=index.html.br -- "$dossier/web/" "$pi:googookart/web/"
rsync -ac --chmod=D755,F644 "${exclusions[@]}" --delete-after -- "$dossier/web/" "$pi:googookart/web/"
rsync -ac -- "$projet"/../salons/{lobby.py,comptes.py,comptes_admin.py,COMPTES.md,googookart.service,googookart.nginx,installer_pi.sh} "$pi:googookart/"
ssh "$pi" 'bash ~/googookart/installer_pi.sh'
if ssh "$pi" 'test -d ~/.local/lib/googookart-bot'; then
    # Le bot reçoit son code à jour et la version désormais en ligne, pour /version et /rollback.
    rsync -a --chmod=F600 -- "$projet"/../outils/bot_deploiement/{artefact,bot,configuration,gestion,github,installation}.py \
        "$projet/../outils/bot_deploiement/requirements.txt" "$pi:.local/lib/googookart-bot/"
    ssh "$pi" "for i in \$(seq 30); do grep -q '\"build\":\"$build\"' ~/googookart/web/statut.json && break; sleep 1; done
        ~/.local/lib/googookart-bot/.venv/bin/python -B ~/.local/lib/googookart-bot/bot.py initialiser \
            --commit $commit --build $build --auteur '$(git -C "$projet" config user.name)' --date '$(date -Iseconds)'"
fi
# Le pack PC, peu utilisé, part une fois la version web en ligne.
rsync -ac --chmod=F644 -- "$dossier/web/GooGooKart-PC.pck" "$pi:googookart/web/"
