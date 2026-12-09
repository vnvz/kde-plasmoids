#!/bin/sh
# (Re)install the plasmoid. No helper to build.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
if kpackagetool6 --type Plasma/Applet --show local.mei.peekdesktop >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$here/package"
else
    kpackagetool6 --type Plasma/Applet --install "$here/package"
fi
echo "Restart plasmashell to load it: systemctl --user restart plasma-plasmashell.service"
