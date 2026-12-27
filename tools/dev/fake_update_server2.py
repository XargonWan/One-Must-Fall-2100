#!/usr/bin/env python3
"""Throttled fake rolling release: fake_update_server2.py PORT DIR REV [VERSION] [--rate=2MB/s] [--fail-at=50%] [--size=40MB]
Generates payload.bin (dummy) if missing, writes asset/SHA256SUMS/release.json, serves DIR.
--rate limits the asset download speed; --fail-at drops the connection once the given share of the asset was sent."""
import hashlib, http.server, json, os, re, sys, time

def num(v, unit_default=1):
    m = re.match(r"([\d.]+)\s*([kKmMgG]?)[bB]?(/s)?$", v)
    return float(m.group(1)) * {"": 1, "k": 1024, "m": 1048576, "g": 1073741824}[m.group(2).lower()]

opts = {a.split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--") and "=" in a}
pos = [a for a in sys.argv[1:] if not a.startswith("--")]
port, d, rev = int(pos[0]), pos[1], pos[2]
ver = pos[3] if len(pos) > 3 else "0.4.0-alpha.99"
rate = num(opts["--rate"]) if "--rate" in opts else 0.0
fail_at = float(opts["--fail-at"].rstrip("%")) / 100.0 if "--fail-at" in opts else 0.0
os.makedirs(d, exist_ok=True)
os.chdir(d)
if not os.path.exists("payload.bin"):
    open("payload.bin", "wb").write(os.urandom(int(num(opts.get("--size", "40MB")))))
name = f"OMF2100-{ver}-{rev}-linux-x86_64.AppImage"
data = open("payload.bin", "rb").read()
open(name, "wb").write(data)
open("SHA256SUMS", "w").write(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
base = f"http://127.0.0.1:{port}/"
json.dump({"published_at": "2099-01-01T00:00:00Z", "assets": [
    {"name": name, "size": len(data), "browser_download_url": base + name},
    {"name": "SHA256SUMS", "size": 100, "browser_download_url": base + "SHA256SUMS"}]}, open("release.json", "w"))


class H(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path.lstrip("/") != name or not (rate or fail_at):
            return super().do_GET()
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Content-Type", "application/octet-stream")
        self.end_headers()
        sent, chunk = 0, 65536
        try:
            while sent < len(data):
                if fail_at and sent >= fail_at * len(data):
                    self.connection.close()
                    return
                self.wfile.write(data[sent:sent + chunk])
                sent += chunk
                if rate:
                    time.sleep(chunk / rate)
        except (BrokenPipeError, ConnectionResetError):
            pass


http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
