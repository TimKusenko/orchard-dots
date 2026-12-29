import QtQuick
import qs.dienste
import qs.bausteine

// Album als großes Cover mit Namen darunter. Klick öffnet, der runde Knopf spielt sofort.
Item {
    id: wurzel

    property var album: null
    property bool rund: false // Künstler
    signal oeffnen
    signal menue(real x, real y)

    implicitWidth: 160
    implicitHeight: width + 46
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: (album?.name ?? "") + ", " + (album?.kuenstler ?? "")
    Keys.onReturnPressed: oeffnen()
    Keys.onSpacePressed: oeffnen()

    Cover {
        id: bild
        width: parent.width
        height: width
        cover: wurzel.album?.cover ?? ""
        rund: wurzel.rund
        symbol: wurzel.rund ? "person" : "album"
        mass: wurzel.width > 220 ? 600 : 300
        scale: maus.containsMouse ? 1.02 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
    }
    Knopf {
        visible: !wurzel.rund && (maus.containsMouse || beruehrt)
        anchors.right: bild.right
        anchors.bottom: bild.bottom
        anchors.margins: 8
        width: 38
        height: 38
        radius: 19
        aktiv: true
        symbol: "play_arrow"
        symbolGroesse: 22
        Accessible.name: Sprache.t("Abspielen", "Play")
        onGedrueckt: Bibliothek.spiele({ art: "album", id: wurzel.album.id })
    }
    Schrift {
        id: name
        anchors.top: bild.bottom
        anchors.topMargin: 8
        width: parent.width
        horizontalAlignment: wurzel.rund ? Text.AlignHCenter : Text.AlignLeft
        text: wurzel.album?.name ?? ""
        font.weight: Font.DemiBold
    }
    Schrift {
        anchors.top: name.bottom
        anchors.topMargin: 2
        width: parent.width
        horizontalAlignment: wurzel.rund ? Text.AlignHCenter : Text.AlignLeft
        stufe: "klein"
        text: wurzel.rund ? (wurzel.album?.alben ? (wurzel.album.alben === 1 ? Sprache.t("1 Album", "1 album") : wurzel.album.alben + Sprache.t(" Alben", " albums")) : "") : (wurzel.album?.kuenstler ?? "") + (wurzel.album?.jahr ? " · " + wurzel.album.jahr : "")
    }
    MouseArea {
        id: maus
        anchors.fill: bild
        z: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton)
                wurzel.menue(e.x, e.y);
            else
                wurzel.oeffnen();
        }
    }
}
