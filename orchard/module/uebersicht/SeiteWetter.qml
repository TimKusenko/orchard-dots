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
    readonly property var d: Wetter.daten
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
        width: (wurzel.linksB - 10) / 2
        height: 76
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
                Kachel {
                    nummer: 3
                    symbol: "humidity_percentage"
                    titel: Sprache.t("Feuchte", "Humidity")
                    wert: wurzel.d.feuchte + " %"
                }
                Kachel {
                    nummer: 4
                    symbol: "umbrella"
                    titel: Sprache.t("Regen heute", "Rain today")
                    wert: wurzel.d.regen + " %"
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
