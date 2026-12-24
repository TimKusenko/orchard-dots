import QtQuick
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad
import "Farbe.js" as Farbe

// „Ordner anpassen": Farbe und Symbol eines Ordners. Jede Wahl gilt sofort, „Zurücksetzen" nimmt beides zurück.
Blatt {
    id: wurzel

    property string pfad: ""
    property string farbe: ""
    property string symbol: ""
    signal geaendert

    titel: Sprache.t("Ordner anpassen", "Customize folder")
    breite: 460

    function zeige(p, e) {
        pfad = p;
        farbe = e?.farbe ?? "";
        symbol = e?.symbol ?? "";
        auf();
    }
    function setze(feld, wert) {
        if (feld === "farbe")
            farbe = wert;
        else
            symbol = wert;
        ruf.rufe(["orchard-dateien", "anpassen", "-"], Pfad.json({ pfad: pfad, [feld]: wert }));
    }
    Ruf {
        id: ruf
        reihe: true
        onFertig: wurzel.geaendert()
    }

    // Vorschau: der Ordner, wie er gleich aussieht
    Item {
        width: parent.width
        height: 96
        Ordnerbild {
            anchors.centerIn: parent
            groesse: 84
            farbe: Farbe.farbe(wurzel.farbe, Optik.akzent, Optik.dunkel)
            symbol: wurzel.symbol
        }
    }
    Schrift {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: Pfad.zeige(Pfad.name(wurzel.pfad))
        font.weight: Font.DemiBold
    }
    Schrift {
        text: Sprache.t("Farbe", "Colour")
        leise: true
        groesse: Optik.klein
    }
    Flow {
        width: parent.width
        spacing: 10
        Repeater {
            model: Farbe.namen
            Rectangle {
                id: punkt
                required property string modelData
                readonly property bool an: (wurzel.farbe === "" ? "akzent" : wurzel.farbe) === modelData
                width: 30
                height: 30
                radius: 15
                color: Farbe.farbe(modelData, Optik.akzent, Optik.dunkel)
                border.width: an ? 3 : 0
                border.color: Optik.text
                Accessible.role: Accessible.RadioButton
                Accessible.name: Sprache.t(Farbe.de(modelData), Farbe.en(modelData))
                Accessible.checked: an
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.setze("farbe", punkt.modelData === "akzent" ? "" : punkt.modelData)
                }
            }
        }
    }
    Schrift {
        text: Sprache.t("Symbol", "Symbol")
        leise: true
        groesse: Optik.klein
    }
    Grid {
        width: parent.width
        columns: Math.max(1, Math.floor(width / 44))
        spacing: 4
        Repeater {
            model: Farbe.symbole
            Rectangle {
                id: wahl
                required property string modelData
                readonly property bool an: (wurzel.symbol === "" ? "folder" : wurzel.symbol) === modelData
                width: 40
                height: 40
                radius: 10
                color: an ? Qt.alpha(Optik.akzent, 0.25) : maus.containsMouse ? Optik.beruehrt : "transparent"
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData
                Accessible.checked: an
                Symbol {
                    anchors.centerIn: parent
                    name: wahl.modelData
                    groesse: 22
                    color: wahl.an ? Optik.akzent : Optik.text
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.setze("symbol", wahl.modelData === "folder" ? "" : wahl.modelData)
                }
            }
        }
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Knopf {
            visible: wurzel.farbe !== "" || wurzel.symbol !== ""
            text: Sprache.t("Zurücksetzen", "Reset")
            onGedrueckt: {
                wurzel.farbe = "";
                wurzel.symbol = "";
                ruf.rufe(["orchard-dateien", "anpassen", "-"], Pfad.json({ pfad: wurzel.pfad, farbe: "", symbol: "" }));
            }
        }
        Knopf {
            text: Sprache.t("Fertig", "Done")
            aktiv: true
            onGedrueckt: wurzel.zu()
        }
    }
}
