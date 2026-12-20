import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "markdown.js" as Markdown

// Kopfzeile mit Modellwahl, Verlauf, Eingabe.
Item {
    id: wurzel

    required property Leitung leitung
    required property Rueckfrage rueckfrage
    signal einrichten

    function entwurf(text) {
        eingabe.text = text;
        eingabe.cursorPosition = eingabe.length;
        fokus();
    }
    function fokus() {
        eingabe.forceActiveFocus();
    }
    function sende() {
        if (leitung.sende(eingabe.text)) {
            eingabe.text = "";
            verlauf.folgt = true;
        }
    }
    function oeffne(kodiert) {
        const ziel = Markdown.lesbar(kodiert);
        if (ziel !== "")
            rueckfrage.frage(Sprache.t("Diese Adresse öffnen?", "Open this address?"), ziel, Sprache.t("Öffnen", "Open"), false, () => Quickshell.execDetached(["xdg-open", ziel]));
    }

    Item {
        id: kopf
        width: parent.width
        height: eng ? 98 : 58
        readonly property bool eng: width < 420 // zwei Reihen
        // Im schmalen Fenster nur das Modell; wohin es geht, sagt die Plakette daneben.
        readonly property bool schmal: wurzel.width < 540
        readonly property int zeichen: Math.max(6, Math.min(48, Math.floor((width - (eng ? 0 : rechts.width) - plakette.width - 130) / 8)))
        function gekuerzt(t) {
            return t.length > zeichen ? t.slice(0, zeichen - 1) + "…" : t;
        }
        Row {
            x: 20
            y: 12
            spacing: 10
            Knopf {
                id: modellKnopf
                text: {
                    const w = wurzel.leitung.wahl;
                    if (!w)
                        return "…";
                    const m = wurzel.leitung.modell;
                    return kopf.gekuerzt(m === "" ? w.name : kopf.schmal ? m : w.name + " · " + m);
                }
                symbol: "expand_more"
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
                rightMargin: 20
            }
            y: kopf.eng ? 54 : 12
            spacing: 8
            Knopf {
                visible: wurzel.leitung.programm
                symbol: "terminal"
                text: wurzel.width > 680 ? Sprache.t("Im Terminal weiterarbeiten", "Continue in terminal") : ""
                Accessible.name: Sprache.t("Im Terminal weiterarbeiten", "Continue in terminal")
                onGedrueckt: terminal.rufe(["orchard-ki", "terminal", wurzel.leitung.wahl.id].concat(wurzel.leitung.aktuell !== "" ? [wurzel.leitung.aktuell] : []))
            }
            Knopf {
                symbol: wurzel.leitung.vertraulich ? "lock" : "lock_open"
                text: wurzel.width > 620 || (wurzel.leitung.vertraulich && !kopf.schmal) ? Sprache.t("Vertraulich", "Confidential") : ""
                Accessible.name: Sprache.t("Vertraulich: nur lokale Anbieter", "Confidential: local providers only")
                aktiv: wurzel.leitung.vertraulich
                enabled: !wurzel.leitung.laeuft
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
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                visible: !wurzel.leitung.programm
                text: "Agent"
            }
            Schalter {
                anchors.verticalCenter: parent.verticalCenter
                visible: !wurzel.leitung.programm
                name: Sprache.t("Agent: darf lesen und mit Rückfrage handeln", "Agent: may read, and act after asking")
                an: wurzel.leitung.agent
                enabled: !wurzel.leitung.laeuft
                onUmgeschaltet: neu => {
                    wurzel.leitung.agent = neu;
                    if (wurzel.leitung.aktuell !== "")
                        wurzel.leitung.aendere(wurzel.leitung.aktuell, { agent: neu });
                }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Optik.linie
        }
    }

    ListView {
        id: verlauf
        property bool folgt: true // am Ende bleiben, solange niemand hochscrollt
        anchors {
            top: kopf.bottom
            bottom: unten.top
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(760, parent.width - 40)
        topMargin: 18
        bottomMargin: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 1200
        model: wurzel.leitung.zeilen
        delegate: Nachricht {
            width: ListView.view.width
            onVerweis: z => wurzel.oeffne(z)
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
                    name: wurzel.leitung.frage !== null ? "front_hand" : wurzel.leitung.tut !== "" ? "build" : "more_horiz"
                    groesse: 16
                    color: Optik.akzent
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

    Column {
        anchors.centerIn: verlauf
        width: Math.min(440, verlauf.width)
        visible: verlauf.count === 0 && !wurzel.leitung.laeuft && wurzel.leitung.geladen && verlauf.height > implicitHeight
        spacing: 12
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: wurzel.leitung.bereit ? "forum" : "tune"
            groesse: 40
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: wurzel.leitung.bereit ? Sprache.t("Worum geht es?", "What is it about?") : Sprache.t("Noch nicht bereit", "Not ready yet")
            groesse: Optik.gross + 6
            font.weight: Font.Bold
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            text: {
                const l = wurzel.leitung, a = l.wahl;
                if (a === null)
                    return Sprache.t("Es ist kein Anbieter eingetragen.", "No provider has been added.");
                if (l.programm) {
                    if (!a.vorhanden)
                        return a.art === "codex" ? Sprache.t("Codex ist nicht installiert: sudo pacman -S openai-codex", "Codex is not installed: sudo pacman -S openai-codex") : Sprache.t("Claude Code ist nicht installiert. Die Anleitung steht auf code.claude.com/docs.", "Claude Code is not installed. See code.claude.com/docs.");
                    if (!a.schirm)
                        return Sprache.t("Zum sicheren Abschirmen fehlt bubblewrap: sudo pacman -S bubblewrap", "bubblewrap is missing to shield the program: sudo pacman -S bubblewrap");
                    if ((a.ordner ?? "") === "")
                        return Sprache.t("Wähle unter „Anbieter und Rechte“ einen Projektordner.", "Choose a project folder under “Providers and permissions”.");
                    return Sprache.t("Liest nur im Projektordner ", "Only reads inside the project folder ") + a.ordner + Sprache.t(". Zum Ändern im Terminal weiterarbeiten.", ". Continue in the terminal to make changes.");
                }
                if (a.art === "openai" && !a.schluessel)
                    return Sprache.t("Für OpenAI fehlt noch der Schlüssel.", "The key for OpenAI is still missing.");
                if (!l.gewaehlt)
                    return Sprache.t("Wähle zuerst, wer antworten soll. Vorher wird nichts gesendet.", "First choose who should answer. Nothing is sent before that.");
                if (l.modell === "")
                    return Sprache.t("Wähle oben links ein Modell.", "Choose a model at the top left.");
                return l.lokal ? Sprache.t("Die Antwort entsteht auf deinem eigenen Gerät oder Server.", "The answer is made on your own device or server.") : Sprache.t("Deine Nachrichten gehen an ", "Your messages go to ") + a.name + ".";
            }
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !wurzel.leitung.bereit
            text: Sprache.t("Anbieter einrichten", "Set up providers")
            onGedrueckt: wurzel.einrichten()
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
        spacing: 8
        Rectangle {
            width: parent.width
            height: meldung.implicitHeight + 20
            visible: wurzel.leitung.fehler !== ""
            radius: 12
            color: Qt.alpha(Optik.warnung, 0.14)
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
                    leftMargin: 40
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
                text: Sprache.t("Nochmal", "Retry")
                onGedrueckt: wurzel.leitung.wiederhole()
            }
        }
        Rectangle {
            width: parent.width
            height: Math.min(190, Math.max(50, eingabe.contentHeight + 28))
            radius: Math.min(18, Optik.rundung)
            color: Optik.erhoben
            border.width: eingabe.activeFocus ? 2 : 1
            border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
            Flickable {
                id: rolle
                x: 16
                y: 14
                width: parent.width - 76
                height: parent.height - 28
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
                        } else if (e.key === Qt.Key_Tab) {
                            e.accepted = true;
                            nextItemInFocusChain(true).forceActiveFocus();
                        }
                    }
                    Schrift {
                        visible: eingabe.text === ""
                        text: Sprache.t("Nachricht schreiben", "Write a message")
                        groesse: Optik.gross + 1
                        leise: true
                    }
                }
            }
            Knopf {
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    margins: 8
                }
                symbol: wurzel.leitung.laeuft ? "stop" : "arrow_upward"
                aktiv: !wurzel.leitung.laeuft
                farbe: wurzel.leitung.laeuft ? Optik.warnung : "transparent"
                enabled: wurzel.leitung.laeuft || (eingabe.text.trim() !== "" && wurzel.leitung.bereit)
                Accessible.name: wurzel.leitung.laeuft ? Sprache.t("Alles stoppen", "Stop everything") : Sprache.t("Senden", "Send")
                onGedrueckt: wurzel.leitung.laeuft ? wurzel.leitung.stopp() : wurzel.sende()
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
}
