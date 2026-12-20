import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

ColumnLayout {
    id: wurzel

    property int minuten: 15
    property real gesamt: 0 // Sekunden, für den Ring
    signal zurueck
    spacing: 10
    function starte(m) {
        Wecker.starte(m);
        gesamt = m * 60;
    }
    Component.onCompleted: gesamt = Wecker.rest

    Kopf {
        titel: "Timer"
        onZurueck: wurzel.zurueck()
    }
    Ring {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 4
        implicitWidth: 190
        implicitHeight: 190
        dicke: 12
        wert: Wecker.laeuft ? Wecker.rest / Math.max(1, wurzel.gesamt, Wecker.rest) : 1
        farbe: Wecker.laeuft ? Optik.akzent : Optik.beruehrt
        Column {
            anchors.centerIn: parent
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Werkzeuge.uhr(Wecker.laeuft ? Wecker.rest : wurzel.minuten * 60)
                groesse: 42
                font.weight: Font.Bold
                font.features: ({ tnum: 1 })
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !Wecker.laeuft
                spacing: 6
                Knopf {
                    flach: true
                    symbol: "remove"
                    Accessible.name: Sprache.t("Eine Minute weniger", "One minute less")
                    onGedrueckt: wurzel.minuten = Math.max(1, wurzel.minuten - 1)
                }
                Knopf {
                    flach: true
                    symbol: "add"
                    Accessible.name: Sprache.t("Eine Minute mehr", "One minute more")
                    onGedrueckt: wurzel.minuten = Math.min(600, wurzel.minuten + 1)
                }
            }
        }
    }
    Row {
        Layout.alignment: Qt.AlignHCenter
        visible: !Wecker.laeuft
        spacing: 6
        Repeater {
            model: [5, 10, 25, 45, 60]
            Knopf {
                required property int modelData
                width: 50
                radius: height / 2
                text: modelData
                aktiv: wurzel.minuten === modelData
                Accessible.name: modelData + Sprache.t(" Minuten", " minutes")
                onGedrueckt: wurzel.minuten = modelData
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Knopf {
            visible: Wecker.laeuft
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 44
            radius: 22
            text: Sprache.t("5 min mehr", "5 min more")
            onGedrueckt: {
                Wecker.dazu(5);
                wurzel.gesamt = Math.max(wurzel.gesamt, Wecker.rest);
            }
        }
        Knopf {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 44
            radius: 22
            aktiv: !Wecker.laeuft
            symbol: Wecker.laeuft ? "stop" : "play_arrow"
            text: Wecker.laeuft ? Sprache.t("Stopp", "Stop") : Sprache.t("Starten", "Start")
            onGedrueckt: Wecker.laeuft ? Wecker.stoppe() : wurzel.starte(wurzel.minuten)
        }
    }
}
