pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.finish")

    property var guideInfo: [
        // Info about Discover
        {
            title: qsTr("guide.discover.title"),
            text: qsTr("guide.discover.text"),
            icon: "plasmadiscover"
        },
        // Info about Visiolite Discplayer
        {
            title: qsTr("guide.disc.title"),
            text: qsTr("guide.disc.text"),
            icon: "media-optical"
        },
        // Info about KDE Connect
        {
            title: qsTr("guide.kdeconnect.title"),
            text: qsTr("guide.kdeconnect.text"),
            icon: "kdeconnect"
        },
        // Info about System Updates
        {
            title: qsTr("guide.update.title"),
            text: qsTr("guide.update.text"),
            icon: "update-low"
        }
    ]

    background: BigscreenUI.AmbientBackground {}
    KeyNavigation.down: button

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        BigscreenUI.Label {
            text: qsTr("page.finish.description")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }

        BigscreenUI.Label {
            type: BigscreenUI.Label.Section
            text: qsTr("page.finish.section")
            Layout.topMargin: Kirigami.Units.largeSpacing * 4
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }

        GridLayout {
            rowSpacing: Kirigami.Units.largeSpacing * 4
            columnSpacing: Kirigami.Units.largeSpacing * 4
            columns: 2
            Layout.fillWidth: true

            Repeater {
                model: root.guideInfo

                delegate: Kirigami.Icon {
                    required property var modelData
                    required property int index

                    source: modelData.icon
                    Layout.preferredWidth: Math.round(root.height * 0.15)
                    Layout.preferredHeight: Math.round(root.height * 0.15)
                    Layout.column: 0
                    Layout.row: index
                }
            }

            Repeater {
                model: root.guideInfo

                delegate: ColumnLayout {
                    id: lay
                    required property var modelData
                    required property int index

                    Layout.column: 1
                    Layout.row: index
                    Layout.fillWidth: true

                    BigscreenUI.Label {
                        type: BigscreenUI.Label.Title
                        text: lay.modelData.title
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }

                    BigscreenUI.Label {
                        text: lay.modelData.text
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                }
            }
        }

        BigscreenUI.Button {
            id: button
            text: qsTr("page.finish.button")
            icon.name: "system-reboot-symbolic"
            onClicked: () => {
                socketBackend.callSocket({
                    action: "finish"
                });
                Qt.quit();
            }
            Layout.alignment: Qt.AlignRight
        }
    }
}
