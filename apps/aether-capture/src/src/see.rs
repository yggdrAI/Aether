//! What is on the screen: windows, dialogs, menus and panels from the desktop itself, and the parts inside them from the still picture.
use crate::{hypr, shot::Frame};
use serde_json::{json, Value};
use std::path::Path;

fn n(v: &Value) -> i64 { v.as_f64().unwrap_or(0.0).round() as i64 }
/// Words for the panels of this desktop; others keep their own name
fn panel(ns: &str) -> String {
    let s = ns.strip_prefix("aether-").unwrap_or(ns); match s { "bar" | "bar-over" => "Status bar", "dock" => "Dock", "control" => "Control Center", "center" => "Notifications", "island" => "Dynamic Island", "peek" => "Window preview", "launcher" => "Launcher", "toasts" => "Notification", "auth" => "Password dialog", "osd" => "Level", "overview" => "Window overview", "switcher" => "Window switcher", "snap" => "Snap layouts", x => { let t = x.replace(['-', '_'], " "); let mut c = t.chars(); return c.next().map_or("Panel".into(), |f| f.to_uppercase().collect::<String>() + c.as_str()) } }.into()
}
/// Boxes that touch belong together: a bar with a left and a right half gives two
fn groups(v: &Value) -> Vec<[i64; 4]> {
    let mut l: Vec<[i64; 4]> = v.as_array().into_iter().flatten().map(|r| [n(&r[0]), n(&r[1]), n(&r[0]) + n(&r[2]), n(&r[1]) + n(&r[3])]).collect();
    'again: loop { for i in 0..l.len() { for k in i + 1..l.len() { let (a, b) = (l[i], l[k]); if a[0] <= b[2] + 2 && b[0] <= a[2] + 2 && a[1] <= b[3] + 2 && b[1] <= a[3] + 2 { l[i] = [a[0].min(b[0]), a[1].min(b[1]), a[2].max(b[2]), a[3].max(b[3])]; l.swap_remove(k); continue 'again } } } return l }
}
/// Everything that can be chosen as a whole, the uppermost first
pub fn targets() -> Vec<Value> {
    let see: Value = hypr::ask("aether-capture-see").and_then(|t| serde_json::from_str(&t).ok()).unwrap_or(Value::Null); sort(&see, &hypr::windows(), &hypr::get("layers"), &hypr::outputs().iter().map(|o| [o.x, o.y, o.w, o.h]).collect::<Vec<_>>())
}
fn sort(see: &Value, wins: &[Value], plain: &Value, screens: &[[i64; 4]]) -> Vec<Value> {
    let list = |k: &str| see[k].as_array().cloned().unwrap_or_default(); let (order, pops) = (list("windows"), list("popups"));
    let mut lays = list("layers"); if see["layers"].is_null() { for m in plain.as_object().into_iter().flat_map(|o| o.values()) { for (lv, l) in m["levels"].as_object().into_iter().flatten() { for x in l.as_array().into_iter().flatten() { let mut x = x.clone(); x["level"] = json!(lv.parse::<i64>().unwrap_or(0)); x["name"] = x["namespace"].clone(); lays.push(x) } } } }
    let mut out: Vec<Value> = vec![];
    let menus = |owner: &str, name: &str, out: &mut Vec<Value>| for p in pops.iter().rev().filter(|p| p["owner"] == owner) { let tip = n(&p["h"]) <= 34 && n(&p["w"]) > n(&p["h"]); out.push(json!({ "x": p["x"], "y": p["y"], "w": p["w"], "h": p["h"], "kind": if tip { "tip" } else { "menu" }, "name": name, "id": "" })) };
    let layer = |lv: i64, out: &mut Vec<Value>| for l in lays.iter().rev().filter(|l| n(&l["level"]) == lv && l["covered"] != true) {
        let ns = l["name"].as_str().unwrap_or(""); if ns.contains("wallpaper") || ns.starts_with("aether-capture") || lv == 0 { continue } let name = panel(ns); let mut found = vec![]; menus(ns, &name, &mut found);
        let whole = [n(&l["x"]), n(&l["y"]), n(&l["w"]), n(&l["h"])]; let veil = |r: &[i64; 4]| screens.iter().any(|s| r[2] * r[3] * 100 >= s[2] * s[3] * 90);
        // What takes the pointer is what can be seen; the surface around it is often larger
        let l: Vec<[i64; 4]> = if l["input"].is_array() { groups(&l["input"]).into_iter().map(|g| [whole[0] + g[0], whole[1] + g[1], g[2] - g[0], g[3] - g[1]]).filter(|r| r[2] >= 10 && r[3] >= 10).collect() } else { vec![whole] };
        for r in l { found.push(json!({ "x": r[0], "y": r[1], "w": r[2], "h": r[3], "kind": "panel", "name": name, "id": "", "veil": veil(&r) })) } out.extend(found)
    };
    layer(3, &mut out); layer(2, &mut out);
    let at = |w: &Value| order.iter().position(|o| o["address"] == w["address"]); let mut w: Vec<&Value> = wins.iter().collect();
    if !order.is_empty() { w.sort_by_key(|w| std::cmp::Reverse((w["workspace"]["name"].as_str().is_some_and(|s| s.starts_with("special")), w["pinned"] == true, n(&w["fullscreen"]) > 0, w["floating"] == true, at(w)))) }
    for w in w {
        let o = at(w).map(|i| &order[i]); let (app, title) = (w["class"].as_str().unwrap_or(""), w["title"].as_str().unwrap_or("")); let low = title.to_lowercase(); let portal = app.contains("desktop-portal"); let child = portal || o.is_some_and(|o| o["child"] == true || o["modal"] == true);
        let file = ["open", "open file", "open files", "open folder", "save", "save as", "save file", "select folder", "select file", "choose file"].contains(&low.trim_end_matches(['…', '.'])) || child && ["open", "save", "choose", "select", "import", "export"].iter().any(|s| low.starts_with(s)); let kind = if o.is_some_and(|o| o["bare"] == true) { "menu" } else if file { "file" } else if child || w["xwayland"] == true && w["floating"] == true && low.contains("dialog") { "dialog" } else { "window" };
        menus(w["address"].as_str().unwrap_or("-"), app, &mut out); let full = n(&w["fullscreen"]) > 1; out.push(json!({ "x": w["at"][0], "y": w["at"][1], "w": w["size"][0], "h": w["size"][1], "kind": kind, "name": if title.is_empty() { app } else { title }, "app": app, "id": w["stableId"], "round": if full { json!(0) } else { o.map_or(Value::Null, |o| o["round"].clone()) } }))
    }
    layer(1, &mut out); out
}

struct Pic { w: usize, h: usize, d: Vec<u8> }
impl Pic {
    #[inline(always)] fn at(&self, i: usize) -> [u8; 3] { [self.d[i * 3], self.d[i * 3 + 1], self.d[i * 3 + 2]] }
    fn lum(&self, x: i64, y: i64) -> i32 { let p = self.at(y.clamp(0, self.h as i64 - 1) as usize * self.w + x.clamp(0, self.w as i64 - 1) as usize); (p[0] as i32 * 2 + p[1] as i32 * 5 + p[2] as i32) / 8 }
}
/// grim's own raw format; read directly because it has to be quick
fn read(p: &Path) -> Option<Pic> {
    let mut d = std::fs::read(p).ok()?; let (mut i, mut v) = (2, vec![]); if !d.starts_with(b"P6") { return None }
    while v.len() < 3 { while d.get(i)?.is_ascii_whitespace() { i += 1 } let mut k = 0usize; while d.get(i)?.is_ascii_digit() { k = k * 10 + (d[i] - b'0') as usize; i += 1 } v.push(k) } i += 1; if v[2] != 255 || d.len() < i + v[0] * v[1] * 3 { return None } d.drain(..i); Some(Pic { w: v[0], h: v[1], d })
}
#[inline(always)] fn near(a: [u8; 3], b: [u8; 3]) -> bool { a[0].abs_diff(b[0]) <= 2 && a[1].abs_diff(b[1]) <= 2 && a[2].abs_diff(b[2]) <= 2 }
fn root(t: &mut [u32], mut i: u32) -> u32 { while t[i as usize] != i { t[i as usize] = t[t[i as usize] as usize]; i = t[i as usize] } i }
fn join(t: &mut [u32], a: u32, b: u32) { let (a, b) = (root(t, a), root(t, b)); if a != b { t[a.max(b) as usize] = a.min(b) } }
/// Gives connected pixels the same number; for each number its box and how many pixels it has
fn areas(w: usize, h: usize, same: impl Fn(usize, usize) -> bool) -> (Vec<u32>, Vec<([i64; 4], u32)>) {
    let mut lab = vec![0u32; w * h]; let mut t: Vec<u32> = vec![];
    for y in 0..h { for x in 0..w { let i = y * w + x; let left = x > 0 && same(i, i - 1); let up = y > 0 && same(i, i - w); lab[i] = match (left, up) { (true, true) => { let (a, b) = (lab[i - 1], lab[i - w]); if a != b { join(&mut t, a, b) } a } (true, _) => lab[i - 1], (_, true) => lab[i - w], _ => { t.push(t.len() as u32); t.len() as u32 - 1 } } } }
    let mut name = vec![u32::MAX; t.len()]; let mut l: Vec<([i64; 4], u32)> = vec![]; for i in 0..t.len() as u32 { let r = root(&mut t, i); if name[r as usize] == u32::MAX { name[r as usize] = l.len() as u32; l.push(([i64::MAX, i64::MAX, -1, -1], 0)) } name[i as usize] = name[r as usize]; }
    for y in 0..h { for x in 0..w { let k = &mut lab[y * w + x]; *k = name[*k as usize]; let (b, c) = &mut l[*k as usize]; let (x, y) = (x as i64, y as i64); if x < b[0] { b[0] = x } if y < b[1] { b[1] = y } if x > b[2] { b[2] = x } if y > b[3] { b[3] = y } *c += 1 } } (lab, l)
}
/// Is the edge of this box really drawn on all four sides? Then it is a rectangle and not just a patch. Gives the corner radius.
fn framed(lab: &[u32], w: usize, b: [i64; 4], id: u32, least: f64) -> Option<i64> {
    let is = |x: i64, y: i64| lab[y as usize * w + x as usize] == id; let (bw, bh) = (b[2] - b[0] + 1, b[3] - b[1] + 1); let skip = 26.min(bw / 4).min(bh / 4);
    let side = |k: usize| (0..3).map(|d| { let (a, z) = if k < 2 { (b[0] + skip, b[2] - skip) } else { (b[1] + skip, b[3] - skip) }; let hit = (a..=z).filter(|&p| match k { 0 => is(p, b[1] + d), 1 => is(p, b[3] - d), 2 => is(b[0] + d, p), _ => is(b[2] - d, p) }).count(); hit as f64 / (z - a + 1).max(1) as f64 }).fold(0.0, f64::max);
    let s = [side(0), side(1), side(2), side(3)]; if s.iter().any(|v| *v < least - 0.25) || s.iter().sum::<f64>() / 4.0 < least { return None }
    // Along the diagonal a round corner starts at 0.293 of its radius
    let mut r: Vec<i64> = [(b[0], b[1], 1, 1), (b[2], b[1], -1, 1), (b[0], b[3], 1, -1), (b[2], b[3], -1, -1)].iter().map(|&(x, y, dx, dy)| (0..12.min(bw / 2).min(bh / 2)).find(|d| is(x + dx * d, y + dy * d)).unwrap_or(0)).collect(); r.sort(); Some((r[1] as f64 / 0.293).round().min((bw.min(bh) / 2) as f64) as i64)
}
/// The thin line around a card belongs to it; a soft shadow does not
fn rim(p: &Pic, b: &mut [i64; 4]) {
    for k in 0..4 { let v = |off: i64| -> Option<i32> { let (a, z) = if k < 2 { (b[0], b[2]) } else { (b[1], b[3]) }; let q = (z - a) / 4; let l: Vec<i32> = (0..=12).map(|i| a + q + (z - a - 2 * q) * i / 12).map(|t| match k { 0 => p.lum(t, b[1] - off), 1 => p.lum(t, b[3] + off), 2 => p.lum(b[0] - off, t), _ => p.lum(b[2] + off, t) }).collect(); let (lo, hi) = (*l.iter().min()?, *l.iter().max()?); (hi - lo <= 14).then(|| l.iter().sum::<i32>() / l.len() as i32) };
        if let (Some(one), Some(two), Some(three)) = (v(1), v(2), v(3)) { if (one - two).abs() >= 5 && (one - two).abs() > 2 * (two - three).abs() { match k { 0 => b[1] -= 1, 1 => b[3] += 1, 2 => b[0] -= 1, _ => b[2] += 1 } } } }
    b[0] = b[0].max(0); b[1] = b[1].max(0); b[2] = b[2].min(p.w as i64 - 1); b[3] = b[3].min(p.h as i64 - 1);
}
/// Does it lie above its surroundings, with a soft shadow? Then it is a menu or dialog drawn inside the window.
fn floats(p: &Pic, b: &[i64; 4]) -> bool {
    let (cx, cy) = ((b[0] + b[2]) / 2, (b[1] + b[3]) / 2); let (qx, qy) = ((b[2] - b[0]) / 5, (b[3] - b[1]) / 5); let soft = |f: &dyn Fn(i64, i64) -> (i64, i64)| { let mut good = 0; for t in [-1, 0, 1] { let l: Vec<i32> = [2, 5, 9, 14].iter().map(|d| { let (x, y) = f(t, *d); if x < 0 || y < 0 || x >= p.w as i64 || y >= p.h as i64 { -999 } else { p.lum(x, y) } }).collect(); if l.iter().all(|v| *v >= 0) && l.windows(2).all(|w| w[1] >= w[0]) && l[3] - l[0] >= 4 && l[1] > l[0] && l[2] - l[1] <= 24 && l[2] > l[1] { good += 1 } } good >= 2 };
    [soft(&|t, d| (b[0] - d, cy + t * qy)), soft(&|t, d| (b[2] + d, cy + t * qy)), soft(&|t, d| (cx + t * qx, b[3] + d))].iter().all(|x| *x)
}
/// Rectangles in a picture, in its own pixels: box, radius, whether it floats, whether it is a picture
fn boxes(p: &Pic) -> Vec<([i64; 4], i64, bool, bool)> {
    let (w, h) = (p.w, p.h); let (lab, l) = areas(w, h, |a, b| near(p.at(a), p.at(b))); let mut out = vec![];
    for (id, (b, c)) in l.iter().enumerate() { let (bw, bh) = (b[2] - b[0] + 1, b[3] - b[1] + 1); if *c < 700 || bw < 40 || bh < 22 || (*c as i64) * 100 < bw * bh * 22 { continue } if let Some(r) = framed(&lab, w, *b, id as u32, 0.84) { let mut e = *b; rim(p, &mut e); out.push((e, r, bw >= 90 && bh >= 50 && floats(p, &e), false)) } }
    // Pictures and videos: whatever is not one of the even areas, if it fills a rectangle
    let busy: Vec<bool> = lab.iter().map(|k| l[*k as usize].1 < 3000).collect(); let (lab, l) = areas(w, h, |a, b| busy[a] && busy[b]);
    for (id, (b, c)) in l.iter().enumerate() { let (bw, bh) = (b[2] - b[0] + 1, b[3] - b[1] + 1); if bw < 64 || bh < 64 || (*c as i64) * 100 < bw * bh * 50 { continue } if let Some(r) = framed(&lab, w, *b, id as u32, 0.9) { out.push((*b, r, false, true)) } }
    out
}
/// The parts inside the targets. Each knows the target it belongs to.
pub fn parts(frames: &[Frame], targets: &[Value]) -> Vec<Value> {
    let jobs: Vec<_> = frames.iter().map(|f| { let (file, s, ox, oy) = (f.file.clone(), f.out.scale, f.out.x as f64, f.out.y as f64); std::thread::spawn(move || read(&file).map(|p| boxes(&p)).unwrap_or_default().into_iter().map(|(b, r, up, pic)| ([(b[0] as f64 / s + ox).round() as i64, (b[1] as f64 / s + oy).round() as i64, ((b[2] - b[0] + 1) as f64 / s).round() as i64, ((b[3] - b[1] + 1) as f64 / s).round() as i64], (r as f64 / s).round() as i64, up, pic)).collect::<Vec<_>>()) }).collect();
    let mut all: Vec<_> = jobs.into_iter().flat_map(|j| j.join().unwrap_or_default()).collect(); all.sort_by_key(|(b, ..)| std::cmp::Reverse(b[2] * b[3])); let mut t: Vec<[i64; 4]> = targets.iter().map(|t| [n(&t["x"]), n(&t["y"]), n(&t["w"]), n(&t["h"])]).collect();
    let mut kept: Vec<(usize, [i64; 4])> = vec![]; let mut out = vec![];
    // A panel that grew while opening may still report its first, smaller size: then its edge in the picture counts
    for (o, a) in t.iter_mut().enumerate().filter(|(o, _)| targets[*o]["kind"] == "panel" && targets[*o]["veil"] != true) { let size = a[2] * a[3]; if let Some((b, r, ..)) = all.iter().filter(|(b, ..)| b[0] <= a[0] + 3 && b[1] <= a[1] + 3 && b[0] + b[2] >= a[0] + a[2] - 3 && b[1] + b[3] >= a[1] + a[3] - 3 && b[2] * b[3] * 100 <= size * 135).min_by_key(|(b, ..)| b[2] * b[3]) { *a = *b; out.push(json!({ "fix": o, "x": b[0], "y": b[1], "w": b[2], "h": b[3], "round": r })) } }
    for (b, r, up, pic) in all {
        let (cx, cy) = (b[0] + b[2] / 2, b[1] + b[3] / 2); let Some(o) = t.iter().position(|t| cx >= t[0] && cx < t[0] + t[2] && cy >= t[1] && cy < t[1] + t[3] && b[0] >= t[0] - 2 && b[1] >= t[1] - 2 && b[0] + b[2] <= t[0] + t[2] + 2 && b[1] + b[3] <= t[1] + t[3] + 2) else { continue }; let whole = t[o];
        if b[2] * b[3] * 100 > whole[2] * whole[3] * 93 { continue } if kept.iter().any(|(k, a)| *k == o && (a[0] - b[0]).abs() <= 6 && (a[1] - b[1]).abs() <= 6 && (a[2] - b[2]).abs() <= 10 && (a[3] - b[3]).abs() <= 10) { continue }
        kept.push((o, b)); let veil = targets[o]["veil"] == true; out.push(json!({ "x": b[0], "y": b[1], "w": b[2], "h": b[3], "r": r, "of": o, "kind": if pic { "picture" } else if up { "float" } else { "part" }, "up": up || veil })); if out.len() >= 500 { break }
    } out
}
#[cfg(test)]
mod tests {
    use super::*;
    fn paint(p: &mut Pic, b: [usize; 4], r: f64, c: [u8; 3]) { for y in b[1]..b[1] + b[3] { for x in b[0]..b[0] + b[2] { let (dx, dy) = ((b[0] as f64 + r - x as f64 - 0.5).max(x as f64 + 0.5 - (b[0] + b[2]) as f64 + r).max(0.0), (b[1] as f64 + r - y as f64 - 0.5).max(y as f64 + 0.5 - (b[1] + b[3]) as f64 + r).max(0.0)); if (dx * dx + dy * dy).sqrt() <= r.max(0.001) || dx == 0.0 || dy == 0.0 { let i = (y * p.w + x) * 3; p.d[i..i + 3].copy_from_slice(&c) } } } }
    #[test] fn finds_cards_pictures_and_floating_dialogs() {
        let mut p = Pic { w: 900, h: 700, d: [200u8, 202, 204].repeat(900 * 700) }; paint(&mut p, [40, 40, 240, 150], 14.0, [47, 59, 82]); paint(&mut p, [80, 90, 60, 8], 0.0, [240, 240, 240]);
        for d in (1..=20).rev() { let v = 200 - (21 - d as u8) * 3; paint(&mut p, [400 - d, 300 - d, 300 + 2 * d, 200 + 2 * d], 10.0 + d as f64, [v, v, v]) } paint(&mut p, [400, 300, 300, 200], 10.0, [30, 32, 36]);
        let mut s = 7u32; for y in 420..620 { for x in 60..300 { s = s.wrapping_mul(1664525).wrapping_add(1013904223); let i = (y * 900 + x) * 3; for k in 0..3 { p.d[i + k] = (s >> (8 + k * 8)) as u8 } } }
        let l = boxes(&p); let has = |b: [i64; 4], up: bool, pic: bool| l.iter().find(|(a, _, u, q)| (0..4).all(|i| (a[i] - b[i]).abs() <= 1) && *u == up && *q == pic).map(|x| x.1);
        assert!(has([40, 40, 279, 189], false, false).is_some_and(|r| (10..=18).contains(&r)), "card {l:?}"); assert!(has([400, 300, 699, 499], true, false).is_some(), "dialog {l:?}"); assert!(has([60, 420, 299, 619], false, true).is_some(), "picture {l:?}");
        let f = Frame { out: hypr::Out { name: "T".into(), x: 100, y: 0, w: 900, h: 700, scale: 1.0, pw: 900, ph: 700, focused: true, workspace: "1".into(), hz: 60.0 }, file: std::env::temp_dir().join(format!("see-{}.ppm", std::process::id())) }; std::fs::write(&f.file, [b"P6\n900 700\n255\n".to_vec(), p.d.clone()].concat()).unwrap();
        let got = parts(std::slice::from_ref(&f), &[json!({ "x": 100, "y": 0, "w": 900, "h": 700 })]); let _ = std::fs::remove_file(&f.file); let l = [json!({ "x": 512, "y": 300, "w": 280, "h": 185, "kind": "panel" }), json!({ "x": 100, "y": 0, "w": 900, "h": 700 })]; std::fs::write(&f.file, [b"P6\n900 700\n255\n".to_vec(), p.d.clone()].concat()).unwrap(); let fixed = parts(std::slice::from_ref(&f), &l); let _ = std::fs::remove_file(&f.file); assert!(fixed.iter().any(|g| g["fix"] == 0 && g["x"] == 500 && g["w"] == 300 && g["h"] == 200), "{fixed:?}");
        assert!(got.iter().any(|g| g["x"] == 500 && g["y"] == 300 && g["up"] == true && g["of"] == 0), "{got:?}");
    }
    #[test] fn order_is_what_you_see() {
        let see = json!({ "windows": [{"address":"0xa"},{"address":"0xb"},{"address":"0xc","child":true}], "popups": [{"x":5,"y":5,"w":100,"h":200,"owner":"0xa"},{"x":90,"y":50,"w":100,"h":90,"owner":"0xa"}], "layers": [{"x":0,"y":0,"w":1000,"h":1000,"level":0,"name":"aether-wallpaper","input":null},{"x":100,"y":700,"w":800,"h":300,"level":2,"name":"aether-dock","input":[[300,220,200,40],[300,260,200,40]]},{"x":0,"y":0,"w":1000,"h":1000,"level":3,"name":"aether-control","input":null}] });
        let w = |a: &str, fl: bool, t: &str| json!({ "address": a, "at": [0, 0], "size": [500, 500], "floating": fl, "title": t, "class": "k", "stableId": a, "workspace": { "name": "1" }, "fullscreen": 0 });
        let l = sort(&see, &[w("0xb", true, "B"), w("0xa", false, "A"), w("0xc", true, "Open File")], &Value::Null, &[[0, 0, 1000, 1000]]); let k: Vec<_> = l.iter().map(|t| (t["kind"].as_str().unwrap(), t["name"].as_str().unwrap())).collect();
        assert_eq!(k, [("panel", "Control Center"), ("panel", "Dock"), ("file", "Open File"), ("window", "B"), ("menu", "k"), ("menu", "k"), ("window", "A")]); assert_eq!((l[1]["x"].clone(), l[1]["y"].clone(), l[1]["h"].clone()), (json!(400), json!(920), json!(80))); assert_eq!(l[0]["veil"], true); assert_eq!(l[4]["x"], 90);
    }
}
