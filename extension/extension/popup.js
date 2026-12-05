const API = "http://127.0.0.1:17890";
const $ = (id) => document.getElementById(id);
let status = null;
let pings = {};   // "subId:index" -> ms | null

async function call(path, body) {
  const H = { "X-Kia-Client": "1" };
  const opt = body === undefined ? { cache: "no-store", headers: H } : { method: "POST", cache: "no-store", headers: Object.assign({ "Content-Type": "application/json" }, H), body: JSON.stringify(body) };
  const r = await fetch(API + path, opt);
  return r.json();
}

function say(text, cls) { $("msg").textContent = text || ""; $("msg").className = cls || ""; }
function busy(on) { document.querySelectorAll("button").forEach((b) => (b.disabled = on)); }

async function refreshStatus() {
  try {
    status = await call("/status");
    if (!status || !status.servers) { say(t("badReply") + JSON.stringify(status), "bad"); status = null; }
    else if (!status.subs) { say(t("helperOld"), "bad"); status = null; }
  } catch (e) {
    status = null;
  }
  const s = await chrome.storage.local.get({ mode: "all", sites: null, connected: false });
  const helper = !!status;
  $("helperBox").hidden = helper;
  $("coreBox").hidden = !helper || status.core_installed;
  if (helper && !status.core_installed) $("coreWhere").textContent = status.exe_path || t("oldHelper");
  $("subSec").hidden = !helper;
  $("ctlSec").hidden = !helper || !status.has_subscription;
  $("refresh").hidden = !(status && status.refreshable);
  if (status) { renderSubs(); renderServers(); }
  if (status && !$("addBox").dataset.seen) { $("addBox").open = !status.has_subscription; $("addBox").dataset.seen = "1"; }

  const on = helper && status.running && s.connected;
  const pill = $("pill");
  pill.textContent = on ? t("on") : t("off");
  pill.className = "pill " + (on ? "on" : "off");
  $("toggle").textContent = on ? t("disconnect") : t("connect");
  $("toggle").className = "primary" + (on ? " on" : "");

  if (helper) {
    const sel = $("server");
    const keep = status.server === null || status.server === undefined ? "" : String(status.server);
    sel.innerHTML = "";
    sel.add(new Option(t("auto"), ""));
    status.subs.forEach((sub) => {
      const g = document.createElement("optgroup");
      g.label = sub.name;
      status.servers.forEach((sv, i) => { if (sv.sub === sub.id) g.appendChild(new Option((i + 1) + ". " + sv.name + pingText(sv), String(i))); });
      sel.appendChild(g);
    });
    sel.value = keep;
    $("subInfo").textContent = status.has_subscription ? t("saved", { n: status.servers.length }) : "";
  }
  document.querySelector("input[name=mode][value=" + (s.mode === "smart" ? "smart" : "all") + "]").checked = true;
  $("sitesBox").hidden = s.mode !== "smart";
  if (s.mode === "smart") {
    const d = await chrome.runtime.sendMessage({ type: "defaults" });
    $("sites").value = (s.sites || d.sites).join("\n");
  }
}

function pingText(sv) {
  const v = pings[sv.sub + ":" + sv.i];
  return v === undefined ? "" : v === null ? "  ✕" : "  " + v + " ms";
}

function mk(tag, cls, text) { const e = document.createElement(tag); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e; }

function renderSubs() {
  const box = $("subList");
  box.textContent = "";
  status.subs.forEach((sub) => {
    const row = mk("div", "subrow");
    row.appendChild(mk("b", "", sub.name));
    row.appendChild(mk("small", "", t("serversCount", { n: sub.count })));
    if (sub.refreshable) {
      const u = mk("button", "mini", t("updateOne"));
      u.onclick = () => act(t("updating"), () => call("/refresh", { id: sub.id }), t("updated"));
      row.appendChild(u);
    }
    const d = mk("button", "mini danger", t("delOne"));
    d.onclick = () => { if (confirm(t("confirmDelSub"))) act("", () => call("/remove", { id: sub.id }), t("removed")); };
    row.appendChild(d);
    box.appendChild(row);
  });
}

function renderServers() {
  const box = $("serverList");
  box.textContent = "";
  status.subs.forEach((sub) => {
    box.appendChild(mk("div", "grp", sub.name));
    status.servers.forEach((sv) => {
      if (sv.sub !== sub.id) return;
      const row = mk("div", "srvrow");
      row.appendChild(mk("span", "n", sv.name));
      const v = pings[sv.sub + ":" + sv.i];
      const ms = mk("span", "ms" + (v === null ? " bad" : v !== undefined && v < 400 ? " good" : ""), v === undefined ? "" : v === null ? t("noPing") : v + " ms");
      row.appendChild(ms);
      const d = mk("button", "mini danger", "✕");
      d.title = t("delOne");
      d.onclick = () => { if (confirm(t("confirmDelServer"))) act("", () => call("/server_remove", { sub: sv.sub, i: sv.i }), t("removed")); };
      row.appendChild(d);
      box.appendChild(row);
    });
  });
}

// run a helper call, then show the result; changes that stop the connection also switch the toolbar state off
async function act(busyText, fn, okText) {
  busy(true); if (busyText) say(busyText);
  try {
    const r = await fn();
    say(r.ok ? okText : t("err") + r.error, r.ok ? "ok" : "bad");
    pings = {};
    if (!r.running) { await chrome.storage.local.set({ connected: false }); await chrome.runtime.sendMessage({ type: "apply" }); }
  } catch (e) { say(t("noAnswer"), "bad"); }
  busy(false); refreshStatus();
}

$("pingAll").onclick = async () => {
  busy(true); say(t("pinging"));
  try {
    const r = await call("/ping", {});
    pings = {};
    r.servers.forEach((sv, i) => { pings[sv.sub + ":" + sv.i] = r.ping[i]; });
    say(t("pingDone"), "ok");
  } catch (e) { say(t("noAnswer"), "bad"); }
  busy(false); refreshStatus();
};

async function setMode(mode) {
  await chrome.storage.local.set({ mode });
  await chrome.runtime.sendMessage({ type: "apply" });
  await refreshStatus();
}

$("recheck").onclick = refreshStatus;

$("addSub").onclick = async () => {
  const url = $("sub").value.trim();
  if (!url) return say(t("enterSub"), "bad");
  busy(true); say(t("fetching"));
  try {
    const r = await call("/subscription", { url, name: $("subName").value.trim() });
    say(r.ok ? t("subSaved", { n: r.servers.length }) : t("err") + r.error, r.ok ? "ok" : "bad");
    if (r.ok) { $("sub").value = ""; $("subName").value = ""; pings = {}; }
  } catch (e) { say(t("noAnswer"), "bad"); }
  busy(false); refreshStatus();
};

$("toggle").onclick = async () => {
  const s = await chrome.storage.local.get({ connected: false });
  busy(true);
  try {
    if (status && status.running && s.connected) {
      await call("/disconnect", {});
      await chrome.storage.local.set({ connected: false });
      say(t("disconnectedMsg"), "");
    } else {
      say(t("connecting"));
      const v = $("server").value;
      const r = await call("/connect", { server: v === "" ? null : Number(v) });
      if (!r.ok) throw new Error(r.error);
      await chrome.storage.local.set({ connected: true });
      say(t("connectedMsg"), "ok");
    }
    await chrome.runtime.sendMessage({ type: "apply" });
  } catch (e) { say(t("err") + (e.message || e), "bad"); }
  busy(false); refreshStatus();
};

document.querySelectorAll("input[name=mode]").forEach((r) => r.addEventListener("change", (e) => setMode(e.target.value)));

$("saveSites").onclick = async () => {
  const sites = $("sites").value.split(/\r?\n/).map((x) => x.trim().toLowerCase().replace(/^https?:\/\//, "").replace(/\/.*$/, "")).filter(Boolean);
  await chrome.storage.local.set({ sites });
  await chrome.runtime.sendMessage({ type: "apply" });
  say(t("listSaved", { n: sites.length }), "ok");
};
$("resetSites").onclick = async () => {
  const d = await chrome.runtime.sendMessage({ type: "defaults" });
  $("sites").value = d.sites.join("\n");
  await chrome.storage.local.set({ sites: d.sites });
  await chrome.runtime.sendMessage({ type: "apply" });
};

$("refresh").onclick = async () => {
  busy(true); say(t("updating"));
  try { const r = await call("/refresh", {}); say(r.ok ? t("updated") : t("err") + r.error, r.ok ? "ok" : "bad"); } catch (e) { say(t("error"), "bad"); }
  busy(false); refreshStatus();
};

// a real request: with the mode "smart" the test site must be in the list, so ipify is requested only to show the exit address
$("test").onclick = async () => {
  say(t("testing"));
  const t0 = Date.now();
  try {
    const r = await fetch("https://api.ipify.org?format=text", { cache: "no-store" });
    if (!r.ok) throw new Error("HTTP " + r.status);
    say(t("testOk", { ip: (await r.text()).trim(), ms: Date.now() - t0 }), "ok");
  } catch (e) { say(t("err") + (e.message || e), "bad"); }
};

initLang().then(refreshStatus);
