#!/bin/bash
# exporter_web.sh <dossier> : exporte la version navigateur, prête à mettre en ligne
# Le moteur part compressé (index.wasm.gz) et les sons et cartes dans un second paquet : voir web/coquille.html et vue/donnees.gd.
mkdir -p "$1" && d=$(cd "$1" && pwd) && cd "$(dirname "$0")/.." && rm -f "$d"/index.* "$d"/donnees.pck
timeout 110 godot --headless --path . --export-release Web "$d/index.html" 2>&1 | grep -iE "error"
timeout 110 godot --headless --path . --export-pack "Web, sons et cartes" "$d/donnees.pck" 2>&1 | grep -iE "error"
sed -i "s/OCTETS_DES_DONNEES/$(stat -c %s "$d/donnees.pck")/" "$d/index.html"
gzip -9 -f "$d/index.wasm"
rm -f "$d/index.png" "$d/index.icon.png" "$d/index.apple-touch-icon.png"
cp web/affiche.jpg "$d/" && ls -la "$d" | awk 'NR>3{print $5, $9; t+=$5} END{print t/1048576 " Mio au total (64 au plus), 32 au plus par fichier"}'
