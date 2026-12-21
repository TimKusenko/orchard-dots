import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "../dateien" as D
import "Zeilen.js" as Zeilen

// Notizen: links die Liste, rechts die offene Notiz. Speichert von selbst, kurz nach dem Tippen.
FocusScope {
    id: wurzel

    property string argument: ""
    readonly property string ordner: {
        const o = Einstellungen.wert("notizen.ordner", "~/Documents/Notizen");
        return o.startsWith("~/") ? Quickshell.env("HOME") + o.slice(1) : o;
    }
    readonly property var angeheftet: Einstellungen.wert("notizen.angeheftet", [])
    property var alle: []
    property var ordnerListe: []
    property bool geladen: false
    property bool fehlt: false
    property string filter: "" // Unterordner
    property var treffer: null // Volltextsuche: pfad → Stelle
    property string offen: "" // relativer Pfad der offenen Notiz
    property bool schreibt: false
    property bool geaendert: false
    property string meldung: ""
    readonly property var gezeigt: {
        const f = suche.text.trim().toLowerCase();
        const l = alle.filter(n => (filter === "" || n.ordner === filter || n.ordner.startsWith(filter + "/")) && (f === "" || n.titel.toLowerCase().includes(f) || treffer !== null && treffer[n.pfad] !== undefined));
        return l.map(n => Object.assign({ gruppe: angeheftet.indexOf(n.pfad) >= 0 ? "a" : "b" }, n)).sort((a, b) => a.gruppe.localeCompare(b.gruppe) || b.zeit - a.zeit);
    }
    readonly property var notiz: alle.find(n => n.pfad === offen) ?? null

    focus: true
    Component.onCompleted: lies()
    onOrdnerChanged: {
        schliesse();
        lies();
    }

    function ganz(rel) {
        return ordner.replace(/\/$/, "") + "/" + rel;
    }
    function lies() {
        liste.rufe(["orchard-notizen", "liste", "-"], JSON.stringify({ ordner: ordner }));
    }
    function oeffne(rel) {
        if (rel === offen)
            return;
        sofort();
        offen = rel;
        geaendert = false;
        const t = datei.oeffne(ganz(rel));
        flaeche.text = t;
        geaendert = false;
        schreibt = t.trim() === "";
        if (schreibt)
            Qt.callLater(() => flaeche.forceActiveFocus());
    }
    function schliesse() {
        sofort();
        offen = "";
        datei.schliesse();
        flaeche.text = "";
        geaendert = false;
    }
    // Ausstehendes sofort speichern (Wechsel, Schließen).
    // Beim Tippen: speichern, außer bei einem Konflikt (dann entscheidet der Banner).
    function speichereJetzt() {
        if (geaendert && offen !== "" && datei.speichere(flaeche.text, false)) {
            geaendert = false;
            merkeStand();
        }
    }
    // Beim Verlassen der Notiz (Wechsel, neu, umbenennen, schließen): nie etwas verwerfen.
    function sofort() {
        speichern.stop();
        if (!geaendert || offen === "")
            return;
        speichereJetzt();
        if (geaendert && (datei.konflikt || datei.nurLesen)) {
            // Wechsel, neue Notiz, Umbenennen oder Schließen mitten im Konflikt: die eigene Fassung
            // nicht verwerfen, sondern als Kopie daneben legen.
            const p = datei.sichereKopie(flaeche.text, Sprache.t("Konflikt", "conflict"));
            if (p !== "") {
                geaendert = false;
                melde(Sprache.t("Deine Fassung liegt als Kopie daneben", "Your version was saved as a copy next to it"));
                lies();
            }
        }
    }
    function merkeStand() {
        // Liste ohne neues Einlesen auffrischen: Zeit und Anfang der offenen Notiz
        const i = alle.findIndex(n => n.pfad === offen);
        if (i < 0)
            return;
        const l = alle.slice(), t = flaeche.text;
        l[i] = Object.assign({}, l[i], { zeit: Math.floor(Date.now() / 1000), anfang: t.replace(/^[#>\-*+\s\[\]xX]+/gm, "").replace(/[*_~`]/g, "").replace(/\s+/g, " ").trim().slice(0, 200), offen: (t.match(/^\s*[-*+]\s+\[ \]/gm) || []).length, fertig: (t.match(/^\s*[-*+]\s+\[[xX]\]/gm) || []).length });
        alle = l;
    }
    function neu() {
        sofort();
        rufe.weiter = o => {
            lies();
            wurzel.offen = "";
            Qt.callLater(() => {
                wurzel.oeffne(o.pfad);
                titel.forceActiveFocus();
                titel.selectAll();
            });
        };
        rufe.rufe(["orchard-notizen", "neu", "-"], JSON.stringify({ ordner: ordner, unter: filter }));
    }
    function umbenennen(name) {
        if (offen === "" || name.trim() === "" || name === notiz?.titel)
            return;
        sofort();
        rufe.weiter = o => {
            const alt = offen, a = angeheftet.indexOf(alt);
            if (a >= 0)
                Einstellungen.setze("notizen.angeheftet", angeheftet.map(x => x === alt ? o.pfad : x));
            offen = "";
            lies();
            Qt.callLater(() => wurzel.oeffne(o.pfad));
        };
        rufe.rufe(["orchard-notizen", "benenne", "-"], JSON.stringify({ ordner: ordner, pfad: offen, titel: name }));
    }
    function anheften(rel) {
        Einstellungen.setze("notizen.angeheftet", angeheftet.indexOf(rel) >= 0 ? angeheftet.filter(x => x !== rel) : angeheftet.concat([rel]));
    }
    function wegwerfen(rel) {
        const n = alle.find(x => x.pfad === rel);
        rueckfrage.frage(Sprache.t("In den Papierkorb?", "Move to trash?"), "„" + (n?.titel ?? rel) + "“", Sprache.t("Papierkorb", "Trash"), true, () => {
            if (rel === offen) {
                sofort();
                offen = "";
                datei.schliesse();
            }
            rufe.weiter = () => {
                Einstellungen.setze("notizen.angeheftet", angeheftet.filter(x => x !== rel));
                lies();
            };
            rufe.rufe(["orchard-notizen", "papierkorb", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
        });
    }
    // Konflikt: keine Fassung geht verloren, die jeweils andere landet als Kopie daneben.
    function behalteMeine() {
        const draussen = datei.aufPlatte();
        rufe.weiter = () => {
            if (datei.speichere(flaeche.text, true))
                geaendert = false;
            lies();
        };
        rufe.rufe(["orchard-notizen", "sichere", "-"], JSON.stringify({ ordner: ordner, pfad: offen, text: draussen }));
    }
    function nimmDraussen() {
        const meine = flaeche.text, rel = offen;
        rufe.weiter = () => {
            geaendert = false;
            offen = "";
            lies();
            Qt.callLater(() => wurzel.oeffne(rel));
        };
        rufe.rufe(["orchard-notizen", "sichere", "-"], JSON.stringify({ ordner: ordner, pfad: rel, text: meine }));
    }
    function ordnerWaehlen() {
        ordnerFrage.auf();
        ordnerFeld.text = Einstellungen.wert("notizen.ordner", "~/Documents/Notizen");
        ordnerFeld.feld.forceActiveFocus();
        ordnerFeld.feld.selectAll();
    }
    function melde(t) {
        meldung = t;
        weg.restart();
    }

    Timer {
        id: weg
        interval: 6000
        onTriggered: wurzel.meldung = ""
    }
    Timer {
        id: speichern
        interval: 700
        onTriggered: wurzel.speichereJetzt()
    }
    Timer {
        id: volltext
        interval: 250
        onTriggered: {
            if (suche.text.trim() === "")
                wurzel.treffer = null;
            else
                sucher.rufe(["orchard-notizen", "suche", "-"], JSON.stringify({ ordner: wurzel.ordner, text: suche.text }));
        }
    }
    Datei {
        id: datei
        onVonAussen: t => {
            if (wurzel.geaendert)
                datei.konflikt = true;
            else {
                datei.basis = datei.draussen;
                datei.konflikt = false;
                const c = flaeche.cursorPosition;
                flaeche.text = t;
                flaeche.cursorPosition = Math.min(c, t.length);
                wurzel.geaendert = false;
            }
        }
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive)
                wurzel.lies(); // draußen angelegte Notizen tauchen auf, ohne ständiges Nachsehen
            else
                wurzel.speichereJetzt();
        }
    }
    Ruf {
        id: liste
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                wurzel.alle = neu;
                wurzel.ordnerListe = o.ordner ?? [];
                wurzel.fehlt = o.fehlt === true;
                wurzel.geladen = true;
                neu = [];
                if (wurzel.argument !== "") {
                    const a = wurzel.argument;
                    wurzel.argument = "";
                    const n = wurzel.alle.find(x => wurzel.ganz(x.pfad) === a || x.pfad === a);
                    if (n)
                        wurzel.oeffne(n.pfad);
                } else if (wurzel.offen === "" && wurzel.gezeigt.length > 0 && !wurzel.schreibt)
                    wurzel.oeffne(wurzel.gezeigt[0].pfad);
            }
        }
        onFertig: (code, m) => {
            neu = [];
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: sucher
        onZeile: o => {
            const t = {};
            for (const x of o.treffer ?? [])
                t[x.pfad] = x.stelle;
            wurzel.treffer = t;
        }
    }
    Ruf {
        id: rufe
        reihe: true
        property var weiter: null
        onZeile: o => {
            const w = weiter;
            weiter = null;
            if (w)
                w(o);
        }
        onFertig: (code, m) => {
            if (code !== 0) {
                weiter = null;
                wurzel.melde(m);
            }
        }
    }

    Keys.onPressed: e => {
        const strg = e.modifiers & Qt.ControlModifier;
        if (strg && e.key === Qt.Key_N)
            neu();
        else if (strg && e.key === Qt.Key_F)
            suche.feld.forceActiveFocus();
        else if (strg && e.key === Qt.Key_E && offen !== "")
            schreibt = !schreibt;
        else if (strg && e.key === Qt.Key_S)
            speichereJetzt();
        else if (e.key === Qt.Key_Escape && schreibt && flaeche.text.trim() !== "")
            schreibt = false;
        else
            return;
        e.accepted = true;
    }

    // --- Links: Liste ---
    Karte {
        id: seite
        x: 10
        y: 10
        width: Math.max(230, Math.min(300, wurzel.width * 0.3))
        height: parent.height - 20
        radius: Optik.kartenRundung + 2
        Schrift {
            id: kopf
            x: 18
            y: 18
            text: Sprache.t("Notizen", "Notes")
            groesse: Optik.gross + 5
            font.weight: Font.Bold
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: kopf.verticalCenter
            flach: true
            symbol: "edit_square"
            Accessible.name: Sprache.t("Neue Notiz", "New note")
            onGedrueckt: wurzel.neu()
        }
        Suchfeld {
            id: suche
            x: 10
            anchors.top: kopf.bottom
            anchors.topMargin: 12
            width: parent.width - 20
            hinweis: Sprache.t("Suchen", "Search")
            onTextChanged: volltext.restart()
            Keys.onEscapePressed: text = ""
            Keys.onDownPressed: if (wurzel.gezeigt.length > 0)
                wurzel.oeffne(wurzel.gezeigt[0].pfad)
            onAngenommen: if (wurzel.gezeigt.length > 0)
                wurzel.oeffne(wurzel.gezeigt[0].pfad)
        }
        Flow {
            id: ordnerWahl
            visible: wurzel.ordnerListe.length > 0
            x: 10
            anchors.top: suche.bottom
            anchors.topMargin: 8
            width: parent.width - 20
            spacing: 4
            Repeater {
                model: wurzel.ordnerListe.length > 0 ? [""].concat(wurzel.ordnerListe.filter(o => o.indexOf("/") < 0)) : []
                Knopf {
                    required property string modelData
                    height: 28
                    flach: wurzel.filter !== modelData
                    aktiv: wurzel.filter === modelData
                    symbol: modelData === "" ? "" : "folder"
                    symbolGroesse: 15
                    text: modelData === "" ? Sprache.t("Alle", "All") : modelData
                    onGedrueckt: wurzel.filter = modelData
                }
            }
        }
        Liste {
            id: ansicht
            anchors {
                top: ordnerWahl.visible ? ordnerWahl.bottom : suche.bottom
                topMargin: 8
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 6
            }
            model: wurzel.gezeigt
            gewaehlt: wurzel.offen
            angeheftet: wurzel.angeheftet
            stellen: wurzel.treffer ?? {}
            onOeffne: p => wurzel.oeffne(p)
            onMenue: (n, x, y) => {
                const p = ansicht.mapToItem(wurzel, x, y);
                menue.zeige(p.x, p.y, [
                    { symbol: "push_pin", text: wurzel.angeheftet.indexOf(n.pfad) >= 0 ? Sprache.t("Loslösen", "Unpin") : Sprache.t("Anheften", "Pin"), tun: () => wurzel.anheften(n.pfad) },
                    null,
                    { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(n.pfad) }
                ]);
            }
        }
        Schrift {
            anchors.centerIn: ansicht
            visible: wurzel.geladen && wurzel.gezeigt.length === 0 && wurzel.alle.length > 0
            text: Sprache.t("Nichts gefunden", "Nothing found")
            leise: true
        }
    }

    // --- Rechts: die Notiz ---
    Item {
        id: rechts
        anchors {
            left: seite.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            leftMargin: 10
        }
        readonly property real spalte: Math.min(width - 56, 760) // lesbare Zeilenlänge

        // Leer
        Column {
            anchors.centerIn: parent
            visible: wurzel.offen === ""
            spacing: 12
            width: Math.min(360, parent.width - 40)
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "sticky_note_2"
                groesse: 64
                color: Optik.akzent
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: !wurzel.geladen ? "" : wurzel.alle.length === 0 ? Sprache.t("Noch keine Notizen", "No notes yet") : Sprache.t("Wähle links eine Notiz", "Pick a note on the left")
                groesse: Optik.gross + 5
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: Sprache.t("Gespeichert wird als Markdown in %1", "Saved as Markdown in %1").arg(Einstellungen.wert("notizen.ordner", "~/Documents/Notizen"))
                leise: true
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Knopf {
                    aktiv: true
                    symbol: "edit_square"
                    text: Sprache.t("Neue Notiz", "New note")
                    onGedrueckt: wurzel.neu()
                }
                Knopf {
                    symbol: "folder_open"
                    text: Sprache.t("Ordner …", "Folder …")
                    onGedrueckt: wurzel.ordnerWaehlen()
                }
            }
        }

        // Kopf der Notiz
        Item {
            id: notizKopf
            visible: wurzel.offen !== ""
            x: (parent.width - rechts.spalte) / 2
            y: 14
            width: rechts.spalte
            height: 56
            TextInput {
                id: titel
                anchors.left: parent.left
                anchors.right: knoepfe.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.notiz?.titel ?? ""
                color: Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                font.family: Optik.schrift
                font.pixelSize: 26
                font.weight: Font.Bold
                clip: true
                selectByMouse: true
                Accessible.name: Sprache.t("Titel", "Title")
                onAccepted: {
                    wurzel.umbenennen(text);
                    flaeche.forceActiveFocus();
                }
                onActiveFocusChanged: if (!activeFocus && text !== (wurzel.notiz?.titel ?? ""))
                    wurzel.umbenennen(text)
                Keys.onEscapePressed: {
                    text = wurzel.notiz?.titel ?? "";
                    flaeche.forceActiveFocus();
                }
                Keys.onDownPressed: flaeche.forceActiveFocus()
            }
            Row {
                id: knoepfe
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 6
                    text: datei.nurLesen ? Sprache.t("Nur lesen", "Read-only") : wurzel.geaendert ? "…" : Sprache.t("Gespeichert", "Saved")
                    leise: true
                    groesse: Optik.klein
                }
                Knopf {
                    flach: true
                    symbol: wurzel.schreibt ? "chrome_reader_mode" : "edit"
                    enabled: !datei.nurLesen
                    Accessible.name: wurzel.schreibt ? Sprache.t("Lesen (Strg+E)", "Read (Ctrl+E)") : Sprache.t("Schreiben (Strg+E)", "Write (Ctrl+E)")
                    onGedrueckt: {
                        wurzel.schreibt = !wurzel.schreibt;
                        if (wurzel.schreibt)
                            flaeche.forceActiveFocus();
                    }
                }
                Knopf {
                    flach: true
                    symbol: "push_pin"
                    aktiv: wurzel.angeheftet.indexOf(wurzel.offen) >= 0
                    Accessible.name: Sprache.t("Anheften", "Pin")
                    onGedrueckt: wurzel.anheften(wurzel.offen)
                }
                Knopf {
                    id: mehr
                    flach: true
                    symbol: "more_horiz"
                    Accessible.name: Sprache.t("Mehr", "More")
                    onGedrueckt: {
                        const p = mehr.mapToItem(wurzel, 0, mehr.height + 4);
                        menue.zeige(p.x - 220, p.y, [
                            { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(wurzel.offen)]) },
                            { symbol: "drive_folder_upload", text: Sprache.t("Notizordner wählen …", "Choose notes folder …"), tun: () => wurzel.ordnerWaehlen() },
                            null,
                            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(wurzel.offen) }
                        ], 260);
                    }
                }
            }
        }

        // Konflikt
        Rectangle {
            id: konflikt
            visible: datei.konflikt
            x: notizKopf.x
            anchors.top: notizKopf.bottom
            width: rechts.spalte
            height: visible ? 92 : 0
            radius: Optik.kartenRundung
            color: Qt.alpha(Optik.warnung, 0.18)
            border.width: 1
            border.color: Qt.alpha(Optik.warnung, 0.5)
            Schrift {
                x: 16
                y: 12
                width: parent.width - 32
                text: Sprache.t("Die Notiz wurde woanders geändert.", "The note was changed elsewhere.")
                font.weight: Font.DemiBold
            }
            Schrift {
                x: 16
                y: 32
                width: parent.width - 32
                text: Sprache.t("Nichts geht verloren: die andere Fassung kommt als Kopie daneben.", "Nothing is lost: the other version is kept as a copy next to it.")
                leise: true
                groesse: Optik.klein
            }
            Row {
                x: 12
                y: 52
                spacing: 6
                Knopf {
                    height: 30
                    aktiv: true
                    text: Sprache.t("Meine behalten", "Keep mine")
                    onGedrueckt: wurzel.behalteMeine()
                }
                Knopf {
                    height: 30
                    text: Sprache.t("Die andere laden", "Load the other")
                    onGedrueckt: wurzel.nimmDraussen()
                }
            }
        }

        Flickable {
            id: blatt
            visible: wurzel.offen !== ""
            anchors {
                top: konflikt.bottom
                topMargin: 8
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            contentHeight: (wurzel.schreibt ? flaeche.height : lesen.height) + 80
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            function zeige(r) {
                if (r.y < contentY)
                    contentY = Math.max(0, r.y - 20);
                else if (r.y + r.height > contentY + height - 30)
                    contentY = r.y + r.height - height + 60;
            }
            TextEdit {
                id: flaeche
                visible: wurzel.schreibt
                x: (blatt.width - rechts.spalte) / 2
                width: rechts.spalte
                height: Math.max(implicitHeight, blatt.height - 60)
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                font.family: Optik.schrift
                font.pixelSize: Optik.gross + 2
                selectByMouse: true
                persistentSelection: false
                readOnly: datei.nurLesen
                tabStopDistance: 28
                Accessible.name: Sprache.t("Notiz", "Note")
                onTextChanged: if (activeFocus || wurzel.schreibt) {
                    if (!wurzel.geaendert && text !== Zeilen.zumZeigen(datei.basis))
                        wurzel.geaendert = true;
                    if (wurzel.geaendert)
                        speichern.restart();
                }
                onCursorRectangleChanged: if (activeFocus)
                    blatt.zeige(cursorRectangle)
                Keys.onReturnPressed: e => {
                    const vor = text.slice(0, cursorPosition), anfang = vor.lastIndexOf("\n") + 1;
                    const w = (e.modifiers & Qt.ShiftModifier) ? null : Zeilen.weiterListe(text.slice(anfang, text.indexOf("\n", anfang) < 0 ? text.length : text.indexOf("\n", anfang)));
                    if (!w || cursorPosition < (text.indexOf("\n", anfang) < 0 ? text.length : text.indexOf("\n", anfang))) {
                        e.accepted = false;
                        return;
                    }
                    if (w.weg > 0)
                        remove(cursorPosition - w.weg, cursorPosition);
                    else
                        insert(cursorPosition, w.neu);
                }
                Keys.onTabPressed: e => {
                    const anfang = text.lastIndexOf("\n", cursorPosition - 1) + 1;
                    if (/^\s*([-*+]|\d+[.)])\s/.test(text.slice(anfang)))
                        insert(anfang, "  ");
                    else
                        insert(cursorPosition, "\t");
                }
                Keys.onBacktabPressed: {
                    const anfang = text.lastIndexOf("\n", cursorPosition - 1) + 1;
                    if (text.slice(anfang, anfang + 2) === "  ")
                        remove(anfang, anfang + 2);
                }
                Schrift {
                    visible: flaeche.text === ""
                    text: Sprache.t("Einfach losschreiben. # Überschrift, - Liste, - [ ] Aufgabe", "Just start writing. # heading, - list, - [ ] task")
                    leise: true
                    groesse: Optik.gross + 2
                }
            }
            Lesen {
                id: lesen
                visible: !wurzel.schreibt
                x: (blatt.width - rechts.spalte) / 2
                width: rechts.spalte
                text: flaeche.text
                onBearbeite: z => {
                    if (datei.nurLesen)
                        return;
                    const zeilen = flaeche.text.split("\n");
                    let pos = 0;
                    for (let i = 0; i < z && i < zeilen.length; i++)
                        pos += zeilen[i].length + 1;
                    wurzel.schreibt = true;
                    flaeche.forceActiveFocus();
                    flaeche.cursorPosition = Math.min(flaeche.text.length, pos + (zeilen[z]?.length ?? 0));
                }
                onHaken: z => {
                    if (datei.nurLesen)
                        return;
                    flaeche.text = Zeilen.haken(flaeche.text, z);
                    wurzel.geaendert = true;
                    wurzel.speichereJetzt();
                }
                onVerweis: z => {
                    if (z.startsWith("notiz:")) {
                        const name = decodeURIComponent(z.slice(6)).toLowerCase();
                        const n = wurzel.alle.find(x => x.titel.toLowerCase() === name || x.pfad.toLowerCase() === name || x.pfad.toLowerCase() === name + ".md");
                        if (n)
                            wurzel.oeffne(n.pfad);
                        else
                            wurzel.melde(Sprache.t("Keine Notiz „%1“", "No note “%1”").arg(decodeURIComponent(z.slice(6))));
                    } else {
                        const u = decodeURIComponent(z);
                        if (/^https?:\/\//i.test(u))
                            Qt.openUrlExternally(u);
                    }
                }
            }
        }
    }

    // Meldung unten
    Rectangle {
        visible: wurzel.meldung !== ""
        anchors.horizontalCenter: rechts.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: Math.min(rechts.width - 40, meldungText.implicitWidth + 36)
        height: 40
        radius: 20
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            width: parent.width - 36
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.meldung
        }
    }

    // Notizordner wählen
    D.Blatt {
        id: ordnerFrage
        titel: Sprache.t("Notizordner", "Notes folder")
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: Sprache.t("Ein Ordner mit .md-Dateien, auch ein Obsidian-Ordner. Es wird nichts umgeschrieben.", "A folder with .md files, an Obsidian vault works too. Nothing gets rewritten.")
            leise: true
        }
        Suchfeld {
            id: ordnerFeld
            width: parent.width
            symbol: "folder"
            hinweis: "~/Documents/Notizen"
            onAngenommen: ordnerJa.gedrueckt()
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: ordnerFrage.zu()
            }
            Knopf {
                id: ordnerJa
                aktiv: true
                text: Sprache.t("Übernehmen", "Apply")
                enabled: /^(~\/|\/)/.test(ordnerFeld.text.trim())
                onGedrueckt: {
                    Einstellungen.setze("notizen.ordner", ordnerFeld.text.trim());
                    ordnerFrage.zu();
                }
            }
        }
    }
    D.Menue {
        id: menue
    }
    Rueckfrage {
        id: rueckfrage
    }
}
