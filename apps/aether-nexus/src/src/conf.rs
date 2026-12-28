//! Settings (~/.config/aether-nexus), history and what is used often (~/.local/state/aether-nexus).
use crate::{json::J, obj, util::*};
use std::sync::{Mutex, RwLock};
static CONF: RwLock<Option<J>> = RwLock::new(None);
static STATE: Mutex<Option<J>> = Mutex::new(None);

pub const SOURCES: &[(&str, &str)] = &[("apps", "Applications"), ("windows", "Windows and workspaces"), ("files", "Files and folders"), ("recent", "Recent files"), ("settings", "Settings"), ("commands", "Commands and workflows"), ("processes", "Processes"), ("clipboard", "Clipboard history"), ("bookmarks", "Browser bookmarks"), ("music", "Music library"), ("plugins", "Plugins")];

pub fn defaults() -> J {
    obj! {
        "ai" => obj! {
            "provider" => "anthropic",
            "models" => obj! { "anthropic" => "claude-opus-5-6", "openai" => "", "ollama" => "" },
            "urls" => obj! { "anthropic" => "https://api.anthropic.com", "openai" => "https://api.openai.com/v1", "ollama" => "http://127.0.0.1:11434" },
            "effort" => "medium", "suggest" => true, "save" => true,
        },
        "search" => obj! {
            "sources" => J::Obj(SOURCES.iter().map(|s| (s.0.to_string(), J::Bool(true))).collect()),
            "folders" => vec![J::from("~"), J::from("~/.config")], "history" => true,
            "skip" => ["node_modules", "target", "__pycache__", "venv", "BraveSoftware", "Code - OSS", "discord", "spotify", "Cache", "cache"].iter().map(|s| J::from(*s)).collect::<Vec<_>>(),
        },
        "keys" => obj! { "open" => "SUPER + Space", "close" => "Escape", "run" => "Return", "next" => "Tab", "previous" => "Shift+Tab", "up" => "Up", "down" => "Down", "clear" => "Ctrl+K", "ai" => "Ctrl+L", "details" => "Ctrl+Return", "favourite" => "Ctrl+D", "settings" => "Ctrl+," },
        "aliases" => obj! { "calc" => "calculate", "bt" => "bluetooth", "ps" => "processes", "clip" => "clipboard", "ws" => "workspace", "tr" => "translate" },
        "weather" => obj! { "name" => "", "lat" => 0.0, "lon" => 0.0, "unit" => "celsius" },
        "translate" => obj! { "to" => "en", "via" => "mymemory" },
        "dev" => obj! { "editor" => "code", "terminal" => "kitty", "project" => "~/Projects" },
        "gaming" => obj! { "profile" => "performance", "workspace" => "name:gaming" },
        "look" => obj! { "effects" => "full", "stage" => "object", "icons" => "silver" },
        "plugins" => obj! {}, "trusted" => obj! {},
    }
}
fn merge(a: &mut J, b: &J) { for (k, v) in b.fields() { let open = ["aliases", "plugins", "trusted"].contains(&k.as_str()); if let (J::Obj(_), J::Obj(_), false) = (a.get(k), v, open) { let mut x = a.get(k).clone(); merge(&mut x, v); a.set(k, x) } else if std::mem::discriminant(a.get(k)) == std::mem::discriminant(v) || matches!(a.get(k), J::Null) || matches!(v, J::Bool(_)) && matches!(a.get(k), J::Bool(_)) { a.set(k, v.clone()) } } }
fn file() -> std::path::PathBuf { conf_dir().join("config.json") }
pub fn load() -> Result<(), String> {
    let mut c = defaults(); let t = read(file()); let mut bad = Ok(());
    if !t.trim().is_empty() { match J::parse(&t) { Some(j) => merge(&mut c, &j), None => bad = Err("config.json is not valid JSON; the normal settings are used until it is".to_string()) } }
    *CONF.write().unwrap() = Some(c); bad
}
pub fn all() -> J { CONF.read().unwrap().clone().unwrap_or_else(defaults) }
pub fn at(path: &str) -> J { CONF.read().unwrap().as_ref().map(|c| c.at(path).clone()).unwrap_or(J::Null) }
pub fn text(path: &str) -> String { at(path).str().unwrap_or("").to_string() }
pub fn on(path: &str) -> bool { at(path).bool().unwrap_or(false) }
pub fn source(name: &str) -> bool { on(&format!("search.sources.{name}")) }
pub fn put(path: &str, v: J) -> Result<(), String> {
    let old = read(file()); if !old.trim().is_empty() && J::parse(&old).is_none() { return Err("config.json is not valid JSON. Correct it first, so nothing in it is lost.".into()) }
    let mut g = CONF.write().unwrap(); let c = g.get_or_insert_with(defaults);
    let cur = c.at(path); if !matches!(cur, J::Null) && std::mem::discriminant(cur) != std::mem::discriminant(&v) { return Err(format!("{path}: wrong kind of value")) }
    c.put(path, v); save(&file(), &pretty(c, 0))
}
/// For the parts that are looked up by names that may have dots in them
pub fn put_in(section: &str, key: &str, v: Option<J>) -> Result<(), String> { let mut s = at(section); match v { Some(v) => s.set(key, v), None => s.drop_key(key) } put(section, s) }
pub fn pretty(j: &J, d: usize) -> String {
    let pad = "  ".repeat(d + 1);
    match j {
        J::Obj(o) if !o.is_empty() => format!("{{\n{}\n{}}}", o.iter().map(|(k, v)| format!("{pad}{}: {}", J::from(k.as_str()).text(), pretty(v, d + 1))).collect::<Vec<_>>().join(",\n"), "  ".repeat(d)),
        J::Arr(a) if a.iter().any(|v| matches!(v, J::Obj(_))) => format!("[\n{}\n{}]", a.iter().map(|v| format!("{pad}{}", pretty(v, d + 1))).collect::<Vec<_>>().join(",\n"), "  ".repeat(d)),
        _ => j.text(),
    }
}

// ---- what you use: { used: { id: [count, last time] }, searches: [text], favourites: [item], recent: [item] }
fn with<T>(f: impl FnOnce(&mut J) -> T) -> T { let mut g = STATE.lock().unwrap(); let s = g.get_or_insert_with(|| J::parse(&read(state_dir().join("usage.json"))).filter(|j| matches!(j, J::Obj(_))).unwrap_or_else(|| obj! { "used" => obj!{}, "searches" => vec![], "favourites" => vec![], "recent" => vec![] })); f(s) }
fn keep() { let t = with(|s| s.text()); let _ = save(&state_dir().join("usage.json"), &t); }
pub fn state(k: &str) -> Vec<J> { with(|s| s.get(k).arr().to_vec()) }
/// 0 to 1: how often and how lately
pub fn frecency() -> std::collections::HashMap<String, f64> {
    let t = now(); let w = |n: f64, at: f64| (1.0 - 0.7f64.powf(n)) * 0.5f64.powf((t - at).max(0.0) / 86400.0 / 14.0);
    let mut m: std::collections::HashMap<String, f64> = with(|s| s.get("used").fields().iter().map(|(k, v)| (k.clone(), w(v.arr().first().and_then(J::num).unwrap_or(0.0), v.arr().get(1).and_then(J::num).unwrap_or(0.0)))).collect());
    if on("search.history") { for (id, at, n) in crate::shell::used() { let e = m.entry(format!("app:{id}")).or_insert(0.0); *e = e.max(w(n, at)) } } m
}
/// When this was last used here
pub fn last(id: &str) -> f64 { with(|s| s.get("used").get(id).arr().get(1).and_then(J::num).unwrap_or(0.0)) }
pub fn used(item: &J, query: &str) {
    if !on("search.history") { return }
    let id = item.s("id").to_string(); if id.is_empty() { return }
    let lasting = !["proc", "clip", "win", "do", "run", "ask", "folder", "query", "copy"].contains(&id.split(':').next().unwrap_or(""));
    with(|s| {
        if lasting {
            let n = s.get("used").get(&id).arr().first().and_then(J::num).unwrap_or(0.0); let mut u = s.get("used").clone(); u.set(&id, J::Arr(vec![J::Num(n + 1.0), J::Num(now().floor())]));
            if let J::Obj(o) = &mut u { if o.len() > 400 { o.sort_by(|a, b| b.1.arr()[1].num().partial_cmp(&a.1.arr()[1].num()).unwrap()); o.truncate(300) } } s.set("used", u);
            let mut r: Vec<J> = s.get("recent").arr().iter().filter(|x| x.s("id") != id).cloned().collect(); r.insert(0, slim(item)); r.truncate(12); s.set("recent", J::Arr(r));
        }
        let q = query.trim(); if q.chars().count() > 1 { let mut r: Vec<J> = s.get("searches").arr().iter().filter(|x| x.str() != Some(q)).cloned().collect(); r.insert(0, J::from(crate::redact::tokens(q))); r.truncate(60); s.set("searches", J::Arr(r)); }
    }); keep();
}
pub fn slim(i: &J) -> J { J::Obj(["id", "kind", "title", "sub", "icon", "img"].iter().map(|k| (k.to_string(), J::from(i.s(k)))).collect()) }
/// Pins or unpins; true when pinned now
pub fn favourite(item: &J) -> bool { let id = item.s("id").to_string(); if let Some(a) = id.strip_prefix("app:") { let was = crate::shell::list(&crate::shell::menu(), "favourites").iter().any(|x| x == a); if crate::shell::call("flip", &["favourites", a]).is_ok() { with(|s| { let mut f = s.get("favourites").arr().to_vec(); f.retain(|x| x.s("id") != id); s.set("favourites", J::Arr(f)) }); keep(); nap(120); return !was } } let r = with(|s| { let mut f = s.get("favourites").arr().to_vec(); let was = f.len(); f.retain(|x| x.s("id") != id); let on = f.len() == was; if on { f.push(slim(item)) } s.set("favourites", J::Arr(f)); on }); keep(); r }
pub fn forget(what: &str) { with(|s| { if what == "searches" || what == "all" { s.set("searches", J::Arr(vec![])) } if what == "used" || what == "all" { s.set("used", obj! {}); s.set("recent", J::Arr(vec![])) } }); keep(); }
