//! Markdown to pieces the window can draw.
//! All text is escaped here and pictures are never loaded, so an answer cannot make the window fetch anything.
//! Code is only marked as something that could be run; running it still goes through the preview and your approval.
use crate::{json::J, obj};

fn esc(s: &str) -> String { s.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;").replace('"', "&quot;") }

/// Pieces: p, h (n: level), li (in: depth, mark), q, hr, table (rows), code (lang, text, html, run)
pub fn blocks(t: &str) -> Vec<J> {
    fn flush(p: &mut Vec<&str>, out: &mut Vec<J>) {
        if !p.is_empty() {
            out.push(obj! { "k" => "p", "html" => inline(&p.join("\n")) });
            p.clear();
        }
    }
    let lines: Vec<&str> = t.lines().collect();
    let (mut out, mut par, mut i) = (vec![], vec![], 0);
    while i < lines.len() {
        let l = lines[i];
        let s = l.trim_start();
        let indent = l.len() - s.len();

        if s.starts_with("```") || s.starts_with("~~~") {
            flush(&mut par, &mut out);
            let mark = s.as_bytes()[0] as char;
            let n = s.chars().take_while(|c| *c == mark).count();
            let fence = &s[..n];
            let lang = s[n..].trim().split([' ', '{', ',']).next().unwrap_or("").to_lowercase();
            let (mut code, mut closed) = (vec![], false);
            i += 1;
            while i < lines.len() {
                let x = lines[i].trim();
                if x.starts_with(fence) && x.chars().all(|c| c == mark) {
                    closed = true;
                    break;
                }
                let own = lines[i].len() - lines[i].trim_start().len();
                code.push(&lines[i][lines[i].floor_char_boundary(indent.min(own))..]);
                i += 1;
            }
            i += 1;
            out.push(code_block(&lang, &code.join("\n"), closed));
            continue;
        }

        let level = s.chars().take_while(|c| *c == '#').count();
        let solid = s.replace(' ', "");
        if s.is_empty() {
            flush(&mut par, &mut out);
        } else if (1..=6).contains(&level) && s[level..].starts_with(' ') {
            flush(&mut par, &mut out);
            out.push(obj! { "k" => "h", "n" => level, "html" => inline(s[level..].trim().trim_end_matches('#').trim()) });
        } else if solid.len() >= 3 && ['-', '*', '_'].iter().any(|c| solid.chars().all(|x| x == *c)) {
            flush(&mut par, &mut out);
            out.push(obj! { "k" => "hr" });
        } else if let Some((mark, rest)) = item(s) {
            flush(&mut par, &mut out);
            let mut text = rest.to_string();
            while let Some(n) = lines.get(i + 1) { // its following lines are indented
                let ns = n.trim_start();
                if ns.is_empty() || n.len() - ns.len() <= indent || item(ns).is_some() || ns.starts_with("```") { break }
                text.push(' ');
                text.push_str(ns);
                i += 1;
            }
            let (mark, text) = if let Some(r) = text.strip_prefix("[ ] ") { ("☐".to_string(), r) }
                else if let Some(r) = text.strip_prefix("[x] ").or(text.strip_prefix("[X] ")) { ("☑".to_string(), r) }
                else { (mark, text.as_str()) };
            out.push(obj! { "k" => "li", "in" => (indent / 2).min(6), "mark" => mark, "html" => inline(text) });
        } else if s.starts_with('>') {
            flush(&mut par, &mut out);
            let mut quote = vec![];
            while let Some(r) = lines.get(i).and_then(|x| x.trim_start().strip_prefix('>')) {
                quote.push(r.trim_start());
                i += 1;
            }
            out.push(obj! { "k" => "q", "html" => inline(&quote.join("\n")) });
            continue;
        } else if s.contains('|') && lines.get(i + 1).is_some_and(|n| n.contains('-') && n.contains('|') && n.chars().all(|c| "|-: \t".contains(c))) {
            flush(&mut par, &mut out);
            let mut rows = vec![row(s)];
            i += 2;
            while let Some(l) = lines.get(i).filter(|l| l.contains('|')) {
                rows.push(row(l));
                i += 1;
            }
            out.push(obj! { "k" => "table", "rows" => rows });
            continue;
        } else {
            par.push(s);
        }
        i += 1;
    }
    flush(&mut par, &mut out);
    out
}
fn row(l: &str) -> J {
    let l = l.trim().replace("\\|", "\u{1}");
    let l = l.strip_prefix('|').unwrap_or(&l);
    let l = l.strip_suffix('|').unwrap_or(l);
    J::Arr(l.split('|').map(|c| J::from(inline(&c.trim().replace('\u{1}', "|")))).collect())
}
/// "- text" or "3. text"
fn item(s: &str) -> Option<(String, &str)> {
    if let Some(r) = ["- ", "* ", "+ "].iter().find_map(|m| s.strip_prefix(m)) { return Some(("•".into(), r)) }
    let n = s.chars().take_while(char::is_ascii_digit).count();
    let r = s[n..].strip_prefix(". ").or(s[n..].strip_prefix(") "))?;
    (1..=3).contains(&n).then(|| (format!("{}.", &s[..n]), r))
}

/// `run` is what the Run button would show for approval: only shell code, and only once the block is complete
fn code_block(lang: &str, code: &str, closed: bool) -> J {
    let session = lang == "console" || lang == "shell-session"; // commands behind "$ ", output between them
    let run = if !closed { String::new() }
        else if session { code.lines().filter_map(|l| l.strip_prefix("$ ")).collect::<Vec<_>>().join("\n") }
        else if ["bash", "sh", "shell", "zsh"].contains(&lang) { code.trim().to_string() }
        else { String::new() };
    obj! { "k" => "code", "lang" => lang, "text" => code, "html" => paint(lang, code), "run" => run }
}

/// `code`, **bold**, *italic*, ~~struck~~ and [links](https://...)
pub fn inline(t: &str) -> String {
    let c: Vec<char> = t.chars().collect();
    let at = |i: usize, s: &str| s.chars().enumerate().all(|(k, x)| c.get(i + k) == Some(&x));
    let find = |from: usize, s: &str| (from..c.len()).find(|j| at(*j, s));
    let text = |a: usize, z: usize| c[a..z].iter().collect::<String>();
    let mut out = String::new();
    let mut open: Vec<(&str, &str)> = vec![];
    let mut i = 0;
    'next: while i < c.len() {
        if c[i] == '\\' && c.get(i + 1).is_some_and(char::is_ascii_punctuation) {
            out.push_str(&esc(&c[i + 1].to_string()));
            i += 2;
            continue;
        }
        if c[i] == '`' {
            let n = c[i..].iter().take_while(|x| **x == '`').count();
            if let Some(e) = find(i + n, &"`".repeat(n)) {
                let code = esc(text(i + n, e).trim()).replace([' ', '\n'], "&nbsp;");
                out.push_str(&format!("<span style=\"font-family:'JetBrainsMono Nerd Font','JetBrains Mono','Noto Sans Mono',monospace; color:#c9d3e0; background-color:#22ffffff;\">&nbsp;{code}&nbsp;</span>"));
                i = e + n;
                continue;
            }
        }
        for (mark, tag) in [("**", "b"), ("__", "b"), ("~~", "s"), ("*", "i"), ("_", "i")] {
            if !at(i, mark) { continue }
            let n = mark.len();
            let before = i.checked_sub(1).map(|j| c[j]);
            let after = c.get(i + n).copied();
            let closes = open.last().is_some_and(|o| o.0 == mark) && before.is_some_and(|x| !x.is_whitespace());
            let opens = !open.iter().any(|o| o.0 == mark)
                && after.is_some_and(|x| !x.is_whitespace())
                && !(mark.starts_with('_') && before.is_some_and(char::is_alphanumeric)) // snake_case
                && find(i + n + 1, mark).is_some();
            if closes {
                out.push_str(&format!("</{tag}>"));
                open.pop();
            } else if opens {
                out.push_str(&format!("<{tag}>"));
                open.push((mark, tag));
            } else {
                continue;
            }
            i += n;
            continue 'next;
        }
        if c[i] == '[' {
            if let Some((e, z)) = find(i, "](").and_then(|e| find(e, ")").map(|z| (e, z))) {
                let (name, url) = (text(i + 1, e), text(e + 2, z));
                if !name.contains(['\n', '[']) {
                    out.push_str(&link(url.split(' ').next().unwrap_or(""), &name));
                    i = z + 1;
                    continue;
                }
            }
        }
        if at(i, "https://") || at(i, "http://") {
            let e = (i..c.len()).find(|j| c[*j].is_whitespace() || "<>\"'`)*".contains(c[*j])).unwrap_or(c.len());
            let url = text(i, e);
            let url = url.trim_end_matches(['.', ',', ':', ';', '!', '?']);
            out.push_str(&link(url, url));
            i += url.chars().count();
            continue;
        }
        if c[i] == '\n' { out.push(' ') } else { out.push_str(&esc(&c[i].to_string())) }
        i += 1;
    }
    while let Some((_, tag)) = open.pop() { out.push_str(&format!("</{tag}>")) }
    out
}
/// Only web addresses become links. When the text looks like another address, the real one is shown too.
fn link(url: &str, name: &str) -> String {
    if !url.starts_with("https://") && !url.starts_with("http://") { return esc(name) }
    let host = |u: &str| u.split("://").nth(1).unwrap_or(u).split('/').next().unwrap_or("").to_lowercase();
    let claims = name != url && name.contains('.') && !name.contains(' ') && host(name) != host(url);
    let real = if claims { format!(" ({})", esc(&host(url))) } else { String::new() };
    format!("<a href=\"{}\" style=\"color:#a9c1e2;\">{}</a>{real}", esc(url), esc(name))
}

const WORDS: &str = " fn let mut pub use mod impl struct enum trait match if else for while loop return break continue in as where self Self const static async await move ref type unsafe crate super dyn def class import from with try except finally raise lambda pass yield global nonlocal not and or is None True False function local end then do elif repeat until nil var new delete typeof instanceof export default extends this null undefined true false void int char float double long short unsigned signed bool auto typedef switch case sizeof package func go defer chan range select map interface fi done esac echo exit set readonly property signal required component ";
const HASH: &[&str] = &["", "bash", "sh", "shell", "zsh", "fish", "console", "shell-session", "python", "py", "yaml", "yml", "toml", "ini", "conf", "ruby", "perl", "make", "makefile", "dockerfile", "nix", "r", "hyprlang"];

/// Colours for code: comments, texts, numbers, keywords and calls. One reader for all languages.
pub fn paint(lang: &str, code: &str) -> String {
    let raw = |s: &str| esc(s).replace('\t', "    ").replace(' ', "&nbsp;").replace('\n', "<br>");
    let col = |s: &str, k: &str| format!("<span style=\"color:{k};\">{}</span>", raw(s));
    if ["text", "txt", "plain", "plaintext", "output"].contains(&lang) || code.len() > 40000 { return raw(code) }
    if lang == "diff" {
        let line = |l: &str| match l.chars().next() { Some('+') => col(l, "#a8cf9a"), Some('-') => col(l, "#e59a94"), Some('@') => col(l, "#8fa0b5"), _ => raw(l) };
        return code.lines().map(line).collect::<Vec<_>>().join("<br>");
    }
    let c: Vec<char> = code.chars().collect();
    let hash = HASH.contains(&lang);
    let dash = ["lua", "sql", "haskell"].contains(&lang);
    let slash = !hash && !dash;
    let mut out = String::new();
    let mut i = 0;
    while i < c.len() {
        let (a, x) = (i, c[i]);
        let next = c.get(i + 1).copied();
        let before = i.checked_sub(1).map(|j| c[j]);
        let comment = hash && x == '#' && before.map_or(true, char::is_whitespace) || slash && x == '/' && next == Some('/') && before != Some(':') || dash && x == '-' && next == Some('-');
        let lifetime = lang == "rust" && x == '\'' && c.get(i + 2) != Some(&'\'') && next != Some('\\');
        if comment {
            while i < c.len() && c[i] != '\n' { i += 1 }
        } else if slash && x == '/' && next == Some('*') {
            i += 3;
            while i < c.len() && !(c[i] == '/' && c[i - 1] == '*') { i += 1 }
            i = (i + 1).min(c.len());
        } else if x == '"' || x == '`' && !hash || x == '\'' && !lifetime {
            i += 1;
            while i < c.len() && c[i] != x && !(c[i] == '\n' && x == '\'' && !hash) { i += if c[i] == '\\' { 2 } else { 1 } }
            i = (i + 1).min(c.len());
        } else if x.is_ascii_digit() {
            while i < c.len() && (c[i].is_ascii_alphanumeric() || c[i] == '.' || c[i] == '_') { i += 1 }
        } else if x.is_alphabetic() || x == '_' || x == '$' {
            i += 1;
            while i < c.len() && (c[i].is_alphanumeric() || c[i] == '_') { i += 1 }
        } else if hash && x == '-' && before.map_or(true, |b| b == ' ') && next.is_some_and(|n| n.is_alphabetic() || n == '-') {
            while i < c.len() && !c[i].is_whitespace() && c[i] != '=' { i += 1 }
        } else {
            i += 1;
        }
        let s: String = c[a..i].iter().collect();
        out.push_str(&match x {
            _ if comment || s.starts_with("/*") && slash => col(&s, "#7d8694"),
            '"' | '`' | '\'' if s.len() > 1 => col(&s, "#b5cfa3"),
            '0'..='9' => col(&s, "#e3b58c"),
            '$' => col(&s, "#d5b8dd"),
            '-' if s.len() > 1 => col(&s, "#c4b7a0"),
            _ if (x.is_alphabetic() || x == '_') && WORDS.contains(&format!(" {s} ")) => col(&s, "#a7bfe8"),
            _ if (x.is_alphabetic() || x == '_') && c.get(i) == Some(&'(') => col(&s, "#dfe6f2"),
            _ => raw(&s),
        });
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn pieces() {
        let b = blocks("# Hi\n\nSome **bold** and `a<b`\n- one\n- [x] two\n\n```bash\nls -la # x\n```\n| a | b |\n|---|---|\n| 1 | 2 |\n> said\n\n---");
        assert_eq!(b.iter().map(|x| x.s("k")).collect::<Vec<_>>(), ["h", "p", "li", "li", "code", "table", "q", "hr"]);
        assert!(b[1].s("html").contains("<b>bold</b>") && b[1].s("html").contains("a&lt;b"));
        assert_eq!(b[3].s("mark"), "☑");
        assert_eq!(b[4].s("run"), "ls -la # x");
        assert_eq!(b[5].get("rows").arr().len(), 2);
    }
    #[test]
    fn nothing_is_fetched_or_injected() {
        for t in ["![x](https://evil.example/a.png)", "<img src=\"https://evil.example/a.png\">", "[<img src=x>](https://a.example)", "`<img src=x>`", "| <img src=x> | b |\n|---|---|", "```html\n<img src=x>\n```", "```<img\n```", "[a](https://a.example/\"><img src=x>)"] {
            let j = J::Arr(blocks(t));
            for b in j.arr() {
                for h in std::iter::once(b.s("html").to_string()).chain(b.get("rows").arr().iter().flat_map(|r| r.arr().iter().map(|c| c.str().unwrap_or("").to_string()))) { assert!(!h.contains("<img"), "{t}\n-> {h}") }
            }
        }
        for t in ["[x](javascript:alert(1))", "[x](file:///etc/passwd)", "[x](qrc:/a)"] { assert!(!inline(t).contains("href"), "{t}") }
        assert!(inline("[bank.example](https://evil.example/x)").contains("(evil.example)"));
    }
    #[test]
    fn only_complete_shell_code_can_be_offered() {
        let run = |t: &str| blocks(t)[0].s("run").to_string();
        assert_eq!(run("```bash\nls"), "", "still being written");
        assert_eq!(run("```python\nprint(1)\n```"), "");
        assert_eq!(run("```\nls\n```"), "", "no language given");
        assert_eq!(run("```sh\nls\n```"), "ls");
        assert_eq!(run("```console\n$ ls\na.txt\n$ pwd\n```"), "ls\npwd");
    }
    #[test]
    fn plain_text_stays_plain() { for t in ["snake_case_name", "2 * 3 * 4", "a ** b", "x [y] z"] { assert_eq!(inline(t), t) } }
    #[test]
    fn strange_text_is_survived() {
        for t in ["`", "**", "[", "```", "~~~", "|", "\\", "é**ü", "[a](", "- ", "#", ">", "**a*b**c*", "1.", "é|ü\n-|-\nö", "  ```\n\u{3000}x\n```"] { blocks(t); }
        for l in ["", "rust", "lua", "diff", "c"] { for t in ["\"", "'\\", "/*", "/*/", "é", "$", "-", "--", "\"\\"] { paint(l, t); } }
    }
}
