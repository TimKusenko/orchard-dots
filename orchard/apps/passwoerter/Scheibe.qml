import QtQuick
import qs.dienste
import qs.bausteine

// Runde Scheibe mit Anfangsbuchstaben in einer ruhigen Farbe je Name – wie ein Symbol für den Eintrag.
Rectangle {
    id: wurzel

    property string titel: ""
    property int groesse: 36
    width: groesse
    height: groesse
    radius: groesse * 0.28
    color: titel === "" ? Optik.beruehrt : Tresor.farbe(titel)
    gradient: Gradient {
        GradientStop {
            position: 0
            color: Qt.lighter(wurzel.color, 1.18)
        }
        GradientStop {
            position: 1
            color: wurzel.color
        }
    }
    Schrift {
        anchors.centerIn: parent
        text: (wurzel.titel.replace(/^[^0-9A-Za-zÀ-ɏ]+/, "").charAt(0) || "?").toUpperCase()
        color: "#ffffff"
        groesse: Math.round(wurzel.groesse * 0.44)
        font.weight: Font.DemiBold
    }
}
