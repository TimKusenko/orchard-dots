import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste

// Scrollbarer Inhalt mit Rand.
Flickable {
    id: wurzel
    default property alias inhalt: spalte.data

    clip: true
    contentHeight: spalte.implicitHeight + 24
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
        else if (y + fokus.height > contentY + height)
            contentY = Math.max(0, Math.min(contentHeight - height, y + fokus.height - height + 30));
    }

    ColumnLayout {
        id: spalte
        width: wurzel.width - 14
        spacing: 12
    }
}
