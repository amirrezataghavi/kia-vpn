"""Builds dist/chrome (load unpacked) and dist/firefox (+ .zip files). Run: python build.py"""
import os, shutil, zipfile
H = os.path.dirname(os.path.abspath(__file__)); E = os.path.join(H, "extension"); D = os.path.join(H, "dist")
shutil.rmtree(D, ignore_errors=True)
for t in ("chrome", "firefox"):
    out = os.path.join(D, t); os.makedirs(out)
    for f in ("background.js", "popup.html", "popup.css", "popup.js", "i18n.js"):
        shutil.copy(os.path.join(E, f), out)
    shutil.copytree(os.path.join(E, "icons"), os.path.join(out, "icons"))
    shutil.copytree(os.path.join(E, "fonts"), os.path.join(out, "fonts"))
    shutil.copy(os.path.join(E, "manifest.%s.json" % t), os.path.join(out, "manifest.json"))
    with zipfile.ZipFile(os.path.join(D, "kia-vpn-%s.zip" % t), "w", zipfile.ZIP_DEFLATED) as z:
        for r, _, fs in os.walk(out):
            for f in fs:
                p = os.path.join(r, f); z.write(p, os.path.relpath(p, out))
print("ok:", os.listdir(D))
