import QtQuick
import qs.dienste
import qs.bausteine

// Eine Einstellung: Titel und leise Erklärung links, Bedienelement rechts.
Item {
    id: wurzel

    property string titel: ""
    property string text: ""
    default property alias rechts: halter.data

    height: Math.max(56, links.height + 20, halter.childrenRect.height + 16)
    Column {
        id: links
        anchors.left: parent.left
        anchors.right: halter.left
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Schrift {
            width: parent.width
            text: wurzel.titel
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: wurzel.text
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
    Item {
        id: halter
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
