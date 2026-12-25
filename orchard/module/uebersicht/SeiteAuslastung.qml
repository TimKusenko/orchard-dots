import QtQuick
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    readonly property bool mitGrafik: System.grafikMhz > 0 || System.grafik >= 0
    // Zweite Linie (Hochladen, Temperatur): derselbe Akzent, nur halb so kräftig – keine fremde Farbe.
    readonly property color zweite: Qt.alpha(Optik.akzent, 0.5)
    readonly property real kurveH: (height - 196 - 10) / 2
    implicitHeight: 404
    function zahl(n, stellen) {
        return n.toLocaleString(Sprache.gebiet, "f", stellen);
    }
    Component.onCompleted: {
        System.gebraucht++;
        System.programmeGebraucht++;
    }
    Component.onDestruction: {
        System.gebraucht--;
        System.programmeGebraucht--;
    }

    // Anzeigen
    Karte {
        id: oben
        width: parent.width
        height: 186
        Auftritt {
            nummer: 0
        }
        component Anzeige: Item {
            id: anzeige
            property real wert
            property string gross
            property string klein
            property string fuss
            property real innen: -1 // zweiter, innerer Bogen; -1 = keiner
            property real mass: 138
            width: (oben.width - 40) / reihe.zahl
            height: oben.height
            Bogen {
                id: bogen
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 5
                width: anzeige.mass
                height: anzeige.mass
                dicke: 9
                wert: anzeige.wert
                farbe: anzeige.wert > 0.9 ? Optik.warnung : Optik.akzent
            }
            Bogen {
                visible: anzeige.innen >= 0
                anchors.centerIn: bogen
                width: anzeige.mass - 28
                height: width
                dicke: 5
                wert: anzeige.innen
                farbe: anzeige.innen > 0.88 ? Optik.warnung : wurzel.zweite
            }
            Column {
                anchors.centerIn: bogen
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: anzeige.gross
                    groesse: 25
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: text !== ""
                    text: anzeige.klein
                    leise: true
                    groesse: Optik.klein
                }
            }
            Schrift {
                anchors.horizontalCenter: bogen.horizontalCenter
                y: 153
                text: anzeige.fuss
                groesse: Optik.klein + 1
                font.weight: Font.DemiBold
            }
        }
        Row {
            id: reihe
            readonly property int zahl: wurzel.mitGrafik ? 4 : 3
            x: 20
            Anzeige {
                mass: 154
                wert: System.cpu
                innen: System.temperatur > 0 ? System.temperatur / 100 : -1
                gross: Math.round(System.cpu * 100) + " %"
                klein: System.temperatur > 0 ? Math.round(System.temperatur) + " °C" : ""
                fuss: Sprache.t("Prozessor", "Processor")
            }
            Anzeige {
                visible: wurzel.mitGrafik
                wert: System.grafik >= 0 ? System.grafik : System.grafikMaxMhz > 0 ? System.grafikMhz / System.grafikMaxMhz : 0
                gross: System.grafik >= 0 ? Math.round(System.grafik * 100) + " %" : Math.round(System.grafikMhz)
                klein: System.grafik >= 0 ? "" : "MHz"
                fuss: Sprache.t("Grafik", "Graphics")
            }
            Anzeige {
                wert: System.ram
                gross: wurzel.zahl(System.ramGb, 1)
                klein: Sprache.t("von ", "of ") + wurzel.zahl(System.ramGesamtGb, 1) + " GB"
                fuss: Sprache.t("Speicher", "Memory")
            }
            Anzeige {
                wert: System.platte
                gross: Math.round(System.platteFreiGb)
                klein: Sprache.t("GB frei", "GB free")
                fuss: Sprache.t("Platte", "Disk")
            }
        }
    }

    // Verläufe
    component Kurve: Karte {
        id: kurve
        property string titel
        property alias reihen: bild.reihen
        property alias hoechstens: bild.hoechstens
        property alias mindestens: bild.mindestens
        property int nummer: 1
        Auftritt {
            nummer: kurve.nummer
        }
        default property alias rechts: ecke.data
        width: 340
        height: wurzel.kurveH
        Schrift {
            x: 14
            y: 10
            text: kurve.titel
            font.weight: Font.DemiBold
        }
        Row {
            id: ecke
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 10
            spacing: 12
        }
        Verlauf {
            id: bild
            x: 14
            y: 34
            width: parent.width - 28
            height: parent.height - y - 12
        }
    }
    component Wert: Schrift {
        groesse: Optik.klein
        font.features: ({ tnum: 1 })
    }
    Kurve {
        y: 196
        titel: Sprache.t("Prozessor", "Processor")
        hoechstens: 1
        reihen: [{ werte: System.verlauf, farbe: Optik.akzent }]
        Wert {
            text: Math.round(System.cpu * 100) + " %"
            color: Optik.akzent
        }
    }
    Kurve {
        y: 196 + wurzel.kurveH + 10
        nummer: 2
        titel: Sprache.t("Netz", "Network")
        mindestens: 20000
        reihen: [{ werte: System.netzVerlauf.map(w => w[0]), farbe: Optik.akzent }, { werte: System.netzVerlauf.map(w => w[1]), farbe: wurzel.zweite }]
        Wert {
            text: "↓ " + System.menge(System.runter) + "/s"
            color: Optik.akzent
        }
        Wert {
            text: "↑ " + System.menge(System.rauf) + "/s"
            color: Optik.leise
        }
    }

    // Hungrigste Programme
    Karte {
        id: liste
        Auftritt {
            nummer: 3
        }
        property string sicher: "" // wartet auf den zweiten Klick; solange hält die Liste still
        property real seit: 0
        property var programme: []
        readonly property var neu: System.programme
        onNeuChanged: if (sicher === "")
            programme = neu
        x: 350
        y: 196
        width: parent.width - x
        height: parent.height - y
        Schrift {
            x: 14
            y: 10
            text: Sprache.t("Hungrigste Programme", "Hungriest programs")
            font.weight: Font.DemiBold
        }
        Schrift {
            visible: liste.programme.length === 0
            anchors.centerIn: parent
            leise: true
            text: Sprache.t("Misst …", "Measuring …")
        }
        Timer {
            id: vergiss
            interval: 3500
            onTriggered: liste.sicher = ""
        }
        Column {
            y: 36
            x: 6
            width: parent.width - 12
            Repeater {
                model: liste.programme.length
                ProgrammZeile {
                    required property int index
                    readonly property string schluessel: p ? p.pid + ":" + p.start : ""
                    width: parent.width
                    height: 33
                    p: liste.programme[index] ?? null
                    sicher: schluessel !== "" && liste.sicher === schluessel
                    onBeenden: if (sicher) {
                        // Ein Doppelklick ist keine Bestätigung.
                        if (Date.now() - liste.seit < 400)
                            return;
                        System.beende(p);
                        liste.sicher = "";
                    } else {
                        liste.seit = Date.now();
                        liste.sicher = schluessel;
                        vergiss.restart();
                    }
                }
            }
        }
    }
}
