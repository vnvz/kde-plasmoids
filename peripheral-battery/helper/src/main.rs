//! Mouse battery and 8BitDo link state, printed as one JSON object for the
//! Peripheral Battery plasmoid:
//!
//!     peripheral-battery-helper
//!     -> {"mouse":{"state":"ok","percent":75,"wired":false,"status":2,"millivolts":3996},
//!         "controller":{"state":"idle","pid":"6013"}}
//!
//! Mouse: Compx/Nordic 52840 receivers (METAPHYUNI Metapanda M1 = 3554:F5A2,
//! and the ATK/VXE/VGN/Zaopin/Scyrox rebrands) answer a battery query on their
//! vendor collection (usage page 0xFF02, usage 2). Report ID 0x08, 17 bytes both
//! ways, every report summing to 0x55 mod 256:
//!
//!     write  08 04 00 .. 00 49
//!     read   08 04 00 00 00 <status> <percent> <wired> <mV hi> <mV lo> .. <cksum>
//!
//! Protocol as documented by Fan4Metal/mouse_tray (drivers/chipset/nordic52.py).
//! This read query is the only thing ever sent. The percent is the firmware's
//! own voltage-step gauge, so it can flip 5% near a step; the plasmoid smooths it.
//!
//! mouse.state: "ok" | "asleep" (receiver there, mouse silent) | "absent" | "noaccess"
//! The hidraw node is root-only by default; see the udev rule in the README.
//!
//! Controller: the 8BitDo Ultimate 2 dongle is 2DC8:310B while a controller is
//! linked in X-input and 2DC8:6013 while idle. X-input exposes no battery.

use std::fs::{self, File, OpenOptions};
use std::io::{ErrorKind, Read, Write};
use std::os::unix::fs::OpenOptionsExt;
use std::path::Path;
use std::thread::sleep;
use std::time::{Duration, Instant};

/// (vendor, product) of supported receivers. Add rows for more Compx rebrands.
const MOUSE_IDS: &[(u32, u32)] = &[(0x3554, 0xF5A2)];
/// Usage Page (0xFF02), Usage (0x02): the battery collection in the descriptor.
const COLLECTION: &[u8] = &[0x06, 0x02, 0xFF, 0x09, 0x02];
const O_NONBLOCK: i32 = 0o4000;
const REPLY_TIMEOUT: Duration = Duration::from_millis(1000);

fn request() -> [u8; 17] {
    let mut r = [0u8; 17];
    r[0] = 0x08;
    r[1] = 0x04;
    r[16] = 0x49;
    r
}

fn checksum_ok(d: &[u8]) -> bool {
    d.iter().fold(0u8, |a, b| a.wrapping_add(*b)) == 0x55
}

/// HID_ID=0003:00003554:0000F5A2 -> (0x3554, 0xF5A2)
fn hid_ids(dev: &Path) -> Option<(u32, u32)> {
    let uevent = fs::read_to_string(dev.join("uevent")).ok()?;
    let id = uevent.lines().find_map(|l| l.strip_prefix("HID_ID="))?;
    let mut parts = id.split(':').skip(1);
    let vid = u32::from_str_radix(parts.next()?, 16).ok()?;
    let pid = u32::from_str_radix(parts.next()?, 16).ok()?;
    Some((vid, pid))
}

fn contains(hay: &[u8], needle: &[u8]) -> bool {
    hay.windows(needle.len()).any(|w| w == needle)
}

fn find_mouse_node() -> Option<String> {
    for dev in fs::read_dir("/sys/bus/hid/devices").ok()?.flatten() {
        let dev = dev.path();
        if !hid_ids(&dev).is_some_and(|ids| MOUSE_IDS.contains(&ids)) {
            continue;
        }
        let Ok(desc) = fs::read(dev.join("report_descriptor")) else { continue };
        if !contains(&desc, COLLECTION) {
            continue;
        }
        let node = fs::read_dir(dev.join("hidraw")).ok()?.flatten().next()?;
        return Some(format!("/dev/{}", node.file_name().to_string_lossy()));
    }
    None
}

fn drain(f: &mut File) {
    let mut buf = [0u8; 64];
    while matches!(f.read(&mut buf), Ok(n) if n > 0) {}
}

fn read_mouse() -> String {
    let Some(node) = find_mouse_node() else {
        return r#"{"state":"absent"}"#.into();
    };
    let mut f = match OpenOptions::new().read(true).write(true).custom_flags(O_NONBLOCK).open(&node) {
        Ok(f) => f,
        Err(e) if e.kind() == ErrorKind::PermissionDenied => {
            return format!(r#"{{"state":"noaccess","node":"{node}"}}"#);
        }
        Err(_) => return r#"{"state":"absent"}"#.into(),
    };
    drain(&mut f); // stale reports
    if f.write_all(&request()).is_err() {
        return r#"{"state":"asleep"}"#.into();
    }
    let deadline = Instant::now() + REPLY_TIMEOUT;
    let mut buf = [0u8; 64];
    while Instant::now() < deadline {
        match f.read(&mut buf) {
            Ok(n) if n >= 10 && buf[0] == 0x08 && buf[1] == 0x04 && checksum_ok(&buf[..n]) => {
                let d = &buf[..n];
                return format!(
                    r#"{{"state":"ok","percent":{},"wired":{},"status":{},"millivolts":{}}}"#,
                    d[6],
                    d[7] != 0,
                    d[5],
                    (u32::from(d[8]) << 8) | u32::from(d[9])
                );
            }
            Ok(_) => {}
            Err(e) if e.kind() == ErrorKind::WouldBlock => sleep(Duration::from_millis(20)),
            Err(_) => break,
        }
    }
    // Receiver present but the mouse did not answer: asleep or switched off.
    r#"{"state":"asleep"}"#.into()
}

fn read_controller() -> String {
    if let Ok(entries) = fs::read_dir("/sys/bus/usb/devices") {
        for dev in entries.flatten() {
            let p = dev.path();
            let (Ok(vid), Ok(pid)) = (fs::read_to_string(p.join("idVendor")), fs::read_to_string(p.join("idProduct"))) else {
                continue;
            };
            if vid.trim() == "2dc8" {
                let pid = pid.trim();
                let state = if pid == "310b" { "connected" } else { "idle" };
                return format!(r#"{{"state":"{state}","pid":"{pid}"}}"#);
            }
        }
    }
    r#"{"state":"absent"}"#.into()
}

fn main() {
    println!(r#"{{"mouse":{},"controller":{}}}"#, read_mouse(), read_controller());
}
