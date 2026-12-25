import QtQuick
import qs.dienste
import qs.bausteine

// Suchen und Ersetzen in der offenen Notiz (Strg+F). Enter = nächster Treffer, Umschalt+Enter = voriger.
Rectangle {
    id: leiste

    property Item editor
    property bool schreibt: true
    property bool ersetzen: false
    readonly property string frage: feld.text
    signal zu

    function auf(text) {
        if (text !== "" && text.indexOf("\n") < 0)
            feld.text = text;
        feld.feld.forceActiveFocus();
        feld.feld.selectAll();
        editor.suche(feld.text);
    }

    implicitHeight: spalte.implicitHeight + 16
    radius: Optik.kartenRundung
    color: Qt.alpha(Optik.text, Optik.dunkel ? 0.06 : 0.04)
    border.width: 1
    border.color: Optik.linie

    Column {
        id: spalte
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 6
        Row {
            width: parent.width
            spacing: 4
            Suchfeld {
                id: feld
                width: parent.width - zaehler.width - knoepfe.width - 8
                height: 32
                hinweis: Sprache.t("In der Notiz suchen", "Find in note")
                onTextChanged: leiste.editor.suche(text)
                Keys.onEscapePressed: leiste.zu()
                Keys.onReturnPressed: e => leiste.editor.zuTreffer(leiste.editor.trefferJetzt + ((e.modifiers & Qt.ShiftModifier) ? -1 : 1))
                Keys.onEnterPressed: e => leiste.editor.zuTreffer(leiste.editor.trefferJetzt + ((e.modifiers & Qt.ShiftModifier) ? -1 : 1))
            }
            Schrift {
                id: zaehler
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                horizontalAlignment: Text.AlignHCenter
                text: feld.text === "" ? "" : leiste.editor.treffer.length === 0 ? Sprache.t("keine", "none") : (leiste.editor.trefferJetzt + 1) + " / " + leiste.editor.treffer.length
                leise: true
                groesse: Optik.klein
            }
            Row {
                id: knoepfe
                spacing: 0
                Knopf {
                    flach: true
                    symbol: "keyboard_arrow_up"
                    enabled: leiste.editor.treffer.length > 0
                    Accessible.name: Sprache.t("Voriger Treffer (Umschalt+Enter)", "Previous match (Shift+Enter)")
                    onGedrueckt: leiste.editor.zuTreffer(leiste.editor.trefferJetzt - 1)
                }
                Knopf {
                    flach: true
                    symbol: "keyboard_arrow_down"
                    enabled: leiste.editor.treffer.length > 0
                    Accessible.name: Sprache.t("Nächster Treffer (Enter)", "Next match (Enter)")
                    onGedrueckt: leiste.editor.zuTreffer(leiste.editor.trefferJetzt + 1)
                }
                Knopf {
                    flach: true
                    visible: leiste.schreibt
                    aktiv: leiste.ersetzen
                    symbol: "find_replace"
                    Accessible.name: Sprache.t("Ersetzen", "Replace")
                    onGedrueckt: leiste.ersetzen = !leiste.ersetzen
                }
                Knopf {
                    flach: true
                    symbol: "close"
                    Accessible.name: Sprache.t("Schließen (Esc)", "Close (Esc)")
                    onGedrueckt: leiste.zu()
                }
            }
        }
        Row {
            visible: leiste.ersetzen && leiste.schreibt
            width: parent.width
            spacing: 6
            Suchfeld {
                id: durch
                width: parent.width - eins.width - alle.width - 12
                height: 32
                symbol: "edit"
                hinweis: Sprache.t("Ersetzen durch", "Replace with")
                Keys.onEscapePressed: leiste.zu()
                Keys.onReturnPressed: eins.gedrueckt()
            }
            Knopf {
                id: eins
                height: 32
                text: Sprache.t("Ersetzen", "Replace")
                enabled: leiste.editor.treffer.length > 0
                onGedrueckt: {
                    leiste.editor.ersetzeTreffer(durch.text);
                    leiste.editor.suche(feld.text);
                    leiste.editor.zuTreffer(leiste.editor.trefferJetzt);
                }
            }
            Knopf {
                id: alle
                height: 32
                text: Sprache.t("Alle", "All")
                enabled: leiste.editor.treffer.length > 0
                onGedrueckt: {
                    const n = leiste.editor.ersetzeAlleTreffer(feld.text, durch.text);
                    leiste.editor.suche(feld.text);
                    leiste.editor.meldung(n === 1 ? Sprache.t("1 Stelle ersetzt", "Replaced 1 match") : Sprache.t("%1 Stellen ersetzt", "Replaced %1 matches").arg(n));
                }
            }
        }
    }
}
