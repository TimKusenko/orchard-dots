import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Zeit.js" as Zeit

// Rechte Spalte: Werkzeugleiste, Kopf der Mail, frühere Mails der Unterhaltung, Inhalt, Anhänge.
// HTML-Mails stehen auf einem hellen Blatt (so sind sie gestaltet); Text-Mails in den Farben der Oberfläche.
// Fremde Bilder kommen nur nach einem Klick – der Helfer liefert vorher keine Verweise dorthin.
Item {
    id: wurzel

    property var mail
    property bool schmal: false
    property real knopfRand: 0 // Platz für die Fensterknöpfe, wenn links nichts anderes steht
    readonly property var n: mail.nachricht
    readonly property bool html: n !== null && n.art === "html"
    readonly property string link: inhalt.hoveredLink

    // Werkzeugleiste
    Row {
        id: leiste
        x: 12 + wurzel.knopfRand
        y: 12
        spacing: 2
        visible: wurzel.mail.aktuell !== null
        Knopf {
            visible: wurzel.schmal
            flach: true
            symbol: "arrow_back"
            Accessible.name: Sprache.t("Zurück", "Back")
            onGedrueckt: wurzel.mail.aktuell = null
        }
        Knopf {
            flach: true
            symbol: "archive"
            Accessible.name: Sprache.t("Archivieren", "Archive")
            onGedrueckt: wurzel.mail.verschiebe(wurzel.mail.gewaehlteZeilen(), "archiv")
        }
        Knopf {
            flach: true
            symbol: "delete"
            Accessible.name: Sprache.t("Löschen", "Delete")
            onGedrueckt: wurzel.mail.verschiebe(wurzel.mail.gewaehlteZeilen(), "papierkorb")
        }
        Knopf {
            flach: true
            symbol: "report"
            Accessible.name: Sprache.t("Werbung", "Junk")
            onGedrueckt: wurzel.mail.verschiebe(wurzel.mail.gewaehlteZeilen(), "spam")
        }
        Item {
            width: 10
            height: 1
        }
        Knopf {
            flach: true
            symbol: "reply"
            Accessible.name: Sprache.t("Antworten", "Reply")
            onGedrueckt: wurzel.mail.antworte("antwort")
        }
        Knopf {
            flach: true
            symbol: "reply_all"
            Accessible.name: Sprache.t("Allen antworten", "Reply all")
            onGedrueckt: wurzel.mail.antworte("alle")
        }
        Knopf {
            flach: true
            symbol: "forward"
            Accessible.name: Sprache.t("Weiterleiten", "Forward")
            onGedrueckt: wurzel.mail.antworte("weiter")
        }
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 12
        spacing: 2
        visible: wurzel.n !== null
        Knopf {
            flach: true
            symbol: wurzel.n && wurzel.n.gelesen ? "mark_email_unread" : "mark_email_read"
            Accessible.name: Sprache.t("Gelesen umschalten", "Toggle read")
            onGedrueckt: wurzel.mail.markiere([wurzel.n], "gelesen", !wurzel.n.gelesen)
        }
        Knopf {
            flach: true
            symbol: "flag"
            aktiv: wurzel.n !== null && wurzel.n.markiert
            Accessible.name: Sprache.t("Markieren", "Flag")
            onGedrueckt: wurzel.mail.markiere([wurzel.n], "markiert", !wurzel.n.markiert)
        }
    }

    Flickable {
        id: rolle
        anchors {
            top: parent.top
            topMargin: 58
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        visible: wurzel.n !== null
        clip: true
        contentWidth: width
        contentHeight: spalte.height + 40
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            x: 28
            width: rolle.width - 56
            spacing: 14

            // Frühere Mails der Unterhaltung, zum Aufschlagen
            Column {
                width: parent.width
                spacing: 4
                visible: wurzel.mail.faden.length > 1
                Repeater {
                    model: wurzel.mail.faden.length > 1 ? wurzel.mail.faden : []
                    Rectangle {
                        id: fz
                        required property var modelData
                        readonly property bool diese: wurzel.n !== null && fz.modelData.k === wurzel.n.k && fz.modelData.o === wurzel.n.o && fz.modelData.u === wurzel.n.u
                        width: spalte.width
                        height: 40
                        radius: 10
                        color: diese ? Qt.alpha(Optik.akzent, 0.16) : fm.containsMouse ? Optik.beruehrt : Optik.erhoben
                        Kreis {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            name: fz.modelData.von
                            adresse: fz.modelData.adresse
                        }
                        Schrift {
                            x: 42
                            anchors.verticalCenter: parent.verticalCenter
                            width: 150
                            text: fz.modelData.rolle === "gesendet" ? Sprache.t("Ich", "Me") : fz.modelData.von
                            font.weight: fz.modelData.gelesen ? Font.DemiBold : Font.Bold
                        }
                        Schrift {
                            x: 200
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - 100
                            text: fz.modelData.vorschau
                            leise: true
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: Zeit.kurz(fz.modelData.datum, Sprache.deutsch)
                            leise: true
                            groesse: Optik.klein
                        }
                        MouseArea {
                            id: fm
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: wurzel.mail.lieseAusFaden(fz.modelData)
                        }
                    }
                }
            }

            // Betreff und Kopf
            Text {
                width: parent.width
                text: wurzel.n ? (wurzel.n.betreff || Sprache.t("(Kein Betreff)", "(No subject)")) : ""
                color: Optik.text
                font.family: Optik.schriftKopf
                font.pixelSize: Optik.gross + 9
                font.weight: Font.Bold
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
            Item {
                width: parent.width
                height: Math.max(46, kopfText.implicitHeight)
                Kreis {
                    id: bild
                    width: 42
                    name: wurzel.n && wurzel.n.von.length > 0 ? wurzel.n.von[0].name : ""
                    adresse: wurzel.n && wurzel.n.von.length > 0 ? wurzel.n.von[0].adresse : ""
                }
                Column {
                    id: kopfText
                    x: 56
                    width: parent.width - x - datum.width - 10
                    spacing: 2
                    TextEdit {
                        width: parent.width
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.RichText
                        wrapMode: TextEdit.Wrap
                        color: Optik.text
                        font.family: Optik.schrift
                        font.pixelSize: Optik.gross + 1
                        text: {
                            const v = wurzel.n && wurzel.n.von.length > 0 ? wurzel.n.von[0] : null;
                            if (!v)
                                return "";
                            const e = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;");
                            return "<b>" + e(v.name || v.adresse) + "</b>" + (v.name ? " <span style='color:#8a8f98'>&lt;" + e(v.adresse) + "&gt;</span>" : "");
                        }
                    }
                    Schrift {
                        width: parent.width
                        leise: true
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        maximumLineCount: 3
                        text: {
                            if (!wurzel.n)
                                return "";
                            const f = l => l.map(x => x.name || x.adresse).join(", ");
                            return Sprache.t("An: ", "To: ") + f(wurzel.n.an) + (wurzel.n.cc.length > 0 ? "   " + Sprache.t("Kopie: ", "Cc: ") + f(wurzel.n.cc) : "");
                        }
                    }
                }
                Column {
                    id: datum
                    anchors.right: parent.right
                    spacing: 4
                    Schrift {
                        anchors.right: parent.right
                        text: wurzel.n ? Zeit.lang(wurzel.n.datum, Sprache.deutsch) : ""
                        leise: true
                        groesse: Optik.klein
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 5
                        visible: wurzel.mail.konten.length > 1
                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: wurzel.n ? wurzel.n.farbe : "transparent"
                        }
                        Schrift {
                            text: wurzel.n ? wurzel.n.konto : ""
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                }
            }

            // Fremde Bilder: erst auf Wunsch
            Rectangle {
                width: parent.width
                height: 44
                radius: 12
                visible: wurzel.n !== null && wurzel.n.fremdeBilder > 0
                color: Qt.alpha(Optik.akzent, 0.12)
                Symbol {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    name: "hide_image"
                    color: Optik.akzent
                }
                Schrift {
                    x: 42
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - bilderKnopf.width - 24
                    text: Sprache.t("Bilder aus dem Netz sind blockiert – so erfährt der Absender nicht, dass du die Mail liest.", "Images from the web are blocked – so the sender can’t tell you opened this email.")
                    groesse: Optik.klein + 1
                }
                Knopf {
                    id: bilderKnopf
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: 30
                    text: Sprache.t("Bilder laden", "Load images")
                    onGedrueckt: wurzel.mail.lies(wurzel.n, true)
                }
            }

            // Inhalt
            Rectangle {
                width: parent.width
                height: inhalt.implicitHeight + (wurzel.html ? 40 : 0)
                radius: wurzel.html ? Optik.kartenRundung : 0
                color: wurzel.html ? "#ffffff" : "transparent"
                border.width: wurzel.html && !Optik.dunkel ? 1 : 0
                border.color: Optik.linie
                TextEdit {
                    id: inhalt
                    x: wurzel.html ? 20 : 0
                    y: wurzel.html ? 20 : 0
                    width: parent.width - 2 * x
                    readOnly: true
                    selectByMouse: true
                    persistentSelection: true
                    textFormat: TextEdit.RichText
                    wrapMode: TextEdit.Wrap
                    text: wurzel.n ? wurzel.n.html : ""
                    color: wurzel.html ? "#1c1d21" : Optik.text
                    selectionColor: Optik.akzent
                    selectedTextColor: Optik.aufAkzent
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross + 1
                    onLinkActivated: l => {
                        if (/^mailto:/i.test(l))
                            wurzel.mail.verfasse({ an: decodeURIComponent(l.slice(7).split("?")[0]) });
                        else if (/^https?:/i.test(l))
                            Qt.openUrlExternally(l);
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        cursorShape: inhalt.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
                    }
                }
            }

            // Anhänge
            Flow {
                width: parent.width
                spacing: 8
                visible: wurzel.n !== null && wurzel.n.anhaenge.length > 0
                Repeater {
                    model: wurzel.n ? wurzel.n.anhaenge : []
                    Rectangle {
                        id: ak
                        required property var modelData
                        width: Math.min(spalte.width, 260)
                        height: 54
                        radius: 12
                        color: am.containsMouse ? Optik.beruehrt : Optik.erhoben
                        border.width: 1
                        border.color: Optik.linie
                        Symbol {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            groesse: 26
                            name: ak.modelData.typ.startsWith("image/") ? "image" : ak.modelData.typ === "application/pdf" ? "picture_as_pdf" : ak.modelData.typ.startsWith("audio/") ? "music_note" : ak.modelData.typ.startsWith("video/") ? "movie" : "description"
                            color: Optik.akzent
                        }
                        Schrift {
                            x: 48
                            y: 9
                            width: parent.width - x - 44
                            text: ak.modelData.name
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            x: 48
                            y: 29
                            text: Zeit.groesse(ak.modelData.groesse, Sprache.deutsch)
                            leise: true
                            groesse: Optik.klein
                        }
                        MouseArea {
                            id: am
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: wurzel.mail.anhang(ak.modelData, true)
                        }
                        Knopf {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            flach: true
                            implicitHeight: 30
                            symbol: "download"
                            Accessible.name: Sprache.t("Sichern", "Save")
                            onGedrueckt: wurzel.mail.anhang(ak.modelData, false)
                        }
                    }
                }
            }
            Knopf {
                visible: wurzel.n !== null && wurzel.n.abmelden !== ""
                flach: true
                symbol: "unsubscribe"
                text: Sprache.t("Vom Verteiler abmelden", "Unsubscribe")
                onGedrueckt: {
                    const a = wurzel.n.abmelden;
                    if (/^mailto:/i.test(a))
                        wurzel.mail.verfasse({ konto: wurzel.n.k, an: decodeURIComponent(a.slice(7).split("?")[0]), betreff: "unsubscribe" });
                    else
                        Qt.openUrlExternally(a);
                }
            }
        }
    }

    // Wohin ein Verweis führt, bevor man klickt
    Rectangle {
        visible: wurzel.link !== ""
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 10
        width: Math.min(parent.width - 20, linkText.implicitWidth + 20)
        height: 26
        radius: 8
        color: Optik.dunkel ? "#2a2c33" : "#1d1e22"
        Text {
            id: linkText
            anchors.verticalCenter: parent.verticalCenter
            x: 10
            width: parent.width - 20
            text: wurzel.link
            elide: Text.ElideMiddle
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
        }
    }

    Leer {
        anchors.centerIn: parent
        visible: wurzel.n === null && !wurzel.mail.liestNachricht && wurzel.mail.konten.length > 0
        symbol: wurzel.mail.nachrichtFehler !== "" ? "error" : "mail"
        warnt: wurzel.mail.nachrichtFehler !== ""
        titel: wurzel.mail.nachrichtFehler !== "" ? Sprache.t("Mail lässt sich nicht öffnen", "Can’t open this email") : wurzel.mail.auswahl.length > 1 ? Sprache.t(wurzel.mail.auswahl.length + " E-Mails ausgewählt", wurzel.mail.auswahl.length + " emails selected") : Sprache.t("Keine E-Mail ausgewählt", "No email selected")
        text: wurzel.mail.nachrichtFehler
    }
    Schrift {
        anchors.centerIn: parent
        visible: wurzel.n === null && wurzel.mail.liestNachricht
        text: Sprache.t("Wird geladen …", "Loading …")
        leise: true
    }
}
