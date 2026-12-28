//! The library: one row for each aether-capture. The files themselves stay ordinary files in your folders.
use rusqlite::{params, params_from_iter, types::Value as V, Connection, Result, Row};
use serde_json::{json, Value};
pub const COLS: &str = "id,path,kind,created,w,h,duration,fps,size,audio,app,workspace,display,ocr,codes,tags,collection,fav,hash,parent,private,category,note";
pub fn open(p: &std::path::Path) -> Result<Connection> {
    let c = Connection::open(p)?; c.busy_timeout(std::time::Duration::from_secs(3))?;
    c.execute_batch("PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON;
        CREATE TABLE IF NOT EXISTS captures(id INTEGER PRIMARY KEY AUTOINCREMENT, path TEXT UNIQUE NOT NULL, kind TEXT NOT NULL, created REAL NOT NULL, w INT, h INT, duration REAL, fps REAL, size INT, audio TEXT DEFAULT '', app TEXT DEFAULT '', workspace TEXT DEFAULT '', display TEXT DEFAULT '', ocr TEXT DEFAULT '', codes TEXT DEFAULT '', tags TEXT DEFAULT '', collection TEXT DEFAULT '', fav INT DEFAULT 0, hash INT, parent INT, private INT DEFAULT 0, category TEXT DEFAULT '', note TEXT DEFAULT '', lines TEXT DEFAULT '', edit TEXT DEFAULT '');
        CREATE INDEX IF NOT EXISTS by_time ON captures(created DESC);
        CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS runs(id INTEGER PRIMARY KEY, t REAL, flow TEXT, capture INT, ok INT, what TEXT);")?;
    Ok(c)
}
fn row(r: &Row) -> Result<Value> {
    let s = |i: usize| r.get::<_, Option<String>>(i).map(|x| x.unwrap_or_default()); let n = |i: usize| r.get::<_, Option<f64>>(i); let i = |i: usize| r.get::<_, Option<i64>>(i);
    Ok(json!({ "id": i(0)?, "path": s(1)?, "kind": s(2)?, "created": n(3)?, "w": i(4)?, "h": i(5)?, "duration": n(6)?, "fps": n(7)?, "size": i(8)?, "audio": s(9)?, "app": s(10)?, "workspace": s(11)?, "display": s(12)?, "ocr": s(13)?, "codes": s(14)?, "tags": s(15)?.split(',').filter(|t| !t.is_empty()).collect::<Vec<_>>(), "collection": s(16)?, "fav": i(17)? == Some(1), "hash": i(18)?.map(|h| format!("{h:x}")), "parent": i(19)?, "private": i(20)? == Some(1), "category": s(21)?, "note": s(22)? }))
}
pub fn one(c: &Connection, id: i64) -> Option<Value> { c.query_row(&format!("SELECT {COLS} FROM captures WHERE id=?"), [id], row).ok() }
pub fn insert(c: &Connection, v: &Value) -> Result<i64> {
    let s = |k: &str| v[k].as_str().unwrap_or("").to_string();
    c.execute("INSERT INTO captures(path,kind,created,w,h,duration,fps,size,audio,app,workspace,display,hash,parent,category,edit) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
        params![s("path"), s("kind"), v["created"].as_f64(), v["w"].as_i64(), v["h"].as_i64(), v["duration"].as_f64(), v["fps"].as_f64(), v["size"].as_i64(), s("audio"), s("app"), s("workspace"), s("display"), v["hash"].as_i64(), v["parent"].as_i64(), s("category"), s("edit")])?;
    Ok(c.last_insert_rowid())
}
pub fn set(c: &Connection, id: i64, k: &str, v: impl rusqlite::ToSql) -> Result<usize> {
    assert!(["path", "size", "ocr", "codes", "tags", "collection", "fav", "private", "category", "note", "lines", "edit", "kind", "w", "h", "duration", "fps"].contains(&k)); c.execute(&format!("UPDATE captures SET {k}=? WHERE id=?"), params![v, id])
}
pub fn text(c: &Connection, id: i64, k: &str) -> String { assert!(["lines", "edit"].contains(&k)); c.query_row(&format!("SELECT {k} FROM captures WHERE id=?"), [id], |r| r.get::<_, Option<String>>(0)).ok().flatten().unwrap_or_default() }
/// Words must all be found: in the name, the program, tags, collection, codes or the text in the picture
pub fn list(c: &Connection, q: &Value) -> Result<Value> {
    let mut w = vec!["1=1".to_string()]; let mut a: Vec<V> = vec![]; let s = |k: &str| q[k].as_str().unwrap_or("").to_string();
    for t in s("q").split_whitespace().take(8) { let p = format!("%{}%", t.replace('\\', "\\\\").replace('%', "\\%").replace('_', "\\_")); w.push("(path LIKE ? ESCAPE '\\' OR app LIKE ? ESCAPE '\\' OR tags LIKE ? ESCAPE '\\' OR collection LIKE ? ESCAPE '\\' OR codes LIKE ? ESCAPE '\\' OR ocr LIKE ? ESCAPE '\\' OR category LIKE ? ESCAPE '\\' OR note LIKE ? ESCAPE '\\')".into()); for _ in 0..8 { a.push(V::Text(p.clone())) } }
    match s("kind").as_str() { "" => {} "fav" => w.push("fav=1".into()), "edited" => w.push("parent IS NOT NULL AND kind='shot'".into()), k => { w.push("kind=?".into()); a.push(V::Text(k.into())) } }
    for k in ["collection", "category"] { if !s(k).is_empty() { w.push(format!("{k}=?")); a.push(V::Text(s(k))) } }
    if !s("tag").is_empty() { w.push("(','||tags||',') LIKE ?".into()); a.push(V::Text(format!("%,{},%", s("tag")))) }
    if let Some(l) = q["ids"].as_array() { w.push(format!("id IN ({})", l.iter().filter_map(|x| x.as_i64()).map(|x| x.to_string()).collect::<Vec<_>>().join(","))) }
    let by = match s("sort").as_str() { "old" => "created", "name" => "path COLLATE NOCASE", "large" => "size DESC", "long" => "duration DESC", _ => "created DESC" }; let w = w.join(" AND ");
    let n: i64 = c.query_row(&format!("SELECT count(*) FROM captures WHERE {w}"), params_from_iter(a.iter()), |r| r.get(0))?;
    let (l, o) = (q["limit"].as_i64().unwrap_or(120).clamp(1, 500), q["offset"].as_i64().unwrap_or(0).max(0));
    let mut st = c.prepare(&format!("SELECT {COLS} FROM captures WHERE {w} ORDER BY {by}, id DESC LIMIT {l} OFFSET {o}"))?; let rows: Vec<Value> = st.query_map(params_from_iter(a.iter()), row)?.collect::<Result<_>>()?;
    Ok(json!({ "total": n, "offset": o, "rows": rows }))
}
/// Names of collections and tags, and what the library holds
pub fn facts(c: &Connection) -> Result<Value> {
    let col = |q: &str| -> Result<Vec<String>> { let mut s = c.prepare(q)?; let r = s.query_map([], |r| r.get(0))?.collect::<Result<Vec<String>>>(); r };
    let mut tags: Vec<String> = col("SELECT DISTINCT tags FROM captures WHERE tags<>''")?.iter().flat_map(|t| t.split(',').map(String::from).collect::<Vec<_>>()).collect(); tags.sort(); tags.dedup();
    let mut s = c.prepare("SELECT kind,count(*),coalesce(sum(size),0) FROM captures GROUP BY kind")?; let mut kinds = serde_json::Map::new();
    for r in s.query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, i64>(1)?, r.get::<_, i64>(2)?)))? { let (k, n, b) = r?; kinds.insert(k, json!({ "n": n, "bytes": b })); }
    let favs: i64 = c.query_row("SELECT count(*) FROM captures WHERE fav=1", [], |r| r.get(0))?; let edited: i64 = c.query_row("SELECT count(*) FROM captures WHERE parent IS NOT NULL AND kind='shot'", [], |r| r.get(0))?;
    Ok(json!({ "collections": col("SELECT DISTINCT collection FROM captures WHERE collection<>'' ORDER BY 1")?, "categories": col("SELECT DISTINCT category FROM captures WHERE category<>'' ORDER BY 1")?, "tags": tags, "kinds": kinds, "favs": favs, "edited": edited }))
}
