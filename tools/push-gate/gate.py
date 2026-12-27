#!/usr/bin/env python3
"""Shotsearch push gate.

A tiny authenticated HTTP server on the laptop that lets the VM push branches
under refs/heads/agent/* into a local bare repo. The bare repo's post-receive
hook forwards accepted branches to GitHub using the laptop's own credentials.

Run it with:  python gate.py --tunnel
Stop it with: Ctrl+C (this also closes the cloudflared tunnel).
"""
import argparse
import base64
import hmac
import os
import re
import secrets
import shutil
import subprocess
import sys
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_GITHUB = "https://github.com/diljithprdev/shotsearch.git"
REPO_NAME = "shotsearch.git"


def log(msg):
    print(time.strftime("%H:%M:%S"), msg, flush=True)


def run_git(args, cwd=None):
    r = subprocess.run(["git"] + args, cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("git %s failed:\n%s" % (" ".join(args), r.stderr.strip()))
    return r.stdout


def setup_repo(repo, hooks, github_url):
    if not os.path.isdir(repo):
        os.makedirs(os.path.dirname(os.path.abspath(repo)), exist_ok=True)
        run_git(["init", "--bare", repo])
        log("created bare repo at " + repo)
    run_git(["-C", repo, "config", "http.receivepack", "true"])
    run_git(["-C", repo, "config", "http.uploadpack", "true"])
    run_git(["-C", repo, "config", "core.hooksPath", hooks.replace("\\", "/")])
    run_git(["-C", repo, "config", "remote.github.url", github_url])
    if not os.path.isdir(hooks):
        raise SystemExit("hooks folder not found: " + hooks)


def find_cloudflared():
    for name in ("cloudflared", "cloudflared.exe"):
        p = shutil.which(name)
        if p:
            return p
    local = os.path.join(HERE, "cloudflared.exe" if os.name == "nt" else "cloudflared")
    if os.path.isfile(local):
        return local
    return None


def start_tunnel(port, cloudflared):
    """Start a cloudflared quick tunnel and return (process, public_url)."""
    proc = subprocess.Popen(
        [cloudflared, "tunnel", "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
        errors="replace",
        bufsize=1,
    )
    found = {}
    ready = threading.Event()

    def reader():
        for line in proc.stderr:
            if "url" not in found:
                m = re.search(r"https://[a-z0-9-]+\.trycloudflare\.com", line)
                if m:
                    found["url"] = m.group(0)
                    ready.set()

    threading.Thread(target=reader, daemon=True).start()
    if not ready.wait(40):
        proc.terminate()
        raise SystemExit("cloudflared did not print a tunnel URL within 40s")
    return proc, found["url"]


def make_handler(repo_dir, repo_name, user, password):
    parent = os.path.dirname(os.path.abspath(repo_dir))
    expected = "Basic " + base64.b64encode(("%s:%s" % (user, password)).encode()).decode()
    prefix = "/" + repo_name + "/"

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"
        server_version = "ShotsearchGate"

        def log_message(self, fmt, *args):  # silence default noisy logging
            pass

        def _plain(self, code, text, extra=None):
            body = text.encode()
            self.send_response(code)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            for k, v in (extra or {}).items():
                self.send_header(k, v)
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)

        def _read_body(self):
            te = (self.headers.get("Transfer-Encoding") or "").lower()
            if "chunked" in te:
                data = bytearray()
                while True:
                    line = self.rfile.readline().strip()
                    if not line:
                        continue
                    size = int(line.split(b";")[0], 16)
                    if size == 0:
                        while True:
                            tail = self.rfile.readline()
                            if tail in (b"\r\n", b"\n", b""):
                                break
                        break
                    data += self.rfile.read(size)
                    self.rfile.read(2)  # trailing CRLF after each chunk
                return bytes(data)
            n = int(self.headers.get("Content-Length") or 0)
            return self.rfile.read(n) if n > 0 else b""

        def _handle(self):
            auth = self.headers.get("Authorization") or ""
            if not hmac.compare_digest(auth, expected):
                self._plain(401, "authentication required\n",
                            {"WWW-Authenticate": 'Basic realm="shotsearch-gate"'})
                log("%s %s -> 401" % (self.command, self.path.split("?")[0]))
                return

            split = urllib.parse.urlsplit(self.path)
            path = split.path
            if ".." in path or not path.startswith(prefix):
                self._plain(404, "not found\n")
                log("%s %s -> 404" % (self.command, path))
                return

            body = self._read_body()
            env = os.environ.copy()
            env.update({
                "GIT_PROJECT_ROOT": parent,
                "GIT_HTTP_EXPORT_ALL": "1",
                "PATH_INFO": path,
                "QUERY_STRING": split.query,
                "REQUEST_METHOD": self.command,
                "CONTENT_TYPE": self.headers.get("Content-Type") or "",
                "CONTENT_LENGTH": str(len(body)),
                "REMOTE_USER": user,
                "REMOTE_ADDR": self.client_address[0],
                "SERVER_PROTOCOL": "HTTP/1.1",
            })
            try:
                r = subprocess.run(["git", "http-backend"], input=body, env=env,
                                   cwd=parent, capture_output=True)
            except OSError as e:
                self._plain(500, "git http-backend failed to start: %s\n" % e)
                log("ERROR starting git http-backend: %s" % e)
                return

            out = r.stdout
            sep = b"\r\n\r\n"
            if sep not in out:
                sep = b"\n\n"
            head, _, payload = out.partition(sep)
            status = 200
            headers = []
            for line in head.split(b"\n"):
                line = line.strip()
                if not line or b":" not in line:
                    continue
                k, v = line.split(b":", 1)
                k = k.decode().strip()
                v = v.decode().strip()
                if k.lower() == "status":
                    try:
                        status = int(v.split()[0])
                    except ValueError:
                        pass
                elif k.lower() in ("content-type", "cache-control", "expires", "pragma"):
                    headers.append((k, v))

            self.send_response(status)
            for k, v in headers:
                self.send_header(k, v)
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(payload)

            log("%s %s -> %d (%d bytes)" % (self.command, path, status, len(payload)))
            if r.stderr.strip():
                for line in r.stderr.decode(errors="replace").strip().splitlines():
                    log("  git: " + line)

        do_GET = _handle
        do_POST = _handle
        do_HEAD = _handle

    return Handler


def main():
    ap = argparse.ArgumentParser(description="Shotsearch push gate")
    ap.add_argument("--repo", default=os.path.join(HERE, REPO_NAME),
                    help="path to the local bare repo (default: ./shotsearch.git)")
    ap.add_argument("--hooks", default=os.path.join(HERE, "hooks"),
                    help="folder containing pre-receive and post-receive hooks")
    ap.add_argument("--github-url", default=DEFAULT_GITHUB,
                    help="GitHub repo URL the hook forwards to")
    ap.add_argument("--port", type=int, default=8787)
    ap.add_argument("--user", default="vm")
    ap.add_argument("--secret", default=None,
                    help="password for Basic auth (default: random each run)")
    ap.add_argument("--tunnel", action="store_true",
                    help="also start a cloudflared quick tunnel")
    args = ap.parse_args()

    password = args.secret or secrets.token_urlsafe(18)
    setup_repo(args.repo, args.hooks, args.github_url)

    server = ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(args.repo, REPO_NAME, args.user, password))
    threading.Thread(target=server.serve_forever, daemon=True).start()

    print("=" * 64)
    print("Shotsearch push gate is running")
    print("  local repo : %s" % os.path.abspath(args.repo))
    print("  hooks      : %s" % os.path.abspath(args.hooks))
    print("  github     : %s" % args.github_url)
    print("  listening  : http://127.0.0.1:%d/%s" % (args.port, REPO_NAME))
    print("  auth       : user '%s' + per-session password" % args.user)

    tunnel_proc = None
    try:
        if args.tunnel:
            cloudflared = find_cloudflared()
            if not cloudflared:
                raise SystemExit("cloudflared not found on PATH (or next to gate.py)")
            tunnel_proc, public = start_tunnel(args.port, cloudflared)
            remote = public.replace("https://", "https://%s:%s@" % (args.user, password), 1) + "/" + REPO_NAME
            print("-" * 64)
            print("TUNNEL IS OPEN. Paste this URL into the VM chat:")
            print()
            print("  " + remote)
            print()
            print("Keep this window open while the VM pushes. Ctrl+C stops everything.")
            print("=" * 64)
        else:
            print("  remote URL : http://%s:%s@127.0.0.1:%d/%s" % (args.user, password, args.port, REPO_NAME))
            print("=" * 64)
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        print("\nStopping gate...")
    finally:
        server.shutdown()
        if tunnel_proc:
            tunnel_proc.terminate()
            try:
                tunnel_proc.wait(timeout=5)
            except Exception:
                tunnel_proc.kill()


if __name__ == "__main__":
    main()
