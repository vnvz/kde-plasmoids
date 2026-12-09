#!/bin/sh
# Build the Rust helper, bundle it into the plasmoid and (re)install it.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(dirname "$here")"
cargo build --release --manifest-path "$root/Cargo.toml" -p ram-usagebar-helper
install -Dm755 "$root/target/release/ram-usagebar-helper" "$here/package/contents/bin/ram-usagebar-helper"
if kpackagetool6 --type Plasma/Applet --show local.mei.ram-usagebar >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$here/package"
else
    kpackagetool6 --type Plasma/Applet --install "$here/package"
fi
echo "Restart plasmashell to load it: systemctl --user restart plasma-plasmashell.service"
