import QtQuick
import qs.core
// A name in which the letters you typed stand out
T {
    id: root
    property string say: ""
    property bool lit: false
    property bool off: false
    readonly property var hits: off ? [] : find(say.toLowerCase(), N.q.toLowerCase().trim())
    textFormat: hits.length ? Text.StyledText : Text.PlainText
    color: hits.length ? C.ink_(lit ? 0.7 : 0.62) : lit ? C.ink : C.ink_(0.84)
    text: hits.length ? paint() : say
    // The same order as the service judges by: the whole, then its words, then letters in sequence
    function find(t: string, q: string): var {
        if (!q || !t || t.length !== say.length || /^[>$?:\/~]/.test(q)) return [];
        const out = []; const put = (i, n) => { for (let k = 0; k < n; k++) if (!out.includes(i + k)) out.push(i + k); };
        const spot = w => { for (let i = t.indexOf(w); i >= 0; i = t.indexOf(w, i + 1)) if (!i || !/[\p{L}\p{N}]/u.test(t[i - 1])) return i; return t.indexOf(w); };
        if (spot(q) >= 0) { put(spot(q), q.length); return out; }
        const words = q.split(/\s+/); if (words.length > 1 && words.every(w => spot(w) >= 0)) { for (const w of words) put(spot(w), w.length); return out; }
        const heads = []; for (let i = 0; i < t.length; i++) if (/[\p{L}\p{N}]/u.test(t[i]) && (!i || !/[\p{L}\p{N}]/u.test(t[i - 1]))) heads.push(i);
        if (q.length > 1 && heads.map(i => t[i]).join("").startsWith(q)) return heads.slice(0, q.length);
        if (q.length < 3) return []; let at = 0; for (const c of q) { const i = t.indexOf(c, at); if (i < 0) return []; out.push(i); at = i + 1; } return q.length / (at - out[0]) >= 0.45 ? out : [];
    }
    function paint(): string { const safe = c => c === "&" ? "&amp;" : c === "<" ? "&lt;" : c === ">" ? "&gt;" : c; let r = "", on = false; for (let i = 0; i < say.length; i++) { const h = hits.includes(i); if (h !== on) { r += h ? "<font color=\"#ffffff\">" : "</font>"; on = h; } r += safe(say[i]); } return r + (on ? "</font>" : ""); }
}
