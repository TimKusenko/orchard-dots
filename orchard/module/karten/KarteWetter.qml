import QtQuick
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine

// Wetter klein. „knapp": nur Symbol, Zahl und Wort (Kachel im Dashboard).
// Dahinter der lebendige Himmel. Auf dem Schreibtisch (Widgets.qml setzt aufSchreibtisch) bewegt er sich nur
// kurz, wenn die Arbeitsfläche frei wird, und solange die Maus darüber ist – sonst steht er als Bild,
// damit im Leerlauf nichts dauernd neu gezeichnet wird.
Item {
    id: wurzel
    property bool knapp: false
    property bool aufSchreibtisch: false
    readonly property var d: Wetter.daten
    readonly property bool schreibtischFrei: Hypr.fensterBekannt && Hypr.fensterAuf(Hypr.fokusFlaeche).length === 0
    onSchreibtischFreiChanged: if (schreibtischFrei)
        kurz.restart()
    Component.onCompleted: Wetter.gebraucht++
    Component.onDestruction: Wetter.gebraucht--

    WetterHimmel {
        id: himmel
        anchors.fill: parent
        visible: Wetter.da
        daten: wurzel.d
        // Auf dem Schreibtisch liegt die Karte vergrößert auf einer Fläche mit größerer Rundung.
        rund: wurzel.aufSchreibtisch ? Optik.rundung / Math.max(0.1, wurzel.parent?.scale ?? 1) : Optik.kartenRundung
        sonnePos: wurzel.knapp ? Qt.point(0.2, 0.42) : Qt.point(0.12, 0.2)
        bewegt: !wurzel.aufSchreibtisch || kurz.running || zeiger.hovered
    }
    Timer {
        id: kurz
        interval: 20000
        running: wurzel.aufSchreibtisch && wurzel.schreibtischFrei
    }
    HoverHandler {
        id: zeiger
        enabled: wurzel.aufSchreibtisch
    }

    Row {
        visible: !Wetter.da
        anchors.centerIn: parent
        spacing: 10
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: !Wetter.an ? "cloud_off" : Wetter.laedt ? "cloud_sync" : "location_on"
            groesse: 30
            color: Optik.akzent
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, wurzel.width - 72)
            wrapMode: Text.Wrap
            maximumLineCount: 3
            leise: true
            text: !Wetter.an ? Sprache.t("Wetter ist aus", "Weather is off") : Wetter.laedt ? Sprache.t("Wird geholt …", "Loading …") : Wetter.fehler !== "" ? Wetter.fehler : Sprache.t("Ort wählen", "Choose a place")
        }
    }
    TapHandler {
        enabled: !wurzel.knapp
        onTapped: if (Wetter.an && Wetter.fehler !== "")
            Wetter.nochmal();
        else
            Flaechen.oeffne("uebersicht", "wetter")
    }

    Row {
        visible: Wetter.da && wurzel.knapp
        anchors.centerIn: parent
        spacing: 14
        WetterSymbol {
            anchors.verticalCenter: parent.verticalCenter
            code: Wetter.da ? wurzel.d.code : 0
            tag: Wetter.da ? wurzel.d.tag : true
            groesse: 62
            phase: himmel.laeuft ? himmel.zeit : -1
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Schrift {
                text: Wetter.da ? wurzel.d.grad + "°" : ""
                groesse: 34
                font.weight: Font.DemiBold
            }
            Schrift {
                width: Math.min(implicitWidth, wurzel.width - 100)
                text: Wetter.da ? Wetter.wort(wurzel.d.code) : ""
                groesse: Optik.klein + 1
            }
            Schrift {
                width: Math.min(implicitWidth, wurzel.width - 100)
                text: Wetter.da ? wurzel.d.ort : ""
                elide: Text.ElideRight
                leise: true
                groesse: Optik.klein
            }
        }
    }

    // Karte: oben jetzt, darunter die nächsten Stunden in gleich breiten Spalten.
    Item {
        visible: Wetter.da && !wurzel.knapp
        anchors.fill: parent
        anchors.margins: 12
        anchors.topMargin: 10
        WetterSymbol {
            id: bild
            code: Wetter.da ? wurzel.d.code : 0
            tag: Wetter.da ? wurzel.d.tag : true
            groesse: 38
            phase: himmel.laeuft ? himmel.zeit : -1
        }
        Schrift {
            id: jetzt
            anchors.left: bild.right
            anchors.leftMargin: 6
            anchors.verticalCenter: bild.verticalCenter
            text: Wetter.da ? wurzel.d.grad + "°" : ""
            groesse: 30
            font.weight: Font.DemiBold
        }
        Column {
            anchors {
                left: jetzt.right
                right: parent.right
                leftMargin: 10
                verticalCenter: bild.verticalCenter
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                text: Wetter.da ? wurzel.d.ort : ""
                elide: Text.ElideRight
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                text: !Wetter.da ? "" : Wetter.wort(wurzel.d.code) + (wurzel.d.tage?.length ? "  ↑ " + wurzel.d.tage[0].hoch + "°  ↓ " + wurzel.d.tage[0].tief + "°" : "")
                elide: Text.ElideRight
                leise: true
                groesse: Optik.klein
            }
        }
        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            Repeater {
                model: Wetter.da ? wurzel.d.stunden.filter((s, i) => i > 0 && i % 3 === 0).slice(0, 5) : []
                Column {
                    id: stunde
                    required property var modelData
                    width: parent.width / 5
                    spacing: 1
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stunde.modelData.uhr + Sprache.t(" Uhr", ":00")
                        leise: true
                        groesse: Optik.klein - 1
                    }
                    WetterSymbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        code: stunde.modelData.code
                        tag: stunde.modelData.tag
                        groesse: 20
                    }
                    Schrift {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stunde.modelData.grad + "°"
                        groesse: Optik.klein
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
