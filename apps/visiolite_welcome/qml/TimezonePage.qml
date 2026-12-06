pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI
import de.tabbeddev.visiolite as Visiolite

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.timezone")

    signal timezoneChosen

    background: BigscreenUI.AmbientBackground {}

    BigscreenUI.Dialog {
        id: expressDialog

        property var recommendedTimezoneRegion: null
        property var recommendedTimezone: null

        title: qsTr("page.timezone.express.title")
        standardButtons: T.Dialog.Yes | T.Dialog.No

        onRejected: recommendedToggle.forceActiveFocus()

        onAccepted: () => {
            langBackend.selectTimezone(recommendedTimezoneRegion + "/" + recommendedTimezone.substring(5));
            recommendedToggle.forceActiveFocus(); // Small workarround to restore focus for the next page
            root.timezoneChosen();
        }

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing * 4

            BigscreenUI.Label {
                Layout.fillWidth: true
                text: qsTr("page.timezone.express.heading")
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.mediumSpacing

                BigscreenUI.Label {
                    text: expressDialog.recommendedTimezone
                    type: BigscreenUI.Label.Heading
                    font.weight: Font.Bold
                }

                BigscreenUI.Label {
                    text: "(" + expressDialog.recommendedTimezoneRegion + ")"
                    type: BigscreenUI.Label.Small
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            BigscreenUI.Label {
                Layout.fillWidth: true
                text: qsTr("page.timezone.express.footer")
            }
        }
    }

    Connections {
        target: langBackend
        enabled: langBackend !== null

        function onTimezonesChanged() {
            // Determine if there's only one recommended option and if yes, ask the user
            const entries = Object.entries(langBackend.timezones);
            const entriesWithRecommended = entries.filter(entry => entry[1].some(v => v.is_recommended));
            if (entriesWithRecommended.length > 1)
                return;
            const zonesWithRecommended = entriesWithRecommended[0][1].filter(v => v.is_recommended);
            if (zonesWithRecommended.length > 1)
                return;

            expressDialog.open();
            expressDialog.recommendedTimezone = zonesWithRecommended[0].name;
            expressDialog.recommendedTimezoneRegion = entriesWithRecommended[0][0];
        }
    }

    BigscreenUI.ContextDrawer {
        id: contextDrawer

        property var selectedRegion: null

        header: BigscreenUI.ContextDrawerHeader {
            title: contextDrawer.selectedRegion
            iconSource: "globe"
        }

        openFocusItem: drawerCloseButton

        content: Visiolite.ScrollableColumn {
            BigscreenUI.ButtonDelegate {
                id: drawerCloseButton
                text: qsTr("generic.back")
                Layout.fillWidth: true
                icon.name: "go-previous-symbolic"

                onClicked: contextDrawer.close()

                KeyNavigation.down: drawerRepeater.itemAt(0)
            }

            Repeater {
                id: drawerRepeater
                model: langBackend.timezones[contextDrawer.selectedRegion]?.filter(e => recommendedToggle.checked ? e.is_recommended : true)

                delegate: BigscreenUI.ButtonDelegate {
                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    text: modelData.name

                    onClicked: () => {
                        contextDrawer.close();
                        langBackend.selectTimezone(contextDrawer.selectedRegion + "/" + modelData.name.substring(5));
                        recommendedToggle.forceActiveFocus(); // Small workarround to restore focus for the next page
                        root.timezoneChosen();
                    }

                    KeyNavigation.up: index === 0 ? drawerCloseButton : drawerRepeater.itemAt(index - 1)
                    KeyNavigation.down: index < drawerRepeater.count - 1 ? drawerRepeater.itemAt(index + 1) : null
                }
            }
        }
    }

    ColumnLayout {
        BigscreenUI.Label {
            text: qsTr("page.timezone.description")
            Layout.bottomMargin: Kirigami.Units.mediumSpacing
        }

        BigscreenUI.SwitchDelegate {
            id: recommendedToggle
            checked: true
            focus: true
            icon.name: "filter-symbolic"
            text: qsTr("page.timezone.show_only_recommended")
            Layout.fillWidth: true
            KeyNavigation.down: listRepeater.itemAt(0)
        }

        Repeater {
            id: listRepeater
            model: Object.entries(langBackend.timezones)

            delegate: BigscreenUI.ButtonDelegate {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                text: modelData[0]

                enabled: recommendedToggle.checked ? modelData[1].some(v => v.is_recommended) : true

                onClicked: () => {
                    contextDrawer.selectedRegion = modelData[0];
                    contextDrawer.open();
                }

                KeyNavigation.up: index === 0 ? recommendedToggle : listRepeater.itemAt(index - 1)
                KeyNavigation.down: index < listRepeater.count - 1 ? listRepeater.itemAt(index + 1) : null

                trailing: Kirigami.Icon {
                    source: "go-next-symbolic"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                }
            }
        }
    }
}
