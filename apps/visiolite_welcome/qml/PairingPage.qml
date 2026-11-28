pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

//import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.pairing")

    signal continueSetup

    property string lastDeviceName: ""
    property string pairingState: ""
    property bool scanning: false

    Component.onCompleted: {
        if (!btBackend.bluetoothAvailable) {
            return;
        }

        btBackend.startPairing();
    }

    Component.onDestruction: {
        btBackend.stopPairing();
    }

    Connections {
        target: btBackend
        enabled: btBackend !== null

        function onStatusUpdated(deviceName, status) {
            root.lastDeviceName = deviceName;
            root.pairingState = status;
        }
        function onScanning(scanning) {
            root.scanning = scanning;
        }
    }

    ColumnLayout {
        spacing: 16

        BigscreenUI.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            opacity: (btBackend.bluetoothAvailable && root.scanning) ? 1 : 0
        }

        BigscreenUI.Label {
            text: {
                if (!btBackend.bluetoothAvailable) {
                    return qsTr("page.pairing.no_bluetooth");
                } else if (root.pairingState === "pairing") {
                    return qsTr("Pairing %1...").arg(root.lastDeviceName);
                } else if (root.pairingState === "connecting") {
                    return qsTr("Connecting %1...").arg(root.lastDeviceName);
                } else if (root.pairingState === "connected") {
                    return qsTr("Connected: %1").arg(root.lastDeviceName);
                }
                return qsTr("page.pairing.text");
            }
            Layout.bottomMargin: 16
            wrapMode: Text.Wrap
            Layout.alignment: Qt.AlignHCenter
        }

        BigscreenUI.Label {
            text: qsTr("page.pairing.support")
            wrapMode: Text.Wrap
            Layout.alignment: Qt.AlignHCenter
        }

        BigscreenUI.Button {
            text: qsTr("page.welcome.continue")
            icon.name: "go-next-symbolic"
            focus: true
            onClicked: () => {
                btBackend.stopPairing();
                root.continueSetup();
            }
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
