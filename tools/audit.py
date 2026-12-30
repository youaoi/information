#!/usr/bin/env python3
"""Visual audit for the portfolio top page (standalone Playwright).

Serves docs/ locally is the caller's job; pass the URL to check.
Checks rendered sizes, not CSS declarations:
- link icons <= 16px everywhere (hero/footer/cards/result)
- product icons keep fixed boxes (52/66/72px), no broken images
- no horizontal scrolling, recommendation flow NO->YES->YES
Usage: python3 tools/audit.py [url]   (default http://127.0.0.1:8000/)
"""
import json, sys
from playwright.sync_api import sync_playwright

URL = sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:8000/"
AUDIT_JS = r"""() => {
  const out = {violations: [], counts: {}};
  const size = el => { const r = el.getBoundingClientRect(); return [Math.round(r.width), Math.round(r.height)]; };
  document.querySelectorAll('img.link-icon').forEach(img => {
    const [w, h] = size(img);
    if (w > 16 || h > 16) out.violations.push(`link-icon ${w}x${h} in "${img.closest('a')?.textContent.trim().slice(0,30)}"`);
  });
  out.counts.linkIcons = document.querySelectorAll('img.link-icon').length;
  document.querySelectorAll('.card img:not(.link-icon), .feat img:not(.link-icon), .res-item img:not(.link-icon)').forEach(img => {
    const [w, h] = size(img);
    if (![52, 66, 72].includes(w) || w !== h) out.violations.push(`product-icon ${w}x${h}`);
    if (img.complete && img.naturalWidth === 0 && img.getAttribute('src')) out.violations.push(`broken image ${img.src.slice(0,60)}`);
  });
  out.counts.productIcons = document.querySelectorAll('.card img:not(.link-icon), .feat img:not(.link-icon), .res-item img:not(.link-icon)').length;
  window.scrollTo(100, 0);
  if (window.scrollX > 0) out.violations.push(`horizontal scroll possible scrollX=${window.scrollX}`);
  window.scrollTo(0, 0);
  return out;
}"""

ok = True
with sync_playwright() as p:
    browser = p.chromium.launch()
    for label, w, h in [("phone 390", 390, 844), ("desktop 1280", 1280, 900)]:
        page = browser.new_page(viewport={"width": w, "height": h})
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.goto(URL, wait_until="networkidle")
        for tag in ["initial", "result"]:
            if tag == "result":
                page.click("#btnNo"); page.wait_for_timeout(700)
                page.click("#btnYes"); page.wait_for_timeout(700)
                page.click("#btnYes"); page.wait_for_timeout(1800)
            a = page.evaluate(AUDIT_JS)
            print(f"== {label} [{tag}] counts={a['counts']}")
            for v in a["violations"]:
                print(f"  NG {v}"); ok = False
            if not a["violations"]:
                print("  OK")
        for e in errors:
            print(f"  NG console: {e}"); ok = False
        page.close()
    browser.close()
print("AUDIT", "PASS" if ok else "FAIL")
sys.exit(0 if ok else 1)
