"""Loopback-only Tailscale Serve backend."""

import os
from http.server import BaseHTTPRequestHandler, HTTPServer


FIFO = os.path.join(
    os.environ["HOMELAB_RUNTIME_DIR"],
    "homelab-reconcile.fifo",
)


class Notify(BaseHTTPRequestHandler):
    def setup(self):
        self.request.settimeout(3)
        super().setup()

    def log_message(self, *args):
        # Avoid writing request data to system logs
        pass

    def reply(self, status):
        self.send_response_only(status)
        self.send_header("Content-Length", "0")
        self.send_header("Connection", "close")
        self.end_headers()

    def do_POST(self):
        if self.path != "/notify":
            return self.reply(404)

        # Reject simple cross-origin browser POST requests
        if self.headers.get("X-Homelab-Notify") != "1":
            return self.reply(403)

        # Notifications must contain an empty body
        if "Transfer-Encoding" in self.headers or self.headers.get_all(
            "Content-Length", ["0"]
        ) != ["0"]:
            return self.reply(400)

        try:
            fd = os.open(FIFO, os.O_WRONLY | os.O_NONBLOCK | os.O_NOFOLLOW)

            try:
                os.write(fd, b"!")
            finally:
                os.close(fd)

        except OSError:
            return self.reply(503)

        self.reply(202)


if __name__ == "__main__":
    HTTPServer(
        ("127.0.0.1", 8787),
        Notify,
    ).serve_forever()
