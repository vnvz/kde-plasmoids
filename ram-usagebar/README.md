# RAM Usage Bar

Panel widget styled after [ai-usagebar](https://github.com/akitaonrails/ai-usagebar)'s
KDE plasmoid: `RAM 40%` with a thin bar in the theme's accent colour. The bar
turns the neutral colour at 80% and the negative colour at 90%.

- **Click:** popup with RAM and swap totals, plus the applications using the most memory
  (icon, name, process count, size).
- **Middle click:** opens System Monitor.

## How it gets the numbers

- **Panel totals:** read from `ksystemstats` through `org.kde.ksysguard.sensors`, the same
  source as Plasma's own monitors. While the popup is closed, nothing is spawned.
- **App list:** `helper/`, a dependency-free Rust binary that runs only while the popup is open.
  - Processes are grouped by their systemd app cgroup (`app-<desktop-id>@….service`,
    `app-…-<pid>.scope`), so a browser's 30 processes count as one row.
  - Names and icons come from the matching `.desktop` files.
  - Memory is `RssAnon + RssShmem` from `/proc/PID/status`. PSS would be fairer to shared
    pages, but the kernel needs ~100 ms per run to compute it, against ~5 ms for this.

## Settings

The config keys live in `package/contents/config/main.xml`:

| Key | Default | Meaning |
|---|---|---|
| `interval` | 2 | Seconds between updates |
| `appCount` | 8 | Rows in the app list |
| `barWidth` | 8 | Panel bar width, in quarter grid units |

There is no settings page yet.
