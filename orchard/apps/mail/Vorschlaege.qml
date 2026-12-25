import QtQuick
import qs.dienste
import qs.bausteine

// Liste der Adressvorschläge unter dem Feld, das sie wollte. Maus oder Pfeile und Enter.
Rectangle {
    id: wurzel

    property var fuer: null
    property var eintraege: []
    property int stelle: 0

    function zeige(feld, liste) {
        fuer = feld;
        eintraege = liste;
        stelle = 0;
        const p = feld.mapToItem(parent, 0, feld.height);
        x = p.x - 8;
        y = p.y + 2;
        visible = liste.length > 0;
    }
    function zu() {
        visible = false;
        fuer = null;
    }

    visible: false
    z: 60
    width: 320
    height: spalte.height + 10
    radius: 12
    color: Optik.dunkel ? "#24262c" : "#ffffff"
    border.width: 1
    border.color: Optik.linie
    Column {
        id: spalte
        x: 5
        y: 5
        width: parent.width - 10
        Repeater {
            model: wurzel.eintraege
            Rectangle {
                required property var modelData
                required property int index
                width: spalte.width
                height: 44
                radius: 8
                color: wurzel.stelle === index ? Optik.beruehrt : "transparent"
                Kreis {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    name: modelData.name
                    adresse: modelData.adresse
                }
                Column {
                    x: 46
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 54
                    Schrift {
                        width: parent.width
                        text: modelData.name || modelData.adresse
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        visible: modelData.name !== ""
                        text: modelData.adresse
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: wurzel.stelle = index
                    onClicked: wurzel.fuer.nimm(modelData)
                }
            }
        }
    }
}
