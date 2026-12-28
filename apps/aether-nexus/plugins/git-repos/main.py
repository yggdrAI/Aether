"""Repositories below ~/Projects. The folder is read-only here and git runs without any hooks or helpers."""
import json, os, subprocess, sys, time
ask = json.load(sys.stdin); want = ask["input"].get("name", "").lower(); end = time.time() + 7; found = []
root = next((os.path.join("/home", u, "Projects") for u in os.listdir("/home")), "") if os.path.isdir("/home") else ""
if not os.path.isdir(root):
    print(json.dumps({"error": "The folder ~/Projects does not exist"})); sys.exit()
for here, dirs, _ in os.walk(root):
    if os.path.exists(os.path.join(here, ".git")):
        found.append(here); dirs[:] = []; continue
    dirs[:] = [d for d in dirs if not d.startswith(".") and d not in ("node_modules", "target", "venv")] if here[len(root):].count("/") < 4 else []
safe = ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "safe.directory=*", "--no-optional-locks"]
def git(d, *a):
    try: return subprocess.run(["git", *safe, "-C", d, *a], capture_output=True, text=True, timeout=max(.2, end - time.time())).stdout.strip()
    except subprocess.TimeoutExpired: return ""
items = []
for d in sorted(found, key=lambda d: -os.path.getmtime(os.path.join(d, ".git"))):
    name = os.path.relpath(d, root)
    if want not in name.lower() or len(items) >= 40: continue
    n = len(git(d, "status", "--porcelain").splitlines()); last = git(d, "log", "-1", "--format=%s, %cr")
    items.append({"title": name, "subtitle": f"{git(d, 'branch', '--show-current') or 'no branch'}, {str(n) + ' changes' if n else 'clean'}" + (f"  ·  {last}" if last else ""), "icon": "commit", "open": d})
print(json.dumps({"type": "list", "items": items}))
