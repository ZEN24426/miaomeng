#!/usr/bin/env python3
"""批 169 #58 取证用：能收 PUT 的最小 origin（把 body 落盘，便于核对完整性）。
只监听 127.0.0.1，不做任何鉴权——纯本机台架，绝不暴露到外部接口。
"""
import argparse
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class H(BaseHTTPRequestHandler):
    root = "/tmp"

    def _drain(self, name):
        n = int(self.headers.get("Content-Length", "0") or 0)
        got = 0
        # 落盘名加 .recv：源文件与接收文件同目录，不加后缀会在上传过程中把源文件覆盖掉。
        dest = os.path.join(self.root, name + ".recv")
        with open(dest, "wb") as f:
            while got < n:
                b = self.rfile.read(min(65536, n - got))
                if not b:
                    break
                f.write(b)
                got += len(b)
        self.send_response(200 if got == n else 500)
        self.end_headers()
        self.wfile.write(b"%d\n" % got)

    def do_PUT(self):
        self._drain(os.path.basename(self.path))

    def do_POST(self):
        self._drain(os.path.basename(self.path))

    def log_message(self, *a):
        pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--dir", required=True)
    a = ap.parse_args()
    os.makedirs(a.dir, exist_ok=True)
    H.root = a.dir
    # 多线程：N 条并发 PUT 若被单个串行 origin 接住，聚合吞吐就是台架的假瓶颈。
    ThreadingHTTPServer(("127.0.0.1", a.port), H).serve_forever()


main()
