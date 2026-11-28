pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

ColumnLayout {
    id: root

    property var sourceModel: []
    property string textRole: "name"
    property string placeholderText: qsTr("placeholder.search")

    property var recommendsFilter: v => v
    property bool showRecommendedToggle: false

    property Item topNavigationTarget: null
    property Item bottomNavigationTarget: null

    signal itemActivated(var itemData, int index)

    readonly property string _query: searchField.text.trim().toLowerCase()

    readonly property var filteredModel: {
        console.log(root._query);
        if (!sourceModel)
            return [];

        if (_query.length === 0)
            if (toggleRecommended.checked) {
                return sourceModel.filter(entry => root.recommendsFilter((entry && entry[root.textRole] ? String(entry[root.textRole]) : "").toLowerCase()));
            } else {
                return sourceModel;
            }

        return sourceModel.filter(entry => {
            const raw = (entry && entry[root.textRole] ? String(entry[root.textRole]) : "").toLowerCase();
            if (toggleRecommended.checked && !root.recommendsFilter(raw))
                return false;
            return raw.includes(root._query);
        });
    }

    function focusSearch() {
        searchField.forceActiveFocus();
    }

    BigscreenUI.TextField {
        id: searchField
        Layout.fillWidth: true
        placeholderText: root.placeholderText
        focus: true

        KeyNavigation.up: root.topNavigationTarget
        KeyNavigation.down: toggleRecommended
    }

    BigscreenUI.SwitchDelegate {
        id: toggleRecommended
        visible: root.showRecommendedToggle
        text: qsTr("placeholder.show_recommended")
        KeyNavigation.up: searchField
        KeyNavigation.down: listRepeater.count > 0 ? listRepeater.itemAt(0) : root.bottomNavigationTarget

        icon.name: "filter-symbolic"
    }

    Repeater {
        id: listRepeater
        model: root.filteredModel

        delegate: BigscreenUI.ButtonDelegate {
            required property var modelData
            required property int index

            Layout.fillWidth: true
            text: modelData[root.textRole]

            KeyNavigation.up: index === 0 ? toggleRecommended : listRepeater.itemAt(index - 1)
            KeyNavigation.down: index < listRepeater.count - 1 ? listRepeater.itemAt(index + 1) : root.bottomNavigationTarget

            onClicked: root.itemActivated(modelData, index)
        }
    }
}
