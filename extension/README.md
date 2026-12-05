# Kia VPN browser extension

A Chrome/Firefox extension plus a small local helper (`core/kia_core.py`, Python standard library only) that runs sing-box on `127.0.0.1:10818`. The extension points only the browser at that port; nothing else on the computer is touched (no TUN, no system proxy).

Build: `python build.py` (writes `dist/chrome` and `dist/firefox`). Tests: `python tests/links_test.py`, `subs_test.py`, `xray_test.py`, `node tests/pac_test.js`.
Install on Windows: run `Install.bat`, then load `dist/chrome` as an unpacked extension. Remove with `Uninstall.bat`.
Only the extension (it sends the header `X-Kia-Client`) may call the helper API on `127.0.0.1:17890`.
