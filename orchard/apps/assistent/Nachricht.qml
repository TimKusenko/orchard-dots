import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "markdown.js" as Markdown

// Eine Zeile im Verlauf: Frage, Antwort oder benutztes Werkzeug.
Item {
    id: wurzel

    required property string rolle
    required property string text
    required property string bilder // JSON: [{ datei, name }] aus dem Gespräch oder [{ pfad, name }] gleich nach dem Senden
    required property string name
    required property string was
    required property string stand
    required property string anbieter
    required property string modell
    required property bool lokal
    required property bool abgebrochen
    required property bool ohneWerkzeug
    required property bool live
    required property string wid // Kennung des Werkzeugaufrufs
    required property bool rueck // lässt sich rückgängig machen
    required property bool rueckgaengig // schon rückgängig gemacht
    required property string optionen // JSON: Antwort-Knöpfe einer Rückfrage des Assistenten
    property bool offen: false
    property bool letzteFrage: false
    property bool ende: false
    property bool ruhig: false // eine Antwort läuft: nichts anbieten
    signal verweis(string kodiert)
    signal nochmal
    signal bearbeiten(string text)
    signal zuruecknehmen(string wid)
    signal waehle(string text)

    readonly property var stil: ({
            akzent: String(Optik.akzent),
            mono: Optik.schriftFest,
            grund: Optik.dunkel ? "#2b2d33" : "#e3e4e9"
        })
    readonly property var bildListe: {
        try {
            return bilder !== "" ? JSON.parse(bilder) : [];
        } catch (e) {
            return [];
        }
    }
    readonly property var optionListe: {
        try {
            return optionen !== "" ? JSON.parse(optionen) : [];
        } catch (e) {
            return [];
        }
    }
    readonly property string bildOrdner: "file://" + (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/orchard/gespraeche/bilder/"
    readonly property var bloecke: rolle === "assistent" ? Markdown.bloecke(text, stil) : []

    function kopiere(t) {
        Quickshell.clipboardText = t;
    }

    implicitHeight: (rolle === "nutzer" ? frage.height + bildReihe.height + (aendern.visible ? 30 : 0) : rolle === "werkzeug" ? werkzeug.height : antwort.height) + 14
    height: implicitHeight

    // Frage
    Rectangle {
        id: frage
        visible: wurzel.rolle === "nutzer"
        anchors.right: parent.right
        width: Math.min(frageText.implicitWidth + 28, parent.width * 0.82)
        height: visible ? frageText.contentHeight + 20 : 0
        radius: Math.min(18, Optik.rundung)
        color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.24 : 0.18)
        TextEdit {
            id: frageText
            x: 14
            y: 10
            width: parent.width - 28
            text: wurzel.rolle === "nutzer" ? wurzel.text : ""
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            readOnly: true
            selectByMouse: true
            color: Optik.text
            selectionColor: Optik.akzent
            selectedTextColor: Optik.aufAkzent
            font.family: Optik.schrift
            font.pixelSize: Optik.gross + 1
        }
    }

    // Angehängte Bilder unter der Frage, rechtsbündig wie die Frage
    Row {
        id: bildReihe
        visible: wurzel.rolle === "nutzer" && wurzel.bildListe.length > 0
        anchors.right: parent.right
        y: frage.height + (visible ? 6 : 0)
        height: visible ? 96 : 0
        spacing: 6
        Repeater {
            model: bildReihe.visible ? wurzel.bildListe : []
            Rectangle {
                required property var modelData
                width: Math.max(60, Math.min(160, bild.implicitWidth > 0 ? 90 * bild.implicitWidth / Math.max(1, bild.implicitHeight) : 90))
                height: 90
                radius: 12
                color: Optik.erhoben
                clip: true
                Image {
                    id: bild
                    anchors.fill: parent
                    source: modelData.pfad ? "file://" + modelData.pfad : modelData.datei ? wurzel.bildOrdner + modelData.datei : ""
                    sourceSize.height: 180
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Accessible.name: Sprache.t("Bild ", "Image ") + (modelData.name ?? "")
            }
        }
    }

    HoverHandler {
        id: ueber
    }
    Knopf {
        id: aendern
        anchors.right: parent.right
        y: frage.height + bildReihe.height + 2
        visible: wurzel.rolle === "nutzer" && wurzel.letzteFrage && !wurzel.ruhig
        opacity: ueber.hovered || activeFocus ? 1 : 0
        implicitHeight: 26
        flach: true
        symbol: "edit"
        symbolGroesse: 15
        text: Sprache.t("Bearbeiten", "Edit")
        onGedrueckt: wurzel.bearbeiten(wurzel.text)
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }

    // Werkzeug
    Rectangle {
        id: werkzeug
        visible: wurzel.rolle === "werkzeug"
        width: parent.width
        height: visible ? 32 + (wurzel.offen ? ergebnis.height + 12 : 0) : 0
        radius: 10
        color: Optik.erhoben
        clip: true
        Symbol {
            x: 10
            width: 20
            height: 32
            name: wurzel.stand === "ok" ? "check_circle" : wurzel.stand === "abgelehnt" ? "block" : wurzel.stand === "gesperrt" ? "lock" : "error"
            groesse: 16
            color: wurzel.stand === "ok" ? Optik.gut : wurzel.stand === "fehler" ? Optik.warnung : Optik.leise
        }
        Schrift {
            x: 38
            width: parent.width - 80 - (zurueck.visible ? zurueck.width + 8 : 0)
            height: 32
            text: Werkzeuge.name(wurzel.name) + (wurzel.was !== "" ? "  " + wurzel.was : "") + (wurzel.stand === "abgelehnt" ? Sprache.t("  (abgelehnt)", "  (declined)") : wurzel.stand === "gesperrt" ? Sprache.t("  (gesperrt)", "  (blocked)") : wurzel.rueckgaengig ? Sprache.t("  (rückgängig gemacht)", "  (undone)") : "")
            font.family: wurzel.stil.mono
            groesse: Optik.klein
            leise: true
        }
        Symbol {
            anchors.right: parent.right
            anchors.rightMargin: 10
            height: 32
            name: wurzel.offen ? "expand_less" : "expand_more"
            color: Optik.leise
        }
        MouseArea {
            width: parent.width
            height: 32
            onClicked: wurzel.offen = !wurzel.offen
        }
        // Harmlose Aktionen (Lautstärke, Termin, Notiz, Einstellung …) mit einem Klick zurücknehmen.
        Knopf {
            id: zurueck
            anchors.right: parent.right
            anchors.rightMargin: 34
            y: 2
            height: 28
            visible: wurzel.rueck && !wurzel.rueckgaengig && wurzel.stand === "ok"
            flach: true
            symbol: "undo"
            text: Sprache.t("Rückgängig", "Undo")
            onGedrueckt: wurzel.zuruecknehmen(wurzel.wid)
        }
        Schrift {
            id: ergebnis
            x: 12
            y: 34
            width: parent.width - 24
            visible: wurzel.offen
            text: wurzel.offen ? wurzel.text.slice(0, 6000) : ""
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
            font.family: wurzel.stil.mono
            groesse: Optik.klein
        }
    }

    // Antwort
    Column {
        id: antwort
        visible: wurzel.rolle === "assistent"
        width: parent.width
        spacing: 10
        Repeater {
            // Nur die Anzahl: Beim Streamen bleiben fertige Blöcke so stehen.
            model: wurzel.bloecke.length
            Loader {
                id: halter
                required property int index
                readonly property var block: wurzel.bloecke[index] ?? ({ art: "" })
                readonly property string art: block.art
                width: antwort.width
                sourceComponent: art === "code" ? code : art === "liste" ? liste : art === "linie" ? linie : art === "zitat" ? zitat : art === "tabelle" ? tabelle : art === "" ? null : absatz
                Component {
                    id: absatz
                    Fliess {
                        width: halter.width
                        text: halter.block.html ?? ""
                        groesse: halter.art === "titel" ? Optik.gross + [10, 7, 4, 3, 2, 2][(halter.block.ebene ?? 1) - 1] : Optik.gross + 1
                        font.weight: halter.art === "titel" ? Font.Bold : Font.Normal
                    }
                }
                Component {
                    id: zitat
                    Item {
                        width: halter.width
                        implicitHeight: zitatText.implicitHeight
                        Rectangle {
                            width: 3
                            height: parent.height
                            radius: 2
                            color: Optik.akzent
                        }
                        Fliess {
                            id: zitatText
                            x: 14
                            width: parent.width - 14
                            leise: true
                            text: halter.block.html ?? ""
                        }
                    }
                }
                Component {
                    id: tabelle
                    // Eigenes Raster statt HTML: Kopfzeile hervorgehoben, Zeilen getrennt, breite Tabellen rollen seitlich.
                    Rectangle {
                        id: rahmen
                        readonly property var kopf: halter.block.kopf ?? []
                        readonly property var reihen: halter.block.reihen ?? []
                        readonly property real spalte: Math.max(110, (width - 2) / Math.max(1, kopf.length))
                        width: halter.width
                        implicitHeight: raster.height + 2
                        radius: 12
                        color: "transparent"
                        border.width: 1
                        border.color: Optik.linie
                        clip: true
                        Flickable {
                            x: 1
                            y: 1
                            width: parent.width - 2
                            height: raster.height
                            contentWidth: raster.width
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentWidth > width
                            Column {
                                id: raster
                                width: rahmen.spalte * rahmen.kopf.length
                                Repeater {
                                    model: rahmen.reihen.length + 1
                                    Rectangle {
                                        id: reihe
                                        required property int index
                                        readonly property var zellen: index === 0 ? rahmen.kopf : rahmen.reihen[index - 1]
                                        width: raster.width
                                        height: zeile.height
                                        color: index === 0 ? Optik.erhoben : "transparent"
                                        Rectangle {
                                            visible: reihe.index > 0
                                            width: parent.width
                                            height: 1
                                            color: Optik.linie
                                        }
                                        Row {
                                            id: zeile
                                            Repeater {
                                                model: rahmen.kopf.length
                                                Fliess {
                                                    required property int index
                                                    width: rahmen.spalte
                                                    padding: 8
                                                    leftPadding: 12
                                                    text: reihe.zellen[index] ?? ""
                                                    groesse: Optik.gross
                                                    font.weight: reihe.index === 0 ? Font.DemiBold : Font.Normal
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Component {
                    id: linie
                    Rectangle {
                        width: halter.width
                        implicitHeight: 1
                        color: Optik.linie
                    }
                }
                Component {
                    id: liste
                    Column {
                        id: punkte
                        width: halter.width
                        spacing: 5
                        Repeater {
                            model: halter.block.punkte?.length ?? 0
                            Item {
                                id: punkt
                                required property int index
                                readonly property var p: halter.block.punkte?.[index] ?? ({ ebene: 0, marke: "", html: "" })
                                width: punkte.width
                                implicitHeight: punktText.implicitHeight
                                Fliess {
                                    id: marke
                                    x: punkt.p.ebene * 18
                                    width: Math.max(20, implicitWidth + 6)
                                    text: punkt.p.marke
                                    leise: true
                                }
                                Fliess {
                                    id: punktText
                                    anchors.left: marke.right
                                    anchors.right: parent.right
                                    text: punkt.p.html
                                }
                            }
                        }
                    }
                }
                Component {
                    id: code
                    Rectangle {
                        width: halter.width
                        implicitHeight: quelltext.implicitHeight + 46
                        radius: 10
                        color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.32) : Qt.rgba(0, 0, 0, 0.055)
                        Schrift {
                            x: 12
                            height: 32
                            text: halter.block.sprache || "Text"
                            groesse: Optik.klein
                            leise: true
                        }
                        Kopie {
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            y: 3
                            mitText: true
                            onGedrueckt: wurzel.kopiere(halter.block.text)
                        }
                        Flickable {
                            x: 12
                            y: 34
                            width: parent.width - 24
                            height: quelltext.implicitHeight
                            contentWidth: quelltext.implicitWidth
                            clip: true
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            TextEdit {
                                id: quelltext
                                text: halter.block.text ?? ""
                                textFormat: TextEdit.PlainText
                                readOnly: true
                                selectByMouse: true
                                color: Optik.text
                                selectionColor: Optik.akzent
                                selectedTextColor: Optik.aufAkzent
                                font.family: wurzel.stil.mono
                                font.features: ({ calt: 0, liga: 0 }) // sonst verschmilzt „--" zu einem Strich
                                font.pixelSize: Optik.gross
                            }
                        }
                    }
                }
            }
        }
        // Rückfrage des Assistenten: ein Druck auf einen Knopf ist die Antwort.
        Flow {
            width: parent.width
            spacing: 8
            visible: wurzel.optionListe.length > 0
            Repeater {
                model: wurzel.optionListe
                Knopf {
                    required property string modelData
                    text: modelData
                    enabled: wurzel.ende && !wurzel.ruhig
                    onGedrueckt: wurzel.waehle(modelData)
                }
            }
        }
        Row {
            spacing: 8
            visible: !wurzel.live
            Plakette {
                anchors.verticalCenter: parent.verticalCenter
                lokal: wurzel.lokal
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.anbieter + (wurzel.modell !== "" ? " · " + wurzel.modell : "") + (wurzel.abgebrochen ? Sprache.t(" · abgebrochen", " · stopped") : "")
                groesse: Optik.klein
                leise: true
            }
            // Vom Helfer festgestellt, nicht vom Modell: Es wurde kein Werkzeug benutzt.
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                visible: wurzel.ohneWerkzeug
                text: Sprache.t("Nichts ausgeführt", "Nothing was run")
                groesse: Optik.klein
                font.weight: Font.DemiBold
            }
            Kopie {
                onGedrueckt: wurzel.kopiere(wurzel.text)
            }
            Knopf {
                anchors.verticalCenter: parent.verticalCenter
                visible: wurzel.ende && !wurzel.ruhig
                implicitHeight: 26
                flach: true
                symbol: "refresh"
                symbolGroesse: 15
                Accessible.name: Sprache.t("Nochmal antworten", "Answer again")
                onGedrueckt: wurzel.nochmal()
            }
        }
    }

    component Fliess: Text {
        property bool leise: false
        property int groesse: Optik.gross + 1
        textFormat: Text.RichText // nur Tags aus markdown.js
        wrapMode: Text.Wrap
        color: leise ? Optik.leise : Optik.text
        font.family: Optik.schrift
        font.pixelSize: groesse
        lineHeight: 1.2
        onLinkActivated: ziel => wurzel.verweis(ziel)
        HoverHandler {
            enabled: parent.hoveredLink !== ""
            cursorShape: Qt.PointingHandCursor
        }
    }
    component Kopie: Knopf {
        id: kopie
        property bool fertig: false
        property bool mitText: false
        implicitHeight: 26
        flach: true
        symbol: fertig ? "check" : "content_copy"
        text: mitText ? (fertig ? Sprache.t("Kopiert", "Copied") : Sprache.t("Kopieren", "Copy")) : ""
        symbolGroesse: 15
        Accessible.name: Sprache.t("Kopieren", "Copy")
        onGedrueckt: {
            fertig = true;
            zurueck.restart();
        }
        Timer {
            id: zurueck
            interval: 1500
            onTriggered: kopie.fertig = false
        }
    }
}
