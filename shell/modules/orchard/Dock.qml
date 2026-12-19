// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Dock unten im Mac-Stil: angeheftete und laufende Programme, Vergrößerung unter der Maus.
// Klick startet das Programm oder holt sein Fenster nach vorn, Mittelklick öffnet ein
// neues Fenster, Rechtsklick zeigt das Menü.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.launcher.services
import qs.modules.nexus

Variants {
    model: Screens.screens

    StyledWindow {
        id: win

        required property ShellScreen modelData
        readonly property var drawers: ShellState.forScreen(modelData)
        readonly property int iconSize: OrchardConfig.dock.iconSize
        readonly property int slot: iconSize + 10
        readonly property bool hovered: hover.hovered || menu.open
        // Der Launcher kommt von unten; dann macht das Dock Platz.
        readonly property bool shown: !drawers?.launcher && (!OrchardConfig.dock.autoHide || hovered)

        readonly property var windowsByApp: {
            const map = {};
            for (const t of Hypr.toplevels.values) {
                const cls = t.lastIpcObject.class;
                if (!cls)
                    continue;
                const id = DesktopEntries.heuristicLookup(cls)?.id ?? cls;
                map[id] = [...(map[id] ?? []), t];
            }
            return map;
        }
        readonly property list<string> appIds: {
            const installed = DesktopEntries.applications.values.map(e => e.id);
            const pinned = OrchardConfig.dock.pinned.filter(id => installed.includes(id));
            const running = OrchardConfig.dock.showRunning ? Object.keys(windowsByApp).filter(id => !pinned.includes(id)).sort() : [];
            return [...pinned, ...running];
        }
        // "!" kennzeichnet eigene Einträge, die keine Programme sind.
        readonly property list<string> items: ["!launcher", ...appIds, "!wallpaper", "!settings"]

        function focusApp(windows: var): void {
            const active = windows.indexOf(Hypr.activeToplevel);
            const next = windows[(active + 1) % windows.length];
            Hypr.dispatch(`hl.dsp.focus({ window = "address:0x${next.address}" })`);
        }

        function launch(id: string): void {
            const entry = DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id);
            if (entry)
                Apps.launch(entry);
        }

        function menuEntries(id: string): var {
            const windows = windowsByApp[id] ?? [];
            const isPinned = OrchardConfig.dock.pinned.includes(id);
            const list = [
                {
                    icon: "open_in_new",
                    text: OrchardConfig.t("Neues Fenster", "New window"),
                    run: () => win.launch(id)
                }
            ];
            if (DesktopEntries.byId(id))
                list.push({
                    icon: isPinned ? "keep_off" : "keep",
                    text: isPinned ? OrchardConfig.t("Aus dem Dock entfernen", "Remove from dock") : OrchardConfig.t("Im Dock behalten", "Keep in dock"),
                    run: () => OrchardConfig.setPinned(id, !isPinned)
                });
            if (windows.length > 0)
                list.push({
                    separator: true
                }, {
                    icon: "close",
                    text: windows.length > 1 ? OrchardConfig.t("Alle Fenster schließen", "Close all windows") : OrchardConfig.t("Schließen", "Close"),
                    run: () => {
                        for (const w of windows)
                            Hypr.dispatch(`hl.dsp.window.close({ window = "address:0x${w.address}" })`);
                    }
                });
            return list;
        }

        screen: modelData
        name: "orchard-dock"
        WlrLayershell.exclusionMode: ExclusionMode.Ignore // Platz reserviert Exclusions.qml
        WlrLayershell.layer: WlrLayer.Top
        surfaceFormat.opaque: false
        implicitHeight: Math.round(iconSize * 1.6) + OrchardConfig.dockPadding * 2 + OrchardConfig.dockMargin + 36

        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        // Nur das Dock selbst nimmt Klicks an, der Rest geht an die Fenster darunter.
        mask: Region {
            item: touchArea
        }

        OrchardMenu {
            id: menu

            parentWindow: win
            above: true
        }

        // Elternteil von allem, damit die Maus auch über den Symbolen zählt. Wegen der
        // Maske oben meldet es sich nur über dem Dock.
        Item {
            anchors.fill: parent

            HoverHandler {
                id: hover
            }

            Item {
                id: touchArea

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: background.width
                height: win.shown ? background.height + OrchardConfig.dockMargin : OrchardConfig.dock.autoHide && !win.drawers?.launcher ? 4 : 0
            }

            StyledRect {
                id: background

                anchors.horizontalCenter: parent.horizontalCenter
                y: win.shown ? win.height - height - OrchardConfig.dockMargin : win.height + 4
                width: row.width + OrchardConfig.dockPadding * 2
                height: win.iconSize + OrchardConfig.dockPadding * 2
                radius: Math.min(Tokens.rounding.extraLarge, height / 2.6)
                color: Colours.tPalette.m3surfaceContainer
                border.width: 1
                border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.5)

                Behavior on y {
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }

                Row {
                    id: row

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: OrchardConfig.dockPadding

                    Repeater {
                        id: repeater

                        model: ScriptModel {
                            values: win.items
                        }

                        Item {
                            id: item

                            required property string modelData
                            required property int index

                            readonly property bool own: modelData.startsWith("!")
                            readonly property var windows: win.windowsByApp[modelData] ?? []
                            readonly property bool isActive: windows.includes(Hypr.activeToplevel)
                            // Abstand zur Maus in Plätzen, gerechnet auf der Anordnung ohne
                            // Vergrößerung. Mit der echten Lage würden die Symbole zittern.
                            readonly property real distance: Math.abs(hover.point.scenePosition.x - win.width / 2 - (index + 0.5 - repeater.count / 2) * win.slot) / win.slot
                            readonly property real target: OrchardConfig.dock.magnification && hover.hovered && distance < 2.5 ? 1 + 0.5 * Math.pow(Math.cos(distance / 2.5 * Math.PI / 2), 2) : 1
                            property real zoom: target

                            width: win.iconSize * zoom + 10
                            height: win.iconSize

                            Behavior on zoom {
                                NumberAnimation {
                                    duration: 90
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Item {
                                id: picture

                                property real hop: 0

                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: hop
                                width: win.iconSize * item.zoom
                                height: width

                                SequentialAnimation on hop {
                                    id: hopAnim

                                    running: false
                                    loops: 2

                                    NumberAnimation {
                                        to: 14
                                        duration: 180
                                        easing.type: Easing.OutQuad
                                    }
                                    NumberAnimation {
                                        to: 0
                                        duration: 180
                                        easing.type: Easing.InQuad
                                    }
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: !item.own

                                    sourceComponent: IconImage {
                                        asynchronous: true
                                        source: Quickshell.iconPath((DesktopEntries.byId(item.modelData) ?? DesktopEntries.heuristicLookup(item.modelData))?.icon ?? "", "application-x-executable")
                                    }
                                }

                                Loader {
                                    anchors.fill: parent
                                    anchors.margins: parent.width * 0.05 // App-Symbole haben auch einen Rand
                                    active: item.own

                                    sourceComponent: StyledRect {
                                        radius: width * 0.24
                                        color: Colours.palette.m3primaryContainer

                                        MaterialIcon {
                                            anchors.centerIn: parent
                                            text: ({
                                                    "!launcher": "apps",
                                                    "!wallpaper": "wallpaper",
                                                    "!settings": "settings"
                                                })[item.modelData] ?? ""
                                            color: Colours.palette.m3onPrimaryContainer
                                            fontStyle: Tokens.font.icon.large
                                        }
                                    }
                                }
                            }

                            // Punkt unter laufenden Programmen
                            StyledRect {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.bottom
                                anchors.topMargin: 1
                                visible: item.windows.length > 0
                                width: item.isActive ? 12 : 4
                                height: 4
                                radius: 2
                                color: item.isActive ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }

                            StyledRect {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: picture.top
                                anchors.bottomMargin: 6
                                visible: mouse.containsMouse && !menu.open
                                width: label.implicitWidth + Tokens.padding.medium * 2
                                height: 26
                                radius: Tokens.rounding.small
                                color: Colours.palette.m3surfaceContainerHighest

                                StyledText {
                                    id: label

                                    anchors.centerIn: parent
                                    text: ({
                                            "!launcher": OrchardConfig.t("Programme", "Apps"),
                                            "!wallpaper": OrchardConfig.t("Hintergrundbilder", "Wallpapers"),
                                            "!settings": OrchardConfig.t("Einstellungen", "Settings")
                                        })[item.modelData] ?? (DesktopEntries.byId(item.modelData) ?? DesktopEntries.heuristicLookup(item.modelData))?.name ?? item.modelData
                                }
                            }

                            MouseArea {
                                id: mouse

                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: event => {
                                    if (item.modelData === "!launcher") {
                                        win.drawers.launcher = true;
                                    } else if (item.modelData === "!wallpaper") {
                                        OrchardConfig.carouselOpen = true;
                                    } else if (item.modelData === "!settings") {
                                        WindowFactory.create();
                                    } else if (event.button === Qt.RightButton) {
                                        menu.entries = win.menuEntries(item.modelData);
                                        menu.show(mapToItem(null, 0, 0).x, background.y);
                                    } else if (event.button === Qt.LeftButton && item.windows.length > 0) {
                                        win.focusApp(item.windows);
                                    } else {
                                        hopAnim.restart();
                                        win.launch(item.modelData);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
