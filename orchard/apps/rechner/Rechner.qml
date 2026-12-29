import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "Rechnen.js" as Rechnen
import "Programmierer.js" as Prog

// Rechner: Standard, wissenschaftlich, Programmierer und Einheiten. Große Anzeige, die sich der Länge
// der Rechnung anpasst; der Verlauf steht daneben, wenn Platz ist, sonst kommt er auf Wunsch (Strg+H)
// an die Stelle der Tasten. Alles geht auch mit der Tastatur (F1 zeigt die Kürzel). Gerechnet wird mit
// eigenen Lesern (Rechnen.js, Programmierer.js), nie mit eval.
FocusScope {
    id: wurzel

    readonly property string modus: Einstellungen.wert("rechner.modus", "standard")
    readonly property bool grad: Einstellungen.wert("rechner.grad", true)
    readonly property bool tausender: Einstellungen.wert("rechner.tausender", true)
    readonly property int nachkomma: Einstellungen.wert("rechner.nachkomma", -1)
    readonly property bool merken: Einstellungen.wert("rechner.verlaufMerken", true)
    readonly property bool leuchten: Einstellungen.wert("rechner.tastenLeuchten", true)
    readonly property int basis: Einstellungen.wert("rechner.basis", 10)
    readonly property int bits: Einstellungen.wert("rechner.bits", 64)
    readonly property bool vorz: Einstellungen.wert("rechner.vorzeichen", true)
    readonly property bool prog: modus === "programmierer"
    readonly property bool breit: width >= 760
    readonly property real rand: Math.max(16, (width - 1120) / 2) // auf großen Schirmen nicht zerfließen
    property real knoepfeFrei: 0 // links oben die Fensterknöpfe: die Umschaltleiste beginnt dahinter
    property bool verlaufOffen: false
    property bool hilfeOffen: false
    property bool zweite: false // „2nd“: Umkehrfunktionen und Potenzen auf denselben Tasten
    property real vorher: 0 // „ans“
    property bool fertig: false // gerade „=“ gedrückt: die nächste Ziffer beginnt neu
    property bool falsch: false
    property string grund: ""
    property bool tastatur: false // der Strich im Feld zeigt sich erst, wenn jemand tippt
    property var verlauf: []
    property int blaettern: -1 // ↑/↓ holt frühere Rechnungen ins Feld
    property real speicher: 0
    property string leuchtWert: ""
    readonly property var ergebnis: prog || modus === "einheiten" ? null : Rechnen.rechne(feld.text, grad, vorher)
    readonly property var progErgebnis: prog ? Prog.rechne(feld.text, basis, bits, vorz) : ({ fehler: "leer" })
    readonly property bool gueltig: prog ? progErgebnis.wert !== undefined : ergebnis !== null
    readonly property string dez: Sprache.deutsch ? "," : "."

    focus: true
    Component.onCompleted: feld.forceActiveFocus()

    // --- Anzeige-Texte ---
    function feldText(t) {
        return String(t).replace(/\*/g, "×").replace(/\//g, "÷").replace(/-/g, "−");
    }
    function ergebnisRoh() {
        if (prog)
            return progErgebnis.wert ? Prog.text(progErgebnis.wert, basis, bits, vorz, false) : "";
        return ergebnis === null ? "" : feldText(Rechnen.roh(ergebnis, Sprache.deutsch));
    }
    function ergebnisSchoen() {
        if (prog)
            return progErgebnis.wert ? Prog.text(progErgebnis.wert, basis, bits, vorz, true, tausender ? (Sprache.deutsch ? "." : ",") : "") : "";
        return Rechnen.zeige(ergebnis, Sprache.deutsch, tausender, nachkomma);
    }
    function meldung(g) {
        return g === "klammer" ? Sprache.t("Eine Klammer zu viel", "One bracket too many") : g === "null" ? Sprache.t("Durch null teilen geht nicht", "Can’t divide by zero") : g === "offen" ? Sprache.t("Da fehlt noch etwas", "Something is missing") : g === "gross" ? (prog ? Sprache.t("Passt nicht in " + bits + " Bit", "Doesn’t fit in " + bits + " bits") : Sprache.t("Zu groß zum Rechnen", "Too large to calculate")) : Sprache.t("Das lässt sich nicht ausrechnen", "This cannot be calculated");
    }
    function warum() {
        return prog ? progErgebnis.fehler ?? "" : Rechnen.warum(feld.text);
    }

    // --- Rechnen ---
    function leuchte(w) {
        if (!leuchten)
            return;
        leuchtWert = w;
        leuchtAus.restart();
    }
    function tippe(t) {
        falsch = false;
        const zeichen = /^[-+*/^%!)×÷−&|<>]/.test(t) || t === "²";
        if (fertig) {
            feld.text = zeichen ? feld.text : "";
            feld.cursorPosition = feld.text.length;
        }
        fertig = false;
        tastatur = false;
        blaettern = -1;
        feld.insert(feld.cursorPosition, t);
        feld.forceActiveFocus();
    }
    function gleich() {
        let a = feld.text.trim();
        if (a === "")
            return;
        if (!gueltig) {
            falsch = true;
            grund = warum();
            Klang.spiele("fehler");
            return;
        }
        if (!fertig) {
            let offen = 0; // ergänzte Klammern auch im Verlauf zeigen
            for (const z of a)
                offen += z === "(" ? 1 : z === ")" ? -1 : 0;
            a = a + ")".repeat(Math.max(0, offen));
            const eintrag = prog ? { a: a, e: Prog.zahlWert(progErgebnis.wert, bits, vorz), t: ergebnisSchoen(), b: basis, z: Date.now() } : { a: a, e: ergebnis, z: Date.now() };
            verlauf = [eintrag].concat(verlauf).slice(0, 200);
            speichern.restart();
        }
        if (!prog)
            vorher = ergebnis;
        feld.text = ergebnisRoh();
        feld.cursorPosition = feld.text.length;
        fertig = true;
        blaettern = -1;
    }
    function leeren() {
        feld.text = "";
        fertig = false;
        falsch = false;
        blaettern = -1;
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
        const m = /^[-−]\((.*)\)$/.exec(t);
        feld.text = t === "" ? "−" : m ? m[1] : "−(" + t + ")";
        feld.cursorPosition = feld.text.length;
        fertig = false;
        feld.forceActiveFocus();
    }
    function kopiere() {
        if (gueltig && feld.text.trim() !== "") {
            Quickshell.clipboardText = ergebnisRoh().replace(/−/g, "-").replace(/×/g, "*");
            kopiert.restart();
        }
    }
    function kopiereRechnung() {
        if (gueltig && feld.text.trim() !== "") {
            const a = fertig && verlauf.length > 0 ? verlauf[0].a : feld.text.trim();
            Quickshell.clipboardText = Rechnen.schoen(a) + " = " + ergebnisSchoen();
            kopiert.restart();
        }
    }
    // Speicher: M+ / M− rechnen das Ergebnis dazu, MR holt es, MC löscht.
    function merke(was) {
        if (was === "mc")
            speicher = 0;
        else if (was === "mr")
            tippe(feldText(Rechnen.roh(speicher, Sprache.deutsch)));
        else if (ergebnis !== null)
            speicher += was === "m+" ? ergebnis : -ergebnis;
        else
            return;
        speichern.restart();
        feld.forceActiveFocus();
    }
    function blaettere(r) {
        if (verlauf.length === 0)
            return;
        blaettern = Math.max(-1, Math.min(verlauf.length - 1, blaettern + r));
        feld.text = blaettern < 0 ? "" : verlauf[blaettern].a;
        feld.cursorPosition = feld.text.length;
        fertig = false;
        falsch = false;
    }
    function setzeModus(m) {
        Einstellungen.setze("rechner.modus", m);
        zweite = false;
        if (m !== "einheiten")
            Qt.callLater(() => feld.forceActiveFocus());
    }
    // Programmierer: Basis wechseln rechnet die Zahl im Feld mit um.
    function setzeBasis(b) {
        if (b === basis)
            return;
        const w = progErgebnis.wert;
        Einstellungen.setze("rechner.basis", b);
        if (w)
            feld.text = Prog.text(w, b, bits, vorz, false);
        fertig = w !== undefined;
        feld.forceActiveFocus();
    }
    function setzeBits(n) {
        const w = progErgebnis.wert;
        Einstellungen.setze("rechner.bits", n);
        if (w)
            feld.text = Prog.text(Prog.maske(w, n), basis, n, vorz, false);
        feld.forceActiveFocus();
    }
    function kippeBit(i) {
        const w = progErgebnis.wert ?? (feld.text.trim() === "" ? [0, 0, 0, 0] : null);
        if (!w)
            return;
        feld.text = Prog.text(Prog.kippe(w, i), basis, bits, vorz, false);
        feld.cursorPosition = feld.text.length;
        fertig = false;
        falsch = false;
    }
    function drueck(w) {
        if (w === "#leeren")
            leeren();
        else if (w === "#zurueck")
            zurueck();
        else if (w === "#vorzeichen")
            vorzeichen();
        else if (w === "#gleich")
            gleich();
        else if (w === "#grad") {
            Einstellungen.setze("rechner.grad", !grad);
            feld.forceActiveFocus();
        } else {
            tippe(w);
            zweite = false; // wie beim Taschenrechner: gilt für eine Taste
        }
    }
    // Menüpunkte aus der Leiste
    function menue(id) {
        if (id.startsWith("modus."))
            setzeModus(id.slice(6));
        else if (id === "rechner.verlauf")
            verlaufOffen = !verlaufOffen;
        else if (id === "rechner.kopieren")
            kopiere();
        else if (id === "rechner.rechnungKopieren")
            kopiereRechnung();
        else if (id === "rechner.verlaufLeeren")
            leereVerlauf();
        else if (id === "rechner.tasten")
            hilfeOffen = !hilfeOffen;
    }
    function leereVerlauf() {
        verlauf = [];
        speichern.restart();
        feld.forceActiveFocus();
    }

    // --- Tastatur: alles, was die Tasten können, und mehr ---
    function tasteGedrueckt(e) {
        const strg = e.modifiers & Qt.ControlModifier, umsch = e.modifiers & Qt.ShiftModifier;
        if (strg) {
            if (e.key >= Qt.Key_1 && e.key <= Qt.Key_4)
                setzeModus(["standard", "wissenschaft", "programmierer", "einheiten"][e.key - Qt.Key_1]);
            else if (e.key === Qt.Key_C && umsch)
                kopiereRechnung();
            else if (e.key === Qt.Key_C && feld.selectedText === "")
                kopiere();
            else if (e.key === Qt.Key_H)
                verlaufOffen = !verlaufOffen;
            else if (e.key === Qt.Key_D && modus === "wissenschaft")
                Einstellungen.setze("rechner.grad", !grad);
            else if (e.key === Qt.Key_M && !prog)
                merke(umsch ? "m-" : "m+");
            else if (e.key === Qt.Key_R && !prog)
                merke("mr");
            else if (e.key === Qt.Key_Backspace) {
                leeren();
                leuchte("#leeren");
            } else
                return false;
            return true;
        }
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.text === "=") {
            gleich();
            leuchte("#gleich");
        } else if (e.key === Qt.Key_Escape) {
            if (hilfeOffen)
                hilfeOffen = false;
            else if (feld.text === "" && verlaufOffen && !breit)
                verlaufOffen = false;
            else
                leeren();
            leuchte("#leeren");
        } else if (e.key === Qt.Key_F1 || e.text === "?")
            hilfeOffen = !hilfeOffen;
        else if (e.key === Qt.Key_F9) {
            vorzeichen();
            leuchte("#vorzeichen");
        } else if (e.key === Qt.Key_Up)
            blaettere(1);
        else if (e.key === Qt.Key_Down)
            blaettere(-1);
        else if (e.key === Qt.Key_Backspace && fertig) {
            leeren();
            leuchte("#zurueck");
        } else {
            if (e.key === Qt.Key_Backspace)
                leuchte("#zurueck");
            const t = e.text;
            if (t.length !== 1 || e.modifiers & Qt.AltModifier)
                return false;
            // Programmierer: nur Ziffern der Basis und Rechenzeichen, alles andere würde nur stören
            if (prog && /\S/.test(t) && !/[0-9a-f&|^~<>+\-*/%()×÷−xo_']/i.test(t))
                return true;
            const hexNah = /0x[0-9a-f_']*$/i.test(feld.text.slice(0, feld.cursorPosition)); // nach „0x“ gelten Hex-Ziffern
            if (prog && /[0-9a-f]/i.test(t) && !Prog.erlaubt(t, hexNah ? 16 : basis) && !(t.toLowerCase() === "b" && basis <= 10))
                return true;
            const w = t === "*" ? "×" : t === "/" ? "÷" : t === "-" ? "−" : t === "," || t === "." ? dez : prog ? t.toUpperCase() : t;
            leuchte(w);
            return false;
        }
        return true;
    }

    // --- Verlauf und Speicher, über Neustarts hinweg ---
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/rechner.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: {
            if (!wurzel.merken)
                return;
            try {
                const o = JSON.parse(text() || "{}");
                if (Array.isArray(o.verlauf))
                    wurzel.verlauf = o.verlauf.filter(x => x && typeof x.a === "string" && typeof x.e === "number" && (x.t === undefined || typeof x.t === "string")).slice(0, 200);
                if (typeof o.speicher === "number" && isFinite(o.speicher))
                    wurzel.speicher = o.speicher;
            } catch (e) {}
        }
    }
    onMerkenChanged: speichern.restart()
    Timer {
        id: speichern
        interval: 500
        onTriggered: datei.setText(JSON.stringify(wurzel.merken ? { verlauf: wurzel.verlauf, speicher: wurzel.speicher } : {}) + "\n")
    }
    Timer {
        id: kopiert
        interval: 1400
    }
    Timer {
        id: leuchtAus
        interval: 140
        onTriggered: wurzel.leuchtWert = ""
    }

    Keys.onPressed: e => {
        if (tasteGedrueckt(e))
            e.accepted = true;
    }

    // --- Aufbau ---
    Item {
        id: kopf
        x: Math.max(wurzel.rand, wurzel.knoepfeFrei)
        y: 12
        width: parent.width - x - wurzel.rand
        height: 40
        Wahl {
            anchors.verticalCenter: parent.verticalCenter
            knapp: kopf.width < 600
            werte: [["standard", "Standard", "Basic", "calculate"], ["wissenschaft", "Wissenschaft", "Scientific", "function"], ["programmierer", "Programmierer", "Programmer", "code"], ["einheiten", "Einheiten", "Units", "straighten"]]
            wert: wurzel.modus
            onGewaehlt: id => wurzel.setzeModus(id)
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Knopf {
                flach: true
                symbol: "keyboard"
                aktiv: wurzel.hilfeOffen
                Accessible.name: Sprache.t("Tastenkürzel", "Keyboard shortcuts")
                onGedrueckt: wurzel.hilfeOffen = !wurzel.hilfeOffen
            }
            Knopf {
                visible: !wurzel.breit && wurzel.modus !== "einheiten"
                flach: !wurzel.verlaufOffen
                symbol: "history"
                aktiv: wurzel.verlaufOffen
                Accessible.name: Sprache.t("Verlauf", "History")
                onGedrueckt: wurzel.verlaufOffen = !wurzel.verlaufOffen
            }
        }
    }

    Item {
        id: rechnen
        visible: wurzel.modus !== "einheiten" && (wurzel.breit || !wurzel.verlaufOffen)
        x: wurzel.rand
        y: kopf.y + kopf.height + 10
        width: wurzel.breit ? Math.min(wurzel.modus === "standard" ? 440 : 700, parent.width * 0.64) : parent.width - 2 * wurzel.rand
        height: parent.height - y - 12

        // Anzeige
        Item {
            id: anzeige
            x: 12
            y: 0
            width: parent.width - 24
            height: Math.max(118, Math.min(190, rechnen.height * (wurzel.prog ? 0.2 : 0.3)))
            readonly property int gross: Math.max(30, Math.min(wurzel.prog ? 52 : 76, height * 0.46))

            // Oben: Zustand links (2nd, Grad, Speicher, Bits), die letzte Rechnung rechts
            Row {
                id: zustand
                anchors.left: parent.left
                anchors.top: parent.top
                spacing: 4
                Knopf {
                    visible: wurzel.modus === "wissenschaft"
                    height: 26
                    text: "2nd"
                    aktiv: wurzel.zweite
                    flach: !wurzel.zweite
                    Accessible.name: Sprache.t("Zweite Belegung", "Second functions")
                    onGedrueckt: {
                        wurzel.zweite = !wurzel.zweite;
                        feld.forceActiveFocus();
                    }
                }
                Repeater {
                    model: wurzel.modus === "wissenschaft" ? [["MC", "mc", "Speicher löschen", "Clear memory"], ["MR", "mr", "Speicher abrufen", "Recall memory"], ["M+", "m+", "Zum Speicher addieren", "Add to memory"], ["M−", "m-", "Vom Speicher abziehen", "Subtract from memory"]] : []
                    Knopf {
                        required property var modelData
                        height: 26
                        flach: true
                        text: modelData[0]
                        enabled: modelData[1] === "m+" || modelData[1] === "m-" ? wurzel.ergebnis !== null : wurzel.speicher !== 0
                        Accessible.name: Sprache.t(modelData[2], modelData[3])
                        onGedrueckt: wurzel.merke(modelData[1])
                    }
                }
                Knopf {
                    visible: wurzel.prog
                    height: 26
                    flach: true
                    text: wurzel.bits + " Bit"
                    Accessible.name: Sprache.t("Wortbreite wechseln", "Change word size")
                    onGedrueckt: wurzel.setzeBits(wurzel.bits === 64 ? 8 : wurzel.bits * 2)
                }
                Knopf {
                    visible: wurzel.prog
                    height: 26
                    flach: true
                    text: wurzel.vorz ? Sprache.t("mit Vorzeichen", "signed") : Sprache.t("ohne Vorzeichen", "unsigned")
                    onGedrueckt: {
                        Einstellungen.setze("rechner.vorzeichen", !wurzel.vorz);
                        feld.forceActiveFocus();
                    }
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: wurzel.modus === "wissenschaft" && !wurzel.grad || wurzel.speicher !== 0 && !wurzel.prog
                    leftPadding: 6
                    stufe: "abschnitt"
                    color: Optik.akzent
                    text: [wurzel.modus === "wissenschaft" && !wurzel.grad ? "RAD" : "", wurzel.speicher !== 0 && !wurzel.prog ? "M" : ""].filter(x => x).join(" · ")
                }
            }
            Schrift {
                anchors.right: parent.right
                anchors.left: zustand.right
                anchors.leftMargin: 10
                anchors.verticalCenter: zustand.verticalCenter
                height: 26
                horizontalAlignment: Text.AlignRight
                stufe: "klein"
                text: wurzel.fertig && wurzel.verlauf.length > 0 ? Rechnen.schoen(wurzel.verlauf[0].a) + " =" : ""
                elide: Text.ElideLeft
            }

            // Die Rechnung: groß, und kleiner, je länger sie wird – nie abgeschnitten
            TextMetrics {
                id: mass
                font.family: Optik.schrift
                font.pixelSize: anzeige.gross
                font.weight: feld.font.weight
                font.features: ({ tnum: 1 }) // Ziffern gleich breit wie im Feld
                text: feld.text === "" ? "0" : feld.text
            }
            TextInput {
                id: feld
                anchors.right: parent.right
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 2
                horizontalAlignment: TextInput.AlignRight
                clip: true
                color: wurzel.falsch ? Optik.warnung : Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                font.family: Optik.schrift
                font.pixelSize: Math.max(18, Math.min(anzeige.gross, Math.floor(anzeige.gross * (width - 14) * 0.96 / Math.max(1, mass.advanceWidth))))
                font.weight: wurzel.fertig ? Font.Medium : Font.Light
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
                // Nach „=“ beginnt eine neue Zahl von vorn, ein Rechenzeichen rechnet weiter.
                Keys.onPressed: e => {
                    wurzel.tastatur = true;
                    if (wurzel.tasteGedrueckt(e)) {
                        e.accepted = true;
                        return;
                    }
                    if (wurzel.fertig && /^[0-9a-zπ√(.,]$/i.test(e.text) && !(e.modifiers & Qt.ControlModifier))
                        text = "";
                    e.accepted = false;
                }
                onTextEdited: {
                    wurzel.fertig = false;
                    wurzel.falsch = false;
                    wurzel.blaettern = -1;
                    // Echte Rechenzeichen statt * / -, ohne dass der Strich springt
                    if (/[*\/-]/.test(text)) {
                        const c = cursorPosition;
                        text = wurzel.feldText(text);
                        cursorPosition = c;
                    }
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: feld.text === ""
                    text: "0"
                    leise: true
                    font.pixelSize: feld.font.pixelSize
                    font.weight: Font.Light
                }
            }
            // Unten: das Ergebnis schon beim Tippen, ein Fehler mit Grund oder „Kopiert“. Ein Klick kopiert.
            Schrift {
                id: vorschau
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: parent.width
                horizontalAlignment: Text.AlignRight
                stufe: "ueberschrift"
                font.weight: Font.Normal
                font.features: ({ tnum: 1 })
                readonly property string live: wurzel.warum()
                color: wurzel.falsch || (!wurzel.gueltig && (live === "null" || live === "klammer" || live === "gross")) ? Optik.warnung : kopiert.running ? Optik.gut : Optik.leise
                text: kopiert.running ? Sprache.t("Kopiert", "Copied") : wurzel.falsch ? wurzel.meldung(wurzel.grund) : !wurzel.gueltig && feld.text.trim() !== "" && (live === "null" || live === "klammer" || live === "gross") ? wurzel.meldung(live) : !wurzel.fertig && wurzel.gueltig && feld.text.trim() !== wurzel.ergebnisRoh() ? "= " + wurzel.ergebnisSchoen() : ""
                elide: Text.ElideLeft
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.kopiere()
                }
            }
        }

        // Programmierer: alle vier Basen und die Bits
        Loader {
            id: progTeil
            active: wurzel.prog
            visible: active
            x: 12
            anchors.top: anzeige.bottom
            anchors.topMargin: active ? 8 : 0
            width: parent.width - 24
            height: active ? item?.implicitHeight ?? 0 : 0
            sourceComponent: ProgrammierTeil {
                wert: wurzel.progErgebnis.wert ?? (feld.text.trim() === "" ? [0, 0, 0, 0] : null)
                basis: wurzel.basis
                bits: wurzel.bits
                vorz: wurzel.vorz
                trenner: wurzel.tausender ? (Sprache.deutsch ? "." : ",") : ""
                platz: rechnen.height
                onBasisGewaehlt: b => wurzel.setzeBasis(b)
                onBitGekippt: i => wurzel.kippeBit(i)
            }
        }

        // Tasten
        TastenFeld {
            id: tasten
            anchors.top: progTeil.bottom
            anchors.topMargin: 6
            width: parent.width
            height: parent.height - y
            spalten: wurzel.modus === "standard" ? 4 : 7
            zeilen: 5
            leuchtWert: wurzel.leuchtWert
            onGedrueckt: w => wurzel.drueck(w)
            tasten: {
                const p = wurzel.prog, b = wurzel.basis, dx = wurzel.modus === "standard" ? 0 : 3;
                const aus = z => p && !Prog.erlaubt(z, b);
                const z = (t, s, r) => [t, t, "zahl", "", s, r, 1, aus(t)];
                const l = [["C", "#leeren", "leise", "", dx, 0], ["", "#zurueck", "leise", "backspace", dx + 1, 0], ["%", "%", "leise", "", dx + 2, 0], ["÷", "÷", "zeichen", "", dx + 3, 0],
                    z("7", dx, 1), z("8", dx + 1, 1), z("9", dx + 2, 1), ["×", "×", "zeichen", "", dx + 3, 1],
                    z("4", dx, 2), z("5", dx + 1, 2), z("6", dx + 2, 2), ["−", "−", "zeichen", "", dx + 3, 2],
                    z("1", dx, 3), z("2", dx + 1, 3), z("3", dx + 2, 3), ["+", "+", "zeichen", "", dx + 3, 3],
                    ["=", "#gleich", "gleich", "", dx + 3, 4]];
                if (p)
                    l.push(["0", "0", "zahl", "", dx, 4, 3]);
                else
                    l.push(["±", "#vorzeichen", "leise", "", dx, 4], z("0", dx + 1, 4), [wurzel.dez, wurzel.dez, "zahl", "", dx + 2, 4]);
                let links = [];
                if (wurzel.modus === "wissenschaft")
                    links = wurzel.zweite ? [["(", "("], [")", ")"], ["x³", "^3"], ["sin⁻¹", "asin("], ["cos⁻¹", "acos("], ["tan⁻¹", "atan("], ["eˣ", "e^("], ["10ˣ", "10^("], ["|x|", "abs("], ["π", "π"], ["e", "e"], ["xʸ", "^"], ["n!", "!"], ["1/x", "1÷"], [wurzel.grad ? "DEG" : "RAD", "#grad"]] : [["(", "("], [")", ")"], ["x²", "^2"], ["sin", "sin("], ["cos", "cos("], ["tan", "tan("], ["ln", "ln("], ["log", "log("], ["√", "√"], ["π", "π"], ["e", "e"], ["xʸ", "^"], ["n!", "!"], ["1/x", "1÷"], [wurzel.grad ? "DEG" : "RAD", "#grad"]];
                else if (p)
                    links = [["AND", "&"], ["OR", "|"], ["XOR", "^"], ["NOT", "~"], ["<<", "<<"], [">>", ">>"], ["D", "D"], ["E", "E"], ["F", "F"], ["A", "A"], ["B", "B"], ["C", "C"], ["(", "("], [")", ")"], ["±", "#vorzeichen"]];
                links.forEach((k, i) => l.push([k[0], k[1], "leise", "", i % 3, Math.floor(i / 3), 1, p && /^[A-F]$/.test(k[1]) && b < 16]));
                if (p)
                    l[0][0] = "AC"; // „C“ ist hier eine Ziffer
                return l;
            }
        }
    }

    Verlauf {
        visible: wurzel.modus !== "einheiten" && (wurzel.breit || wurzel.verlaufOffen)
        x: wurzel.breit ? rechnen.x + rechnen.width + 14 : wurzel.rand
        y: rechnen.y
        width: parent.width - x - wurzel.rand
        height: rechnen.height
        liste: wurzel.verlauf
        tausender: wurzel.tausender
        nachkomma: wurzel.nachkomma
        onGewaehlt: (a, e) => {
            wurzel.tippe(wurzel.prog ? Prog.text(Prog.aus(e), wurzel.basis, wurzel.bits, wurzel.vorz, false) : wurzel.feldText(Rechnen.roh(e, Sprache.deutsch)));
            if (!wurzel.breit)
                wurzel.verlaufOffen = false;
        }
        onBearbeiten: a => {
            feld.text = a;
            feld.cursorPosition = a.length;
            wurzel.fertig = false;
            wurzel.falsch = false;
            feld.forceActiveFocus();
            if (!wurzel.breit)
                wurzel.verlaufOffen = false;
        }
        onEntfernen: i => {
            const l = wurzel.verlauf.slice();
            l.splice(i, 1);
            wurzel.verlauf = l;
            speichern.restart();
        }
        onLeeren: wurzel.leereVerlauf()
    }

    Loader {
        id: einheiten
        active: wurzel.modus === "einheiten"
        visible: active
        x: wurzel.rand
        y: rechnen.y
        width: parent.width - 2 * wurzel.rand
        height: rechnen.height
        sourceComponent: Einheiten {
            aktiv: true
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.hilfeOffen
        z: 10
        sourceComponent: Tastenhilfe {
            onZu: {
                wurzel.hilfeOffen = false;
                feld.forceActiveFocus();
            }
        }
    }
}
