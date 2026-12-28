//! Just enough JSON: a value, a strict reader with limits, and a writer.
use std::fmt::Write;
#[derive(Clone, Debug, PartialEq)]
pub enum J { Null, Bool(bool), Num(f64), Str(String), Arr(Vec<J>), Obj(Vec<(String, J)>) }
impl J {
    pub fn get(&self, k: &str) -> &J { if let J::Obj(o) = self { for (n, v) in o { if n == k { return v; } } } &J::Null }
    pub fn set(&mut self, k: &str, v: J) { if let J::Obj(o) = self { if let Some(e) = o.iter_mut().find(|e| e.0 == k) { e.1 = v } else { o.push((k.into(), v)) } } }
    pub fn num(&self) -> Option<f64> { if let J::Num(n) = self { Some(*n) } else { None } }
    pub fn bool(&self) -> Option<bool> { if let J::Bool(b) = self { Some(*b) } else { None } }
    pub fn str(&self) -> Option<&str> { if let J::Str(s) = self { Some(s) } else { None } }
    pub fn arr(&self) -> &[J] { if let J::Arr(a) = self { a } else { &[] } }
    pub fn write(&self, o: &mut String) {
        match self {
            J::Null => o.push_str("null"), J::Bool(b) => o.push_str(if *b { "true" } else { "false" }),
            J::Num(n) if !n.is_finite() => o.push_str("null"),
            J::Num(n) => { let r = (n * 1000.0).round() / 1000.0; let _ = write!(o, "{}", if r == 0.0 { 0.0 } else { r }); }
            J::Str(s) => { o.push('"'); for c in s.chars() { match c { '"' => o.push_str("\\\""), '\\' => o.push_str("\\\\"), '\n' => o.push_str("\\n"), c if (c as u32) < 32 => { let _ = write!(o, "\\u{:04x}", c as u32); } c => o.push(c) } } o.push('"'); }
            J::Arr(a) => { o.push('['); for (i, v) in a.iter().enumerate() { if i > 0 { o.push(',') } v.write(o) } o.push(']') }
            J::Obj(a) => { o.push('{'); for (i, (k, v)) in a.iter().enumerate() { if i > 0 { o.push(',') } J::Str(k.clone()).write(o); o.push(':'); v.write(o) } o.push('}') }
        }
    }
    pub fn text(&self) -> String { let mut s = String::new(); self.write(&mut s); s }
    pub fn parse(s: &str) -> Option<J> { let b = s.as_bytes(); let mut p = P { b, i: 0, d: 0 }; let v = p.val()?; p.ws(); if p.i == b.len() { Some(v) } else { None } }
}
impl From<f64> for J { fn from(n: f64) -> J { J::Num(n) } }
impl From<bool> for J { fn from(b: bool) -> J { J::Bool(b) } }
impl From<&str> for J { fn from(s: &str) -> J { J::Str(s.into()) } }
impl From<String> for J { fn from(s: String) -> J { J::Str(s) } }
impl From<Option<f64>> for J { fn from(n: Option<f64>) -> J { n.map_or(J::Null, J::Num) } }
impl From<Vec<J>> for J { fn from(a: Vec<J>) -> J { J::Arr(a) } }
pub fn nums(v: &[f64]) -> J { J::Arr(v.iter().map(|n| J::Num(*n)).collect()) }
#[macro_export]
macro_rules! obj { ($($k:expr => $v:expr),* $(,)?) => { $crate::json::J::Obj(vec![$(($k.to_string(), $crate::json::J::from($v))),*]) } }

struct P<'a> { b: &'a [u8], i: usize, d: usize }
impl P<'_> {
    fn ws(&mut self) { while self.i < self.b.len() && matches!(self.b[self.i], b' ' | b'\n' | b'\t' | b'\r') { self.i += 1 } }
    fn lit(&mut self, s: &str, v: J) -> Option<J> { if self.b[self.i..].starts_with(s.as_bytes()) { self.i += s.len(); Some(v) } else { None } }
    fn val(&mut self) -> Option<J> {
        self.ws(); self.d += 1; if self.d > 32 { return None }
        let r = match *self.b.get(self.i)? {
            b'n' => self.lit("null", J::Null), b't' => self.lit("true", J::Bool(true)), b'f' => self.lit("false", J::Bool(false)), b'"' => self.string().map(J::Str),
            b'[' => { self.i += 1; let mut a = vec![]; self.ws(); if *self.b.get(self.i)? == b']' { self.i += 1; Some(J::Arr(a)) } else { loop { a.push(self.val()?); self.ws(); self.i += 1; match *self.b.get(self.i - 1)? { b',' => {} b']' => break Some(J::Arr(a)), _ => return None } } } }
            b'{' => { self.i += 1; let mut a = vec![]; self.ws(); if *self.b.get(self.i)? == b'}' { self.i += 1; Some(J::Obj(a)) } else { loop { self.ws(); let k = self.string()?; self.ws(); if *self.b.get(self.i)? != b':' { return None } self.i += 1; a.push((k, self.val()?)); self.ws(); self.i += 1; match *self.b.get(self.i - 1)? { b',' => {} b'}' => break Some(J::Obj(a)), _ => return None } } } }
            _ => { let s = self.i; while self.i < self.b.len() && matches!(self.b[self.i], b'0'..=b'9' | b'-' | b'+' | b'.' | b'e' | b'E') { self.i += 1 } std::str::from_utf8(&self.b[s..self.i]).ok()?.parse::<f64>().ok().filter(|n| n.is_finite()).map(J::Num) }
        };
        self.d -= 1; r
    }
    fn string(&mut self) -> Option<String> {
        if *self.b.get(self.i)? != b'"' { return None } self.i += 1; let mut o = vec![];
        loop { let c = *self.b.get(self.i)?; self.i += 1; match c {
            b'"' => return String::from_utf8(o).ok(),
            b'\\' => { let e = *self.b.get(self.i)?; self.i += 1; let ch = match e { b'n' => '\n', b't' => '\t', b'r' => '\r', b'b' | b'f' => ' ', b'u' => { let h = std::str::from_utf8(self.b.get(self.i..self.i + 4)?).ok()?; self.i += 4; char::from_u32(u32::from_str_radix(h, 16).ok()?).unwrap_or('?') } c => c as char }; o.extend(ch.to_string().bytes()) }
            c => o.push(c) } }
    }
}
