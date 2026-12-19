pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: wurzel

    readonly property var alle: Mpris.players.values
    readonly property var spieler: alle.find(s => s.isPlaying) ?? _letzter ?? alle[0] ?? null
    property var _letzter: null
    readonly property bool da: spieler !== null && (spieler.trackTitle || "") !== ""

    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPlaybackStateChanged() {
                if (modelData.isPlaying)
                    wurzel._letzter = modelData;
            }
            Component.onDestruction: if (wurzel._letzter === modelData)
                wurzel._letzter = null
        }
    }
}
