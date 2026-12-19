pragma Singleton

import QtQuick
import Quickshell

// Macht aus einem Tastendruck die Schreibweise von Hyprland, z. B. „SUPER + SHIFT + T".
Singleton {
    readonly property var namen: ({
            [Qt.Key_Space]: "Space", [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "KP_Enter", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab",
            [Qt.Key_Delete]: "Delete", [Qt.Key_Insert]: "Insert", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next",
            [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down", [Qt.Key_Print]: "Print", [Qt.Key_Backspace]: "BackSpace",
            [Qt.Key_Comma]: "comma", [Qt.Key_Period]: "period", [Qt.Key_Minus]: "minus", [Qt.Key_Plus]: "plus", [Qt.Key_NumberSign]: "numbersign",
            [Qt.Key_Adiaeresis]: "adiaeresis", [Qt.Key_Odiaeresis]: "odiaeresis", [Qt.Key_Udiaeresis]: "udiaeresis", [Qt.Key_ssharp]: "ssharp"
        })

    function ausTaste(e) {
        let k = namen[e.key] || "";
        if (e.key >= Qt.Key_A && e.key <= Qt.Key_Z || e.key >= Qt.Key_0 && e.key <= Qt.Key_9)
            k = String.fromCharCode(e.key);
        else if (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F24)
            k = "F" + (e.key - Qt.Key_F1 + 1);
        if (k === "")
            return "";
        const m = [];
        if (e.modifiers & Qt.MetaModifier)
            m.push("SUPER");
        if (e.modifiers & Qt.ControlModifier)
            m.push("CTRL");
        if (e.modifiers & Qt.AltModifier)
            m.push("ALT");
        if (e.modifiers & Qt.ShiftModifier)
            m.push("SHIFT");
        // Eine Taste ohne Zusatztaste würde das normale Tippen kaputt machen.
        const allein = /^(F\d+|Print)$/.test(k);
        if (!allein && (m.length === 0 || m.length === 1 && m[0] === "SHIFT"))
            return "";
        return m.concat([k]).join(" + ");
    }
}
