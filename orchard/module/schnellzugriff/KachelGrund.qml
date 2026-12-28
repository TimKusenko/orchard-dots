import QtQuick
import qs.dienste
import qs.bausteine

// Grund unter einer Kachel. Vorgabe (schnellzugriff.kaesten aus): kein Kasten – nur Symbol und Name stehen
// auf der Fläche; beim Überfahren ein Hauch, mit der Tastatur ein Fokusring. Eingeschaltet: die alte Karte.
Karte {
    id: grund

    property bool fokus: false
    readonly property bool kasten: Einstellungen.wert("schnellzugriff.kaesten", false) === true
    color: kasten ? (beruehrt ? Optik.beruehrt : Optik.erhoben) : beruehrt ? Qt.alpha(Optik.beruehrt, Optik.beruehrt.a * 0.55) : "transparent"
    border.width: fokus ? 2 : kasten ? 1 : 0
    border.color: fokus ? Optik.akzent : Optik.kartenLinie
}
