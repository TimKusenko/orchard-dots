pragma Singleton

import QtQuick
import Quickshell
import "logic.js" as Logic

// Einzige Quelle für Aussehen. Alle Module nutzen nur Theme, nie Config direkt.
Singleton {
    id: root

    readonly property var _palette: Logic.palette(Config.data.appearance.mode)
    readonly property var _dur: Logic.durations(Config.profile.animScale)

    readonly property color bg: _palette.bg
    readonly property color surface: _palette.surface
    readonly property color text: _palette.text
    readonly property color secondary: _palette.secondary
    readonly property color accent: Config.data.appearance.accent

    readonly property int radius: Config.data.appearance.radius
    readonly property string font: Config.data.appearance.font
    readonly property int fontSize: Config.data.appearance.fontSize

    readonly property bool blur: Config.profile.blur
    readonly property bool shadows: Config.profile.shadows
    readonly property bool shaderTransitions: Config.profile.shaderTransitions

    readonly property int durShort: _dur.short
    readonly property int durNormal: _dur.normal
    readonly property int durLong: _dur.long
}
