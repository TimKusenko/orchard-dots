import QtQuick
import QtMultimedia
import Quickshell
import qs.dienste
import qs.bausteine

// Bild im Bild: kleines schwebendes Fenster, das über allen Arbeitsflächen bleibt
// (Hyprland-Regel für den Titel „Bild im Bild“/„Picture in picture“: schwebend und angeheftet).
// Beim Überfahren: Abspielen/Pause, zurück ins große Fenster, schließen.
FloatingWindow {
    id: fenster

    property var spieler: null // Spieler.qml
    readonly property alias ausgabe: bild
    signal zurueck

    title: Sprache.t("Bild im Bild", "Picture in picture")
    implicitWidth: 400
    implicitHeight: 225
    minimumSize: Qt.size(240, 135)
    color: "#000000"

    VideoOutput {
        id: bild
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectFit
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onDoubleClicked: fenster.zurueck()
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.35)
        opacity: maus.containsMouse || knoepfe.ueber ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Row {
            id: knoepfe
            property bool ueber: false
            anchors.centerIn: parent
            spacing: 18
            Repeater {
                model: [
                    { s: "open_in_full", de: "Zurück ins Fenster", en: "Back to window", t: "zurueck" },
                    { s: "replay_10", de: "10 s zurück", en: "Back 10 s", t: "zurueck10" },
                    { s: "", de: "Abspielen/Pause", en: "Play/pause", t: "spiel" },
                    { s: "forward_10", de: "10 s vor", en: "Forward 10 s", t: "vor10" },
                    { s: "close", de: "Schließen", en: "Close", t: "zu" }
                ]
                Rectangle {
                    id: k
                    required property var modelData
                    width: modelData.t === "spiel" ? 52 : 38
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: km.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12)
                    Accessible.role: Accessible.Button
                    Accessible.name: Sprache.t(modelData.de, modelData.en)
                    Symbol {
                        anchors.centerIn: parent
                        name: k.modelData.t === "spiel" ? (fenster.spieler?.spielt ? "pause" : "play_arrow") : k.modelData.s
                        voll: true
                        groesse: k.modelData.t === "spiel" ? 32 : 22
                        color: "#ffffff"
                    }
                    MouseArea {
                        id: km
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: knoepfe.ueber = containsMouse
                        onClicked: {
                            const s = fenster.spieler;
                            if (!s)
                                return;
                            if (k.modelData.t === "zurueck")
                                fenster.zurueck();
                            else if (k.modelData.t === "spiel")
                                s.umschalten();
                            else if (k.modelData.t === "zurueck10")
                                s.spring(-10000);
                            else if (k.modelData.t === "vor10")
                                s.spring(10000);
                            else {
                                s.player.pause();
                                fenster.zurueck();
                            }
                        }
                    }
                }
            }
        }
    }
    // Fortschritt als feiner Strich am unteren Rand
    Rectangle {
        anchors.bottom: parent.bottom
        height: 3
        width: parent.width * (fenster.spieler && fenster.spieler.player.duration > 0 ? fenster.spieler.player.position / fenster.spieler.player.duration : 0)
        color: Optik.akzent
    }
}
