pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ApplicationWindow {
    id: root

    visible: true
    title: "Visiolite Disc Player"

    initialPage: pageWrapper

    Component {
        id: pageWrapper

        BigscreenUI.Page {
            id: page
            title: root.title
            background: Image {
                anchors.fill: parent
                // The same image the audio mode in mpv uses
                source: "file:///usr/share/wallpapers/Nexus/contents/images_dark/5120x2880.png"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Icon {
                    id: icon
                    source: "media-optical"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.round(page.height * 0.3)
                    Layout.preferredHeight: Math.round(page.height * 0.3)
                }

                BigscreenUI.Label {
                    id: largeLabel
                    type: BigscreenUI.Label.Section
                    font.weight: Font.Medium
                    text: qsTr("default.large")
                    Layout.alignment: Qt.AlignHCenter
                }

                BigscreenUI.Label {
                    id: smallLabel
                    text: qsTr("default.small")
                    Layout.alignment: Qt.AlignHCenter
                    wrapMode: Text.Wrap
                }

                ColumnLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Kirigami.Units.largeSpacing

                    BigscreenUI.Button {
                        id: rescanButton
                        icon.name: "view-refresh"
                        text: qsTr("button.rescan")
                        enabled: !discBackend.scanning

                        Layout.fillWidth: true

                        onClicked: discBackend.rescan()

                        focus: true
                        KeyNavigation.down: exitButton
                    }

                    BigscreenUI.Button {
                        id: exitButton
                        icon.name: "application-exit-symbolic"
                        text: qsTr("button.exit")
                        enabled: !discBackend.running

                        Layout.fillWidth: true

                        onClicked: Qt.quit()

                        KeyNavigation.up: rescanButton
                    }
                }

                Connections {
                    target: discBackend
                    enabled: discBackend !== null

                    property var messageLookup: {
                        "no-drive": ["data-error", qsTr("no-drive.large"), qsTr("no-drive.small")],
                        "playback-error": ["data-error", qsTr("playback-error.large"), qsTr("playback-error.small")],
                        "no-disc": ["media-mount", qsTr("no-disc.large"), qsTr("no-disc.small")],
                        "no-playable": ["media-optical", qsTr("no-playable.large"), qsTr("no-playable.small")],
                        "scanning": ["media-optical", qsTr("scanning.large"), qsTr("scanning.small")],
                        "audio": ["media-optical-audio", qsTr("audio.large"), qsTr("player-starting")],
                        "audio-metasearch": ["media-optical-audio", qsTr("audio.large"), qsTr("search.small")],
                        "dvd": ["media-optical-dvd", qsTr("dvd.large"), qsTr("player-starting")],
                        "bluray": ["media-optical-blu-ray", qsTr("bluray.large"), qsTr("player-starting")]
                    }

                    function onStatusChanged(status) {
                        const entry = messageLookup[status];
                        if (!entry)
                            return;

                        icon.source = entry[0];
                        largeLabel.text = entry[1];
                        smallLabel.text = entry[2];
                    }

                    function onEject() {
                        root.show();
                        icon.source = "media-eject";
                        largeLabel.text = qsTr("eject.large");
                        smallLabel.text = qsTr("eject.small");
                    }
                }
            }
        }
    }
}
