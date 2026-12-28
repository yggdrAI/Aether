//! The desktop shell next door: it owns the dock and the layout of the applications (launcher.json), so changes go through it.
use crate::{json::J, util::*};
pub fn menu() -> J { J::parse(&read(xdg_config().join("aether-shell/launcher.json"))).unwrap_or(J::Null) }
pub fn list(j: &J, k: &str) -> Vec<String> { j.get(k).arr().iter().filter_map(|x| x.str().map(String::from)).collect() }
pub fn pinned(id: &str) -> bool { J::parse(&read(xdg_config().join("aether-shell/dock.json"))).is_some_and(|j| list(&j, "pinned").iter().any(|x| x == id)) }
/// When each application was last started from the dock or here: (id, time, how often)
pub fn used() -> Vec<(String, f64, f64)> { let p = state_dir().parent().map(|p| p.join("aether-shell/usage.json")).unwrap_or_default(); J::parse(&read(p)).map(|j| j.get("apps").fields().iter().map(|(k, v)| (k.clone(), v.n("last"), v.n("count"))).collect()).unwrap_or_default() }
pub fn call(what: &str, args: &[&str]) -> Result<(), String> { let mut c = vec!["qs", "-c", "aether", "ipc", "call", "apps", what]; c.extend(args); if env("NEXUS_DRY").is_some() { return launch(&c) } run(&c, None, 2000).map(|_| ()).map_err(|_| "The desktop shell does not answer".into()) }
