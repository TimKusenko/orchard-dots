import QtQuick
import qs.dienste

// Erhobene Karte innerhalb einer Fläche: auf Glas eine zweite, hellere Scheibe mit feiner Lichtkante.
Rectangle {
    id: karte
    property bool beruehrt: false
    radius: Optik.kartenRundung
    color: beruehrt ? Optik.beruehrt : Optik.erhoben
    border.width: Optik.glas ? 1 : 0
    border.color: Optik.kartenLinie
    Behavior on color {
        ColorAnimation {
            duration: Bewegung.effekt
        }
    }
}
