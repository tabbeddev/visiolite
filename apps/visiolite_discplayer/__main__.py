# pyright: reportAttributeAccessIssue=false
import json
import sys
import os
import asyncio
import threading
import pyudev
import mimetypes
import discid
import musicbrainzngs

from glob import glob
from subprocess import run
from dbus_next.errors import InterfaceNotFoundError
from dbus_next.aio.message_bus import MessageBus
from dbus_next.constants import BusType
from pathlib import Path
from typing import TypedDict

from PySide6.QtCore import (
    Property,
    QObject,
    QTimer,
    QTranslator,
    Qt,
    Signal,
    Slot,
    QLocale,
)
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

UDISKS2_SERVICE = "org.freedesktop.UDisks2"
BLOCK_PREFIX = "/org/freedesktop/UDisks2/block_devices"
BLOCK_IFACE = "org.freedesktop.UDisks2.Block"
FILESYSTEM_IFACE = "org.freedesktop.UDisks2.Filesystem"
DRIVE_IFACE = "org.freedesktop.UDisks2.Drive"
PROPS_IFACE = "org.freedesktop.DBus.Properties"

AUDIO_EXTENSIONS = {
    ".mp3",
    ".flac",
    ".wav",
    ".ogg",
    ".oga",
    ".opus",
    ".m4a",
    ".aac",
    ".wma",
    ".aiff",
    ".aif",
}

EJECT_OPTS: dict[str, str | int] = {"visiolite-support_eject": "yes"}
AUDIO_OPTS: dict[str, str | int] = {"audiomode-enable": "yes"}

musicbrainzngs.set_useragent("visiolite-discplayer", "0.1", "moerchn123@proton.me")


class Metadata(TypedDict):
    artists: list[str] | str
    titles: list[str]
    album_name: str
    cover_url: str | None


def _unwrap(val):
    return val.value if hasattr(val, "value") else val


async def _get_block_object(bus: MessageBus, blockdevice: str):
    dev_name = blockdevice.removeprefix("/dev/")
    path = f"{BLOCK_PREFIX}/{dev_name}"
    introspection = await bus.introspect(UDISKS2_SERVICE, path)
    return bus.get_proxy_object(UDISKS2_SERVICE, path, introspection)


async def mount_blockdevice(bus: MessageBus, blockdevice: str) -> str | None:
    obj = await _get_block_object(bus, blockdevice)

    try:
        fs_iface = obj.get_interface(FILESYSTEM_IFACE)
        props_iface = obj.get_interface(PROPS_IFACE)
    except InterfaceNotFoundError:
        return

    existing_mountpoints = await props_iface.call_get(FILESYSTEM_IFACE, "MountPoints")
    points: list[bytes] = _unwrap(existing_mountpoints)
    if len(points) > 0:
        return points[0].decode().removesuffix("\x00")

    mountpoint = await fs_iface.call_mount({})
    return _unwrap(mountpoint)


async def unmount_blockdevice(bus: MessageBus, blockdevice: str) -> bool:
    obj = await _get_block_object(bus, blockdevice)
    try:
        fs_iface = obj.get_interface(FILESYSTEM_IFACE)
        props_iface = obj.get_interface(PROPS_IFACE)
    except InterfaceNotFoundError:
        return False

    existing_mountpoints = await props_iface.call_get(FILESYSTEM_IFACE, "MountPoints")
    points: list[bytes] = _unwrap(existing_mountpoints)
    if len(points) == 0:
        return True

    await fs_iface.call_unmount({})
    return True


async def eject_blockdevice(bus: MessageBus, blockdevice: str) -> bool:
    obj = await _get_block_object(bus, blockdevice)

    try:
        props_iface = obj.get_interface(PROPS_IFACE)
    except InterfaceNotFoundError:
        return False

    drive_path = _unwrap(await props_iface.call_get(BLOCK_IFACE, "Drive"))
    if not drive_path or drive_path == "/":
        return False

    drive_intro = await bus.introspect(UDISKS2_SERVICE, drive_path)
    drive_obj = bus.get_proxy_object(UDISKS2_SERVICE, drive_path, drive_intro)
    drive_iface = drive_obj.get_interface(DRIVE_IFACE)

    await drive_iface.call_eject({})
    return True


def is_audio_cd(context: pyudev.Context, device: str):
    device = pyudev.Devices.from_device_file(context, device)
    return int(device.properties.get("ID_CDROM_MEDIA_TRACK_COUNT_AUDIO", "-1")) > 0


def is_file_audio_cd(m: str):
    mount = Path(m)
    matching_files = 0
    total_files = 0
    for file in mount.iterdir():
        if not file.is_file():
            continue
        total_files += 1

        name = file.name
        mime_type, _ = mimetypes.guess_file_type(name)

        if (
            mime_type and mime_type.startswith("audio/")
        ) or file.suffix.lower() in AUDIO_EXTENSIONS:
            matching_files += 1

    if total_files == 0:
        return False

    return (matching_files / total_files) > 0.5


def get_cd_metadata(device: str) -> tuple[Metadata | None, int]:
    disc = discid.read(device)
    try:
        res = musicbrainzngs.get_releases_by_discid(disc.id, ["artists", "recordings"])
    except musicbrainzngs.ResponseError:
        print(" Failed to get metadata")
        return None, disc.seconds

    if "cdstub" in res:
        print(" CD Stub received")
        stub = res["cdstub"]
        track_list = stub.get("track-list", [])

        return {
            "album_name": stub.get("title", "Audio CD"),
            "cover_url": None,
            "artists": [t.get("artist", "Unknown") for t in track_list],
            "titles": [
                t.get("title", "Track " + str(idx)) for idx, t in enumerate(track_list)
            ],
        }, disc.seconds
    else:
        print(" Full metadata received")
        release = res["disc"]["release-list"][0]
        release_id = release["id"]

        chosen_medium = None
        for medium in release.get("medium-list", []):
            for d in medium.get("disc-list", []):
                if d.get("id") == disc.id:
                    chosen_medium = medium

        if not chosen_medium:
            chosen_medium = release["medium-list"][0]

        cover_url = None
        try:
            img_data = musicbrainzngs.get_image_list(release_id)
            images = img_data.get("images", [])
            front = next((img for img in images if img.get("front")), None)
            chosen_img = front or (images[0] if images else None)
            if chosen_img:
                cover_url = chosen_img.get("image")
        except musicbrainzngs.ResponseError:
            cover_url = None

        artists: str | list[str] = []
        titles: list[str] = []
        for track in chosen_medium["track-list"]:
            artists.append(track["artist-credit"][0]["artist"]["name"])
            titles.append(track["recording"]["title"])

        # Check for repeating artists
        if artists.count(artists[0]) == len(artists):
            artists = artists[0]

        return {
            "album_name": release["title"],
            "cover_url": cover_url,
            "artists": artists,
            "titles": titles,
        }, disc.seconds


class DiscBackend(QObject):
    statusChanged = Signal(str)
    eject = Signal()

    scanningChanged = Signal()
    runningChanged = Signal()

    quitRequested = Signal()

    def __init__(self, app: QGuiApplication):
        super().__init__(app)
        self._app = app
        self._scanning = False
        self._running = False

    @Property(bool, notify=scanningChanged)
    def scanning(self):
        return self._scanning

    @Property(bool, notify=runningChanged)
    def running(self):
        return self._running

    async def run_mpv(
        self,
        args: tuple[str, ...],
        disc_block_device: str,
        script_opts: dict[str, str | int] = {},
    ):
        cmd_args = ["mpv"]
        self._running = True
        self.runningChanged.emit()

        script_opts = {**script_opts, **EJECT_OPTS}
        if script_opts:
            cmd_args.append(
                "--script-opts=" + ",".join(f"{k}={v}" for k, v in script_opts.items())
            )

        cmd_args += args

        print(f"Calling mpv with {' '.join(cmd_args)}")

        process = run(cmd_args, capture_output=True, text=True)

        print("MPV quit")
        if process.returncode != 0:
            print("Correction: MPV crashed")
            self.statusChanged.emit("playback-error")

            self._scanning = False
            self.scanningChanged.emit()

            self._running = False
            self.runningChanged.emit()
            return

        # Eject requested check
        last_lines = process.stdout.splitlines()[-5:]
        should_eject = any(filter(lambda v: v == "[visiolite] %%eject%%", last_lines))

        if should_eject:
            print("Eject requested")
            self.eject.emit()
            bus = await MessageBus(bus_type=BusType.SYSTEM).connect()
            await unmount_blockdevice(bus, disc_block_device)
            await eject_blockdevice(bus, disc_block_device)

        print("Quitting app")
        self.quitRequested.emit()

    def start_disc_check(self):
        # this is probably a very bad idea, but it works...
        thread = threading.Thread(
            target=asyncio.run, daemon=True, args=(self.run_disc_check(),)
        )
        thread.start()
        print("Skin Check initialised")

    async def run_disc_check(self):
        discs = glob("/dev/sr*")
        found_disc = False

        if not discs:
            print("No drive found")
            self.statusChanged.emit("no-drive")
            return

        self._scanning = True
        self.scanningChanged.emit()

        context = pyudev.Context()
        bus = await MessageBus(bus_type=BusType.SYSTEM).connect()

        for disc in discs:
            self.statusChanged.emit("scanning")

            # Audio CD Check
            if is_audio_cd(context, disc):
                print("Audio CD detected")
                self.statusChanged.emit("audio-metasearch")

                print("Searching for metadata for the CD...")
                meta, duration = get_cd_metadata(disc)
                meta_dict = {}

                if meta:
                    meta_str = (
                        json.dumps(meta, ensure_ascii=False, separators=(",", ":"))
                        if meta
                        else ""
                    )
                    raw_bytes = meta_str.encode("utf-8")
                    meta_dict = {
                        "audiomode-meta_json": f"%{len(raw_bytes)}%{meta_str}",
                    }

                self.statusChanged.emit("audio")
                return await self.run_mpv(
                    (
                        "--profile=visiolite-audio",
                        "--cache-secs=120",
                        "cdda:///" + disc,
                    ),
                    disc,
                    EJECT_OPTS
                    | AUDIO_OPTS
                    | meta_dict
                    | {
                        "audiomode-duration": duration,
                    },
                )

            # Every type that requires mounting
            mount = await mount_blockdevice(bus, disc)
            if not mount:
                continue

            found_disc = True

            # File CD with audio files check
            if is_file_audio_cd(mount):
                print("File Audio CD detected")
                self.statusChanged.emit("audio")

                return await self.run_mpv(
                    ("--profile=visiolite-audio", mount),
                    disc,
                    EJECT_OPTS | AUDIO_OPTS,
                )

            is_dvd = os.path.isfile(mount + "/VIDEO_TS/VIDEO_TS.IFO") and "dvd:///"
            is_bluray = os.path.isfile(mount + "/BDMV/index.bdmv") and "bluray:///"

            # DVD Video Check
            if is_dvd:
                print("DVD Video detected")
                self.statusChanged.emit("dvd")

            # Blu-Ray Movie Check
            if is_bluray:
                print("Blu-Ray Movie detected")
                self.statusChanged.emit("bluray")

            if is_bluray or is_dvd:
                return await self.run_mpv(
                    (
                        "--volume=150",
                        (is_bluray or is_dvd or "") + mount,
                    ),
                    disc,
                    EJECT_OPTS,
                )

            # Fallthrough if disc is not playable

        self._scanning = False
        self.scanningChanged.emit()

        bus.disconnect()

        if found_disc:
            print("No playable disc found")
            self.statusChanged.emit("no-playable")
        else:
            print("No disc (at all) found")
            self.statusChanged.emit("no-disc")

    @Slot()
    def rescan(self):
        print("rescan requested")
        if not self._scanning:
            self.start_disc_check()


def app():
    app = QGuiApplication(sys.argv)
    app.setDesktopFileName("de.tabbeddev.visiolite.discplayer")

    # Translation
    root_path = Path(__file__).absolute().parent
    tr_path = root_path / "translations"

    supported_translations = {lang.name.split(".")[0] for lang in tr_path.iterdir()}

    app_translator = QTranslator(app)
    locale = QLocale.system()
    lang_code = locale.languageToCode(locale.language())

    if lang_code not in supported_translations:
        lang_code = "en"

    path = tr_path / (lang_code + ".qm")

    if app_translator.load(str(path)):
        app.installTranslator(app_translator)

    # QML Engine
    engine = QQmlApplicationEngine()

    # Load DiscBackend
    discBackend = DiscBackend(app)
    discBackend.quitRequested.connect(app.quit, Qt.ConnectionType.QueuedConnection)
    engine.rootContext().setContextProperty("discBackend", discBackend)

    QTimer.singleShot(0, discBackend.start_disc_check)

    # Load the App.qml file
    engine.load(root_path / "App.qml")

    if not engine.rootObjects():
        return -1
    return app.exec()


if __name__ == "__main__":
    exit(app())
