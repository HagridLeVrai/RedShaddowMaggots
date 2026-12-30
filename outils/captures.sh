#!/bin/bash
# captures.sh <scene> <instants> <dossier> : captures d'écran sans écran, en 960x540
cd "$(dirname "$0")/.." && mkdir -p "$3"
timeout 115 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 15 -s tests/captures.gd -- "$1" "$3" "$2" 2>&1 | grep -E "ERROR|error|at:|Captures" | grep -v vsync
