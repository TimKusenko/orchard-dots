import QtQuick
import Quickshell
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
        const ok = bearbeitet ? leitung.bearbeite(eingabe.text) : leitung.sende(eingabe.text);
        if (ok) {
            eingabe.text = "";
            bearbeitet = false;
            verlauf.folgt = true;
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

    // Leerer Zustand: wohin es geht und ein paar Anfänge, die nur ins Feld wandern.
    Column {
        anchors.centerIn: verlauf
        width: Math.min(520, verlauf.width)
        visible: !wurzel.einrichten && verlauf.count === 0 && !wurzel.leitung.laeuft && wurzel.leitung.geladen && verlauf.height > leer.implicitHeight
        spacing: 12
        Leer {
            id: leer
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            symbol: verlauf.height < 360 ? "" : wurzel.leitung.programm ? "terminal" : "forum"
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
                model: [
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
            height: Math.min(220, Math.max(50, eingabe.contentHeight + 28)) + leiste.height
            radius: Math.min(22, Optik.rundung)
            color: Optik.erhoben
            border.width: eingabe.activeFocus ? 2 : 1
            border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
            Behavior on height {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Flickable {
                id: rolle
                x: 18
                y: 14
                width: parent.width - 36
                height: parent.height - 28 - leiste.height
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
                    enabled: wurzel.leitung.laeuft || (eingabe.text.trim() !== "" && wurzel.leitung.bereit)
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
