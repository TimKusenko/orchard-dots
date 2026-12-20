import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.dienste
import qs.bausteine

PanelWindow {
    id: fenster

    required property var modelData
    readonly property var monitor: Hyprland.monitorFor(modelData)
    readonly property real breiteLinks: links.implicitWidth
    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Math.max(24, Math.min(60, Einstellungen.wert("leiste.hoehe", 34)))
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "orchard-leiste"
    color: "transparent"

    Flaeche {
        anchors.fill: parent
        radius: 0
        schirmB: fenster.width
        schirmH: fenster.modelData.height
    }

    SystemClock {
        id: uhr
        precision: Einstellungen.wert("leiste.sekunden", false) ? SystemClock.Seconds : SystemClock.Minutes
    }

    RowLayout {
        id: links
        anchors {
            left: parent.left
            leftMargin: 8
            top: parent.top
            bottom: parent.bottom
        }
        spacing: 8

        Knopf {
            Layout.preferredHeight: fenster.height - 8
            flach: true
            symbol: "potted_plant"
            aktiv: Flaechen.offen === "ausschalten"
            Accessible.name: Sprache.t("Systemmenü", "System menu")
            onGedrueckt: Flaechen.umschalten("ausschalten")
        }

        // Arbeitsflächen: Punkte, die aktive ist ein Strich. Mausrad wechselt.
        Item {
            Layout.preferredWidth: punkte.implicitWidth
            Layout.fillHeight: true
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real rest: 0
                onWheel: e => {
                    rest += e.angleDelta.y;
                    if (Math.abs(rest) < 120)
                        return;
                    const n = fenster.aktiveNr + (rest > 0 ? -1 : 1);
                    rest = 0;
                    if (n >= 1)
                        fenster.gehe(n);
                }
            }
            Row {
                id: punkte
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Repeater {
                    model: fenster.anzahl
                    Item {
                        id: punkt
                        required property int index
                        readonly property int nr: index + 1
                        readonly property bool aktiv: fenster.aktiveNr === nr
                        readonly property bool belegt: Hyprland.workspaces.values.some(w => w.id === nr)
                        width: strich.width + 8
                        height: 24
                        Accessible.role: Accessible.Button
                        Accessible.name: Sprache.t("Arbeitsfläche ", "Workspace ") + nr
                        Rectangle {
                            id: strich
                            anchors.centerIn: parent
                            width: punkt.aktiv ? 22 : 8
                            height: 8
                            radius: 4
                            color: punkt.aktiv ? Optik.akzent : Optik.text
                            opacity: punkt.aktiv ? 1 : flaecheMaus.containsMouse ? 0.8 : punkt.belegt ? 0.55 : 0.22
                            Behavior on width {
                                NumberAnimation {
                                    duration: Bewegung.oeffnen
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Bewegung.federnd
                                }
                            }
                        }
                        MouseArea {
                            id: flaecheMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: fenster.gehe(punkt.nr)
                        }
                    }
                }
            }
        }

        Schrift {
            visible: Einstellungen.wert("leiste.titel", true) && text !== ""
            Layout.maximumWidth: Math.max(60, fenster.width / 2 - mitte.width / 2 - 260)
            font.weight: Font.DemiBold
            text: {
                const t = ToplevelManager.activeToplevel;
                return t?.activated ? (Programme.eintrag(t.appId)?.name || t.title || "") : "";
            }
        }
    }

    readonly property int aktiveNr: monitor?.activeWorkspace?.id ?? 1
    readonly property int anzahl: {
        const hoechste = Hyprland.workspaces.values.reduce((m, w) => Math.max(m, w.id), 0);
        return Math.max(1, Math.min(10, Math.max(hoechste, Einstellungen.wert("leiste.arbeitsflaechen", 5))));
    }
    function gehe(n) {
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + n + " })" : "workspace " + n);
    }

    Knopf {
        id: mitte
        anchors.centerIn: parent
        height: fenster.height - 8
        flach: true
        text: {
            const s = Einstellungen.wert("leiste.sekunden", false) ? "HH:mm:ss" : "HH:mm";
            const z = uhr.date.toLocaleString(Sprache.gebiet, s);
            return Einstellungen.wert("leiste.datum", true) ? uhr.date.toLocaleString(Sprache.gebiet, "ddd d. MMM") + "   " + z : z;
        }
        onGedrueckt: Flaechen.umschalten(Einstellungen.wert("uebersicht.an", true) ? "uebersicht" : "schnellzugriff")
    }

    RowLayout {
        anchors {
            right: parent.right
            rightMargin: 8
            top: parent.top
            bottom: parent.bottom
        }
        spacing: 4

        Repeater {
            model: Einstellungen.wert("leiste.tray", true) ? SystemTray.items : null
            Item {
                id: gast
                required property var modelData
                Layout.preferredWidth: 26
                Layout.fillHeight: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title || modelData.id
                Image {
                    anchors.centerIn: parent
                    width: 17
                    height: 17
                    sourceSize: Qt.size(34, 34)
                    source: gast.modelData.icon
                    asynchronous: true
                }
                QsMenuAnchor {
                    id: menue
                    menu: gast.modelData.menu
                    anchor.item: gast
                    anchor.edges: Edges.Bottom | Edges.Left
                    anchor.gravity: Edges.Bottom | Edges.Right
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: e => {
                        const m = gast.modelData;
                        if (e.button === Qt.MiddleButton)
                            m.secondaryActivate();
                        else if ((e.button === Qt.RightButton || m.onlyMenu) && m.hasMenu)
                            menue.open();
                        else
                            m.activate();
                    }
                    onWheel: e => gast.modelData.scroll(e.angleDelta.y, false)
                }
            }
        }

        Schrift {
            Layout.rightMargin: 4
            visible: Wecker.laeuft
            text: Math.floor(Wecker.rest / 60) + ":" + String(Wecker.rest % 60).padStart(2, "0")
            color: Optik.akzent
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }
        Knopf {
            Layout.preferredHeight: fenster.height - 8
            visible: Geraete.fern !== null
            farbe: (Geraete.fern?.verbunden ?? 0) > 0 ? Optik.warnung : "transparent"
            flach: true
            symbol: "screen_share"
            Accessible.name: Sprache.t("Fernzugriff ist an", "Remote access is on")
            onGedrueckt: Quickshell.execDetached(["orchard-app", "infrastruktur", "fernzugriff"])
        }
        Knopf {
            Layout.preferredHeight: fenster.height - 8
            visible: Geraete.warnungen.length > 0
            flach: true
            symbol: "warning"
            text: Geraete.warnungen.length
            Accessible.name: Sprache.t("Warnungen von Geräten", "Device warnings")
            onGedrueckt: Quickshell.execDetached(["orchard-app", "infrastruktur"])
        }
        Knopf {
            Layout.preferredHeight: fenster.height - 8
            visible: Einstellungen.wert("programme.an", true)
            flach: true
            symbol: "apps"
            Accessible.name: Sprache.t("Programme", "Apps")
            onGedrueckt: Flaechen.umschalten("programme")
        }
        Knopf {
            Layout.preferredHeight: fenster.height - 8
            visible: Einstellungen.wert("suche.an", true)
            flach: true
            symbol: "search"
            Accessible.name: Sprache.t("Suche", "Search")
            onGedrueckt: Flaechen.umschalten("suche")
        }

        // Zustände zusammen in einem Knopf: öffnet den Schnellzugriff.
        Item {
            Layout.preferredWidth: zustand.implicitWidth + 20
            Layout.preferredHeight: fenster.height - 8
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: Sprache.t("Schnellzugriff", "Quick access")
            Rectangle {
                anchors.fill: parent
                radius: Math.min(height / 2, Optik.rundung * 0.7)
                color: zustandMaus.containsMouse || Flaechen.offen === "schnellzugriff" ? Optik.beruehrt : "transparent"
            }
            Row {
                id: zustand
                anchors.centerIn: parent
                spacing: 9
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Mitteilungen.ruhe
                    name: "do_not_disturb_on"
                }
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Ton.da
                    name: Ton.symbol
                }
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: Netz.symbol
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Akku.da
                    spacing: 3
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: Akku.symbol
                        voll: true
                        color: Akku.knapp ? Optik.warnung : Optik.text
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Einstellungen.wert("leiste.akkuProzent", true)
                        text: Akku.prozent + " %"
                    }
                }
            }
            MouseArea {
                id: zustandMaus
                anchors.fill: parent
                hoverEnabled: true
                onClicked: Flaechen.umschalten("schnellzugriff")
                property real rest: 0
                onWheel: e => {
                    rest += e.angleDelta.y;
                    const n = Math.trunc(rest / 120);
                    if (n === 0)
                        return;
                    rest -= n * 120;
                    Ton.setze(Ton.laut + n * 0.05);
                }
            }
        }
    }
}
