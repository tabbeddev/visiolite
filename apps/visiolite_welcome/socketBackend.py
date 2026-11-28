from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import QObject
import socket
import json


class SocketBackend(QObject):
    def __init__(self, app: QGuiApplication):
        super().__init__(app)

        self._socket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)

        app.aboutToQuit.connect(self._socket.close)
