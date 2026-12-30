#!/bin/bash
# cartes.sh <racine tf> [2fort|badwater|goldrush ...] : refait les cartes du jeu (toutes par défaut), réduites à ce que montrent les caméras de vues.json.
r=$(cd "$1" && pwd) && shift && cd "$(dirname "$0")/.." || exit 1
x=""; [ -z "$DISPLAY" ] && x="xvfb-run -a -s '-screen 0 64x64x24'"
for n in ${@:-2fort badwater goldrush}; do
	case $n in
		2fort) c=ctf_2fort; o="--centre 286.4,636.4,2.3 --rayon 2200 --tourne 90";;
		badwater) c=pl_badwater; o="--centre=-1945.0,-3725.0,128.0 --rayon 3000 --tourne 0";;
		goldrush) c=pl_goldrush; o="--centre=-7463.3,-1663.6,0.9 --rayon 3000 --tourne 0";;
		*) echo "carte inconnue : $n"; exit 1;;
	esac
	mkdir -p cartes/$n && eval "$x" python3 -I outils/bsp_vers_glb.py '"$r"' maps/$c.bsp -o cartes/$n/$n.glb $o --texture 1024 --vues outils/vues.json || exit 1
done
