pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.keyboard")

    signal keyboardChosen

    background: BigscreenUI.AmbientBackground {}

    readonly property string _query: searchField.text.trim().toLowerCase()

    readonly property var filteredModel: {
        let source = langBackend.keyboards;
        if (recommendedToggle.checked) {
            source = source.filter(entry => entry["is_recommended"]);
        }

        if (!source) {
            return [];
        }
        if (_query.length === 0) {
            return source;
        }

        return source.filter(entry => entry["name"].toLowerCase().includes(_query) || entry["global_name"].toLowerCase().includes(_query));
    }

    ColumnLayout {
        BigscreenUI.Label {
            text: qsTr("page.keyboard.description")
            Layout.bottomMargin: Kirigami.Units.mediumSpacing
        }

        BigscreenUI.TextField {
            id: searchField
            placeholderText: qsTr("placeholder.search")
            focus: true
            Layout.fillWidth: true
            KeyNavigation.down: recommendedToggle
            onAccepted: recommendedToggle
        }

        BigscreenUI.SwitchDelegate {
            id: recommendedToggle
            checked: true
            icon.name: "filter-symbolic"
            text: qsTr("page.keyboard.show_only_recommended")
            Layout.fillWidth: true
            KeyNavigation.up: searchField
            KeyNavigation.down: listRepeater.itemAt(0)
        }

        Repeater {
            id: listRepeater
            model: root.filteredModel

            delegate: BigscreenUI.ButtonDelegate {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                text: modelData.name

                KeyNavigation.up: index === 0 ? recommendedToggle : listRepeater.itemAt(index - 1)
                KeyNavigation.down: index < listRepeater.count - 1 ? listRepeater.itemAt(index + 1) : null

                onClicked: () => {
                    langBackend.selectKeyboard(modelData.id);
                    root.keyboardChosen();
                }
            }
        }
    }
}
