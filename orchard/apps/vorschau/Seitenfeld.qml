import QtQuick
import qs.dienste
import qs.bausteine

// Seitenzahl in der Werkzeugleiste: „3 / 12“. Hineinklicken (oder Strg+G), Zahl tippen, Eingabe springt hin.
Rectangle {
    id: wurzel

    property int seite: 0 // 0-basiert
    property int anzahl: 0
    readonly property alias feld: eingabe
    signal springe(int i)
    signal fertig

    implicitWidth: reihe.implicitWidth + 20
    implicitHeight: 30
    radius: height / 2
    color: eingabe.activeFocus ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.95)) : maus.containsMouse ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)) : (Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.05))
    border.width: 1
    border.color: eingabe.activeFocus ? Optik.akzent : Optik.kartenLinie
    Accessible.role: Accessible.EditableText
    Accessible.name: Sprache.t("Seite %1 von %2", "Page %1 of %2").arg(seite + 1).arg(anzahl)

    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
        onClicked: {
            eingabe.forceActiveFocus();
            eingabe.selectAll();
        }
    }
    Row {
        id: reihe
        anchors.centerIn: parent
        spacing: 4
        TextInput {
            id: eingabe
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(14, mass.advanceWidth + 2)
            horizontalAlignment: TextInput.AlignRight
            color: Optik.text
            selectionColor: Optik.akzent
            selectedTextColor: Optik.aufAkzent
            font.family: Optik.schrift
            font.pixelSize: Optik.klein + 1
            font.features: ({ tnum: 1 })
            validator: RegularExpressionValidator {
                regularExpression: /[0-9]{0,5}/
            }
            selectByMouse: true
            text: String(wurzel.seite + 1)
            onActiveFocusChanged: if (!activeFocus)
                text = Qt.binding(() => String(wurzel.seite + 1))
            onAccepted: {
                const n = parseInt(text, 10);
                if (n >= 1)
                    wurzel.springe(Math.min(n, wurzel.anzahl) - 1); // zu groß: letzte Seite
                wurzel.fertig();
            }
            Keys.onEscapePressed: wurzel.fertig()
            TextMetrics {
                id: mass
                font: eingabe.font
                text: String(Math.max(wurzel.anzahl, 10))
            }
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            stufe: "klein"
            font.features: ({ tnum: 1 })
            text: "/ " + wurzel.anzahl
        }
    }
}
