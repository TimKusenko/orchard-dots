import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Datum; neben der gestapelten Uhr ebenfalls gestapelt: Tag groß, Wochentag und Monat klein.
Baustein {
    id: wurzel

    readonly property bool gestapelt: Teile.wert("uhrStil") === "gestapelt"
    readonly property string form: ({
            kurz: Sprache.deutsch ? "ddd d. MMM" : "ddd d MMM",
            lang: Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM",
            zahlen: Sprache.deutsch ? "dd.MM.yyyy" : "dd/MM/yyyy",
            iso: "yyyy-MM-dd"
        })[Teile.wert("datumFormat")] ?? "ddd d. MMM"
    function zeit(f) {
        return uhr.date.toLocaleString(Sprache.gebiet, f);
    }

    mitGrund: false
    info: "Uhr"
    name: zeit("dddd, d. MMMM")
    wunsch: Math.ceil(gestapelt ? stapel.width : zeile.implicitWidth) + (leiste.form === "pillen" ? 2 * polster : 10)
    mindest: wunsch
    onGedrueckt: leiste.geh("uebersicht")

    SystemClock {
        id: uhr
        precision: SystemClock.Hours
    }
    Schrift {
        id: zeile
        visible: !wurzel.gestapelt
        anchors.centerIn: parent
        text: wurzel.zeit(wurzel.form)
        color: wurzel.leiste.text
        font.weight: Font.Medium
        font.features: ({ tnum: 1 })
    }
    Row {
        id: stapel
        visible: wurzel.gestapelt
        anchors.centerIn: parent
        spacing: 4
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.zeit("d")
            color: wurzel.leiste.text
            groesse: Math.round(wurzel.hoehe * 0.62)
            font.weight: Font.Bold
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: -1
            Repeater {
                model: ["ddd", "MMM"]
                Schrift {
                    required property string modelData
                    text: wurzel.zeit(modelData).replace(".", "").toUpperCase()
                    groesse: Math.max(8, Math.round(wurzel.hoehe * 0.32))
                    font.weight: Font.Bold
                    color: modelData === "MMM" ? wurzel.leiste.leise : wurzel.leiste.text
                }
            }
        }
    }
}
