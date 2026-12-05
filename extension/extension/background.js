// Kia browser VPN - background. Works in Chrome (service worker + PAC) and Firefox (proxy.onRequest).
// The extension only decides WHICH requests of THIS browser go to the local helper's port; the helper (kia_core.py) runs the tunnel.
const PROXY = { host: "127.0.0.1", port: 10818 };
const API = "http://127.0.0.1:17890";
const DEFAULT_SITES = [
  "google.com", "googleapis.com", "gstatic.com", "googleusercontent.com", "ggpht.com", "youtube.com", "youtu.be", "ytimg.com", "googlevideo.com",
  "instagram.com", "cdninstagram.com", "facebook.com", "fbcdn.net", "whatsapp.com", "whatsapp.net", "t.me", "telegram.org", "x.com", "twitter.com", "twimg.com",
  "github.com", "githubusercontent.com", "reddit.com", "discord.com", "medium.com", "openai.com", "chatgpt.com", "anthropic.com", "claude.ai", "wikipedia.org", "ipify.org",
  "goog", "usercontent.goog", "run.app", "google.dev", "withgoogle.com", "gvt1.com", "gvt2.com", "google-analytics.com", "googletagmanager.com", "recaptcha.net", "blogger.com", "firebaseapp.com", "web.app"
];

async function getState() {
  return chrome.storage.local.get({ mode: "all", sites: DEFAULT_SITES, connected: false });
}

function hostMatches(host, sites) {
  host = host.toLowerCase();
  return sites.some((d) => host === d || host.endsWith("." + d));
}

function isLocal(host) {
  return !host.includes(".") || host === "localhost" || /\.(local|lan|internal)$/.test(host) ||
    /^(127\.|10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2[0-9]|3[01])\.)/.test(host);
}

// PAC script for Chrome. Sites are matched as "domain or any subdomain"; local/company addresses always go direct.
function buildPac(mode, sites) {
  const list = JSON.stringify(sites.map((d) => String(d).trim().toLowerCase()).filter(Boolean));
  const p = "SOCKS5 " + PROXY.host + ":" + PROXY.port + "; SOCKS " + PROXY.host + ":" + PROXY.port;
  return "function FindProxyForURL(url, host) {\n" +
    "  host = host.toLowerCase();\n" +
    "  if (isPlainHostName(host) || host === 'localhost' || /\\.(local|lan|internal)$/.test(host)) return 'DIRECT';\n" +
    "  if (/^(127\\.|10\\.|192\\.168\\.|169\\.254\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.)/.test(host)) return 'DIRECT';\n" +
    (mode === "all" ? "  return '" + p + "';\n" :
      "  var l = " + list + ";\n  for (var i = 0; i < l.length; i++) { var d = l[i];\n" +
      "    if (host === d || (host.length > d.length && host.substr(host.length - d.length - 1) === '." + "' + d)) return '" + p + "'; }\n" +
      "  return 'DIRECT';\n") + "}";
}

async function applyChrome() {
  const { mode, sites, connected } = await getState();
  if (!connected || mode === "off") {
    await chrome.proxy.settings.clear({ scope: "regular" });
  } else {
    await chrome.proxy.settings.set({ value: { mode: "pac_script", pacScript: { data: buildPac(mode, sites) } }, scope: "regular" });
  }
  paintBadge(connected && mode !== "off", mode);
}

function paintBadge(on, mode) {
  chrome.action.setBadgeText({ text: on ? (mode === "all" ? "ALL" : "ON") : "" });
  chrome.action.setBadgeBackgroundColor({ color: mode === "all" ? "#0b7a4b" : "#b26a00" });
}

async function apply() {
  if (chrome.proxy && chrome.proxy.onRequest) {   // Firefox: the decision is made per request below
    const { mode, connected } = await getState();
    paintBadge(connected && mode !== "off", mode);
    return;
  }
  return applyChrome();
}

// Firefox: per-request routing. Registered at top level so it survives event-page restarts.
if (chrome.proxy && chrome.proxy.onRequest) {
  chrome.proxy.onRequest.addListener(async (details) => {
    const { mode, sites, connected } = await getState();
    if (!connected || mode === "off") return { type: "direct" };
    let host = "";
    try { host = new URL(details.url).hostname; } catch (e) { return { type: "direct" }; }
    if (isLocal(host)) return { type: "direct" };
    if (mode === "all" || hostMatches(host, sites)) return { type: "socks", host: PROXY.host, port: PROXY.port, proxyDNS: true };
    return { type: "direct" };
  }, { urls: ["<all_urls>"] });
}

// If the helper stops (computer restart, window closed), a leftover proxy setting would break browsing: drop it.
async function watchdog() {
  const { connected } = await getState();
  if (!connected) return;
  try {
    const r = await fetch(API + "/status", { headers: { "X-Kia-Client": "1" } });
    const s = await r.json();
    if (s.running) return;
  } catch (e) { /* helper not running */ }
  await chrome.storage.local.set({ connected: false });
  await apply();
}

chrome.runtime.onInstalled.addListener(apply);
chrome.runtime.onStartup.addListener(() => { watchdog(); });
chrome.alarms.create("watchdog", { periodInMinutes: 1 });
chrome.alarms.onAlarm.addListener((a) => { if (a.name === "watchdog") watchdog(); });
chrome.runtime.onMessage.addListener((msg, _s, reply) => {
  if (msg && msg.type === "apply") { apply().then(() => reply({ ok: true })); return true; }
  if (msg && msg.type === "defaults") { reply({ sites: DEFAULT_SITES }); }
});
