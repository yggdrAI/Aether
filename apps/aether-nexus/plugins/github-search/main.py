"""Searches public repositories. Only what is typed behind the command goes to api.github.com."""
import json, sys, urllib.error, urllib.parse, urllib.request
ask = json.load(sys.stdin); head = {"User-Agent": "desktop-launcher", "Accept": "application/vnd.github+json"}
if ask.get("secrets", {}).get("token"): head["Authorization"] = "Bearer " + ask["secrets"]["token"]
url = "https://api.github.com/search/repositories?per_page=20&q=" + urllib.parse.quote(ask["input"]["words"])
try:
    with urllib.request.urlopen(urllib.request.Request(url, headers=head), timeout=9) as r: found = json.load(r)["items"]
except urllib.error.HTTPError as e:
    print(json.dumps({"error": "GitHub's limit is reached. Try again in a minute." if e.code in (403, 429) else f"GitHub answered with {e.code}"})); sys.exit()
except OSError:
    print(json.dumps({"error": "No connection to GitHub"})); sys.exit()
print(json.dumps({"type": "list", "items": [{"title": r["full_name"], "subtitle": f"★ {r['stargazers_count']:,}  {r['description'] or ''}", "icon": "code", "open": r["html_url"], "copy": r["clone_url"]} for r in found]}))
