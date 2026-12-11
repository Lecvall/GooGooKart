#!/usr/bin/env bash
set -euo pipefail
cd ~/googookart
vhost=/etc/nginx/sites-available/googookart
if ! cmp -s googookart.nginx "$vhost"; then
    sauvegarde="$vhost.bak-$(date +%Y%m%d-%H%M%S)"
    sudo cp -p "$vhost" "$sauvegarde"
    sudo install -m 644 googookart.nginx "$vhost"
    if ! sudo nginx -t || ! sudo systemctl reload nginx; then
        sudo cp -p "$sauvegarde" "$vhost"
        sudo nginx -t && sudo systemctl reload nginx
        exit 1
    fi
fi
install -Dm644 googookart.service ~/.config/systemd/user/googookart.service
systemctl --user daemon-reload
systemctl --user enable --now googookart.service
systemctl --user restart googookart.service
for tentative in {1..30}; do
    if curl -fsS http://localhost:9099/api/salons | python3 -c 'import json,sys; assert json.load(sys.stdin)[0]["etat"] != "demarrage"' 2>/dev/null; then
        exit 0
    fi
    sleep 1
done
exit 1
