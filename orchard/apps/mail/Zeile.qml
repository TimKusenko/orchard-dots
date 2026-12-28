import QtQuick
import qs.dienste
import qs.bausteine
import "Zeit.js" as Zeit

// Eine Zeile der Liste: wahlweise Gruppenkopf (Heute, Gestern …), Absenderbild, Punkt für ungelesen, Absender, Zeit,
// Betreff, Vorschau, kleine Zeichen. Beim Überfahren erscheinen Schnellaktionen – nur in dieser einen Zeile (Loader).
Item {
    id: wurzel

    property var z_: ({})
    property var mail
    property int zeilen: 2
    property bool kontoFarbe: false
    property string gruppe: "" // leer: kein Kopf über dieser Zeile
    property bool bild: true
    property bool schnell: true
    readonly property bool an: mail.gewaehlt(z_)
    readonly property bool offen: mail.aktuell !== null && mail.schluessel(mail.aktuell) === mail.schluessel(z_)
    readonly property bool gesendet: z_.rolle === "gesendet" || z_.rolle === "entwuerfe"
    readonly property real kopfHoehe: gruppe !== "" ? 34 : 0
    readonly property real textX: bild ? 64 : 32

    height: kopfHoehe + 14 + 20 + 19 + (vorschau.visible ? vorschau.height + 2 : 0) + 10
    Accessible.role: Accessible.ListItem
    Accessible.name: (z_.gelesen ? "" : Sprache.t("Ungelesen, ", "Unread, ")) + z_.von + ", " + z_.betreff

    Schrift {
        visible: wurzel.gruppe !== ""
        x: 22
        y: 12
        width: parent.width - 44
        height: 18
        text: wurzel.gruppe
        stufe: "abschnitt"
    }

    Item {
        id: koerper
        y: wurzel.kopfHoehe
        width: parent.width
        height: parent.height - y

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            radius: 10
            color: wurzel.an || wurzel.offen ? (wurzel.mail.activeFocus || wurzel.an ? Optik.akzent : Qt.alpha(Optik.akzent, 0.2)) : maus.containsMouse ? Optik.beruehrt : "transparent"
        }
        Rectangle {
            // Ungelesen: Punkt in Akzentfarbe
            x: wurzel.bild ? 12 : 16
            y: wurzel.bild ? 30 : 20
            width: wurzel.bild ? 7 : 9
            height: width
            radius: width / 2
            visible: !wurzel.z_.gelesen
            color: wurzel.hell ? Optik.aufAkzent : Optik.akzent
        }
        Rectangle {
            // Aus welchem Konto (nur, wenn mehrere zusammen gezeigt werden und kein Bild da ist)
            visible: wurzel.kontoFarbe && !wurzel.bild
            x: 12
            y: 36
            width: 3
            height: parent.height - 50
            radius: 1.5
            color: wurzel.z_.farbe ?? "transparent"
            opacity: 0.85
        }
        Kreis {
            id: kreis
            visible: wurzel.bild
            x: 22
            y: 14
            width: 34
            name: wurzel.gesendet ? (wurzel.z_.an || "") : (wurzel.z_.von || "")
            adresse: wurzel.gesendet ? "" : (wurzel.z_.adresse || "")
            Rectangle {
                // Konto als kleiner Punkt am Bild
                visible: wurzel.kontoFarbe
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: -2
                width: 12
                height: 12
                radius: 6
                color: wurzel.z_.farbe ?? "transparent"
                border.width: 2
                border.color: Optik.grund
            }
        }
        Schrift {
            id: von
            x: wurzel.textX
            y: 12
            width: zeit.x - x - 8 - (zahl.visible ? zahl.width + 6 : 0) - zeichen.width
            text: wurzel.gesendet ? Sprache.t("An: ", "To: ") + (wurzel.z_.an || "") : wurzel.z_.von
            color: wurzel.farbe
            font.weight: wurzel.z_.gelesen ? Font.DemiBold : Font.Bold
            groesse: Optik.gross + 1
        }
        Rectangle {
            id: zahl
            visible: wurzel.z_.anzahl > 1
            anchors.left: von.left
            anchors.leftMargin: Math.min(von.implicitWidth, von.width) + 6
            anchors.verticalCenter: von.verticalCenter
            width: zahlText.implicitWidth + 10
            height: 17
            radius: 8.5
            color: wurzel.hell ? Qt.alpha(Optik.aufAkzent, 0.22) : Optik.beruehrt
            Text {
                id: zahlText
                anchors.centerIn: parent
                text: wurzel.z_.anzahl ?? ""
                color: wurzel.leiseFarbe
                font.family: Optik.schrift
                font.pixelSize: Optik.klein - 1
                font.weight: Font.DemiBold
            }
        }
        Row {
            id: zeichen
            anchors.right: zeit.left
            anchors.rightMargin: 4
            anchors.verticalCenter: von.verticalCenter
            spacing: 2
            visible: !aktionen.active
            Symbol {
                visible: wurzel.z_.beantwortet === true
                name: "reply"
                groesse: 14
                color: wurzel.leiseFarbe
            }
            Symbol {
                visible: wurzel.z_.anhang === true
                name: "attach_file"
                groesse: 14
                color: wurzel.leiseFarbe
            }
            Symbol {
                visible: wurzel.z_.markiert === true
                name: "flag"
                voll: true
                groesse: 14
                color: wurzel.hell ? Optik.aufAkzent : Optik.vorsicht
            }
        }
        Schrift {
            id: zeit
            anchors.right: parent.right
            anchors.rightMargin: 22
            anchors.verticalCenter: von.verticalCenter
            visible: !aktionen.active
            text: Zeit.kurz(wurzel.z_.datum ?? 0, Sprache.deutsch)
            color: wurzel.leiseFarbe
            stufe: "klein"
        }
        Schrift {
            id: betreff
            x: wurzel.textX
            anchors.top: von.bottom
            anchors.topMargin: 2
            width: parent.width - x - 22
            text: wurzel.z_.betreff || Sprache.t("(Kein Betreff)", "(No subject)")
            color: wurzel.farbe
            font.weight: wurzel.z_.gelesen ? Font.Normal : Font.DemiBold
        }
        Text {
            id: vorschau
            x: wurzel.textX
            anchors.top: betreff.bottom
            anchors.topMargin: 2
            width: parent.width - x - 22
            visible: wurzel.zeilen > 0 && text !== ""
            text: wurzel.z_.vorschau ?? ""
            color: wurzel.leiseFarbe
            font.family: Optik.schrift
            font.pixelSize: Optik.gross - 0.5
            wrapMode: Text.Wrap
            maximumLineCount: wurzel.zeilen
            elide: Text.ElideRight
            lineHeight: 1.08
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => {
                wurzel.mail.forceActiveFocus();
                if (e.button === Qt.RightButton) {
                    const p = mapToItem(null, e.x, e.y);
                    wurzel.mail.zeigeMenue(wurzel.z_, p.x, p.y);
                } else
                    wurzel.mail.waehle(wurzel.z_, e.modifiers);
            }
            // Schnellaktionen als Kind der Maus-Fläche: die Zeile bleibt „überfahren“, solange die Maus auf ihnen ist.
            Loader {
                id: aktionen
                active: wurzel.schnell && maus.containsMouse && wurzel.mail.auswahl.length <= 1
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 6
                sourceComponent: Rectangle {
                    width: reihe.width + 8
                    height: 30
                    radius: 15
                    color: Optik.grund
                    border.width: 1
                    border.color: Optik.linie
                    Row {
                        id: reihe
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: [
                                { s: wurzel.z_.gelesen ? "mark_email_unread" : "mark_email_read", de: wurzel.z_.gelesen ? "Als ungelesen markieren" : "Als gelesen markieren", en: wurzel.z_.gelesen ? "Mark as unread" : "Mark as read", tat: "gelesen" },
                                { s: "flag", de: wurzel.z_.markiert ? "Markierung entfernen" : "Markieren", en: wurzel.z_.markiert ? "Unflag" : "Flag", tat: "markiert" },
                                { s: "archive", de: "Archivieren", en: "Archive", tat: "archiv" },
                                { s: "delete", de: "Löschen", en: "Delete", tat: "papierkorb" }
                            ].filter(a => !(a.tat === "archiv" && wurzel.z_.rolle === "archiv"))
                            Rectangle {
                                id: ak
                                required property var modelData
                                width: 26
                                height: 24
                                radius: 12
                                color: am.containsMouse ? Optik.beruehrt : "transparent"
                                Accessible.role: Accessible.Button
                                Accessible.name: Sprache.t(modelData.de, modelData.en)
                                Symbol {
                                    anchors.centerIn: parent
                                    name: ak.modelData.s
                                    groesse: 16
                                    voll: ak.modelData.tat === "markiert" && wurzel.z_.markiert === true
                                    color: ak.modelData.tat === "papierkorb" && am.containsMouse ? Optik.warnung : ak.modelData.tat === "markiert" && wurzel.z_.markiert === true ? Optik.vorsicht : Optik.text
                                }
                                MouseArea {
                                    id: am
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        const z = [wurzel.z_];
                                        const t = ak.modelData.tat;
                                        if (t === "gelesen" || t === "markiert")
                                            wurzel.mail.markiere(z, t, !wurzel.z_[t]);
                                        else
                                            wurzel.mail.verschiebe(z, t);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    readonly property bool hell: (wurzel.an || wurzel.offen) && (wurzel.mail.activeFocus || wurzel.an)
    readonly property color farbe: hell ? Optik.aufAkzent : Optik.text
    readonly property color leiseFarbe: hell ? Qt.alpha(Optik.aufAkzent, 0.78) : Optik.leise
}
