import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Assistent einrichten, Schritt für Schritt: wer antwortet, Verbindung, Modell, eine echte Probe.
// Gesendet wird erst bei „Verbindung prüfen“, und dann nur ein fester Satz. Installiert wird nur im sichtbaren Terminal.
Item {
    id: wurzel

    required property var leitung
    property int breite: 520
    property bool abbrechbar: false // erste Frage mit „Zurück": verlässt die Einrichtung (fertig)
    property string hinweis: "" // steht über der ersten Frage, z. B. „Deine Frage wartet unten“
    signal fertig

    property string schritt: "wer"
    property var _zurueck: []
    property string fehler: ""
    property bool beschaeftigt: false
    property bool vorher: false // war schon eingerichtet: ein Modellwechsel braucht keine Probe
    Component.onCompleted: vorher = leitung.bereit

    // gewählter Anbieter und Modell in diesem Ablauf
    property string kennung: ""
    property string modell: ""
    readonly property var anbieter: leitung.anbieter.find(a => a.id === kennung) ?? null

    function gehe(s) {
        _zurueck = _zurueck.concat([schritt]);
        fehler = "";
        pruefung = [];
        schritt = s;
    }
    function zurueck() {
        if (schritt === "wer" && _zurueck.length === 0) {
            if (abbrechbar)
                fertig();
            return;
        }
        if (helfer.laeuft) {
            helfer.still = true;
            helfer._dann = null;
            helfer.abbrechen();
        }
        halte();
        beschaeftigt = false;
        fehler = "";
        probe = null;
        schritt = _zurueck.length > 0 ? _zurueck[_zurueck.length - 1] : "wer";
        _zurueck = _zurueck.slice(0, -1);
    }
    // Ein Aufruf des Helfers; dann(zeilen) nur bei Erfolg, sonst steht der Fehler im Schritt.
    function los(befehl, eingabe, dann) {
        fehler = "";
        beschaeftigt = true;
        helfer._zeilen = [];
        helfer._dann = dann ?? null;
        helfer.rufe(befehl, eingabe ?? "");
    }
    Ruf {
        id: helfer
        property var _zeilen: []
        property var _dann: null
        property bool still: false // Nachsehen im Hintergrund zeigt keine Fehler
        onZeile: o => _zeilen.push(o)
        onFertig: (code, meldung) => {
            const d = _dann;
            _dann = null;
            wurzel.beschaeftigt = false;
            if (code === 0) {
                if (d)
                    d(_zeilen);
            } else if (!still)
                wurzel.fehler = meldung || Sprache.t("Das hat nicht geklappt.", "That did not work.");
            still = false;
        }
    }
    function groesse(b) {
        return b >= 1e9 ? (b / 1e9).toLocaleString(Sprache.gebiet, "f", 1) + " GB" : Math.max(1, Math.round(b / 1e6)) + " MB";
    }
    function host(a) {
        return (a?.adresse ?? "").replace(/^https?:\/\//, "").split("/")[0].replace(/:\d+$/, "");
    }
    function nimm(id, m) {
        kennung = id;
        modell = m;
        leitung.waehle(id, m);
        leitung.ladeAnbieter();
        if (vorher && schritt !== "ordner") {
            fertig();
            return;
        }
        gehe("probe");
    }

    // ── Wer antwortet? ──
    readonly property var programme: leitung.anbieter.filter(a => a.art === "claude" || a.art === "codex")
    readonly property string wahlArt: !leitung.gewaehlt ? "" : leitung.wahl.art === "ollama" ? "hier" : leitung.wahl.art === "mac" ? "mac" : leitung.wahl.art === "openai" || leitung.wahl.art === "eigen" && !leitung.wahl.lokal ? "cloud" : leitung.wahl.art === "eigen" ? "server" : "programm"

    // ── Ollama ──
    property var ollama: null
    property string wartet: "" // installieren oder starten läuft im Terminal
    property string auswahl: ""
    property var laden: null // {modell, geladen, gesamt}
    function seheNach(still) {
        helfer.still = still === true;
        los(["orchard-ki", "ollama", "ollama"], "", z => {
            ollama = z[0].ollama;
            if (ollama.laeuft) {
                wartet = "";
                if (auswahl === "")
                    auswahl = (ollama.modelle.find(m => ollama.vorschlaege.some(v => v.empfohlen && v.name === m.name)) ?? ollama.modelle[0] ?? ollama.vorschlaege.find(v => v.empfohlen))?.name ?? "";
                if (schritt === "ollama")
                    gehe("ollamaModell");
            }
        });
    }
    Timer {
        // Nur solange das Terminal offen ist und dieser Schritt zu sehen ist; höchstens eine Viertelstunde.
        id: nachsehen
        property int runden: 0
        interval: 4000
        repeat: true
        running: wurzel.visible && wurzel.schritt === "ollama" && wurzel.wartet !== "" && runden < 225
        onTriggered: {
            runden++;
            if (!helfer.laeuft)
                wurzel.seheNach(true);
        }
    }
    function halte() {
        if (!lader.laeuft)
            return;
        lader.halt = true;
        lader.abbrechen();
        laden = null;
    }
    Ruf {
        id: lader
        property bool halt: false
        onZeile: o => {
            if (o.lade)
                wurzel.laden = o.lade;
        }
        onFertig: (code, meldung) => {
            const m = wurzel.laden?.modell ?? "";
            wurzel.laden = null;
            if (halt)
                halt = false;
            else if (code === 0 && meldung === "") {
                wurzel.auswahl = m;
                wurzel.seheNach(true);
            } else
                wurzel.fehler = meldung || Sprache.t("Das Laden ist abgebrochen.", "The download stopped.");
        }
    }

    // ── Server, Cloud ──
    property var gefunden: [] // Modelle des Anbieters
    property bool schluesselZeigen: false
    property bool andereCloud: false
    function verbinde(neu, schluessel) {
        los(["orchard-ki", "anbieter-setze"], JSON.stringify(neu), z => {
            const id = z[0].gespeichert;
            kennung = id;
            const weiter = () => los(["orchard-ki", "modelle", id], "", m => {
                gefunden = m[0].modelle;
                leitung.ladeAnbieter();
                auswahl = gefunden.includes(leitung.modell) ? leitung.modell : gefunden[0] ?? "";
                gehe("modell");
            });
            if (schluessel !== "")
                los(["orchard-ki", "schluessel", id], schluessel, weiter);
            else
                weiter();
        });
    }
    // Vor dem Speichern prüfen: Schritt für Schritt, mit genauem Grund, wenn es hakt. Nichts wird gesendet außer GET /models.
    property var pruefung: []
    readonly property bool prueft: pruefer.laeuft
    function pruefeErst(neu, schluessel, dann) {
        pruefung = [];
        fehler = "";
        pruefer._dann = dann;
        pruefer.rufe(["orchard-ki", "pruefe"], JSON.stringify(Object.assign({}, neu, { schluessel: schluessel })));
    }
    Ruf {
        id: pruefer
        property var _dann: null
        onZeile: o => {
            if (o.schritt)
                wurzel.pruefung = wurzel.pruefung.concat([o.schritt]);
            else if (o.pruefung) {
                const d = _dann;
                _dann = null;
                if (o.pruefung.ok && d)
                    d(o.pruefung);
                else if (!o.pruefung.ok && o.pruefung.schritte.some(x => x.id === "schluessel"))
                    wurzel.schluesselZeigen = true; // der Grund steht in der Prüfliste
            }
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung || Sprache.t("Die Prüfung hat nicht geklappt.", "The test failed.");
        }
    }
    // Mac: speichern, Schlüssel, bei Bedarf den Tunnel-Dienst starten, dann die Modelle holen.
    function verbindeMac(neu, schluessel) {
        los(["orchard-ki", "anbieter-setze"], JSON.stringify(neu), z => {
            const id = z[0].gespeichert;
            kennung = id;
            const modelle = () => los(["orchard-ki", "mac", id], "", m => {
                gefunden = m[0].mac.modelle;
                leitung.ladeAnbieter();
                auswahl = m[0].mac.geladen[0] ?? (gefunden.includes(leitung.modell) ? leitung.modell : gefunden[0] ?? "");
                gehe("modell");
            });
            const tunnel = () => neu.dienst ? los(["orchard-ki", "mac-tunnel", id, "an"], "", modelle) : modelle();
            if (schluessel !== "")
                los(["orchard-ki", "schluessel", id], schluessel, tunnel);
            else
                tunnel();
        });
    }
    onFehlerChanged: if (/Schlüssel|key/.test(fehler))
        schluesselZeigen = true

    // ── Claude Code, Codex ──
    property var projekte: []

    // ── Probe ──
    property var probe: null // {text, sekunden, lokal}
    readonly property string wohin: {
        const a = anbieter;
        if (!a)
            return "";
        if (a.art === "ollama")
            return host(a) === "127.0.0.1" || host(a) === "localhost" ? Sprache.t("Deine Nachrichten bleiben auf diesem Computer.", "Your messages stay on this computer.") : Sprache.t("Deine Nachrichten gehen an %1 in deinem Netz.", "Your messages go to %1 on your network.").arg(host(a));
        if (a.art === "mac")
            return Sprache.t("Deine Nachrichten gehen an deinen Mac und bleiben bei dir. Er lädt das Modell bei der ersten Frage.", "Your messages go to your Mac and stay with you. It loads the model on the first question.");
        if (a.art === "eigen" && a.lokal)
            return Sprache.t("Deine Nachrichten gehen an deinen Server %1 und bleiben in deinem Netz.", "Your messages go to your server %1 and stay on your network.").arg(host(a));
        if (a.art === "openai")
            return Sprache.t("Deine Nachrichten gehen über das Internet an OpenAI.", "Your messages go to OpenAI over the internet.");
        if (a.art === "eigen")
            return Sprache.t("Deine Nachrichten gehen über das Internet an %1.", "Your messages go to %1 over the internet.").arg(host(a));
        return Sprache.t("%1 liest nur im Ordner %2. Was es liest, und deine Fragen gehen an %3.", "%1 only reads in the folder %2. What it reads and your questions go to %3.").arg(a.name).arg((a.ordner ?? "").replace(leitung.heim, "~")).arg(a.art === "claude" ? "Anthropic" : "OpenAI");
    }

    Loader {
        id: buehne
        anchors.fill: parent
        sourceComponent: ({
                wer: wer,
                ollama: ollamaSchritt,
                ollamaModell: ollamaModell,
                server: server,
                mac: macSchritt,
                cloud: cloud,
                modell: modellSchritt,
                programm: programm,
                ordner: ordner,
                probe: probeSchritt
            })[wurzel.schritt] ?? wer
    }
    Connections {
        target: buehne.item
        function onZurueckGewaehlt() {
            wurzel.zurueck();
        }
    }

    Component {
        id: wer
        Schritt {
            breite: wurzel.breite
            zurueck: wurzel.abbrechbar
            frage: Sprache.t("Wer soll antworten?", "Who should answer?")
            text: wurzel.hinweis !== "" ? wurzel.hinweis : Sprache.t("Bis du hier wählst, geht nichts hinaus.", "Nothing leaves until you choose here.")
            Repeater {
                model: [
                    { id: "hier", symbol: "computer", de: "Auf diesem Computer", en: "On this computer", tde: "Kostenlos und privat. Braucht 1–3 GB Platz.", ten: "Free and private. Needs 1–3 GB of space.", lokal: true },
                    { id: "mac", symbol: "laptop", de: "Mac mit MLX", en: "Mac with MLX", tde: "Dein Mac rechnet, über Tailscale oder einen SSH-Tunnel. Modelle lädt er nur bei Bedarf.", ten: "Your Mac does the work, via Tailscale or an SSH tunnel. It loads models only when needed.", lokal: true },
                    { id: "server", symbol: "dns", de: "Eigener Server", en: "Your own server", tde: "Ein Rechner in deinem Netz, z. B. mit Ollama oder llama.cpp.", ten: "A computer on your network, e.g. running Ollama or llama.cpp.", lokal: true },
                    { id: "cloud", symbol: "cloud", de: "Cloud", en: "Cloud", tde: "OpenAI oder ein anderer Anbieter, mit eigenem Schlüssel. Kostet pro Frage.", ten: "OpenAI or another provider, with your own key. Costs per question.", lokal: false },
                    { id: "programm", symbol: "terminal", de: "Claude Code oder Codex", en: "Claude Code or Codex", tde: wurzel.programme.some(p => p.vorhanden) ? Sprache.t("Installiert. Liest in einem Projektordner mit.", "Installed. Reads along in a project folder.") : Sprache.t("Noch nicht installiert. Hier steht, wie es geht.", "Not installed yet. See how to get it."), ten: "", lokal: false }
                ]
                WahlKarte {
                    required property var modelData
                    width: parent.width
                    symbol: modelData.symbol
                    titel: Sprache.t(modelData.de, modelData.en)
                    text: modelData.ten === "" ? modelData.tde : Sprache.t(modelData.tde, modelData.ten)
                    marke: modelData.lokal ? Sprache.t("Lokal", "Local") : "Cloud"
                    markenFarbe: modelData.lokal ? Optik.gut : Optik.leise
                    gewaehlt: wurzel.wahlArt === modelData.id
                    onGedrueckt: {
                        if (modelData.id === "hier") {
                            wurzel.gehe("ollama");
                            wurzel.seheNach(false);
                        } else
                            wurzel.gehe(modelData.id);
                    }
                }
            }
        }
    }

    Component {
        id: ollamaSchritt
        Schritt {
            readonly property var o: wurzel.ollama
            readonly property string befehl: wurzel.wartet === "starten" || o?.installiert ? "sudo systemctl enable --now ollama" : "sudo pacman -S ollama && sudo systemctl enable --now ollama"
            breite: wurzel.breite
            zurueck: true
            nummer: 1
            von: 3
            symbol: "computer"
            beschaeftigt: wurzel.beschaeftigt && wurzel.wartet === ""
            fehler: wurzel.fehler
            frage: o === null ? Sprache.t("Ich sehe nach, ob Ollama da ist …", "Checking whether Ollama is there …") : !o.hier ? Sprache.t("Ollama antwortet nicht", "Ollama does not answer") : o.installiert ? Sprache.t("Ollama ist installiert, läuft aber nicht", "Ollama is installed but not running") : Sprache.t("Ollama installieren", "Install Ollama")
            text: o === null ? "" : !o.hier ? Sprache.t("Unter %1 läuft kein Ollama. Läuft der andere Rechner?", "No Ollama is running at %1. Is the other computer on?").arg(wurzel.host(wurzel.leitung.anbieter.find(a => a.id === "ollama"))) : wurzel.wartet !== "" ? Sprache.t("Im Terminal läuft es gerade. Sobald Ollama antwortet, geht es hier von selbst weiter.", "It is running in the terminal now. As soon as Ollama answers, this continues by itself.") : o.installiert ? Sprache.t("Ein Befehl startet es, auch nach jedem Neustart. Er läuft sichtbar im Terminal und fragt nach deinem Passwort.", "One command starts it, also after every restart. It runs visibly in the terminal and asks for your password.") : Sprache.t("Ollama lässt Sprachmodelle auf diesem Computer laufen, ohne Konto und ohne Internet. Die Installation läuft sichtbar im Terminal und fragt nach deinem Passwort.", "Ollama runs language models on this computer, without an account and offline. The installation runs visibly in the terminal and asks for your password.")
            haupt: o === null ? "" : !o.hier || wurzel.wartet !== "" ? Sprache.t("Nochmal nachsehen", "Check again") : o.installiert ? Sprache.t("Im Terminal starten", "Start in terminal") : Sprache.t("Im Terminal installieren", "Install in terminal")
            hauptSymbol: !o?.hier || wurzel.wartet !== "" ? "refresh" : "terminal"
            onWeiter: {
                if (!o.hier || wurzel.wartet !== "") {
                    wurzel.seheNach(false);
                    return;
                }
                const was = o.installiert ? "starten" : "installieren";
                wurzel.los(["orchard-ki", "ollama-terminal", was], "", () => {
                    wurzel.wartet = was;
                    nachsehen.runden = 0;
                });
            }
            Rectangle {
                width: parent.width
                height: 40
                visible: o !== null && o.hier && !o.laeuft
                radius: 12
                color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.3) : Qt.rgba(0, 0, 0, 0.06)
                Schrift {
                    x: 14
                    width: parent.width - 28
                    height: parent.height
                    text: "$ " + befehl
                    font.family: Optik.schriftFest
                    groesse: Optik.klein + 1
                    elide: Text.ElideMiddle
                }
            }
        }
    }

    Component {
        id: ollamaModell
        Schritt {
            id: s
            readonly property var o: wurzel.ollama
            readonly property var da: o?.modelle ?? []
            readonly property var neu: (o?.vorschlaege ?? []).filter(v => !da.some(m => m.name === v.name))
            readonly property bool geladen: da.some(m => m.name === wurzel.auswahl)
            readonly property var vorschlag: neu.find(v => v.name === wurzel.auswahl) ?? null
            breite: wurzel.breite
            zurueck: true
            nummer: 2
            von: 3
            symbol: "neurology"
            fehler: wurzel.fehler
            frage: Sprache.t("Welches Modell?", "Which model?")
            text: da.length === 0 ? Sprache.t("Ollama läuft. Jetzt fehlt noch ein Modell. Das empfohlene passt zu %1 Arbeitsspeicher.", "Ollama is running. Now it needs a model. The recommended one suits %1 of memory.").arg(wurzel.groesse(o?.speicher ?? 0)) : Sprache.t("Kleinere Modelle antworten schneller, größere genauer.", "Smaller models answer faster, bigger ones more accurately.")
            haupt: wurzel.laden !== null ? "" : geladen ? (wurzel.vorher ? Sprache.t("Übernehmen", "Use it") : Sprache.t("Weiter", "Continue")) : vorschlag ? Sprache.t("Laden (%1)", "Download (%1)").arg(wurzel.groesse(vorschlag.groesse)) : ""
            hauptSymbol: geladen ? "arrow_forward" : "download"
            hauptGeht: geladen || (vorschlag?.passt ?? false)
            onWeiter: {
                if (geladen)
                    wurzel.nimm("ollama", wurzel.auswahl);
                else {
                    wurzel.fehler = "";
                    wurzel.laden = { modell: wurzel.auswahl, geladen: 0, gesamt: 0 };
                    lader.rufe(["orchard-ki", "ollama-lade", "ollama", wurzel.auswahl]);
                }
            }
            Repeater {
                model: s.da.map(m => ({ name: m.name, groesse: m.groesse, da: true, empfohlen: false, passt: true })).concat(s.neu)
                ModellZeile {
                    required property var modelData
                    width: parent.width
                    name: modelData.name
                    zusatz: modelData.da ? Sprache.t("geladen", "downloaded") : wurzel.groesse(modelData.groesse) + (modelData.passt ? "" : Sprache.t(" · zu wenig Platz", " · not enough space"))
                    empfohlen: modelData.empfohlen === true
                    an: wurzel.auswahl === modelData.name
                    enabled: wurzel.laden === null
                    onGewaehlt: wurzel.auswahl = modelData.name
                }
            }
            // Fortschritt beim Laden
            Column {
                width: parent.width
                spacing: 8
                visible: wurzel.laden !== null
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Optik.beruehrt
                    Rectangle {
                        readonly property real anteil: wurzel.laden && wurzel.laden.gesamt > 0 ? wurzel.laden.geladen / wurzel.laden.gesamt : 0
                        width: Math.max(8, parent.width * anteil)
                        height: parent.height
                        radius: 4
                        color: Optik.akzent
                        Behavior on width {
                            NumberAnimation {
                                duration: 300
                            }
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 34
                    Schrift {
                        height: parent.height
                        leise: true
                        text: !wurzel.laden || wurzel.laden.gesamt === 0 ? Sprache.t("Verbindet …", "Connecting …") : Sprache.t("%1 von %2", "%1 of %2").arg(wurzel.groesse(wurzel.laden.geladen)).arg(wurzel.groesse(wurzel.laden.gesamt))
                    }
                    Knopf {
                        anchors.right: parent.right
                        text: Sprache.t("Anhalten", "Pause")
                        symbol: "pause"
                        onGedrueckt: wurzel.halte()
                    }
                }
            }
        }
    }

    Component {
        id: server
        Schritt {
            id: s
            readonly property var alt: wurzel.leitung.anbieter.find(a => a.art === "eigen" && a.lokal) ?? null
            breite: wurzel.breite
            zurueck: true
            nummer: 1
            von: 3
            symbol: "dns"
            fehler: wurzel.fehler
            frage: Sprache.t("Wo läuft dein Server?", "Where is your server?")
            text: Sprache.t("Die Adresse der OpenAI-Schnittstelle, sie endet meist auf /v1. Ollama nutzt Port 11434, llama.cpp 8080.", "The address of the OpenAI-compatible interface, it usually ends in /v1. Ollama uses port 11434, llama.cpp 8080.")
            haupt: Sprache.t("Verbinden", "Connect")
            hauptSymbol: "link"
            beschaeftigt: wurzel.beschaeftigt || wurzel.prueft
            hauptGeht: adresse.text.trim().length > 0 && !wurzel.prueft
            onWeiter: {
                const neu = { id: alt?.id, art: "eigen", name: adresse.text.replace(/^https?:\/\//, "").split(/[/:]/)[0].slice(0, 60) || "Server", adresse: adresse.text.trim(), lokal: true }, k = schluessel.text.trim();
                wurzel.pruefeErst(neu, k, p => {
                    adresse.text = p.adresse;
                    wurzel.verbinde(Object.assign(neu, { adresse: p.adresse }), k);
                });
            }
            Suchfeld {
                id: adresse
                width: parent.width
                implicitHeight: 42
                symbol: "link"
                hinweis: Sprache.t("z. B. 192.168.1.20:8080 oder rechner:8080", "e.g. 192.168.1.20:8080 or computer:8080")
                text: alt?.adresse ?? ""
                onAngenommen: if (s.hauptGeht)
                    s.weiter()
                Component.onCompleted: feld.forceActiveFocus()
            }
            Suchfeld {
                id: schluessel
                width: parent.width
                implicitHeight: 42
                visible: wurzel.schluesselZeigen
                symbol: "key"
                geheim: true
                hinweis: Sprache.t("Schlüssel, wird verschlüsselt abgelegt", "Key, stored encrypted")
            }
            Knopf {
                visible: !wurzel.schluesselZeigen
                flach: true
                symbol: "key"
                text: Sprache.t("Der Server braucht einen Schlüssel", "The server needs a key")
                onGedrueckt: wurzel.schluesselZeigen = true
            }
            Pruefliste {
                width: parent.width
                schritte: wurzel.pruefung
                laeuft: wurzel.prueft
            }
        }
    }

    Component {
        id: macSchritt
        Schritt {
            id: s
            readonly property var alt: wurzel.leitung.anbieter.find(a => a.art === "mac") ?? null
            property bool tunnelArt: (alt?.dienst ?? "") !== ""
            breite: wurzel.breite
            zurueck: true
            nummer: 1
            von: 3
            symbol: "laptop"
            beschaeftigt: wurzel.beschaeftigt || wurzel.prueft
            fehler: wurzel.fehler
            frage: Sprache.t("Wie erreicht Orchard deinen Mac?", "How does Orchard reach your Mac?")
            text: tunnelArt ? Sprache.t("Ein Name aus deiner SSH-Konfiguration. Orchard hält den Tunnel als eigenen Dienst offen; die Anmeldung muss ohne Passwort klappen.", "A name from your SSH configuration. Orchard keeps the tunnel open as its own service; signing in must work without a password.") : Sprache.t("Die Adresse des Servers, sie endet auf /v1. Mit Tailscale reicht der Name des Mac im Tailnetz.", "The server address, it ends in /v1. With Tailscale the Mac's name in your tailnet is enough.")
            haupt: Sprache.t("Verbinden", "Connect")
            hauptSymbol: "link"
            hauptGeht: ziel.text.trim() !== "" && !wurzel.prueft
            neben: tunnelArt ? Sprache.t("Adresse eingeben", "Enter an address") : Sprache.t("SSH-Tunnel nehmen", "Use an SSH tunnel")
            onNebenGewaehlt: {
                tunnelArt = !tunnelArt;
                ziel.text = tunnelArt ? (alt?.dienst ?? "") : (alt && !alt.dienst ? alt.adresse : "");
            }
            onWeiter: {
                const k = schluessel.text.trim();
                schluessel.text = "";
                const neu = { id: alt?.id, art: "mac", name: alt?.name ?? "Mac", lokal: true, angeboten: alt?.angeboten ?? [], modell: alt?.modell ?? "" };
                if (tunnelArt) {
                    neu.dienst = ziel.text.trim();
                    wurzel.verbindeMac(neu, k);
                    return;
                }
                // Erst prüfen: so steht beim Fehler gleich da, ob Name, Port, Schlüssel oder Modell fehlt.
                neu.adresse = ziel.text.trim();
                wurzel.pruefeErst(neu, k, p => {
                    ziel.text = p.adresse;
                    wurzel.verbindeMac(Object.assign(neu, { adresse: p.adresse }), k);
                });
            }
            Suchfeld {
                id: ziel
                width: parent.width
                implicitHeight: 42
                symbol: s.tunnelArt ? "vpn_key" : "link"
                hinweis: s.tunnelArt ? "mein-mac" : Sprache.t("z. B. 192.168.1.20 oder mein-mac:8080", "e.g. 192.168.1.20 or my-mac:8080")
                text: s.tunnelArt ? (s.alt?.dienst ?? "") : (s.alt && !s.alt.dienst ? s.alt.adresse : "")
                onAngenommen: if (s.hauptGeht)
                    s.weiter()
                Component.onCompleted: feld.forceActiveFocus()
            }
            Suchfeld {
                id: schluessel
                width: parent.width
                implicitHeight: 42
                symbol: "key"
                geheim: true
                hinweis: s.alt?.schluessel ? Sprache.t("Schlüssel gespeichert, leer lassen zum Behalten", "Key stored, leave empty to keep it") : Sprache.t("Schlüssel des Servers, wird verschlüsselt abgelegt", "Server key, stored encrypted")
                onAngenommen: if (s.hauptGeht)
                    s.weiter()
            }
            Pruefliste {
                width: parent.width
                schritte: wurzel.pruefung
                laeuft: wurzel.prueft
            }
        }
    }

    Component {
        id: cloud
        Schritt {
            id: s
            readonly property var openai: wurzel.leitung.anbieter.find(a => a.art === "openai") ?? null
            readonly property var alt: wurzel.leitung.anbieter.find(a => a.art === "eigen" && !a.lokal) ?? null
            breite: wurzel.breite
            zurueck: true
            nummer: 1
            von: 3
            symbol: "key"
            beschaeftigt: wurzel.beschaeftigt
            fehler: wurzel.fehler
            frage: wurzel.andereCloud ? Sprache.t("Welcher Anbieter?", "Which provider?") : Sprache.t("Dein Schlüssel für OpenAI", "Your OpenAI key")
            text: wurzel.andereCloud ? Sprache.t("Jeder Anbieter mit OpenAI-Schnittstelle geht. Die Adresse steht in seiner Anleitung und beginnt mit https.", "Any provider with an OpenAI-compatible interface works. Its address is in its docs and starts with https.") : (openai?.schluessel ? Sprache.t("Ein Schlüssel ist schon gespeichert. Leer lassen, um ihn zu behalten.", "A key is already stored. Leave empty to keep it.") : Sprache.t("Du bekommst ihn auf platform.openai.com unter „API keys“.", "You get it on platform.openai.com under “API keys”.")) + " " + Sprache.t("Er wird verschlüsselt auf diesem Computer abgelegt und taucht nirgends im Klartext auf.", "It is stored encrypted on this computer and never appears in plain text.")
            haupt: Sprache.t("Prüfen", "Check")
            hauptSymbol: "verified_user"
            hauptGeht: wurzel.andereCloud ? ziel.text.trim().startsWith("https://") : (schluessel.text.trim() !== "" || openai?.schluessel === true)
            neben: wurzel.andereCloud ? Sprache.t("Doch OpenAI", "Use OpenAI after all") : Sprache.t("Anderer Anbieter", "Another provider")
            onNebenGewaehlt: wurzel.andereCloud = !wurzel.andereCloud
            onWeiter: {
                const k = schluessel.text.trim();
                schluessel.text = "";
                if (wurzel.andereCloud)
                    wurzel.verbinde({ id: alt?.id, art: "eigen", name: ziel.text.replace(/^https:\/\//, "").split("/")[0].slice(0, 60), adresse: ziel.text.trim(), lokal: false }, k);
                else
                    wurzel.verbinde({ id: "openai", art: "openai", name: "OpenAI" }, k);
            }
            Suchfeld {
                id: ziel
                width: parent.width
                implicitHeight: 42
                visible: wurzel.andereCloud
                symbol: "link"
                hinweis: "https://api.example.com/v1"
                text: alt?.adresse ?? ""
            }
            Suchfeld {
                id: schluessel
                width: parent.width
                implicitHeight: 42
                symbol: "key"
                geheim: true
                hinweis: wurzel.andereCloud ? Sprache.t("Schlüssel", "Key") : Sprache.t("Schlüssel einfügen (sk-…)", "Paste your key (sk-…)")
                onAngenommen: if (s.hauptGeht)
                    s.weiter()
                Component.onCompleted: feld.forceActiveFocus()
            }
        }
    }

    Component {
        id: modellSchritt
        Schritt {
            id: s
            readonly property var liste: wurzel.gefunden.filter(m => m.toLowerCase().includes(filter.text.trim().toLowerCase()))
            breite: wurzel.breite
            zurueck: true
            nummer: 2
            von: 3
            symbol: "neurology"
            frage: Sprache.t("Welches Modell?", "Which model?")
            text: wurzel.gefunden.length === 0 ? Sprache.t("Die Verbindung steht, aber dort ist noch kein Modell. Trag den Namen ein, wenn du ihn kennst.", "Connected, but there is no model yet. Type its name if you know it.") : wurzel.gefunden.length === 1 ? Sprache.t("Verbunden, ein Modell gefunden.", "Connected, one model found.") : Sprache.t("Verbunden, %1 Modelle gefunden.", "Connected, %1 models found.").arg(wurzel.gefunden.length)
            haupt: wurzel.vorher ? Sprache.t("Übernehmen", "Use it") : Sprache.t("Weiter", "Continue")
            hauptSymbol: "arrow_forward"
            hauptGeht: wurzel.auswahl !== ""
            onWeiter: wurzel.nimm(wurzel.kennung, wurzel.auswahl)
            Suchfeld {
                id: filter
                width: parent.width
                visible: wurzel.gefunden.length > 6 || wurzel.gefunden.length === 0
                hinweis: wurzel.gefunden.length === 0 ? Sprache.t("Name des Modells", "Model name") : Sprache.t("Modell suchen", "Search models")
                onTextChanged: if (wurzel.gefunden.length === 0)
                    wurzel.auswahl = text.trim()
            }
            Repeater {
                model: s.liste.slice(0, 40)
                ModellZeile {
                    required property string modelData
                    width: parent.width
                    name: modelData
                    an: wurzel.auswahl === modelData
                    onGewaehlt: wurzel.auswahl = modelData
                }
            }
        }
    }

    Component {
        id: programm
        Schritt {
            breite: wurzel.breite
            zurueck: true
            nummer: 1
            von: 3
            symbol: "terminal"
            frage: Sprache.t("Welches Programm?", "Which program?")
            text: Sprache.t("Es läuft abgeschirmt und darf hier nur lesen. Ändern kannst du später im Terminal.", "It runs shielded and may only read here. You can make changes later in the terminal.")
            fehler: wurzel.programme.some(p => p.vorhanden && !p.schirm) ? Sprache.t("Zum Abschirmen fehlt bubblewrap. Im Terminal: sudo pacman -S bubblewrap", "bubblewrap is missing for shielding. In a terminal: sudo pacman -S bubblewrap") : ""
            Repeater {
                model: wurzel.programme
                WahlKarte {
                    required property var modelData
                    width: parent.width
                    symbol: "terminal"
                    titel: modelData.name
                    text: modelData.vorhanden ? (modelData.ordner ? Sprache.t("Installiert · ", "Installed · ") + modelData.ordner.replace(wurzel.leitung.heim, "~") : Sprache.t("Installiert", "Installed")) : modelData.art === "codex" ? Sprache.t("Nicht installiert. Im Terminal: sudo pacman -S openai-codex", "Not installed. In a terminal: sudo pacman -S openai-codex") : Sprache.t("Nicht installiert. Anleitung: code.claude.com/docs", "Not installed. Guide: code.claude.com/docs")
                    marke: modelData.vorhanden ? "" : Sprache.t("fehlt", "missing")
                    markenFarbe: Optik.leise
                    opacity: modelData.vorhanden ? 1 : 0.6
                    gewaehlt: wurzel.leitung.gewaehlt && wurzel.leitung.wahl.id === modelData.id
                    onGedrueckt: {
                        if (!modelData.vorhanden || !modelData.schirm)
                            return;
                        wurzel.kennung = modelData.id;
                        wurzel.gehe("ordner");
                        wurzel.los(["orchard-ki", "projekte"], "", z => wurzel.projekte = z[0].projekte);
                    }
                }
            }
        }
    }

    Component {
        id: ordner
        Schritt {
            id: s
            breite: wurzel.breite
            zurueck: true
            nummer: 2
            von: 3
            symbol: "folder"
            fehler: wurzel.fehler
            beschaeftigt: wurzel.beschaeftigt
            frage: Sprache.t("In welchem Ordner?", "In which folder?")
            text: Sprache.t("Nur dort darf %1 lesen. Den ganzen persönlichen Ordner bekommt es nie.", "Only there may %1 read. It never gets your whole home folder.").arg(wurzel.anbieter?.name ?? "")
            haupt: Sprache.t("Weiter", "Continue")
            hauptSymbol: "arrow_forward"
            hauptGeht: pfad.text.trim() !== ""
            onWeiter: {
                const p = pfad.text.trim();
                wurzel.los(["orchard-ki", "anbieter-setze"], JSON.stringify({ id: wurzel.kennung, art: wurzel.anbieter.art, name: wurzel.anbieter.name, ordner: p.startsWith("~") ? wurzel.leitung.heim + p.slice(1) : p }), () => wurzel.nimm(wurzel.kennung, ""));
            }
            Flow {
                width: parent.width
                spacing: 6
                visible: wurzel.projekte.length > 0
                Repeater {
                    model: wurzel.projekte
                    Knopf {
                        required property string modelData
                        readonly property string kurz: modelData.replace(wurzel.leitung.heim, "~")
                        implicitHeight: 32
                        symbol: "folder"
                        symbolGroesse: 16
                        text: kurz
                        aktiv: pfad.text === kurz
                        onGedrueckt: pfad.text = kurz
                    }
                }
            }
            Suchfeld {
                id: pfad
                width: parent.width
                implicitHeight: 42
                symbol: "folder"
                hinweis: "~/Projekte/garten"
                text: (wurzel.anbieter?.ordner ?? "").replace(wurzel.leitung.heim, "~")
                onAngenommen: if (s.hauptGeht)
                    s.weiter()
            }
        }
    }

    Component {
        id: probeSchritt
        Schritt {
            readonly property bool gut: wurzel.probe !== null
            breite: wurzel.breite
            zurueck: !gut
            nummer: 3
            von: 3
            symbol: gut ? "check_circle" : "network_check"
            beschaeftigt: wurzel.beschaeftigt
            fehler: wurzel.fehler
            frage: gut ? Sprache.t("Alles bereit", "All set") : Sprache.t("Noch eine Probe", "One last test")
            text: gut ? "" : Sprache.t("Eine echte Frage zeigt, ob alles klappt. Gesendet wird nur der Satz „Begrüße mich bitte in einem kurzen Satz.“", "A real question shows whether everything works. Only the sentence “Please greet me in one short sentence.” is sent.")
            haupt: gut ? Sprache.t("Loslegen", "Start chatting") : wurzel.beschaeftigt ? Sprache.t("Wartet auf Antwort …", "Waiting for an answer …") : Sprache.t("Verbindung prüfen", "Test connection")
            hauptSymbol: gut ? "forum" : "send"
            neben: gut || wurzel.beschaeftigt ? "" : Sprache.t("Ohne Probe fertig", "Finish without test")
            onWeiter: {
                if (gut) {
                    wurzel.fertig();
                    return;
                }
                wurzel.los(["orchard-ki", "probe"], JSON.stringify({ anbieter: wurzel.kennung, modell: wurzel.modell }), z => wurzel.probe = z[z.length - 1].probe);
            }
            onNebenGewaehlt: wurzel.fertig()
            // Wohin Nachrichten gehen: immer sichtbar, bevor und nachdem geprüft wurde.
            Karte {
                width: parent.width
                height: wohinText.implicitHeight + 30
                Plakette {
                    id: marke
                    x: 14
                    y: 15
                    lokal: wurzel.anbieter !== null && wurzel.leitung.istLokal(wurzel.anbieter, wurzel.modell)
                }
                Schrift {
                    id: wohinText
                    anchors {
                        left: marke.right
                        leftMargin: 10
                        right: parent.right
                        rightMargin: 14
                    }
                    y: 15
                    text: wurzel.wohin
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    verticalAlignment: Text.AlignTop
                }
            }
            Karte {
                width: parent.width
                height: antwort.implicitHeight + 30
                visible: wurzel.probe !== null
                color: Qt.alpha(Optik.gut, 0.14)
                Column {
                    id: antwort
                    x: 14
                    y: 15
                    width: parent.width - 28
                    spacing: 4
                    Schrift {
                        width: parent.width
                        text: Sprache.t("%1 antwortet nach %2 s:", "%1 answered after %2 s:").arg(wurzel.anbieter?.name ?? "").arg((wurzel.probe?.sekunden ?? 0).toLocaleString(Sprache.gebiet, "f", 1))
                        leise: true
                        groesse: Optik.klein
                    }
                    Schrift {
                        width: parent.width
                        // Probe-Antwort als reiner Text: Markdown-Zeichen weg
                        text: "„" + (wurzel.probe?.text ?? "").replace(/\*\*|__|`/g, "").trim() + "“"
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        maximumLineCount: 4
                    }
                }
            }
        }
    }

    component ModellZeile: Rectangle {
        id: zeile
        property string name: ""
        property string zusatz: ""
        property bool empfohlen: false
        property bool an: false
        signal gewaehlt
        height: 46
        radius: 14
        color: an ? Qt.alpha(Optik.akzent, 0.2) : maus.containsMouse ? Optik.beruehrt : Optik.erhoben
        border.width: an ? 2 : 0
        border.color: Optik.akzent
        opacity: enabled ? 1 : 0.5
        activeFocusOnTab: true
        Accessible.role: Accessible.RadioButton
        Accessible.name: name
        Accessible.checked: an
        Keys.onSpacePressed: gewaehlt()
        Rectangle {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: 9
            color: "transparent"
            border.width: 2
            border.color: zeile.an ? Optik.akzent : Optik.leise
            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: 4
                visible: zeile.an
                color: Optik.akzent
            }
        }
        Schrift {
            x: 44
            width: parent.width - x - rechts.width - 20
            height: parent.height
            text: zeile.name
            font.weight: zeile.an ? Font.DemiBold : Font.Normal
            elide: Text.ElideMiddle
        }
        Row {
            id: rechts
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: zeile.empfohlen
                width: emp.implicitWidth + 14
                height: 20
                radius: 10
                color: Qt.alpha(Optik.akzent, 0.2)
                Schrift {
                    id: emp
                    anchors.centerIn: parent
                    text: Sprache.t("Empfohlen", "Recommended")
                    groesse: Optik.klein
                    color: Optik.akzent
                }
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: zeile.zusatz
                leise: true
                groesse: Optik.klein
            }
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: zeile.gewaehlt()
        }
    }
}
