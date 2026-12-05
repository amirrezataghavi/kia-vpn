import base64, json, sys, threading, time, urllib.request, os
from http.server import BaseHTTPRequestHandler, HTTPServer
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "core"))
import kia_core as k
vm = base64.b64encode(json.dumps({"add":"127.0.0.1","port":"443","id":"11111111-1111-1111-1111-111111111111","ps":"VM-1","net":"ws","path":"/w","host":"h.example","tls":"tls","aid":"0"}).encode()).decode()
links = ["vmess://"+vm, "vless://22222222-2222-2222-2222-222222222222@127.0.0.1:8443?security=reality&pbk=abc&sid=01&sni=x.example&type=tcp&flow=xtls-rprx-vision#VL-1",
         "vless://33333333-3333-3333-3333-333333333333@127.0.0.1:444?flow=xtls-rprx-vision#bad-noTLS", "trojan://pw@127.0.0.1:445?sni=t.example#TR-1",
         "ss://"+base64.urlsafe_b64encode(b"aes-128-gcm:pw").decode()+"@127.0.0.1:8388#SS-1", "hysteria2://x@1.2.3.4:1#unsupported"]
body = base64.b64encode("\n".join(links).encode())
class S(BaseHTTPRequestHandler):
    def do_GET(s): s.send_response(200); s.end_headers(); s.wfile.write(body)
    def log_message(s,*a): pass
threading.Thread(target=HTTPServer(("127.0.0.1",18999),S).serve_forever,daemon=True).start()
k.STATE = os.path.join(os.path.dirname(__file__), "state_test.json"); k.EXE = "/nonexistent/sing-box"
k.API_PORT = 17999
srv = k.ThreadingHTTPServer(("127.0.0.1",17999),k.H); threading.Thread(target=srv.serve_forever,daemon=True).start()
def call(path, data=None, origin="chrome-extension://abc", host=None, client=True):
    h = {"Content-Type":"application/json"}
    if client: h["X-Kia-Client"]="1"
    if origin: h["Origin"]=origin
    if host: h["Host"]=host
    r = urllib.request.Request("http://127.0.0.1:17999"+path, data=None if data is None else json.dumps(data).encode(), headers=h)
    try:
        with urllib.request.urlopen(r) as x: return x.status, json.load(x)
    except urllib.error.HTTPError as e: return e.code, json.load(e)
bad=0
def eq(a,b,m):
    global bad
    if a!=b: bad+=1; print("FAIL",m,a)
eq(call("/status", origin=None, client=False)[0],403,"no origin and no client header blocked")
eq(call("/status", origin=None)[0],200,"extension request without Origin accepted")
eq(call("/status", origin="https://evil.example")[0],403,"web origin with header blocked")
eq(call("/status", origin="https://evil.example")[0],403,"web origin blocked")
eq(call("/status", host="evil.example")[0],403,"rebinding blocked")
s,j = call("/status"); eq(s,200,"status"); eq(j["core_installed"],False,"core flag")
s,j = call("/subscription",{"url":"http://127.0.0.1:18999/sub"}); eq(j["ok"],True,"sub ok"); eq(j["servers"],["VM-1","VL-1","TR-1","SS-1"],"servers (bad flow + unsupported dropped)")
s,j = call("/subscription",{"url":"file:///etc/passwd"}); eq(j["ok"],False,"only http(s)")
cfg = k.build_config(k.load_state()["servers"], 1)
eq(cfg["route"]["final"],"s2","pinned server"); eq(k.build_config(k.load_state()["servers"])["route"]["final"],"auto","auto")
eq(cfg["inbounds"][0]["listen"],"127.0.0.1","loopback only")
s,j = call("/connect",{"server":None}); eq(j["ok"],False,"connect without core fails cleanly"); print("connect error:", j.get("error"))
s,j = call("/remove",{}); eq(j["servers"],[],"remove")
os.remove(k.STATE)
print("api ok" if not bad else "%d failed"%bad)
