# KDE Plasmoids

Small Plasma 6 widgets for my own desktop. Each one lives in its own folder
with a `package/` (the KPackage that Plasma installs) and an `install.sh`.
Any helper programs are written in Rust and share one Cargo workspace at the
repo root.

| Plasmoid | What it does |
|---|---|
| [`ram-usagebar`](ram-usagebar/) | RAM % and a thin bar in the panel; the popup shows RAM/swap totals and the heaviest apps with their icons |
| [`peripheral-battery`](peripheral-battery/) | Wireless mouse battery % (Compx/Nordic 52840 receivers) and 8BitDo controller link state |
| [`peek-desktop`](peek-desktop/) | Thin Windows 11-style show-desktop strip for the panel corner |

## Install

Requirements: Plasma 6 (`kpackagetool6`) and a Rust toolchain (`cargo`) for the plasmoids with a helper.

```sh
./ram-usagebar/install.sh        # or peripheral-battery/, peek-desktop/
systemctl --user restart plasma-plasmashell.service
```

Running it again upgrades the installed copy. Then add the widget to the panel
from *Add Widgets…*.

## Layout

```
Cargo.toml            Rust workspace for every helper
<plasmoid>/
  package/            metadata.json + contents/{ui,config,icons}; bin/ is filled by install.sh
  helper/             Rust helper crate, if the plasmoid needs one
  install.sh          build helper, bundle it, install/upgrade the package
```

## Adding a plasmoid

1. Create `<name>/package/metadata.json` with an id under `local.mei.<name>`.
2. If it needs a helper, add `<name>/helper` and list it in the root `Cargo.toml` `members`.
3. Copy an existing `install.sh` and change the names.
4. Add a row to the table above.
