import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Datum eintippen (TT.MM.JJJJ) oder im kleinen Monatskalender wählen. Der Text bleibt wie bei Feld.
Feld {
    id: wurzel

    property bool leerErlaubt: true // „Leeren“ im Kalender, für freiwillige Felder

    function _datum() {
        const m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(text.trim());
        return m ? new Date(+m[3], +m[2] - 1, +m[1]) : null;
    }
    function _text(d) {
        return String(d.getDate()).padStart(2, "0") + "." + String(d.getMonth() + 1).padStart(2, "0") + "." + d.getFullYear();
    }
    function _nimm(d) {
        text = d ? _text(d) : "";
        geaendert(text);
        kalender.close();
    }

    hinweis: Sprache.t("TT.MM.JJJJ", "DD.MM.YYYY")

    Knopf {
        anchors.right: parent.right
        anchors.rightMargin: 3
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 3
        width: 30
        height: 30
        flach: true
        symbol: "calendar_month"
        symbolGroesse: 17
        Accessible.name: Sprache.t("Kalender öffnen", "Open calendar")
        onGedrueckt: {
            const d = wurzel._datum() ?? new Date();
            kalender.jahr = d.getFullYear();
            kalender.monat = d.getMonth();
            kalender.open();
        }
    }
    Popup {
        id: kalender

        property int jahr: 2026
        property int monat: 0
        readonly property date gewaehlt: wurzel._datum() ?? new Date(0)
        readonly property date heute: new Date()
        // Montag zuerst: 42 Tage ab dem Montag vor dem Monatsersten.
        readonly property var tage: {
            const erster = new Date(jahr, monat, 1), versatz = (erster.getDay() + 6) % 7, l = [];
            for (let i = 0; i < 42; i++)
                l.push(new Date(jahr, monat, 1 - versatz + i));
            return l;
        }
        function blaettern(n) {
            const d = new Date(jahr, monat + n, 1);
            jahr = d.getFullYear();
            monat = d.getMonth();
        }

        y: wurzel.height + 4
        x: Math.max(0, wurzel.width - width)
        width: 280
        padding: 12
        margins: 8 // bleibt im Fenster: unten zu eng, dann darüber
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            radius: Math.min(16, Optik.rundung)
            color: Optik.grund
            border.width: 1
            border.color: Optik.linie
        }
        contentItem: ColumnLayout {
            spacing: 8
            RowLayout {
                Schrift {
                    Layout.fillWidth: true
                    text: new Date(kalender.jahr, kalender.monat, 1).toLocaleDateString(Sprache.gebiet, "MMMM yyyy")
                    font.weight: Font.DemiBold
                }
                Knopf {
                    flach: true
                    symbol: "chevron_left"
                    Accessible.name: Sprache.t("Voriger Monat", "Previous month")
                    onGedrueckt: kalender.blaettern(-1)
                }
                Knopf {
                    flach: true
                    symbol: "chevron_right"
                    Accessible.name: Sprache.t("Nächster Monat", "Next month")
                    onGedrueckt: kalender.blaettern(1)
                }
            }
            Grid {
                Layout.fillWidth: true
                columns: 7
                Repeater {
                    model: Sprache.deutsch ? ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"] : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                    Schrift {
                        required property string modelData
                        width: 36
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        leise: true
                        groesse: Optik.klein
                    }
                }
                Repeater {
                    model: kalender.tage
                    Rectangle {
                        id: tag
                        required property var modelData
                        readonly property bool imMonat: modelData.getMonth() === kalender.monat
                        readonly property bool istGewaehlt: modelData.toDateString() === kalender.gewaehlt.toDateString()
                        readonly property bool istHeute: modelData.toDateString() === kalender.heute.toDateString()
                        width: 36
                        height: 32
                        radius: 16
                        color: istGewaehlt ? Optik.akzent : tagMaus.containsMouse ? Optik.beruehrt : "transparent"
                        border.width: istHeute && !istGewaehlt ? 1 : 0
                        border.color: Optik.akzent
                        Schrift {
                            anchors.centerIn: parent
                            text: tag.modelData.getDate()
                            color: tag.istGewaehlt ? Optik.aufAkzent : tag.imMonat ? Optik.text : Optik.leise
                            opacity: tag.imMonat || tag.istGewaehlt ? 1 : 0.6
                        }
                        MouseArea {
                            id: tagMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: wurzel._nimm(tag.modelData)
                        }
                    }
                }
            }
            RowLayout {
                Knopf {
                    visible: wurzel.leerErlaubt && wurzel.text !== ""
                    flach: true
                    text: Sprache.t("Leeren", "Clear")
                    onGedrueckt: wurzel._nimm(null)
                }
                Item {
                    Layout.fillWidth: true
                }
                Knopf {
                    text: Sprache.t("Heute", "Today")
                    onGedrueckt: wurzel._nimm(new Date())
                }
            }
        }
    }
}
