//! Screenshots. The screen is grabbed raw first (about 17 ms), so what you choose from is the moment you pressed the key.
use crate::{db, flow, hypr, hypr::Out, media, now, Core};
use image::{imageops, DynamicImage, RgbaImage};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::Arc;
#[derive(Clone)]
pub struct Frame { pub out: Out, pub file: PathBuf }
pub fn grab(core: &Core, id: &str, only: Option<&str>, cursor: bool) -> Result<Vec<Frame>, String> {
    let outs: Vec<Out> = hypr::outputs().into_iter().filter(|o| only.is_none_or(|n| o.name == n)).collect(); if outs.is_empty() { return Err("There is no such screen".into()) }
    let jobs: Vec<_> = outs.into_iter().enumerate().map(|(i, out)| { let file = core.rt.join(format!("{id}-{i}.ppm")); let mut c = Command::new("grim"); if cursor { c.arg("-c"); } c.args(["-s", &out.scale.to_string(), "-t", "ppm", "-o", &out.name]).arg(&file).stderr(Stdio::piped()); (c.spawn(), Frame { out, file }) }).collect();
    let mut l = vec![]; for (p, f) in jobs { let o = p.and_then(|p| p.wait_with_output()).map_err(|e| format!("grim does not start: {e}"))?; if !o.status.success() { return Err(format!("The screen could not be read: {}", String::from_utf8_lossy(&o.stderr).trim())) } l.push(f) } Ok(l)
}
pub fn load(p: &Path) -> Result<DynamicImage, String> { image::ImageReader::open(p).and_then(|r| r.with_guessed_format()).map_err(|e| e.to_string())?.decode().map_err(|e| e.to_string()) }
/// A piece in desktop coordinates; it may lie on more than one screen
pub fn cut(frames: &[Frame], r: [f64; 4]) -> Result<RgbaImage, String> {
    let hit: Vec<&Frame> = frames.iter().filter(|f| { let o = &f.out; r[0] < (o.x + o.w) as f64 && r[0] + r[2] > o.x as f64 && r[1] < (o.y + o.h) as f64 && r[1] + r[3] > o.y as f64 }).collect(); if hit.is_empty() || r[2] < 1.0 || r[3] < 1.0 { return Err("Nothing is selected".into()) }
    let scale = hit.iter().map(|f| f.out.scale).fold(0.0, f64::max); let px = |v: f64| (v * scale).round() as i64; let mut all = RgbaImage::new(px(r[2]).max(1) as u32, px(r[3]).max(1) as u32);
    for f in hit { let mut i = load(&f.file)?.to_rgba8(); if f.out.scale != scale { i = imageops::resize(&i, px(f.out.w as f64) as u32, px(f.out.h as f64) as u32, imageops::FilterType::CatmullRom) } imageops::replace(&mut all, &i, px(f.out.x as f64 - r[0]), px(f.out.y as f64 - r[1])) } Ok(all)
}
pub fn window(core: &Core, id: &str, w: &Value, shadow: bool) -> Result<RgbaImage, String> {
    let f = core.rt.join(format!("{id}-w.png")); let o = Command::new("grim").args(["-T", w["stableId"].as_str().unwrap_or("")]).arg(&f).output().map_err(|e| e.to_string())?;
    if !o.status.success() { return Err(format!("This window cannot be aether-captured: {}", String::from_utf8_lossy(&o.stderr).trim())) } let i = load(&f)?.to_rgba8(); let _ = std::fs::remove_file(&f); if !shadow { return Ok(i) }
    const M: u32 = 56; let (w, h) = i.dimensions(); let mut s = RgbaImage::new(w + 2 * M, h + 2 * M); for (x, y, p) in i.enumerate_pixels() { s.put_pixel(x + M, y + M + 12, image::Rgba([0, 0, 0, (p[3] as f32 * 0.45) as u8])) }
    let mut s = imageops::fast_blur(&s, 18.0); imageops::overlay(&mut s, &i, M as i64, M as i64); Ok(s)
}
pub fn encode(i: &RgbaImage, fmt: &str, q: f64) -> Result<Vec<u8>, String> {
    let mut b = vec![]; let clear = i.pixels().any(|p| p[3] < 255); let e = |e: image::ImageError| e.to_string();
    match fmt {
        "jpeg" => { let mut flat = image::RgbImage::from_pixel(i.width(), i.height(), image::Rgb([255; 3])); for (x, y, p) in i.enumerate_pixels() { let a = p[3] as u32; let f = flat.get_pixel_mut(x, y); for c in 0..3 { f[c] = ((p[c] as u32 * a + 255 * (255 - a)) / 255) as u8 } } image::codecs::jpeg::JpegEncoder::new_with_quality(&mut b, q as u8).encode_image(&flat).map_err(e)? }
        "webp" => { let w = webp::Encoder::from_rgba(i, i.width(), i.height()); b = if q >= 100.0 { w.encode_lossless().to_vec() } else { w.encode(q as f32).to_vec() } }
        _ => { let p = image::codecs::png::PngEncoder::new_with_quality(&mut b, image::codecs::png::CompressionType::Fast, image::codecs::png::FilterType::Adaptive); if clear { i.write_with_encoder(p) } else { DynamicImage::ImageRgba8(i.clone()).to_rgb8().write_with_encoder(p) }.map_err(e)? }
    } Ok(b)
}
pub fn clip(bytes: &[u8]) -> Result<(), String> {
    use std::io::Write; let mut p = Command::new("wl-copy").args(["--type", "image/png"]).stdin(Stdio::piped()).stdout(Stdio::null()).stderr(Stdio::null()).spawn().map_err(|e| format!("wl-copy does not start: {e}"))?;
    p.stdin.take().unwrap().write_all(bytes).map_err(|e| e.to_string())?; if p.wait().is_ok_and(|s| s.success()) { Ok(()) } else { Err("The clipboard did not take the picture".into()) }
}
/// Where the program names in file names and the library come from
pub fn origin(rect: Option<[f64; 4]>, win: Option<&Value>) -> Value {
    let l = hypr::windows(); let mid = rect.map(|r| (r[0] + r[2] / 2.0, r[1] + r[3] / 2.0)); let has = |w: &Value, p: (f64, f64)| { let v = |k: &str, i: usize| w[k][i].as_f64().unwrap_or(0.0); p.0 >= v("at", 0) && p.0 < v("at", 0) + v("size", 0) && p.1 >= v("at", 1) && p.1 < v("at", 1) + v("size", 1) };
    let w = win.cloned().or_else(|| match mid { Some(p) => l.iter().find(|w| has(w, p)).cloned(), None => l.first().cloned() }).unwrap_or(Value::Null); let outs = hypr::outputs();
    let o = mid.and_then(|p| outs.iter().find(|o| p.0 >= o.x as f64 && p.0 < (o.x + o.w) as f64 && p.1 >= o.y as f64 && p.1 < (o.y + o.h) as f64)).or(outs.iter().find(|o| o.focused));
    json!({ "app": w["class"].as_str().unwrap_or("").rsplit('.').next().unwrap_or(""), "title": w["title"].as_str().unwrap_or(""), "display": o.map_or("", |o| &o.name), "workspace": o.map_or("", |o| &o.workspace) })
}
/// Encodes, copies, saves, notes in the library, then runs what you set up for afterwards
pub fn keep(core: &Arc<Core>, img: RgbaImage, from: &Value, action: &str) -> Result<Value, String> {
    let c = core.conf(); let fmt = c["format"].as_str().unwrap_or("png"); let only = action == "copy"; let mut copied = false;
    if only || c["copy"] == true { clip(&encode(&img, "png", 0.0)?)?; copied = true; if only { core.done("Copied", "The screenshot is in the clipboard", None, &[]); return Ok(json!({ "copied": true })) } }
    let bytes = encode(&img, fmt, c["quality"].as_f64().unwrap_or(92.0))?; let mut meta = from.clone(); meta["w"] = json!(img.width()); meta["h"] = json!(img.height()); meta["type"] = json!("Screenshot");
    let path = crate::write_new(&core.shot_dir()?, &crate::name(c["shotName"].as_str().unwrap_or(""), &meta), if fmt == "jpeg" { "jpg" } else { fmt }, &bytes)?;
    let v = json!({ "path": path, "kind": "shot", "created": now(), "w": img.width(), "h": img.height(), "size": bytes.len(), "app": from["app"], "workspace": from["workspace"], "display": from["display"], "hash": media::hash(&DynamicImage::ImageRgba8(img)), "category": media::category(from["app"].as_str().unwrap_or(""), from["title"].as_str().unwrap_or(""), ""), "parent": from["parent"], "edit": from["edit"] });
    let id = { let d = core.db(); db::insert(&d, &v).map_err(|e| e.to_string())? }; core.changed(); let mut r = db::one(&core.db(), id).unwrap_or(Value::Null); r["copied"] = json!(copied);
    match action { "edit" => crate::window(&["editor", &id.to_string()]), "pin" => { crate::pin(core, id)?; } _ => {} }
    core.last(&r); if action != "edit" { core.done("Screenshot saved", &format!("{} × {}{}", v["w"], v["h"], if copied { ", also in the clipboard" } else { "" }), Some(id), &[("edit", "Edit"), ("pin", "Pin"), ("reveal", "Show in folder")]); }
    let (k, on) = (core.clone(), c["ocr"] == true); std::thread::spawn(move || { let _ = media::thumb(&k, id); if on { let _ = media::read(&k, id); } flow::fire(&k, "shot", id) }); Ok(r)
}
pub fn drop_frames(f: &[Frame]) { for f in f { let _ = std::fs::remove_file(&f.file); } }
