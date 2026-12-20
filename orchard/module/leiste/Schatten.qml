import QtQuick.Effects

MultiEffect {
    property bool dunkel: true
    shadowEnabled: true
    shadowColor: dunkel ? "#000000" : "#ffffff"
    shadowOpacity: 0.85
    shadowBlur: 0.5
    blurMax: 16
    shadowVerticalOffset: 1
}
