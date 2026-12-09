#!/bin/sh
# Build the Rust helper, bundle it into the plasmoid and (re)install it.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(dirname "$here")"
cargo build --release --manifest-path "$root/Cargo.toml" -p peripheral-battery-helper
install -Dm755 "$root/target/release/peripheral-battery-helper" "$here/package/contents/bin/peripheral-battery-helper"
if kpackagetool6 --type Plasma/Applet --show local.mei.peripheral-battery >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$here/package"
else
    kpackagetool6 --type Plasma/Applet --install "$here/package"
fi
if [ ! -e /etc/udev/rules.d/70-metapanda-hidraw.rules ]; then
    echo "The mouse receiver is root-only until the udev rule is installed:"
    echo "  sudo install -m644 $here/70-metapanda-hidraw.rules /etc/udev/rules.d/"
    echo "  sudo udevadm control --reload && sudo udevadm trigger -s hidraw"
fi
echo "Restart plasmashell to load it: systemctl --user restart plasma-plasmashell.service"
