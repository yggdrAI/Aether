"""Quick notes. Reads one JSON question, prints one JSON answer."""
import json, os, sys, time
ask = json.load(sys.stdin)
# The folder keeps its real path inside the sandbox
root = next((os.path.join("/home", u, "Documents/Notes") for u in os.listdir("/home")), "") if os.path.isdir("/home") else ""
if not os.path.isdir(root):
    print(json.dumps({"error": "The folder ~/Documents/Notes does not exist"})); sys.exit()
if ask["command"] == "note":
    text = ask["input"]["text"].strip()
    with open(os.path.join(root, time.strftime("%Y-%m-%d") + ".md"), "a", encoding="utf-8") as f:
        f.write(f"- {time.strftime('%H:%M')} {text}\n")
    print(json.dumps({"type": "text", "text": "Noted: " + text})); sys.exit()
words = ask["input"].get("words", "").lower().split(); items = []
for name in sorted(os.listdir(root), reverse=True):
    if not name.endswith(".md"): continue
    path = os.path.join(root, name)
    try: lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
    except OSError: continue
    for line in reversed(lines):
        if line.strip() and all(w in line.lower() for w in words):
            items.append({"title": line.lstrip("-# ").strip(), "subtitle": name[:-3], "icon": "sticky_note_2", "open": path})
    if len(items) >= 60: break
print(json.dumps({"type": "list", "items": items[:60]}))
