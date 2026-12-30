#!/usr/bin/env python3
"""Build the single-file top page: embed every icon as a data URI.

Reads index.html next to this script, writes index-single.html.
PNG icons are not kept in git; missing ones are fetched from their
public sources (product icons from the published site, link icons
from the favicon service, WOLF-FLOW from its official site).
Requires Pillow.
"""
import base64, io, mimetypes, os, urllib.request
from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
os.chdir(BASE)

def fetch(path):
    if os.path.exists(path):
        return
    name = os.path.basename(path)
    if path.startswith("icons/products/"):
        url = f"https://youaoi.github.io/information/product-icons/{name}"
    elif name == "wolf-flow.png":
        url = "https://wolfflow.wlfproject.com/img/favicon-192.png"
    elif name == "marketplace.visualstudio.com.png":
        url = "https://marketplace.visualstudio.com/favicon.ico"
    elif name == "wolfflow.wlfproject.com.png":
        url = "https://wolfflow.wlfproject.com/img/favicon-192.png"
    elif path.startswith("icons/links/") and name.endswith(".png"):
        url = f"https://www.google.com/s2/favicons?domain={name[:-4]}&sz=64"
    else:
        raise FileNotFoundError(path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    open(path, "wb").write(urllib.request.urlopen(req, timeout=30).read())
    print("fetched", path)

def datauri(path):
    fetch(path)
    if path.endswith(".png"):
        im = Image.open(path).convert("RGBA")
        if max(im.size) > 160:
            im.thumbnail((160, 160))
            buf = io.BytesIO(); im.save(buf, "PNG", optimize=True)
            return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
    mime = mimetypes.guess_type(path)[0] or "application/octet-stream"
    return f"data:{mime};base64," + base64.b64encode(open(path, "rb").read()).decode()

s = open("index.html").read()
import re
for f in sorted(set(re.findall(r"product-icons/([\w.\-]+)", s))):
    s = s.replace(f"https://youaoi.github.io/information/product-icons/{f}",
                  datauri(f"icons/products/{f}"))
for p in sorted(set(re.findall(r"icons/[\w./\-]+\.(?:png|svg)", s))):
    if p.startswith("icons/products/"):
        continue
    s = s.replace(p, datauri(p))
open("index-single.html", "w").write(s)
print("single", len(s))
