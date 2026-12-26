import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "Rechnen.js" as Rechnen

// Rechner: Standard, wissenschaftlich und Einheiten. Ein kleines Fenster mit runden Tasten;
// der Verlauf steht daneben, wenn Platz ist, sonst kommt er auf Wunsch (Strg+H) an die Stelle der Tasten.
FocusScope {
    id: wurzel

    readonly property string modus: Einstellungen.wert("rechner.modus", "standard")
    readonly property bool grad: Einstellungen.wert("rechner.grad", true)
    readonly property bool breit: width >= 760
    readonly property real rand: Math.max(16, (width - 1080) / 2) // auf großen Schirmen nicht zerfließen
    property bool verlaufOffen: false
    property bool zweite: false // „2nd“: Umkehrfunktionen und Potenzen auf denselben Tasten
    property real vorher: 0 // „ans"
    property bool fertig: false // gerade „=" gedrückt: die nächste Ziffer beginnt neu
    property bool falsch: false
    property bool tastatur: false // der Strich im Feld zeigt sich erst, wenn jemand tippt
    property var verlauf: []
    readonly property var ergebnis: Rechnen.rechne(feld.text, grad, vorher)

    focus: true
    Component.onCompleted: feld.forceActiveFocus()

    // --- Rechnen ---
    function tippe(t) {
        falsch = false;
        const zeichen = /^[-+*/^%!)]/.test(t) || t === "²";
        if (fertig) {
            feld.text = zeichen ? feld.text : "";
            feld.cursorPosition = feld.text.length;
        }
        fertig = false;
        tastatur = false;
        feld.insert(feld.cursorPosition, t);
        feld.forceActiveFocus();
    }
    function gleich() {
        const a = feld.text.trim();
        if (a === "")
            return;
        if (ergebnis === null) {
            falsch = true;
            Klang.spiele("fehler");
            return;
        }
        if (!fertig) {
            verlauf = [{ a: a, e: ergebnis }].concat(verlauf).slice(0, 100);
            speichern.restart();
        }
        vorher = ergebnis;
        feld.text = Rechnen.roh(ergebnis, Sprache.deutsch);
        feld.cursorPosition = feld.text.length;
        fertig = true;
    }
    function leeren() {
        feld.text = "";
        fertig = false;
        falsch = false;
        feld.forceActiveFocus();
    }
    function zurueck() {
        if (fertig)
            return leeren();
        const c = feld.cursorPosition;
        if (feld.selectedText !== "")
            feld.remove(feld.selectionStart, feld.selectionEnd);
        else if (c > 0)
            feld.remove(c - 1, c);
        falsch = false;
        feld.forceActiveFocus();
    }
    function vorzeichen() {
        const t = feld.text.trim();
        feld.text = t === "" ? "-" : /^-\(.*\)$/.test(t) ? t.slice(2, -1) : "-(" + t + ")";
        fertig = false;
        feld.forceActiveFocus();
    }
    function kopiere() {
        if (ergebnis !== null) {
            Quickshell.clipboardText = Rechnen.roh(ergebnis, Sprache.deutsch);
            kopiert.restart();
        }
    }

    // --- Verlauf, über Neustarts hinweg ---
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/rechner.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: {
            try {
                const o = JSON.parse(text() || "{}");
                if (Array.isArray(o.verlauf))
                    wurzel.verlauf = o.verlauf.filter(x => x && typeof x.a === "string" && typeof x.e === "number").slice(0, 100);
            } catch (e) {}
        }
    }
    Timer {
        id: speichern
        interval: 500
        onTriggered: datei.setText(JSON.stringify({ verlauf: wurzel.verlauf }) + "\n")
    }
    Timer {
        id: kopiert
        interval: 1400
    }

    Keys.onPressed: e => {
        const strg = e.modifiers & Qt.ControlModifier;
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Equal)
            gleich();
        else if (e.key === Qt.Key_Escape)
            leeren();
        else if (strg && e.key === Qt.Key_C && feld.selectedText === "")
            kopiere();
        else if (strg && e.key === Qt.Key_H)
            verlaufOffen = !verlaufOffen;
        else
            return;
        e.accepted = true;
    }

    // --- Aufbau ---
    Item {
        id: kopf
        x: wurzel.rand
        y: 12
        width: parent.width - 2 * wurzel.rand
        height: 40
        Wahl {
            anchors.verticalCenter: parent.verticalCenter
            knapp: kopf.width < 470
            werte: [["standard", "Standard", "Standard", "calculate"], ["wissenschaft", "Wissenschaft", "Scientific", "function"], ["einheiten", "Einheiten", "Units", "straighten"]]
            wert: wurzel.modus
            onGewaehlt: id => {
                Einstellungen.setze("rechner.modus", id);
                Qt.callLater(() => id === "einheiten" ? einheiten.fokus() : feld.forceActiveFocus());
            }
        }
        Knopf {
            visible: !wurzel.breit && wurzel.modus !== "einheiten"
            flach: !wurzel.verlaufOffen
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            symbol: "history"
            aktiv: wurzel.verlaufOffen
            Accessible.name: Sprache.t("Verlauf", "History")
            onGedrueckt: wurzel.verlaufOffen = !wurzel.verlaufOffen
        }
    }

    Item {
        id: rechnen
        visible: wurzel.modus !== "einheiten" && (wurzel.breit || !wurzel.verlaufOffen)
        x: wurzel.rand
        y: kopf.y + kopf.height + 12
        width: wurzel.breit ? Math.min(wurzel.modus === "wissenschaft" ? 640 : 420, parent.width * 0.62) : parent.width - 2 * wurzel.rand
        height: parent.height - y - 12

        // Anzeige
        Item {
            id: anzeige
            x: 14
            y: 4
            width: parent.width - 28
            height: Math.max(96, Math.min(140, parent.height * 0.24))
            Schrift {
                anchors.right: parent.right
                anchors.top: parent.top
                width: parent.width
                horizontalAlignment: Text.AlignRight
                leise: true
                text: wurzel.fertig && wurzel.verlauf.length > 0 ? Rechnen.schoen(wurzel.verlauf[0].a) + " =" : (wurzel.grad ? "" : "RAD")
                elide: Text.ElideLeft
            }
            Knopf {
                visible: wurzel.modus === "wissenschaft"
                anchors.left: parent.left
                anchors.top: parent.top
                height: 28
                text: "2nd"
                aktiv: wurzel.zweite
                flach: !wurzel.zweite
                Accessible.name: Sprache.t("Zweite Belegung", "Second functions")
                onGedrueckt: {
                    wurzel.zweite = !wurzel.zweite;
                    feld.forceActiveFocus();
                }
            }
            TextInput {
                id: feld
                anchors.right: parent.right
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -4
                horizontalAlignment: TextInput.AlignRight
                clip: true
                color: wurzel.falsch ? Optik.warnung : Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                font.family: Optik.schrift
                font.pixelSize: Math.max(24, Math.min(44, anzeige.height * 0.34)) * (text.length > 18 ? 0.72 : 1)
                font.weight: wurzel.fertig ? Font.DemiBold : Font.Normal
                font.features: ({ tnum: 1 })
                selectByMouse: true
                focus: true
                cursorDelegate: Rectangle {
                    width: 2
                    color: Optik.akzent
                    visible: wurzel.tastatur && feld.cursorVisible
                }
                inputMethodHints: Qt.ImhNoPredictiveText
                Accessible.name: Sprache.t("Rechnung", "Calculation")
                onAccepted: wurzel.gleich()
                // Nach „=" beginnt eine neue Zahl von vorn, ein Rechenzeichen rechnet weiter.
                Keys.onPressed: e => {
                    wurzel.tastatur = true;
                    if (wurzel.fertig && /^[0-9a-zπ√(.,]$/i.test(e.text) && !(e.modifiers & Qt.ControlModifier))
                        text = "";
                    e.accepted = false;
                }
                onTextEdited: {
                    wurzel.fertig = false;
                    wurzel.falsch = false;
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: feld.text === ""
                    text: "0"
                    leise: true
                    font.pixelSize: feld.font.pixelSize
                }
            }
            Schrift {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: parent.width
                horizontalAlignment: Text.AlignRight
                groesse: Optik.gross + 4
                font.features: ({ tnum: 1 })
                color: wurzel.falsch ? Optik.warnung : kopiert.running ? Optik.gut : Optik.leise
                text: kopiert.running ? Sprache.t("Kopiert", "Copied") : wurzel.falsch ? Sprache.t("Das lässt sich nicht ausrechnen.", "This cannot be calculated.") : !wurzel.fertig && wurzel.ergebnis !== null && feld.text.trim() !== Rechnen.roh(wurzel.ergebnis, Sprache.deutsch) ? "= " + Rechnen.zeige(wurzel.ergebnis, Sprache.gebiet) : ""
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.kopiere()
                }
            }
        }

        // Tasten
        Row {
            id: tasten
            x: 0
            anchors.top: anzeige.bottom
            anchors.topMargin: 6
            readonly property real hoehe: (rechnen.height - anzeige.height - 14) / 5
            readonly property real breite: rechnen.width / (wurzel.modus === "wissenschaft" ? 7 : 4)
            Grid {
                visible: wurzel.modus === "wissenschaft"
                columns: 3
                Repeater {
                    model: wurzel.zweite ? [["(", "("], [")", ")"], ["x³", "^3"], ["sin⁻¹", "asin("], ["cos⁻¹", "acos("], ["tan⁻¹", "atan("], ["eˣ", "e^("], ["10ˣ", "10^("], ["|x|", "abs("], ["π", "π"], ["e", "e"], ["xʸ", "^"], ["n!", "!"], ["1/x", "1/"], [wurzel.grad ? "DEG" : "RAD", ""]] : [["(", "("], [")", ")"], ["x²", "^2"], ["sin", "sin("], ["cos", "cos("], ["tan", "tan("], ["ln", "ln("], ["log", "log("], ["√", "√"], ["π", "π"], ["e", "e"], ["xʸ", "^"], ["n!", "!"], ["1/x", "1/"], [wurzel.grad ? "DEG" : "RAD", ""]]
                    Taste {
                        required property var modelData
                        width: tasten.breite
                        height: tasten.hoehe
                        art: "leise"
                        text: modelData[0]
                        an: modelData[1] === "" && !wurzel.grad
                        onGedrueckt: {
                            if (modelData[1] === "") {
                                Einstellungen.setze("rechner.grad", !wurzel.grad);
                                feld.forceActiveFocus();
                            } else {
                                wurzel.tippe(modelData[1]);
                                wurzel.zweite = false; // wie beim Taschenrechner: gilt für eine Taste
                            }
                        }
                    }
                }
            }
            Grid {
                columns: 4
                Repeater {
                    // [Beschriftung, Einfügen oder Aktion, Art, Symbol]
                    model: [["C", "#leeren", "leise"], ["", "#zurueck", "leise", "backspace"], ["%", "%", "leise"], ["÷", "/", "zeichen"], ["7", "7"], ["8", "8"], ["9", "9"], ["×", "*", "zeichen"], ["4", "4"], ["5", "5"], ["6", "6"], ["−", "-", "zeichen"], ["1", "1"], ["2", "2"], ["3", "3"], ["+", "+", "zeichen"], ["±", "#vorzeichen", "leise"], ["0", "0"], [Sprache.deutsch ? "," : ".", Sprache.deutsch ? "," : "."], ["=", "#gleich", "gleich"]]
                    Taste {
                        required property var modelData
                        width: tasten.breite
                        height: tasten.hoehe
                        text: modelData[0]
                        art: modelData[2] ?? "zahl"
                        symbol: modelData[3] ?? ""
                        Accessible.name: modelData[3] ? Sprache.t("Löschen", "Delete") : modelData[0]
                        onGedrueckt: {
                            const w = modelData[1];
                            if (w === "#leeren")
                                wurzel.leeren();
                            else if (w === "#zurueck")
                                wurzel.zurueck();
                            else if (w === "#vorzeichen")
                                wurzel.vorzeichen();
                            else if (w === "#gleich")
                                wurzel.gleich();
                            else
                                wurzel.tippe(w);
                        }
                    }
                }
            }
        }
    }

    Verlauf {
        visible: wurzel.modus !== "einheiten" && (wurzel.breit || wurzel.verlaufOffen)
        x: wurzel.breit ? rechnen.x + rechnen.width + 12 : wurzel.rand
        y: rechnen.y
        width: parent.width - x - wurzel.rand
        height: rechnen.height
        liste: wurzel.verlauf
        onGewaehlt: (a, e) => {
            wurzel.tippe(Rechnen.roh(e, Sprache.deutsch));
            if (!wurzel.breit)
                wurzel.verlaufOffen = false;
        }
        onLeeren: {
            wurzel.verlauf = [];
            speichern.restart();
            feld.forceActiveFocus();
        }
    }

    Einheiten {
        id: einheiten
        visible: wurzel.modus === "einheiten"
        x: wurzel.rand
        y: rechnen.y
        width: parent.width - 2 * wurzel.rand
        height: rechnen.height
        aktiv: visible
    }
}
