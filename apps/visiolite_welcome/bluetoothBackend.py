import subprocess

from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import Property, QLibraryInfo, QObject, QTimer, Signal, Slot

from PySide6.QtBluetooth import (
    QBluetoothAddress,
    QBluetoothDeviceInfo,
    QBluetoothLocalDevice,
    QBluetoothDeviceDiscoveryAgent,
)

HID_UUIDS = {
    "00001124-0000-1000-8000-00805f9b34fb",
    "00001812-0000-1000-8000-00805f9b34fb",
}

MINOR_INPUT_CLASSES = {
    p.value
    for p in (
        QBluetoothDeviceInfo.MinorPeripheralClass.KeyboardPeripheral,
        QBluetoothDeviceInfo.MinorPeripheralClass.PointingDevicePeripheral,
        QBluetoothDeviceInfo.MinorPeripheralClass.KeyboardWithPointingDevicePeripheral,
        QBluetoothDeviceInfo.MinorPeripheralClass.JoystickPeripheral,
        QBluetoothDeviceInfo.MinorPeripheralClass.GamepadPeripheral,
        QBluetoothDeviceInfo.MinorPeripheralClass.RemoteControlPeripheral,
    )
}


def is_input_device(device: QBluetoothDeviceInfo) -> bool:
    uuids = {u.toString()[1:-1].lower() for u in device.serviceUuids()}
    if uuids & HID_UUIDS:
        return True
    else:
        print("      HID failed")

    if (
        device.majorDeviceClass()
        != QBluetoothDeviceInfo.MajorDeviceClass.PeripheralDevice
    ):
        print("      Major failed", device.majorDeviceClass())
        return False

    return device.minorDeviceClass() in MINOR_INPUT_CLASSES


class BluetoothBackend(QObject):
    bluetoothAvailableChanged = Signal()
    scanning = Signal(bool)
    statusUpdated = Signal(
        str, str
    )  # (device_name, status_code: "scanning" | "pairing" | "connecting" | "connected" | "error")

    def __init__(self, app: QGuiApplication, force_disable_bt: bool = False):
        super().__init__(app)
        self._scanning = False

        self._adapter = QBluetoothLocalDevice()
        self._agent = QBluetoothDeviceDiscoveryAgent()

        if force_disable_bt:
            self._available = False
        elif self._adapter.isValid():
            print("[BT] Adapter is available")
            self._available = True
            subprocess.run(["rfkill", "unblock", "bluetooth"])
            self._adapter.powerOn()
        else:
            print("[BT] Adapter is NOT available")
            self._available = False

        print("[BT] Qt version:", QLibraryInfo.version().toString())

        print(
            "[BT] Supported discovery methods:",
            QBluetoothDeviceDiscoveryAgent.supportedDiscoveryMethods(),
        )

        self._agent.errorOccurred.connect(self.handleScanError)
        self._agent.finished.connect(self.scanningFinished)
        self._agent.canceled.connect(self.scanningFinished)
        self._agent.deviceDiscovered.connect(self.deviceDiscovered)
        self._adapter.pairingFinished.connect(self.pairingFinished)
        self._adapter.deviceConnected.connect(self.deviceConnected)
        self._agent.setLowEnergyDiscoveryTimeout(0)

        self._deviceNameCache: dict[str, str] = {}

        self._rescanTimer = QTimer(self)
        self._rescanTimer.setInterval(10_000)
        self._rescanTimer.timeout.connect(self.restartScan)

        app.aboutToQuit.connect(self.stopPairing)

    @Property(bool, notify=bluetoothAvailableChanged)
    def bluetoothAvailable(self):
        return self._available

    def scanningFinished(self):
        print("[BT] Scanning stopped")
        self._rescanTimer.stop()
        self._scanning = False
        self.scanning.emit(self._scanning)

    def deviceDiscovered(self, device: QBluetoothDeviceInfo):
        name = device.name()
        print(f"[BT] {name} discovered")

        if (
            self._adapter.pairingStatus(device.address())
            != QBluetoothLocalDevice.Pairing.Unpaired
        ):
            print("     Device is already paired")
            return

        core_config = device.coreConfigurations()
        if (
            core_config
            & QBluetoothDeviceInfo.CoreConfiguration.LowEnergyCoreConfiguration
        ):
            print("     BLE device")

        if not is_input_device(device):
            print("     Device seem to NOT be an input device")
            return

        self._deviceNameCache[device.address().toString()] = name
        self.statusUpdated.emit(name, "pairing")
        print("     Requesting pairing...")
        self._adapter.requestPairing(
            device.address(), QBluetoothLocalDevice.Pairing.Paired
        )

    def pairingFinished(
        self, address: QBluetoothAddress, pairing: QBluetoothLocalDevice.Pairing
    ):
        name = self._deviceNameCache[address.toString()]
        print(f"[BT] {name} has finished pairing")
        self.statusUpdated.emit(name, "connected")
        self.stopPairing()

    def deviceConnected(self, address: QBluetoothAddress):
        address_str = address.toString()
        name = self._deviceNameCache.get(address_str, address_str)
        print(f"[BT] {name} is now connected")
        # Yes it connects before pairing no I won't fix this
        self.statusUpdated.emit(name, "connecting")

    def handleScanError(self, error):
        print("[BT] Discovery error:", error)
        print("[BT] Error string:", self._agent.errorString())
        self._available = False
        self._scanning = False
        self.scanning.emit(self._scanning)
        self.bluetoothAvailableChanged.emit()
        self._rescanTimer.stop()

    def restartScan(self):
        if not self._scanning:
            return
        print("[BT] Doing dohickey-workaround")
        subprocess.run(["bluetoothctl", "scan", "off"])
        subprocess.run(["bluetoothctl", "scan", "on"])

    @Slot()
    def startPairing(self):
        if not self._available:
            print("[BT] Can't start scanning: BT not available")
            return
        print("[BT] Start scanning...")
        subprocess.run(["bluetoothctl", "scan", "on"])
        self._deviceNameCache.clear()

        if self._agent.isActive():
            self._agent.stop()

        self._agent.start()
        self._rescanTimer.start()
        self._scanning = True
        self.scanning.emit(self._scanning)

    @Slot()
    def stopPairing(self):
        if not self._scanning:
            return
        print("[BT] Stopping scanning...")
        self._rescanTimer.stop()
        if self._agent.isActive():
            self._agent.stop()
