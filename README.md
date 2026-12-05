# Kia VPN

A small, simple VPN client for people who already have servers or subscription links. It does not sell or provide any servers.

- **Protocols:** Outline (Shadowsocks, including `ssconf://` keys), V2Ray (vless / vmess / trojan through [sing-box](https://github.com/SagerNet/sing-box)), OpenVPN, and SoftEther (through its OpenVPN mode).
- **Windows only:** PPTP and L2TP (through Windows' own dialer).
- **Platforms:** Android (phones and Android TV, 32- and 64-bit ARM), Windows (installer and portable), and a Chrome/Firefox extension.
- **Subscriptions:** plain or base64 link lists and the JSON list of Xray configs (v2rayN style). Each list keeps its own name and can be updated or deleted on its own.
- **Routing:** everything, or only selected apps (Android, and Windows with administrator rights). Kill switch for OpenVPN.
- **Interface languages:** Persian, English, Arabic, Turkish, Russian, Chinese, French, Spanish, Portuguese.

## Privacy
Servers and links are stored only on your device. The app has no accounts, no analytics and no backend. The installers and the repository contain no servers or keys.

## Download
Built files are published in the Releases section. To build it yourself, read [docs/BUILD.md](docs/BUILD.md).

## Layout
```
app/        Flutter app (Android, Android TV, Windows) + Inno Setup installer
extension/  Chrome/Firefox extension and its local helper (Python, standard library only)
docs/       build notes
tools/      script that fetches the third-party binaries
```

## Status
Used by its author. Tested on real devices: Outline, V2Ray and OpenVPN on Android and Windows. Not verified on real hardware: Android TV, SoftEther end to end, PPTP/L2TP on Windows. There is no iOS version.

## Third-party software
sing-box (GPL-3.0), ics-openvpn and OpenVPN (GPL-2.0), hev-socks5-tunnel (MIT), and the Flutter packages listed in `app/pubspec.yaml`. The Vazirmatn font (OFL) is bundled in the extension and the app.

## License
Copyright (C) 2026 Amirreza Taghavi. GPL-3.0, see [LICENSE](LICENSE).

---

## فارسی
Kia VPN یک برنامه ساده برای وصل شدن با سرور یا لینک اشتراکی است که خودتان دارید. این برنامه سرور یا اشتراک نمی‌فروشد.
پروتکل‌ها: Outline و V2Ray و OpenVPN و SoftEther؛ PPTP و L2TP فقط در ویندوز. برای اندروید (گوشی و تی‌وی)، ویندوز و افزونه کروم/فایرفاکس.
همه سرورها و لینک‌ها فقط روی دستگاه خودتان ذخیره می‌شوند. راهنمای ساخت: [docs/BUILD.md](docs/BUILD.md).
