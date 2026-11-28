#!/usr/bin/env python3
import json
import os
from socket import socket
import sys


def handle_command(msg: dict):
    action = msg.get("action")

    match action:
        case "echo":
            return {"ok": True, "message": msg.get("message")}

    return {"ok": False, "error": "unknown_action"}


def main():
    sock = socket(fileno=3)
    sock.listen(5)

    while True:
        conn, _ = sock.accept()
        with conn:
            try:
                raw = conn.recv(65536).decode().strip()
                if not raw:
                    continue

                reply = handle_command(json.loads(raw))
                conn.sendall((json.dumps(reply) + "\n").encode())
            except Exception as exc:
                print("Didn't work")


if __name__ == "__main__":
    if os.environ.get("LISTEN_FDS") != "1":
        sys.exit(1)

    main()
