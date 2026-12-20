import QtQuick
import qs.dienste
import qs.bausteine

// Eine Vorlage als kleines Bild: so liegt die Leiste auf dem Schirm. Ein Klick übernimmt sie.
Karte {
    id: bild

    property var vorlage
    readonly property var w: vorlage.werte
    readonly property bool aktiv: Object.keys(w).every(k => JSON.stringify(Teile.wert(k)) === JSON.stringify(w[k]))
    readonly property bool voll: w.form === "voll"

    height: 98
    beruehrt: maus.containsMouse
    border.width: aktiv || activeFocus ? 2 : 1
    border.color: aktiv || activeFocus ? Optik.akzent : Optik.kartenLinie
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: Sprache.t(vorlage.de, vorlage.en)
    Keys.onSpacePressed: Teile.nimmVorlage(vorlage)
    Keys.onReturnPressed: Teile.nimmVorlage(vorlage)

    Rectangle {
        id: schirm
        x: 8
        y: 8
        width: parent.width - 16
        height: 58
        radius: Math.max(4, bild.radius - 6)
        clip: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.tint(Optik.grund, Qt.alpha(Optik.akzent, 0.3))
            }
            GradientStop {
                position: 1
                color: Qt.tint(Optik.grund, Qt.alpha(Optik.akzent, 0.7))
            }
        }
        Rectangle {
            visible: bild.voll
            anchors.left: parent.left
            anchors.right: parent.right
            height: 13
            topLeftRadius: schirm.radius
            topRightRadius: schirm.radius
            color: Optik.grund
            opacity: 0.75
        }
        Repeater {
            model: Teile.seiten
            Rectangle {
                id: insel
                required property var modelData
                required property int index
                readonly property var drin: Teile.gueltig(bild.w[modelData[0]])
                readonly property bool einzeln: bild.w.form === "pillen"
                x: index === 0 ? 5 : index === 1 ? (parent.width - width) / 2 : parent.width - width - 5
                y: bild.voll ? 0 : 5
                width: punkte.width + (einzeln ? 0 : 8)
                height: 13
                radius: 6.5
                color: bild.voll || einzeln ? "transparent" : Qt.alpha(Optik.grund, 0.8)
                Row {
                    id: punkte
                    anchors.centerIn: parent
                    spacing: insel.einzeln ? 3 : 2
                    Repeater {
                        model: insel.drin.slice(0, insel.einzeln ? 3 : 5)
                        Rectangle {
                            required property string modelData
                            readonly property bool lang: ["arbeitsflaechen", "medien", "uhr", "netz", "titel", "schnellzugriff"].indexOf(modelData) >= 0
                            anchors.verticalCenter: parent.verticalCenter
                            height: insel.einzeln ? 11 : 5
                            width: lang ? (insel.einzeln ? 22 : 11) : height
                            radius: height / 2
                            color: insel.einzeln ? Qt.alpha(Optik.grund, 0.8) : bild.w.farbig && ["uhr", "netz", "ton", "arbeitsflaechen"].indexOf(modelData) >= 0 ? Optik.akzent : Optik.text
                            opacity: insel.einzeln ? 1 : 0.85
                        }
                    }
                }
            }
        }
    }
    Schrift {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: 8
        }
        horizontalAlignment: Text.AlignHCenter
        text: Sprache.t(bild.vorlage.de, bild.vorlage.en)
        font.weight: bild.aktiv ? Font.Bold : Font.Medium
        color: bild.aktiv ? Optik.akzent : Optik.text
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: Teile.nimmVorlage(bild.vorlage)
    }
}
