import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Bezeichnung links, Wert rechts. Ohne Wert unsichtbar.
RowLayout {
    property string links: ""
    property string wert: ""
    property bool stark: false
    visible: wert !== ""
    Layout.fillWidth: true
    spacing: 12
    Schrift {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        text: parent.links
        leise: !parent.stark
        font.weight: parent.stark ? Font.DemiBold : Font.Normal
        wrapMode: Text.Wrap
    }
    Schrift {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        text: parent.wert
        font.weight: parent.stark ? Font.DemiBold : Font.Normal
        horizontalAlignment: Text.AlignRight
        wrapMode: Text.Wrap
    }
}
