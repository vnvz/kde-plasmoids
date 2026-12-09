# Peripheral Battery

Panel widget for wireless peripherals, styled like `ram-usagebar`: a mouse glyph
and the mouse battery percent, plus a small gamepad glyph while the 8BitDo
controller is linked.

- **Panel:** `🖱 70%`. The value turns the neutral colour at 25% and the negative
  colour at 10%, gets a `⚡` while the mouse is on its cable, and is dimmed when it
  is the last known value (mouse asleep or off).
- **Click:** popup with the mouse percent, cell voltage and link, and the controller state.

## Devices

| Device | What is read |
|---|---|
| METAPHYUNI Metapanda M1 (receiver `3554:f5a2`) | Battery %, voltage, cable flag |
| 8BitDo Ultimate 2 (dongle `2dc8:310b` / `2dc8:6013`) | Linked or idle only |

The mouse receiver is a Compx/Nordic 52840, the chipset behind ATK, VXE, VGN,
Zaopin, Scyrox and other mice. Other receivers of that family should work by adding
their vendor/product ID to `MOUSE_IDS` in `helper/src/main.rs`.

The controller in X-input mode exposes no battery to Linux. SDL reads it only in
D-input (`2dc8:6012`), which this widget does not use.

## How it gets the numbers

`helper/` is a dependency-free Rust binary, run once a minute (every 5 s while
there is no fresh reading):

- It finds the receiver's hidraw node from sysfs (vendor/product ID plus the
  `0xFF02` vendor collection in its report descriptor).
- It sends the battery query `08 04 00 … 00 49` and parses the 17-byte reply:
  percent at byte 6, cable flag at byte 7, millivolts at bytes 8-9. Protocol
  documented by [Fan4Metal/mouse_tray](https://github.com/Fan4Metal/mouse_tray)
  (`drivers/chipset/nordic52.py`). That read query is the only thing ever sent.
- The controller state is the dongle's USB product ID.

The firmware's percent comes in coarse voltage steps and flips 5% near a step,
so the panel shows the median of the last 5 readings.

## Permissions

The receiver's hidraw node is root-only by default. Install the udev rule once,
which lets the logged-in user read that receiver only:

```sh
sudo install -m644 70-metapanda-hidraw.rules /etc/udev/rules.d/
sudo udevadm control --reload && sudo udevadm trigger -s hidraw
```

## Settings

The config keys live in `package/contents/config/main.xml`:

| Key | Default | Meaning |
|---|---|---|
| `interval` | 60 | Seconds between readings |
| `barWidth` | 6 | Panel bar width, in quarter grid units; 0 hides the bar |
| `lastPercent` | -1 | Last good reading, kept so a restart shows it dimmed |
