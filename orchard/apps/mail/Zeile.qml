import QtQuick
import qs.dienste
import qs.bausteine
import "Zeit.js" as Zeit

// Eine Zeile der Liste: Punkt für ungelesen, Absender, Zeit, Betreff, Vorschau, kleine Zeichen.
Item {
    id: wurzel

    property var z_: ({})
    property var mail
    property int zeilen: 2
    property bool kontoFarbe: false
    readonly property bool an: mail.gewaehlt(z_)
    readonly property bool offen: mail.aktuell !== null && mail.schluessel(mail.aktuell) === mail.schluessel(z_)
    readonly property bool gesendet: z_.rolle === "gesendet" || z_.rolle === "entwuerfe"

    height: 14 + 20 + 19 + (vorschau.visible ? vorschau.height + 2 : 0) + 10
    Accessible.role: Accessible.ListItem
    Accessible.name: (z_.gelesen ? "" : Sprache.t("Ungelesen, ", "Unread, ")) + z_.von + ", " + z_.betreff

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        radius: 10
        color: wurzel.an || wurzel.offen ? (wurzel.mail.activeFocus || wurzel.an ? Optik.akzent : Qt.alpha(Optik.akzent, 0.2)) : maus.containsMouse ? Optik.beruehrt : "transparent"
    }
    readonly property bool hell: (wurzel.an || wurzel.offen) && (wurzel.mail.activeFocus || wurzel.an)
    readonly property color farbe: hell ? Optik.aufAkzent : Optik.text
    readonly property color leiseFarbe: hell ? Qt.alpha(Optik.aufAkzent, 0.78) : Optik.leise

    Rectangle {
        // Ungelesen: Punkt in Akzentfarbe
        x: 16
        y: 20
        width: 9
        height: 9
        radius: 4.5
        visible: !wurzel.z_.gelesen
        color: wurzel.hell ? Optik.aufAkzent : Optik.akzent
    }
    Rectangle {
        // Aus welchem Konto (nur, wenn mehrere zusammen gezeigt werden)
        visible: wurzel.kontoFarbe
        x: 12
        y: 36
        width: 3
        height: parent.height - 50
        radius: 1.5
        color: wurzel.z_.farbe
        opacity: 0.85
    }
    Schrift {
        id: von
        x: 32
        y: 12
        width: zeit.x - x - 8 - (zahl.visible ? zahl.width + 6 : 0)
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
            color: wurzel.hell ? Optik.aufAkzent : "#f08c2e"
        }
    }
    Schrift {
        id: zeit
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: von.verticalCenter
        text: Zeit.kurz(wurzel.z_.datum ?? 0, Sprache.deutsch)
        color: wurzel.leiseFarbe
        groesse: Optik.klein
    }
    Schrift {
        id: betreff
        x: 32
        anchors.top: von.bottom
        anchors.topMargin: 2
        width: parent.width - x - 22
        text: wurzel.z_.betreff || Sprache.t("(Kein Betreff)", "(No subject)")
        color: wurzel.farbe
        font.weight: wurzel.z_.gelesen ? Font.Normal : Font.DemiBold
    }
    Text {
        id: vorschau
        x: 32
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
    }
}
