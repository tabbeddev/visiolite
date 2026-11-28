pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.keyboard")

    signal keyboardChosen

    background: BigscreenUI.AmbientBackground {}

    ColumnLayout {
        SearchableList {
            Layout.fillWidth: true
        }
    }
}
