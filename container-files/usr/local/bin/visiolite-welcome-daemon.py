#!/usr/bin/env python3
import json
import os
import sys
from socket import socket
from subprocess import run, CalledProcessError


def handle_command(msg: dict) -> dict:
    action = msg.get("action")

    match action:
        case "set-language":
            locale: str | None = msg.get("locale")
            if locale is None:
                return {"ok": False, "error": "missing-locale"}

            try:
                run(("localectl", "set-locale", locale), check=True)
            except CalledProcessError:
                return {"ok": False, "error": "failed-to-set"}

            return {"ok": True}

        case "set-keyboard":
            layout: str | None = msg.get("layout")
            if layout is None:
                return {"ok": False, "error": "missing-layout"}

            try:
                run(("localectl", "set-keymap", layout), check=True)
            except CalledProcessError:
                return {"ok": False, "error": "failed-to-set"}

            return {"ok": True}

        case "set-timezone":
            timezone: str | None = msg.get("timezone")
            if timezone is None:
                return {"ok": False, "error": "missing-timezone"}

            try:
                run(("timedatectl", "set-timezone", timezone), check=True)
                run(("timedatectl", "set-ntp", "true"), check=True)
            except CalledProcessError:
                return {"ok": False, "error": "failed-to-set"}

            return {"ok": True}

        case "set-password":
            password: str | None = msg.get("password")
            if password is None:
                return {"ok": False, "error": "missing-password"}

            try:
                run("chpasswd", input="tvuser:" + password, check=True, text=True)
            except CalledProcessError:
                return {"ok": False, "error": "failed-to-set"}

            return {"ok": True}

        case "finish":
            try:
                run(("systemctl", "disable", "visiolite-welcome.service"), check=True)
            except CalledProcessError:
                return {"ok": False, "error": "failed-to-disable-service"}

            # The fedora repos just cause problems
            run(("flatpak", "remote-delete", "fedora"))

            # Shutdown
            run(("systemctl", "reboot"))

    return {"ok": False, "error": "unknown-action"}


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
