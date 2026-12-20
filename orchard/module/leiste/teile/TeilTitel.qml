import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Name des Programms im Vordergrund. Kürzt als Erster, wenn es eng wird.
Baustein {
    id: wurzel

    readonly property var fenster: ToplevelManager.activeToplevel?.activated ? ToplevelManager.activeToplevel : null
    readonly property var eintrag: fenster ? Programme.eintrag(fenster.appId) : null
    readonly property string titel: fenster ? eintrag?.name || fenster.title || "" : ""
    readonly property real bild: symbolGroesse + 1

    klickbar: false
    mitGrund: false
    name: titel
    da: titel !== ""
    wunsch: Math.ceil(Math.min(Teile.wert("titelLaenge"), bild + 7 + mass.breite + 12 + 2 * luft))
    mindest: 0

    Image {
        id: symbolBild
        x: 5 + wurzel.luft
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.bild
        height: width
        sourceSize: Qt.size(width * 2, width * 2)
        source: wurzel.fenster ? Programme.symbol(wurzel.eintrag, wurzel.fenster.appId) : ""
        asynchronous: true
        mipmap: true
    }
    Mass {
        id: mass
        von: schrift
    }
    Schrift {
        id: schrift
        anchors {
            left: symbolBild.right
            leftMargin: 7
            right: parent.right
            rightMargin: wurzel.luft
            verticalCenter: parent.verticalCenter
        }
        text: wurzel.titel
        color: wurzel.leiste.text
        font.weight: Font.DemiBold
    }
}
