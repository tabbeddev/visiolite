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
            readonly property string icon: "preferences-system-bluetooth"
            readonly property bool preventRevisit: true
            onContinueSetup: root.nextPage()
        },
        LanguagePage {
            readonly property string icon: "preferences-desktop-locale"
            onLanguageChosen: root.nextPage()
        },
        WelcomePage {
            readonly property string icon: "preferences-desktop-emoticons"
            onContinueSetup: root.nextPage()
        },
        KeyboardPage {
            readonly property string icon: "preferences-desktop-keyboard"
            onKeyboardChosen: root.nextPage()
        },
        TimezonePage {
            readonly property string icon: "preferences-system-time"
            onTimezoneChosen: root.nextPage()
        },
        PasswordPage {
            readonly property string icon: "preferences-system-user-sudo"
            readonly property bool preventRevisit: true
            onPasswordChosen: root.nextPage()
        },
        FinishPage {
            readonly property string icon: "preferences-desktop-wallpaper"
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
        if (root.index === root.pages.length - 1) {
            quitAction.triggered.connect(Qt.quit);
        } else {
            quitAction.triggered.connect(prematureDialog.open);
        }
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
