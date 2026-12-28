import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.assistent

// Überall-Eingabe: ein Tastenkürzel, ein schwebendes Feld mit dem leuchtenden Orchard-Zeichen.
// Tippen oder sprechen, Enter – der Assistent antwortet und handelt gleich hier. Harmloses
// (Lautstärke, Musik, Timer …) läuft sofort und lässt sich zurücknehmen, alles andere fragt hier vorher.
// Eigene Leitung, nur geladen solange die Fläche gebraucht wird; jedes Öffnen beginnt ein neues Gespräch.
Klappe {
    id: fenster

    readonly property int feldHoehe: 64
    readonly property bool hatAntwort: verlauf.count > 0
    readonly property bool fragt: leitung.frage !== null

    name: "eingabe"
    lage: "oben" // das Feld bleibt stehen, die Antwort wächst nach unten
    obenFrei: Math.max(Flaechen.obenBelegt + 12, Math.round(height * 0.24))
    breite: Math.min(680, Math.max(480, width - 80))
    hoehe: fragt ? Math.max(520, inhalt.implicitHeight) : inhalt.implicitHeight
    haelt: feld.text !== "" || leitung.laeuft || fragt
    beschaeftigt: leitung.laeuft || fragt
    onGeoeffnet: {
        if (!leitung.laeuft && !fragt) {
            leitung.neu();
            leitung.agent = Einstellungen.wert("eingabe.handeln", true);
            feld.text = Flaechen.seite; // „flaeche eingabe <text>": gleich mit Text
        }
        feld.forceActiveFocus();
    }

    Leitung {
        id: leitung
        onNichtGesendet: t => feld.text = t
    }
    Zuhoeren {
        id: ohr
        onFertig: t => {
            feld.text = t;
            if (ohr.sofort)
                fenster.sende();
        }
    }

    function sende() {
        const t = feld.text.trim();
        if (t === "" || leitung.laeuft)
            return;
        if (!leitung.bereit) {
            // Noch nicht eingerichtet: dorthin, wo das geht – mit der Frage im Gepäck.
            Flaechen.schliesse();
            Quickshell.execDetached(["orchard-app", "assistent", t]);
            return;
        }
        leitung.agent = Einstellungen.wert("eingabe.handeln", true);
        if (leitung.sende(t))
            feld.text = "";
    }
    function inApp() {
        Flaechen.schliesse();
        Quickshell.execDetached(["orchard-app", "assistent", leitung.aktuell !== "" ? "gespraech:" + leitung.aktuell : feld.text]);
    }

    Column {
        id: inhalt
        width: parent.width
        // ── Feld ──
        Item {
            width: parent.width
            height: fenster.feldHoehe
            Leuchtzeichen {
                id: zeichen
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                groesse: 34
                aktiv: leitung.laeuft
                hoert: ohr.aktiv
            }
            TextInput {
                id: feld
                anchors {
                    left: zeichen.right
                    leftMargin: 16
                    right: knoepfe.left
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                color: Optik.text
                selectionColor: Qt.alpha(Optik.akzent, 0.4)
                selectedTextColor: Optik.text
                font.family: Optik.schrift
                font.pixelSize: Optik.gross + 6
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
                    text: ohr.aktiv ? (ohr.text !== "" ? ohr.text : Sprache.t("Ich höre zu …", "Listening …")) : fenster.fragt ? Sprache.t("Wartet auf deine Entscheidung", "Waiting for your decision") : leitung.laeuft ? (leitung.tut !== "" ? Werkzeuge.name(leitung.tut) + " …" : Sprache.t("Denkt nach …", "Thinking …")) : Sprache.t("Frag oder sag, was passieren soll", "Ask or say what should happen")
                    groesse: Optik.gross + 6
                    leise: true
                }
            }
            Row {
                id: knoepfe
                anchors {
                    right: parent.right
                    rightMargin: 14
                    verticalCenter: parent.verticalCenter
                }
                spacing: 6
                Knopf {
                    visible: ohr.bereit && !leitung.laeuft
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
        // ── Antwort und Aktionen: nur das Gespräch dieses Öffnens ──
        Rectangle {
            width: parent.width - 28
            x: 14
            height: 1
            color: Optik.linie
            visible: fenster.hatAntwort || leitung.fehler !== "" || ohr.meldung !== ""
        }
        Schrift {
            x: 18
            width: parent.width - 36
            visible: leitung.fehler !== "" || ohr.meldung !== ""
            topPadding: 10
            bottomPadding: 10
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Optik.warnung
            text: leitung.fehler !== "" ? leitung.fehler : ohr.meldung
        }
        ListView {
            id: verlauf
            x: 14
            width: parent.width - 28
            height: count > 0 ? Math.min(contentHeight + 16, 420) : 0
            topMargin: 8
            bottomMargin: 8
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
                visible: rolle !== "nutzer" // die Frage steht ja gerade noch im Kopf
                height: visible ? implicitHeight : 0
                onZuruecknehmen: w => leitung.zuruecknehmen(w)
                onWaehle: t => leitung.sende(t)
            }
        }
        Item {
            width: parent.width
            height: fenster.hatAntwort ? 40 : 0
            visible: fenster.hatAntwort
            Schrift {
                x: 18
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: leitung.agent ? Sprache.t("Darf handeln · Riskantes fragt vorher", "May act · risky things ask first") : Sprache.t("Nur reden", "Talk only")
                groesse: Optik.klein
                leise: true
            }
            Knopf {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                flach: true
                symbol: "open_in_new"
                text: Sprache.t("In der App weiter", "Continue in app")
                onGedrueckt: fenster.inApp()
            }
        }
    }
    // Rückfrage vor Riskantem, genau wie in der App.
    Freigabe {
        leitung: leitung
        rundung: Optik.rundung
    }
}
