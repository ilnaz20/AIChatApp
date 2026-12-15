import datetime
import ipaddress
import json
import sqlite3
import threading
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODELS = {
    "qwen2.5:0.5b": "Qwen 2.5 · 0.5B",
    "qwen2.5:1.5b": "Qwen 2.5 · 1.5B",
    "qwen2.5:3b": "Qwen 2.5 · 3B",
    "qwen2.5:7b": "Qwen 2.5 · 7B",
}
OLLAMA = "http://127.0.0.1:11434"
DATABASE = "/var/lib/damian-guest/quota.sqlite"
DAILY_LIMIT = 8192
REPLY_LIMIT = 512
CONTEXT_LIMIT = 2048
BODY_LIMIT = 16384
INFERENCE_SLOT = threading.BoundedSemaphore(1)


def reserve(address, day):
    with sqlite3.connect(DATABASE) as db:
        db.execute("BEGIN IMMEDIATE")
        db.execute("DELETE FROM quota WHERE day < ?", (day,))
        row = db.execute(
            "SELECT used FROM quota WHERE day = ? AND address = ?", (day, address)
        ).fetchone()
        used = row[0] if row else 0
        amount = min(REPLY_LIMIT, DAILY_LIMIT - used)
        if amount > 0:
            db.execute(
                "INSERT INTO quota VALUES (?, ?, ?) "
                "ON CONFLICT(day, address) DO UPDATE SET used = used + excluded.used",
                (day, address, amount),
            )
        return amount, DAILY_LIMIT - used - amount


def refund(address, day, amount):
    with sqlite3.connect(DATABASE) as db:
        db.execute(
            "UPDATE quota SET used = used - ? WHERE day = ? AND address = ?",
            (amount, day, address),
        )


def ollama(path, data=None, timeout=5):
    body = json.dumps(data).encode() if data is not None else None
    request = urllib.request.Request(
        OLLAMA + path, data=body, headers={"Content-Type": "application/json"}
    )
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return json.load(response)


class Handler(BaseHTTPRequestHandler):
    def send_json(self, status, data):
        body = json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def error(self, status, message):
        self.send_json(status, {"error": message})

    def do_GET(self):
        if self.path == "/guest/api/models":
            self.send_json(200, {
                "models": [{"id": key, "name": label} for key, label in MODELS.items()],
                "reply_limit": REPLY_LIMIT,
                "daily_limit": DAILY_LIMIT,
            })
        else:
            self.error(404, "Страница не найдена.")

    def do_POST(self):
        if self.path != "/guest/api/chat":
            self.error(404, "Страница не найдена.")
            return
        if self.headers.get_content_type() != "application/json":
            self.error(415, "Ожидается JSON.")
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= BODY_LIMIT:
                self.error(413, "Запрос слишком длинный.")
                return
            address = str(ipaddress.ip_address(self.headers["X-Real-IP"]))
            data = json.loads(self.rfile.read(length))
            model, messages = data["model"], data["messages"]
            if not isinstance(model, str) or model not in MODELS:
                self.error(400, "Эта модель недоступна.")
                return
            if not isinstance(messages, list) or not 1 <= len(messages) <= 9 or len(messages) % 2 == 0:
                raise ValueError
            clean = []
            for index, message in enumerate(messages):
                role = "assistant" if index % 2 else "user"
                content = message["content"]
                if message["role"] != role or not isinstance(content, str) or not content.strip():
                    raise ValueError
                clean.append({"role": role, "content": content})
            size = sum(len(message["content"].encode()) for message in clean)
            if size > 6000 or len(clean[-1]["content"].encode()) > 3000:
                self.error(413, "Сократите сообщение или начните новый чат.")
                return
        except (ValueError, KeyError, TypeError):
            self.error(400, "Проверьте формат запроса.")
            return
        if not INFERENCE_SLOT.acquire(blocking=False):
            self.error(503, "Модель занята. Попробуйте через несколько секунд.")
            return
        try:
            day = datetime.datetime.now(datetime.timezone.utc).date().isoformat()
            limit, remaining = reserve(address, day)
            if not limit:
                self.error(429, "Суточный лимит исчерпан. Он обновится в 00:00 UTC.")
                return
            try:
                result = ollama("/api/chat", {
                    "model": model,
                    "messages": clean,
                    "stream": False,
                    "keep_alive": "2m",
                    "options": {"num_predict": limit, "num_ctx": CONTEXT_LIMIT},
                }, timeout=300)
                reply = result["message"]["content"]
                count = result.get("eval_count", limit)
                unused = limit - min(limit, max(0, count)) if type(count) is int else 0
            except (OSError, ValueError, KeyError, TypeError):
                refund(address, day, limit)
                self.error(502, "Модель сейчас недоступна. Попробуйте позже.")
                return
            refund(address, day, unused)
            self.send_json(200, {"reply": reply, "remaining": remaining + unused})
        finally:
            INFERENCE_SLOT.release()


if __name__ == "__main__":
    with sqlite3.connect(DATABASE) as db:
        db.execute(
            "CREATE TABLE IF NOT EXISTS quota "
            "(day TEXT, address TEXT, used INTEGER, PRIMARY KEY (day, address))"
        )
    ThreadingHTTPServer(("127.0.0.1", 18096), Handler).serve_forever()
