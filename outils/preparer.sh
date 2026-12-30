#!/bin/bash
# preparer.sh <racine tf> : refait tous les fichiers tirés de TF2 (polices, sons, modèles, cartes, portraits) à partir de ton jeu. Voir README.md.
r=$(cd "$1" && pwd) && cd "$(dirname "$0")/.." || exit 1
set -e
cp "$r/resource/tf2build.ttf" "$r/resource/tf2secondary.ttf" polices/
python3 -I outils/convertir_sons.py "$r"
python3 -I outils/convertir_tout.py "$r"
outils/cartes.sh "$r"
godot --headless --path . --import > /dev/null
outils/portraits.sh
