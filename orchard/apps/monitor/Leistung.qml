import QtQuick
import qs.dienste
import qs.bausteine
import "../../module/uebersicht" as Ue

// Überblick: Prozessor mit jedem Kern, Speicher, Netz, Platten. Je Karte eine große Zahl.
Item {
    id: wurzel

    required property var messung
    readonly property color zweite: Qt.hsla((Optik.akzent.hslHue + 0.42) % 1, Math.min(0.6, Optik.akzent.hslSaturation), Optik.akzent.hslLightness, 1)
    readonly property real luecke: 12

    function zahl(n, stellen) {
        return n.toLocaleString(Sprache.gebiet, "f", stellen);
    }

    // Karte mit Titel, großer Zahl und leiser Zeile darunter; der Rest gehört dem Inhalt.
    component Kachel: Karte {
        id: kachel
        property string titel
        property string wert
        property string zusatz
        property alias rechts: ecke.data
        default property alias inhalt: platz.data
        radius: Optik.kartenRundung + 4
        Schrift {
            id: kopf
            x: 18
            y: 14
            text: kachel.titel
            leise: true
            font.weight: Font.DemiBold
        }
        Row {
            id: ecke
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: kopf.verticalCenter
            spacing: 14
        }
        Schrift {
            id: gross
            x: 18
            y: 34
            text: kachel.wert
            groesse: 30
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }
        Schrift {
            id: klein
            x: 18
            anchors.top: gross.bottom
            width: parent.width - 36
            text: kachel.zusatz
            leise: true
            groesse: Optik.klein + 1
        }
        Item {
            id: platz
            anchors {
                left: parent.left
                right: parent.right
                top: klein.bottom
                bottom: parent.bottom
                margins: 18
                topMargin: 10
            }
        }
    }
    // Kurve mit Maßstab: dünne Hilfslinien bei 50 und 100 % der Skala, rechts beschriftet.
    // Dieselbe Skala wie Ue.Verlauf (feste Obergrenze oder größter Wert × 1,1).
    component Kurve: Item {
        id: kurve
        property var reihen: []
        property real hoechstens: 0
        property real mindestens: 1
        property var beschrift: v => Math.round(v * 100) + " %"
        readonly property real oben: hoechstens > 0 ? hoechstens : Math.max(mindestens, ...reihen.map(r => Math.max(0, ...r.werte.slice(-wurzel.messung.laenge)))) * 1.1
        readonly property real spalte: hoechstens > 0 ? 42 : 68
        Repeater {
            model: [1, 0.5, 0]
            Item {
                id: hilfe
                required property real modelData
                width: kurve.width
                y: kurve.height - 2 - hilfe.modelData * (kurve.height - 5)
                Rectangle {
                    width: parent.width - kurve.spalte
                    height: 1
                    color: hilfe.modelData === 0 ? Optik.linie : Qt.alpha(Optik.linie, Optik.dunkel ? 0.5 : 0.6)
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.top
                    width: kurve.spalte - 6
                    horizontalAlignment: Text.AlignRight
                    text: kurve.beschrift(kurve.oben * hilfe.modelData)
                    leise: true
                    groesse: Optik.klein - 1
                    font.features: ({ tnum: 1 })
                }
            }
        }
        Ue.Verlauf {
            width: parent.width - kurve.spalte
            height: parent.height
            anzahl: wurzel.messung.laenge
            hoechstens: kurve.hoechstens
            mindestens: kurve.mindestens
            reihen: kurve.reihen
        }
    }
    // Legende: Punkt in der Farbe der Kurve und ein Wort.
    component Legende: Row {
        property color farbe
        property string text
        spacing: 6
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 8
            height: 8
            radius: 4
            color: parent.farbe
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.text
            leise: true
            groesse: Optik.klein
        }
    }
    component Wert: Schrift {
        groesse: Optik.klein + 1
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }
    component Balken: Rectangle {
        property real wert: 0
        property color farbe: wert > 0.9 ? Optik.warnung : Optik.akzent
        height: 8
        radius: 4
        color: Optik.beruehrt
        Rectangle {
            width: Math.max(parent.height, parent.width * Math.max(0, Math.min(1, parent.wert)))
            height: parent.height
            radius: parent.radius
            color: parent.farbe
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 24
        anchors.topMargin: 0
        contentHeight: spalte.height + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: parent.width
            spacing: wurzel.luecke

            // Prozessor
            Kachel {
                width: parent.width
                height: Math.max(220, wurzel.height * 0.36)
                titel: Sprache.t("Prozessor", "Processor")
                wert: Math.round(System.cpu * 100) + " %"
                zusatz: [Sprache.t("%1 Kerne", "%1 cores").arg(wurzel.messung.kerne.length || "–"), System.temperatur > 0 ? Math.round(System.temperatur) + " °C" : "", Sprache.t("läuft seit ", "up ") + System.dauer(System.laufzeit)].filter(x => x !== "").join("  ·  ")
                rechts: [
                    Wert {
                        visible: System.temperatur > 0
                        text: Math.round(System.temperatur) + " °C"
                        color: System.temperatur > 85 ? Optik.warnung : wurzel.zweite
                    }
                ]
                Kurve {
                    width: parent.width - kernfeld.width - 20
                    height: parent.height - 20
                    hoechstens: 1
                    reihen: [{ werte: System.verlauf, farbe: Optik.akzent }]
                }
                // Jeder Kern ein Balken von unten
                Row {
                    id: kernfeld
                    anchors.right: parent.right
                    height: parent.height
                    spacing: 6
                    readonly property int n: Math.max(1, wurzel.messung.kerne.length)
                    readonly property real breite: Math.max(10, Math.min(30, (wurzel.width * 0.4) / n - 6))
                    Repeater {
                        model: wurzel.messung.kerne
                        Item {
                            required property real modelData
                            required property int index
                            width: kernfeld.breite
                            height: kernfeld.height
                            Rectangle {
                                id: rinne
                                width: parent.width
                                height: parent.height - 20
                                radius: Math.min(8, width / 2)
                                color: Optik.beruehrt
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: Math.max(6, parent.height * modelData)
                                    radius: parent.radius
                                    color: modelData > 0.9 ? Optik.warnung : Optik.akzent
                                    Behavior on height {
                                        enabled: Bewegung.an
                                        NumberAnimation {
                                            duration: Bewegung.effekt * 2
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }
                            }
                            Schrift {
                                anchors.top: rinne.bottom
                                anchors.topMargin: 4
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: kernfeld.breite >= 22 ? Math.round(modelData * 100) : index + 1
                                groesse: Optik.klein - 1
                                leise: true
                                font.features: ({ tnum: 1 })
                            }
                        }
                    }
                }
            }

            // Speicher und Netz
            Row {
                width: parent.width
                height: Math.max(190, wurzel.height * 0.3)
                spacing: wurzel.luecke
                Kachel {
                    width: (parent.width - parent.spacing) / 2
                    height: parent.height
                    titel: Sprache.t("Arbeitsspeicher", "Memory")
                    wert: wurzel.zahl(System.ramGb, 1) + " GB"
                    zusatz: Sprache.t("von %1 GB", "of %1 GB").arg(wurzel.zahl(System.ramGesamtGb, 1)) + (wurzel.messung.swapGesamtGb > 0 ? Sprache.t("  ·  Auslagerung %1 GB", "  ·  swap %1 GB").arg(wurzel.zahl(wurzel.messung.swapGb, 1)) : "")
                    rechts: [
                        Wert {
                            text: Math.round(System.ram * 100) + " %"
                            color: System.ram > 0.9 ? Optik.warnung : Optik.akzent
                        }
                    ]
                    Kurve {
                        anchors.fill: parent
                        hoechstens: 1
                        reihen: [{ werte: wurzel.messung.ramVerlauf, farbe: Optik.akzent }]
                    }
                }
                Kachel {
                    width: (parent.width - parent.spacing) / 2
                    height: parent.height
                    titel: Sprache.t("Netz", "Network")
                    wert: System.menge(System.runter) + "/s"
                    zusatz: Sprache.t("hoch ", "up ") + System.menge(System.rauf) + "/s"
                    rechts: [
                        Legende {
                            farbe: Optik.akzent
                            text: Sprache.t("Empfangen", "Received")
                        },
                        Legende {
                            farbe: wurzel.zweite
                            text: Sprache.t("Gesendet", "Sent")
                        }
                    ]
                    Kurve {
                        anchors.fill: parent
                        mindestens: 20000
                        beschrift: v => System.menge(v) + "/s"
                        reihen: [{ werte: System.netzVerlauf.map(w => w[0]), farbe: Optik.akzent }, { werte: System.netzVerlauf.map(w => w[1]), farbe: wurzel.zweite }]
                    }
                }
            }

            // Platten
            Karte {
                width: parent.width
                height: 62 + wurzel.messung.platten.length * 52
                radius: Optik.kartenRundung + 4
                Schrift {
                    x: 18
                    y: 14
                    text: Sprache.t("Platten", "Disks")
                    leise: true
                    font.weight: Font.DemiBold
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    y: 14
                    spacing: 14
                    Wert {
                        text: Sprache.t("lesen ", "read ") + System.menge(wurzel.messung.lesen) + "/s"
                        color: Optik.akzent
                    }
                    Wert {
                        text: Sprache.t("schreiben ", "write ") + System.menge(wurzel.messung.schreiben) + "/s"
                        color: wurzel.zweite
                    }
                }
                Column {
                    x: 18
                    y: 46
                    width: parent.width - 36
                    Repeater {
                        model: wurzel.messung.platten
                        Item {
                            required property var modelData
                            width: parent.width
                            height: 52
                            Symbol {
                                id: bild
                                y: 6
                                name: modelData.ort === "/" ? "hard_drive" : modelData.ort.startsWith("/run/media") || modelData.ort.startsWith("/media") ? "usb" : "storage"
                                groesse: 22
                                color: Optik.leise
                            }
                            Schrift {
                                x: 34
                                y: 4
                                width: parent.width * 0.5
                                text: modelData.ort === "/" ? Sprache.t("System", "System") : modelData.ort
                                font.weight: Font.Medium
                            }
                            Schrift {
                                anchors.right: parent.right
                                y: 4
                                text: Sprache.t("%1 frei von %2", "%1 free of %2").arg(System.menge(modelData.frei)).arg(System.menge(modelData.groesse))
                                leise: true
                                groesse: Optik.klein + 1
                                font.features: ({ tnum: 1 })
                            }
                            Balken {
                                x: 34
                                y: 28
                                width: parent.width - 34
                                wert: 1 - modelData.frei / modelData.groesse
                            }
                        }
                    }
                }
            }
        }
    }
}
