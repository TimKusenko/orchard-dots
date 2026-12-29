import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Zeit.js" as Zeit

// Mittlere Spalte: Kopf mit Titel, Abrufen, Schreiben, Suche und Filterleiste; darunter die Mails (oder Entwürfe),
// wahlweise nach Tagen gruppiert (Heute, Gestern, Diese Woche …).
Item {
    id: wurzel

    property var mail
    property real knopfRand: 0
    readonly property int zeilen: Math.max(0, Math.min(3, Einstellungen.wert("mail.vorschau", 2)))
    readonly property bool mehrereKonten: mail.konten.length > 1
    readonly property bool gruppen: Einstellungen.wert("mail.gruppen", true) === true
    readonly property bool bilder: Einstellungen.wert("mail.listenBild", true) === true
    readonly property bool schnell: Einstellungen.wert("mail.schnellAktionen", true) === true
    readonly property bool filterLeiste: Einstellungen.wert("mail.filterLeiste", true) === true
    readonly property int ungelesen: {
        let n = 0;
        for (const x of mail.liste)
            if (!x.gelesen)
                n += 1;
        return n;
    }

    // Kopf über einer Zeile nur, wenn ihre Gruppe eine andere ist als die der Zeile davor.
    function gruppeVon(i) {
        if (!gruppen || i < 0 || i >= mail.liste.length)
            return "";
        const g = Zeit.gruppe(mail.liste[i].datum ?? 0, Sprache.deutsch);
        return i === 0 || Zeit.gruppe(mail.liste[i - 1].datum ?? 0, Sprache.deutsch) !== g ? g : "";
    }

    function suchen() {
        such.feld.forceActiveFocus();
        such.feld.selectAll();
    }
    function sucheNach(t) {
        such.text = t;
        warte.stop();
        wurzel.mail.suche = t;
        wurzel.mail.ladeListe();
        server.restart();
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
        height: wurzel.filterLeiste && !wurzel.mail.zeigtEntwuerfe ? 134 : 98
        Schrift {
            id: titel
            x: 18 + wurzel.knopfRand
            y: 14
            width: parent.width - x - knoepfe.width - 16
            text: wurzel.mail.titel
            stufe: "titel"
        }
        Schrift {
            x: titel.x
            anchors.top: titel.bottom
            width: titel.width
            stufe: "klein"
            text: {
                const m = wurzel.mail;
                if (m.gleichtAb)
                    return Sprache.t("Wird abgerufen …", "Checking for mail …");
                if (m.zeigtEntwuerfe)
                    return m.entwuerfe.length === 1 ? Sprache.t("1 Entwurf", "1 draft") : Sprache.t(m.entwuerfe.length + " Entwürfe", m.entwuerfe.length + " drafts");
                const u = wurzel.ungelesen;
                const fehler = Object.keys(m.status).map(k => m.status[k].fehler).filter(f => f !== "");
                if (fehler.length > 0)
                    return fehler[0];
                if (u > 0)
                    return Sprache.t(u + " ungelesen", u + " unread");
                // Sonst: wann zuletzt nachgesehen wurde
                let zeit = 0;
                for (const k in m.status)
                    zeit = Math.max(zeit, m.status[k].zeit ?? 0);
                if (zeit > 0)
                    return Sprache.t("Abgerufen um ", "Updated at ") + Zeit.kurz(zeit, Sprache.deutsch, new Date(zeit * 1000));
                return m.liste.length > 0 ? Sprache.t(m.liste.length + " E-Mails", m.liste.length + " emails") : "";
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
                visible: !wurzel.filterLeiste
                flach: true
                symbol: "filter_list"
                aktiv: wurzel.mail.nurUngelesen
                Accessible.name: Sprache.t("Nur ungelesene", "Unread only")
                onGedrueckt: wurzel.mail.filtere(wurzel.mail.nurUngelesen ? "alle" : "ungelesen")
            }
            Knopf {
                visible: wurzel.ungelesen > 0 && !wurzel.mail.zeigtEntwuerfe
                flach: true
                symbol: "done_all"
                Accessible.name: Sprache.t("Alle als gelesen markieren", "Mark all as read")
                onGedrueckt: wurzel.mail.alleGelesen()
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
        // Filter: Alle, Ungelesen, Markiert, mit Anhang
        Row {
            x: 14
            y: 98
            spacing: 6
            visible: wurzel.filterLeiste && !wurzel.mail.zeigtEntwuerfe
            Repeater {
                model: [["alle", "Alle", "All", ""], ["ungelesen", "Ungelesen", "Unread", "mark_email_unread"], ["markiert", "Markiert", "Flagged", "flag"], ["anhang", "Anhang", "Attachments", "attach_file"]]
                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool an: wurzel.mail.filter === modelData[0]
                    width: chipReihe.width + 20
                    height: 26
                    radius: 13
                    color: an ? Optik.akzent : cm.containsMouse ? Optik.beruehrt : Optik.erhoben
                    border.width: an ? 0 : 1
                    border.color: Optik.linie
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: an
                    Accessible.name: chipText.text
                    Behavior on color {
                        ColorAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                    Row {
                        id: chipReihe
                        anchors.centerIn: parent
                        spacing: 4
                        Symbol {
                            visible: chip.modelData[3] !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            name: chip.modelData[3]
                            groesse: 14
                            color: chip.an ? Optik.aufAkzent : Optik.leise
                        }
                        Schrift {
                            id: chipText
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(chip.modelData[1], chip.modelData[2])
                            stufe: "klein"
                            leise: false
                            color: chip.an ? Optik.aufAkzent : Optik.text
                            font.weight: Font.DemiBold
                        }
                    }
                    MouseArea {
                        id: cm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.mail.filtere(chip.an && chip.modelData[0] !== "alle" ? "alle" : chip.modelData[0])
                    }
                }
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
            required property int index
            width: ansicht.width
            z_: modelData
            mail: wurzel.mail
            zeilen: wurzel.zeilen
            gruppe: wurzel.gruppeVon(index)
            bild: wurzel.bilder
            schnell: wurzel.schnell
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
                stufe: "abschnitt"
                leise: false
                groesse: Optik.gross
            }
            Schrift {
                anchors.right: parent.right
                anchors.rightMargin: 22
                y: 12
                text: Zeit.kurz(ez.modelData.datum, Sprache.deutsch)
                stufe: "klein"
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
        titel: wurzel.mail.suche !== "" ? Sprache.t("Nichts gefunden", "No results") : wurzel.mail.zeigtEntwuerfe ? Sprache.t("Keine Entwürfe", "No drafts") : wurzel.mail.filter === "ungelesen" ? Sprache.t("Alles gelesen", "All read") : wurzel.mail.filter === "markiert" ? Sprache.t("Nichts markiert", "Nothing flagged") : wurzel.mail.filter === "anhang" ? Sprache.t("Keine Anhänge", "No attachments") : Sprache.t("Keine E-Mails", "No emails")
        text: wurzel.mail.suche !== "" ? Sprache.t("Auch auf dem Server wird gesucht – Treffer erscheinen hier.", "The server is searched too – results appear here.") : wurzel.mail.filter !== "alle" ? Sprache.t("Der Filter blendet die übrigen Mails aus.", "The filter hides the other emails.") : ""
        knopf: wurzel.mail.filter !== "alle" && wurzel.mail.suche === "" ? Sprache.t("Alle zeigen", "Show all") : ""
        onGedrueckt: wurzel.mail.filtere("alle")
    }
}
