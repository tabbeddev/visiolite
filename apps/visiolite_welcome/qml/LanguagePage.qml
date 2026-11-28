pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

// import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: "Language"

    signal languageChosen

    BigscreenUI.Dialog {
        id: notSupportedDialog

        title: "Language not fully supported"
        standardButtons: T.Dialog.Yes | T.Dialog.No

        onAccepted: () => {
            langBackend.selectLanguage(itemData.locale);
            root.languageChosen();
        }

        property var itemData: null

        contentItem: ColumnLayout {
            BigscreenUI.Label {
                Layout.fillWidth: true
                text: "Your selected language is not supported by Visiolite Applications. Do you still want to continue?"
                wrapMode: Text.Wrap
            }
        }
    }

    ColumnLayout {
        SearchableList {
            Layout.fillWidth: true
            sourceModel: langBackend.languages ?? []
            textRole: "name"
            recommendsFilter: v => v.startsWith("d")

            onItemActivated: (itemData, index) => {
                if (itemData.app_supported) {
                    langBackend.selectLanguage(itemData.locale);
                    root.languageChosen();
                } else {
                    notSupportedDialog.itemData = itemData;
                    notSupportedDialog.open();
                }
            }
        }
    }
}
