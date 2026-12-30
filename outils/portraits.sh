#!/bin/bash
# Refait les portraits des menus après un changement de silhouette.
cd "$(dirname "$0")/.." && mkdir -p interface/portraits && xvfb-run -a -s "-screen 0 320x320x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 320x320 -s outils/portraits.gd && godot --headless --path . --import > /dev/null
