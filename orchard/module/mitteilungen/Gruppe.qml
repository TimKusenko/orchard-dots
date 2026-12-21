import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Alle Mitteilungen eines Programms in der Zentrale. Zu: ein Stapel, die neueste vorn.
// Ein Klick fächert ihn auf; aufgefächert gibt es „Weniger“ und „Alle löschen“ für die Gruppe.
Column {
    id: wurzel

    required property string schluessel
    required property var liste
    property bool offen: false
    signal umschalten
    readonly property int n: liste.length
    readonly property bool stapel: n > 1 && !offen

    spacing: 8

    // Kopf der aufgefächerten Gruppe.
    Item {
        visible: wurzel.n > 1 && wurzel.offen
        width: parent.width
        height: 30
        Schrift {
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.right: knoepfe.left
            anchors.verticalCenter: parent.verticalCenter
            text: Mitteilungen.appName(wurzel.liste[0])
            groesse: Optik.gross + 1
            font.weight: Font.DemiBold
        }
        Row {
            id: knoepfe
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Knopf {
                height: 26
                text: Sprache.t("Weniger", "Show less")
                onGedrueckt: wurzel.umschalten()
            }
            Knopf {
                width: 26
                height: 26
                radius: 13
                symbol: "close"
                symbolGroesse: 15
                Accessible.name: Sprache.t("Gruppe löschen", "Clear group")
                onGedrueckt: Mitteilungen.raeumeGruppeAuf(wurzel.schluessel)
            }
        }
    }

    // Zu: nur die neueste, dahinter bis zu zwei Blätter.
    Item {
        visible: !wurzel.offen || wurzel.n === 1
        width: parent.width
        height: vorne.height + Math.min(2, wurzel.n - 1) * 8
        Repeater {
            model: wurzel.stapel ? Math.min(2, wurzel.n - 1) : 0
            // Nur der Streifen unter der vorderen Karte: sie ist halb durchsichtig.
            Item {
                required property int index
                readonly property int k: index + 1
                x: 9 * k
                y: vorne.height + 8 * index - 1
                width: parent.width - 18 * k
                height: 9
                clip: true
                z: -k
                opacity: 1 - 0.3 * index
                Karte {
                    width: parent.width
                    height: vorne.height
                    y: parent.height - height
                }
            }
        }
        Eintrag {
            id: vorne
            width: parent.width
            m: wurzel.liste[0] ?? null
            mehr: wurzel.stapel ? wurzel.n - 1 : 0
            onGeklickt: wurzel.stapel ? wurzel.umschalten() : vorne.oeffneUndWeg()
            onZu: wurzel.stapel ? Mitteilungen.raeumeGruppeAuf(wurzel.schluessel) : vorne.m?.dismiss()
        }
    }

    // Offen: alle untereinander.
    Repeater {
        model: wurzel.offen && wurzel.n > 1 ? wurzel.liste : []
        Eintrag {
            id: einzel
            required property var modelData
            width: wurzel.width
            m: modelData
            onGeklickt: einzel.oeffneUndWeg()
            onZu: einzel.m?.dismiss()
        }
    }

    component Eintrag: Item {
        id: eintrag
        property var m: null
        property int mehr: 0
        signal geklickt
        signal zu
        function oeffneUndWeg() {
            m?.actions.find(x => x.identifier === "default")?.invoke();
            m?.dismiss();
        }
        implicitHeight: inhalt.implicitHeight
        height: implicitHeight
        opacity: 1 - Math.min(1, Math.max(0, karte.x) / width)
        HoverHandler {
            id: schwebt
            margin: 8
        }
        Karte {
            id: karte
            width: parent.width
            height: parent.height
            beruehrt: false
            Behavior on x {
                enabled: !zug.active
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.OutCubic
                }
            }
            // Nach rechts wischen räumt weg.
            DragHandler {
                id: zug
                yAxis.enabled: false
                xAxis.minimum: 0
                onActiveChanged: if (!active) {
                    if (karte.x > eintrag.width * 0.35)
                        eintrag.zu();
                    else
                        karte.x = 0;
                }
            }
            TapHandler {
                onTapped: eintrag.geklickt()
            }
            Mitteilung {
                id: inhalt
                width: parent.width
                m: eintrag.m
                schwebt: schwebt.hovered
                mehr: eintrag.mehr
                zeilen: 4
                onZu: eintrag.zu()
            }
        }
    }
}
