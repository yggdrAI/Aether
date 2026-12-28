//! A calculator: + - * / % ^ ( ), functions, "15% of 80", hex and binary. Units are left to qalc.
struct P<'a> { s: &'a [u8], i: usize, d: usize }
pub fn eval(t: &str) -> Option<f64> {
    let t = t.trim().trim_end_matches('=').to_lowercase().replace('×', "*").replace('÷', "/").replace('−', "-").replace("**", "^").replace(" of ", "*").replace('π', "pi").replace('√', "sqrt");
    if t.len() > 300 { return None } let mut p = P { s: t.as_bytes(), i: 0, d: 0 }; let v = p.sum()?; p.ws(); if p.i == p.s.len() && v.is_finite() { Some(v) } else { None }
}
/// Only things that look like sums, so that "7" or "pi" do not turn up as results
pub fn looks(t: &str) -> bool { let t = t.trim(); t.chars().any(|c| c.is_ascii_digit()) && (t.char_indices().any(|(i, c)| i > 0 && "+-*/^%×÷".contains(c)) || t.contains('(')) && eval(t).is_some() }
pub fn show(v: f64) -> String {
    if v != 0.0 && (v.abs() >= 1e15 || v.abs() < 1e-6) { return format!("{v:e}") }
    let mut s = format!("{:.*}", (12 - v.abs().max(1.0).log10() as i32).clamp(0, 10) as usize, v); if s.contains('.') { s = s.trim_end_matches('0').trim_end_matches('.').into() } if s == "-0" { "0".into() } else { s }
}
impl P<'_> {
    fn ws(&mut self) { while self.s.get(self.i) == Some(&b' ') { self.i += 1 } }
    fn eat(&mut self, c: u8) -> bool { self.ws(); if self.s.get(self.i) == Some(&c) { self.i += 1; true } else { false } }
    fn sum(&mut self) -> Option<f64> { self.d += 1; if self.d > 40 { return None } let mut v = self.product()?.0; loop { let add = if self.eat(b'+') { 1.0 } else if self.eat(b'-') { -1.0 } else { break }; let (r, pc) = self.product()?; v += add * if pc { v * r } else { r } } self.d -= 1; Some(v) } // 80 + 10% is 88
    fn product(&mut self) -> Option<(f64, bool)> { let (mut v, mut pc) = self.unary()?; loop { if self.eat(b'*') { v *= self.unary()?.0; pc = false } else if self.eat(b'/') { v /= self.unary()?.0; pc = false } else if self.s[self.i..].starts_with(b"mod ") { self.i += 4; v %= self.unary()?.0; pc = false } else { break } } Some((v, pc)) }
    fn unary(&mut self) -> Option<(f64, bool)> { self.d += 1; if self.d > 60 { return None } let r = if self.eat(b'-') { let (v, p) = self.unary()?; (-v, p) } else { self.eat(b'+'); self.power()? }; self.d -= 1; Some(r) }
    fn power(&mut self) -> Option<(f64, bool)> { let mut v = self.atom()?; if self.eat(b'!') { if v < 0.0 || v > 170.0 || v.fract() != 0.0 { return None } v = (1..=v as u64).map(|n| n as f64).product() } if self.eat(b'^') { return Some((v.powf(self.unary()?.0), false)) } self.ws();
        if self.s.get(self.i) == Some(&b'%') { let mut n = self.i + 1; while self.s.get(n) == Some(&b' ') { n += 1 } if self.s.get(n).map_or(true, |c| b"+-*/)".contains(c)) { self.i += 1; return Some((v / 100.0, true)) } self.i += 1; return Some((v % self.unary()?.0, false)) } Some((v, false)) }
    fn atom(&mut self) -> Option<f64> {
        self.ws(); if self.eat(b'(') { let v = self.sum()?; return self.eat(b')').then_some(v) }
        let a = self.i; let hex = self.s[a..].starts_with(b"0x"); let bin = self.s[a..].starts_with(b"0b");
        if hex || bin { self.i += 2; while self.s.get(self.i).is_some_and(u8::is_ascii_hexdigit) { self.i += 1 } return u64::from_str_radix(std::str::from_utf8(&self.s[a + 2..self.i]).ok()?, if hex { 16 } else { 2 }).ok().map(|n| n as f64) }
        while self.s.get(self.i).is_some_and(|c| c.is_ascii_digit() || *c == b'.' || *c == b'_' || *c == b',' && self.s.get(self.i + 1..self.i + 4).is_some_and(|d| d.iter().all(u8::is_ascii_digit))) { self.i += 1 }
        if self.i > a { if self.s.get(self.i) == Some(&b'e') && self.s.get(self.i + 1).is_some_and(|c| c.is_ascii_digit() || b"+-".contains(c)) { self.i += 2; while self.s.get(self.i).is_some_and(u8::is_ascii_digit) { self.i += 1 } } return std::str::from_utf8(&self.s[a..self.i]).ok()?.replace([',', '_'], "").parse().ok() }
        while self.s.get(self.i).is_some_and(u8::is_ascii_alphabetic) { self.i += 1 } if self.s.get(a..self.i) == Some(b"log") { while self.s.get(self.i).is_some_and(u8::is_ascii_digit) { self.i += 1 } }
        let name = std::str::from_utf8(&self.s[a..self.i]).ok()?.to_string(); match name.as_str() { "pi" => return Some(std::f64::consts::PI), "e" => return Some(std::f64::consts::E), "tau" => return Some(std::f64::consts::TAU), "" => return None, _ => {} }
        if !self.eat(b'(') { return None } let v = self.sum()?; if !self.eat(b')') { return None }
        Some(match name.as_str() { "sqrt" => v.sqrt(), "cbrt" => v.cbrt(), "sin" => v.sin(), "cos" => v.cos(), "tan" => v.tan(), "asin" => v.asin(), "acos" => v.acos(), "atan" => v.atan(), "ln" => v.ln(), "log" | "log10" => v.log10(), "log2" => v.log2(), "exp" => v.exp(), "abs" => v.abs(), "round" => v.round(), "floor" => v.floor(), "ceil" => v.ceil(), _ => return None })
    }
}
#[cfg(test)] mod t { use super::*; #[test] fn sums() { for (a, b) in [("2+3*4", 14.0), ("(2+3)*4", 20.0), ("2^3^2", 512.0), ("-2^2", -4.0), ("80+10%", 88.0), ("15% of 80", 12.0), ("17 % 5", 2.0), ("sqrt(16)+1", 5.0), ("0xff+1", 256.0), ("1,000*2", 2000.0), ("5!", 120.0), ("1.5e3/3", 500.0), ("log2(8)", 3.0)] { assert_eq!(eval(a), Some(b), "{a}") } for a in ["2+", "rm -rf", "1/0", "(((", ""] { assert_eq!(eval(a), None, "{a}") } assert_eq!(show(eval("0.1+0.2").unwrap()), "0.3"); assert!(!looks("7")); assert!(looks("2+2")); assert_eq!(show(1e6), "1000000"); } }
