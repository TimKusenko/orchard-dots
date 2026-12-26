import QtQuick
import QtQuick.Shapes
import qs.dienste
import qs.bausteine
import qs.module.karten
import "../karten/himmel.js" as Himmel
import "../karten/wetterart.js" as WetterArt

Item {
    id: wurzel

    property bool sucht: false
    property bool luftOffen: false
    readonly property var d: Wetter.daten
    // Luft und Pollen, wenn eingeschaltet und geholt
    readonly property var luft: Wetter.luftAn && d?.luft && d.luft.aqi !== null ? d.luft : null
    readonly property int luftStufe: luft ? Wetter.luftStufe(luft.aqi) : -1
    // Stärkste Pollenart heute: [art, stufe]; null, wenn es für den Ort keine Pollendaten gibt
    readonly property var pollenStark: {
        if (!luft || !luft.pollen)
            return null;
        let best = null;
        for (const x of Wetter.pollenArten) {
            const v = luft.pollen[x[0]];
            if (v === null || v === undefined)
                continue;
            const st = Wetter.pollenStufe(x[0], v);
            if (!best || st > best[1])
                best = [x, st];
        }
        return best;
    }
    // Farbe einer Stufe 0 (gut) … 5: grün über gelb nach rot
    function stufenFarbe(st) {
        return [Optik.gut, Qt.hsla(0.2, 0.6, 0.55, 1), Qt.hsla(0.13, 0.75, 0.55, 1), Qt.hsla(0.06, 0.75, 0.58, 1), Optik.warnung, Qt.hsla(0.85, 0.5, 0.5, 1)][Math.max(0, Math.min(5, st))];
    }
    readonly property int linksB: 256
    readonly property int jetztH: 214
    implicitHeight: 500
    Component.onCompleted: Wetter.gebraucht++
    Component.onDestruction: Wetter.gebraucht--

    // Farbe einer Temperatur: kalt ein gedämpftes Blau, mild hell und neutral, warm der Akzent.
    // Über die neutrale Mitte gemischt, damit kein Lila oder Grün entsteht.
    readonly property color kalt: Qt.hsla(0.58, 0.55, Optik.dunkel ? 0.68 : 0.5, 1)
    readonly property color mild: Optik.dunkel ? Qt.rgba(0.88, 0.88, 0.9, 1) : Qt.rgba(0.66, 0.67, 0.7, 1)
    function _misch(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    function farbe(grad) {
        const c = Wetter.fahrenheit ? (grad - 32) / 1.8 : grad;
        const t = Math.max(0, Math.min(1, (c + 5) / 30));
        return t < 0.5 ? _misch(kalt, mild, t * 2) : _misch(mild, Optik.akzent, t * 2 - 1);
    }

    // Kleine Kachel mit Symbol, Titel und Wert
    component Kachel: Karte {
        id: kachel
        property string symbol
        property real drehung: 0
        property bool pfeil: false
        property string titel
        property string wert
        property int nummer
        property bool klickbar: false
        signal geklickt
        width: (wurzel.linksB - 10) / 2
        height: 76
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Optik.beruehrt
            visible: kachel.klickbar && kachelMaus.containsMouse
        }
        MouseArea {
            id: kachelMaus
            anchors.fill: parent
            enabled: kachel.klickbar
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: kachel.geklickt()
        }
        Auftritt {
            nummer: kachel.nummer
        }
        Symbol {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: !kachel.pfeil
            name: kachel.symbol
            groesse: 22
            color: Optik.akzent
        }
        // Windpfeil: eigene Form, damit er gedreht scharf bleibt
        Shape {
            visible: kachel.pfeil
            x: 11
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            rotation: kachel.drehung
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Optik.akzent
                strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                fillColor: "transparent"
                PathMultiline {
                    paths: [[Qt.point(12, 21), Qt.point(12, 4)], [Qt.point(6, 10), Qt.point(12, 3.5), Qt.point(18, 10)]]
                }
            }
        }
        Schrift {
            x: 43
            y: parent.height / 2 - 19
            width: parent.width - 48
            text: kachel.titel
            elide: Text.ElideRight
            leise: true
            groesse: Optik.klein
        }
        Schrift {
            x: 43
            y: parent.height / 2 - 2
            width: parent.width - 48
            text: kachel.wert
            elide: Text.ElideRight
            groesse: Optik.gross + 1
            font.weight: Font.DemiBold
        }
    }

    // Ort suchen, wo sonst das Jetzt steht
    Loader {
        active: Wetter.an && (wurzel.sucht || !Wetter.da && !Wetter.laedt)
        width: wurzel.linksB
        height: parent.height
        sourceComponent: OrtWahl {
            abbrechbar: wurzel.sucht
            onFertig: wurzel.sucht = false
        }
    }

    // Meldung statt Wetter
    Karte {
        id: meldung
        visible: !Wetter.da
        x: Wetter.an && !Wetter.laedt ? wurzel.linksB + 10 : 0
        width: parent.width - x
        height: parent.height
        Column {
            anchors.centerIn: parent
            width: parent.width - 80
            spacing: 10
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                name: !Wetter.an ? "cloud_off" : Wetter.laedt ? "cloud_sync" : Wetter.unbekannt ? "location_off" : Wetter.fehler !== "" ? "cloud_alert" : "travel_explore"
                groesse: 54
                color: Optik.akzent
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                groesse: 19
                font.weight: Font.DemiBold
                text: !Wetter.an ? Sprache.t("Wetter ist ausgeschaltet", "Weather is off") : Wetter.laedt ? Sprache.t("Wetter wird geholt …", "Getting the weather …") : Wetter.fehler !== "" ? Wetter.fehler : Sprache.t("Für welchen Ort?", "For which place?")
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                leise: true
                text: !Wetter.an ? Sprache.t("Solange es aus ist, fragt Orchard nirgends an.", "While it is off, Orchard asks nobody.") : Wetter.laedt ? Wetter.ort : Wetter.unbekannt ? Sprache.t("Links einen anderen Ort suchen, zum Beispiel die nächste größere Stadt.", "Pick another place on the left, such as the nearest larger town.") : Wetter.fehler !== "" ? Sprache.t("Verbindung prüfen oder links einen anderen Ort suchen.", "Check the connection or pick another place on the left.") : Sprache.t("Links eine Stadt suchen. Der Ort geht nur an open-meteo.com.", "Search a city on the left. The place is only sent to open-meteo.com.")
            }
            Knopf {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !Wetter.an || Wetter.fehler !== "" && !Wetter.unbekannt
                aktiv: true
                height: 38
                symbol: Wetter.an ? "refresh" : "cloud"
                text: Wetter.an ? Sprache.t("Nochmal", "Try again") : Sprache.t("Einschalten", "Turn on")
                onGedrueckt: if (Wetter.an)
                    Wetter.nochmal();
                else
                    Einstellungen.setze("wetter.an", true)
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: Wetter.da
        sourceComponent: Item {
            // Jetzt – auf dem lebendigen Himmel
            Karte {
                id: jetzt
                visible: !wurzel.sucht
                width: wurzel.linksB
                height: wurzel.jetztH
                Auftritt {
                    nummer: 0
                }
                WetterHimmel {
                    id: himmel
                    anchors.fill: parent
                    daten: wurzel.d
                    sonnePos: Qt.point(0.8, 0.4)
                }
                Item {
                    anchors.fill: parent
                    anchors.margins: 12
                    Knopf {
                        id: ortKnopf
                        height: 30
                        radius: 15
                        width: Math.min(implicitWidth, parent.width)
                        symbol: Wetter.ausZeitzone ? "schedule" : "location_on"
                        symbolGroesse: 16
                        text: wurzel.d.ort.length > 22 ? wurzel.d.ort.slice(0, 21) + "…" : wurzel.d.ort
                        Accessible.name: Sprache.t("Ort ändern", "Change the place")
                        onGedrueckt: wurzel.sucht = true
                    }
                    WetterSymbol {
                        anchors.right: parent.right
                        anchors.verticalCenter: zahl.verticalCenter
                        code: wurzel.d.code
                        tag: wurzel.d.tag
                        groesse: 92
                        phase: himmel.laeuft ? himmel.zeit : -1
                    }
                    Schrift {
                        id: zahl
                        x: 4
                        y: 42
                        text: wurzel.d.grad + "°"
                        groesse: 66
                        font.weight: Font.DemiBold
                        font.letterSpacing: -2
                    }
                    Schrift {
                        x: 5
                        y: 130
                        width: parent.width - 8
                        text: Wetter.wort(wurzel.d.code)
                        groesse: Optik.gross + 3
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        x: 5
                        y: 156
                        width: parent.width - 8
                        leise: true
                        text: Sprache.t("Gefühlt ", "Feels like ") + wurzel.d.gefuehlt + "°" + (wurzel.d.tage?.length ? "  ·  ↑ " + wurzel.d.tage[0].hoch + "°  ↓ " + wurzel.d.tage[0].tief + "°" : "")
                    }
                }
            }
            // Einzelheiten: vier Kacheln, darunter der Weg der Sonne
            Grid {
                id: einzeln
                visible: !wurzel.sucht
                readonly property bool mitRichtung: typeof wurzel.d.richtung === "number"
                readonly property int uv: Himmel.uvStufe(wurzel.d.uv)
                y: wurzel.jetztH + 10
                columns: 2
                spacing: 10
                // Der Pfeil zeigt, wohin der Wind weht; die Angabe sagt, woher er kommt.
                Kachel {
                    nummer: 2
                    symbol: "air"
                    pfeil: einzeln.mitRichtung
                    drehung: einzeln.mitRichtung ? wurzel.d.richtung + 180 : 0
                    titel: Sprache.t("Wind", "Wind") + (einzeln.mitRichtung ? Sprache.t(" aus ", " from ") + Himmel.windAus(wurzel.d.richtung, Sprache.deutsch) : "")
                    wert: wurzel.d.wind + " " + wurzel.d.windEinheit
                }
                // Mit Luftdaten steht hier die Luftqualität; die Feuchte steht dann in der Luft-Tafel.
                Kachel {
                    nummer: 3
                    symbol: wurzel.luft ? "airwave" : "humidity_percentage"
                    titel: wurzel.luft ? Sprache.t("Luft", "Air") : Sprache.t("Feuchte", "Humidity")
                    wert: wurzel.luft ? Wetter.luftWort(wurzel.luftStufe) : wurzel.d.feuchte + " %"
                    klickbar: wurzel.luft !== null
                    onGeklickt: wurzel.luftOffen = !wurzel.luftOffen
                    Rectangle {
                        visible: wurzel.luft !== null
                        x: 12
                        y: parent.height - 16
                        width: 22
                        height: 4
                        radius: 2
                        color: wurzel.stufenFarbe(wurzel.luftStufe)
                    }
                }
                // Fliegen Pollen, zeigt die Kachel sie; der Regen von heute steht auch in der Stundenkurve.
                Kachel {
                    readonly property bool pollen: wurzel.pollenStark !== null && wurzel.pollenStark[1] > 0
                    nummer: 4
                    symbol: pollen ? "local_florist" : "umbrella"
                    titel: pollen ? Sprache.t("Pollen", "Pollen") + " · " + Sprache.t(wurzel.pollenStark[0][1], wurzel.pollenStark[0][2]) : Sprache.t("Regen heute", "Rain today")
                    wert: pollen ? Wetter.pollenWort(wurzel.pollenStark[1]) : wurzel.d.regen + " %"
                    klickbar: pollen
                    onGeklickt: wurzel.luftOffen = !wurzel.luftOffen
                }
                Kachel {
                    nummer: 5
                    symbol: "wb_sunny"
                    titel: Sprache.t("UV-Index", "UV index")
                    wert: Math.round(wurzel.d.uv) + " · " + [Sprache.t("niedrig", "low"), Sprache.t("mäßig", "moderate"), Sprache.t("hoch", "high"), Sprache.t("sehr hoch", "very high"), Sprache.t("extrem", "extreme")][einzeln.uv]
                }
            }
            Karte {
                id: sonnenKarte
                visible: !wurzel.sucht
                y: einzeln.y + 2 * 76 + 20
                width: wurzel.linksB
                height: wurzel.height - y
                Auftritt {
                    nummer: 6
                }
                SonnenBogen {
                    anchors.fill: parent
                    anchors.topMargin: 6
                    daten: wurzel.d
                }
            }
            // 24 Stunden
            Karte {
                id: verlauf
                visible: !luftTafel.visible
                x: wurzel.linksB + 10
                width: parent.width - x
                height: wurzel.jetztH
                readonly property var hinweis: Himmel.hinweis(wurzel.d.stunden, WetterArt.art)
                Auftritt {
                    nummer: 1
                }
                // Was in den nächsten Stunden kommt, in einem Satz
                Row {
                    x: 16
                    y: 11
                    spacing: 6
                    visible: verlauf.hinweis !== null
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: verlauf.hinweis?.[2] ?? ""
                        groesse: 16
                        color: Optik.akzent
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: verlauf.hinweis ? Sprache.t(verlauf.hinweis[0], verlauf.hinweis[1]) : ""
                        groesse: Optik.klein
                        font.weight: Font.DemiBold
                    }
                }
                StundenKurve {
                    anchors.fill: parent
                    anchors.margins: 12
                    anchors.topMargin: 34
                    stunden: wurzel.d.stunden
                    regenFarbe: wurzel.kalt
                }
            }
            // 7 Tage
            Karte {
                id: woche
                visible: !luftTafel.visible
                readonly property real tief: Math.min(...wurzel.d.tage.map(t => t.tief))
                readonly property real hoch: Math.max(...wurzel.d.tage.map(t => t.hoch))
                x: verlauf.x
                y: wurzel.jetztH + 10
                width: verlauf.width
                height: parent.height - y
                Auftritt {
                    nummer: 3
                }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    Repeater {
                        model: wurzel.d.tage
                        Item {
                            id: tag
                            required property var modelData
                            required property int index
                            width: parent.width
                            height: 35
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 92
                                text: tag.index === 0 ? Sprache.t("Heute", "Today") : Sprache.gebiet.dayName(new Date(tag.modelData.datum + "T12:00").getDay(), Locale.LongFormat)
                                font.weight: tag.index === 0 ? Font.DemiBold : Font.Normal
                            }
                            WetterSymbol {
                                x: 96
                                anchors.verticalCenter: parent.verticalCenter
                                code: tag.modelData.code
                                groesse: 26
                                // Im vollen Stil bewegen sich auch die kleinen Symbole – im selben Bild wie der Himmel.
                                phase: himmel.laeuft && himmel.stufe === "voll" ? himmel.zeit + tag.index * 0.7 : -1
                            }
                            Schrift {
                                x: 126
                                width: 40
                                anchors.verticalCenter: parent.verticalCenter
                                text: tag.modelData.regen >= 10 ? tag.modelData.regen + " %" : ""
                                color: Optik.akzent
                                groesse: Optik.klein
                            }
                            Schrift {
                                x: 168
                                width: 34
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                text: tag.modelData.tief + "°"
                                leise: true
                                font.features: ({ tnum: 1 })
                            }
                            Rectangle {
                                id: bahn
                                readonly property real spanne: Math.max(1, woche.hoch - woche.tief)
                                x: 214
                                width: parent.width - x - 44
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: Optik.beruehrt
                                Rectangle {
                                    x: (tag.modelData.tief - woche.tief) / bahn.spanne * (bahn.width - 6)
                                    width: 6 + (tag.modelData.hoch - tag.modelData.tief) / bahn.spanne * (bahn.width - 6)
                                    height: 6
                                    radius: 3
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop {
                                            position: 0
                                            color: wurzel.farbe(tag.modelData.tief)
                                        }
                                        GradientStop {
                                            position: 0.5
                                            color: wurzel.farbe((tag.modelData.tief + tag.modelData.hoch) / 2)
                                        }
                                        GradientStop {
                                            position: 1
                                            color: wurzel.farbe(tag.modelData.hoch)
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: tag.index === 0
                                    x: Math.max(0, Math.min(1, (wurzel.d.grad - woche.tief) / bahn.spanne)) * (bahn.width - 6) - 2
                                    y: -2
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: Optik.text
                                    border.width: 2
                                    border.color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.5) : Qt.rgba(0, 0, 0, 0.35)
                                }
                            }
                            Schrift {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: tag.modelData.hoch + "°"
                                font.weight: Font.DemiBold
                                font.features: ({ tnum: 1 })
                            }
                        }
                    }
                }
            }
            // Luft und Pollen im Einzelnen, über Stunden und Woche gelegt
            Karte {
                id: luftTafel
                visible: wurzel.luftOffen && wurzel.luft !== null && !wurzel.sucht
                x: verlauf.x
                width: verlauf.width
                height: parent.height
                z: 3
                Keys.onEscapePressed: wurzel.luftOffen = false
                onVisibleChanged: if (visible)
                    forceActiveFocus()
                MouseArea {
                    anchors.fill: parent // Klicks gehen nicht an die Karten darunter
                }
                Schrift {
                    x: 20
                    y: 18
                    text: Sprache.t("Luft und Pollen", "Air and pollen")
                    groesse: Optik.gross + 3
                    font.weight: Font.DemiBold
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    flach: true
                    symbol: "close"
                    Accessible.name: Sprache.t("Schließen", "Close")
                    onGedrueckt: wurzel.luftOffen = false
                }
                Column {
                    x: 20
                    y: 56
                    width: parent.width - 40
                    spacing: 14
                    // Index als Skala 0 … 100+, mit Punkt an der Stelle von jetzt
                    Item {
                        width: parent.width
                        height: 58
                        Schrift {
                            id: aqiZahl
                            text: wurzel.luft ? Math.round(wurzel.luft.aqi) : ""
                            groesse: 34
                            font.weight: Font.DemiBold
                            font.features: ({ tnum: 1 })
                        }
                        Schrift {
                            anchors.left: aqiZahl.right
                            anchors.leftMargin: 10
                            anchors.baseline: aqiZahl.baseline
                            text: Wetter.luftWort(wurzel.luftStufe) + Sprache.t(" · Europäischer Luftqualitätsindex", " · European air quality index")
                            leise: true
                        }
                        Rectangle {
                            id: skala
                            y: 48
                            width: parent.width
                            height: 6
                            radius: 3
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: wurzel.stufenFarbe(0) }
                                GradientStop { position: 0.3; color: wurzel.stufenFarbe(1) }
                                GradientStop { position: 0.5; color: wurzel.stufenFarbe(2) }
                                GradientStop { position: 0.7; color: wurzel.stufenFarbe(3) }
                                GradientStop { position: 0.9; color: wurzel.stufenFarbe(4) }
                                GradientStop { position: 1; color: wurzel.stufenFarbe(5) }
                            }
                            Rectangle {
                                x: Math.max(0, Math.min(1, (wurzel.luft?.aqi ?? 0) / 100)) * (skala.width - 10)
                                y: -2
                                width: 10
                                height: 10
                                radius: 5
                                color: Optik.text
                                border.width: 2
                                border.color: Qt.rgba(0, 0, 0, 0.4)
                            }
                        }
                    }
                    // Schadstoffe und Feuchte
                    Grid {
                        width: parent.width
                        columns: 5
                        readonly property var werte: wurzel.luft ? [["PM2,5", "PM2.5", wurzel.luft.pm25, " µg/m³"], ["PM10", "PM10", wurzel.luft.pm10, " µg/m³"], ["Ozon", "Ozone", wurzel.luft.o3, " µg/m³"], ["NO₂", "NO₂", wurzel.luft.no2, " µg/m³"], ["Feuchte", "Humidity", wurzel.d.feuchte, " %"]] : []
                        Repeater {
                            model: parent.werte
                            Column {
                                required property var modelData
                                width: (luftTafel.width - 40) / 5
                                Schrift {
                                    text: Sprache.t(modelData[0], modelData[1])
                                    leise: true
                                    groesse: Optik.klein
                                }
                                Schrift {
                                    text: modelData[2] === null ? "–" : Number(modelData[2]).toLocaleString(Sprache.gebiet, "f", 0) + modelData[3]
                                    font.weight: Font.DemiBold
                                    font.features: ({ tnum: 1 })
                                }
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Optik.linie
                    }
                    Schrift {
                        text: Sprache.t("Pollen heute", "Pollen today")
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        visible: wurzel.pollenStark === null
                        width: parent.width
                        wrapMode: Text.Wrap
                        leise: true
                        text: Sprache.t("Für diesen Ort gibt es keine Pollenvorhersage (nur in Europa).", "There is no pollen forecast for this place (Europe only).")
                    }
                    Grid {
                        visible: wurzel.pollenStark !== null
                        width: parent.width
                        columns: 2
                        columnSpacing: 24
                        rowSpacing: 10
                        Repeater {
                            model: Wetter.pollenArten
                            Item {
                                id: pz
                                required property var modelData
                                readonly property var wert: wurzel.luft?.pollen?.[modelData[0]] ?? null
                                readonly property int stufe: Wetter.pollenStufe(modelData[0], wert)
                                width: (luftTafel.width - 40 - 24) / 2
                                height: 22
                                Schrift {
                                    width: 84
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Sprache.t(pz.modelData[1], pz.modelData[2])
                                }
                                Row {
                                    x: 88
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Repeater {
                                        model: 4
                                        Rectangle {
                                            required property int index
                                            width: 18
                                            height: 6
                                            radius: 3
                                            color: index < pz.stufe ? wurzel.stufenFarbe(pz.stufe) : Optik.beruehrt
                                        }
                                    }
                                }
                                Schrift {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: pz.wert === null ? "–" : Wetter.pollenWort(pz.stufe)
                                    leise: pz.stufe === 0
                                    groesse: Optik.klein
                                }
                            }
                        }
                    }
                }
                Schrift {
                    x: 20
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 14
                    text: Sprache.t("Quelle: open-meteo.com (CAMS). Pollen als Höchstwert der nächsten 24 Stunden.", "Source: open-meteo.com (CAMS). Pollen as the highest value of the next 24 hours.")
                    leise: true
                    groesse: Optik.klein - 1
                }
            }
            // Alte Daten, weil der Dienst gerade nicht antwortet
            Knopf {
                visible: Wetter.fehler !== "" && !wurzel.sucht
                anchors.right: jetzt.right
                anchors.top: jetzt.top
                anchors.margins: 12
                height: 30
                radius: 15
                symbol: "refresh"
                symbolGroesse: 16
                Accessible.name: Wetter.fehler + ". " + Sprache.t("Nochmal", "Try again")
                text: Sprache.t("Stand ", "As of ") + new Date(wurzel.d.zeit).toLocaleString(Sprache.gebiet, Date.now() - wurzel.d.zeit < 64800000 ? "HH:mm" : "ddd HH:mm")
                onGedrueckt: Wetter.nochmal()
            }
        }
    }
}
