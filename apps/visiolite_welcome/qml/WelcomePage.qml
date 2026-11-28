pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.welcome")

    signal continueSetup

    background: BigscreenUI.AmbientBackground {}

    ColumnLayout {
        spacing: 16

        BigscreenUI.Label {
            text: qsTr("page.welcome.introduction")
            Layout.bottomMargin: 16
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        BigscreenUI.Label {
            text: qsTr("page.welcome.guide")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        BigscreenUI.Button {
            text: qsTr("page.welcome.continue")
            icon.name: "go-next-symbolic"
            focus: true
            onClicked: root.continueSetup()
            Layout.alignment: Qt.AlignRight
        }
    }
}
