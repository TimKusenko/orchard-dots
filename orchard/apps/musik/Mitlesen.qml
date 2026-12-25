import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Liedtext vom Server, aus .lrc, der Datei oder lrclib.net (wie im Dashboard). Läuft mit, Klick auf eine Zeile springt dorthin.
Item {
    id: wurzel

    readonly property string kennung: Bibliothek.titel?.id ?? ""
    property var text: ({ zeilen: [], synchron: false })
    property bool sucht: false
    readonly property int jetzt: {
        if (!text.synchron)
            return -1;
        const o = Bibliothek.ort + 0.25;
        let i = -1;
        for (let k = 0; k < text.zeilen.length && text.zeilen[k].t <= o; k++)
            i = k;
        return i;
    }
    onKennungChanged: lade()
    Component.onCompleted: lade()
    function lade() {
        text = { zeilen: [], synchron: false };
        if (kennung === "" || kennung.startsWith("radio:"))
            return;
        sucht = true;
        const k = kennung;
        Bibliothek.rufe("liedtext", { id: k }, o => {
            if (!wurzel || k !== wurzel.kennung) // Ansicht inzwischen geschlossen oder anderer Titel
                return;
            sucht = false;
            if (o.fehler === undefined)
                wurzel.text = o;
        });
    }
    onJetztChanged: if (jetzt >= 0 && !zeilen.moving)
        zeilen.positionViewAtIndex(jetzt, ListView.Center)

    ListView {
        id: zeilen
        anchors.fill: parent
        clip: true
        spacing: 6
        topMargin: height * 0.3
        bottomMargin: height * 0.4
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: Bewegung.oeffnen
        model: wurzel.text.zeilen
        ScrollBar.vertical: ScrollBar {}
        delegate: Schrift {
            required property var modelData
            required property int index
            readonly property bool an: index === wurzel.jetzt
            width: zeilen.width - 12
            text: modelData.text === "" ? "♪" : modelData.text
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            groesse: an ? Optik.gross + 9 : Optik.gross + 4
            font.weight: an ? Font.Bold : Font.Medium
            color: an ? Optik.text : Optik.leise
            opacity: !wurzel.text.synchron || an ? 1 : Math.max(0.35, 1 - Math.abs(index - wurzel.jetzt) * 0.18)
            Behavior on groesse {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: wurzel.text.synchron
                cursorShape: Qt.PointingHandCursor
                onClicked: Bibliothek.tue("springe", { s: parent.modelData.t })
            }
        }
    }
    Sucht {
        anchors.centerIn: parent
        visible: wurzel.sucht
        text: Sprache.t("Liedtext wird gesucht …", "Looking for lyrics …")
    }
    Leer {
        id: hinweis
        readonly property bool netzFrei: Einstellungen.wert("musik.liedtextNetz", false) === true || (Bibliothek.titel?.quelle ?? "") === "netz"
        anchors.centerIn: parent
        visible: !wurzel.sucht && wurzel.text.zeilen.length === 0
        symbol: "lyrics"
        titel: Sprache.t("Kein Liedtext", "No lyrics")
        text: netzFrei ? Sprache.t("Weder der Server, eine .lrc-Datei noch lrclib.net kennt einen.", "Neither the server, a .lrc file nor lrclib.net has any.") : Sprache.t("Weder der Server noch eine .lrc-Datei neben dem Titel hat einen. Im Netz suchen schickt Titel und Künstler an lrclib.net.", "Neither the server nor a .lrc file next to the song has any. Searching the web sends title and artist to lrclib.net.")
        Knopf {
            visible: !hinweis.netzFrei
            height: 36
            aktiv: true
            symbol: "travel_explore"
            text: Sprache.t("Im Netz suchen", "Search the web")
            onGedrueckt: {
                Einstellungen.setze("musik.liedtextNetz", true);
                nochmal.restart();
            }
        }
    }
    // Der Dienst liest die Einstellung beim nächsten Befehl; kurz warten, bis sie gespeichert ist.
    Timer {
        id: nochmal
        interval: 400
        onTriggered: wurzel.lade()
    }
}
