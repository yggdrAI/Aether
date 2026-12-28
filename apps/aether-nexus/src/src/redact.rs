//! Takes secrets and personal details out of text before it may go to a language model or into a history file.
//! It would rather hide too much than too little. No filter finds everything, so the window also shows
//! what is about to be sent.
use crate::util::{home, read};

const HID: &str = "[hidden]";
/// Parts of names whose value is a secret: MY_API_KEY, db-password, authToken
const NAMES: &[&str] = &[
    "secret", "token", "passw", "passphrase", "apikey", "api_key", "api-key", "access_key", "_key", "-key", "private", "credential", "auth", "cookie", "session_id", "sessionid", "psk", "signature",
];
/// The same, but only when it is the whole name
const WHOLE: &[&str] = &["pass", "pin", "otp", "pwd_hash", "key"];
/// How the keys of well-known services begin
const STARTS: &[&str] = &[
    "sk-", "sk_live_", "sk_test_", "pk_live_", "rk_live_", "whsec_", "ghp_", "gho_", "ghs_", "ghu_", "ghr_", "github_pat_", "glpat-", "xoxb-", "xoxp-", "xoxa-", "xoxs-", "xapp-", "AKIA", "ASIA", "AIza", "ya29.", "hf_", "npm_", "pypi-",
    "eyJ", "SG.", "dop_v1_", "AGE-SECRET-KEY-",
];

/// Only things that are clearly keys. Light enough for what you type yourself.
pub fn tokens(t: &str) -> String {
    let mut out = String::with_capacity(t.len());
    let mut word = String::new();
    for c in t.chars() {
        if c.is_ascii_alphanumeric() || "_-.+/=".contains(c) {
            word.push(c);
        } else {
            put(&mut word, &mut out);
            out.push(c);
        }
    }
    put(&mut word, &mut out);
    out
}
fn put(word: &mut String, out: &mut String) {
    if known(word) || dense(word) { out.push_str(HID) } else { out.push_str(word) }
    word.clear();
}
fn known(w: &str) -> bool {
    STARTS.iter().any(|s| w.match_indices(s).any(|(i, _)| w.len() - i >= 16 && (i == 0 || !w.as_bytes()[i - 1].is_ascii_alphanumeric())))
}
/// A long run of mixed letters and digits, as keys are. Paths, hashes and ordinary words are not.
fn dense(w: &str) -> bool {
    let w = w.trim_matches(['.', '=', '-']);
    let digits = w.chars().filter(char::is_ascii_digit).count();
    w.len() >= 32
        && !w.starts_with('/')
        && !w.chars().all(|c| c.is_ascii_hexdigit() || c == '-')
        && digits >= 4
        && w.chars().any(|c| c.is_ascii_lowercase())
        && w.chars().any(|c| c.is_ascii_uppercase())
        && w.split(['-', '_', '.', '/']).map(str::len).max().unwrap_or(0) >= 20
}

/// For everything the program collects itself: settings files, logs, output of commands
pub fn all(t: &str) -> String {
    let me = home().display().to_string();
    let user = me.rsplit('/').next().unwrap_or("").to_string();
    let host = read("/proc/sys/kernel/hostname").trim().to_string();
    // Values of this program's own environment that have a secret's name
    let own: Vec<String> = std::env::vars()
        .filter(|(k, v)| v.len() >= 8 && !v.starts_with('/') && secret_name(&k.to_ascii_lowercase()))
        .map(|x| x.1)
        .collect();
    scrub(t, &me, &user, &host, &own)
}
fn secret_name(low: &str) -> bool { WHOLE.contains(&low) || NAMES.iter().any(|n| low.contains(n)) }

fn scrub(t: &str, me: &str, user: &str, host: &str, own: &[String]) -> String {
    let mut out: Vec<String> = vec![];
    let mut block = false; // inside -----BEGIN PRIVATE KEY-----
    for line in t.lines() {
        if line.contains("-----BEGIN") && line.contains("PRIVATE") {
            block = true;
            out.push("[hidden key]".into());
        }
        if block {
            block = !line.contains("-----END"); // with no end, everything after it stays hidden
            continue;
        }
        let mut l = line.to_string();
        for v in own { l = l.replace(v.as_str(), HID) }
        l = tokens(&pairs(&logins(&l)));
        if me.len() > 1 { l = l.replace(me, "~") }
        if user.len() > 2 { l = swap(&l, user, "user") }
        if host.len() > 2 { l = swap(&l, host, "computer") }
        out.push(addresses(&l));
    }
    let mut o = out.join("\n");
    if t.ends_with('\n') { o.push('\n') }
    o
}

/// NAME=value, "name": "value", name: several words, --password value, -u name:value
fn pairs(l: &str) -> String {
    let low = l.to_ascii_lowercase(); // the same length as l, so positions fit both
    let b = low.as_bytes();
    let in_name = |c: u8| c.is_ascii_alphanumeric() || c == b'_' || c == b'-';
    let mut cuts: Vec<(usize, usize)> = vec![];
    let mut i = 0;
    while i < b.len() {
        if !in_name(b[i]) {
            i += 1;
            continue;
        }
        let a = i;
        while i < b.len() && in_name(b[i]) { i += 1 }
        let name = &low[a..i];
        let flag = name.starts_with("--");
        let bare = name.trim_start_matches('-');
        let login = name == "-u" && (low.contains("curl") || low.contains("wget"));
        if !login && !secret_name(bare) { continue }

        // From the name to its value
        let mut v = i;
        while v < b.len() && b"\"' \t".contains(&b[v]) { v += 1 }
        let sign = b.get(v).copied().filter(|c| *c == b'=' || *c == b':');
        if sign.is_some() { v += 1 } else if !(flag || login) || v == i { continue }
        let spaced = b.get(v) == Some(&b' ') || b.get(v) == Some(&b'\t');
        while v < b.len() && (b[v] == b' ' || b[v] == b'\t' || b[v] == b'=' || b[v] == b'>') { v += 1 }
        let quote = b.get(v).copied().filter(|c| *c == b'"' || *c == b'\'');
        let end = if let Some(q) = quote {
            v += 1;
            let mut z = v;
            while z < b.len() && b[z] != q { z += if b[z] == b'\\' { 2 } else { 1 } }
            z.min(b.len())
        } else if spaced && sign.is_some() {
            b.len() // "password: correct horse battery" has no end but the line's
        } else {
            (v..b.len()).find(|z| b"\"', ;&\t".contains(&b[*z])).unwrap_or(b.len())
        };
        let value = low[..end].get(v..).unwrap_or("").trim();
        if value.len() >= 3 && !["true", "false", "null", "none", "nil", "yes", "{", "[", "function"].contains(&value) && l.is_char_boundary(end) {
            cuts.push((v, end));
            i = end;
        }
    }
    let (mut out, mut at) = (String::new(), 0);
    for (a, z) in cuts {
        out.push_str(&l[at..a]);
        out.push_str(HID);
        at = z;
    }
    out + &l[at..]
}

/// https://name:password@host
fn logins(l: &str) -> String {
    let (mut out, mut rest) = (String::new(), l);
    while let Some(i) = rest.find("://") {
        let (a, b) = rest.split_at(i + 3);
        out.push_str(a);
        let end = b.find(|c: char| c.is_whitespace() || "/\"'<>".contains(c)).unwrap_or(b.len());
        rest = match b[..end].rfind('@') {
            Some(at) => { out.push_str(HID); &b[at..] }
            None => b,
        };
    }
    out + rest
}

/// Replaces a word where it stands alone
fn swap(l: &str, w: &str, by: &str) -> String {
    let (mut out, mut at) = (String::new(), 0);
    for (i, _) in l.match_indices(w) {
        let z = i + w.len();
        let joined = l[..i].chars().next_back().is_some_and(char::is_alphanumeric) || l[z..].chars().next().is_some_and(char::is_alphanumeric);
        out.push_str(&l[at..i]);
        out.push_str(if joined { w } else { by });
        at = z;
    }
    out + &l[at..]
}

/// Mail addresses, and hardware addresses of network and Bluetooth devices
fn addresses(l: &str) -> String {
    let ends = |c: char| c.is_whitespace() || "\"'<>(),;[]=/".contains(c);
    l.split_inclusive(ends)
        .map(|p| {
            let core = p.trim_end_matches(|c: char| ends(c) || c == '.' || c == ':');
            let tail = &p[core.len()..];
            if hardware(core) { format!("[hardware address]{tail}") } else if mail(core) { format!("[e-mail]{tail}") } else { p.to_string() }
        })
        .collect()
}
fn hardware(s: &str) -> bool {
    [':', '-', '_'].iter().any(|sep| { let p: Vec<&str> = s.trim_start_matches("dev_").split(*sep).collect(); p.len() == 6 && p.iter().all(|x| x.len() == 2 && x.chars().all(|c| c.is_ascii_hexdigit())) })
}
fn mail(s: &str) -> bool {
    let Some((name, host)) = s.trim_start_matches("mailto:").split_once('@') else { return false };
    let last = host.rsplit('.').next().unwrap_or("");
    // user@1000.service and package@1.2 are not mail addresses
    !name.is_empty() && !name.contains('/') && host.contains('.') && !host.contains(['@', '/']) && last.len() > 1 && last.chars().all(|c| c.is_ascii_alphabetic()) && !["service", "socket", "timer", "slice", "scope", "mount", "target"].contains(&last)
}

// The keys below are made up.
#[cfg(test)]
mod tests {
    use super::*;
    fn clean(t: &str) -> String { scrub(t, "/home/robin", "robin", "tower", &["env-value-77".to_string()]) }
    #[test]
    fn hides_named_secrets() {
        for s in [
            "OPENAI_API_KEY=hunter2x", "export GITHUB_TOKEN=\"hunter2x and more\"", "{\"password\": \"hunter2x\"}", "{\"a\":1,\"client_secret\":\"hunter2x\",\"b\":2}", "Authorization: Bearer hunter2x", "authorization: Basic hunter2x",
            "curl --token hunter2x https://a.example", "curl --password=hunter2x", "curl -u robin:hunter2x https://a.example", "psk=hunter2x", "password: correct horse hunter2x", "db_password = 'it is hunter2x'", "GET /x?access_token=hunter2x&page=2",
            "https://me:hunter2x@host.example/x", "postgres://u:hunter2x@db/x", "PASS=hunter2x", "\"esc\\\"aped_token\": \"a\\\"hunter2x\"", "Set-Cookie: id=hunter2x; Path=/", "encryption_key: hunter2x", "é password=hunter2x",
        ] {
            let r = clean(s);
            assert!(r.contains(HID) && !r.contains("hunter2x"), "{s}\n-> {r}");
        }
    }
    #[test]
    fn hides_known_keys_anywhere() {
        for k in ["sk-ant-api03-MADEUPmadeup0123456789", "sk-proj-MADEUPmadeup0123456789", "ghp_MADEUPmadeup0123456789", "github_pat_MADEUPmadeup0123456789", "AKIAMADEUPMADEUP0123", "AIzaMADEUPmadeup0123456789", "xoxb-0123456789-MADEUPmadeup", "eyJMADEUPmadeup.eyJMADEUPmadeup.MADEUPmadeup0", "q7Rk29LmXz81VbNc54TyUi03PoAs67DfGh"] {
            for s in [k.to_string(), format!("it said {k} there"), format!("x={k}"), format!("(\"{k}\")"), format!("url/?a={k}&b=1")] {
                assert!(!tokens(&s).contains(k), "{s}\n-> {}", tokens(&s));
                assert!(!clean(&s).contains(k), "{s}\n-> {}", clean(&s));
            }
        }
    }
    #[test]
    fn hides_key_blocks() {
        let r = clean("before\n-----BEGIN OPENSSH PRIVATE KEY-----\nbWFkZXVw\n-----END OPENSSH PRIVATE KEY-----\nafter");
        assert_eq!(r, "before\n[hidden key]\nafter");
        assert!(!clean("-----BEGIN PRIVATE KEY-----\nbWFkZXVw").contains("bWFk"));
    }
    #[test]
    fn hides_personal_details() {
        assert_eq!(clean("/home/robin/x by robin on tower"), "~/x by user on computer");
        assert_eq!(clean("robinson towers"), "robinson towers");
        assert_eq!(clean("write to me.x@mail.example.org."), "write to [e-mail].");
        assert_eq!(clean("dev aa:bb:cc:dd:ee:ff up"), "dev [hardware address] up");
        assert!(!clean("/org/bluez/hci0/dev_AA_BB_CC_DD_EE_FF/x").contains("BB_CC"));
        assert!(!clean("it is env-value-77 here").contains("env-value"));
    }
    #[test]
    fn keeps_what_is_harmless() {
        for s in [
            "the author wrote it", "blur = { enabled = true, size = 6 }", "/usr/lib/hyprland/plugins/something/very/long/Path1234567890Abc.so", "commit 11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947", "error: no such file", "tokens are counted", "user@1000.service started",
            "hl.bind(\"SUPER + Q\", hl.dsp.window.close())", "a task-force-of-many-people-is-here", "auth = true", "", "\n", "ends with a line\n",
        ] {
            assert_eq!(clean(s), s);
        }
    }
    #[test]
    fn twice_is_the_same_as_once() {
        for s in ["password=hunter2x", "https://me:pw@host.example", "/home/robin", "token: a b c"] { assert_eq!(clean(&clean(s)), clean(s)) }
    }
    #[test]
    fn strange_text_is_survived() { for s in ["password", "password=", "password:\"", "token='\\", "://@", "--token", "=", "é=ü", "token=é ü", "key: ", "\"token\": \"é\\"] { clean(s); } }
}
