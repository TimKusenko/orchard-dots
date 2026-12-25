import QtQuick
import qs.dienste
import qs.bausteine

// Gliederung: alle Überschriften der Notiz, eingerückt nach Ebene. Die Überschrift, in deren
// Abschnitt der Cursor steht, ist hervorgehoben; ein Klick springt hin.
Rectangle {
    id: wurzel

    property var punkte: [] // [{ ebene, text, pos }]
    property int cursor: 0
    property bool schwebt: false
    signal gehe(int pos)
    readonly property int jetzt: {
        let j = -1;
        for (let i = 0; i < punkte.length; i++)
            if (punkte[i].pos <= cursor)
                j = i;
        return j;
    }
    readonly property int kleinste: punkte.reduce((m, p) => Math.min(m, p.ebene), 6)

    implicitHeight: kopf.height + liste.contentHeight + 16
    radius: Optik.kartenRundung
    color: schwebt ? (Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt) : "transparent"
    border.width: schwebt ? 1 : 0
    border.color: Optik.linie

    Schrift {
        id: kopf
        x: 12
        y: 8
        height: 26
        verticalAlignment: Text.AlignVCenter
        text: Sprache.t("Gliederung", "Outline")
        leise: true
        groesse: Optik.klein
        font.weight: Font.DemiBold
    }
    ListView {
        id: liste
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: 6
            topMargin: 2
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.punkte
        currentIndex: wurzel.jetzt
        highlightFollowsCurrentItem: true
        footer: Schrift {
            visible: wurzel.punkte.length === 0
            height: visible ? 30 : 0
            x: 6
            width: liste.width - 12
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: Sprache.t("Noch keine Überschriften. Mit „/“ oder Strg+1 anlegen.", "No headings yet. Add one with “/” or Ctrl+1.")
            leise: true
            groesse: Optik.klein
        }
        delegate: Rectangle {
            id: zeile
            required property var modelData
            required property int index
            width: liste.width
            height: 30
            radius: 8
            color: index === wurzel.jetzt ? Qt.alpha(Optik.akzent, 0.16) : maus.containsMouse ? Optik.beruehrt : "transparent"
            Schrift {
                x: 8 + 14 * (zeile.modelData.ebene - wurzel.kleinste)
                width: parent.width - x - 8
                anchors.verticalCenter: parent.verticalCenter
                text: zeile.modelData.text || "…"
                color: zeile.index === wurzel.jetzt ? Optik.akzent : Optik.text
                font.weight: zeile.modelData.ebene === wurzel.kleinste ? Font.DemiBold : Font.Normal
                groesse: zeile.modelData.ebene === wurzel.kleinste ? Optik.gross : Optik.klein + 1
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.gehe(zeile.modelData.pos)
            }
        }
    }
}
