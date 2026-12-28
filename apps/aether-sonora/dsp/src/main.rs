//! Reads raw sound on stdin (32-bit float, little endian) and describes it in numbers.
//!   aether-sonora-dsp viz        stereo 48 kHz -> one line per picture: {"b":[64 bands],"w":[128 samples],"l":[left,right]}
//!   aether-sonora-dsp peaks N    aether -> one line with the outline of the whole track, N values from 0 to 100
use std::io::{self, Read, Write};
const RATE: f32 = 48000.0; const N: usize = 4096; const BANDS: usize = 64; const HOP: usize = 800; // 60 pictures a second

fn fft(re: &mut [f32], im: &mut [f32]) {
    let n = re.len(); let mut j = 0;
    for i in 1..n { let mut b = n >> 1; while j & b != 0 { j ^= b; b >>= 1; } j |= b; if i < j { re.swap(i, j); im.swap(i, j); } }
    let mut len = 2;
    while len <= n {
        let a = -std::f32::consts::TAU / len as f32; let (wr, wi) = (a.cos(), a.sin());
        for s in (0..n).step_by(len) { let (mut cr, mut ci) = (1.0f32, 0.0f32);
            for k in s..s + len / 2 { let h = k + len / 2; let (tr, ti) = (re[h] * cr - im[h] * ci, re[h] * ci + im[h] * cr);
                re[h] = re[k] - tr; im[h] = im[k] - ti; re[k] += tr; im[k] += ti; let t = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = t; } }
        len <<= 1;
    }
}
/// Loudness of each band from 0 to 1: 0 is -72 dB, 1 is full; bands are equally wide to the ear, 32 Hz to 16 kHz
fn bands(x: &[f32]) -> [f32; BANDS] {
    let mut re: Vec<f32> = x.iter().enumerate().map(|(i, v)| v * (0.5 - 0.5 * (std::f32::consts::TAU * i as f32 / (N - 1) as f32).cos())).collect(); let mut im = vec![0.0; N];
    fft(&mut re, &mut im); let mag = |k: usize| (re[k] * re[k] + im[k] * im[k]).sqrt() * 4.0 / N as f32; let edge = |i: usize| 32.0 * (500.0f32).powf(i as f32 / BANDS as f32) * N as f32 / RATE;
    let mut out = [0.0; BANDS];
    for (i, o) in out.iter_mut().enumerate() { let (a, b) = (edge(i), edge(i + 1));
        let top = if b - a < 1.0 { let c = (a + b) / 2.0; let k = c as usize; let f = c - k as f32; mag(k) * (1.0 - f) + mag(k + 1) * f } else { (a.ceil() as usize..=(b as usize).min(N / 2 - 1)).map(mag).fold(0.0, f32::max) };
        let tilt = 3.0 * (i as f32 / BANDS as f32 * 9.0 - 4.5); // music gets quieter towards the top, about 3 dB an octave
        *o = ((20.0 * top.max(1e-7).log10() + tilt + 72.0) / 72.0).clamp(0.0, 1.0); }
    out
}
fn frames(chunk: &[u8]) -> impl Iterator<Item = f32> + '_ { chunk.chunks_exact(4).map(|b| { let v = f32::from_le_bytes([b[0], b[1], b[2], b[3]]); if v.is_finite() { v } else { 0.0 } }) }
fn viz() -> io::Result<()> {
    let (mut i, mut o) = (io::stdin().lock(), io::stdout().lock()); let mut raw = vec![0u8; HOP * 8]; let mut hist = vec![0.0f32; N]; let mut held = [0.0f32; BANDS]; let mut line = String::new();
    loop {
        if let Err(e) = i.read_exact(&mut raw) { return if e.kind() == io::ErrorKind::UnexpectedEof { Ok(()) } else { Err(e) }; }
        let v: Vec<f32> = frames(&raw).collect(); let (mut l, mut r) = (0.0f32, 0.0f32);
        hist.copy_within(HOP.., 0); for (k, p) in v.chunks_exact(2).enumerate() { hist[N - HOP + k] = (p[0] + p[1]) * 0.5; l = l.max(p[0].abs()); r = r.max(p[1].abs()); }
        let now = bands(&hist); for (h, n) in held.iter_mut().zip(now) { *h = if n > *h { *h + (n - *h) * 0.65 } else { (*h - 0.022).max(n) }; } // up fast, down gently
        // The outline starts where it crosses zero upwards, so it stands still instead of running
        let w = &hist[N - 2048..]; let z = (1..1024).find(|&k| w[k - 1] <= 0.0 && w[k] > 0.0).unwrap_or(0);
        line.clear(); line.push_str("{\"type\":\"viz\",\"b\":[");
        for (k, b) in held.iter().enumerate() { if k > 0 { line.push(',') } line.push_str(&format!("{:.3}", b)); }
        line.push_str("],\"w\":["); for k in 0..128 { if k > 0 { line.push(',') } line.push_str(&format!("{:.3}", w[z + k * 8].clamp(-1.0, 1.0))); }
        line.push_str(&format!("],\"l\":[{:.3},{:.3}]}}\n", l.min(1.0), r.min(1.0))); o.write_all(line.as_bytes())?; o.flush()?;
    }
}
fn outline(v: &[f32], n: usize) -> Vec<u32> {
    if v.is_empty() || n == 0 { return vec![0; n]; }
    let e: Vec<f32> = (0..n).map(|i| { let (a, b) = (i * v.len() / n, ((i + 1) * v.len() / n).max(i * v.len() / n + 1).min(v.len())); let s = &v[a.min(b - 1)..b]; (s.iter().map(|x| x * x).sum::<f32>() / s.len() as f32).sqrt() }).collect();
    let top = e.iter().cloned().fold(0.0, f32::max); e.iter().map(|x| if top < 1e-5 { 0 } else { (100.0 * (x / top).powf(0.8)) as u32 }).collect()
}
fn main() -> io::Result<()> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["viz"] => match viz() { Err(e) if e.kind() == io::ErrorKind::BrokenPipe => Ok(()), r => r },
        ["peaks", n] if matches!(n.parse::<usize>(), Ok(1..=4000)) => { let mut b = vec![]; io::stdin().lock().take(400 << 20).read_to_end(&mut b)?; let v: Vec<f32> = frames(&b).collect(); println!("{:?}", outline(&v, n.parse().unwrap())); Ok(()) }
        _ => { eprintln!("aether-sonora-dsp viz | peaks N   (raw 32-bit float sound on stdin)"); std::process::exit(2) }
    }
}
#[cfg(test)]
mod tests { use super::*;
    fn tone(f: f32, a: f32) -> Vec<f32> { (0..N).map(|i| a * (std::f32::consts::TAU * f * i as f32 / RATE).sin()).collect() }
    #[test] fn a_tone_lands_in_its_band() { for f in [60.0f32, 440.0, 1000.0, 8000.0] { let b = bands(&tone(f, 0.5)); let top = (0..BANDS).max_by(|&x, &y| b[x].total_cmp(&b[y])).unwrap(); let want = (f / 32.0).ln() / 500.0f32.ln() * BANDS as f32; assert!((top as f32 + 0.5 - want).abs() < 2.0, "{f}: {top} for {want}"); } }
    #[test] fn silence_is_silent() { assert!(bands(&vec![0.0; N]).iter().all(|&b| b == 0.0)); assert_eq!(outline(&[0.0; 50], 10), vec![0; 10]); }
    #[test] fn louder_is_higher() { let q = bands(&tone(1000.0, 0.01)); let l = bands(&tone(1000.0, 0.1)); let k = (0..BANDS).max_by(|&x, &y| l[x].total_cmp(&l[y])).unwrap(); assert!((l[k] - q[k] - 20.0 / 72.0).abs() < 0.02); }
    #[test] fn outline_follows() { let mut v = vec![0.1f32; 1000]; v.extend(vec![1.0f32; 1000]); let o = outline(&v, 4); assert!(o[0] < 30 && o[3] == 100); assert_eq!(outline(&[0.5; 3], 8).len(), 8); }
}
