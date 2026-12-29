import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Rechnen.js" as Rechnen

// Was schon gerechnet wurde, nach Tagen. Ein Klick nimmt das Ergebnis in die Rechnung; beim Überfahren
// erscheinen Bearbeiten (die Rechnung zurück ins Feld), Kopieren und Entfernen – nur für die eine Zeile.
Karte {
    id: wurzel

    property var liste: []
    property bool tausender: true
    property int nachkomma: -1
    signal gewaehlt(string a, real e)
    signal bearbeiten(string a)
    signal entfernen(int i)
    signal leeren

    radius: Optik.kartenRundung + 4

    function tag(z) {
        if (!z)
            return Sprache.t("Früher", "Earlier");
        const d = new Date(z), h = new Date();
        const tage = Math.round((new Date(h.getFullYear(), h.getMonth(), h.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000);
        return tage === 0 ? Sprache.t("Heute", "Today") : tage === 1 ? Sprache.t("Gestern", "Yesterday") : d.toLocaleDateString(Sprache.gebiet, "d. MMMM yyyy");
    }
    function ergebnis(x) {
        return x.t !== undefined ? x.t : Rechnen.zeige(x.e, Sprache.deutsch, tausender, nachkomma);
    }

    Schrift {
        id: titel
        x: 18
        y: 14
        text: Sprache.t("Verlauf", "History")
        stufe: "ueberschrift"
    }
    Schrift {
        anchors.left: titel.right
        anchors.leftMargin: 8
        anchors.baseline: titel.baseline
        visible: wurzel.liste.length > 0
        stufe: "klein"
        text: wurzel.liste.length
    }
    Knopf {
        visible: wurzel.liste.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: titel.verticalCenter
        flach: true
        symbol: "delete_sweep"
        Accessible.name: Sprache.t("Verlauf leeren", "Clear history")
        onGedrueckt: wurzel.leeren()
    }
    Leer {
        anchors.centerIn: parent
        visible: wurzel.liste.length === 0
        symbol: "history"
        titel: Sprache.t("Noch nichts gerechnet", "Nothing calculated yet")
        text: Sprache.t("Ergebnisse erscheinen hier. Mit ↑ holst du frühere Rechnungen zurück ins Feld.", "Results appear here. Press ↑ to bring earlier calculations back.")
    }
    ListView {
        id: liste
        anchors {
            fill: parent
            topMargin: 48
            leftMargin: 8
            rightMargin: 8
            bottomMargin: 8
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.liste
        delegate: Item {
            id: zeile
            required property var modelData
            required property int index
            readonly property string tagName: wurzel.tag(modelData.z)
            readonly property bool neuerTag: index === 0 || wurzel.tag(wurzel.liste[index - 1]?.z) !== tagName
            width: ListView.view.width
            height: 60 + (neuerTag ? 28 : 0)
            Schrift {
                visible: zeile.neuerTag
                x: 12
                y: 6
                stufe: "abschnitt"
                text: zeile.tagName
            }
            Item {
                id: inhalt
                y: zeile.neuerTag ? 28 : 0
                width: parent.width
                height: 60
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: Optik.kartenRundung
                    color: ueber.hovered ? Optik.beruehrt : "transparent"
                }
                HoverHandler {
                    id: ueber
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => m.button === Qt.RightButton ? wurzel.bearbeiten(zeile.modelData.a) : wurzel.gewaehlt(zeile.modelData.a, zeile.modelData.e)
                }
                Schrift {
                    x: 12 + (aktionen.item ? aktionen.width + 6 : 0) // rechte Kante bleibt stehen
                    y: 8
                    width: parent.width - 12 - x
                    horizontalAlignment: Text.AlignRight
                    text: Rechnen.schoen(zeile.modelData.a) + " ="
                    stufe: "klein"
                    elide: Text.ElideLeft
                }
                Schrift {
                    x: 12 + (aktionen.item ? aktionen.width + 6 : 0) // rechte Kante bleibt stehen
                    y: 28
                    width: parent.width - 12 - x
                    horizontalAlignment: Text.AlignRight
                    text: wurzel.ergebnis(zeile.modelData)
                    stufe: "ueberschrift"
                    font.features: ({ tnum: 1 })
                    elide: Text.ElideLeft
                }
                // Aktionen nur für die Zeile unter der Maus – sonst kosten sie nichts
                Loader {
                    id: aktionen
                    active: ueber.hovered
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: Row {
                        spacing: 2
                        Knopf {
                            flach: true
                            symbol: "edit"
                            implicitHeight: 30
                            Accessible.name: Sprache.t("Rechnung bearbeiten", "Edit calculation")
                            onGedrueckt: wurzel.bearbeiten(zeile.modelData.a)
                        }
                        Knopf {
                            flach: true
                            symbol: "content_copy"
                            implicitHeight: 30
                            Accessible.name: Sprache.t("Ergebnis kopieren", "Copy result")
                            onGedrueckt: Quickshell.clipboardText = zeile.modelData.t !== undefined ? zeile.modelData.t.replace(/ /g, "") : Rechnen.roh(zeile.modelData.e, Sprache.deutsch)
                        }
                        Knopf {
                            flach: true
                            symbol: "close"
                            implicitHeight: 30
                            Accessible.name: Sprache.t("Aus dem Verlauf entfernen", "Remove from history")
                            onGedrueckt: wurzel.entfernen(zeile.index)
                        }
                    }
                }
            }
        }
    }
}
