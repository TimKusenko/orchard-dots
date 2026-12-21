import QtQuick
import Quickshell
import qs.dienste

// Vier kleine Klangbalken, z. B. neben dem Titel in der Leiste. Rechnet nur, solange Musik läuft und man sie sieht.
Row {
    id: wurzel

    property color farbe: Optik.akzent
    readonly property bool schaut: visible && (QsWindow.window?.visible ?? true) && Spektrum.spielt
    spacing: 2
    implicitHeight: 14

    // Selbst merken, ob gemeldet: beim Zerstören ist das Fenster oft schon unsichtbar.
    property bool _gemeldet: false
    function _melde() {
        if (schaut === _gemeldet)
            return;
        _gemeldet = schaut;
        Spektrum.zuschauer += _gemeldet ? 1 : -1;
    }
    onSchautChanged: _melde()
    Component.onCompleted: _melde()
    Component.onDestruction: if (_gemeldet)
        Spektrum.zuschauer--

    Repeater {
        model: 4
        Rectangle {
            required property int index
            // Je ein Viertel der Bänder gemittelt
            readonly property real v: {
                const w = Spektrum.werte;
                let s = 0;
                for (let i = index * 8; i < index * 8 + 8; i++)
                    s += w[i];
                return s / 8;
            }
            anchors.bottom: parent.bottom
            width: 3
            height: Math.max(3, wurzel.height * Math.min(1, 0.2 + v * 1.4))
            radius: 1.5
            color: wurzel.farbe
        }
    }
}
