"""Signed Vikunja webhooks to a durable ntfy outbox."""

import base64
import hashlib
import hmac
import json
import logging
import os
from pathlib import Path
import sqlite3
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.request import Request, urlopen


def message(payload):
    event = payload["event_name"]
    data = payload["data"]
    tasks = data.get("tasks", [data.get("task")])
    lines = ["Vikunja: " + event]
    for task in tasks:
        if isinstance(task, dict) and "id" in task:
            lines.append(f'{task.get("title", "Task")} — https://tasks.ltvnt.com/tasks/{task["id"]}')
    # ntfy's default message limit is 4096 bytes, including for Unicode titles.
    return "\n".join(lines).encode()[:3500].decode(errors="ignore")


class Outbox:
    def __init__(self, path):
        self.path = path
        with self.connect() as db:
            db.execute("CREATE TABLE IF NOT EXISTS outbox (id TEXT PRIMARY KEY, body TEXT NOT NULL, sent INTEGER NOT NULL DEFAULT 0)")

    def connect(self):
        return sqlite3.connect(self.path, timeout=10)

    def enqueue(self, raw, body):
        with self.connect() as db:
            db.execute("INSERT OR IGNORE INTO outbox(id, body) VALUES (?, ?)",
                       (hashlib.sha256(raw).hexdigest(), body))


def deliver(config, body):
    # JSON publishing avoids treating task text as ntfy control headers.
    credentials = f'{config["user"]}:{config["password"]}'.encode()
    request = Request(
        config["url"],
        data=json.dumps({"topic": config["topic"], "title": "Vikunja", "message": body}).encode(),
        headers={"Content-Type": "application/json",
                 "Authorization": "Basic " + base64.b64encode(credentials).decode()},
        method="POST",
    )
    with urlopen(request, timeout=20) as response:
        if response.status != 200:
            raise RuntimeError("ntfy rejected notification")


def worker(config, outbox):
    while True:
        try:
            with outbox.connect() as db:
                row = db.execute("SELECT id, body FROM outbox WHERE sent = 0 ORDER BY rowid LIMIT 1").fetchone()
            if row:
                deliver(config, row[1])
                with outbox.connect() as db:
                    db.execute("UPDATE outbox SET sent = 1 WHERE id = ?", (row[0],))
                continue
        except Exception as error:
            # Do not log URLs, credentials, task contents, or HTTP response bodies.
            logging.error("ntfy delivery failed (%s); retrying in 30 seconds", type(error).__name__)
            time.sleep(30)
            continue
        time.sleep(5)


def handler(config, outbox):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_args):
            pass

        def do_POST(self):
            self.connection.settimeout(10)
            if self.path not in ("/vikunja-ntfy", "/vikunja-matrix"):
                self.send_error(404)
                return
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if not 0 < length <= 1048576:
                    self.send_error(413)
                    return
                raw = self.rfile.read(length)
                signature = hmac.new(config["webhook_secret"].encode(), raw, hashlib.sha256).hexdigest()
                if not hmac.compare_digest(signature, self.headers.get("X-Vikunja-Signature", "")):
                    self.send_error(403)
                    return
                body = message(json.loads(raw))
            except (ValueError, KeyError, TypeError, AttributeError):
                self.send_error(400)
                return
            try:
                outbox.enqueue(raw, body)
            except sqlite3.Error:
                self.send_error(503)
                return
            self.send_response(202)
            self.end_headers()
    return Handler


def main():
    logging.basicConfig(level=logging.INFO)
    credentials = Path(os.environ["CREDENTIALS_DIRECTORY"])
    config = {key: (credentials / key).read_text().rstrip("\n")
              for key in ("password", "webhook_secret")}
    config.update(url=os.environ["NTFY_URL"], topic=os.environ["NTFY_TOPIC"], user=os.environ["NTFY_USER"])
    for key in ("url", "topic", "user", "password", "webhook_secret"):
        if not config.get(key):
            raise ValueError(f"Missing configuration: {key}")
    state = Path(os.environ["STATE_DIRECTORY"])
    outbox = Outbox(state / "outbox.sqlite")
    threading.Thread(target=worker, args=(config, outbox), daemon=True).start()
    HTTPServer(("127.0.0.1", 3457), handler(config, outbox)).serve_forever()


if __name__ == "__main__":
    main()
