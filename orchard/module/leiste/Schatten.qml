import QtQuick.Effects

// Hält Text direkt auf dem Bild lesbar. Kleiner Weichzeichner-Radius: ein Durchgang weniger
// bei jedem Neuzeichnen der Leiste (Uhr, Pegel), sieht bei 1 px Versatz gleich aus.
MultiEffect {
    property bool dunkel: true
    shadowEnabled: true
    shadowColor: dunkel ? "#000000" : "#ffffff"
    shadowOpacity: 0.85
    shadowBlur: 0.8
    blurMax: 8
    shadowVerticalOffset: 1
}
