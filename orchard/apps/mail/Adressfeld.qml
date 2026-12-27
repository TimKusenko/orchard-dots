import QtQuick
import qs.dienste

// Empfängerfeld: mehrere Adressen mit Komma; beim Tippen Vorschläge aus bekannten Adressen.
Item {
    id: wurzel

    property var mail
    property var liste // Vorschlaege
    property alias text: feld.text
    property alias feld: feld

    anchors.fill: parent
    anchors.rightMargin: 60

    // Das Wort, an dem gerade getippt wird (nach dem letzten Komma).
    function stueck() {
        const i = Math.max(feld.text.lastIndexOf(","), feld.text.lastIndexOf(";"));
        return feld.text.slice(i + 1).trim();
    }
    function nimm(a) {
        const i = Math.max(feld.text.lastIndexOf(","), feld.text.lastIndexOf(";"));
        const vorne = i >= 0 ? feld.text.slice(0, i + 1) + " " : "";
        const n = a.name ? (/[,;"]/.test(a.name) ? "\"" + a.name.replace(/"/g, "") + "\"" : a.name) + " <" + a.adresse + ">" : a.adresse;
        feld.text = vorne + n + ", ";
        feld.cursorPosition = feld.text.length;
        liste.zu();
    }

    TextInput {
        id: feld
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        clip: true
        color: Optik.text
        selectionColor: Optik.akzent
        selectedTextColor: Optik.aufAkzent
        font.family: Optik.schrift
        font.pixelSize: Optik.gross + 1
        selectByMouse: true
        inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
        onTextEdited: frage.restart()
        onActiveFocusChanged: if (!activeFocus)
            Qt.callLater(() => {
                if (wurzel.liste.fuer === wurzel)
                    wurzel.liste.zu();
            })
        Keys.onPressed: e => {
            if (wurzel.liste.fuer !== wurzel || !wurzel.liste.visible)
                return;
            if (e.key === Qt.Key_Down) {
                wurzel.liste.stelle = Math.min(wurzel.liste.eintraege.length - 1, wurzel.liste.stelle + 1);
                e.accepted = true;
            } else if (e.key === Qt.Key_Up) {
                wurzel.liste.stelle = Math.max(0, wurzel.liste.stelle - 1);
                e.accepted = true;
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Tab) {
                wurzel.nimm(wurzel.liste.eintraege[wurzel.liste.stelle]);
                e.accepted = true;
            } else if (e.key === Qt.Key_Escape) {
                wurzel.liste.zu();
                e.accepted = true;
            }
        }
    }
    Timer {
        id: frage
        interval: 120
        onTriggered: {
            const s = wurzel.stueck();
            if (s.length < 1) {
                wurzel.liste.zu();
                return;
            }
            wurzel.mail.dienst.frage("adressen", { text: s }, o => {
                if (o.adressen && feld.activeFocus && wurzel.stueck() === s)
                    wurzel.liste.zeige(wurzel, o.adressen);
            });
        }
    }
}
