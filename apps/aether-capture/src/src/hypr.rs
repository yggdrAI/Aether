//! Questions to Hyprland over its own socket.
use serde_json::Value;
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::time::Duration;
pub fn ask(what: &str) -> Option<String> {
    let p = format!("{}/hypr/{}/.socket.sock", std::env::var("XDG_RUNTIME_DIR").ok()?, std::env::var("HYPRLAND_INSTANCE_SIGNATURE").ok()?);
    let mut s = UnixStream::connect(p).ok()?; let _ = s.set_read_timeout(Some(Duration::from_secs(2))); s.write_all(what.as_bytes()).ok()?;
    let mut t = String::new(); s.read_to_string(&mut t).ok()?; Some(t)
}
pub fn get(what: &str) -> Value { ask(&format!("j/{what}")).and_then(|t| serde_json::from_str(&t).ok()).unwrap_or(Value::Null) }
#[derive(Clone, Debug)]
pub struct Out { pub name: String, pub x: i64, pub y: i64, pub w: i64, pub h: i64, pub scale: f64, pub pw: i64, pub ph: i64, pub focused: bool, pub workspace: String, pub hz: f64 }
/// Screens in the desktop's own coordinates; pw and ph are real pixels
pub fn outputs() -> Vec<Out> {
    get("monitors").as_array().into_iter().flatten().filter(|m| m["disabled"] != true).map(|m| {
        let turned = m["transform"].as_i64().unwrap_or(0) % 2 == 1; let (mut pw, mut ph) = (m["width"].as_i64().unwrap_or(0), m["height"].as_i64().unwrap_or(0)); if turned { std::mem::swap(&mut pw, &mut ph) }
        let scale = m["scale"].as_f64().filter(|s| *s > 0.0).unwrap_or(1.0);
        Out { name: m["name"].as_str().unwrap_or("").into(), x: m["x"].as_i64().unwrap_or(0), y: m["y"].as_i64().unwrap_or(0), w: (pw as f64 / scale).round() as i64, h: (ph as f64 / scale).round() as i64, scale, pw, ph, focused: m["focused"] == true, workspace: m["activeWorkspace"]["name"].as_str().unwrap_or("").into(), hz: m["refreshRate"].as_f64().unwrap_or(60.0) }
    }).collect()
}
/// Windows that can be seen now, the one used last first
pub fn windows() -> Vec<Value> {
    let on: Vec<String> = get("monitors").as_array().into_iter().flatten().flat_map(|m| [m["activeWorkspace"]["name"].clone(), m["specialWorkspace"]["name"].clone()]).filter_map(|v| v.as_str().map(String::from)).filter(|s| !s.is_empty()).collect();
    let mut l: Vec<Value> = get("clients").as_array().cloned().unwrap_or_default().into_iter().filter(|c| c["mapped"] == true && c["hidden"] != true && on.iter().any(|w| c["workspace"]["name"] == w.as_str())).collect();
    l.sort_by_key(|c| (c["floating"] != true, c["focusHistoryID"].as_i64().unwrap_or(99))); l
}
