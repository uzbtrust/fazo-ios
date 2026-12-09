#!/usr/bin/env python3
"""Test server for the Fazo iOS smoke test (CI, or a Mac with Xcode).

    python3 test/serve.py --port 3400 --out artifacts/smoke [--udid <booted simulator>]

Serves the bridge test page on http://localhost:3400 (the debug app opens it with `-FazoDevURL`), and
http://127.0.0.1:3400 counts as "another site" for link tests (a different origin, same server). Every request is
logged with its User-Agent and whether the test cookie came along, so the UI test can tell whether a link opened in
the app (UA has FazoMobile/) or in Safari (it does not).

Control endpoints for the UI test (it runs inside the simulator and cannot run simctl itself):
  /shot?name=x            xcrun simctl io <udid> screenshot <out>/screens/x.png
  /simctl?appearance=dark|light
  /simctl?privacy=reset-microphone
  /simctl?kill=webcontent  kill the simulator's WebContent processes (crash recovery test)
  /listen?port=3401       start serving on a second port (offline → retry test)
  /results, /reset        what happened so far
"""
import argparse
import json
import os
import socket
import socketserver
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, quote, urlparse

HERE = os.path.dirname(os.path.abspath(__file__))
BUNDLE_ID = "uz.fazo.task"
lock = threading.Lock()
state = {"beacons": [], "requests": []}
args = None
servers = {}


def record(kind, item):
    with lock:
        state[kind].append(item)
    line = json.dumps({kind[:-1]: item}, ensure_ascii=False)
    print(line, flush=True)
    with open(os.path.join(args.out, kind + ".jsonl"), "a", encoding="utf-8") as f:
        f.write(line + "\n")


def run(cmd, timeout=25):
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return {"cmd": " ".join(cmd), "code": out.returncode, "out": out.stdout[-2000:], "err": out.stderr[-2000:]}
    except Exception as e:  # noqa: BLE001
        return {"cmd": " ".join(cmd), "code": -1, "err": str(e)}


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *a):  # quiet; requests are recorded as JSON instead
        pass

    def send(self, code, body=b"", ctype="text/plain; charset=utf-8", headers=None):
        if isinstance(body, str):
            body = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def page(self, name, headers=None):
        with open(os.path.join(HERE, name), "rb") as f:
            self.send(200, f.read(), "text/html; charset=utf-8", headers)

    def do_HEAD(self):
        self.do_GET()

    def do_POST(self):
        url = urlparse(self.path)
        length = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(length) if length else b""
        self.note(url, len(raw))
        if url.path == "/beacon":
            try:
                data = json.loads(raw.decode("utf-8") or "{}")
            except ValueError:
                data = {"raw": raw.decode("utf-8", "replace")}
            data["ua"] = self.headers.get("User-Agent", "")
            data["host"] = self.headers.get("Host", "")
            record("beacons", data)
            return self.send(204)
        self.send(404, "not found")

    def note(self, url, size=0):
        if url.path in ("/results", "/beacon"):
            return
        record("requests", {
            "method": self.command,
            "path": url.path + ("?" + url.query if url.query else ""),
            "host": self.headers.get("Host", ""),
            "ua": self.headers.get("User-Agent", ""),
            "cookie": self.headers.get("Cookie", ""),
            "t": time.time(),
        })

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[-1] for k, v in parse_qs(url.query).items()}
        self.note(url)
        p = url.path
        if p in ("/", "/index.html"):
            return self.page("index.html", {
                "Set-Cookie": "fazo_test=session; Path=/; Max-Age=2592000; HttpOnly; SameSite=Lax",
            })
        if p == "/second.html":
            return self.page("second.html")
        if p == "/download":
            name = q.get("name", "fazo.txt")
            body = "Fazo sinov fayli\nCookie: %s\nUser-Agent: %s\n" % (
                self.headers.get("Cookie", "(yo‘q)"), self.headers.get("User-Agent", ""))
            ascii_name = "".join(c if 32 <= ord(c) < 127 and c not in '"\\' else "_" for c in name)
            return self.send(200, body, "text/plain; charset=utf-8", {
                "Content-Disposition": "attachment; filename=\"%s\"; filename*=UTF-8''%s" % (ascii_name, quote(name)),
            })
        if p == "/slow":
            time.sleep(min(int(q.get("ms", "200")), 10000) / 1000)
            return self.send(204)
        if p == "/ext":
            html = ("<!doctype html><meta name=viewport content='width=device-width'><title>Tashqi sahifa</title>"
                    "<body style='font:17px -apple-system;padding:24px'><h1>Tashqi sahifa</h1><p>id: %s</p>"
                    "<p>Bu sahifa Safari’da ochilishi kerak.</p>" % q.get("id", ""))
            return self.send(200, html, "text/html; charset=utf-8")
        if p == "/results":
            with lock:
                body = json.dumps(state, ensure_ascii=False)
            return self.send(200, body, "application/json; charset=utf-8")
        if p == "/reset":
            with lock:
                state["beacons"].clear()
                state["requests"].clear()
            return self.send(200, "ok")
        if p == "/shot":
            name = "".join(c for c in q.get("name", "shot") if c.isalnum() or c in "-_")
            path = os.path.join(args.out, "screens", name + ".png")
            os.makedirs(os.path.dirname(path), exist_ok=True)
            # simctl io sometimes stalls on a busy runner: retry with more patience.
            for attempt, limit in enumerate((40, 60, 90)):
                result = run(["xcrun", "simctl", "io", args.udid, "screenshot", path], timeout=limit)
                result["attempt"] = attempt + 1
                if result["code"] == 0:
                    break
            print(json.dumps({"shot": name, "result": result}), flush=True)
            return self.send(200 if result["code"] == 0 else 500, json.dumps(result), "application/json")
        if p == "/simctl":
            result = {"error": "nothing to do"}
            if q.get("appearance") in ("dark", "light"):
                result = run(["xcrun", "simctl", "ui", args.udid, "appearance", q["appearance"]])
            elif q.get("privacy") == "reset-microphone":
                result = run(["xcrun", "simctl", "privacy", args.udid, "reset", "microphone", BUNDLE_ID])
            elif q.get("kill") == "webcontent":
                ps = subprocess.run(["ps", "-axo", "pid=,command="], capture_output=True, text=True).stdout
                killed = []
                for line in ps.splitlines():
                    pid, _, command = line.strip().partition(" ")
                    if "com.apple.WebKit.WebContent" in command and ("CoreSimulator" in command or args.udid in command):
                        try:
                            os.kill(int(pid), 9)
                            killed.append(line.strip()[:200])
                        except OSError as e:
                            killed.append("failed %s: %s" % (pid, e))
                result = {"killed": killed}
            print(json.dumps({"simctl": q, "result": result}), flush=True)
            return self.send(200, json.dumps(result), "application/json")
        if p == "/listen":
            port = int(q.get("port", "0"))
            if port and port not in servers:
                start(port)
            return self.send(200, "listening on %d" % port)
        if p == "/favicon.ico":
            return self.send(404)
        self.send(404, "not found")


class DualStackServer(ThreadingHTTPServer):
    address_family = socket.AF_INET6
    daemon_threads = True

    def server_bind(self):
        self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
        # Not HTTPServer.server_bind: its socket.getfqdn() can stall for ~30 s on CI DNS.
        socketserver.TCPServer.server_bind(self)
        self.server_name = "localhost"
        self.server_port = self.server_address[1]


def start(port):
    server = DualStackServer(("::", port), Handler)
    servers[port] = server
    threading.Thread(target=server.serve_forever, daemon=True).start()
    print(json.dumps({"listening": port}), flush=True)


def main():
    global args
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=3400)
    parser.add_argument("--out", default="artifacts/smoke")
    parser.add_argument("--udid", default="booted")
    args = parser.parse_args()
    os.makedirs(os.path.join(args.out, "screens"), exist_ok=True)
    start(args.port)
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        sys.exit(0)


if __name__ == "__main__":
    main()
