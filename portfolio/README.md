# Portfolio top page source

- `index.html` — editable source of the top page
- `make-single.py` — builds `index-single.html` with all icons embedded
  as data URIs (PNG icons are fetched from public sources when missing,
  so they are not kept in git). Requires Pillow.
- `SPEC.md` — design decisions and change log
- `icons/` — SVG icons (PNGs are fetched at build time)

Build and publish:

```sh
cd portfolio
python3 make-single.py
cp index-single.html ../docs/index.html
```

Visual audit (also runs as a pre-push hook, see `.githooks/pre-push`):

```sh
python3 -m http.server 8000 --directory docs &
python3 tools/audit.py http://127.0.0.1:8000/
```
