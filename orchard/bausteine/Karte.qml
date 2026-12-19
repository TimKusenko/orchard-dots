import QtQuick
import qs.dienste

// Erhobene Karte innerhalb einer Fläche.
Rectangle {
    radius: Math.max(6, Optik.rundung - 6)
    color: Optik.erhoben
}
