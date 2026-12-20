pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: wurzel

    readonly property var geraet: UPower.displayDevice
    readonly property bool da: (geraet?.ready ?? false) && geraet.isLaptopBattery && geraet.isPresent
    // UPower liefert 0–1.
    readonly property real stand: da ? geraet.percentage : 0
    readonly property int prozent: Math.round(stand * 100)
    readonly property bool laedt: da && (geraet.state === UPowerDeviceState.Charging || geraet.state === UPowerDeviceState.FullyCharged || geraet.state === UPowerDeviceState.PendingCharge)
    readonly property bool knapp: da && !laedt && prozent <= 15
    readonly property int stufe: !da || laedt ? 0 : prozent <= 5 ? 2 : prozent <= 15 ? 1 : 0
    property int _gemeldet: 0
    // Erst wenn der Stand einmal bekannt war: sonst klingt es bei jeder Anmeldung am Netzteil.
    property bool _bekannt: false
    onLaedtChanged: {
        if (laedt && _bekannt)
            Klang.spiele("laden");
        _bekannt = da;
    }
    onDaChanged: Qt.callLater(() => _bekannt = da)
    onStufeChanged: {
        if (stufe > _gemeldet)
            Quickshell.execDetached(["notify-send", "-a", "Orchard", "-u", "critical", "-i", "battery-caution", Sprache.t("Akku bei ", "Battery at ") + prozent + " %", stufe === 2 ? Sprache.t("Jetzt anschließen, sonst geht der Computer gleich aus.", "Plug in now, or the computer will turn off soon.") : Sprache.t("Bitte bald anschließen.", "Please plug in soon.")]);
        _gemeldet = stufe;
    }
    readonly property bool amNetz: !UPower.onBattery
    readonly property string rest: {
        if (!da)
            return "";
        const s = geraet.state === UPowerDeviceState.Charging ? geraet.timeToFull : geraet.timeToEmpty;
        if (s < 60)
            return "";
        const min = Math.round(s / 60), h = Math.floor(min / 60), m = min % 60;
        return (h > 0 ? h + " h " : "") + m + " min";
    }
    // Wie viel der Akku noch fasst, in Prozent des Neuzustands; 0 = unbekannt.
    readonly property var _zelle: UPower.devices.values.find(g => g.isLaptopBattery) ?? null
    readonly property int gesundheit: da && _zelle?.healthSupported ? Math.round(_zelle.healthPercentage) : 0
    readonly property real watt: da ? Math.abs(geraet.changeRate) : 0
    readonly property bool voll: da && (geraet.state === UPowerDeviceState.FullyCharged || laedt && prozent >= 100)
    // „noch 3 h 10 min", „voll in 40 min", „Voll", „Lädt"
    readonly property string zustand: !da ? Sprache.t("Netzbetrieb", "Plugged in") : voll ? Sprache.t("Voll geladen", "Fully charged") : laedt ? (rest !== "" ? Sprache.t("voll in ", "full in ") + rest : Sprache.t("Lädt", "Charging")) : rest !== "" ? Sprache.t("noch ", "") + rest + Sprache.t("", " left") : Sprache.t("Akkubetrieb", "On battery")
    readonly property string symbol: {
        if (laedt)
            return "battery_charging_full";
        const n = Math.min(6, Math.floor(stand * 7));
        return prozent >= 95 ? "battery_full" : knapp ? "battery_alert" : "battery_" + n + "_bar";
    }
}
