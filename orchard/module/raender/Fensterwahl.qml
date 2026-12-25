import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine
import "ecken.js" as EckenJs

// Übersicht aller offenen Fenster (auch minimierter) als Kacheln mit Vorschau. Klick holt das Fenster,
// Mittelklick schließt es, Esc oder Klick daneben schließt die Übersicht. Wird nur geladen, solange offen.
PanelWindow {
    id: fenster

    required property var schirm
    signal fertig
    signal geholt(var toplevel)

    readonly property var liste: Programme.fenster.filter(f => f.appId !== "org.quickshell" || f.title !== "")
    property bool auf: false
    Component.onCompleted: auf = true
    function zu() {
        auf = false;
        ende.restart();
    }
    Timer {
        id: ende
        interval: Bewegung.schliessen + 20
        onTriggered: fenster.fertig()
    }

    screen: schirm
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-fensterwahl"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"
    // Die Ecken bleiben frei: dieselbe heiße Ecke schließt die Übersicht wieder.
    readonly property int eckFrei: 12
    mask: Region {
        width: fenster.width
        height: fenster.height
        Region {
            y: fenster.height - fenster.eckFrei
            width: fenster.eckFrei
            height: fenster.eckFrei
            intersection: Intersection.Subtract
        }
        Region {
            x: fenster.width - fenster.eckFrei
            y: fenster.height - fenster.eckFrei
            width: fenster.eckFrei
            height: fenster.eckFrei
            intersection: Intersection.Subtract
        }
        Region {
            width: fenster.eckFrei
            height: fenster.eckFrei
            intersection: Intersection.Subtract
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.5 : 0.32)
        opacity: fenster.auf ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: fenster.auf ? Bewegung.oeffnen : Bewegung.schliessen
                easing.type: Easing.OutCubic
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: fenster.zu()
    }

    FocusScope {
        id: buehne
        focus: true
        Component.onCompleted: forceActiveFocus()
        Timer {
            // Kam die Übersicht per Maus, bekommt sie die Tastatur manchmal erst etwas später.
            interval: 120
            running: true
            onTriggered: buehne.forceActiveFocus()
        }
        anchors.fill: parent
        anchors.topMargin: Flaechen.obenBelegt + 56
        anchors.bottomMargin: 110
        anchors.leftMargin: 48
        anchors.rightMargin: 48
        Keys.onEscapePressed: fenster.zu()
        Keys.onReturnPressed: if (fenster.liste.length > 0)
            fenster.geholt(fenster.liste[Math.max(0, Math.min(fenster.liste.length - 1, buehne.wahl))])
        Keys.onLeftPressed: wahl = Math.max(0, wahl - 1)
        Keys.onRightPressed: wahl = Math.min(fenster.liste.length - 1, wahl + 1)
        Keys.onUpPressed: wahl = Math.max(0, wahl - plan.spalten)
        Keys.onDownPressed: wahl = Math.min(fenster.liste.length - 1, wahl + plan.spalten)
        property int wahl: 0

        readonly property var plan: EckenJs.raster(fenster.liste.length, width, height, 28)

        // Kleine Hilfe unten.
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: 40
            visible: fenster.liste.length > 0
            text: Sprache.t("Klick holt das Fenster · Mittelklick schließt · Esc zurück", "Click brings the window · middle-click closes · Esc goes back")
            groesse: Optik.klein
            color: "white"
            opacity: fenster.auf ? 0.6 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.oeffnen
                }
            }
        }
        Schrift {
            anchors.centerIn: parent
            visible: fenster.liste.length === 0
            text: Sprache.t("Keine offenen Fenster", "No open windows")
            groesse: Optik.gross + 6
            color: "white"
            opacity: fenster.auf ? 0.9 : 0
        }

        Grid {
            anchors.centerIn: parent
            columns: Math.max(1, buehne.plan.spalten)
            spacing: 28
            Repeater {
                model: fenster.liste
                Item {
                    id: karte
                    required property var modelData
                    required property int index
                    readonly property var e: Programme.eintrag(modelData.appId)
                    readonly property var hypr: (Hyprland.toplevels?.values ?? []).find(t => t.wayland === modelData) ?? null
                    readonly property bool weg: (hypr?.workspace?.name ?? "") === "special:minimiert"
                    readonly property bool gemeint: maus.containsMouse || buehne.wahl === index
                    width: buehne.plan.breite
                    height: buehne.plan.hoehe + 34
                    // Nacheinander hereinschweben.
                    opacity: fenster.auf ? 1 : 0
                    scale: fenster.auf ? 1 : 0.88
                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: fenster.auf ? Math.min(240, karte.index * 30) * (Bewegung.an ? 1 : 0) : 0
                            }
                            NumberAnimation {
                                duration: fenster.auf ? Bewegung.oeffnen : Bewegung.schliessen
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: fenster.auf ? Bewegung.oeffnen : Bewegung.schliessen
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: fenster.auf ? Bewegung.federnd : Bewegung.ruhig
                        }
                    }

                    Rectangle {
                        id: rahmen
                        width: parent.width
                        height: buehne.plan.hoehe
                        radius: Optik.kartenRundung
                        color: Optik.glasGrund
                        border.width: karte.gemeint ? 3 : 1
                        border.color: karte.gemeint ? Optik.akzent : Optik.linie
                        scale: karte.gemeint ? 1.03 : 1
                        clip: true
                        Behavior on scale {
                            NumberAnimation {
                                duration: Bewegung.effekt
                                easing.type: Easing.OutCubic
                            }
                        }
                        ScreencopyView {
                            id: bild
                            anchors.fill: parent
                            anchors.margins: 6
                            captureSource: karte.modelData
                            live: false
                            visible: hasContent
                        }
                        Image {
                            anchors.centerIn: parent
                            visible: !bild.hasContent
                            width: Math.min(96, parent.height * 0.45)
                            height: width
                            sourceSize: Qt.size(width * 2, height * 2)
                            source: Programme.symbol(karte.e, karte.modelData.appId)
                            asynchronous: true
                        }
                        // Programmsymbol unten links auf der Vorschau.
                        Image {
                            visible: bild.hasContent
                            x: 12
                            y: parent.height - height - 10
                            width: 40
                            height: 40
                            sourceSize: Qt.size(80, 80)
                            source: Programme.symbol(karte.e, karte.modelData.appId)
                            asynchronous: true
                        }
                        Rectangle {
                            visible: karte.weg
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            width: wegText.implicitWidth + 20
                            height: 26
                            radius: 13
                            color: Optik.glasGrund
                            Schrift {
                                id: wegText
                                anchors.centerIn: parent
                                text: Sprache.t("Minimiert", "Minimised")
                                groesse: Optik.klein
                            }
                        }
                    }
                    Schrift {
                        y: buehne.plan.hoehe + 10
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: karte.modelData.title || (karte.e?.name ?? karte.modelData.appId)
                        color: "white"
                        font.weight: karte.gemeint ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: e => {
                            if (e.button === Qt.MiddleButton)
                                karte.modelData.close();
                            else
                                fenster.geholt(karte.modelData);
                        }
                    }
                }
            }
        }
    }
}
