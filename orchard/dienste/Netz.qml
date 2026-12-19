pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: wurzel

    readonly property var geraete: Networking.devices.values
    readonly property var wlan: geraete.find(g => g.type === DeviceType.Wifi) ?? null
    readonly property var kabel: geraete.find(g => g.type === DeviceType.Wired && g.connected) ?? null
    readonly property bool wlanDa: wlan !== null
    readonly property bool wlanAn: Networking.wifiEnabled
    readonly property var netz: wlan ? (wlan.networks.values.find(n => n.connected) ?? null) : null
    // Verbundenes zuerst, dann bekannte, dann nach Stärke. Netze ohne Namen weglassen.
    readonly property var netze: !wlan || !wlanAn ? [] : wlan.networks.values.filter(n => n.name !== "").sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
    readonly property bool verbunden: kabel !== null || netz !== null
    readonly property string symbol: kabel ? "lan" : !wlanDa ? "public_off" : !wlanAn ? "wifi_off" : netz ? balken(netz.signalStrength) : "signal_wifi_0_bar"

    function balken(s) {
        return s > 0.75 ? "signal_wifi_4_bar" : s > 0.5 ? "network_wifi_3_bar" : s > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar";
    }
    function offenesNetz(n) {
        return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe;
    }
    // Firmen- und Schulnetze brauchen mehr als ein Passwort.
    function brauchtKonto(n) {
        return [WifiSecurityType.WpaEap, WifiSecurityType.Wpa2Eap, WifiSecurityType.Wpa3SuiteB192].indexOf(n.security) >= 0;
    }
    function schalte(an) {
        Networking.wifiEnabled = an;
    }
    // Suchen kostet Strom: nur, solange eine Liste offen ist.
    property int suchende: 0
    Binding {
        when: wurzel.wlan !== null
        target: wurzel.wlan
        property: "scannerEnabled"
        value: wurzel.suchende > 0 && wurzel.wlanAn
    }
}
