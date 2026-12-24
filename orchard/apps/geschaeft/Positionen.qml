import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Positionen bearbeiten. Gerechnet wird nur in orchard-geschaeft, hier wird das Ergebnis gezeigt.
ColumnLayout {
    id: wurzel

    property var start: []
    property bool kleinunternehmer: false
    property var ergebnis: null
    readonly property bool ohneSteuer: ergebnis !== null && !kleinunternehmer && ergebnis.saetze.some(s => s.satz === 0 && s.netto_cent !== 0)

    function werte() {
        const l = [];
        for (let i = 0; i < liste.count; i++) {
            const p = liste.get(i);
            l.push({ text: p.inhalt, einheit: p.einheit, menge: p.menge, preis: p.preis, satz: p.satz });
        }
        return l;
    }
    function dazu(p) {
        liste.append({ inhalt: p.text ?? "", einheit: p.einheit ?? "", menge: p.menge ?? "1", preis: p.preis ?? "", satz: p.satz ?? 19 });
        warte.restart();
    }
    spacing: 8
    onKleinunternehmerChanged: warte.restart()
    Component.onCompleted: {
        for (const p of start)
            dazu(p);
        if (start.length === 0)
            dazu({});
    }

    ListModel {
        id: liste
    }
    Timer {
        id: warte
        interval: 250
        onTriggered: ruf.rufe(Geschaeft.befehl("rechne"), JSON.stringify({ positionen: wurzel.werte(), kleinunternehmer: wurzel.kleinunternehmer }))
    }
    Ruf {
        id: ruf
        onZeile: o => wurzel.ergebnis = o
    }

    Repeater {
        model: liste
        Karte {
            id: karte
            required property int index
            required property string inhalt
            required property string einheit
            required property string menge
            required property string preis
            required property int satz
            readonly property var fehler: wurzel.ergebnis?.fehler_zeilen[index] ?? null
            Layout.fillWidth: true
            implicitHeight: zeilen.implicitHeight + 24
            function setze(feld, neu) {
                liste.setProperty(index, feld, neu);
                warte.restart();
            }
            ColumnLayout {
                id: zeilen
                x: 12
                y: 12
                width: parent.width - 24
                spacing: 8
                RowLayout {
                    spacing: 8
                    Feld {
                        mehrzeilig: true
                        titel: Sprache.t("Position %1", "Item %1").arg(karte.index + 1)
                        hinweis: Sprache.t("Was wurde geleistet oder geliefert?", "What was done or delivered?")
                        text: karte.inhalt
                        onGeaendert: neu => karte.setze("inhalt", neu)
                    }
                    Knopf {
                        symbol: "delete"
                        flach: true
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 20
                        Accessible.name: Sprache.t("Position entfernen", "Remove item")
                        onGedrueckt: {
                            liste.remove(karte.index);
                            warte.restart();
                        }
                    }
                }
                RowLayout {
                    spacing: 8
                    Feld {
                        Layout.preferredWidth: 80
                        titel: Sprache.t("Menge", "Quantity")
                        rechts: true
                        text: karte.menge
                        onGeaendert: neu => karte.setze("menge", neu)
                    }
                    Feld {
                        Layout.preferredWidth: 90
                        titel: Sprache.t("Einheit", "Unit")
                        hinweis: Sprache.t("Std.", "hrs")
                        text: karte.einheit
                        onGeaendert: neu => karte.setze("einheit", neu)
                    }
                    Feld {
                        Layout.preferredWidth: 120
                        titel: Sprache.t("Einzelpreis netto", "Unit price net")
                        hinweis: "0,00"
                        rechts: true
                        text: karte.preis
                        onGeaendert: neu => karte.setze("preis", neu)
                    }
                    ColumnLayout {
                        visible: !wurzel.kleinunternehmer
                        spacing: 5
                        Schrift {
                            text: Sprache.t("Steuer", "Tax")
                            leise: true
                            groesse: Optik.klein
                        }
                        Knopf {
                            implicitHeight: 36
                            implicitWidth: 62
                            text: karte.satz + " %"
                            Accessible.description: Sprache.t("Wechselt zwischen 19, 7 und 0 Prozent", "Switches between 19, 7 and 0 percent")
                            onGedrueckt: karte.setze("satz", karte.satz === 19 ? 7 : karte.satz === 7 ? 0 : 19)
                        }
                    }
                    // Summe der Position, beschriftet wie die anderen Felder.
                    ColumnLayout {
                        Layout.minimumWidth: 90
                        Layout.alignment: Qt.AlignBottom
                        spacing: 5
                        Schrift {
                            Layout.alignment: Qt.AlignRight
                            text: Sprache.t("Summe", "Total")
                            leise: true
                            groesse: Optik.klein
                        }
                        Schrift {
                            Layout.alignment: Qt.AlignRight
                            Layout.preferredHeight: 36
                            verticalAlignment: Text.AlignVCenter
                            text: karte.fehler || !wurzel.ergebnis || wurzel.ergebnis.zeilen[karte.index] === undefined ? Geschaeft.geld(0) : Geschaeft.geld(wurzel.ergebnis.zeilen[karte.index])
                            leise: karte.fehler !== null || !wurzel.ergebnis || wurzel.ergebnis.zeilen[karte.index] === undefined
                            font.weight: Font.DemiBold
                        }
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    visible: karte.fehler !== null && karte.preis !== ""
                    text: karte.fehler ? (Sprache.deutsch ? karte.fehler.de : karte.fehler.en) : ""
                    color: Optik.warnung
                    groesse: Optik.klein
                    wrapMode: Text.Wrap
                }
            }
        }
    }
    Knopf {
        symbol: "add"
        text: Sprache.t("Position", "Item")
        onGedrueckt: wurzel.dazu({})
    }
    Summen {
        visible: wurzel.ergebnis !== null
        s: wurzel.ergebnis
        kleinunternehmer: wurzel.kleinunternehmer
    }
}
