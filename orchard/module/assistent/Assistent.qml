import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.assistent
import "../../apps/assistent/markdown.js" as Markdown

// Assistent am Rand: Gespräch, Auskünfte ohne KI, Einrichten. Was er auf dem Computer tun soll,
// geht nur in der App, denn dort steht die Rückfrage vor jedem Schritt.
Klappe {
    id: fenster

    readonly property var leitung: Ki.leitung
    property bool einrichten: false
    readonly property bool leer: (leitung?.zeilen.count ?? 0) === 0 && Ki.auskuenfte.length === 0
    readonly property bool zeigtWahl: leitung !== null && leitung.geladen && (einrichten || !Ki.bereit && leer)

    name: "assistent"
    lage: Einstellungen.wert("assistent.seite", "rechts") === "links" ? "links" : "rechts"
    haftet: true
    breite: Math.max(360, Math.min(600, Einstellungen.wert("assistent.breite", 440)))
    hoehe: Math.min(920, height) // Klappe nimmt sich davon, was zwischen Leiste und Dock passt
    haelt: eingabe.text !== "" || (leitung?.laeuft ?? false) || nachfrage.visible || zeigtWahl
    beschaeftigt: eingabe.text !== "" || nachfrage.visible // Getipptes und offene Rückfragen bleiben
    onGeoeffnet: {
        einrichten = false;
        _hole();
        eingabe.forceActiveFocus();
        verlauf.folgt = true;
    }

    // Was anderswo getippt, aber nicht gesendet wurde, steht hier im Feld.
    function _hole() {
        if (Ki.offeneFrage === "" || !offen)
            return;
        eingabe.text = Ki.offeneFrage;
        eingabe.cursorPosition = eingabe.length;
    }
    Connections {
        target: Ki
        function onOffeneFrageChanged() {
            if (Ki.offeneFrage !== "")
                fenster._hole();
            else
                eingabe.text = "";
        }
    }
    function sende() {
        if (eingabe.text.trim() === "")
            return;
        if (!Ki.bereit) {
            einrichten = true;
        } else if (Ki.sende(eingabe.text)) {
            Ki.offeneFrage = "";
            eingabe.text = "";
            verlauf.folgt = true;
        }
    }

    // ── Kopf ──
    Item {
        id: kopf
        width: parent.width
        height: 58
        Rectangle {
            id: zeichen
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: 34
            radius: 17
            color: Optik.akzent
            Symbol {
                anchors.centerIn: parent
                name: "auto_awesome"
                groesse: 19
                voll: true
                color: Optik.aufAkzent
            }
        }
        Column {
            anchors {
                left: zeichen.right
                leftMargin: 11
                right: tasten.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 1
            Schrift {
                width: parent.width
                text: Sprache.t("Assistent", "Assistant")
                groesse: Optik.gross + 2
                font.weight: Font.Bold
            }
            Item {
                width: parent.width
                height: 17
                Row {
                    spacing: 5
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Ki.bereit ? Ki.womit : Sprache.t("Anbieter wählen", "Choose a provider")
                        width: Math.min(implicitWidth, kopf.width - 300)
                        groesse: Optik.klein + 1
                        leise: true
                        color: wahlMaus.containsMouse ? Optik.akzent : Optik.leise
                    }
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "expand_more"
                        groesse: 14
                        color: Optik.leise
                        rotation: fenster.einrichten ? 180 : 0
                    }
                    Plakette {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Ki.bereit && fenster.leitung?.geladen === true
                        implicitHeight: 17
                        lokal: fenster.leitung?.lokal ?? false
                    }
                }
                MouseArea {
                    id: wahlMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: fenster.einrichten = !fenster.einrichten
                }
            }
        }
        Row {
            id: tasten
            anchors {
                right: parent.right
                rightMargin: 14
                verticalCenter: parent.verticalCenter
            }
            spacing: 6
            Knopf {
                width: 34
                symbol: "edit_square"
                enabled: !fenster.leer
                Accessible.name: Sprache.t("Neues Gespräch", "New conversation")
                onGedrueckt: {
                    Ki.neu();
                    eingabe.forceActiveFocus();
                }
            }
            Knopf {
                width: 34
                symbol: "open_in_new"
                Accessible.name: Sprache.t("In der App öffnen", "Open in the app")
                onGedrueckt: {
                    if (eingabe.text !== "")
                        Ki.offeneFrage = eingabe.text;
                    Ki.inApp();
                }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            x: 16
            width: parent.width - 32
            height: 1
            color: Optik.linie
        }
    }

    // ── Verlauf ──
    ListView {
        id: verlauf
        property bool folgt: true
        anchors {
            top: kopf.bottom
            bottom: fuss.top
            bottomMargin: 6
        }
        x: 16
        width: parent.width - 32
        visible: !fenster.zeigtWahl
        topMargin: 14
        bottomMargin: 4
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 800
        model: fenster.leitung?.zeilen ?? null
        onContentHeightChanged: if (folgt)
            Qt.callLater(ende)
        onHeightChanged: if (folgt)
            Qt.callLater(ende)
        onMovementStarted: folgt = false
        onMovementEnded: folgt = atYEnd
        function ende() {
            // positionViewAtEnd kennt nur Zeilen, nicht die Auskünfte im Fuß der Liste.
            if (folgt)
                contentY = Math.max(originY - topMargin, originY + contentHeight + bottomMargin - height);
        }
        delegate: Column {
            id: eintrag
            required property int index
            required property string rolle
            required property string text
            required property string bilder
            required property string name
            required property string was
            required property string stand
            required property string anbieter
            required property string modell
            required property bool lokal
            required property bool abgebrochen
            required property bool ohneWerkzeug
            required property bool live
            required property string wid
            required property bool rueck
            required property bool rueckgaengig
            readonly property bool antwort: rolle === "assistent"
            width: ListView.view.width
            Auskuenfte {
                nach: eintrag.index
            }
            Item {
                width: parent.width
                height: blase.implicitHeight + (eintrag.antwort ? 22 : 0)
                Karte {
                    width: parent.width
                    height: parent.height - 12
                    visible: eintrag.antwort
                }
                Nachricht {
                    id: blase
                    x: eintrag.antwort ? 14 : 0
                    y: eintrag.antwort ? 12 : 0
                    width: parent.width - 2 * x
                    rolle: eintrag.rolle
                    text: eintrag.text
                    bilder: eintrag.bilder
                    name: eintrag.name
                    was: eintrag.was
                    stand: eintrag.stand
                    anbieter: eintrag.anbieter
                    modell: eintrag.modell
                    lokal: eintrag.lokal
                    abgebrochen: eintrag.abgebrochen
                    ohneWerkzeug: eintrag.ohneWerkzeug
                    live: eintrag.live
                    wid: eintrag.wid
                    rueck: eintrag.rueck
                    rueckgaengig: eintrag.rueckgaengig
                    onVerweis: z => {
                        const ziel = Markdown.lesbar(z);
                        if (ziel !== "")
                            nachfrage.frage(Sprache.t("Diese Adresse öffnen?", "Open this address?"), ziel, Sprache.t("Öffnen", "Open"), false, () => {
                                Flaechen.schliesse();
                                Quickshell.execDetached(["xdg-open", ziel]);
                            });
                    }
                }
            }
        }
        footer: Column {
            width: verlauf.width
            Auskuenfte {
                nach: -1
            }
            Item {
                width: parent.width
                height: visible ? 34 : 0
                visible: fenster.leitung?.sicht === true && fenster.leitung.frage === null
                Tippt {
                    y: 4
                    text: fenster.leitung?.denkt ? Sprache.t("Denkt nach …", "Thinking …") : ""
                }
            }
        }
    }
    // Auskünfte stehen dort, wo im Gespräch nach ihnen gefragt wurde; -1 = nach der letzten Zeile.
    component Auskuenfte: Column {
        id: stelle
        property int nach: -1
        width: parent?.width ?? 0
        Repeater {
            model: Ki.auskuenfte.filter(a => stelle.nach < 0 ? a.nach >= verlauf.count : a.nach === stelle.nach)
            Auskunft {
                required property var modelData
                width: stelle.width
                a: modelData
            }
        }
    }

    // Noch nichts gefragt
    Column {
        anchors.centerIn: verlauf
        width: verlauf.width - 20
        visible: verlauf.visible && fenster.leer && Ki.bereit
        spacing: 8
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "forum"
            groesse: 44
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Sprache.t("Worum geht es?", "What is it about?")
            groesse: Optik.gross + 7
            font.weight: Font.Bold
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            leise: true
            text: fenster.leitung?.lokal ? Sprache.t("Die Antwort entsteht auf deinem eigenen Gerät oder Server.", "The answer is made on your own device or server.") : Sprache.t("Deine Nachrichten gehen an ", "Your messages go to ") + (fenster.leitung?.wahl?.name ?? "") + "."
        }
    }
    Loader {
        anchors.fill: verlauf
        active: fenster.zeigtWahl
        // Festhalten, damit die Einrichtung bis zum Ende bleibt; später gesetzt, sonst Bindungsschleife.
        onLoaded: Qt.callLater(() => fenster.einrichten = true)
        sourceComponent: Einrichten {
            leitung: fenster.leitung
            wartet: eingabe.text.trim() !== ""
            onFertig: {
                fenster.einrichten = false;
                eingabe.forceActiveFocus();
            }
        }
    }

    // ── Fuß: Meldungen, Schnellfragen, Eingabe ──
    Column {
        id: fuss
        x: 16
        width: parent.width - 32
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        spacing: 10

        Rueckruf {
            width: parent.width
            leitung: fenster.leitung
        }
        Karte {
            width: parent.width
            height: satz.implicitHeight + 22
            visible: (fenster.leitung?.fehler ?? "") !== "" && !fenster.zeigtWahl
            color: Qt.alpha(Optik.warnung, 0.16)
            Symbol {
                x: 12
                height: parent.height
                name: "error"
                color: Optik.warnung
            }
            Schrift {
                id: satz
                x: 40
                y: 11
                width: parent.width - 40 - (nochmal.visible ? nochmal.width + 16 : 12)
                text: fenster.leitung?.fehler ?? ""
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
                visible: (fenster.leitung?.aktuell ?? "") !== "" && !fenster.leitung.laeuft && Ki.bereit && eingabe.text === ""
                symbol: "refresh"
                Accessible.name: Sprache.t("Nochmal", "Retry")
                onGedrueckt: fenster.leitung.wiederhole()
            }
        }
        Flow {
            width: parent.width
            spacing: 6
            visible: !fenster.zeigtWahl
            Repeater {
                model: Ki.schnell
                Knopf {
                    required property var modelData
                    implicitHeight: 30
                    radius: 15
                    symbol: modelData.symbol
                    symbolGroesse: 15
                    text: Sprache.t(modelData.de, modelData.en)
                    Accessible.name: Sprache.t(modelData.frageDe, modelData.frageEn)
                    onGedrueckt: {
                        fenster.einrichten = false;
                        verlauf.folgt = true;
                        Ki.auskunft(modelData.id, false);
                    }
                }
            }
        }
        Rectangle {
            width: parent.width
            height: Math.min(150, Math.max(46, eingabe.contentHeight + 26))
            radius: Math.min(23, Optik.rundung)
            color: Optik.erhoben
            border.width: eingabe.activeFocus ? 2 : 1
            border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
            Flickable {
                id: rolle
                x: 16
                y: 13
                width: parent.width - 68
                height: parent.height - 26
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
                    Accessible.name: Sprache.t("Frage", "Question")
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
                            fenster.sende();
                        } else if (e.key === Qt.Key_Escape && (fenster.leitung?.laeuft || fenster.einrichten)) {
                            e.accepted = true;
                            if (fenster.einrichten)
                                fenster.einrichten = false;
                            else
                                fenster.leitung.stopp();
                        } else if (e.key === Qt.Key_Tab) {
                            e.accepted = true;
                            nextItemInFocusChain(true).forceActiveFocus();
                        }
                    }
                    Schrift {
                        visible: eingabe.text === ""
                        text: Sprache.t("Frag etwas …", "Ask something …")
                        groesse: Optik.gross + 1
                        leise: true
                    }
                }
            }
            Knopf {
                readonly property bool laeuft: fenster.leitung?.laeuft ?? false
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    margins: 6
                }
                width: 34
                symbol: laeuft ? "stop" : "arrow_upward"
                aktiv: !laeuft
                farbe: laeuft ? Optik.warnung : "transparent"
                enabled: laeuft || eingabe.text.trim() !== ""
                Accessible.name: laeuft ? Sprache.t("Stoppen", "Stop") : Sprache.t("Senden", "Send")
                onGedrueckt: laeuft ? fenster.leitung.stopp() : fenster.sende()
            }
        }
    }
    Rueckfrage {
        id: nachfrage
    }
}
