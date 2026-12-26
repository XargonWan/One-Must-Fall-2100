#!/usr/bin/env python3
"""Fake GitHub rolling release for updater tests: fake_update_server.py PORT DIR REV [VERSION]
DIR must hold payload.bin; writes the asset, SHA256SUMS and release.json, then serves DIR."""
import hashlib, http.server, json, os, sys
port, d, rev = int(sys.argv[1]), sys.argv[2], sys.argv[3]
ver = sys.argv[4] if len(sys.argv) > 4 else "0.4.0-alpha.99"
os.chdir(d)
name = f"OMF2100-{ver}-{rev}-linux-x86_64.AppImage"
data = open("payload.bin", "rb").read()
open(name, "wb").write(data)
open("SHA256SUMS", "w").write(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
base = f"http://127.0.0.1:{port}/"
json.dump({"published_at": "2099-01-01T00:00:00Z", "assets": [
    {"name": name, "size": len(data), "browser_download_url": base + name},
    {"name": "SHA256SUMS", "size": 100, "browser_download_url": base + "SHA256SUMS"}]}, open("release.json", "w"))
http.server.ThreadingHTTPServer(("127.0.0.1", port), http.server.SimpleHTTPRequestHandler).serve_forever()
