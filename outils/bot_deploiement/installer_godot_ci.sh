#!/usr/bin/env bash
set -euo pipefail
version=4.7.2-stable
base="https://github.com/godotengine/godot-builds/releases/download/$version"
bin="Godot_v${version}_linux.x86_64"
modeles="Godot_v${version}_export_templates.tpz"
outils="$(realpath -m -- "${1:?Indiquer le dossier de cache}")"
mkdir -p -- "$outils"
cd -- "$outils"

telecharger() {
    local fichier="$1" somme="$2"
    if [[ ! -f "$fichier" ]] || ! sha512sum -c --status <<< "$somme  $fichier"; then
        rm -f -- "$fichier"
        curl --fail --silent --show-error --location --retry 3 "$base/$fichier" -o "$fichier"
        sha512sum -c <<< "$somme  $fichier"
    fi
}

# Empreintes du SHA512-SUMS.txt publié par godotengine/godot-builds pour 4.7.2-stable.
telecharger "$bin.zip" 9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
telecharger "$modeles" ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079
templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
mkdir -p -- "$templates"
unzip -oq "$bin.zip"
install -m 755 "$bin" godot
unzip -oqj "$modeles" 'templates/version.txt' 'templates/web_nothreads_release.zip' \
    'templates/linux_release.arm64' 'templates/linux_release.x86_64' -d "$templates"
./godot --version
