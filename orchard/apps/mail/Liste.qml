import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Zeit.js" as Zeit

// Mittlere Spalte: Kopf mit Titel, Abrufen, Schreiben und Suche; darunter die Mails (oder Entwürfe).
Item {
    id: wurzel

    property var mail
    property real knopfRand: 0
    readonly property int zeilen: Math.max(0, Math.min(3, Einstellungen.wert("mail.vorschau", 2)))
    readonly property bool mehrereKonten: mail.konten.length > 1

    function suchen() {
        such.feld.forceActiveFocus();
        such.feld.selectAll();
    }
    function leereSuche() {
        such.text = "";
    }
    function zeigeZeile(i) {
        ansicht.positionViewAtIndex(i, ListView.Contain);
    }

    Item {
        id: kopf
        width: parent.width
        height: 98
        Schrift {
            id: titel
            x: 18 + wurzel.knopfRand
            y: 14
            width: parent.width - x - knoepfe.width - 16
            text: wurzel.mail.titel
            groesse: Optik.gross + 6
            font.weight: Font.Bold
        }
        Schrift {
            x: titel.x
            anchors.top: titel.bottom
            width: titel.width
            leise: true
            groesse: Optik.klein
            text: {
                const m = wurzel.mail;
                if (m.gleichtAb)
                    return Sprache.t("Wird abgerufen …", "Checking for mail …");
                if (m.zeigtEntwuerfe)
                    return m.entwuerfe.length === 1 ? Sprache.t("1 Entwurf", "1 draft") : Sprache.t(m.entwuerfe.length + " Entwürfe", m.entwuerfe.length + " drafts");
                const u = m.liste.filter(x => !x.gelesen).length;
                const fehler = Object.keys(m.status).map(k => m.status[k].fehler).filter(f => f !== "");
                if (fehler.length > 0)
                    return fehler[0];
                return u > 0 ? Sprache.t(u + " ungelesen", u + " unread") : (m.liste.length > 0 ? Sprache.t(m.liste.length + " E-Mails", m.liste.length + " emails") : "");
            }
        }
        Row {
            id: knoepfe
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 14
            spacing: 4
            Knopf {
                visible: wurzel.mail.fenster !== null && wurzel.mail.fenster.schmal === true
                flach: true
                symbol: "side_navigation"
                aktiv: wurzel.mail.leisteOffen
                Accessible.name: Sprache.t("Postfächer", "Mailboxes")
                onGedrueckt: wurzel.mail.leisteOffen = !wurzel.mail.leisteOffen
            }
            Knopf {
                flach: true
                symbol: "filter_list"
                aktiv: wurzel.mail.nurUngelesen
                Accessible.name: Sprache.t("Nur ungelesene", "Unread only")
                onGedrueckt: {
                    wurzel.mail.nurUngelesen = !wurzel.mail.nurUngelesen;
                    wurzel.mail.ladeListe();
                }
            }
            Knopf {
                id: abrufKnopf
                flach: true
                symbol: "sync"
                Accessible.name: Sprache.t("Abrufen", "Get mail")
                onGedrueckt: wurzel.mail.abrufen()
                RotationAnimator on rotation {
                    running: wurzel.mail.gleichtAb && Bewegung.an
                    from: 0
                    to: 360
                    duration: 1100
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        abrufKnopf.rotation = 0
                }
            }
            Knopf {
                flach: true
                symbol: "edit_square"
                Accessible.name: Sprache.t("Neue E-Mail", "New email")
                onGedrueckt: wurzel.mail.verfasse()
            }
        }
        Suchfeld {
            id: such
            x: 14
            y: 56
            width: parent.width - 28
            height: 32
            hinweis: Sprache.t("Alle Postfächer durchsuchen", "Search all mailboxes")
            onTextChanged: warte.restart()
            feld.Keys.onEscapePressed: text = ""
            feld.Keys.onDownPressed: {
                wurzel.mail.naechste(1);
                wurzel.mail.forceActiveFocus();
            }
            Timer {
                id: warte
                interval: 260
                onTriggered: {
                    wurzel.mail.suche = such.text.trim();
                    wurzel.mail.ladeListe();
                    server.restart();
                }
            }
            // Ältere Mails auf dem Server erst, wenn man kurz aufgehört hat zu tippen.
            Timer {
                id: server
                interval: 900
                onTriggered: wurzel.mail.sucheServer()
            }
        }
    }

    ListView {
        id: ansicht
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        visible: !wurzel.mail.zeigtEntwuerfe
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.mail.liste
        reuseItems: true
        cacheBuffer: 400
        delegate: Zeile {
            required property var modelData
            width: ansicht.width
            z_: modelData
            mail: wurzel.mail
            zeilen: wurzel.zeilen
            kontoFarbe: wurzel.mehrereKonten && wurzel.mail.ansicht.konto === ""
        }
        footer: Item {
            width: ansicht.width
            height: wurzel.mail.mehr && wurzel.mail.suche === "" ? 56 : 12
            Knopf {
                anchors.centerIn: parent
                visible: wurzel.mail.mehr && wurzel.mail.suche === ""
                text: wurzel.mail.laedt ? Sprache.t("Wird geladen …", "Loading …") : Sprache.t("Ältere E-Mails laden", "Load older emails")
                symbol: "expand_more"
                enabled: !wurzel.mail.laedt
                onGedrueckt: wurzel.mail.aeltere()
            }
        }
    }
    // Entwürfe liegen auf diesem Rechner; ein Klick öffnet sie zum Weiterschreiben.
    ListView {
        id: entwuerfe
        anchors.fill: ansicht
        visible: wurzel.mail.zeigtEntwuerfe
        clip: true
        model: visible ? wurzel.mail.entwuerfe : []
        delegate: Item {
            id: ez
            required property var modelData
            width: entwuerfe.width
            height: 70
            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                radius: 10
                color: em.containsMouse ? Optik.beruehrt : "transparent"
            }
            Schrift {
                x: 24
                y: 12
                width: parent.width - 110
                text: ez.modelData.betreff || Sprache.t("(Kein Betreff)", "(No subject)")
                font.weight: Font.DemiBold
            }
            Schrift {
                anchors.right: parent.right
                anchors.rightMargin: 22
                y: 12
                text: Zeit.kurz(ez.modelData.datum, Sprache.deutsch)
                leise: true
                groesse: Optik.klein
            }
            Schrift {
                x: 24
                y: 36
                width: parent.width - 48
                leise: true
                text: (ez.modelData.an ? Sprache.t("An: ", "To: ") + ez.modelData.an + " · " : "") + ez.modelData.text.replace(/\s+/g, " ").trim()
            }
            MouseArea {
                id: em
                anchors.fill: parent
                hoverEnabled: true
                onClicked: wurzel.mail.verfasse(ez.modelData)
            }
        }
    }

    Leer {
        anchors.centerIn: ansicht
        visible: wurzel.mail.geladen && !wurzel.mail.laedt && (wurzel.mail.zeigtEntwuerfe ? wurzel.mail.entwuerfe.length === 0 : wurzel.mail.liste.length === 0) && wurzel.mail.konten.length > 0
        symbol: wurzel.mail.suche !== "" ? "search_off" : wurzel.mail.zeigtEntwuerfe ? "draft" : "inbox"
        titel: wurzel.mail.suche !== "" ? Sprache.t("Nichts gefunden", "No results") : wurzel.mail.zeigtEntwuerfe ? Sprache.t("Keine Entwürfe", "No drafts") : wurzel.mail.nurUngelesen ? Sprache.t("Alles gelesen", "All read") : Sprache.t("Keine E-Mails", "No emails")
        text: wurzel.mail.suche !== "" ? Sprache.t("Auch auf dem Server wird gesucht – Treffer erscheinen hier.", "The server is searched too – results appear here.") : ""
    }
}
