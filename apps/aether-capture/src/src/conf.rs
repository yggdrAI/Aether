//! Settings. Every key has a default and a kind; anything else is refused.
use serde_json::{json, Value};
pub enum K { Flag, Num(f64, f64), One(&'static [&'static str]), Text(usize), Dir }
use K::*;
pub fn keys() -> Vec<(&'static str, K, Value)> {
    vec![
        // General
        ("shotDir", Dir, json!("")), ("recDir", Dir, json!("")), ("shotName", Text(120), json!("Screenshot_{date}_{time}")), ("recName", Text(120), json!("Recording_{date}_{time}")),
        ("copy", Flag, json!(true)), ("notify", Flag, json!(true)), ("landing", One(&["overview", "aether-capture", "record", "library"]), json!("overview")),
        // Screenshot
        ("format", One(&["png", "jpeg", "webp"]), json!("png")), ("quality", Num(30.0, 100.0), json!(92)), ("cursor", Flag, json!(false)), ("shadow", Flag, json!(false)), ("delay", Num(0.0, 30.0), json!(0)),
        ("after", One(&["save", "copy", "edit", "pin"]), json!("save")), ("magnifier", Flag, json!(true)), ("quick", Flag, json!(true)), ("dim", Num(0.0, 0.8), json!(0.42)),
        // Recording
        ("preset", One(&["quick", "standard", "smooth", "high", "custom"]), json!("smooth")), ("height", Num(0.0, 4320.0), json!(0)), ("fps", Num(5.0, 165.0), json!(60)), ("encoder", One(&["auto", "h264", "hevc", "av1", "nvenc", "cpu"]), json!("auto")),
        ("rate", One(&["quality", "bitrate"]), json!("quality")), ("level", One(&["medium", "high", "very_high", "ultra"]), json!("high")), ("kbps", Num(500.0, 100000.0), json!(12000)), ("container", One(&["mp4", "mkv", "mov"]), json!("mp4")), ("recCursor", Flag, json!(true)), ("countdown", Num(0.0, 10.0), json!(3)),
        ("system", Flag, json!(true)), ("mic", Flag, json!(false)), ("systemDev", Text(200), json!("default_output")), ("micDev", Text(200), json!("default_input")), ("tracks", Flag, json!(false)), ("audioFormat", One(&["opus", "flac", "wav", "mp3"]), json!("opus")), ("sampleRate", One(&["44100", "48000", "96000"]), json!("48000")), ("channels", One(&["1", "2"]), json!("2")),
        ("toolbar", One(&["auto", "always", "never"]), json!("auto")), ("diskFloor", Num(0.2, 50.0), json!(2)),
        // Shown over the screen while recording
        ("showMouse", Flag, json!(false)), ("showClicks", Flag, json!(false)), ("clickColor", Text(9), json!("#bcd6ff")), ("showKeys", Flag, json!(false)), ("keysAt", One(&["bottom", "top", "left", "right"]), json!("bottom")), ("keysSize", Num(12.0, 48.0), json!(20)), ("keysOnly", Flag, json!(true)),
        // Instant replay
        ("replaySecs", Num(5.0, 600.0), json!(30)), ("replayFps", Num(15.0, 120.0), json!(60)), ("replayHeight", Num(0.0, 2160.0), json!(0)), ("replayKbps", Num(1000.0, 60000.0), json!(12000)), ("replaySystem", Flag, json!(true)), ("replayMic", Flag, json!(false)), ("replayMb", Num(50.0, 4000.0), json!(500)),
        // GIF
        ("gifFps", Num(5.0, 50.0), json!(15)), ("gifWidth", Num(0.0, 1920.0), json!(800)), ("gifQuality", Num(1.0, 100.0), json!(80)), ("gifMax", Num(2.0, 120.0), json!(30)), ("gifFormat", One(&["gif", "webp"]), json!("gif")),
        // Editor
        ("ink", Text(9), json!("#ff5a4f")), ("stroke", Num(1.0, 40.0), json!(4)), ("font", Text(80), json!("Inter")), ("fontSize", Num(8.0, 200.0), json!(28)), ("watermark", Text(120), json!("")), ("redacted", One(&["keep", "delete"]), json!("keep")),
        // Library
        ("ocr", Flag, json!(false)), ("lang", Text(40), json!("")), ("view", One(&["grid", "list"]), json!("grid")), ("keepDays", Num(0.0, 3650.0), json!(0)), ("maxGb", Num(0.0, 2000.0), json!(0)),
        // Look
        ("accent", Text(9), json!("#bcd6ff")), ("motion", Num(0.0, 1.0), json!(1)), ("compact", Flag, json!(false)), ("glass", Num(0.6, 1.0), json!(0.9)),
    ]
}
pub fn check(k: &K, v: &Value) -> bool {
    match k {
        Flag => v.is_boolean(), Num(a, b) => v.as_f64().is_some_and(|n| n >= *a && n <= *b), One(l) => v.as_str().is_some_and(|s| l.contains(&s)),
        Text(n) => v.as_str().is_some_and(|s| s.chars().count() <= *n && !s.contains(['\n', '\0'])),
        Dir => v.as_str().is_some_and(|s| s.is_empty() || s.starts_with('/') && std::path::Path::new(s).is_dir()),
    }
}
/// What a preset means: the most lines the video may have, frames a second
pub fn preset(c: &Value) -> (i64, i64) {
    match c["preset"].as_str().unwrap_or("") { "quick" => (720, 30), "standard" => (1080, 30), "smooth" => (1080, 60), "high" => (1440, 60), _ => (c["height"].as_f64().unwrap_or(0.0) as i64, c["fps"].as_f64().unwrap_or(60.0) as i64) }
}
