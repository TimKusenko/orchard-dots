import QtQuick
import qs.dienste
import qs.bausteine

// Ausfüllen per Tastenkürzel: kleine Suche über allem. Enter tippt Benutzername, Tab, Passwort in das Fenster
// darunter; Umschalt+Enter nur das Passwort, Strg+Enter auch den Einmalcode-Eintrag. Gesperrt erst entsperren.
Item {
    id: wurzel

    signal fertig(bool getippt)
    property string suche: ""
    readonly property var treffer: Tresor.filtere("alle", suche).slice(0, 7)
    property int wahl: 0

    function fokus() {
        if (Tresor.offen)
            feld.feld.forceActiveFocus();
    }
    function tippe(art) {
        const e = treffer[wahl];
        if (!e)
            return;
        // Erst schließen, damit das Fenster darunter den Fokus zurückbekommt; der Helfer wartet kurz.
        wurzel.fertig(true);
        Tresor.rufe("tippe", { id: e.id, art: art, warten: 0.45, enter: Einstellungen.wert("passwoerter.ausfuellenEnter", false) });
    }
    onTrefferChanged: wahl = 0
    Connections {
        target: Tresor
        function onOffenChanged() {
            Qt.callLater(wurzel.fokus);
        }
    }
    Component.onCompleted: Qt.callLater(fokus)
    // Die Tastatur kommt erst, wenn die Ebene steht: kurz danach noch einmal fokussieren.
    Timer {
        interval: 180
        running: true
        onTriggered: wurzel.fokus()
    }

    Rectangle {
        anchors.fill: parent
        radius: Optik.rundung + 4
        color: Optik.dunkel ? "#22242a" : "#fbfbfd"
        border.width: 1
        border.color: Optik.linie
    }
    Entsperren {
        anchors.fill: parent
        visible: !Tresor.offen
        klein: true
    }
    Column {
        visible: Tresor.offen
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 8
        Suchfeld {
            id: feld
            width: parent.width
            height: 44
            groesse: Optik.gross + 3
            symbol: "key"
            hinweis: Sprache.t("Was ausfüllen?", "What to fill in?")
            onTextChanged: wurzel.suche = text
            feld.Keys.onDownPressed: wurzel.wahl = Math.min(wurzel.treffer.length - 1, wurzel.wahl + 1)
            feld.Keys.onUpPressed: wurzel.wahl = Math.max(0, wurzel.wahl - 1)
            feld.Keys.onReturnPressed: ev => wurzel.tippe(ev.modifiers & Qt.ShiftModifier ? "passwort" : ev.modifiers & Qt.ControlModifier ? "totp" : "alles")
            feld.Keys.onEscapePressed: wurzel.fertig(false)
        }
        Repeater {
            model: wurzel.treffer
            Item {
                id: z
                required property var modelData
                required property int index
                width: parent.width
                height: 46
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: z.index === wurzel.wahl ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.28 : 0.16) : "transparent"
                }
                Scheibe {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    titel: z.modelData.titel
                    groesse: 30
                }
                Schrift {
                    x: 48
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 48 - 12
                    text: z.modelData.titel + (z.modelData.nutzer !== "" ? "  <font color='" + Optik.leise + "'>" + z.modelData.nutzer.replace(/[<>&]/g, "") + "</font>" : "")
                    textFormat: Text.StyledText
                    elide: Text.ElideRight
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: wurzel.wahl = z.index
                    onClicked: wurzel.tippe("alles")
                }
            }
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            leise: true
            groesse: Optik.klein
            text: wurzel.treffer.length === 0 ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("Enter: Name und Passwort · ⇧ Enter: nur Passwort · Strg Enter: Einmalcode", "Enter: name and password · ⇧ Enter: password only · Ctrl Enter: one-time code")
        }
    }
}
