#!/usr/bin/env python3
"""P4.48.23 standalone, ephemeral multiplayer-room demonstration.

Standard-library only. Runs on loopback by default. No connection to SAOMD,
its original Photon networking protocol, or any existing database.
"""
from __future__ import annotations

import argparse
import hmac
import json
import math
import re
import secrets
import threading
import time
from dataclasses import dataclass, field
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

VERSION = "P4.48.23"
WORLD_W, WORLD_H = 1200, 700
STALE_AFTER_SECONDS = 30.0
MAX_PLAYERS = 8
MAX_BODY_BYTES = 4096
ROOM_PATTERN = re.compile(r"^[a-z0-9][a-z0-9_-]{0,31}$")
COLOR_PALETTE = ["#5dd8ff", "#ffb97f", "#bb94ff", "#85edbc", "#ff88be", "#ffe087", "#8fe7e6", "#dfdad0"]
STATIC_FILES = {
    "/": ("web/index.html", "text/html; charset=utf-8"),
    "/app.js": ("web/app.js", "application/javascript; charset=utf-8"),
    "/style.css": ("web/style.css", "text/css; charset=utf-8"),
}
BASE_DIR = Path(__file__).resolve().parent


class ApiError(Exception):
    def __init__(self, status: int, message: str):
        super().__init__(message)
        self.status = status
        self.message = message


@dataclass
class Player:
    player_id: str
    token: str
    name: str
    color: str
    x: float
    y: float
    last_seen: float

    def public(self) -> dict:
        return {"id": self.player_id, "name": self.name,
                "color": self.color, "x": round(self.x, 1), "y": round(self.y, 1)}


@dataclass
class Room:
    players: dict[str, Player] = field(default_factory=dict)
    revision: int = 0
    condition: threading.Condition = field(default_factory=lambda: threading.Condition(threading.RLock()))

    def expire_locked(self) -> bool:
        now = time.monotonic()
        expired = [id_ for id_, p in self.players.items() if now - p.last_seen > STALE_AFTER_SECONDS]
        for id_ in expired:
            del self.players[id_]
        if expired:
            self.revision += 1
            self.condition.notify_all()
        return bool(expired)

    def state_locked(self, room_name: str) -> dict:
        return {"room": room_name, "revision": self.revision,
                "players": [p.public() for p in self.players.values()],
                "world": {"width": WORLD_W, "height": WORLD_H}}


class RoomService:
    def __init__(self):
        self.rooms: dict[str, Room] = {}
        self.mutex = threading.RLock()
        self.started = time.monotonic()

    def room(self, name: str) -> Room:
        if not isinstance(name, str) or not ROOM_PATTERN.fullmatch(name):
            raise ApiError(400, "Room must be 1–32 lowercase letters, digits, hyphens, or underscores.")
        with self.mutex:
            return self.rooms.setdefault(name, Room())

    @staticmethod
    def auth_locked(room: Room, player_id: object, token: object) -> Player:
        if not isinstance(player_id, str) or not isinstance(token, str):
            raise ApiError(401, "Missing player credentials; join the room again.")
        player = room.players.get(player_id)
        if player is None or not hmac.compare_digest(player.token, token):
            raise ApiError(401, "Player session expired or invalid; join again.")
        return player

    def join(self, data: dict) -> dict:
        room_name = data.get("room", "town-1")
        name = data.get("name")
        if not isinstance(name, str) or not 1 <= len(name.strip()) <= 22:
            raise ApiError(400, "Choose a player name of 1–22 characters.")
        clean_name = " ".join(name.strip().split())
        if any(ord(ch) < 32 for ch in clean_name):
            raise ApiError(400, "Invalid characters in player name.")
        room = self.room(room_name)
        with room.condition:
            room.expire_locked()
            if len(room.players) >= MAX_PLAYERS:
                raise ApiError(409, f"This demo room is full ({MAX_PLAYERS} players).")
            used = {p.color for p in room.players.values()}
            color = next((c for c in COLOR_PALETTE if c not in used), COLOR_PALETTE[0])
            n = len(room.players)
            positions = [(265, 380), (930, 350), (570, 500), (750, 500),
                         (430, 290), (790, 250), (280, 530), (920, 530)]
            x, y = positions[n]
            player_id = secrets.token_hex(10)
            token = secrets.token_urlsafe(32)
            p = Player(player_id, token, clean_name, color, x, y, time.monotonic())
            room.players[player_id] = p
            room.revision += 1
            room.condition.notify_all()
            return {"ok": True, "playerId": player_id, "token": token,
                    "state": room.state_locked(room_name)}

    def heartbeat(self, data: dict) -> dict:
        room_name = data.get("room")
        room = self.room(room_name)
        with room.condition:
            room.expire_locked()
            p = self.auth_locked(room, data.get("playerId"), data.get("token"))
            p.last_seen = time.monotonic()
            return {"ok": True}

    def move(self, data: dict) -> dict:
        room_name = data.get("room")
        room = self.room(room_name)
        try:
            x = float(data.get("x"))
            y = float(data.get("y"))
        except (ValueError, TypeError, OverflowError):
            raise ApiError(400, "Coordinates must be numbers.")
        if not math.isfinite(x) or not math.isfinite(y):
            raise ApiError(400, "Coordinates must be finite numbers.")
        x, y = max(35, min(WORLD_W - 35, x)), max(35, min(WORLD_H - 35, y))
        with room.condition:
            room.expire_locked()
            p = self.auth_locked(room, data.get("playerId"), data.get("token"))
            p.last_seen = time.monotonic()
            if abs(x - p.x) >= 0.3 or abs(y - p.y) >= 0.3:
                p.x, p.y = x, y
                room.revision += 1
                room.condition.notify_all()
            return {"ok": True, "revision": room.revision, "x": round(p.x, 1), "y": round(p.y, 1)}

    def leave(self, data: dict) -> dict:
        room = self.room(data.get("room"))
        with room.condition:
            room.expire_locked()
            p = self.auth_locked(room, data.get("playerId"), data.get("token"))
            del room.players[p.player_id]
            room.revision += 1
            room.condition.notify_all()
            return {"ok": True}

    def poll(self, data: dict) -> dict:
        room_name = data.get("room")
        room = self.room(room_name)
        try:
            since = int(data.get("since", -1))
        except (ValueError, TypeError):
            raise ApiError(400, "Invalid revision.")
        deadline = time.monotonic() + 12
        with room.condition:
            while True:
                room.expire_locked()
                p = self.auth_locked(room, data.get("playerId"), data.get("token"))
                p.last_seen = time.monotonic()  # active long-poll is its own heartbeat
                if room.revision != since:
                    return {"ok": True, "changed": True, "state": room.state_locked(room_name)}
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    return {"ok": True, "changed": False, "state": room.state_locked(room_name)}
                room.condition.wait(timeout=min(remaining, 2.0))


class TownHandler(BaseHTTPRequestHandler):
    server_version = "PrivateTown/0.1"
    protocol_version = "HTTP/1.1"

    def log_message(self, format: str, *args):
        print(f"[{self.log_date_time_string()}] {self.client_address[0]} {format % args}", flush=True)

    @property
    def service(self) -> RoomService:
        return self.server.room_service  # type: ignore[attr-defined]

    def _send(self, code: int, payload: bytes, mime: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(payload)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "no-referrer")
        self.end_headers()
        try:
            self.wfile.write(payload)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def _json(self, code: int, response: dict) -> None:
        self._send(code, json.dumps(response, separators=(",", ":")).encode("utf-8"), "application/json; charset=utf-8")

    def _origin_ok(self) -> bool:
        origin = self.headers.get("Origin")
        if not origin:
            return True  # non-browser HTTP test clients
        parsed = urlsplit(origin)
        return parsed.scheme == "http" and parsed.netloc.lower() == (self.headers.get("Host") or "").lower()

    def do_GET(self) -> None:
        path = urlsplit(self.path).path
        if path == "/health":
            self._json(200, {"ok": True, "version": VERSION, "uptimeSeconds": round(time.monotonic() - self.service.started)})
            return
        if path not in STATIC_FILES:
            self._json(404, {"error": "Not found"})
            return
        file_rel, mime = STATIC_FILES[path]
        try:
            payload = (BASE_DIR / file_rel).read_bytes()
        except OSError:
            self._json(500, {"error": "Missing web asset"})
            return
        self._send(200, payload, mime)

    def do_POST(self) -> None:
        path = urlsplit(self.path).path
        actions = {"/api/join": self.service.join,
                   "/api/poll": self.service.poll,
                   "/api/move": self.service.move,
                   "/api/heartbeat": self.service.heartbeat,
                   "/api/leave": self.service.leave}
        if path not in actions:
            self._json(404, {"error": "Unknown endpoint"})
            return
        if not self._origin_ok():
            self._json(403, {"error": "Cross-origin requests are disabled."})
            return
        if self.headers.get("Content-Type", "").split(";", 1)[0].strip().lower() != "application/json":
            self._json(415, {"error": "Content-Type must be application/json."})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if length < 1 or length > MAX_BODY_BYTES:
                raise ApiError(413, "Request body is missing or too large.")
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ApiError(400, "Expected a JSON object.")
            result = actions[path](data)
            self._json(200, result)
        except (ValueError, UnicodeDecodeError, json.JSONDecodeError):
            self._json(400, {"error": "Invalid JSON request."})
        except ApiError as exc:
            self._json(exc.status, {"error": exc.message})
        except (BrokenPipeError, ConnectionResetError):
            pass


def make_server(host: str, port: int) -> ThreadingHTTPServer:
    server = ThreadingHTTPServer((host, port), TownHandler)
    server.daemon_threads = True
    server.room_service = RoomService()  # type: ignore[attr-defined]
    return server


def main():
    parser = argparse.ArgumentParser(description="Standalone SAOMD-inspired private Town room demonstration")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", default=8765, type=int)
    parser.add_argument("--allow-lan", action="store_true", help="Explicitly authorize binding beyond local loopback")
    args = parser.parse_args()
    if args.host not in ("127.0.0.1", "localhost") and not args.allow_lan:
        parser.error("Non-loopback binding requires --allow-lan. Demo has NO production authentication or TLS.")
    server = make_server(args.host, args.port)
    print(f"\n{VERSION} standalone private Town room prototype", flush=True)
    print("NOT connected to SAOMD / Photon / Supabase. Temporary in-memory rooms only.", flush=True)
    print(f"Open two separate browser windows: http://127.0.0.1:{server.server_port}", flush=True)
    print("Press Ctrl+C to stop. No APK or game-state changes.\n", flush=True)
    try:
        server.serve_forever(poll_interval=0.25)
    except KeyboardInterrupt:
        print("\nStopping private Town demo...", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
