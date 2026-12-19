// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Aufklappmenü für Menüleiste und Dock. Schließt bei einem Klick daneben.
// entries: [{ icon, text, run }] oder { separator: true }
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Caelestia.Config
import qs.components
import qs.services

PopupWindow {
    id: root

    required property var parentWindow
    property var entries: []
    property bool above
    property bool open
    property real closedAt

    function show(x: real, y: real): void {
        anchor.rect.x = x;
        anchor.rect.y = y;
        open = true;
    }

    // Für Knöpfe: Der Klick, der das Menü schließt, soll es nicht gleich wieder öffnen.
    function toggle(x: real, y: real): void {
        if (Date.now() - closedAt > 250)
            show(x, y);
    }

    visible: open || panel.opacity > 0
    color: "transparent"
    implicitWidth: panel.width + 24
    implicitHeight: panel.height + 24

    contentItem.Config.screen: parentWindow.screen.name
    contentItem.Tokens.screen: parentWindow.screen.name

    anchor.window: parentWindow
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: (above ? Edges.Top : Edges.Bottom) | Edges.Right
    anchor.adjustment: PopupAdjustment.Slide

    HyprlandFocusGrab {
        active: root.open
        windows: [root]
        onCleared: {
            root.open = false;
            root.closedAt = Date.now();
        }
    }

    StyledRect {
        id: panel

        anchors.centerIn: parent
        width: 240
        height: column.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.medium
        color: Colours.palette.m3surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.6)

        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.96
        transformOrigin: root.above ? Item.Bottom : Item.Top

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        Column {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.padding.small

            Repeater {
                model: root.entries

                StyledRect {
                    id: entry

                    required property var modelData

                    width: column.width
                    height: modelData.separator ? 9 : 34
                    radius: Tokens.rounding.small

                    StyledRect {
                        visible: entry.modelData.separator ?? false
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Colours.palette.m3outlineVariant
                    }

                    StateLayer {
                        visible: !entry.modelData.separator
                        onClicked: {
                            root.open = false;
                            entry.modelData.run();
                        }
                    }

                    Row {
                        visible: !entry.modelData.separator
                        anchors.left: parent.left
                        anchors.leftMargin: Tokens.padding.small
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Tokens.spacing.small

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.icon ?? ""
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: entry.width - 48
                            text: entry.modelData.text ?? ""
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
