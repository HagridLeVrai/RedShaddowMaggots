#!/bin/bash
# planche.sh <sortie.png> <animation> <instant 0-1> <camp> [arme] [classe en gros plan 0-8]
cd "$(dirname "$0")/.."; T=1600x520; [ -n "$6" ] && T=720x720
timeout 60 xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution $T -s tests/planche_modeles.gd -- "$@" 2>&1 | grep -E "ERROR|error" | grep -v vsync
