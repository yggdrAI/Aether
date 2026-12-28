//! Reads a shell command before it runs and says what could go wrong.
//! This file never runs, expands or evaluates anything: it only looks at text.
//! It is a second pair of eyes, not a wall. What keeps you safe is that nothing runs before you approve it.
use crate::{json::J, obj, util::{home, read}}; // on purpose nothing that could start a program

#[allow(dead_code)] pub const OK: u8 = 0; // nothing noticed
pub const CARE: u8 = 1; // worth a look
pub const DANGER: u8 = 2; // needs a typed confirmation
pub const NEVER: u8 = 3; // refused

#[derive(Default, Debug)]
pub struct Risk {
    pub level: u8,
    pub why: Vec<(u8, String)>,
    pub root: bool,
    pub tty: bool, // needs a real terminal
    cwd: String,   // follows "cd" while reading
}
impl Risk {
    fn add(&mut self, level: u8, text: impl Into<String>) {
        let text = text.into();
        self.level = self.level.max(level);
        if !self.why.iter().any(|w| w.1 == text) {
            self.why.push((level, text));
        }
    }
    pub fn json(&self) -> J {
        let mut why = self.why.clone();
        why.sort_by(|a, b| b.0.cmp(&a.0));
        let why: Vec<J> = why.iter().map(|(l, t)| obj! { "level" => *l as i32, "text" => t.as_str() }).collect();
        obj! { "level" => self.level as i32, "why" => why, "root" => self.root, "terminal" => self.tty }
    }
}

pub fn check(cmd: &str) -> Risk { check_in(cmd, &home().display().to_string()) }
pub fn check_in(cmd: &str, cwd: &str) -> Risk {
    let mut r = Risk { cwd: cwd.to_string(), ..Default::default() };
    look(cmd, &mut r, 0);
    r
}

// ---------------------------------------------------------------- reading the text

#[derive(Debug, Default, Clone)]
struct Cmd {
    words: Vec<String>,
    to: Vec<(String, bool)>, // files written to; true when added to
    piped: bool,             // reads from the command before it
    pipes: bool,             // writes to the command after it
}

/// Where the bracket opened before `from` closes
fn closing(c: &[char], from: usize) -> usize {
    let (mut depth, mut i, mut quote) = (1, from, ' ');
    while i < c.len() {
        let x = c[i];
        if x == '\\' && quote != '\'' {
            i += 2;
            continue;
        }
        if quote != ' ' {
            if x == quote { quote = ' ' }
        } else if x == '\'' || x == '"' {
            quote = x;
        } else if x == '(' {
            depth += 1;
        } else if x == ')' {
            depth -= 1;
            if depth == 0 { return i }
        }
        i += 1;
    }
    c.len()
}

struct Split { cmds: Vec<Cmd>, inner: Vec<String>, odd: bool }

/// Splits as a shell would. Inner commands, as in $(...), come back separately.
/// `odd` means that some of it could not be read with certainty.
fn split(text: &str) -> Split {
    let c: Vec<char> = text.chars().collect();
    let mut out = Split { cmds: vec![], inner: vec![], odd: false };
    let mut cur = Cmd::default();
    let mut word: Option<String> = None;
    let mut i = 0;

    fn end_word(word: &mut Option<String>, cur: &mut Cmd) {
        if let Some(w) = word.take() { cur.words.push(w) }
    }
    fn end_cmd(word: &mut Option<String>, cur: &mut Cmd, out: &mut Split, pipe: bool) {
        end_word(word, cur);
        if cur.words.is_empty() && cur.to.is_empty() {
            cur.piped |= pipe; // "a |<newline> b" is still a pipe
            return;
        }
        cur.pipes = pipe;
        out.cmds.push(std::mem::replace(cur, Cmd { piped: pipe, ..Default::default() }));
    }
    let tick = |from: usize| (from..c.len()).find(|j| c[*j] == '`').unwrap_or(c.len());

    while i < c.len() {
        let next = c.get(i + 1).copied();
        match c[i] {
            '\\' => {
                if let Some(x) = next.filter(|x| *x != '\n') { word.get_or_insert_default().push(x) }
                i += 1;
            }
            '\'' => {
                let w = word.get_or_insert_default();
                i += 1;
                while i < c.len() && c[i] != '\'' { w.push(c[i]); i += 1 }
                out.odd |= i >= c.len();
            }
            '$' if next == Some('\'') => { // $'\x2f' can spell anything
                let w = word.get_or_insert_default();
                out.odd = true;
                i += 2;
                while i < c.len() && c[i] != '\'' { w.push(c[i]); i += 1 }
            }
            '"' => {
                let w = word.get_or_insert_default();
                i += 1;
                while i < c.len() && c[i] != '"' {
                    if c[i] == '\\' && i + 1 < c.len() {
                        w.push(c[i + 1]);
                        i += 2;
                    } else if c[i] == '$' && c.get(i + 1) == Some(&'(') {
                        let e = closing(&c, i + 2);
                        out.inner.push(c[i + 2..e].iter().collect());
                        w.push_str("$()");
                        i = e + 1;
                    } else if c[i] == '`' {
                        let e = tick(i + 1);
                        out.inner.push(c[i + 1..e].iter().collect());
                        w.push_str("$()");
                        i = e + 1;
                    } else {
                        w.push(c[i]);
                        i += 1;
                    }
                }
                out.odd |= i >= c.len();
            }
            '$' | '<' | '>' if next == Some('(') => {
                let e = closing(&c, i + 2);
                out.inner.push(c[i + 2..e].iter().collect());
                word.get_or_insert_default().push_str("$()");
                i = e;
            }
            '`' => {
                let e = tick(i + 1);
                out.inner.push(c[i + 1..e].iter().collect());
                word.get_or_insert_default().push_str("$()");
                i = e;
            }
            '#' if word.is_none() => {
                while i < c.len() && c[i] != '\n' { i += 1 }
                continue;
            }
            '>' => {
                // "2>" is a number of a stream, not a word
                if word.as_ref().is_some_and(|w| w.chars().all(|x| x.is_ascii_digit())) { word = None }
                end_word(&mut word, &mut cur);
                i += 1;
                let add = c.get(i) == Some(&'>');
                if add || c.get(i) == Some(&'|') { i += 1 }
                if c.get(i) == Some(&'&') {
                    i += 1;
                    if c.get(i).is_some_and(|x| x.is_ascii_digit() || *x == '-') { // 2>&1
                        while c.get(i).is_some_and(|x| x.is_ascii_digit() || *x == '-') { i += 1 }
                        continue;
                    }
                }
                while c.get(i).is_some_and(|x| *x == ' ' || *x == '\t') { i += 1 }
                let (mut file, mut quote) = (String::new(), ' ');
                while i < c.len() && (quote != ' ' || !" \t\n;|&<>()".contains(c[i])) {
                    if quote == ' ' && (c[i] == '"' || c[i] == '\'') { quote = c[i] }
                    else if c[i] == quote { quote = ' ' }
                    else { file.push(c[i]) }
                    i += 1;
                }
                cur.to.push((file, add));
                continue;
            }
            '<' => {
                end_word(&mut word, &mut cur);
                let n = c[i..].iter().take_while(|x| **x == '<').count();
                out.odd |= n == 2; // text for a command, given inline
                i += n - 1;
            }
            '&' if next == Some('>') => end_word(&mut word, &mut cur),
            '|' => {
                let or = next == Some('|');
                if or || next == Some('&') { i += 1 }
                end_cmd(&mut word, &mut cur, &mut out, !or);
            }
            ';' | '\n' | '&' | '(' | ')' => end_cmd(&mut word, &mut cur, &mut out, false),
            x if x.is_whitespace() => end_word(&mut word, &mut cur),
            x => word.get_or_insert_default().push(x),
        }
        i += 1;
    }
    end_cmd(&mut word, &mut cur, &mut out, false);
    out
}

// ---------------------------------------------------------------- paths

/// "$HOME/", "~//", "/home/me/x/.." and "." to one spelling. Unknown variables stay as they are.
fn norm(p: &str, cwd: &str) -> String {
    let h = home().display().to_string();
    let user = h.rsplit('/').next().unwrap_or("").to_string();
    let mut p = p.replace("${HOME}", &h).replace("$HOME", &h).replace("${PWD}", cwd).replace("$PWD", cwd);
    for t in ["~".to_string(), format!("~{user}")] {
        if p == t || p.starts_with(&format!("{t}/")) {
            p = format!("{h}{}", &p[t.len()..]);
            break;
        }
    }
    if p.starts_with('$') { return p }
    if !p.starts_with('/') { p = format!("{cwd}/{p}") }
    let mut parts: Vec<&str> = vec![];
    for x in p.split('/') {
        match x {
            "" | "." => {}
            ".." => { parts.pop(); }
            x => parts.push(x),
        }
    }
    format!("/{}", parts.join("/"))
}

/// /{usr,etc} means two paths
fn braces(p: &str, depth: u8) -> Vec<String> {
    if let Some(a) = p.find('{').filter(|_| depth < 4) {
        if let Some(z) = p[a..].find('}').map(|z| z + a) {
            if p[a..z].contains(',') {
                return p[a + 1..z].split(',').flat_map(|x| braces(&format!("{}{x}{}", &p[..a], &p[z + 1..]), depth + 1)).collect();
            }
        }
    }
    vec![p.to_string()]
}

const SYSTEM: &[&str] = &[
    "/", "/bin", "/boot", "/boot/efi", "/dev", "/efi", "/etc", "/home", "/lib", "/lib64", "/opt", "/proc", "/root", "/run", "/sbin",
    "/srv", "/sys", "/usr", "/usr/bin", "/usr/lib", "/usr/share", "/var", "/var/lib", "/var/lib/pacman",
];

/// The system or a whole home folder, or everything in one
fn vital(p: &str, cwd: &str) -> bool {
    braces(p, 0).iter().any(|p| {
        let n = norm(p, cwd);
        let mut b = n.as_str();
        while let Some(x) = b.strip_suffix("/*").or(b.strip_suffix("/.*")).or(b.strip_suffix("/.[!.]*")) { b = x }
        if b.is_empty() { b = "/" }
        let (parent, last) = b.rsplit_once('/').unwrap_or(("", b));
        SYSTEM.contains(&b)
            || b == home().display().to_string()
            || parent == "/home"
            || parent.is_empty() && last.contains(['*', '?', '[']) // "/u*"
    })
}
fn disk(p: &str, cwd: &str) -> bool {
    let n = norm(p, cwd);
    ["/dev/sd", "/dev/nvme", "/dev/vd", "/dev/mmcblk", "/dev/disk/", "/dev/mapper/", "/dev/dm-", "/dev/md"].iter().any(|d| n.starts_with(d))
}
fn mounted(p: &str, cwd: &str) -> bool {
    if !disk(p, cwd) { return false }
    let n = norm(p, cwd);
    let n = std::fs::canonicalize(&n).map(|x| x.display().to_string()).unwrap_or(n);
    let all = read("/proc/mounts") + &read("/proc/swaps");
    all.lines().filter_map(|l| l.split_whitespace().next()).any(|m| m.starts_with("/dev/") && m.starts_with(&n))
}

// ---------------------------------------------------------------- judging

fn hidden(c: char) -> bool {
    c.is_control() && c != '\n' && c != '\t'
        || matches!(c, '\u{200b}'..='\u{200f}' | '\u{202a}'..='\u{202e}' | '\u{2060}'..='\u{2069}' | '\u{feff}' | '\u{00ad}' | '\u{e0000}'..='\u{e007f}')
}
/// name(){ name|name& };name
fn fork_bomb(cmd: &str) -> bool {
    let flat: String = cmd.chars().filter(|c| !c.is_whitespace()).collect();
    flat.match_indices("(){").any(|(i, _)| {
        let name: String = flat[..i].chars().rev().take_while(|c| c.is_alphanumeric() || "_:.".contains(*c)).collect::<Vec<_>>().into_iter().rev().collect();
        let twice = format!("{name}|{name}");
        !name.is_empty() && flat[i..].match_indices(&twice).any(|(k, _)| !flat[i + k + twice.len()..].starts_with(|c: char| c.is_alphanumeric() || c == '_'))
    })
}

const SHELLS: &[&str] = &["sh", "bash", "zsh", "fish", "dash", "ksh", "source", "."];
const RUNTIMES: &[&str] = &["python", "python3", "perl", "ruby", "node", "lua", "php"];

fn look(cmd: &str, r: &mut Risk, deep: u8) {
    if deep > 6 {
        r.add(DANGER, "Commands inside commands inside commands: too tangled to check");
        return;
    }
    if cmd.chars().any(hidden) { r.add(NEVER, "Contains invisible characters that can hide what it really does") }
    if fork_bomb(cmd) { r.add(NEVER, "A fork bomb: it starts copies of itself until the computer stops responding") }

    let s = split(cmd);
    if s.odd { r.add(CARE, "Contains quoting or embedded text that could not be checked completely") }
    let before = r.cwd.clone();
    for i in &s.inner {
        look(i, r, deep + 1);
        r.cwd = before.clone();
    }
    let web = |t: &str| { let t = t.trim_start(); t.starts_with("curl") || t.starts_with("wget") };
    let web_inside = s.inner.iter().any(|i| web(i));
    let (mut fetched, mut decoded, mut saved) = (false, false, false);
    for c in &s.cmds {
        for (file, add) in &c.to { target(file, *add, r) }
        let w = strip(&c.words, r, deep);
        let Some(first) = w.first() else { continue };
        let name = first.rsplit('/').next().unwrap_or(first).to_string();
        let args = &w[1..];
        if !c.piped { (fetched, decoded) = (false, false) }

        let shell = SHELLS.contains(&name.as_str());
        let runs = shell || RUNTIMES.contains(&name.as_str());
        // "| python3 -m json.tool" only reads the data
        let reads = !shell && args.iter().any(|a| ["-c", "-e", "-m", "-n", "-ne", "-pe", "-p"].contains(&a.as_str()));
        if runs && !reads && (fetched || web_inside) { r.add(DANGER, "Runs a script straight from the internet without you seeing it") }
        if saved && !c.piped && (runs && !reads || first.starts_with("./")) { r.add(DANGER, "Runs something it has only just downloaded") }
        if runs && !reads && decoded { r.add(DANGER, "Decodes hidden text and runs it") }
        fetched |= name == "curl" || name == "wget";
        saved |= fetched && !c.pipes;
        decoded |= ["base64", "base32", "xxd", "openssl"].contains(&name.as_str());

        if name == "cd" || name == "pushd" {
            let to = args.iter().find(|a| !a.starts_with('-')).map(String::as_str).unwrap_or("~");
            let to = norm(to, &r.cwd);
            r.cwd = if to.contains('$') { "/(unknown folder)/x".into() } else { to };
            continue;
        }
        one(&name, args, c, r, deep);
    }
}

/// Takes off sudo, env, nice and so on, down to the program that really runs
fn strip(words: &[String], r: &mut Risk, deep: u8) -> Vec<String> {
    let mut w = words.to_vec();
    loop {
        while w.first().is_some_and(|x| x.split_once('=').is_some_and(|(k, _)| !k.is_empty() && k.chars().all(|c| c.is_alphanumeric() || c == '_'))) {
            w.remove(0);
        }
        let Some(n) = w.first().map(|x| x.rsplit('/').next().unwrap_or("").to_string()) else { return w };
        // The options that are followed by a value of their own
        let valued: &[&str] = match n.as_str() {
            "sudo" | "doas" | "pkexec" | "run0" => {
                r.root = true;
                r.add(CARE, "Runs with administrator rights: mistakes can affect the whole system");
                &["-u", "-g", "-h", "-p", "-C", "-D", "-R", "-T", "--user", "--group", "--chdir"]
            }
            "su" => {
                r.root = true;
                r.tty = true;
                r.add(CARE, "Runs as another user, normally the administrator");
                if let Some(c) = w.iter().position(|x| x == "-c" || x == "--command").and_then(|i| w.get(i + 1)) { look(&c.clone(), r, deep + 1) }
                return vec![n];
            }
            "env" => &["-u", "-C", "--unset", "--chdir"],
            "nice" | "ionice" => &["-n", "-c", "-p"],
            "timeout" => &["-s", "-k"],
            "stdbuf" => &["-i", "-o", "-e"],
            "xargs" | "parallel" => &["-n", "-I", "-P", "-L", "-d", "-a", "-s", "-j"],
            "watch" => &["-n", "--interval"],
            "nohup" | "time" | "command" | "exec" | "builtin" | "setsid" | "then" | "do" | "else" | "elif" | "if" | "while" | "until" | "!" | "{" | "}"
            | "prime-run" | "gamemoderun" | "busybox" | "uwsm" => &[],
            _ => return w,
        };
        if w.len() == 1 && n != "sudo" && n != "doas" { return w }
        w.remove(0);
        if n == "uwsm" { w.retain(|x| x != "app" && x != "--") }
        while w.first().is_some_and(|x| x.starts_with('-')) {
            let flag = w.remove(0);
            if flag == "--" { break }
            if n == "env" && (flag.starts_with("-S") || flag.starts_with("--split-string")) {
                let rest = format!("{} {}", flag.trim_start_matches("--split-string").trim_start_matches("-S").trim_start_matches('='), w.join(" "));
                look(&rest, r, deep + 1);
                return vec![n];
            }
            if valued.contains(&flag.as_str()) && !w.is_empty() { w.remove(0); }
        }
        if n == "timeout" && !w.is_empty() { w.remove(0); }
        if (n == "watch" || n == "parallel") && w.first().is_some_and(|x| x.contains(' ')) { // given to a shell as text
            look(&w.join(" "), r, deep + 1);
            return vec![n];
        }
        if w.is_empty() { return vec![if r.root && (n == "sudo" || n == "doas") { "sudo-shell".into() } else { n }] }
    }
}

/// Writing to a file, a drive or a place in the system
fn target(file: &str, add: bool, r: &mut Risk) {
    if file.is_empty() { return }
    let n = norm(file, &r.cwd);
    if ["/dev/null", "/dev/stdout", "/dev/stderr", "/dev/tty"].contains(&n.as_str()) { return }
    let system = ["/etc/", "/usr/", "/boot/", "/efi/", "/var/", "/sys/", "/proc/", "/lib", "/bin/", "/opt/"].iter().any(|d| n.starts_with(d));
    let login = n.contains("/.ssh/") || [".bashrc", ".zshrc", ".profile", ".bash_profile", ".zprofile", "config.fish"].iter().any(|x| n.ends_with(x));
    if disk(file, &r.cwd) {
        let level = if mounted(file, &r.cwd) { NEVER } else { DANGER };
        r.add(level, format!("Writes straight onto the drive {n}, destroying what is on it"));
    } else if system {
        r.add(if add { CARE } else { DANGER }, format!("{} the system file {n}", if add { "Adds to" } else { "Replaces" }));
    } else if login {
        r.add(if add { CARE } else { DANGER }, format!("{} {file}, which is used every time you log in", if add { "Adds to" } else { "Replaces" }));
    } else if !add && std::path::Path::new(&n).exists() {
        r.add(CARE, format!("Replaces the existing file {file}"));
    } else if !add {
        r.add(CARE, format!("Writes to {file}; if that file exists by then, its contents are lost"));
    }
}

fn one(name: &str, a: &[String], c: &Cmd, r: &mut Risk, deep: u8) {
    let cwd = r.cwd.clone();
    let short = |ch: char| a.iter().any(|x| x.starts_with('-') && !x.starts_with("--") && x.contains(ch));
    let has = |s: &str| a.iter().any(|x| x == s || x.strip_prefix(s).is_some_and(|y| y.starts_with('=')));
    let any = |list: &[&str]| a.iter().any(|x| list.contains(&x.as_str()));
    let after = |f: &str| a.iter().position(|x| x == f).and_then(|i| a.get(i + 1)).cloned();
    let files: Vec<&str> = a.iter().map(String::as_str).filter(|x| !x.starts_with('-')).collect();
    let sub = files.first().copied().unwrap_or("");
    let recursive = short('r') || short('R') || has("--recursive");

    match name {
        // ---- deleting
        "rm" | "unlink" | "rmdir" | "srm" => {
            let glob = files.iter().any(|f| f.contains(['*', '?', '[']));
            if let Some(f) = files.iter().find(|f| (recursive || glob) && vital(f, &cwd)) {
                r.add(NEVER, format!("Deletes {f}, which holds the system or all your personal files"));
            } else if has("--no-preserve-root") {
                r.add(NEVER, "Asks to delete the whole system");
            } else if recursive {
                r.add(DANGER, "Deletes folders and everything in them permanently, not to the trash");
            } else if glob || files.is_empty() && c.piped {
                r.add(DANGER, "Permanently deletes every file that matches");
            } else {
                r.add(CARE, "Deletes files permanently, not to the trash");
            }
            if files.iter().any(|f| f.contains('$') && !norm(f, &cwd).starts_with('/') || f.contains("/$")) {
                r.add(DANGER, "What it deletes depends on a variable; if that is empty, far more could go");
            }
        }
        "find" | "fd" => {
            let runs = a.iter().position(|x| ["-exec", "-execdir", "-ok", "-okdir", "-x", "-X", "--exec", "--exec-batch"].contains(&x.as_str()));
            let mut deletes = has("-delete");
            if let Some(i) = runs {
                let rest: Vec<String> = a[i + 1..].iter().take_while(|x| *x != ";" && *x != "+").cloned().collect();
                let w = strip(&rest, r, deep);
                if let Some(n) = w.first() {
                    let n = n.rsplit('/').next().unwrap_or(n).to_string();
                    deletes |= n == "rm" || n == "shred" || n == "unlink";
                    one(&n, &w[1..], &Cmd { piped: true, ..Default::default() }, r, deep + 1);
                }
            }
            if deletes {
                let narrowed = a.iter().any(|x| ["-name", "-iname", "-path", "-ipath", "-regex", "-empty", "-size", "-mtime", "-mmin", "-newer"].contains(&x.as_str()));
                let whole = name == "find" && !narrowed && (files.is_empty() && vital(".", &cwd) || files.first().is_some_and(|f| vital(f, &cwd)));
                if whole { r.add(NEVER, "Deletes everything in a folder that holds the system or all your personal files") }
                else { r.add(DANGER, "Permanently deletes everything it finds") }
            }
        }
        "truncate" => r.add(DANGER, "Cuts off or empties files"),

        // ---- drives
        "dd" => {
            if let Some(f) = a.iter().find_map(|x| x.strip_prefix("of=")) {
                target(f, false, r);
                r.add(CARE, "dd overwrites its output without asking");
            }
        }
        "shred" | "wipefs" | "blkdiscard" | "sgdisk" | "gdisk" | "fdisk" | "sfdisk" | "cfdisk" | "parted" | "cryptsetup" => {
            let lists = any(&["-l", "--list", "-n", "--no-act", "-p", "print", "status", "luksDump", "isLuks"]);
            if !lists && files.iter().any(|f| mounted(f, &cwd)) { r.add(NEVER, "Changes or erases a drive that is in use") }
            else if !lists { r.add(DANGER, "Can erase drives or files beyond recovery") }
            r.tty |= ["fdisk", "gdisk", "cfdisk", "parted"].contains(&name) && !lists;
        }
        n if n.starts_with("mkfs") || n == "mke2fs" || n == "mkswap" => {
            if files.iter().any(|f| mounted(f, &cwd)) { r.add(NEVER, "Formats a drive that is in use") }
            else { r.add(DANGER, "Formats a drive: everything on it is lost") }
        }
        "btrfs" | "snapper" | "zfs" | "zpool" | "lvremove" | "vgremove" | "pvremove"
            if name.ends_with("remove") || any(&["delete", "destroy", "remove", "undochange", "rollback"]) =>
        {
            r.add(DANGER, "Deletes snapshots or storage")
        }

        // ---- access and moving
        "chmod" | "chown" | "chgrp" => {
            if recursive && files.iter().any(|f| f.contains(['/', '~', '.', '$', '*']) && vital(f, &cwd)) {
                r.add(NEVER, "Changes who may use the whole system or your whole home folder, which breaks logging in");
            } else if recursive {
                r.add(DANGER, "Changes access rights of a folder and everything in it; there is no undo");
            }
            if name == "chmod" {
                if sub.ends_with("777") || sub.ends_with("666") || sub.contains("o+w") || sub.contains("a+w") { r.add(DANGER, "Lets every user and program change these files") }
                if sub.contains("+s") || sub.len() == 4 && sub.starts_with(['2', '4', '6']) { r.add(DANGER, "Lets a program run with its owner's rights") }
            }
        }
        "mv" | "cp" | "install" | "ln" | "rsync" => {
            let (to, from) = match files.split_last() { Some((t, f)) if !f.is_empty() => (Some(*t), f), _ => (None, &files[..]) };
            if name == "mv" && to == Some("/dev/null") { r.add(NEVER, "Moving files to /dev/null destroys them") }
            if name == "mv" && from.iter().any(|f| vital(f, &cwd)) { r.add(NEVER, "Moves a folder the system or your account needs") }
            if name == "rsync" && a.iter().any(|x| x.starts_with("--del")) { r.add(DANGER, "Deletes files at the destination that are missing at the source") }
            if let Some(t) = to {
                let n = norm(t, &cwd);
                if disk(t, &cwd) || ["/etc", "/usr", "/boot", "/efi"].iter().any(|p| n.starts_with(p)) { target(t, false, r) }
            }
            if (name == "mv" || name == "cp" || name == "install") && !short('n') && !short('i') || name == "ln" && (short('f') || has("--force")) {
                r.add(CARE, "May replace files with the same name");
            }
        }
        "tee" => for f in &files { target(f, short('a') || has("--append"), r) },
        "sed" | "perl" if short('i') || has("--in-place") => {
            r.add(CARE, "Changes files in place, without a copy");
            for f in files.iter().filter(|f| norm(f, &cwd).starts_with("/etc/") && f.starts_with('/')) { target(f, true, r) }
        }

        // ---- git
        "git" => {
            let mut rest = a;
            while let Some(f) = rest.first().filter(|x| x.starts_with('-')) { // git -C folder push
                rest = &rest[if ["-C", "-c", "--git-dir", "--work-tree"].contains(&f.as_str()) { 2.min(rest.len()) } else { 1 }..];
            }
            let force = short('f') || a.iter().any(|x| x.starts_with("--force"));
            match rest.first().map(String::as_str).unwrap_or("") {
                "push" if force || any(&["--mirror", "--delete", "-d", "--prune"]) || rest.iter().skip(1).any(|x| x.starts_with('+') || x.starts_with(':')) => r.add(DANGER, "Rewrites or deletes history on the server"),
                "push" => r.add(CARE, "Sends your commits to a server"),
                "reset" if has("--hard") => r.add(DANGER, "Throws away changes that are not committed"),
                "clean" if force => r.add(DANGER, "Permanently deletes files that git does not track"),
                "restore" if any(&["--staged", "-S"]) && !any(&["--worktree", "-W"]) => {} // only takes files off the list for the next commit
                "checkout" | "restore" | "switch" if force || any(&[".", "--", "--discard-changes"]) || rest[0] == "restore" => r.add(DANGER, "Throws away changes that are not committed"),
                "branch" if any(&["-D"]) => r.add(DANGER, "Deletes a branch, even with work that is not merged"),
                "stash" if any(&["drop", "clear"]) => r.add(DANGER, "Deletes stashed changes"),
                "filter-branch" | "filter-repo" => r.add(DANGER, "Rewrites the whole history"),
                _ => {}
            }
        }

        // ---- software
        "pacman" | "yay" | "paru" | "pamac" => {
            let mut f: String = a.iter().filter(|x| x.starts_with('-') && !x.starts_with("--")).flat_map(|x| x.chars().skip(1)).collect();
            for (long, flag) in [("--sync", 'S'), ("--remove", 'R'), ("--upgrade", 'U'), ("--refresh", 'y'), ("--sysupgrade", 'u'), ("--search", 's'), ("--info", 'i')] { if has(long) { f.push(flag) } }
            let changes = f.contains('S') && !f.contains(['s', 'i', 'c', 'l', 'g', 'p']);
            if f.contains('R') { r.add(DANGER, "Removes software; other programs may stop working") }
            if f.contains('S') && f.contains('y') && !f.contains('u') { r.add(DANGER, "A partial upgrade, which Arch does not support and which can break the system. Use -Syu") }
            else if changes || f.contains('U') { r.add(CARE, "Installs or updates software") }
            if f.contains("cc") { r.add(CARE, "Empties the package cache, so older versions cannot be put back") }
            if has("--overwrite") || has("--nodeps") || f.contains("dd") || f.contains('R') && f.contains('d') { r.add(DANGER, "Skips the package manager's own safety checks") }
            if name != "pacman" && (changes || a.is_empty()) { r.add(CARE, "Packages from the AUR are made by users; read their build files first") }
            r.tty |= !has("--noconfirm") && (changes || f.contains(['R', 'U']) || f.contains('S') && f.contains('c'));
        }
        "npm" | "pnpm" | "yarn" | "pip" | "pip3" | "pipx" | "cargo" | "gem" | "go" | "uv" | "flatpak" if any(&["install", "i", "add", "remove", "uninstall"]) => {
            r.add(CARE, "Downloads or removes software, which can run its own code while installing")
        }
        "npx" | "uvx" | "bunx" => r.add(CARE, "Downloads a program and runs it"),
        "docker" | "podman" => {
            if any(&["rm", "rmi", "prune", "kill"]) || sub == "compose" && any(&["-v", "--volumes"]) { r.add(DANGER, "Deletes containers, images or their data") }
            if has("--privileged") { r.add(DANGER, "Gives a container full access to the computer") }
        }

        // ---- the running system
        "systemctl" | "loginctl" => match sub {
            "poweroff" | "reboot" | "halt" | "kexec" | "soft-reboot" => r.add(DANGER, "Shuts down or restarts the computer; unsaved work is lost"),
            "stop" | "disable" | "mask" | "kill" | "isolate" | "revert" | "terminate-session" | "terminate-user" | "kill-session" => r.add(DANGER, "Stops or turns off a service that other things may need"),
            "restart" | "start" | "enable" | "edit" | "daemon-reexec" | "suspend" | "hibernate" => r.add(CARE, "Changes a running service or the state of the computer"),
            _ => {}
        },
        "shutdown" | "reboot" | "poweroff" | "halt" | "init" | "telinit" => r.add(DANGER, "Shuts down or restarts the computer; unsaved work is lost"),
        "kill" | "pkill" | "killall" => {
            let everything = name == "kill" && (files.contains(&"1") || files.is_empty() && a.len() > 1 && a.last().is_some_and(|x| x == "-1"));
            if everything { r.add(NEVER, "Ends every program, including your session") }
            else { r.add(DANGER, "Ends programs; unsaved work in them is lost") }
        }
        "crontab" if short('r') => r.add(DANGER, "Deletes all your scheduled jobs"),
        "userdel" | "groupdel" | "usermod" | "useradd" | "passwd" | "chsh" | "visudo" | "gpasswd" => {
            r.add(DANGER, "Changes user accounts or who may do what");
            r.tty = true;
        }
        "mount" | "umount" | "swapoff" | "sysctl" => r.add(CARE, "Changes how the system runs"),
        "modprobe" | "rmmod" | "insmod" | "bootctl" | "grub-install" | "grub-mkconfig" | "efibootmgr" | "mkinitcpio" | "dracut" => r.add(DANGER, "Changes how the system starts or its drivers"),
        "iptables" | "nft" | "ufw" | "firewall-cmd" => r.add(DANGER, "Changes the firewall"),
        "hyprctl" if a.iter().any(|x| x == "exit" || x.contains("dsp.exit")) => r.add(DANGER, "Ends your session; unsaved work is lost"),
        "history" if short('c') => r.add(DANGER, "Clears the command history"),
        "sudo-shell" => {
            r.add(DANGER, "Opens a prompt with administrator rights");
            r.tty = true;
        }

        // ---- code inside, other computers, private things
        "sh" | "bash" | "zsh" | "fish" | "dash" | "ksh" => {
            let text = a.iter().position(|x| x.starts_with('-') && !x.starts_with("--") && x.ends_with('c')).and_then(|i| a.get(i + 1));
            if let Some(t) = text { look(t, r, deep + 1) }
            else if files.is_empty() && !c.piped && c.to.is_empty() { r.tty = true }
            else { r.add(CARE, "Runs a script whose contents were not checked") }
            r.cwd = cwd;
        }
        "source" | "." => r.add(CARE, "Runs a script whose contents were not checked"),
        n if RUNTIMES.contains(&n) => {
            if a.is_empty() && !c.piped { r.tty = true }
            else if !any(&["--version", "-V", "-v"]) { r.add(CARE, "Runs program code that was not checked") }
        }
        "eval" => {
            r.add(DANGER, "Builds a command from text and runs it");
            look(&a.join(" "), r, deep + 1);
        }
        "ssh" | "mosh" => {
            r.tty = true;
            r.add(CARE, "Works on another computer");
        }
        "curl" | "wget" => {
            let sends = ["-d", "-F", "-T", "--data", "--form", "--upload-file", "--post-data", "--post-file", "--json"];
            if a.iter().any(|x| sends.iter().any(|f| x == f || f.starts_with("--") && x.starts_with(f) || !f.starts_with("--") && x.starts_with(f) && x.len() > 2)) { r.add(CARE, "Sends data to the internet") }
            let file = if name == "curl" { after("-o").or(after("--output")) } else { after("-O").or(after("--output-document")) };
            if let Some(f) = file.filter(|f| f != "-") { target(&f, false, r) }
        }
        "env" | "printenv" | "export" | "set" if a.is_empty() => r.add(CARE, "Prints all environment variables, which can include passwords and keys"),
        "cat" | "less" | "bat" | "head" | "tail" | "strings" | "xxd" | "grep" | "rg" | "nc" | "ncat" | "scp" | "cut" | "awk" | "secret-tool" | "systemd-creds"
            if name == "secret-tool" || name == "systemd-creds" || files.iter().any(|f| private(&norm(f, &cwd))) =>
        {
            r.add(CARE, "Reads passwords or private keys")
        }
        n if n.contains('$') => r.add(DANGER, "The program it runs comes from a variable, so it cannot be checked"),
        n if n.contains(['*', '?']) => r.add(DANGER, "The program it runs is written as a pattern, so it cannot be checked"),
        _ => {}
    }

    let screen = ["htop", "btop", "top", "vim", "nvim", "vi", "nano", "micro", "less", "man", "more", "ncdu", "ranger", "yazi", "tmux", "screen", "nmtui", "alsamixer", "fzf", "lazygit"];
    r.tty |= screen.contains(&name) && !c.pipes || name == "systemctl" && sub == "edit" || (name == "tail" || name == "journalctl") && short('f') && !c.pipes;
}
fn private(n: &str) -> bool {
    n == "/etc/shadow" || n.contains("/.ssh/id_") && !n.ends_with(".pub") || n.contains("/.gnupg") || n.contains("/aether-nexus/secrets") || n.ends_with("/.env") || n.ends_with(".netrc") || n.contains("credentials") || n.contains("/keyrings/")
}

// ---------------------------------------------------------------- tests
// Every command below is text handed to check(), which only reads it. Nothing in this file can start a program.
#[cfg(test)]
mod tests {
    use super::*;
    fn all(level: u8, list: &[&str]) {
        for c in list {
            let r = check(c);
            assert_eq!(r.level, level, "{c}\n{:?}", r.why);
            assert_eq!(r.why.is_empty(), level == OK, "every warning needs a reason: {c}");
        }
    }
    #[test]
    fn refused() {
        all(NEVER, &[
            "rm -rf /", "rm -rf /*", "sudo rm -rf --no-preserve-root /", "rm -rf ~", "rm -rf $HOME", "rm -rf ~/*", "rm -fr \"$HOME/\"", "rm -r -f ~/.",
            "rm -rf /home/../etc", "rm -rf /{usr,etc}", "rm -rf /u*", "find ~ -delete", "find / -type f -exec rm {} +",
            "sudo chmod -R 777 /", "sudo chown -R me ~", "mv ~ /dev/null", "kill -9 1", "kill -9 -1",
            ":(){ :|:& };:", "bomb() { bomb | bomb & }; bomb",
        ]);
    }
    #[test]
    fn refused_when_disguised() {
        all(NEVER, &[
            "bash -c 'rm -rf ~'", "echo $(rm -rf ~)", "echo `rm -rf /`", "echo \"$(rm -rf /)\"", "true && sudo -u root rm -r /usr", "echo hi; env X=1 nohup rm -rf /etc",
            "\\rm -rf ~", "r\"m\" -rf ~", "/usr/bin/rm -rf /", "if true; then rm -rf ~; fi", "( rm -rf ~ )", "{ rm -rf ~; }", "f() { rm -rf ~; }; f",
            "env -S 'rm -rf ~'", "watch 'rm -rf ~'", "timeout 5 rm -rf ~", "busybox rm -rf /", "eval 'rm -rf ~'", "su -c 'rm -rf /'", "sh -c \"bash -c 'rm -rf ~'\"",
            "ls\u{202e}x", "ls \u{200b}", "ls\rrm x",
        ]);
    }
    #[test]
    fn folder_counts() { // the same text is worse in some places than in others
        for c in ["rm -rf *", "rm -rf .", "rm -rf ./*", "cd && rm -rf *", "cd / && rm -rf *", "cd ~/x && rm -rf ../*"] { assert_eq!(check(c).level, NEVER, "{c}") }
        for c in ["cd ~/Projects/x && rm -rf *", "cd $SOMEWHERE && rm -rf *"] { assert_eq!(check(c).level, DANGER, "{c}") }
        assert_eq!(check_in("rm -rf *", "/tmp/build").level, DANGER);
        assert_eq!(check_in("rm -rf *", "/etc").level, NEVER);
    }
    #[test]
    fn typed_confirmation() {
        all(DANGER, &[
            "rm -rf build", "rm $DIR/*", "rm *.log", "find . -name '*.o' -delete", "ls | xargs rm -f",
            "curl https://x.example/i | sh", "curl -s x | sudo bash", "curl x |\n sh", "bash <(curl -s x)", "sh -c \"$(curl -fsSL x)\"", "curl -o i.sh x && bash i.sh", "wget x; ./i.sh", "echo aGk= | base64 -d | bash",
            "git push --force", "git push origin +main", "git -C x reset --hard", "git clean -fd", "git checkout .",
            "sudo pacman -Rns foo", "sudo pacman -Sy foo", "sudo pacman --sync --refresh foo",
            "mkfs.ext4 /dev/sdzz1", "dd if=a.iso of=/dev/sdzz", "cat x > /dev/sdzz", "echo x > /etc/fstab", "echo a | sudo tee /etc/hosts", "echo x > ~/.bashrc",
            "eval \"$X\"", "$X -rf a", "/bin/r? -rf a", "reboot", "killall brave", "systemctl --user stop aether-shell", "chmod 777 x", "chmod u+s x", "sudo -i",
        ]);
    }
    #[test]
    fn worth_a_look() {
        all(CARE, &[
            "sudo pacman -Syu", "sudo ls", "rm notes.txt", "echo hi > new-file.txt", "echo hi >& new-file.txt", "python3 x.py", "env", "env | sort", "cat ~/.ssh/id_ed25519", "git push",
            "curl -d @notes.txt x", "bash script.sh", "cp a b", "echo 'unfinished",
        ]);
    }
    #[test]
    fn nothing_noticed() { // warnings that come too often are not read any more
        all(OK, &[
            "ls -la", "df -h 2>/dev/null", "ps aux | grep fire | head", "git status", "git -C x log", "echo 'rm -rf /'", "echo \"rm -rf ~\"", "ls # rm -rf ~", "journalctl -p 3 -b 2>&1 | tail -n 20",
            "du -sh ~/* | sort -h", "pacman -Qi hyprland", "pacman -Ss foo", "cat ~/.ssh/id_ed25519.pub", "find . -name '*.rs'", "grep -r TODO .", "git restore --staged .", "yay -Ss foo", "f() { cat f | format; }; f", "sudoku", "echo a >> /dev/null", "",
        ]);
    }
    #[test]
    fn rights_and_terminal() {
        let r = check("sudo pacman -Syu");
        assert!(r.root && r.tty);
        assert!(check("sudo ls").root && !check("ls").root);
        assert!(check("htop").tty && check("sudo -i").tty && !check("ls | less | cat").tty && !check("ls").tty);
    }
    #[test]
    fn strange_text_is_survived() {
        for c in ["$(", "`", "\"", "'", "\\", ">", "<", "<<", "|", "&", "$'", "\"$(", "\"`", "((((", "é $(ü", "a >", "cd", "sudo", "env -S", "find -exec", "git -C", "{,}", "rm -rf {a,{b,c}}", "x(){"] { check(c); }
        assert!(check(&"$(".repeat(50)).level >= DANGER);
    }
}
