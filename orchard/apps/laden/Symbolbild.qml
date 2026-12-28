import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Programmsymbol aus dem Symbol-Thema; fehlt es, ein ruhiges Kästchen mit Paketzeichen.
Item {
    id: wurzel

    property var e: null
    property int mass: 48

    width: mass
    height: mass
    Image {
        id: bild
        anchors.fill: parent
        sourceSize: Qt.size(wurzel.mass * 2, wurzel.mass * 2)
        // Erst das Symbol-Thema, sonst das mitgelieferte Symbol aus den AppStream-Daten (auch vor dem Installieren)
        // Zuletzt das Flathub-Symbol aus dem Netz (nur sichtbare Karten laden es, Qt merkt es sich)
        source: !wurzel.e || wurzel.e.programm === false ? "" : Quickshell.iconPath(wurzel.e.icon || wurzel.e.id || wurzel.e.paket, true) || Quickshell.iconPath(wurzel.e.paket, true) || (/^\/[^\0]+\.(png|svg)$/.test(wurzel.e.bilddatei ?? "") ? "file://" + wurzel.e.bilddatei : "") || (/^https:\/\/[^\s]+$/.test(wurzel.e.bildurl ?? "") ? wurzel.e.bildurl : "")
        visible: status === Image.Ready
        asynchronous: true
        cache: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity {
            enabled: Bewegung.an
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    Rectangle {
        visible: !bild.visible
        anchors.fill: parent
        radius: wurzel.mass * 0.27
        color: Qt.alpha(Optik.akzent, 0.16)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.e && wurzel.e.quelle === "flatpak" ? "deployed_code" : "package_2"
            groesse: wurzel.mass * 0.5
            color: Optik.akzent
        }
    }
}
