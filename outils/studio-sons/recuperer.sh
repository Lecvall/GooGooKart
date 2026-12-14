#!/usr/bin/env bash
set -euo pipefail

destination="$(cd -- "$(dirname -- "$0")/../.." && pwd)/goo-goo-kart/sons/enregistrements"
mkdir -p -- "$destination"
rsync -rtv --ignore-existing --include='*.wav' --include='*.ogg' --exclude='*' \
    tomda@100.99.220.75:.local/share/googookart/enregistrements/ "$destination/"
