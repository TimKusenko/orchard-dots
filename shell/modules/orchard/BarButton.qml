// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Knopf in der Menüleiste: Inhalt waagrecht, ganze Höhe klickbar.
import QtQuick
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    id: root

    default property alias content: row.data
    property bool active

    signal clicked

    implicitWidth: row.implicitWidth + Tokens.padding.small * 2
    implicitHeight: 24
    radius: Tokens.rounding.small
    color: Qt.alpha(Colours.palette.m3onSurface, active ? 0.14 : 0)

    StateLayer {
        onClicked: root.clicked()
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small
    }
}
