# Building Kia VPN

Everything below was run on Windows 11. Versions in brackets are the ones used.

## Tools
- Flutter [3.5x, Dart 3]
- JDK 17 and the Android SDK (platform 36, build-tools)
- Visual Studio Build Tools with "Desktop development with C++" (Windows build)
- Inno Setup 6 (Windows installer)
- Python 3.8+ (browser extension helper and its tests)

## 1. Third-party binaries
`powershell -ExecutionPolicy Bypass -File tools\fetch-binaries.ps1` downloads sing-box for Android and Windows.
You also need, once:
- `app/android/app/libs/openvpn.aar` - the [ics-openvpn](https://github.com/schwabe/ics-openvpn) library built as an AAR
- `app/installer/deps/OpenVPN-2.7.10-I001-amd64.msi` - from the [OpenVPN community downloads](https://openvpn.net/community-downloads/)

## 2. Android
```
cd app
flutter pub get
flutter build apk --release --target-platform android-arm,android-arm64
```
The APK contains both 32-bit and 64-bit ARM code. A 32-bit-only build crashes on phones that run a 32-bit system.

## 3. Windows
```
cd app
flutter build windows --release
```
Portable zip: copy `build\windows\x64\runner\Release` to `dist\stage_win`, put `core\sing-box.exe`, `deps\*.msi` and `installer\install-openvpn.bat` inside and zip it.
Installer: `ISCC installer\kia-vpn.iss` (reads `dist\stage_win`, writes `dist\out`).

## 4. Tests
```
cd app
set KIA_SINGBOX=path\to\sing-box.exe
flutter test
cd ..\extension
python tests\links_test.py && python tests\subs_test.py && python tests\xray_test.py
```

## 5. Browser extension
```
cd extension
python build.py          # writes dist\chrome and dist\firefox
```
Install.bat starts the helper (`core/kia_core.py`, standard library only) and prints how to load `dist\chrome` into Chrome.
For a package that needs no Python on the target PC, drop a Python "embeddable" build into `extension\python\` before zipping.

## Not covered
Nothing here has been tested on iOS or macOS. Linux is untested.
