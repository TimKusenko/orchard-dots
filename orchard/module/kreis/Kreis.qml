import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.assistent

// Assistent im Kreis (Super + C): rechts unten ein kleiner leuchtender Kreis mit Eingabe.
// Das Gespräch wächst daraus nach oben. Er redet weiter, wo man aufgehört hat (letztes Gespräch der
// letzten zwei Stunden), und darf handeln – Riskantes fragt vorher, genau wie in der App.
// Nur geladen, solange er offen ist; kein Zeitgeber, kein Dauerprozess.
Klappe {
    id: fenster

    readonly property int feldHoehe: 60
    readonly property bool hatAntwort: verlauf.count > 0
    readonly property bool fragt: leitung.frage !== null
    readonly property string stimme: Einstellungen.wert("assistent.stimme", "aus")
    property bool weiterSuchen: false // wartet auf die Gesprächsliste, um das letzte wieder zu öffnen

    name: "kreis"
    lage: "untenrechts"
    abstand: 18
    breite: hatAntwort || fragt ? 460 : 380
    hoehe: fragt ? Math.max(480, inhalt.implicitHeight) : inhalt.implicitHeight
    haelt: feld.text !== "" || leitung.laeuft || fragt
    beschaeftigt: leitung.laeuft || fragt
    onGeoeffnet: {
        if (!leitung.laeuft && !fragt) {
            leitung.agent = true;
            feld.text = Flaechen.seite;
            if (Einstellungen.wert("kreis.weiter", true) && leitung.aktuell === "") {
                weiterSuchen = true;
                leitung.ladeGespraeche();
            }
        }
        feld.forceActiveFocus();
    }

    Leitung {
        id: leitung
        onNichtGesendet: t => feld.text = t
        onGespraecheChanged: {
            if (!fenster.weiterSuchen)
                return;
            fenster.weiterSuchen = false;
            const g = gespraeche.find(x => !x.vertraulich);
            if (g && (g.geaendert ?? 0) * 1000 > Date.now() - 2 * 3600 * 1000)
                oeffne(g.id);
        }
    }
    Zuhoeren {
        id: ohr
        onFertig: t => {
            feld.text = t;
            if (ohr.sofort)
                fenster.sende();
        }
    }
    Ruf {
        id: sprecher
    }

    function sende() {
        const t = feld.text.trim();
        if (t === "" || leitung.laeuft)
            return;
        if (!leitung.bereit) {
            Flaechen.schliesse();
            Quickshell.execDetached(["orchard-app", "assistent", t]);
            return;
        }
        leitung.agent = true;
        if (leitung.sende(t))
            feld.text = "";
    }
    function vorlesen() {
        for (let i = leitung.zeilen.count - 1; i >= 0; i--) {
            const z = leitung.zeilen.get(i);
            if (z.rolle === "assistent" && z.text !== "") {
                sprecher.rufe(["orchard-ki", "sprich"], z.text);
                return;
            }
        }
    }

    Column {
        id: inhalt
        width: parent.width
        // ── Gespräch: wächst über dem Kreis nach oben ──
        ListView {
            id: verlauf
            x: 12
            width: parent.width - 24
            height: count > 0 ? Math.min(contentHeight + 16, 460) : 0
            topMargin: 10
            bottomMargin: 6
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: leitung.zeilen
            onContentHeightChanged: Qt.callLater(positionViewAtEnd)
            delegate: Nachricht {
                required property int index
                width: ListView.view.width
                ende: index === verlauf.count - 1
                ruhig: leitung.laeuft
                onZuruecknehmen: w => leitung.zuruecknehmen(w)
                onWaehle: t => leitung.sende(t)
            }
        }
        Schrift {
            x: 16
            width: parent.width - 32
            visible: leitung.fehler !== "" || ohr.meldung !== ""
            topPadding: 8
            bottomPadding: 8
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Optik.warnung
            text: leitung.fehler !== "" ? leitung.fehler : ohr.meldung
        }
        Rectangle {
            x: 12
            width: parent.width - 24
            height: 1
            color: Optik.linie
            visible: fenster.hatAntwort
        }
        // ── Der Kreis mit Eingabe ──
        Item {
            width: parent.width
            height: fenster.feldHoehe
            Leuchtzeichen {
                id: zeichen
                x: 13
                anchors.verticalCenter: parent.verticalCenter
                groesse: 34
                aktiv: leitung.laeuft
                hoert: ohr.aktiv
            }
            TextInput {
                id: feld
                anchors {
                    left: zeichen.right
                    leftMargin: 12
                    right: knoepfe.left
                    rightMargin: 8
                    verticalCenter: parent.verticalCenter
                }
                color: Optik.text
                selectionColor: Qt.alpha(Optik.akzent, 0.4)
                selectedTextColor: Optik.text
                font.family: Optik.schrift
                font.pixelSize: Optik.gross + 2
                clip: true
                readOnly: leitung.laeuft
                onAccepted: fenster.sende()
                Keys.onEscapePressed: {
                    if (leitung.laeuft)
                        leitung.stopp();
                    else
                        Flaechen.schliesse();
                }
                Schrift {
                    anchors.fill: parent
                    visible: feld.text === "" && !feld.preeditText
                    verticalAlignment: Text.AlignVCenter
                    text: ohr.aktiv ? (ohr.text !== "" ? ohr.text : Sprache.t("Ich höre zu …", "Listening …")) : fenster.fragt ? Sprache.t("Wartet auf deine Entscheidung", "Waiting for your decision") : leitung.laeuft ? (leitung.tut !== "" ? Werkzeuge.name(leitung.tut) + " …" : Sprache.t("Denkt nach …", "Thinking …")) : leitung.aktuell !== "" ? Sprache.t("Weiterreden …", "Keep talking …") : Sprache.t("Was kann ich tun?", "What can I do?")
                    groesse: Optik.gross + 2
                    leise: true
                }
            }
            Row {
                id: knoepfe
                anchors {
                    right: parent.right
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                spacing: 4
                Knopf {
                    visible: fenster.hatAntwort && !leitung.laeuft && fenster.stimme !== "aus" && feld.text === ""
                    flach: true
                    symbol: sprecher.laeuft ? "graphic_eq" : "volume_up"
                    Accessible.name: Sprache.t("Vorlesen", "Read aloud")
                    onGedrueckt: fenster.vorlesen()
                }
                Knopf {
                    visible: leitung.aktuell !== "" && !leitung.laeuft && feld.text === ""
                    flach: true
                    symbol: "add"
                    Accessible.name: Sprache.t("Neues Gespräch", "New conversation")
                    onGedrueckt: leitung.neu()
                }
                Knopf {
                    visible: ohr.bereit && !leitung.laeuft && feld.text.trim() === ""
                    flach: true
                    symbol: ohr.aktiv ? "stop" : "mic"
                    aktiv: ohr.aktiv
                    Accessible.name: Sprache.t("Sprechen", "Speak")
                    onGedrueckt: ohr.starte(false)
                }
                Knopf {
                    visible: leitung.laeuft
                    flach: true
                    symbol: "stop"
                    Accessible.name: Sprache.t("Anhalten", "Stop")
                    onGedrueckt: leitung.stopp()
                }
                Knopf {
                    visible: !leitung.laeuft && feld.text.trim() !== ""
                    aktiv: true
                    symbol: "arrow_upward"
                    Accessible.name: Sprache.t("Senden", "Send")
                    onGedrueckt: fenster.sende()
                }
            }
        }
    }
    Freigabe {
        leitung: leitung
        rundung: Optik.rundung
    }
}
