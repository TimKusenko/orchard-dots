import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Seite mit Überschrift und scrollbarem Inhalt.
Item {
    id: wurzel

    property alias titel: kopf.titel
    property alias zurueck: kopf.zurueck
    property alias aktionen: kopf.aktionen
    default property alias inhalt: spalte.data
    signal zurueckGewaehlt

    function nachOben() {
        sicht.contentY = 0;
    }
    anchors.fill: parent

    Kopf {
        id: kopf
        x: 24
        y: 0
        width: parent.width - 48
        onZurueckGewaehlt: wurzel.zurueckGewaehlt()
    }
    Flickable {
        id: sicht
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: kopf.height > 0 ? 14 : 2
        }
        clip: true
        contentHeight: spalte.implicitHeight + 28
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        // Mit der Tabulatortaste angesprungene Felder ins Bild holen.
        readonly property Item fokus: Window.activeFocusItem
        onFokusChanged: {
            let k = fokus;
            while (k && k !== spalte)
                k = k.parent;
            if (!k)
                return;
            const y = fokus.mapToItem(spalte, 0, 0).y;
            if (y < contentY)
                contentY = Math.max(0, y - 30);
            else if (y + Math.min(fokus.height, 60) > contentY + height)
                contentY = Math.max(0, Math.min(contentHeight - height, y + Math.min(fokus.height, height - 60) - height + 30));
        }
        ColumnLayout {
            id: spalte
            x: 24
            width: sicht.width - 48
            spacing: 12
        }
    }
}
