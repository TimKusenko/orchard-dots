// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Bilder-Karussell nach dem Vorbild der Galerie von Serpantinum (© 2026 Illia
// Miroshnichenko, AGPL-3.0): großes Bild in der Mitte, gekippte Karten daneben.
// Pfeiltasten oder Mausrad blättern, Tippen sucht, Eingabe übernimmt, Esc schließt.
// Die Vorschauen kommen aus Caelestias Zwischenspeicher, nicht aus den großen Dateien.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Components
import Caelestia.Config
import Caelestia.Multimedia
import qs.components
import qs.components.containers
import qs.services

StyledWindow {
    id: win

    property string search: ""
    readonly property var pictures: {
        const s = search.toLowerCase();
        return Wallpapers.list.filter(w => !s || w.relativePath.toLowerCase().includes(s));
    }

    function close(): void {
        OrchardConfig.carouselOpen = false;
    }

    function accept(entry: var): void {
        if (entry)
            Wallpapers.setWallpaper(entry.path);
        close();
    }

    function step(by: int): void {
        view.currentIndex = Math.max(0, Math.min(view.count - 1, view.currentIndex + by));
    }

    screen: Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0]
    name: "orchard-carousel"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    surfaceFormat.opaque: false

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    Item {
        id: content

        anchors.fill: parent
        focus: true
        opacity: 0
        Component.onCompleted: {
            opacity = 1;
            forceActiveFocus();
            view.currentIndex = Math.max(0, win.pictures.findIndex(w => w.path === Wallpapers.actualCurrent));
        }

        // Das erste Anspringen des aktuellen Bildes soll nicht durch alle Bilder fahren.
        Timer {
            interval: 200
            running: true
            onTriggered: view.animated = true
        }

        Keys.onPressed: event => {
            event.accepted = true;
            if (event.key === Qt.Key_Escape)
                win.search ? win.search = "" : win.close();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                win.accept(win.pictures[view.currentIndex]);
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                win.step(-1);
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                win.step(1);
            else if (event.key === Qt.Key_PageUp)
                win.step(-5);
            else if (event.key === Qt.Key_PageDown)
                win.step(5);
            else if (event.key === Qt.Key_Home)
                view.currentIndex = 0;
            else if (event.key === Qt.Key_End)
                view.currentIndex = view.count - 1;
            else if (event.key === Qt.Key_Backspace)
                win.search = win.search.slice(0, -1);
            else if (event.text && event.text >= " ")
                win.search += event.text;
            else
                event.accepted = false;
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Colours.palette.m3scrim, 0.62)
        }

        MouseArea {
            property int wheel: 0

            anchors.fill: parent
            onClicked: win.close()
            onWheel: event => {
                wheel += event.angleDelta.y || event.angleDelta.x;
                if (Math.abs(wheel) >= 120) {
                    win.step(wheel > 0 ? -1 : 1);
                    wheel = 0;
                }
            }
        }

        ListView {
            id: view

            property bool animated: false
            readonly property real cardWidth: Math.round(Math.min(win.width * 0.46, win.height * 0.56 * 16 / 9))
            readonly property real cardHeight: Math.round(cardWidth * 9 / 16)
            readonly property real cardSlot: Math.round(cardWidth * 0.5)

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: cardHeight * 1.2
            orientation: ListView.Horizontal
            interactive: false
            model: win.pictures
            cacheBuffer: cardSlot
            highlightFollowsCurrentItem: true
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - cardSlot) / 2
            preferredHighlightEnd: (width + cardSlot) / 2
            highlightMoveDuration: animated ? 450 : 0
            highlightMoveVelocity: -1

            delegate: Item {
                id: card

                required property var modelData
                required property int index
                // -1 … 1: Lage zur Mitte; ändert sich stetig mit dem Blättern
                readonly property real offset: Math.max(-1, Math.min(1, (x - view.contentX + width / 2 - view.width / 2) / Math.max(1, view.cardSlot)))
                readonly property real nearness: 1 - Math.abs(offset)

                width: view.cardSlot
                height: view.height
                z: nearness

                Item {
                    anchors.centerIn: parent
                    width: view.cardWidth
                    height: view.cardHeight
                    scale: 0.62 + 0.38 * card.nearness
                    transform: Rotation {
                        origin.x: view.cardWidth / 2
                        origin.y: view.cardHeight / 2
                        axis {
                            x: 0
                            y: 1
                            z: 0
                        }
                        angle: -15 * card.offset
                    }

                    ClipRect {
                        anchors.fill: parent
                        radius: Tokens.rounding.extraLarge
                        color: Colours.palette.m3surfaceContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "image"
                            color: Colours.palette.m3outline
                            fontStyle: Tokens.font.icon.extraLarge
                        }

                        Visual {
                            anchors.fill: parent
                            source: card.modelData.path
                            playing: false
                        }

                        // Seitliche Karten abdunkeln statt durchsichtig machen
                        Rectangle {
                            anchors.fill: parent
                            color: Qt.alpha("black", 0.45 * (1 - card.nearness))
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.index === view.currentIndex ? win.accept(card.modelData) : view.currentIndex = card.index
                    }
                }
            }
        }

        StyledText {
            anchors.centerIn: parent
            visible: view.count === 0
            text: win.search ? OrchardConfig.t("Kein Bild gefunden", "No picture found") : OrchardConfig.t("Noch keine Bilder da. Laden mit: orchard-wallpapers", "No pictures yet. Get them with: orchard-wallpapers")
            color: "white"
            font: Tokens.font.title.medium
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: view.bottom
            anchors.topMargin: Tokens.spacing.large
            spacing: Tokens.spacing.small

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.search ? OrchardConfig.t(`Suche: ${win.search}`, `Search: ${win.search}`) : win.pictures[view.currentIndex]?.name ?? ""
                color: "white"
                font: Tokens.font.title.medium
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (view.count > 0 ? `${view.currentIndex + 1} / ${view.count}   ·   ` : "") + OrchardConfig.t("← → blättern · Tippen sucht · Eingabe übernimmt · Esc schließt", "← → browse · type to search · Enter applies · Esc closes")
                color: Qt.alpha("white", 0.75)
            }
        }
    }
}
