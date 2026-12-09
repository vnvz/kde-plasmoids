//! Heaviest applications by memory, printed as one JSON object for the
//! RAM Usage Bar plasmoid:
//!
//!     ram-usagebar-helper [N]     -> {"apps":[{"name","icon","bytes","processes"}, ...]}
//!
//! The panel's own totals come from ksystemstats; this only runs while the
//! popup is open.
//!
//! Processes are grouped into applications through their systemd cgroup, the
//! way Plasma launches them (`app-<desktop-id>@<hash>.service` or
//! `app-<launcher>-<desktop-id>-<pid>.scope`), so all of a browser's helpers
//! become one row. Anything outside an app unit falls back to its process name.
//!
//! Memory is RssAnon + RssShmem from /proc/PID/status: what the process itself
//! allocated, without shared libraries. PSS (smaps_rollup) would split shared
//! pages fairly but makes the kernel walk every page table, ~100 ms a run on
//! this machine against a few ms for `status`. Shared memory segments count
//! once per process mapping them, so multi-process apps read a little high.

use std::collections::HashMap;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};

#[derive(Clone)]
struct AppInfo {
    name: String,
    icon: String,
}

struct Group {
    name: String,
    icon: String,
    bytes: u64,
    processes: u32,
}

// --- desktop-file index --------------------------------------------------------

fn app_dirs() -> Vec<PathBuf> {
    let home = env::var("HOME").unwrap_or_default();
    let data_home = env::var("XDG_DATA_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| format!("{home}/.local/share"));
    let data_dirs = env::var("XDG_DATA_DIRS")
        .ok()
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "/usr/local/share:/usr/share".into());

    let mut bases = vec![data_home.clone()];
    bases.extend(data_dirs.split(':').map(String::from));
    bases.push(format!("{data_home}/flatpak/exports/share"));
    bases.push("/var/lib/flatpak/exports/share".into());

    let mut out: Vec<PathBuf> = Vec::new();
    for b in bases {
        let p = Path::new(&b).join("applications");
        if p.is_dir() && !out.contains(&p) {
            out.push(p);
        }
    }
    out
}

/// Keys of the `[Desktop Entry]` group; the first occurrence of a key wins.
fn parse_desktop(path: &Path) -> Option<HashMap<String, String>> {
    let text = fs::read(path).ok()?;
    let text = String::from_utf8_lossy(&text);
    let mut entry = HashMap::new();
    let mut in_main = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            in_main = line == "[Desktop Entry]";
            continue;
        }
        if in_main {
            if let Some((k, v)) = line.split_once('=') {
                entry.entry(k.trim().to_string()).or_insert_with(|| v.trim().to_string());
            }
        }
    }
    let is_app = entry.get("Type").map_or(true, |t| t == "Application");
    (is_app && entry.contains_key("Name")).then_some(entry)
}

fn localized_name(entry: &HashMap<String, String>, lang: &str) -> String {
    if !lang.is_empty() {
        let short = lang.split('_').next().unwrap_or(lang);
        for key in [format!("Name[{lang}]"), format!("Name[{short}]")] {
            if let Some(v) = entry.get(&key) {
                return v.clone();
            }
        }
    }
    entry["Name"].clone()
}

fn walk(dir: &Path, files: &mut Vec<PathBuf>) {
    let Ok(rd) = fs::read_dir(dir) else { return };
    for e in rd.flatten() {
        let p = e.path();
        match e.file_type() {
            Ok(t) if t.is_dir() => walk(&p, files),
            // Symlinks too: flatpak exports are links into the app's tree.
            Ok(_) if p.extension().is_some_and(|x| x == "desktop") => files.push(p),
            _ => {}
        }
    }
}

struct Index {
    by_id: HashMap<String, AppInfo>,
    by_alias: HashMap<String, AppInfo>,
}

fn desktop_index() -> Index {
    let lang = env::var("LC_MESSAGES")
        .ok()
        .filter(|s| !s.is_empty())
        .or_else(|| env::var("LANG").ok())
        .unwrap_or_default();
    let lang = lang.split('.').next().unwrap_or("").to_string();

    let mut idx = Index { by_id: HashMap::new(), by_alias: HashMap::new() };
    // Earlier dirs win (user overrides system): walk them in reverse, overwrite ids.
    for dir in app_dirs().iter().rev() {
        let mut files = Vec::new();
        walk(dir, &mut files);
        for f in files {
            let Some(e) = parse_desktop(&f) else { continue };
            let info = AppInfo {
                name: localized_name(&e, &lang),
                icon: e.get("Icon").cloned().unwrap_or_default(),
            };
            let rel = f.strip_prefix(dir).unwrap_or(&f).to_string_lossy();
            let id = rel.trim_end_matches(".desktop").replace('/', "-").to_lowercase();
            idx.by_id.insert(id, info.clone());

            if let Some(wm) = e.get("StartupWMClass") {
                idx.by_alias.entry(wm.to_lowercase()).or_insert_with(|| info.clone());
            }
            // Hidden helper entries (URL handlers, portals…) would otherwise
            // rename the real program they wrap.
            let hidden = e.get("NoDisplay").is_some_and(|v| v.eq_ignore_ascii_case("true"));
            if !hidden {
                if let Some(exe) = e.get("Exec").and_then(|x| x.split_whitespace().next()) {
                    let exe = exe.trim_matches('"');
                    let base = exe.rsplit('/').next().unwrap_or(exe).to_lowercase();
                    idx.by_alias.entry(base).or_insert(info);
                }
            }
        }
    }
    idx
}

// --- process grouping ------------------------------------------------------------

/// systemd escapes '-' inside a name as \x2d (app-brave\x2dorigin@...).
fn unescape(s: &str) -> String {
    let b = s.as_bytes();
    let mut out = Vec::with_capacity(b.len());
    let mut i = 0;
    while i < b.len() {
        if b[i] == b'\\' && i + 4 <= b.len() && b[i + 1] == b'x' {
            let hex = std::str::from_utf8(&b[i + 2..i + 4]).unwrap_or("");
            if let Ok(v) = u8::from_str_radix(hex, 16) {
                out.push(v);
                i += 4;
                continue;
            }
        }
        out.push(b[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

fn app_id_from_cgroup(pid: &str) -> Option<String> {
    let text = fs::read_to_string(format!("/proc/{pid}/cgroup")).ok()?;
    let path = text.trim().rsplit("::").next()?;
    let unit = unescape(path.rsplit('/').next()?);
    let rest = unit.strip_prefix("app-")?;
    if let Some(svc) = rest.strip_suffix(".service") {
        return svc.split_once('@').map(|(id, _)| id.to_string());
    }
    // app-<id>-<number>.scope
    let scope = rest.strip_suffix(".scope")?;
    let (id, num) = scope.rsplit_once('-')?;
    (!num.is_empty() && num.bytes().all(|c| c.is_ascii_digit())).then(|| id.to_string())
}

/// Match a cgroup app id such as 'flatpak-com.foo.Bar' or 'org.chromium.Chromium'.
fn resolve(app_id: &str, idx: &Index) -> Option<AppInfo> {
    let parts: Vec<&str> = app_id.split('-').collect();
    // Drop launcher prefixes one segment at a time: 'flatpak-com.foo' -> 'com.foo'.
    for i in 0..parts.len() {
        let cand = parts[i..].join("-").to_lowercase();
        if let Some(a) = idx.by_id.get(&cand).or_else(|| idx.by_alias.get(&cand)) {
            return Some(a.clone());
        }
        let last = cand.rsplit('.').next().unwrap_or(&cand);
        if let Some(a) = idx.by_id.get(last) {
            return Some(a.clone());
        }
    }
    None
}

/// The app whose unit a process merely lives in, matched on the id's leading
/// segments: 'ghostty-surface-transient' -> 'ghostty'. Used for programs
/// started from a terminal, which keep their own name but borrow its icon.
fn launcher(app_id: &str, idx: &Index) -> Option<AppInfo> {
    let parts: Vec<&str> = app_id.split('-').collect();
    (1..parts.len()).rev().find_map(|n| {
        let cand = parts[..n].join("-").to_lowercase();
        idx.by_id.get(&cand).or_else(|| idx.by_alias.get(&cand)).cloned()
    })
}

/// Session daemons with no launcher entry of their own.
fn known(comm: &str) -> Option<AppInfo> {
    let (name, icon) = match comm {
        "plasmashell" => ("Plasma", "plasma"),
        "kwin_wayland" | "kwin_x11" => ("KWin", "kwin"),
        "Xwayland" => ("Xwayland", "xorg"),
        _ => return None,
    };
    Some(AppInfo { name: name.into(), icon: icon.into() })
}

/// (process name, RssAnon + RssShmem in bytes) from /proc/PID/status.
fn proc_status(pid: &str) -> Option<(String, u64)> {
    let text = fs::read_to_string(format!("/proc/{pid}/status")).ok()?;
    let mut name = None;
    let mut kib = 0u64;
    for line in text.lines() {
        if let Some(v) = line.strip_prefix("Name:") {
            name = Some(v.trim().to_string());
        } else if let Some(v) = line
            .strip_prefix("RssAnon:")
            .or_else(|| line.strip_prefix("RssShmem:"))
        {
            kib += v.split_whitespace().next()?.parse::<u64>().ok()?;
        }
    }
    Some((name?, kib * 1024))
}

fn top_apps(limit: usize) -> Vec<Group> {
    let idx = desktop_index();
    let mut groups: HashMap<String, Group> = HashMap::new();
    let Ok(rd) = fs::read_dir("/proc") else { return Vec::new() };
    for e in rd.flatten() {
        let fname = e.file_name();
        let pid = fname.to_string_lossy();
        if !pid.bytes().all(|c| c.is_ascii_digit()) {
            continue;
        }
        // Kernel threads have no RssAnon; processes that just exited vanish.
        let Some((comm, bytes)) = proc_status(&pid) else { continue };
        if bytes == 0 {
            continue;
        }
        let app_id = app_id_from_cgroup(&pid);
        let info = app_id
            .as_deref()
            .and_then(|id| resolve(id, &idx))
            .or_else(|| {
                let lc = comm.to_lowercase();
                idx.by_alias.get(&lc).or_else(|| idx.by_id.get(&lc)).cloned()
            })
            .or_else(|| known(&comm));
        let (key, name, icon) = match info {
            Some(a) => (format!("app:{}", a.name), a.name, a.icon),
            None => {
                let icon = app_id
                    .as_deref()
                    .and_then(|id| launcher(id, &idx))
                    .map(|a| a.icon)
                    .unwrap_or_default();
                (format!("proc:{comm}"), comm, icon)
            }
        };
        let g = groups.entry(key).or_insert(Group { name, icon, bytes: 0, processes: 0 });
        g.bytes += bytes;
        g.processes += 1;
    }
    let mut apps: Vec<Group> = groups.into_values().collect();
    apps.sort_by(|a, b| b.bytes.cmp(&a.bytes));
    apps.truncate(limit);
    apps
}

// --- output ----------------------------------------------------------------------

fn json_str(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn main() {
    let limit = env::args()
        .nth(1)
        .and_then(|s| s.parse::<usize>().ok())
        .unwrap_or(8)
        .clamp(1, 50);
    let rows: Vec<String> = top_apps(limit)
        .iter()
        .map(|g| {
            format!(
                "{{\"name\":{},\"icon\":{},\"bytes\":{},\"processes\":{}}}",
                json_str(&g.name),
                json_str(&g.icon),
                g.bytes,
                g.processes
            )
        })
        .collect();
    println!("{{\"apps\":[{}]}}", rows.join(","));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn unescapes_systemd_names() {
        assert_eq!(unescape(r"app-brave\x2dorigin@abc.service"), "app-brave-origin@abc.service");
        assert_eq!(unescape(r"trailing\x2"), r"trailing\x2");
    }

    #[test]
    fn launcher_matches_leading_segments() {
        let info = AppInfo { name: "Ghostty".into(), icon: "com.mitchellh.ghostty".into() };
        let idx = Index {
            by_id: HashMap::new(),
            by_alias: HashMap::from([("ghostty".to_string(), info)]),
        };
        assert_eq!(launcher("ghostty-surface-transient", &idx).unwrap().name, "Ghostty");
        assert!(launcher("unknown-thing", &idx).is_none());
    }

    #[test]
    fn escapes_json() {
        assert_eq!(json_str("a\"b\\c\n"), r#""a\"b\\c\u000a""#);
    }
}
