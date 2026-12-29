import QtQuick
import qs.dienste
import qs.bausteine

// Passwort-Generator als Blatt über dem Fenster. Erzeugt wird im Helfer (Python secrets – echter Zufall),
// die Wahl (Länge, Art, Zeichen) bleibt in den Einstellungen.
FocusScope {
    id: wurzel

    property bool mitUebernehmen: false
    property string passwort: ""
    readonly property int laenge: Einstellungen.wert("passwoerter.generatorLaenge", 20)
    readonly property string art: Einstellungen.wert("passwoerter.generatorArt", "zeichen")
    readonly property bool gross: Einstellungen.wert("passwoerter.generatorGross", true)
    readonly property bool ziffern: Einstellungen.wert("passwoerter.generatorZiffern", true)
    readonly property bool zeichen: Einstellungen.wert("passwoerter.generatorZeichen", true)
    signal uebernehmen(string p)

    anchors.fill: parent
    visible: false
    z: 90

    function oeffne(uebernahme) {
        mitUebernehmen = uebernahme === true;
        visible = true;
        neu();
        forceActiveFocus();
    }
    function zu() {
        passwort = "";
        visible = false;
    }
    function neu() {
        Tresor.rufe("generiere", { laenge: laenge, art: art, gross: gross, ziffern: ziffern, zeichen: zeichen, ohneAehnliche: true }, o => {
            if (o.passwort)
                wurzel.passwort = o.passwort;
        });
    }
    onLaengeChanged: if (visible)
        neuTakt.restart()
    onArtChanged: if (visible)
        neu()
    onGrossChanged: if (visible)
        neu()
    onZiffernChanged: if (visible)
        neu()
    onZeichenChanged: if (visible)
        neu()
    Timer {
        id: neuTakt
        interval: 60
        onTriggered: wurzel.neu()
    }
    Keys.onEscapePressed: zu()

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.4)
        opacity: wurzel.visible ? 1 : 0
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        id: blatt
        anchors.centerIn: parent
        width: Math.min(480, parent.width - 40)
        height: spalte.implicitHeight + 48
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        scale: wurzel.visible ? 1 : 0.96
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
        }
        Column {
            id: spalte
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 14
            Row {
                spacing: 10
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "auto_awesome"
                    voll: true
                    groesse: 22
                    color: Optik.akzent
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Passwort erzeugen", "Generate password")
                    stufe: "ueberschrift"
                }
            }
            // Das Passwort groß, Ziffern und Zeichen farbig – so liest man es leichter ab.
            Rectangle {
                width: parent.width
                height: Math.max(64, anzeige.implicitHeight + 28)
                radius: Optik.kartenRundung
                color: Optik.erhoben
                border.width: 1
                border.color: Optik.kartenLinie
                Text {
                    id: anzeige
                    anchors {
                        left: parent.left
                        right: neuKnopf.left
                        leftMargin: 16
                        rightMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.StyledText
                    font.family: Optik.schriftFest
                    font.pixelSize: wurzel.passwort.length > 32 ? 15 : 19
                    color: Optik.text
                    text: {
                        const esc = c => c === "<" ? "&lt;" : c === ">" ? "&gt;" : c === "&" ? "&amp;" : c;
                        let s = "";
                        for (const c of wurzel.passwort)
                            s += /[0-9]/.test(c) ? "<font color='" + Optik.akzent + "'>" + c + "</font>" : /[A-Za-z]/.test(c) ? c : "<font color='" + Optik.gut + "'>" + esc(c) + "</font>";
                        return s;
                    }
                }
                Knopf {
                    id: neuKnopf
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    flach: true
                    symbol: "refresh"
                    Accessible.name: Sprache.t("Neu erzeugen", "Regenerate")
                    onGedrueckt: wurzel.neu()
                }
            }
            Staerke {
                width: parent.width
                passwort: wurzel.passwort
            }
            Row {
                spacing: 6
                Repeater {
                    model: [["zeichen", "Zufällige Zeichen", "Random characters"], ["silben", "Leicht zu tippen", "Easy to type"]]
                    Knopf {
                        required property var modelData
                        height: 30
                        text: Sprache.t(modelData[1], modelData[2])
                        aktiv: wurzel.art === modelData[0]
                        onGedrueckt: Einstellungen.setze("passwoerter.generatorArt", modelData[0])
                    }
                }
            }
            Item {
                width: parent.width
                height: 34
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Länge", "Length")
                }
                Regler {
                    x: 90
                    width: parent.width - 90 - 44
                    anchors.verticalCenter: parent.verticalCenter
                    wert: (wurzel.laenge - 8) / 56
                    schritt: 1 / 56
                    name: Sprache.t("Länge", "Length")
                    onBewegt: neu => Einstellungen.setze("passwoerter.generatorLaenge", Math.round(8 + neu * 56))
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: wurzel.laenge
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                }
            }
            Column {
                visible: wurzel.art === "zeichen"
                width: parent.width
                spacing: 8
                Repeater {
                    model: [["generatorGross", "Großbuchstaben (A–Z)", "Capital letters (A–Z)"], ["generatorZiffern", "Ziffern (0–9)", "Digits (0–9)"], ["generatorZeichen", "Sonderzeichen (!#$…)", "Symbols (!#$…)"]]
                    Item {
                        required property var modelData
                        width: parent.width
                        height: 28
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(modelData[1], modelData[2])
                        }
                        Schalter {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            an: Einstellungen.wert("passwoerter." + modelData[0], true)
                            name: Sprache.t(modelData[1], modelData[2])
                            onUmgeschaltet: neu => Einstellungen.setze("passwoerter." + modelData[0], neu)
                        }
                    }
                }
            }
            Row {
                spacing: 8
                Knopf {
                    visible: wurzel.mitUebernehmen
                    farbe: Optik.akzent
                    symbol: "check"
                    text: Sprache.t("Übernehmen", "Use")
                    onGedrueckt: {
                        wurzel.uebernehmen(wurzel.passwort);
                        wurzel.zu();
                    }
                }
                Knopf {
                    symbol: "content_copy"
                    text: Sprache.t("Kopieren", "Copy")
                    farbe: wurzel.mitUebernehmen ? "transparent" : Optik.akzent
                    onGedrueckt: {
                        // Kopiert über den Helfer, damit die Zwischenablage auch hier wieder geleert wird.
                        Tresor.tue("kopiereText", { text: wurzel.passwort, sekunden: Tresor.sekunden }, () => {
                            if (Tresor.sekunden > 0)
                                Tresor.ablageLaeuft(Sprache.t("Passwort", "Password"));
                            else
                                Tresor.melde(Sprache.t("Kopiert", "Copied"), true);
                        });
                    }
                }
                Knopf {
                    flach: true
                    text: Sprache.t("Schließen", "Close")
                    onGedrueckt: wurzel.zu()
                }
            }
        }
    }
}
