pragma Singleton

import QtQuick
import Quickshell

// Texte stehen immer als Paar im Code: Sprache.t("Deutsch", "English").
Singleton {
    readonly property string wahl: Einstellungen.wert("sprache", "auto")
    readonly property string system: Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || ""
    readonly property bool deutsch: wahl === "de" || (wahl !== "en" && system.startsWith("de"))
    readonly property var gebiet: Qt.locale(deutsch ? "de_DE" : "en_GB")

    function t(de, en) {
        return deutsch ? de : en;
    }
}
