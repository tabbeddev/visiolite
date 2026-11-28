pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ApplicationWindow {
    id: root

    visible: true
    title: "Visiolite Welcome"

    property int index: 0
    readonly property list<Item> pages: [
        PairingPage {
            readonly property string icon: "network-bluetooth-symbolic"
            readonly property bool preventRevisit: true
            onContinueSetup: root.nextPage()
        },
        LanguagePage {
            readonly property string icon: "globe-symbolic"
            onLanguageChosen: root.nextPage()
        },
        WelcomePage {
            readonly property string icon: "go-home-symbolic"
            onContinueSetup: root.nextPage()
        },
        KeyboardPage {
            readonly property string icon: "input-keyboard-symbolic"
        }
    ]

    Component {
        id: sidebarActionComponent

        Kirigami.Action {}
    }

    Component.onCompleted: {
        setSidebarActions();
    }

    function setSidebarActions() {
        const result = [];
        for (let i = 0; i < root.pages.length; i++) {
            const page = root.pages[i];
            if (!page)
                continue;

            const preventsRevisit = page.preventRevisit || false;

            const action = sidebarActionComponent.createObject(root, {
                text: page.title
            });

            action.icon.name = page.icon;

            if (preventsRevisit) {
                action.enabled = i === root.index;
            } else {
                action.enabled = i <= root.index;
                action.triggered.connect(() => {
                    root.index = i;
                    root.showPage(page);
                    root.sidebar.currentIndex = i;
                });
            }

            result.push(action);
        }

        const separator = sidebarActionComponent.createObject(root, {
            separator: true
        });
        result.push(separator);

        const quitAction = sidebarActionComponent.createObject(root, {
            text: qsTr("main.quit.premature")
        });
        quitAction.icon.name = "application-exit-symbolic";
        quitAction.triggered.connect(prematureDialog.open);
        result.push(quitAction);

        sidebar.actions = result;
    }

    sidebar: BigscreenUI.Sidebar {
        id: sidebar
        mode: BigscreenUI.Sidebar.Expanded
    }

    BigscreenUI.Dialog {
        id: prematureDialog
        title: qsTr("main.quit.premature.title")
        standardButtons: T.Dialog.Yes | T.Dialog.No

        onAccepted: Qt.quit()

        contentItem: ColumnLayout {
            BigscreenUI.Label {
                Layout.fillWidth: true
                text: qsTr("main.quit.premature.text")
                wrapMode: Text.Wrap
            }
        }
    }

    function nextPage() {
        index++;
        root.sidebar.currentIndex = index;
        setSidebarActions();
        root.showPage(pages[index]);
    }

    initialPage: pages[0]

    Component {
        id: pushedPage

        BigscreenUI.ScrollablePage {
            title: "A pushed page"
        }
    }
}
