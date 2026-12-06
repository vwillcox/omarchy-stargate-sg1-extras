#!/bin/bash
# Retired. Before Omarchy 4.6 the stargate-sg1 extras played the gate loop
# through mpvpaper, and this hook restarted it after login. Omarchy's wallpaper
# engine (OWE) now plays the loop as the background and brings it back at
# login itself, so there is nothing to do. install.sh replaces an installed
# copy of the old hook with this one rather than deleting your files; you can
# remove ~/.config/omarchy/hooks/post-boot.d/stargate-sg1.sh yourself.
exit 0
