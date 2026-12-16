from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import QObject, Slot
import socket
import json

SOCKET_PATH = "/run/visiolite/welcome.sock"


class SocketBackend(QObject):
    def __init__(self, app: QGuiApplication, ignore_settings: bool):
        super().__init__(app)
        self.ignore_settings = ignore_settings

    @Slot(dict)
    def callSocket(self, message: dict) -> dict | None:
        print(f"[SOCKET] Calling with {message=}")

        if self.ignore_settings:
            return

        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
                client.settimeout(3)
                client.connect(SOCKET_PATH)

                client.sendall((json.dumps(message) + "\n").encode())

                chunks = []
                while True:
                    data = client.recv(4096)
                    if not data:
                        break
                    chunks.append(data)
                    if b"\n" in data:
                        break

                print("[SOCKET] Closed listening")

                if not chunks:
                    print("[SOCKET] Empty response received")
                    return

                response = json.loads(b"".join(chunks))

                if not response.get("ok", False):
                    print("[SOCKET] Reponse ok was False")
                    print("         Reponse:", response)
        except (OSError, TimeoutError, ValueError) as e:
            print(f"[SOCKET] Encountered {e.__class__.__name__}: {e.args=}")
