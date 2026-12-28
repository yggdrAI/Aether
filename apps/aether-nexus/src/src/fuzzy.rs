//! How well a text fits what was typed: 0 is not at all, 1 is the same.
pub fn score(q: &str, text: &str) -> f64 {
    if q.is_empty() || text.is_empty() { return 0.0 }
    let t = text.to_lowercase(); if q == t { return 1.0 }
    let whole = one(q, &t); if !q.contains(' ') { return whole }
    // Several words may come in any order, but all have to be there
    let (mut sum, mut n) = (0.0, 0.0); for w in q.split_whitespace() { let s = one(w, &t); if s < 0.3 { return whole } sum += s; n += 1.0 }
    whole.max(sum / n * 0.93)
}
fn words(t: &str) -> impl Iterator<Item = &str> { t.split(|c: char| !c.is_alphanumeric()).filter(|w| !w.is_empty()) }
fn one(q: &str, t: &str) -> f64 {
    let (nq, nt) = (q.chars().count() as f64, t.chars().count() as f64); let fill = nq / nt.max(nq);
    if t == q { return 1.0 }
    if t.starts_with(q) { return 0.9 + 0.09 * fill }
    if words(t).any(|w| w.starts_with(q)) { return 0.78 + 0.1 * fill }
    if let Some(i) = t.find(q) { if !t[..i].ends_with(char::is_alphanumeric) { return 0.77 + 0.1 * fill } if nq >= 2.0 { return 0.6 + 0.1 * fill } }
    if nq >= 2.0 { let a: String = words(t).filter_map(|w| w.chars().next()).collect(); if a.starts_with(q) { return 0.72 } }
    if nq >= 4.0 { for w in words(t) { let p: String = w.chars().take(q.chars().count()).collect(); if near(q, &p) || near(q, w) { return 0.52 } } }
    if nq < 3.0 { return 0.0 }
    // Letters in order, the closer together the better
    let c: Vec<char> = t.chars().collect(); let (mut i, mut first, mut starts) = (0, None, 0.0);
    for ch in q.chars() { loop { if i >= c.len() { return 0.0 } i += 1; if c[i - 1] == ch { break } } first.get_or_insert(i - 1); if i == 1 || !c[i - 2].is_alphanumeric() { starts += 1.0 } }
    let tight = nq / (i - first.unwrap_or(0)) as f64; let s = 0.5 * tight + 0.2 * starts / nq; if tight < 0.2 || tight < 0.45 && starts / nq < 0.5 { 0.0 } else { s.min(0.5) }
}
/// One slip: a wrong, missing, extra or swapped letter
fn near(a: &str, b: &str) -> bool {
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect()); if a.len().abs_diff(b.len()) > 1 || a.first() != b.first() { return false }
    let i = a.iter().zip(&b).take_while(|(x, y)| x == y).count(); let (ra, rb) = (&a[i..], &b[i..]);
    if ra.is_empty() || rb.is_empty() { return true }
    ra[1..] == rb[1..] || ra[1..] == *rb || *ra == rb[1..] || ra.len() > 1 && rb.len() > 1 && ra[0] == rb[1] && ra[1] == rb[0] && ra[2..] == rb[2..]
}
#[cfg(test)] mod t { use super::score; #[test] fn order() {
    assert!(score("fire", "Firefox") > score("fire", "Campfire")); assert!(score("vsc", "Visual Studio Code") > 0.6); assert!(score("firfox", "Firefox") > 0.4); assert!(score("dolhpin", "Dolphin") > 0.4);
    assert!(score("studio code", "Visual Studio Code") > 0.7); assert!(score("code studio", "Visual Studio Code") > 0.7); assert_eq!(score("xyz", "Firefox"), 0.0); assert!(score("hyprconf", "hyprland.conf") > 0.3); assert_eq!(score("abc", "a long text with b and then c"), 0.0); } }
