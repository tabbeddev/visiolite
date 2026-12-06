pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

BigscreenUI.ScrollablePage {
    id: root
    title: qsTr("title.password")

    signal passwordChosen

    background: BigscreenUI.AmbientBackground {}

    BigscreenUI.Dialog {
        id: confirmDialog

        title: qsTr("title.password.confirm")

        property Item returnFocusItem: null

        onAboutToShow: returnFocusItem = root.Window.activeFocusItem
        onAboutToHide: returnFocusItem?.forceActiveFocus()

        openFocusItem: dialogPasswordField

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            BigscreenUI.Label {
                text: qsTr("page.password.confirm.description")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }

            BigscreenUI.TextField {
                id: dialogPasswordField
                placeholderText: qsTr("page.password.confirm.placeholder")
                echoMode: T.TextField.EchoMode.Password
                Layout.fillWidth: true
                KeyNavigation.down: dialogConfirmButton
                onAccepted: dialogConfirmButton.forceActiveFocus()
            }

            BigscreenUI.Label {
                id: dialogPasswordErrorLabel
                color: Kirigami.Theme.negativeTextColor
                visible: false
            }

            RowLayout {
                spacing: Kirigami.Units.mediumSpacing
                Layout.alignment: Qt.AlignRight

                BigscreenUI.Button {
                    id: dialogRejectButton
                    icon.name: "go-previous-symbolic"
                    text: qsTr("generic.back")
                    KeyNavigation.up: dialogPasswordField
                    KeyNavigation.right: dialogConfirmButton

                    onClicked: confirmDialog.reject()
                }

                BigscreenUI.Button {
                    id: dialogConfirmButton
                    icon.name: "dialog-ok-symbolic"
                    text: qsTr("page.password.confirm.button")
                    KeyNavigation.up: dialogPasswordField
                    KeyNavigation.left: dialogRejectButton

                    onClicked: root.validateConfirmationPassword()
                }
            }
        }
    }

    function runValidation() {
        const setPassword = passwordField.text;
        const enteredPassword = dialogPasswordField.text;

        if (!enteredPassword) {
            return qsTr("validation.error.empty");
        }
        if (enteredPassword !== setPassword) {
            return qsTr("validation.error.mismatch");
        }
    }

    function validateConfirmationPassword() {
        const error = runValidation();
        if (typeof error === "string") {
            dialogPasswordErrorLabel.visible = true;
            dialogPasswordErrorLabel.text = error;
        } else {
            socketBackend.callSocket({
                action: "set-password",
                password: passwordField.text
            });
            dialogPasswordErrorLabel.visible = false;
            confirmDialog.close();
            setPasswordButton.forceActiveFocus();
            root.passwordChosen();
        }
    }

    function runPasswordCheck() {
        const password = passwordField.text;
        const minLength = 4;

        if (!password) {
            return qsTr("validation.error.empty");
        }
        if (password.length < minLength) {
            return qsTr("validator.error.minlength.%n", "", minLength).arg(minLength);
        }
    }

    function checkPassword() {
        const error = runPasswordCheck();
        if (typeof error === "string") {
            passwordErrorLabel.visible = true;
            passwordErrorLabel.text = error;
        } else {
            passwordErrorLabel.visible = false;
            confirmDialog.open();
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        BigscreenUI.Label {
            text: qsTr("page.password.description")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }

        BigscreenUI.TextField {
            id: passwordField
            placeholderText: qsTr("page.password.placeholder")
            echoMode: T.TextField.EchoMode.Password
            focus: true
            Layout.fillWidth: true
            KeyNavigation.down: setPasswordButton
            onAccepted: setPasswordButton.forceActiveFocus()
        }

        BigscreenUI.Label {
            id: passwordErrorLabel
            color: Kirigami.Theme.negativeTextColor
            visible: false
        }

        BigscreenUI.Button {
            id: setPasswordButton
            text: qsTr("generic.continue")
            icon.name: "go-next-symbolic"
            Layout.alignment: Qt.AlignRight
            KeyNavigation.up: passwordField

            onClicked: root.checkPassword()
        }
    }
}
