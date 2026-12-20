import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Ein Wartungslauf: live mitlesen oder später nachschlagen. Schließen bricht den Lauf nicht ab.
Item {
    id: wurzel

    property int nr: 0
    property var system: ({})
    property var lauf: null
    property string schritt: ""
    readonly property bool laeuft: lauf === null
    signal zurueckGewaehlt
    signal rueckweg(int bezug)

    onNrChanged: folge()
    Component.onCompleted: folge()
    function folge() {
        if (nr <= 0)
            return;
        lauf = null;
        ausgabe.text = "";
        ruf.rufe(Geschaeft.befehl("lauf-folgen"), JSON.stringify({ id: nr }));
    }
    Ruf {
        id: ruf
        onZeile: o => {
            if (o.schritt !== undefined)
                wurzel.schritt = o.schritt;
            else if (o.ausgabe !== undefined) {
                ausgabe.insert(ausgabe.length, o.ausgabe);
                if (ausgabe.length > 200000)
                    ausgabe.remove(0, ausgabe.length - 150000);
            } else if (o.fertig !== undefined) {
                wurzel.lauf = o.fertig;
                ausgabe.text = o.fertig.ausgabe;
                Geschaeft.stand++;
            }
        }
        onFertig: (code, text) => {
            if (code !== 0 && text !== "")
                Geschaeft.melde(text, false);
        }
    }

    Kopf {
        id: kopf
        x: 24
        y: 18
        width: parent.width - 48
        titel: wurzel.system.name ?? ""
        zurueck: true
        onZurueckGewaehlt: wurzel.zurueckGewaehlt()
        Knopf {
            visible: wurzel.laeuft
            symbol: "stop_circle"
            text: Sprache.t("Abbrechen …", "Stop …")
            onGedrueckt: Geschaeft.frage(Sprache.t("Lauf abbrechen?", "Stop this run?"), Sprache.t("Mitten im Update kann das System in einem halben Zustand stehen bleiben. Der Lauf wird als „unklar, bitte prüfen“ gespeichert.", "In the middle of an update the system may be left half-finished. The run is saved as “unclear, please check”."), Sprache.t("Trotzdem abbrechen", "Stop anyway"), true, () => Geschaeft.tue("lauf-abbrechen", { id: wurzel.nr }))
        }
        Knopf {
            visible: !wurzel.laeuft && wurzel.lauf.erledigt === null && ["unklar", "update_fehler", "pruefung_fehler", "rueckweg_fehler"].indexOf(wurzel.lauf.status) >= 0 && (wurzel.system.rueckweg ?? "") !== ""
            symbol: "undo"
            text: Sprache.t("Rückweg …", "Roll back …")
            farbe: Optik.warnung
            onGedrueckt: wurzel.rueckweg(wurzel.nr)
        }
    }
    ColumnLayout {
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: 24
            topMargin: 14
            bottomMargin: 18
        }
        spacing: 12
        Flow {
            Layout.fillWidth: true
            spacing: 14
            Marke {
                zustand: wurzel.laeuft ? "laeuft" : wurzel.lauf.status
            }
            Schrift {
                height: 22
                visible: wurzel.laeuft
                text: Geschaeft.name(wurzel.schritt) + " …"
                leise: true
            }
            Repeater {
                model: wurzel.lauf?.schritte ?? []
                Row {
                    required property var modelData
                    height: 22
                    spacing: 4
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: parent.modelData.ok ? "check_circle" : "cancel"
                        color: parent.modelData.ok ? Optik.gut : Optik.warnung
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Geschaeft.name(parent.modelData.name) + " · " + parent.modelData.sekunden + " s"
                    }
                }
            }
        }
        Karte {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Flickable {
                id: sicht
                anchors.fill: parent
                anchors.margins: 12
                clip: true
                contentHeight: ausgabe.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                // Ganz unten mitlaufen, außer der Nutzer hat hochgescrollt.
                property bool folgen: true
                onMovementEnded: folgen = atYEnd
                onContentHeightChanged: if (folgen)
                    contentY = Math.max(0, contentHeight - height)
                TextEdit {
                    id: ausgabe
                    width: sicht.width
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.WrapAnywhere
                    color: Optik.text
                    selectionColor: Optik.akzent
                    selectedTextColor: Optik.aufAkzent
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Optik.gross - 1
                    Accessible.name: Sprache.t("Ausgabe", "Output")
                }
            }
        }
        RowLayout {
            visible: !wurzel.laeuft
            spacing: 10
            Feld {
                id: bemerkung
                titel: Sprache.t("Bemerkung für den Kunden (freiwillig)", "Note for the customer (optional)")
            }
            Knopf {
                Layout.alignment: Qt.AlignBottom
                implicitHeight: 36
                symbol: "picture_as_pdf"
                text: Sprache.t("Wartungsbericht", "Maintenance report")
                onGedrueckt: Geschaeft.hole("bericht", { id: wurzel.nr, bemerkung: bemerkung.text, oeffnen: true }, o => Geschaeft.melde(Sprache.t("Gespeichert: ", "Saved: ") + o.pfad, true))
            }
        }
    }
}
