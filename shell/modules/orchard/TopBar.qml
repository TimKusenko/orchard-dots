// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Menüleiste oben im Mac-Stil: links Menü, Arbeitsflächen und aktives Programm, rechts
// Symbole, Kontrollzentrum und Uhr. Öffnet Caelestias eigene Schubladen.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import Caelestia.State
import qs.components
import qs.components.containers
import qs.services
import qs.utils
import qs.modules.nexus

Variants {
    model: Screens.screens

    StyledWindow {
        id: win

        required property ShellScreen modelData
        readonly property HyprlandMonitor monitor: Hypr.monitorFor(modelData)
        readonly property var drawers: ShellState.forScreen(modelData)
        readonly property string activeClass: Hypr.activeToplevel?.lastIpcObject.class ?? ""
        readonly property color textColour: Colours.palette.m3onSurface
        property bool serpantinumInstalled: false

        screen: modelData
        name: "orchard-topbar"
        WlrLayershell.exclusionMode: ExclusionMode.Ignore // Platz reserviert Exclusions.qml
        WlrLayershell.layer: WlrLayer.Top
        surfaceFormat.opaque: false
        implicitHeight: OrchardConfig.topBar.height

        anchors.top: true
        anchors.left: true
        anchors.right: true

        FileView {
            path: `${Quickshell.env("XDG_DATA_HOME") || `${Paths.home}/.local/share`}/orchard-serpantinum/.fertig`
            printErrors: false
            onLoaded: win.serpantinumInstalled = true
        }

        OrchardMenu {
            id: menu

            parentWindow: win
            entries: [
                {
                    icon: "settings",
                    text: OrchardConfig.t("Systemeinstellungen …", "System settings …"),
                    run: () => WindowFactory.create()
                },
                {
                    icon: "apps",
                    text: OrchardConfig.t("Alle Programme", "All apps"),
                    run: () => win.drawers.launcher = true
                },
                {
                    icon: "wallpaper",
                    text: OrchardConfig.t("Hintergrundbild wählen …", "Choose wallpaper …"),
                    run: () => OrchardConfig.carouselOpen = true
                },
                {
                    separator: true
                },
                {
                    icon: "swap_horiz",
                    text: win.serpantinumInstalled ? OrchardConfig.t("Zu Serpantinum wechseln", "Switch to Serpantinum") : OrchardConfig.t("Serpantinum einrichten …", "Set up Serpantinum …"),
                    run: () => {
                        const command = [`${Paths.home}/.local/bin/orchard-shell`, "serpantinum"];
                        // Das erste Einrichten fragt nach und zeigt den Fortschritt im Terminal.
                        Quickshell.execDetached(win.serpantinumInstalled ? command : [...GlobalConfig.general.apps.terminal, ...command]);
                    }
                },
                {
                    separator: true
                },
                {
                    icon: "lock",
                    text: OrchardConfig.t("Sperren", "Lock"),
                    run: () => SessionManager.lockRequested()
                },
                {
                    icon: "power_settings_new",
                    text: OrchardConfig.t("Abmelden, Neustart, Ausschalten …", "Log out, restart, shut down …"),
                    run: () => win.drawers.session = true
                }
            ]
        }

        StyledRect {
            anchors.fill: parent
            color: Colours.tPalette.m3surface
        }

        RowLayout {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.padding.small
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - right.width - Tokens.padding.large * 2)
            spacing: Tokens.spacing.extraSmall

            BarButton {
                active: menu.open
                onClicked: menu.toggle(0, win.height - 8)

                MaterialIcon {
                    text: "nutrition" // Apfel
                    fill: 1
                    color: win.textColour
                }
            }

            Row {
                visible: OrchardConfig.topBar.showWorkspaces
                Layout.leftMargin: Tokens.padding.extraSmall
                Layout.rightMargin: Tokens.padding.extraSmall
                spacing: 6

                Repeater {
                    model: ScriptModel {
                        values: Hypr.workspaces.values.filter(w => w.monitor === win.monitor && Number.isInteger(Number(w.address))).map(w => w.address).sort((a, b) => Number(a) - Number(b))
                    }

                    StyledRect {
                        id: dot

                        required property string modelData
                        readonly property bool current: win.monitor?.activeWorkspace?.address === modelData

                        anchors.verticalCenter: parent.verticalCenter
                        width: current ? 20 : 8
                        height: 8
                        radius: 4
                        color: current ? Colours.palette.m3primary : Qt.alpha(win.textColour, 0.35)

                        Behavior on width {
                            Anim {
                                type: Anim.FastSpatial
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hypr.focusWorkspace(dot.modelData)
                        }
                    }
                }
            }

            StyledText {
                Layout.leftMargin: Tokens.padding.extraSmall
                text: win.activeClass ? DesktopEntries.heuristicLookup(win.activeClass)?.name ?? win.activeClass : "Orchard"
                color: win.textColour
                font: Tokens.font.body.builders.small.weight(Font.Bold).build()
            }

            StyledText {
                Layout.leftMargin: Tokens.padding.extraSmall
                Layout.fillWidth: true
                visible: OrchardConfig.topBar.showTitle && text
                text: Hypr.activeToplevel?.title ?? ""
                color: Qt.alpha(win.textColour, 0.75)
                elide: Text.ElideRight
            }
        }

        Row {
            id: right

            anchors.right: parent.right
            anchors.rightMargin: Tokens.padding.small
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: ScriptModel {
                    values: OrchardConfig.topBar.showTray ? SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id)) : []
                }

                MouseArea {
                    id: tray

                    required property SystemTrayItem modelData

                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (modelData.hasMenu && (event.button === Qt.RightButton || modelData.onlyMenu))
                            modelData.display(win, mapToItem(null, 0, 0).x, win.height);
                        else if (event.button === Qt.LeftButton)
                            modelData.activate();
                    }

                    Image {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        sourceSize: Qt.size(32, 32)
                        asynchronous: true
                        source: Icons.getTrayIcon(tray.modelData.id, tray.modelData.icon)
                    }
                }
            }

            BarButton {
                anchors.verticalCenter: parent.verticalCenter
                active: win.drawers?.utilities ?? false
                onClicked: win.drawers.utilities = !win.drawers.utilities

                WheelHandler {
                    onWheel: event => event.angleDelta.y > 0 ? Audio.incrementVolume() : Audio.decrementVolume()
                }

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                    color: win.textColour
                }

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Bluetooth.defaultAdapter?.enabled ?? false
                    text: Bluetooth.devices.values.some(d => d.connected) ? "bluetooth_connected" : "bluetooth"
                    color: win.textColour
                }

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Nmcli.activeEthernet ? "cable" : Nmcli.active ? Icons.getNetworkIcon(Nmcli.active.strength ?? 0) : "wifi_off"
                    color: win.textColour
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: UPower.displayDevice.isLaptopBattery
                    spacing: 2

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: `${Math.round(UPower.displayDevice.percentage * 100)} %`
                        color: battery.color
                    }

                    MaterialIcon {
                        id: battery

                        anchors.verticalCenter: parent.verticalCenter
                        text: Icons.getBatteryIcon(UPower.displayDevice.percentage, !UPower.onBattery)
                        color: UPower.onBattery && UPower.displayDevice.percentage <= 0.2 ? Colours.palette.m3error : win.textColour
                    }
                }
            }

            BarButton {
                anchors.verticalCenter: parent.verticalCenter
                active: win.drawers?.sidebar ?? false
                onClicked: win.drawers.sidebar = !win.drawers.sidebar

                MaterialIcon {
                    text: "notifications"
                    color: win.textColour
                }
            }

            BarButton {
                anchors.verticalCenter: parent.verticalCenter
                active: win.drawers?.dashboard ?? false
                onClicked: win.drawers.dashboard = !win.drawers.dashboard

                StyledText {
                    text: {
                        const s = OrchardConfig.topBar.showSeconds ? ":ss" : "";
                        return Time.format(OrchardConfig.t("ddd d. MMM  ", "ddd d MMM  ") + (Units.twelveHourClock ? `h:mm${s} A` : `HH:mm${s}`));
                    }
                    color: win.textColour
                }
            }
        }
    }
}
