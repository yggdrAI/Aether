//! What can be found: read into memory in the background, so that a search never touches the disk.
use crate::{conf, json::J, util::*};
use std::{collections::HashSet, fs, path::{Path, PathBuf}, sync::{atomic::{AtomicBool, Ordering}, Arc, RwLock}};
#[derive(Default, Clone)] pub struct App { pub id: String, pub name: String, pub about: String, pub words: String, pub icon: String, pub class: String, pub cats: String, pub actions: Vec<(String, String)> }
#[derive(Clone)] pub struct File { pub path: String, pub dir: bool, pub time: f64 }
impl File { pub fn name(&self) -> &str { self.path.rsplit('/').next().unwrap_or("") } }
#[derive(Clone)] pub struct Mark { pub title: String, pub url: String, pub folder: String }
#[derive(Default)] pub struct Index { pub apps: Vec<App>, pub files: Vec<File>, pub marks: Vec<Mark>, pub recent: Vec<File>, pub music: Vec<File>, pub bins: Vec<String>, pub at: f64 }
static INDEX: RwLock<Option<Arc<Index>>> = RwLock::new(None);
static BUSY: AtomicBool = AtomicBool::new(false);
pub fn get() -> Arc<Index> { INDEX.read().unwrap().clone().unwrap_or_default() }
/// Reads everything again if it is older than this many seconds
pub fn refresh(older: f64) {
    if now() - get().at < older || BUSY.swap(true, Ordering::SeqCst) { return }
    let files = walk(&conf::at("search.folders").arr().iter().filter_map(|f| f.str().map(full)).collect::<Vec<_>>());
    let i = Index { apps: apps(), marks: marks(), recent: recent(), music: music(&files), files, bins: bins(), at: now() };
    *INDEX.write().unwrap() = Some(Arc::new(i)); BUSY.store(false, Ordering::SeqCst);
}
fn age(m: &fs::Metadata) -> f64 { m.modified().ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map_or(0.0, |d| d.as_secs_f64()) }
fn walk(roots: &[PathBuf]) -> Vec<File> {
    let skip: HashSet<String> = conf::at("search.skip").arr().iter().filter_map(|s| s.str().map(String::from)).collect(); let secret = [".ssh", ".gnupg", "secrets", "keyrings", "kwalletd"];
    let (mut out, mut seen) = (vec![], HashSet::new()); let mut todo: Vec<(PathBuf, u8)> = roots.iter().rev().map(|r| (r.clone(), 0)).collect();
    while let Some((d, deep)) = todo.pop() {
        if !seen.insert(d.clone()) { continue } let Ok(rd) = fs::read_dir(&d) else { continue };
        for e in rd.flatten() {
            let n = e.file_name().to_string_lossy().into_owned(); if n.starts_with('.') || skip.contains(&n) || secret.contains(&n.as_str()) { continue }
            let Ok(m) = e.metadata() else { continue }; let dir = m.is_dir(); let p = e.path();
            out.push(File { path: p.display().to_string(), dir, time: age(&m) }); if out.len() >= 200_000 { return out }
            if dir && deep < 14 { todo.push((p, deep + 1)) } // links to folders are shown but not followed
        }
    } out
}
const TUNES: &[&str] = &["mp3", "flac", "ogg", "opus", "m4a", "wav", "aac", "wma", "aiff"];
fn music(files: &[File]) -> Vec<File> {
    let dir = read(xdg_config().join("user-dirs.dirs")).lines().find_map(|l| l.strip_prefix("XDG_MUSIC_DIR=").map(|v| v.trim_matches('"').replace("$HOME", &home().display().to_string()))).unwrap_or_else(|| home().join("Music").display().to_string());
    files.iter().filter(|f| !f.dir && f.path.starts_with(&dir) && f.path.rsplit('.').next().is_some_and(|e| TUNES.contains(&e.to_lowercase().as_str()))).cloned().collect()
}
/// The one shelf an application stands on, from the categories it names itself
pub fn shelf(cats: &str) -> &'static str { let has = |l: &[&str]| cats.split(';').any(|c| l.contains(&c)); if has(&["Game"]) { "Games" } else if has(&["Development"]) { "Development" } else if has(&["Settings", "PackageManager"]) { "System" } else if has(&["Network", "WebBrowser", "Email", "InstantMessaging"]) { "Internet" } else if has(&["AudioVideo", "Audio", "Video"]) { "Sound and video" } else if has(&["Graphics"]) { "Graphics" } else if has(&["Office", "Education", "Science"]) { "Office and learning" } else if has(&["System"]) { "System" } else if has(&["Utility"]) { "Tools" } else { "Other" } }
fn data_dirs() -> Vec<PathBuf> { let mut v = vec![xdg_data(), xdg_data().join("flatpak/exports/share")]; v.extend(env("XDG_DATA_DIRS").unwrap_or_else(|| "/usr/local/share:/usr/share".into()).split(':').filter(|d| !d.is_empty()).map(PathBuf::from)); v }
fn apps() -> Vec<App> {
    let (mut out, mut seen) = (vec![], HashSet::new()); let desk = env("XDG_CURRENT_DESKTOP").unwrap_or_default();
    fn gather(d: &Path, pre: &str, f: &mut dyn FnMut(String, PathBuf)) { if let Ok(r) = fs::read_dir(d) { for e in r.flatten() { let n = e.file_name().to_string_lossy().into_owned(); let p = e.path(); if p.is_dir() { gather(&p, &format!("{pre}{n}-"), f) } else if let Some(s) = n.strip_suffix(".desktop") { f(format!("{pre}{s}"), p) } } } }
    for d in data_dirs() { gather(&d.join("applications"), "", &mut |id, p| {
        if !seen.insert(id.clone()) { return } let (mut a, mut show, mut sect) = (App { id: id.clone(), ..Default::default() }, true, String::new()); let mut exec = false;
        for l in read(&p).lines() {
            if let Some(s) = l.strip_prefix('[') { sect = s.trim_end_matches(']').into(); continue } let Some((k, v)) = l.split_once('=') else { continue }; let (k, v) = (k.trim(), v.trim());
            if sect == "Desktop Entry" { match k { "Name" => a.name = v.into(), "GenericName" => a.about = v.into(), "Comment" => { if a.about.is_empty() { a.about = v.into() } else { a.words += &format!(" {v}") } } "Keywords" | "Categories" => { if k == "Categories" { a.cats = v.into() } a.words += &format!(" {}", v.replace(';', " ")) } "Icon" => a.icon = v.into(), "StartupWMClass" => a.class = v.to_lowercase(), "Exec" => exec = true, "Type" => show &= v == "Application", "NoDisplay" | "Hidden" => show &= v != "true", "TryExec" => show &= have(v),
                "OnlyShowIn" => show &= v.split(';').any(|x| !x.is_empty() && desk.contains(x)), "NotShowIn" => show &= !v.split(';').any(|x| !x.is_empty() && desk.contains(x)), _ => {} } }
            else if let Some(x) = sect.strip_prefix("Desktop Action ") { if k == "Name" { a.actions.push((x.into(), v.into())) } }
        }
        if show && exec && !a.name.is_empty() { out.push(a) }
    }) } out
}
/// Browsers built on Chromium keep bookmarks as JSON. (Firefox locks its database while it runs, so it is left out.)
fn marks() -> Vec<Mark> {
    fn tree(j: &J, folder: &str, out: &mut Vec<Mark>) { if j.s("type") == "url" { if j.s("url").starts_with("http") { out.push(Mark { title: j.s("name").into(), url: j.s("url").into(), folder: folder.into() }) } } else { for c in j.get("children").arr() { tree(c, if j.s("name").is_empty() { folder } else { j.s("name") }, out) } } }
    let mut out = vec![]; for b in ["BraveSoftware/Brave-Browser", "google-chrome", "chromium", "vivaldi", "microsoft-edge"] { let Ok(r) = fs::read_dir(xdg_config().join(b)) else { continue }; for p in r.flatten() { let f = p.path().join("Bookmarks"); if f.exists() { if let Some(j) = J::parse(&read(f)) { for (_, r) in j.get("roots").fields() { tree(r, "", &mut out) } } } } }
    let mut seen = HashSet::new(); out.retain(|m| seen.insert(m.url.clone())); out
}
fn recent() -> Vec<File> {
    let t = read(xdg_data().join("recently-used.xbel")); let mut out: Vec<File> = t.split("<bookmark ").skip(1).filter_map(|b| { let at = |k: &str| b.split_once(&format!("{k}=\"")).and_then(|x| x.1.split_once('"')).map(|x| x.0); let p = unescape_url(at("href")?.strip_prefix("file://")?).replace("&amp;", "&").replace("&apos;", "'"); let m = fs::metadata(&p).ok()?; Some(File { path: p, dir: m.is_dir(), time: stamp(at("visited").or(at("modified"))?) }) }).collect();
    out.sort_by(|a, b| b.time.total_cmp(&a.time)); out.truncate(200); out
}
/// 2026-12-27T10:00:00.5Z in seconds
fn stamp(s: &str) -> f64 { let n: Vec<f64> = s.split(|c: char| !c.is_ascii_digit()).take(6).filter_map(|x| x.parse().ok()).collect(); if n.len() < 6 { return 0.0 } let (y, m) = if n[1] <= 2.0 { (n[0] - 1.0, n[1] + 12.0) } else { (n[0], n[1]) }; let days = (365.25 * y).floor() + (30.6001 * (m + 1.0)).floor() - (y / 100.0).floor() + (y / 400.0).floor() + n[2] - 719591.0; days * 86400.0 + n[3] * 3600.0 + n[4] * 60.0 + n[5] }
fn bins() -> Vec<String> { let mut s = HashSet::new(); for d in env("PATH").unwrap_or_else(|| "/usr/bin".into()).split(':') { if let Ok(r) = fs::read_dir(d) { s.extend(r.flatten().map(|e| e.file_name().to_string_lossy().into_owned())) } } let mut v: Vec<_> = s.into_iter().collect(); v.sort(); v }

/// Places in the system: name, words, symbol, what opens it
pub fn settings() -> Vec<(String, &'static str, &'static str, Vec<String>)> {
    let b = |n: &str| home().join(".local/bin").join(n).display().to_string(); let mut v: Vec<(String, &'static str, &'static str, Vec<String>)> = vec![];
    let mut add = |t: &str, w: &'static str, i: &'static str, c: &[&str]| v.push((t.into(), w, i, c.iter().map(|x| x.to_string()).collect()));
    let (shell, wall, aether_omen, keys, apps) = (b("aether-shell"), b("aether-wall"), b("aether-omen"), b("aether-keys"), b("aether-apps"));
    if have(&shell) { add("Quick settings", "wifi bluetooth sound network volume control center", "tune", &[&shell, "do", "center"]); add("Power menu", "shutdown restart log out sleep lock session", "power_settings_new", &[&shell, "do", "session"]); add("Lock screen now", "lock", "lock", &[&shell, "do", "lock"]) }
    if have(&wall) { for (t, w, i, p) in [("Wallpapers", "background picture", "wallpaper", "all"), ("Glass and theme", "colours look blur transparency dark light", "blur_on", "glass"), ("Window settings", "tiling float windows", "select_window", "windows"), ("Lock screen settings", "password", "lock_person", "lock"), ("Files settings", "dolphin folders", "folder_managed", "files")] { add(t, w, i, &[&wall, "open", p]) } }
    if have(&aether_omen) { for (t, w, i, p) in [("Processor", "cpu speed", "memory", "processor"), ("Graphics", "gpu nvidia radeon rtx", "developer_board", "graphics"), ("Memory", "ram swap", "memory_alt", "memory"), ("Storage", "disk ssd space", "hard_drive", "storage"), ("Network details", "internet traffic", "lan", "network"), ("Battery health", "power charge", "battery_charging_full", "battery"), ("Temperatures and fans", "heat cooling thermals", "device_thermostat", "thermals"), ("Power profiles", "performance silent balanced", "speed", "profiles"), ("Hardware automation", "automatic battery game", "auto_mode", "automation")] { add(t, w, i, &[&aether_omen, "open", p]) } }
    if have(&keys) { add("Keyboard shortcuts", "keys binds hotkeys", "keyboard", &[&keys, "open", "shortcuts"]) }
    if have(&apps) { for (t, w, i, p) in [("Software updates", "upgrade packages", "deployed_code_update", "updates"), ("Installed applications", "uninstall remove software", "apps", "apps"), ("Install software", "discover store", "explore", "discover"), ("Startup programs", "autostart login", "rocket_launch", "startup"), ("Dock settings", "pins", "dock_to_bottom", "dock")] { add(t, w, i, &[&apps, "open", p]) } }
    v
}
#[cfg(test)] mod t { #[test] fn shelves() { use super::shelf; assert_eq!(shelf("Network;WebBrowser;"), "Internet"); assert_eq!(shelf("System;TerminalEmulator;"), "System"); assert_eq!(shelf("Qt;KDE;Development;Utility;"), "Development"); assert_eq!(shelf(""), "Other") } #[test] fn time() { assert_eq!(super::stamp("1970-01-02T00:00:01Z"), 86401.0); assert_eq!(super::stamp("2026-12-27T00:00:00.123Z"), 1798329600.0); assert_eq!(super::stamp("2024-03-01T00:00:00Z"), 1709251200.0) } }
