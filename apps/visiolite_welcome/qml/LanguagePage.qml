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
            langBackend.selectLanguage(itemData.locale, itemData.alpha_3, itemData.country_alpha_2);
            root.languageChosen();
        }

        property var itemData: null

        contentItem: ColumnLayout {
            BigscreenUI.Label {
                Layout.fillWidth: true
                text: "Your selected language is not supported by some applications. Do you still want to continue?\n\nYou can help translating Visiolite on Github: github.com/tabbeddev/visiolite"
                wrapMode: Text.Wrap
            }
        }
    }

    readonly property string _query: searchField.text.trim().toLowerCase()

    readonly property var filteredModel: {
        const source = langBackend.languages;
        if (!source) {
            return [];
        }
        if (_query.length === 0) {
            return source;
        }

        return source.filter(entry => entry["name"].toLowerCase().includes(_query) || entry["global_name"].toLowerCase().includes(_query));
    }

    ColumnLayout {
        BigscreenUI.TextField {
            id: searchField
            placeholderText: qsTr("placeholder.search")
            focus: true
            Layout.fillWidth: true
            KeyNavigation.down: listRepeater.itemAt(0)
            onAccepted: listRepeater.itemAt(0).forceActiveFocus()
        }

        Repeater {
            id: listRepeater
            model: root.filteredModel

            delegate: BigscreenUI.ButtonDelegate {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                text: modelData.name

                KeyNavigation.up: index === 0 ? searchField : listRepeater.itemAt(index - 1)
                KeyNavigation.down: index < listRepeater.count - 1 ? listRepeater.itemAt(index + 1) : null

                onClicked: () => {
                    if (modelData.supported) {
                        langBackend.selectLanguage(modelData.locale, modelData.alpha_3, modelData.country_alpha_2);
                        root.languageChosen();
                    } else {
                        notSupportedDialog.itemData = modelData;
                        notSupportedDialog.open();
                    }
                }
            }
        }
    }
}
