const vm = require("vm"), fs = require("fs");
const noop = () => {}; const ev = { addListener: noop };
const chrome = { storage: { local: { get: async (d) => d } }, runtime: { onInstalled: ev, onStartup: ev, onMessage: ev }, alarms: { create: noop, onAlarm: ev }, action: {}, proxy: { settings: {} } };
const ctx = { chrome, URL, console, fetch: noop }; vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../extension/background.js", "utf8") + "\nthis.buildPac=buildPac;this.hostMatches=hostMatches;this.isLocal=isLocal;", ctx);
function pac(mode, sites, host) {
  const s = {}; vm.createContext(s);
  vm.runInContext("function isPlainHostName(h){return h.indexOf('.')<0}\n" + ctx.buildPac(mode, sites) + "\nthis.r=FindProxyForURL('x','" + host + "')", s); return s.r;
}
let bad = 0; const eq = (a, b, m) => { if (a !== b) { bad++; console.log("FAIL", m, a); } };
const P = "SOCKS5 127.0.0.1:10818; SOCKS 127.0.0.1:10818";
eq(pac("smart", ["google.com"], "google.com"), P, "exact");
eq(pac("smart", ["google.com"], "www.google.com"), P, "sub");
eq(pac("smart", ["google.com"], "notgoogle.com"), "DIRECT", "no partial");
eq(pac("smart", ["google.com"], "example.com"), "DIRECT", "other");
eq(pac("all", [], "example.org"), P, "all");
eq(pac("all", [], "192.168.1.5"), "DIRECT", "private");
eq(pac("all", [], "intranet"), "DIRECT", "plain host");
eq(ctx.hostMatches("a.b.google.com", ["google.com"]), true, "hostMatches");
eq(ctx.isLocal("10.2.3.4"), true, "isLocal");
console.log(bad ? bad + " failed" : "pac ok");
