#!/usr/bin/env python3
"""Adds to Dolphin's sidebar what is missing; what is there stays where it is. places.py FILE HOME"""
import sys, re, time
f, h = sys.argv[1:3]; s = open(f).read(); n = 0
def add(url, title, icon, after=None, first=False):
    global s, n
    if f'href="{url}"' in s: return
    n += 1; b = f''' <bookmark href="{url}">
  <title>{title}</title>
  <info>
   <metadata owner="http://freedesktop.org">
    <bookmark:icon name="{icon}"/>
   </metadata>
   <metadata owner="http://www.kde.org">
    <ID>{int(time.time())}/{100 + n}</ID>
   </metadata>
  </info>
 </bookmark>
'''
    m = re.search(rf' <bookmark href="{re.escape(after)}">.*?</bookmark>\n', s, re.S) if after else None
    at = m.end() if m else s.index("</xbel>"); s = s[:at] + b + s[at:]
home = "file://" + h
add("file:///usr/share/applications", "Applications", "applications-all", home + "/Videos"); add(home + "/Projects", "Projects", "folder-development", home + "/Videos")
add("file:///", "System", "drive-harddisk-root", "trash:/")
if "--recent" in sys.argv: add("recentlyused:/files", "Recent Files", "document-open-recent", "trash:/"); add("recentlyused:/locations", "Recent Folders", "folder-open-recent", "recentlyused:/files")
open(f, "w").write(s); print(n, "added")
