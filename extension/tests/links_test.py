"""Pasted links (single share links, ssconf:// keys) are accepted, not only subscription addresses."""
import base64, io, json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "core"))
import kia_core as k

SS = "ss://" + base64.urlsafe_b64encode(b"aes-128-gcm:pw").decode() + "@127.0.0.1:8388#One"
VL = "vless://22222222-2222-2222-2222-222222222222@127.0.0.1:443?security=tls&sni=x.example&type=ws&path=%2Fw#Two"

# 1. several share links, one per line, with junk lines in between
links = k.links_from_input("hello\n" + SS + "\n\n" + VL + "\nnot a link")
assert links == [SS, VL], links
servers = k.build_servers(links)
assert [s["name"] for s in servers] == ["One", "Two"], servers
assert servers[0]["outbound"]["type"] == "shadowsocks" and servers[1]["outbound"]["type"] == "vless"
assert [s["outbound"]["tag"] for s in servers] == ["s1", "s2"]

# 2. ssconf:// key: the web address answers with the real access key (JSON)
seen = []
class R(io.BytesIO):
    def __enter__(self): return self
    def __exit__(self, *a): pass
def fake(req, timeout=0):
    seen.append(req.full_url)
    return R(json.dumps({"server": "127.0.0.1", "server_port": 9131, "password": "p@ss:w", "method": "chacha20-ietf-poly1305"}).encode())
k.urllib.request.urlopen = fake
link = k.ssconf_link("ssconf://keys.example.com/abc/def#My%20Key")
assert seen == ["https://keys.example.com/abc/def"], seen
o, name = k.conv(link)
assert (o["server"], o["server_port"], o["method"], o["password"]) == ("127.0.0.1", 9131, "chacha20-ietf-poly1305", "p@ss:w"), o
assert name == "My Key", name

# 3. the same key pasted together with a share link
links = k.links_from_input("ssconf://keys.example.com/abc/def#K\n" + SS)
assert len(links) == 2 and links[1] == SS
print("links_test OK")
