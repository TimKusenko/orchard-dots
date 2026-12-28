import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "markdown.js" as Markdown

// Kopf mit Modellwahl, Verlauf, Eingabe mit den Schaltern darunter. Ohne Anbieter: gleich das Einrichten.
Item {
    id: wurzel

    required property Leitung leitung
    required property Rueckfrage rueckfrage
    property bool bearbeitet: false // das Feld enthält die geänderte letzte Frage

    function entwurf(text) {
        eingabe.text = text;
        eingabe.cursorPosition = eingabe.length;
        fokus();
    }
    function fokus() {
        eingabe.forceActiveFocus();
    }
    // Zuhören: per Mikrofon-Knopf oder nach dem Weckwort (vomDienst). Gesprochenes ist eigene Eingabe:
    // je nach Einstellung geht es gleich los oder landet nur im Feld.
    function zuhoeren(vomDienst) {
        ohr.starte(vomDienst);
    }
    Zuhoeren {
        id: ohr
        onFertig: text => {
            wurzel.entwurf(text);
            if (ohr.sofort && wurzel.leitung.bereit && !wurzel.leitung.laeuft)
                wurzel.sende();
        }
    }
    function sende() {
        if (!bearbeitet && bilder.length > 0 && bildSicht === 0)
            return; // der Hinweis steht schon über dem Feld
        const ok = bearbeitet ? leitung.bearbeite(eingabe.text) : leitung.sende(eingabe.text, bilder);
        if (ok) {
            eingabe.text = "";
            bearbeitet = false;
            bilder = [];
            verlauf.folgt = true;
        }
    }
    // Bilder (PNG, JPEG, GIF, WebP) stehen sichtbar über dem Feld und gehen nur an Modelle, die Bilder ansehen
    // können (orchard-ki bilder fragt das; Ollama selbst, sonst nach dem Namen). Sonst ein Hinweis, Senden bleibt zu.
    property var bilder: []
    property int bildSicht: -1 // -1 noch unbekannt, 0 nein, 1 ja
    readonly property string _bildFuer: bilder.length > 0 && leitung.wahl ? leitung.wahl.id + "|" + leitung.modell : ""
    on_BildFuerChanged: {
        bildSicht = -1;
        if (_bildFuer !== "") {
            bildFrage.running = false;
            bildFrage.command = ["orchard-kern", "bilder", leitung.wahl.id].concat(leitung.modell !== "" ? [leitung.modell] : []);
            bildFrage.running = true;
        }
    }
    Process {
        id: bildFrage
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text.trim().split("\n").pop());
                    if (o.bilder !== undefined)
                        wurzel.bildSicht = o.bilder ? 1 : 0;
                } catch (e) {}
            }
        }
    }
    function nimmBildWeg(i) {
        bilder = bilder.filter((_, j) => j !== i);
    }
    // Dateien anhängen: Text kommt sichtbar ins Eingabefeld (nie von selbst gesendet), höchstens 200 kB je Datei.
    // Andere Binärdateien gehen nicht – das sagt eine kurze Meldung.
    property var _anhaenge: []
    function haenge(urls) {
        const alle = urls.map(u => String(u)).filter(u => u.startsWith("file://"));
        const istBild = u => /\.(png|jpe?g|gif|webp)$/i.test(u);
        let neu = bilder.slice();
        for (const u of alle.filter(istBild)) {
            const p = decodeURIComponent(u.replace(/^file:\/\//, ""));
            if (neu.indexOf(p) < 0)
                neu.push(p);
        }
        if (neu.length > 4) {
            wurzel.leitung.fehler = Sprache.t("Höchstens vier Bilder je Frage.", "At most four images per question.");
            neu = neu.slice(0, 4);
        }
        bilder = neu;
        _anhaenge = _anhaenge.concat(alle.filter(u => !istBild(u)).slice(0, 5));
        naechsterAnhang();
    }
    function naechsterAnhang() {
        if (anhang.path !== "" || groesse.running || _anhaenge.length === 0)
            return;
        const u = _anhaenge[0];
        _anhaenge = _anhaenge.slice(1);
        // Erst die Größe: eine große Datei wird gar nicht erst gelesen.
        groesse.pfad = decodeURIComponent(u.replace(/^file:\/\//, ""));
        groesse.running = true;
    }
    Process {
        id: groesse
        property string pfad: ""
        command: ["stat", "-Lc", "%s %F", "--", pfad]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /^(\d+) regular/.exec(text.trim());
                const name = groesse.pfad.split("/").pop();
                if (!m) {
                    wurzel.leitung.fehler = Sprache.t("„%1“ lässt sich nicht als Text anhängen.", "“%1” cannot be attached as text.").arg(name);
                    Qt.callLater(wurzel.naechsterAnhang);
                } else if (Number(m[1]) > 200000) {
                    wurzel.leitung.fehler = Sprache.t("„%1“ ist zu groß (höchstens 200 kB).", "“%1” is too large (200 kB at most).").arg(name);
                    Qt.callLater(wurzel.naechsterAnhang);
                } else
                    anhang.path = groesse.pfad;
            }
        }
    }
    function anhangFertig(ok) {
        const pfad = anhang.path, name = pfad.split("/").pop();
        const t = ok ? anhang.text() : "";
        anhang.path = "";
        if (!ok || t.indexOf("\u0000") >= 0)
            wurzel.leitung.fehler = Sprache.t("„%1“ lässt sich nicht als Text anhängen.", "“%1” cannot be attached as text.").arg(name);
        else if (t.length > 200000)
            wurzel.leitung.fehler = Sprache.t("„%1“ ist zu groß (höchstens 200 kB).", "“%1” is too large (200 kB at most).").arg(name);
        else {
            const art = (name.match(/\.([A-Za-z0-9]{1,8})$/) ?? ["", ""])[1].toLowerCase();
            const zaun = t.indexOf("```") >= 0 ? "~~~~" : "```";
            const block = Sprache.t("Datei „", "File “") + name + Sprache.t("“:", "”:") + "\n" + zaun + art + "\n" + t.replace(/\s+$/, "") + "\n" + zaun + "\n";
            eingabe.text = eingabe.text.trim() === "" ? block + "\n" : eingabe.text.replace(/\s+$/, "") + "\n\n" + block;
            eingabe.cursorPosition = eingabe.text.length;
            eingabe.forceActiveFocus();
        }
        naechsterAnhang();
    }
    FileView {
        id: anhang
        path: ""
        blockLoading: false
        printErrors: false
        onLoaded: wurzel.anhangFertig(true)
        onLoadFailed: wurzel.anhangFertig(false)
    }
    FileDialog {
        id: dateiWahl
        title: Sprache.t("Dateien anhängen", "Attach files")
        fileMode: FileDialog.OpenFiles
        nameFilters: [Sprache.t("Text, Code und Bilder", "Text, code and images") + " (*.txt *.md *.log *.csv *.json *.yaml *.yml *.toml *.ini *.conf *.xml *.html *.css *.js *.ts *.py *.sh *.qml *.c *.h *.cpp *.rs *.go *.java *.sql *.png *.jpg *.jpeg *.gif *.webp)", Sprache.t("Bilder", "Images") + " (*.png *.jpg *.jpeg *.gif *.webp)", Sprache.t("Text und Code", "Text and code") + " (*.txt *.md *.log *.csv *.json *.yaml *.yml *.toml *.ini *.conf *.xml *.html *.css *.js *.ts *.py *.sh *.qml *.c *.h *.cpp *.rs *.go *.java *.sql)", Sprache.t("Alle Dateien", "All files") + " (*)"]
        onAccepted: wurzel.haenge(selectedFiles)
    }
    // Das gezeigte Gespräch als Markdown: zum Kopieren oder Sichern (Werkzeug-Zeilen bleiben draußen).
    function alsMarkdown() {
        const titel = (wurzel.leitung.gespraeche.find(g => g.id === wurzel.leitung.aktuell)?.titel ?? "") || Sprache.t("Gespräch", "Conversation");
        const l = ["# " + titel, ""];
        for (let i = 0; i < wurzel.leitung.zeilen.count; i++) {
            const z = wurzel.leitung.zeilen.get(i);
            if (z.rolle === "nutzer")
                l.push("## " + Sprache.t("Ich", "Me"), "", z.text, "");
            else if (z.rolle === "assistent" && z.text !== "")
                l.push("## " + Sprache.t("Assistent", "Assistant") + (z.modell ? " (" + z.modell + ")" : ""), "", z.text, "");
        }
        return l.join("\n");
    }
    readonly property bool hatGespraech: wurzel.leitung.zeilen.count > 0
    function kopiereGespraech() {
        if (hatGespraech)
            Quickshell.clipboardText = alsMarkdown();
    }
    function sichereGespraech() {
        if (hatGespraech)
            sichernWahl.open();
    }
    FileDialog {
        id: sichernWahl
        title: Sprache.t("Gespräch sichern", "Save conversation")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "md"
        nameFilters: ["Markdown (*.md)"]
        onAccepted: {
            ablage.path = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
            ablage.setText(wurzel.alsMarkdown() + "\n");
        }
    }
    FileView {
        id: ablage
        blockWrites: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: wurzel.leitung.fehler = Sprache.t("Das Gespräch ließ sich nicht sichern.", "The conversation could not be saved.")
    }
    function waehleDateien() {
        dateiWahl.open();
    }
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: d => {
            if (d.hasUrls) {
                wurzel.haenge(d.urls);
                d.accept();
            }
        }
    }

    function oeffne(kodiert) {
        const ziel = Markdown.lesbar(kodiert);
        if (ziel !== "")
            rueckfrage.frage(Sprache.t("Diese Adresse öffnen?", "Open this address?"), ziel, Sprache.t("Öffnen", "Open"), false, () => Quickshell.execDetached(["xdg-open", ziel]));
    }
    Connections {
        target: wurzel.leitung
        function onAktuellChanged() {
            wurzel.bearbeitet = false;
        }
    }

    // Einmal begonnen, bleibt das Einrichten stehen, bis es selbst fertig ist (die Probe kommt nach der Wahl).
    readonly property bool braucht: leitung.geladen && !leitung.bereit && verlauf.count === 0 && !leitung.laeuft
    property bool einrichten: false
    onBrauchtChanged: if (braucht)
        einrichten = true
    Component.onCompleted: einrichten = braucht

    Item {
        id: kopf
        width: parent.width
        height: 60
        visible: !wurzel.einrichten
        Row {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Knopf {
                id: modellKnopf
                readonly property int zeichen: Math.max(8, Math.floor((kopf.width - rechts.width - plakette.width - 120) / 8))
                flach: true
                text: {
                    const w = wurzel.leitung.wahl;
                    if (!w)
                        return "…";
                    const m = wurzel.leitung.modell, t = m === "" ? w.name : m;
                    return t.length > zeichen ? t.slice(0, zeichen - 1) + "…" : t;
                }
                symbol: "expand_more"
                Accessible.name: Sprache.t("Modell wählen", "Choose model")
                onGedrueckt: auswahl.auf()
            }
            Plakette {
                id: plakette
                anchors.verticalCenter: parent.verticalCenter
                visible: wurzel.leitung.wahl !== null
                lokal: wurzel.leitung.lokal
            }
        }
        Row {
            id: rechts
            anchors {
                right: parent.right
                rightMargin: 16
                verticalCenter: parent.verticalCenter
            }
            spacing: 6
            Knopf {
                visible: wurzel.leitung.programm
                flach: true
                symbol: "terminal"
                text: wurzel.width > 680 ? Sprache.t("Im Terminal weiter", "Continue in terminal") : ""
                Accessible.name: Sprache.t("Im Terminal weiterarbeiten", "Continue in terminal")
                onGedrueckt: terminal.rufe(["orchard-ki", "terminal", wurzel.leitung.wahl.id].concat(wurzel.leitung.aktuell !== "" ? [wurzel.leitung.aktuell] : []))
            }
        }
    }

    ListView {
        id: verlauf
        property bool folgt: true // am Ende bleiben, solange niemand hochscrollt
        readonly property int letzteFrage: {
            let i = count - 1;
            while (i >= 0 && wurzel.leitung.zeilen.get(i).rolle !== "nutzer")
                i--;
            return i;
        }
        anchors {
            top: kopf.bottom
            bottom: unten.top
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(760, parent.width - 40)
        visible: !wurzel.einrichten
        topMargin: 6
        bottomMargin: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 1200
        model: wurzel.leitung.zeilen
        delegate: Nachricht {
            required property int index
            width: ListView.view.width
            letzteFrage: index === verlauf.letzteFrage
            ende: index === verlauf.count - 1
            ruhig: wurzel.leitung.laeuft
            onVerweis: z => wurzel.oeffne(z)
            onNochmal: wurzel.leitung.wiederhole()
            onZuruecknehmen: w => wurzel.leitung.zuruecknehmen(w)
            onWaehle: t => wurzel.leitung.sende(t)
            onBearbeiten: t => {
                wurzel.bearbeitet = true;
                wurzel.entwurf(t);
            }
        }
        onContentHeightChanged: if (folgt)
            Qt.callLater(ende)
        onHeightChanged: if (folgt)
            Qt.callLater(ende)
        onMovementEnded: folgt = atYEnd
        onMovementStarted: folgt = false
        function ende() {
            if (folgt)
                positionViewAtEnd();
        }
        Connections {
            target: wurzel.leitung
            function onAktuellChanged() {
                verlauf.folgt = true;
            }
        }
        footer: Item {
            readonly property bool zeigt: wurzel.leitung.sicht
            width: verlauf.width
            height: zeigt ? 30 : 0
            visible: zeigt
            Row {
                spacing: 8
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: wurzel.leitung.frage !== null || wurzel.leitung.tut !== ""
                    name: wurzel.leitung.frage !== null ? "front_hand" : "build"
                    groesse: 16
                    color: Optik.akzent
                }
                Leuchtzeichen {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: wurzel.leitung.frage === null && wurzel.leitung.tut === ""
                    groesse: 18
                    aktiv: true
                }
                Schrift {
                    width: Math.min(implicitWidth, verlauf.width - 30)
                    leise: true
                    groesse: Optik.klein
                    text: wurzel.leitung.frage !== null ? Sprache.t("Wartet auf deine Entscheidung", "Waiting for your decision") : wurzel.leitung.tut !== "" ? wurzel.leitung.tut : wurzel.leitung.denkt ? Sprache.t("Denkt nach …", "Thinking …") : Sprache.t("Antwortet …", "Answering …")
                }
            }
        }
    }

    // Leerer Zustand: wohin es geht und ein paar Anfänge, die nur ins Feld wandern.
    Column {
        anchors.centerIn: verlauf
        width: Math.min(520, verlauf.width)
        visible: !wurzel.einrichten && verlauf.count === 0 && !wurzel.leitung.laeuft && wurzel.leitung.geladen && verlauf.height > leer.implicitHeight
        spacing: 12
        // Das eigene Zeichen des Assistenten statt eines Sprechblasen-Symbols.
        Leuchtzeichen {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: verlauf.height >= 360 && !wurzel.leitung.programm
            groesse: 52
        }
        Leer {
            id: leer
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            symbol: verlauf.height < 360 || !wurzel.leitung.programm ? "" : "terminal"
            titel: Sprache.t("Worum geht es?", "What is it about?")
            text: {
                const l = wurzel.leitung, a = l.wahl;
                if (a === null)
                    return "";
                if (l.programm)
                    return Sprache.t("%1 liest im Ordner %2 mit. Zum Ändern im Terminal weiterarbeiten.", "%1 reads along in %2. Continue in the terminal to make changes.").arg(a.name).arg((a.ordner ?? "").replace(l.heim, "~"));
                return l.lokal ? Sprache.t("Die Antwort entsteht auf deinem eigenen Gerät oder Server.", "The answer is made on your own device or server.") : Sprache.t("Deine Nachrichten gehen an %1.", "Your messages go to %1.").arg(a.name);
            }
        }
        Item {
            width: 1
            height: 4
        }
        Grid {
            id: vorschlaege
            anchors.horizontalCenter: parent.horizontalCenter
            columns: parent.width > 380 ? 2 : 1
            spacing: 8
            // In kleinen Fenstern lieber keine Vorschläge als abgeschnittene.
            visible: verlauf.height > leer.implicitHeight + implicitHeight + 40
            readonly property real breit: columns === 2 ? (parent.width - 8) / 2 : parent.width
            Repeater {
                // Darf er handeln, zeigen die Anfänge, was er tun kann; sonst, wobei er hilft.
                model: wurzel.leitung.agent && !wurzel.leitung.programm ? [
                    ["volume_down", Sprache.t("Musik leiser", "Music quieter"), Sprache.t("Mach die Musik etwas leiser", "Turn the music down a bit")],
                    ["event", Sprache.t("Termin eintragen", "Add an event"), Sprache.t("Trag morgen um 9 Uhr ein: ", "Add tomorrow at 9: ")],
                    ["timer", Sprache.t("Timer stellen", "Set a timer"), Sprache.t("Stell einen Timer auf 10 Minuten", "Set a timer for 10 minutes")],
                    ["monitor_heart", Sprache.t("Wie geht es dem Rechner?", "How is the computer?"), Sprache.t("Wie geht es meinem Rechner gerade?", "How is my computer doing right now?")]
                ] : [
                    ["bug_report", Sprache.t("Fehlermeldung erklären", "Explain an error"), Sprache.t("Was bedeutet diese Fehlermeldung, und was kann ich tun?\n\n", "What does this error mean, and what can I do?\n\n")],
                    ["edit_note", Sprache.t("Text verbessern", "Improve a text"), Sprache.t("Verbessere bitte diesen Text, ohne den Sinn zu ändern:\n\n", "Please improve this text without changing its meaning:\n\n")],
                    ["format_list_bulleted", Sprache.t("Zusammenfassen", "Summarize"), Sprache.t("Fasse das in drei Punkten zusammen:\n\n", "Summarize this in three points:\n\n")],
                    ["terminal", Sprache.t("Befehl finden", "Find a command"), Sprache.t("Wie mache ich das im Terminal unter Arch Linux: ", "How do I do this in the terminal on Arch Linux: ")]
                ]
                Karte {
                    required property var modelData
                    width: vorschlaege.breit
                    height: 52
                    beruehrt: tippe.containsMouse
                    Symbol {
                        x: 14
                        height: parent.height
                        name: modelData[0]
                        color: Optik.akzent
                    }
                    Schrift {
                        x: 44
                        width: parent.width - 56
                        height: parent.height
                        text: modelData[1]
                    }
                    MouseArea {
                        id: tippe
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: wurzel.entwurf(modelData[2])
                    }
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.einrichten
        sourceComponent: Einrichtung {
            leitung: wurzel.leitung
            breite: 540
            onFertig: {
                wurzel.einrichten = false;
                wurzel.fokus();
            }
        }
    }

    Column {
        id: unten
        anchors {
            bottom: parent.bottom
            bottomMargin: 16
            horizontalCenter: parent.horizontalCenter
        }
        width: verlauf.width
        visible: !wurzel.einrichten
        spacing: 8
        Rectangle {
            width: parent.width
            height: meldung.implicitHeight + 22
            visible: wurzel.leitung.fehler !== ""
            radius: 14
            color: Qt.alpha(Optik.warnung, 0.15)
            Symbol {
                x: 12
                height: parent.height
                name: "error"
                color: Optik.warnung
            }
            Schrift {
                id: meldung
                anchors {
                    left: parent.left
                    leftMargin: 42
                    right: nochmal.left
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                text: wurzel.leitung.fehler
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Knopf {
                id: nochmal
                anchors {
                    right: parent.right
                    rightMargin: 8
                    verticalCenter: parent.verticalCenter
                }
                width: visible ? implicitWidth : 0
                visible: wurzel.leitung.aktuell !== "" && !wurzel.leitung.laeuft
                symbol: "refresh"
                text: Sprache.t("Nochmal", "Retry")
                onGedrueckt: wurzel.leitung.wiederhole()
            }
        }
        Rectangle {
            width: parent.width
            height: Math.min(220, Math.max(50, eingabe.contentHeight + 28)) + leiste.height + bildLeiste.height
            radius: Math.min(22, Optik.rundung)
            color: Optik.erhoben
            border.width: eingabe.activeFocus ? 2 : 1
            border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
            Behavior on height {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            // Angehängte Bilder: kleine Vorschau mit ×, darunter ggf. der Hinweis, dass das Modell keine Bilder sieht
            Item {
                id: bildLeiste
                visible: wurzel.bilder.length > 0
                x: 14
                y: 12
                width: parent.width - 28
                height: visible ? 72 + (bildHinweis.visible ? bildHinweis.implicitHeight + 6 : 0) : 0
                Row {
                    spacing: 8
                    Repeater {
                        model: wurzel.bilder
                        Rectangle {
                            required property string modelData
                            required property int index
                            width: 64
                            height: 64
                            radius: 12
                            color: Optik.beruehrt
                            clip: true
                            opacity: wurzel.bildSicht === 0 ? 0.5 : 1
                            Image {
                                anchors.fill: parent
                                source: "file://" + modelData
                                sourceSize: Qt.size(128, 128)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Rectangle {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 3
                                width: 20
                                height: 20
                                radius: 10
                                color: Qt.rgba(0, 0, 0, 0.6)
                                Symbol {
                                    anchors.centerIn: parent
                                    name: "close"
                                    groesse: 14
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    onClicked: wurzel.nimmBildWeg(index)
                                }
                                Accessible.role: Accessible.Button
                                Accessible.name: Sprache.t("Bild entfernen", "Remove image")
                            }
                        }
                    }
                }
                Row {
                    id: bildHinweisReihe
                    y: 70
                    spacing: 6
                    Symbol {
                        visible: bildHinweis.visible
                        name: "visibility_off"
                        groesse: 15
                        color: Optik.warnung
                    }
                    Schrift {
                        id: bildHinweis
                        visible: wurzel.bildSicht === 0
                        width: bildLeiste.width - 24
                        wrapMode: Text.Wrap
                        groesse: Optik.klein
                        color: Optik.warnung
                        text: Sprache.t("„%1“ kann keine Bilder ansehen. Wähle oben ein Modell mit Bildverständnis (z. B. mit „vision“ oder „vl“ im Namen) oder entferne das Bild.", "“%1” cannot look at images. Choose a model that understands images above (e.g. with “vision” or “vl” in its name) or remove the image.").arg(wurzel.leitung.modell || (wurzel.leitung.wahl?.name ?? ""))
                    }
                }
            }
            Flickable {
                id: rolle
                x: 18
                y: 14 + bildLeiste.height
                width: parent.width - 36
                height: parent.height - 28 - leiste.height - bildLeiste.height
                contentHeight: eingabe.contentHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: eingabe
                    width: rolle.width
                    height: Math.max(rolle.height, contentHeight)
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    activeFocusOnTab: true
                    focus: true
                    color: Optik.text
                    selectionColor: Optik.akzent
                    selectedTextColor: Optik.aufAkzent
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross + 1
                    Accessible.name: Sprache.t("Nachricht", "Message")
                    onTextChanged: if (text === "")
                        wurzel.bearbeitet = false
                    onCursorRectangleChanged: {
                        const r = cursorRectangle;
                        if (r.y < rolle.contentY)
                            rolle.contentY = r.y;
                        else if (r.y + r.height > rolle.contentY + rolle.height)
                            rolle.contentY = r.y + r.height - rolle.height;
                    }
                    Keys.onPressed: e => {
                        if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) {
                            e.accepted = true;
                            wurzel.sende();
                        } else if (e.key === Qt.Key_Escape && wurzel.leitung.laeuft) {
                            e.accepted = true;
                            wurzel.leitung.stopp();
                        } else if (e.key === Qt.Key_Escape && wurzel.bearbeitet) {
                            e.accepted = true;
                            eingabe.text = "";
                        } else if (e.key === Qt.Key_Tab) {
                            e.accepted = true;
                            nextItemInFocusChain(true).forceActiveFocus();
                        }
                    }
                    Schrift {
                        width: parent.width
                        visible: eingabe.text === ""
                        wrapMode: Text.Wrap
                        text: ohr.aktiv ? (ohr.text !== "" ? ohr.text + " …" : Sprache.t("Ich höre zu …", "Listening …")) : ohr.meldung !== "" ? ohr.meldung : Sprache.t("Nachricht schreiben", "Write a message")
                        groesse: Optik.gross + 1
                        leise: !ohr.aktiv || ohr.text === ""
                    }
                }
            }
            // Schalter für dieses Gespräch und Senden
            Item {
                id: leiste
                anchors.bottom: parent.bottom
                width: parent.width
                height: 46
                Row {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Pille {
                        visible: wurzel.bearbeitet
                        symbol: "edit"
                        text: Sprache.t("Ersetzt die letzte Frage", "Replaces the last question")
                        an: true
                        onGedrueckt: eingabe.text = ""
                    }
                    Pille {
                        visible: !wurzel.bearbeitet
                        symbol: "attach_file"
                        text: Sprache.t("Datei", "File")
                        Accessible.name: Sprache.t("Textdateien oder Bilder anhängen (auch durch Hineinziehen)", "Attach text files or images (or drag them in)")
                        onGedrueckt: wurzel.waehleDateien()
                    }
                    Pille {
                        visible: !wurzel.leitung.programm && !wurzel.bearbeitet
                        symbol: "build"
                        text: "Agent"
                        an: wurzel.leitung.agent
                        enabled: !wurzel.leitung.laeuft
                        Accessible.name: Sprache.t("Agent: darf lesen und mit Rückfrage handeln", "Agent: may read, and act after asking")
                        onGedrueckt: {
                            const neu = !wurzel.leitung.agent;
                            wurzel.leitung.agent = neu;
                            if (wurzel.leitung.aktuell !== "")
                                wurzel.leitung.aendere(wurzel.leitung.aktuell, { agent: neu });
                        }
                    }
                    Pille {
                        visible: !wurzel.bearbeitet
                        symbol: wurzel.leitung.vertraulich ? "lock" : "lock_open"
                        text: Sprache.t("Vertraulich", "Confidential")
                        an: wurzel.leitung.vertraulich
                        enabled: !wurzel.leitung.laeuft
                        Accessible.name: Sprache.t("Vertraulich: nur lokale Anbieter", "Confidential: local providers only")
                        onGedrueckt: {
                            if (wurzel.leitung.aktuell === "") {
                                wurzel.leitung.vertraulich = !wurzel.leitung.vertraulich;
                            } else if (!wurzel.leitung.vertraulich) {
                                wurzel.rueckfrage.frage(Sprache.t("Als vertraulich markieren?", "Mark as confidential?"), Sprache.t("Das Gespräch geht ab jetzt nur noch an lokale Anbieter. Das lässt sich nicht zurücknehmen.", "From now on this conversation only goes to local providers. This cannot be undone."), Sprache.t("Markieren", "Mark"), false, () => {
                                    wurzel.leitung.vertraulich = true;
                                    wurzel.leitung.aendere(wurzel.leitung.aktuell, { vertraulich: true });
                                });
                            }
                        }
                    }
                }
                // Mikrofon: erst da, wenn die Spracherkennung geladen ist. Pulsiert, solange es zuhört.
                Item {
                    id: mikro
                    visible: ohr.bereit || ohr.aktiv
                    anchors {
                        right: senden.left
                        rightMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    width: 34
                    height: 34
                    Rectangle {
                        anchors.centerIn: parent
                        width: 34
                        height: 34
                        radius: 17
                        color: Optik.akzent
                        opacity: 0
                        visible: ohr.aktiv && Bewegung.an
                        SequentialAnimation on scale {
                            running: ohr.aktiv && Bewegung.an
                            loops: Animation.Infinite
                            NumberAnimation {
                                from: 1
                                to: 1.45
                                duration: 900
                                easing.type: Easing.OutCubic
                            }
                        }
                        SequentialAnimation on opacity {
                            running: ohr.aktiv && Bewegung.an
                            loops: Animation.Infinite
                            NumberAnimation {
                                from: 0.45
                                to: 0
                                duration: 900
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Knopf {
                        anchors.fill: parent
                        symbol: ohr.aktiv ? "stop" : "mic"
                        aktiv: ohr.aktiv
                        flach: !ohr.aktiv
                        Accessible.name: ohr.aktiv ? Sprache.t("Zuhören beenden", "Stop listening") : Sprache.t("Sprechen", "Speak")
                        onGedrueckt: ohr.starte(false)
                    }
                }
                Knopf {
                    id: senden
                    anchors {
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    width: 34
                    symbol: wurzel.leitung.laeuft ? "stop" : "arrow_upward"
                    aktiv: !wurzel.leitung.laeuft
                    farbe: wurzel.leitung.laeuft ? Optik.warnung : "transparent"
                    enabled: wurzel.leitung.laeuft || ((eingabe.text.trim() !== "" || wurzel.bilder.length > 0 && !wurzel.bearbeitet) && wurzel.leitung.bereit && !(wurzel.bilder.length > 0 && wurzel.bildSicht === 0 && !wurzel.bearbeitet))
                    Accessible.name: wurzel.leitung.laeuft ? Sprache.t("Anhalten", "Stop") : Sprache.t("Senden", "Send")
                    onGedrueckt: wurzel.leitung.laeuft ? wurzel.leitung.stopp() : wurzel.sende()
                }
            }
        }
    }

    Auswahl {
        id: auswahl
        leitung: wurzel.leitung
        onFertig: wurzel.fokus()
    }
    Ruf {
        id: terminal
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.leitung.fehler = meldung;
        }
    }

    // Kleiner Umschalter in der Eingabe: aus ist er nur ein Umriss.
    component Pille: Rectangle {
        id: pille
        property string symbol: ""
        property string text: ""
        property bool an: false
        signal gedrueckt
        implicitWidth: reihe.implicitWidth + 20
        height: 28
        radius: 14
        color: an ? Qt.alpha(Optik.akzent, 0.22) : maus.containsMouse ? Optik.beruehrt : "transparent"
        border.width: an ? 0 : 1
        border.color: Optik.linie
        opacity: enabled ? 1 : 0.45
        activeFocusOnTab: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: text
        Accessible.checked: an
        Keys.onSpacePressed: gedrueckt()
        Row {
            id: reihe
            anchors.centerIn: parent
            spacing: 5
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: pille.symbol
                groesse: 15
                voll: pille.an
                color: pille.an ? Optik.akzent : Optik.leise
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: pille.text
                groesse: Optik.klein
                color: pille.an ? Optik.akzent : Optik.leise
            }
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                Klang.spiele("klick");
                pille.gedrueckt();
            }
        }
    }
}
