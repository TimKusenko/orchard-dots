import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.dienste
import qs.bausteine

// Eine eingeblendete Mitteilung. Klick löst die Standardaktion aus, seitlich wischen räumt sie weg,
// der Balken unten zeigt, wie lange sie noch bleibt. Unter der Maus hält die Zeit an.
Item {
    id: wurzel

    required property var modelData
    property var m: modelData
    property int seite: 1
    property bool unten: false
    property real herein: Bewegung.an ? 1 : 0 // 1 = noch draußen
    property real ortX: 0
    property real ortY: 0
    property real schirmB: 1920
    property real schirmH: 1080
    readonly property bool dringend: m?.urgency === NotificationUrgency.Critical
    readonly property int dauer: (m?.expireTimeout ?? 0) > 0 ? Math.min(30000, Math.max(2000, m.expireTimeout)) : Math.max(1500, Einstellungen.wert("mitteilungen.dauer", 6000))
    // Symbolnamen und Pfade kommen beide als „image://icon/…" an.
    readonly property string roh: (m?.image ?? "").replace(/^image:\/\/icon\//, "")
    readonly property bool nurSymbol: roh !== "" && !/[\/:]/.test(roh)
    property bool kaputt: false // das mitgeschickte Bild gibt es nicht: dann nur das Symbol
    onRohChanged: kaputt = false
    readonly property string bild: nurSymbol || kaputt ? "" : _quelle(roh)
    readonly property string symbol: _quelle((nurSymbol ? roh : "") || m?.appIcon || (DesktopEntries.heuristicLookup(m?.desktopEntry || m?.appName || "")?.icon ?? ""))

    NumberAnimation on herein {
        to: 0
        duration: Bewegung.oeffnen
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Bewegung.weich
    }
    function _quelle(i) {
        if (!i)
            return "";
        return i.startsWith("/") ? Bild.url(i) : /^(file|image):/.test(i) ? i : i.includes(":") ? "" : Quickshell.iconPath(i, true);
    }

    height: inhalt.implicitHeight + 28
    opacity: 1 - 0.9 * Math.max(Math.min(1, Math.abs(karte.x) / width), herein)
    Accessible.role: Accessible.Notification
    Accessible.name: (m?.summary ?? "") + " " + (m?.body ?? "")

    // Nur 20 Schritte in der Sekunde: Der Balken soll den Rechner nicht wachhalten.
    property real rest: 1
    Timer {
        interval: 50
        repeat: true
        running: !wurzel.dringend && !schwebt.hovered && !zug.active && wurzel.herein < 1
        onTriggered: {
            wurzel.rest -= interval / wurzel.dauer;
            if (wurzel.rest <= 0) {
                stop();
                Mitteilungen.verbirg(wurzel.m);
            }
        }
    }
    HoverHandler {
        id: schwebt
    }

    Item {
        id: karte
        width: parent.width
        height: parent.height
        transform: Translate {
            x: wurzel.seite * wurzel.herein * (wurzel.width + 30)
            y: wurzel.seite === 0 ? (wurzel.unten ? 1 : -1) * wurzel.herein * 60 : 0
        }
        Behavior on x {
            enabled: !zug.active
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.OutCubic
            }
        }
        Flaeche {
            anchors.fill: parent
            deckung: Math.min(0.97, Optik.deckung + 0.08)
            ortX: wurzel.ortX
            ortY: wurzel.ortY
            schirmB: wurzel.schirmB
            schirmH: wurzel.schirmH
        }
        DragHandler {
            id: zug
            yAxis.enabled: false
            onActiveChanged: if (!active) {
                if (Math.abs(karte.x) > wurzel.width * 0.3)
                    wurzel.m?.dismiss();
                else
                    karte.x = 0;
            }
        }
        TapHandler {
            onTapped: {
                const m = wurzel.m;
                m?.actions.find(x => x.identifier === "default")?.invoke();
                m?.dismiss();
            }
        }

        RowLayout {
            id: inhalt
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 14
            }
            spacing: 12

            // Symbol des Programms in einem runden Feld; schickt es ein Bild mit, steht das groß und das Symbol klein daran.
            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 44
                implicitHeight: 44
                ClippingRectangle {
                    anchors.fill: parent
                    radius: wurzel.bild !== "" ? 14 : 22
                    color: wurzel.dringend ? Qt.alpha(Optik.warnung, 0.24) : wurzel.bild !== "" ? "transparent" : Optik.erhoben
                    Image {
                        anchors.centerIn: parent
                        readonly property bool gross: wurzel.bild !== ""
                        width: gross ? 44 : 26
                        height: width
                        source: gross ? wurzel.bild : wurzel.symbol
                        sourceSize: Qt.size(88, 88)
                        fillMode: gross ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                        asynchronous: true
                        onStatusChanged: if (status === Image.Error && gross)
                            Qt.callLater(() => wurzel.kaputt = true)
                    }
                    Symbol {
                        anchors.centerIn: parent
                        visible: wurzel.bild === "" && wurzel.symbol === ""
                        name: wurzel.dringend ? "priority_high" : "notifications"
                        voll: true
                        groesse: 22
                        color: wurzel.dringend ? Optik.warnung : Optik.akzent
                    }
                }
                Image {
                    visible: wurzel.bild !== "" && wurzel.symbol !== ""
                    x: 28
                    y: 28
                    width: 20
                    height: 20
                    source: visible ? wurzel.symbol : ""
                    sourceSize: Qt.size(40, 40)
                    asynchronous: true
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Schrift {
                        Layout.fillWidth: true
                        text: wurzel.m?.summary ?? ""
                        groesse: Optik.gross + 1
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        Layout.maximumWidth: 110
                        text: wurzel.m?.appName ?? ""
                        leise: true
                        groesse: Optik.klein
                    }
                    // Der Platz bleibt immer, damit beim Überfahren nichts springt.
                    Item {
                        implicitWidth: 22
                        implicitHeight: 22
                        Rectangle {
                            anchors.fill: parent
                            radius: 11
                            color: zuMaus.containsMouse ? Qt.alpha(Optik.warnung, 0.35) : Optik.erhoben
                            opacity: schwebt.hovered ? 1 : 0.55
                        }
                        Symbol {
                            anchors.centerIn: parent
                            name: "close"
                            groesse: 14
                            opacity: schwebt.hovered ? 1 : 0.6
                        }
                        MouseArea {
                            id: zuMaus
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            onClicked: wurzel.m?.dismiss()
                        }
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    visible: text !== ""
                    // Manche Programme schicken trotzdem Auszeichnung mit.
                    text: (wurzel.m?.body ?? "").replace(/<[^>]*>/g, "").trim()
                    wrapMode: Text.Wrap
                    maximumLineCount: schwebt.hovered ? 8 : 3
                    lineHeight: 1.12
                    color: Qt.alpha(Optik.text, 0.82)
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 7
                    visible: aktionen.count > 0
                    spacing: 7
                    Repeater {
                        id: aktionen
                        model: wurzel.m?.actions.filter(a => a.identifier !== "default" && a.text !== "") ?? []
                        Knopf {
                            required property var modelData
                            required property int index
                            height: 30
                            radius: 15
                            aktiv: index === 0
                            text: modelData.text
                            onGedrueckt: modelData.invoke()
                        }
                    }
                }
            }
        }
        // Zeitbalken; Dringendes bleibt stehen, bis man es wegräumt
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: Math.max(14, Optik.rundung)
                rightMargin: Math.max(14, Optik.rundung)
                bottomMargin: 6
            }
            height: 3
            radius: 1.5
            color: Optik.dunkel ? "#1fffffff" : "#1a000000"
            Rectangle {
                height: parent.height
                radius: 1.5
                width: parent.width * Math.max(0, wurzel.rest)
                color: wurzel.dringend ? Optik.warnung : Optik.akzent
            }
        }
    }
}
