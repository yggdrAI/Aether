//! Settings: a fixed list of names, each with its kind and range. Nothing else is accepted, from the file or from a window.
use crate::json::J;
use crate::obj;
pub enum K { Flag(bool), Num(f64, f64, f64), One(&'static [&'static str], &'static str), Names(&'static [&'static str]), Ip, Colour(&'static str), Profile(&'static str), Apps, Custom, Overlay, Overlays }
/// Profiles that are always there: id, power mode of the system, screen rate (0: leave it), effects given up (see power::looks), name
pub const PROFILES: [(&str, &str, f64, f64, &str); 6] = [("extreme", "power-saver", 60.0, 2.0, "Extreme Battery"), ("silent", "power-saver", 0.0, 0.0, "Silent"), ("saver", "power-saver", 60.0, 0.0, "Battery Saver"), ("balanced", "balanced", 0.0, 0.0, "Balanced"), ("performance", "performance", 0.0, 0.0, "Performance"), ("gaming", "performance", 999.0, 0.0, "Gaming")];
pub const POWER: [&str; 3] = ["power-saver", "balanced", "performance"];
pub const PAGES: &[&str] = &["overview", "optimize", "apps", "processes", "performance", "gpu", "memory", "storage", "network", "battery", "startup", "services", "diagnostics", "profiles", "replay", "overlay", "bench", "hologram", "settings"];
const WIDGETS: &[&str] = &["memory", "storage", "network", "battery", "fans", "radeon", "load", "heat"];
const DEV: &[&str] = &["cargo", "rustc", "cc1", "cc1plus", "clang", "ld", "ld.lld", "mold", "ninja", "make", "cmake", "go", "javac", "java", "gradle", "node", "tsc", "webpack", "python3", "docker", "qemu-system-x86_64"];
pub const KEYS: &[(&str, K)] = &[
    ("unplug", K::Flag(false)), ("unplugProfile", K::Profile("saver")),
    ("low", K::Flag(true)), ("lowAt", K::Num(5.0, 50.0, 20.0)), ("saverBright", K::Num(10.0, 100.0, 60.0)), ("extremeBright", K::Num(5.0, 100.0, 30.0)),
    ("awayDim", K::Flag(true)), ("close", K::Flag(true)), ("closeGrace", K::Num(3.0, 120.0, 10.0)), ("closeTray", K::One(&["ask", "complete", "allow"], "ask")), ("apps", K::Apps),
    ("game", K::Flag(false)), ("gameProfile", K::Profile("performance")), ("gameAcOnly", K::Flag(true)), ("steam", K::Flag(true)), ("games", K::Names(&[])), ("gameRecord", K::Flag(false)), ("gameOverlay", K::Flag(false)),
    ("adapt", K::Flag(false)), ("whenGpu", K::Profile("")), ("whenBusy", K::Profile("")), ("whenDev", K::Profile("")), ("whenIdle", K::Profile("")), ("adaptHold", K::Num(5.0, 120.0, 20.0)), ("adaptCool", K::Num(30.0, 600.0, 90.0)), ("adaptIdle", K::Num(1.0, 60.0, 5.0)), ("devApps", K::Names(DEV)), ("custom", K::Custom),
    ("heat", K::Flag(true)), ("cpuMax", K::Num(60.0, 105.0, 98.0)), ("nvMax", K::Num(60.0, 95.0, 85.0)), ("ssdMax", K::Num(45.0, 83.0, 75.0)), ("heatSeconds", K::Num(1.0, 120.0, 15.0)),
    ("drain", K::Flag(true)), ("drainWatts", K::Num(10.0, 90.0, 30.0)),
    ("hog", K::Flag(false)), ("hogCpu", K::Num(5.0, 100.0, 50.0)), ("hogMinutes", K::Num(1.0, 60.0, 5.0)), ("memLow", K::Num(2.0, 40.0, 8.0)), ("noteProfile", K::Flag(true)), ("noteSession", K::Flag(true)),
    ("ping", K::Ip), ("idle", K::Num(2.0, 30.0, 5.0)), ("pace", K::Num(1.0, 5.0, 1.0)), ("procPace", K::Num(1.0, 10.0, 2.0)), ("slowPace", K::Num(15.0, 60.0, 20.0)), ("smartPace", K::Num(10.0, 240.0, 60.0)),
    ("smooth", K::Flag(true)), ("compact", K::Flag(false)), ("window", K::Num(60.0, 86400.0, 300.0)),
    ("aether", K::Flag(false)), ("accent", K::Colour("#bcd6ff")), ("motion", K::Num(0.0, 2.0, 1.0)), ("glass", K::Num(0.3, 1.0, 0.86)), ("grid", K::Flag(true)), ("scan", K::Flag(true)), ("detailed", K::Flag(false)), ("landing", K::One(PAGES, "overview")), ("widgets", K::Names(WIDGETS)), ("openAtLogin", K::Flag(false)),
    ("holoSpin", K::Flag(true)), ("holoDetail", K::Flag(true)), ("holoFlat", K::Flag(false)),
    ("keepDays", K::Num(1.0, 365.0, 30.0)), ("keepMb", K::Num(10.0, 2000.0, 200.0)), ("keepDay", K::Flag(false)), ("exportAs", K::One(&["csv", "aether-omen"], "csv")),
    ("overlay", K::Overlay), ("overlays", K::Overlays), ("diagInternet", K::Flag(false)), ("diagKernel", K::Flag(true)), ("stressCpu", K::Num(80.0, 100.0, 97.0)), ("stressNv", K::Num(70.0, 90.0, 86.0)),
];
fn names(v: &J, most: usize) -> Option<J> { if let J::Arr(a) = v { if a.len() > most { return None } let n: Option<Vec<J>> = a.iter().map(|x| x.str().map(str::trim).filter(|s| !s.is_empty() && s.len() <= 64 && !s.contains(['/', '\\', '\0', '\n'])).map(J::from)).collect(); n.map(J::Arr) } else { None } }
fn colour(v: &J) -> Option<J> { v.str().filter(|s| s.len() == 7 && s.starts_with('#') && s[1..].bytes().all(|b| b.is_ascii_hexdigit())).map(J::from) }
fn label(v: &J) -> Option<String> { let s = crate::rec::clean(v.str()?); if s.is_empty() { None } else { Some(s) } }
pub const OVERLAY: &[(&str, K)] = &[
    ("engine", K::One(&["mangohud", "aether"], "mangohud")), ("layout", K::One(&["compact", "detailed", "graph", "minimal"], "compact")), ("place", K::One(&["top-left", "top-right", "bottom-left", "bottom-right", "top-center", "bottom-center"], "top-left")), ("parts", K::Names(&["fps", "lows", "graph", "cpu", "cpuTemp", "gpu", "gpuTemp", "gpuWatts", "vram", "ram"])),
    ("size", K::Num(10.0, 40.0, 18.0)), ("gap", K::Num(0.0, 12.0, 3.0)), ("margin", K::Num(0.0, 80.0, 14.0)), ("alpha", K::Num(0.2, 1.0, 1.0)), ("back", K::Num(0.0, 1.0, 0.55)), ("round", K::Num(0.0, 24.0, 10.0)), ("border", K::Flag(false)), ("ink", K::Colour("#f5f6f8")), ("accent", K::Colour("#bcd6ff")), ("face", K::One(&["aether", "sans"], "aether")), ("hotkey", K::One(&["Shift_R+F12", "Shift_R+F11", "Shift_L+F12", "Control_L+F12", "Shift_L+F10"], "Shift_R+F12")), ("rate", K::Num(0.5, 5.0, 1.0)),
];
fn table(list: &[(&str, K)], v: &J) -> J { J::Obj(list.iter().map(|(n, k)| (n.to_string(), check(k, v.get(n)).unwrap_or_else(|| normal(k)))).collect()) }
pub fn check(k: &K, v: &J) -> Option<J> {
    match k {
        K::Flag(_) => v.bool().map(J::Bool), K::Num(a, b, _) => v.num().filter(|n| n >= a && n <= b).map(J::Num), K::One(o, _) => v.str().filter(|s| o.contains(s)).map(J::from),
        K::Names(_) => names(v, 60), K::Ip => v.str().filter(|s| s.is_empty() || s.parse::<std::net::Ipv4Addr>().is_ok()).map(J::from), K::Colour(_) => colour(v),
        K::Profile(d) => v.str().filter(|s| PROFILES.iter().any(|p| p.0 == *s) || custom_id(s) || (d.is_empty() && s.is_empty())).map(J::from),
        K::Custom => if let J::Arr(a) = v { if a.len() > 8 { return None } let l: Option<Vec<J>> = a.iter().map(|c| Some(obj! { "id" => c.get("id").str().filter(|s| custom_id(s))?, "name" => label(c.get("name"))?, "power" => c.get("power").str().filter(|p| POWER.contains(p))?, "hz" => c.get("hz").num().filter(|h| [0.0, 60.0, 999.0].contains(h))?, "fx" => c.get("fx").num().filter(|f| [0.0, 1.0, 2.0].contains(f)).unwrap_or(0.0), "bright" => c.get("bright").num().filter(|b| *b == 0.0 || (5.0..=100.0).contains(b)).unwrap_or(0.0) })).collect(); let l = l?; for (i, c) in l.iter().enumerate() { if l[..i].iter().any(|d| d.get("id") == c.get("id")) { return None } } Some(J::Arr(l)) } else { None },
        K::Apps => if let J::Obj(o) = v { if o.len() > 200 { return None } Some(J::Obj(o.iter().filter(|(n, x)| class(n) && x.str().is_some_and(|p| crate::apps::POLICIES.contains(&p))).cloned().collect())) } else { None },
        K::Overlay => if let J::Obj(_) = v { Some(table(OVERLAY, v)) } else { None },
        K::Overlays => if let J::Obj(o) = v { if o.len() > 40 { return None } Some(J::Obj(o.iter().filter(|(n, x)| !n.is_empty() && n.len() <= 64 && !n.contains(['\n', '\0']) && matches!(x, J::Obj(_))).map(|(n, x)| (n.clone(), table(OVERLAY, x))).collect())) } else { None },
    }
}
/// What a program calls its window
pub fn class(n: &str) -> bool { !n.is_empty() && n.len() <= 100 && !n.contains(['\n', '\0', '/']) }
fn custom_id(s: &str) -> bool { s.len() >= 2 && s.len() <= 12 && s.starts_with('c') && s[1..].bytes().all(|b| b.is_ascii_digit()) }
pub fn normal(k: &K) -> J { match k { K::Flag(b) => J::Bool(*b), K::Num(_, _, n) => J::Num(*n), K::One(_, s) | K::Colour(s) | K::Profile(s) => J::from(*s), K::Names(d) => J::Arr(d.iter().map(|s| J::from(*s)).collect()), K::Ip => J::from(""), K::Custom => J::Arr(vec![]), K::Overlay => table(OVERLAY, &J::Null), K::Overlays | K::Apps => J::Obj(vec![]) } }
pub fn load(j: &J) -> J { J::Obj(KEYS.iter().map(|(n, k)| (n.to_string(), check(k, j.get(n)).unwrap_or_else(|| normal(k)))).collect()) }
/// What a profile sets. `hz`, `bright` 0: left as it is; `cap`: only lower the brightness, never raise it
#[derive(Default)]
pub struct Profile { pub power: String, pub hz: f64, pub bright: f64, pub cap: bool, pub fx: f64, pub panel: bool, pub name: String }
pub fn profile(c: &J, id: &str) -> Option<Profile> {
    if let Some(p) = PROFILES.iter().find(|p| p.0 == id) { let key = match id { "saver" => "saverBright", "extreme" => "extremeBright", _ => "" }; return Some(Profile { power: p.1.into(), hz: p.2, bright: c.get(key).num().filter(|b| *b < 100.0).unwrap_or(0.0), cap: true, fx: p.3, panel: id == "extreme", name: p.4.into() }) }
    c.get("custom").arr().iter().find(|x| x.get("id").str() == Some(id)).map(|x| { let n = |k: &str| x.get(k).num().unwrap_or(0.0); Profile { power: x.get("power").str().unwrap_or("balanced").into(), hz: n("hz"), bright: n("bright"), cap: false, fx: n("fx"), panel: false, name: x.get("name").str().unwrap_or(id).into() } })
}
/// The same for the window, so that a card shows what really is set and not a second description of it
pub fn sets(c: &J) -> J { let own: Vec<String> = c.get("custom").arr().iter().filter_map(|x| x.get("id").str().map(String::from)).collect(); J::Obj(PROFILES.iter().map(|p| p.0.to_string()).chain(own).filter_map(|id| { let p = profile(c, &id)?; Some((id, obj! { "power" => p.power, "hz" => p.hz, "bright" => p.bright, "cap" => p.cap, "fx" => p.fx, "panel" => p.panel })) }).collect()) }
pub fn overlay(c: &J, game: &str) -> J { let o = c.get("overlays").get(game); if *o == J::Null { c.get("overlay").clone() } else { o.clone() } }
#[cfg(test)]
mod tests { use super::*;
    #[test] fn only_known_values() { let j = J::parse(r#"{"cpuMax":500,"evil":"x","games":["a/b"],"unplugProfile":"turbo","ping":"8.8.8.8; rm","idle":3}"#).unwrap(); let c = load(&j); assert_eq!(c.get("cpuMax").num(), Some(98.0)); assert_eq!(c.get("evil"), &J::Null); assert!(c.get("games").arr().is_empty()); assert_eq!(c.get("unplugProfile").str(), Some("saver")); assert_eq!(c.get("ping").str(), Some("")); assert_eq!(c.get("idle").num(), Some(3.0)); }
    #[test] fn old_settings_stay() { let j = J::parse(r#"{"gameProfile":"balanced","smooth":false,"window":900,"games":["cs2"]}"#).unwrap(); let c = load(&j); assert_eq!(c.get("gameProfile").str(), Some("balanced")); assert_eq!(c.get("smooth").bool(), Some(false)); assert_eq!(c.get("window").num(), Some(900.0)); assert_eq!(c.get("games").arr().len(), 1); }
    #[test] fn own_profiles() { let k = K::Custom; let ok = J::parse(r#"[{"id":"c1","name":"Night","power":"power-saver","hz":60,"bright":30}]"#).unwrap(); let v = check(&k, &ok).unwrap(); let c = J::Obj(vec![("custom".into(), v)]); let p = profile(&c, "c1").unwrap(); assert_eq!((p.power.as_str(), p.hz, p.bright, p.cap, p.name.as_str()), ("power-saver", 60.0, 30.0, false, "Night")); for bad in [r#"[{"id":"x;","name":"a","power":"balanced","hz":0}]"#, r#"[{"id":"c1","name":"a","power":"turbo","hz":0}]"#, r#"[{"id":"c1","name":"a","power":"balanced","hz":500}]"#] { assert!(check(&k, &J::parse(bad).unwrap()).is_none(), "{bad}") } assert!(profile(&c, "c2").is_none()); }
    #[test] fn built_in_profiles() { let c = load(&J::Null); for p in PROFILES { let x = profile(&c, p.0).unwrap(); assert!(POWER.contains(&x.power.as_str())) } let e = profile(&c, "extreme").unwrap(); assert!(e.panel && e.cap && e.fx == 2.0 && e.bright == 30.0); assert_eq!(profile(&c, "balanced").unwrap().bright, 0.0); }
    #[test] fn app_choices() { let c = load(&J::parse(r#"{"apps":{"discord":"complete","x/y":"allow","z":"destroy"}}"#).unwrap()); assert_eq!(c.get("apps").get("discord").str(), Some("complete")); assert_eq!(c.get("apps").get("x/y"), &J::Null); assert_eq!(c.get("apps").get("z"), &J::Null); }
}
