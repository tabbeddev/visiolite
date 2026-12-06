import sys
import asyncio
from dbus_next.message import Message
from dbus_next.aio.message_bus import MessageBus
from pathlib import Path

from PySide6.QtCore import QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

from bluetoothBackend import BluetoothBackend
from newLanguageBackend import LanguageBackend
from socketBackend import SocketBackend

ROOT_PATH = Path(__file__).absolute().parent
APP_LAUNCHER_KEYS: list | None = None


async def _set_shortcut_keys_async(keys: list | None):
    if keys is None:
        return
    bus = await MessageBus().connect()
    msg = Message(
        destination="org.kde.kglobalaccel",
        path="/kglobalaccel",
        interface="org.kde.KGlobalAccel",
        member="setShortcutKeys",
        signature="asa(ai)u",
        body=[
            [
                "plasmashell",
                "activate application launcher",
                "Plasma",
                "Activate Application Launcher",
            ],
            keys,
            6,
        ],
    )
    await bus.call(msg)
    bus.disconnect()


async def _get_shortcut_keys_async():
    bus = await MessageBus().connect()
    msg = Message(
        destination="org.kde.kglobalaccel",
        path="/kglobalaccel",
        interface="org.kde.KGlobalAccel",
        member="shortcutKeys",
        signature="as",
        body=[
            [
                "plasmashell",
                "activate application launcher",
                "Plasma",
                "Activate Application Launcher",
            ],
        ],
    )
    reply = await bus.call(msg)
    bus.disconnect()
    if reply:
        global APP_LAUNCHER_KEYS
        APP_LAUNCHER_KEYS = reply.body[0]


async def on_app_launch():
    await _get_shortcut_keys_async()
    await _set_shortcut_keys_async([])


async def on_app_quit():
    await _set_shortcut_keys_async(APP_LAUNCHER_KEYS)


def addDevImportPaths(engine: QQmlApplicationEngine):
    files_root = Path(__file__).absolute().parents[2] / "container-files"
    if files_root.is_dir():
        print("Dev environment detected. Adding additional imports...")
        engine.addImportPath(files_root / "usr" / "lib64" / "qt6" / "qml")


def app(disable_shortcuts: bool, disable_bluetooth: bool, ignore_settings: bool):
    app = QGuiApplication(sys.argv)
    engine = QQmlApplicationEngine()
    addDevImportPaths(engine)

    socketBackend = SocketBackend(app, ignore_settings)
    engine.rootContext().setContextProperty("socketBackend", socketBackend)

    langBackend = LanguageBackend(
        app, engine, ROOT_PATH, ignore_settings, socketBackend
    )
    engine.rootContext().setContextProperty("langBackend", langBackend)

    btBackend = BluetoothBackend(app, disable_bluetooth)
    engine.rootContext().setContextProperty("btBackend", btBackend)

    engine.addImportPath(Path(__file__).parent)
    engine.loadFromModule("qml", "Main")

    if disable_shortcuts:
        QTimer.singleShot(0, lambda: asyncio.run(on_app_launch()))
        app.aboutToQuit.connect(lambda: asyncio.run(on_app_quit()))

    if not engine.rootObjects():
        return -1
    return app.exec()
