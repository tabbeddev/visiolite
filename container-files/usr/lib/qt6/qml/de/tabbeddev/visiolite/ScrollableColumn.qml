// SPDX-License-Identifier: LGPL-2.0-or-later
// Some logic derived from org.kde.biscreen.ui - ScrollablePage
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window

import org.kde.kirigami as Kirigami
import org.kde.bigscreen.ui as BigscreenUI

Flickable {
    id: root

    /*!
       \brief Child items placed inside the scrollable ColumnLayout.
     */
    default property alias content: column.data

    /*!
       \brief Direct access to the underlying ColumnLayout (e.g., for spacing or layout properties).
     */
    readonly property alias layout: column

    width: parent ? parent.width : 0
    height: parent ? parent.height : 0

    contentWidth: width
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // HACK: delay as toggling the layer deletes its effect at once (see EdgeFadeEffect)
    Binding on layer.enabled {
        value: root.contentHeight > root.height - root.topMargin - root.bottomMargin
        delayed: true
    }
    layer.effect: BigscreenUI.EdgeFadeEffect {
        topFadeLength: Math.min(root.contentY, 32)
        bottomFadeLength: Math.min(Math.round(root.contentHeight - root.height - root.contentY), 32)
    }

    /*!
       \brief Scrolls so that \a item is visible within the viewport.
     */
    function ensureVisible(item: Item): void {
        if (!item) {
            return;
        }

        const position = item.mapToItem(column, 0, 0);
        const top = root.contentY;
        const bottom = root.contentY + root.height;
        let target = root.contentY;

        if (position.y < top) {
            target = position.y;
        } else if (position.y + item.height > bottom) {
            target = position.y + item.height - root.height;
        }

        scrollTo(target);
    }

    /*!
       \brief Scrolls smoothly back to the top of the column.
     */
    function scrollToTop(): void {
        scrollTo(0);
    }

    /*!
       \brief Scrolls smoothly to the given \a contentY position.
     */
    function scrollTo(contentY: real): void {
        const minimum = 0;
        const maximum = Math.max(minimum, root.contentHeight - root.height);
        scrollAnimation.to = Math.max(minimum, Math.min(maximum, contentY));
        scrollAnimation.restart();
    }

    ColumnLayout {
        id: column
        width: root.width
    }

    NumberAnimation {
        id: scrollAnimation
        target: root
        property: "contentY"
        duration: Kirigami.Units.veryLongDuration
        easing.type: Easing.OutCubic
    }

    Keys.onUpPressed: event => {
        scrollToTop();
        event.accepted = false;
    }

    Keys.onDownPressed: event => {
        scrollTo(root.contentHeight);
        event.accepted = false;
    }

    Connections {
        target: root.Window.window

        function onActiveFocusItemChanged() {
            const item = root.Window.activeFocusItem;
            for (let parent = item; parent; parent = parent.parent) {
                if (parent === column) {
                    root.ensureVisible(item);
                    return;
                }
            }
        }
    }
}
