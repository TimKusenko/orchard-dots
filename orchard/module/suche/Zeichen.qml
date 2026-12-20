import QtQuick
import qs.dienste
import qs.bausteine

// Das Bild vor einem Treffer: Programmsymbol, Vorschaubild oder Symbol auf runder Scheibe.
Item {
    id: wurzel

    property var e: ({})
    property int groesse: 34
    readonly property bool scheibe: !!e.symbol
    readonly property bool hell: e.leuchtet === true
    width: groesse
    height: groesse

    Image {
        anchors.fill: parent
        visible: !wurzel.scheibe && !wurzel.e.foto
        source: visible ? wurzel.e.bild ?? "" : ""
        sourceSize: Qt.size(width * 2, height * 2)
        asynchronous: true
    }
    Loader {
        anchors.fill: parent
        active: wurzel.e.foto === true
        sourceComponent: Rundbild {
            source: wurzel.e.bild ?? ""
            rund: Math.round(wurzel.groesse * 0.24)
            mass: 96
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: wurzel.scheibe
        radius: wurzel.e.farbe ? Math.round(width * 0.3) : width / 2
        color: wurzel.e.farbe ?? (wurzel.e.dringend ? Optik.warnung : wurzel.hell ? Optik.akzent : Optik.dunkel ? Optik.beruehrt : Qt.rgba(0, 0, 0, 0.07))
        Symbol {
            anchors.centerIn: parent
            name: wurzel.e.symbol ?? ""
            groesse: Math.round(wurzel.groesse * 0.56)
            voll: !!wurzel.e.farbe || wurzel.hell
            color: wurzel.e.farbe ? "#ffffff" : wurzel.e.dringend ? "#101114" : wurzel.hell ? Optik.aufAkzent : Optik.text
        }
    }
}
