#!/usr/bin/env python3
"""Fake OpenAI-compatible vision endpoint, to drive every "Foto al piatto" state without API credits.

Run:    python3 -I scripts/fake-vision-server.py [--port 8089]
App:    Profilo -> Analisi foto -> provider "Compatibile OpenAI",
        base URL  http://127.0.0.1:8089/v1   (the app posts to {base}/chat/completions;
        "http://127.0.0.1:8089" works too). Model: any text. Key: may be left empty.

Put a marker in the photo's context/detail text (case-insensitive). No marker means #ok.
    #ok       valid estimate: 3 ingredients, medium confidence
    #domande  estimate with 2 questions; once answered (correction sent) a plain estimate
    #529      HTTP 529 overloaded          #500  HTTP 500
    #rotto    HTTP 200 but 2000 kcal/100 g, so the app's validation rejects it
    #lento    valid estimate after 20 s (background the app meanwhile)
    #nocibo   is_food=false ("è un mazzo di chiavi")
On a correction the reply keeps the ids and raises the first ingredient's grams by 50.
Nothing but mode, path and status is logged; headers (the key) never are.
"""
import argparse
import json
import re
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MARKERS = ("#domande", "#529", "#500", "#rotto", "#lento", "#nocibo", "#ok")
PATHS = ("/v1/chat/completions", "/chat/completions")

INGREDIENTS = [
    ("i1", "Pasta di semola", "cotta", 180, 158, 5.8, 31, 0.9),
    ("i2", "Ragù di carne", "cotto", 90, 130, 9, 4, 8),
    ("i3", "Parmigiano", "grattugiato", 15, 392, 33, 0, 28),
]
QUESTIONS = [
    {"id": "q1", "text": "Che tipo di carne c'è nel ragù?", "suggestions": ["Manzo", "Maiale", "Misto"]},
    {"id": "q2", "text": "Quanto condimento hai usato?", "suggestions": ["Poco", "Normale", "Abbondante", "Molto"]},
]


def estimate(ingredients=None, questions=()):
    rows = ingredients or [
        dict(id=i, name=n, state=s, grams=g, kcal_per_100g=k, protein_per_100g=p, carbs_per_100g=c, fat_per_100g=f)
        for i, n, s, g, k, p, c, f in INGREDIENTS
    ]
    return {"is_food": True, "not_food_reason": "", "dish_name": "Pasta al ragù", "confidence": "medium",
            "confidence_reason": "Le porzioni sono stimate a occhio.", "ingredients": rows, "questions": list(questions)}


def payload_for(mode, text):
    revision = "Revise the current analysis" in text
    if mode == "#nocibo":
        return {"is_food": False, "not_food_reason": "è un mazzo di chiavi", "dish_name": "", "confidence": "low",
                "confidence_reason": "", "ingredients": [], "questions": []}
    if mode == "#rotto":
        data = estimate()
        data["ingredients"][0]["kcal_per_100g"] = 2000
        return data
    if revision:
        # Rebuild from the app's "Current analysis" JSON so ids stay stable; fall back to the canned dish.
        match = re.search(r"Current analysis:\n(\{.*?\})\n\nUser correction", text, re.S)
        try:
            data = json.loads(match.group(1))
        except (AttributeError, ValueError):
            data = estimate()
        data["questions"] = []
        if data.get("ingredients"):
            first = data["ingredients"][0]
            first["grams"] = min(first["grams"] + 50, 3000)
        return data
    return estimate(questions=QUESTIONS if mode == "#domande" else ())


def request_text(body):
    """Every text part of every message, lowercased; image parts are skipped."""
    parts = []
    for message in body.get("messages", []):
        content = message.get("content")
        if isinstance(content, str):
            parts.append(content)
        elif isinstance(content, list):
            parts += [p.get("text", "") for p in content if isinstance(p, dict) and p.get("type") == "text"]
    return "\n".join(parts)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):  # silence the default access log
        pass

    def reply(self, mode, status, body):
        raw = json.dumps(body, ensure_ascii=False).encode()
        print(f"{mode} {self.path} -> {status}", file=sys.stderr, flush=True)
        try:
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)
        except (BrokenPipeError, ConnectionResetError):
            pass  # the app gave up (cancelled or backgrounded)

    def do_POST(self):
        if self.path not in PATHS:
            return self.reply("-", 404, {"error": {"message": "not found"}})
        try:
            body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            text = request_text(body)
        except (ValueError, AttributeError):
            return self.reply("-", 400, {"error": {"message": "bad request"}})
        lowered = text.lower()
        mode = next((m for m in MARKERS if m in lowered), "#ok")
        if mode in ("#529", "#500"):
            status = int(mode[1:])
            return self.reply(mode, status, {"error": {"type": "overloaded_error" if status == 529 else "server_error",
                                                       "message": "Overloaded" if status == 529 else "Internal server error"}})
        if mode == "#lento":
            time.sleep(20)
        content = json.dumps(payload_for(mode, text), ensure_ascii=False)
        self.reply(mode, 200, {"id": "chatcmpl-fake", "object": "chat.completion", "model": body.get("model", "fake"),
                               "choices": [{"index": 0, "message": {"role": "assistant", "content": content},
                                            "finish_reason": "stop"}]})


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8089)
    port = parser.parse_args().port
    print(f"fake vision server on http://127.0.0.1:{port}/v1", file=sys.stderr, flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
