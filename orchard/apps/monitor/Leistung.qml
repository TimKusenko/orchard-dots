import QtQuick
import qs.dienste
import qs.bausteine
import "../../module/uebersicht" as Ue
import "Fuehler.js" as Fuehler

// Überblick: Prozessor mit jedem Kern, Speicher, Netz, Temperatur, Auslagerung, Akku, Platten. Je Karte eine große Zahl.
Item {
    id: wurzel

    required property var messung
    signal zeige(string seite)
    readonly property color zweite: Qt.hsla((Optik.akzent.hslHue + 0.42) % 1, Math.min(0.6, Optik.akzent.hslSaturation), Optik.akzent.hslLightness, 1)
    readonly property real luecke: 12

    function zahl(n, stellen) {
        return n.toLocaleString(Sprache.gebiet, "f", stellen);
    }
    // Wärme als Farbe: kühl grün, dann über Orange zur Warnfarbe.
    function waerme(stufe) {
        return stufe >= 3 ? Optik.warnung : stufe >= 1 ? Qt.hsla(stufe === 2 ? 0.07 : 0.12, Math.max(0.6, Optik.gut.hslSaturation), Optik.gut.hslLightness + 0.04, 1) : Optik.gut;
    }
    readonly property var hauptFuehler: Fuehler.haupt(messung.fuehler)
    readonly property var akku: messung.akku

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
            visible: kachel.wert !== ""
            height: visible ? implicitHeight : 0
            text: kachel.wert
            stufe: "grosstitel"
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }
        Schrift {
            id: klein
            x: 18
            anchors.top: gross.bottom
            anchors.topMargin: kachel.wert === "" ? 4 : 0
            width: parent.width - 36
            text: kachel.zusatz
            stufe: "klein"
            wrapMode: Text.Wrap
            maximumLineCount: 2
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
            stufe: "klein"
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
                    zusatz: Sprache.t("von %1 GB", "of %1 GB").arg(wurzel.zahl(System.ramGesamtGb, 1)) + Sprache.t("  ·  Zwischenspeicher %1 GB", "  ·  cache %1 GB").arg(wurzel.zahl(wurzel.messung.cacheGb, 1))
                    rechts: [
                        Wert {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(System.ram * 100) + " %"
                            color: System.ram > 0.9 ? Optik.warnung : Optik.akzent
                        },
                        Knopf {
                            objectName: "werBelegt"
                            height: 26
                            flach: true
                            symbol: "pie_chart"
                            symbolGroesse: 15
                            text: Sprache.t("Wer belegt ihn?", "Who uses it?")
                            onGedrueckt: wurzel.zeige("speicher")
                        }
                    ]
                    // Belegt · Zwischenspeicher · frei auf einen Blick
                    Item {
                        id: ramBalken
                        width: parent.width - 68
                        height: 8
                        readonly property real belegt: System.ramGb / Math.max(0.01, System.ramGesamtGb)
                        readonly property real cache: Math.min(1 - belegt, wurzel.messung.cacheGb / Math.max(0.01, System.ramGesamtGb))
                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: Optik.beruehrt
                        }
                        Rectangle {
                            x: parent.width * ramBalken.belegt
                            width: parent.width * ramBalken.cache
                            height: parent.height
                            radius: 4
                            color: Qt.alpha(Optik.akzent, 0.3)
                        }
                        Rectangle {
                            width: Math.max(parent.height, parent.width * ramBalken.belegt)
                            height: parent.height
                            radius: 4
                            color: System.ram > 0.9 ? Optik.warnung : Optik.akzent
                        }
                    }
                    Kurve {
                        anchors.fill: parent
                        anchors.topMargin: 18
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

            // Temperatur, Auslagerung und (falls da) Akku
            Row {
                id: dritte
                readonly property int n: wurzel.akku ? 3 : 2
                readonly property real breite: (width - (n - 1) * spacing) / n
                // Ohne Fühler, Auslagerung und Akku nur eine schmale Zeile statt großer leerer Karten
                readonly property bool leer: wurzel.messung.fuehler.length === 0 && wurzel.messung.swapGesamtGb <= 0 && !wurzel.akku
                width: parent.width
                height: leer ? 96 : Math.max(210, wurzel.height * 0.32)
                spacing: wurzel.luecke
                Kachel {
                    id: waermeKarte
                    width: dritte.breite
                    height: parent.height
                    readonly property var liste: wurzel.messung.fuehler.filter(f => f.art !== "kern")
                    readonly property var kerne: wurzel.messung.fuehler.filter(f => f.art === "kern")
                    readonly property int stufe: Fuehler.stufe(wurzel.hauptFuehler)
                    titel: Sprache.t("Temperatur", "Temperature")
                    wert: wurzel.hauptFuehler ? Math.round(wurzel.hauptFuehler.grad) + " °C" : ""
                    zusatz: !wurzel.hauptFuehler ? Sprache.t("Dieser Rechner meldet keine Temperaturen.", "This computer reports no temperatures.") : wurzel.hauptFuehler.name + "  ·  " + [Sprache.t("kühl", "cool"), Sprache.t("warm", "warm"), Sprache.t("heiß", "hot"), Sprache.t("kritisch", "critical")][stufe]
                    rechts: [
                        Rectangle {
                            visible: wurzel.hauptFuehler !== null
                            width: 10
                            height: 10
                            radius: 5
                            color: wurzel.waerme(waermeKarte.stufe)
                            Behavior on color {
                                ColorAnimation {
                                    duration: Bewegung.effekt * 3
                                }
                            }
                        }
                    ]
                    Column {
                        anchors.fill: parent
                        spacing: 7
                        clip: true
                        Repeater {
                            model: waermeKarte.liste.slice(0, Math.max(1, Math.floor((waermeKarte.height - 120 - (waermeKarte.kerne.length > 0 ? 30 : 0)) / 25)))
                            Item {
                                id: zeile
                                required property var modelData
                                readonly property int stufe: Fuehler.stufe(modelData)
                                width: parent.width
                                height: 18
                                Schrift {
                                    width: parent.width * 0.38
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: zeile.modelData.name
                                    groesse: Optik.klein + 1
                                }
                                Balken {
                                    x: parent.width * 0.4
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width * 0.4
                                    height: 6
                                    wert: zeile.modelData.grad / zeile.modelData.krit
                                    farbe: wurzel.waerme(zeile.stufe)
                                }
                                Wert {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(zeile.modelData.grad) + " °C"
                                    color: zeile.stufe >= 3 ? Optik.warnung : Optik.text
                                }
                            }
                        }
                        // Kerne als kleine Kacheln, die Farbe sagt, wie warm
                        Flow {
                            visible: waermeKarte.kerne.length > 0
                            width: parent.width
                            spacing: 4
                            Schrift {
                                height: 20
                                verticalAlignment: Text.AlignVCenter
                                rightPadding: 4
                                text: Sprache.t("Kerne", "Cores")
                                stufe: "klein"
                            }
                            Repeater {
                                model: waermeKarte.kerne
                                Rectangle {
                                    required property var modelData
                                    width: kernZahl.implicitWidth + 12
                                    height: 20
                                    radius: 10
                                    color: Qt.alpha(wurzel.waerme(Fuehler.stufe(modelData)), 0.22)
                                    Schrift {
                                        id: kernZahl
                                        anchors.centerIn: parent
                                        text: Math.round(modelData.grad) + "°"
                                        groesse: Optik.klein - 1
                                        font.features: ({ tnum: 1 })
                                    }
                                }
                            }
                        }
                    }
                }
                Kachel {
                    id: swapKarte
                    width: dritte.breite
                    height: parent.height
                    readonly property bool da: wurzel.messung.swapGesamtGb > 0
                    titel: Sprache.t("Auslagerung", "Swap")
                    wert: da ? wurzel.zahl(wurzel.messung.swapGb, 1) + " GB" : ""
                    zusatz: !da ? Sprache.t("Keine Auslagerung eingerichtet – mit wenig Speicher hilft zram (komprimiert im Speicher).", "No swap set up – with little memory, zram (compressed in memory) helps.") : Sprache.t("von %1 GB", "of %1 GB").arg(wurzel.zahl(wurzel.messung.swapGesamtGb, 1)) + "  ·  " + (wurzel.messung.swapArt === "zram" ? Sprache.t("komprimiert im Speicher", "compressed in memory") : wurzel.messung.swapArt === "datei" ? Sprache.t("Datei", "file") : Sprache.t("Partition", "partition"))
                    rechts: [
                        Wert {
                            visible: swapKarte.da
                            text: Math.round(wurzel.messung.swapGb / Math.max(0.001, wurzel.messung.swapGesamtGb) * 100) + " %"
                            color: wurzel.zweite
                        }
                    ]
                    Kurve {
                        anchors.fill: parent
                        visible: swapKarte.da
                        hoechstens: 1
                        reihen: [{ werte: wurzel.messung.swapVerlauf, farbe: wurzel.zweite }]
                    }
                }
                Kachel {
                    id: akkuKarte
                    visible: wurzel.akku !== null
                    width: dritte.breite
                    height: parent.height
                    readonly property var a: wurzel.akku ?? { prozent: 0, status: "unbekannt", gesundheit: 0, watt: 0, restMin: 0, zyklen: -1 }
                    readonly property color farbe: a.prozent <= 15 && a.status !== "laedt" ? Optik.warnung : a.status === "laedt" || a.status === "voll" ? Optik.gut : Optik.akzent
                    titel: Sprache.t("Akku", "Battery")
                    wert: a.prozent + " %"
                    zusatz: {
                        const r = Fuehler.dauer(a.restMin);
                        switch (a.status) {
                        case "laedt":
                            return r !== "" ? Sprache.t("Lädt  ·  voll in ", "Charging  ·  full in ") + r : Sprache.t("Lädt", "Charging");
                        case "entlaedt":
                            return r !== "" ? Sprache.t("Akkubetrieb  ·  noch ", "On battery  ·  ") + r + Sprache.t("", " left") : Sprache.t("Akkubetrieb", "On battery");
                        case "voll":
                            return Sprache.t("Voll geladen", "Fully charged");
                        case "haelt":
                            return Sprache.t("Am Netzteil, lädt gerade nicht", "Plugged in, not charging");
                        }
                        return Sprache.t("Zustand unbekannt", "State unknown");
                    }
                    Column {
                        anchors.fill: parent
                        spacing: 12
                        // Ein Akku zum Ansehen: Füllung nach Ladestand, Blitz beim Laden
                        Item {
                            width: parent.width
                            height: 40
                            Rectangle {
                                id: huelle
                                width: parent.width - 8
                                height: parent.height
                                radius: 12
                                color: "transparent"
                                border.width: 2
                                border.color: Optik.linie
                                Rectangle {
                                    x: 4
                                    y: 4
                                    height: parent.height - 8
                                    width: Math.max(radius * 2, (parent.width - 8) * akkuKarte.a.prozent / 100)
                                    radius: 8
                                    color: akkuKarte.farbe
                                    Behavior on width {
                                        enabled: Bewegung.an
                                        NumberAnimation {
                                            duration: Bewegung.effekt * 3
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }
                                Symbol {
                                    anchors.centerIn: parent
                                    visible: akkuKarte.a.status === "laedt"
                                    name: "bolt"
                                    voll: true
                                    groesse: 22
                                    color: Optik.text
                                }
                            }
                            Rectangle {
                                anchors.left: huelle.right
                                anchors.leftMargin: 2
                                anchors.verticalCenter: huelle.verticalCenter
                                width: 4
                                height: 14
                                radius: 2
                                color: Optik.linie
                            }
                        }
                        Repeater {
                            model: [
                                [Sprache.t("Zustand", "Health"), akkuKarte.a.gesundheit > 0 ? akkuKarte.a.gesundheit + " %" : "–", akkuKarte.a.gesundheit > 0 && akkuKarte.a.gesundheit < 70],
                                [Sprache.t("Leistung", "Power"), akkuKarte.a.watt > 0 ? wurzel.zahl(akkuKarte.a.watt, 1) + " W" : "–", false],
                                [Sprache.t("Ladezyklen", "Charge cycles"), akkuKarte.a.zyklen >= 0 ? String(akkuKarte.a.zyklen) : "–", false]
                            ]
                            Item {
                                required property var modelData
                                width: parent.width
                                height: 18
                                Schrift {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData[0]
                                    stufe: "klein"
                                }
                                Wert {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData[1]
                                    color: modelData[2] ? Optik.warnung : Optik.text
                                }
                            }
                        }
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
                                stufe: "klein"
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
