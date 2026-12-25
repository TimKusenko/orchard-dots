pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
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
    readonly property var netze: !wlan || !wlanAn ? [] : wlan.networks.values.filter(n => n.name !== "" && (n.connected || n.signalStrength > 0)).sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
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

    // Bluetooth
    readonly property var bt: _attrappe !== "" ? (attrappe.item?.adapter ?? null) : Bluetooth.defaultAdapter
    readonly property bool btDa: bt !== null
    readonly property bool btAn: bt?.enabled ?? false
    // Gezeigt wird, was einen Namen oder einen erkennbaren Typ hat, und alles Gekoppelte.
    // Namenlose Funkfetzen (Werbung von Handys, Uhren …) zählen nur mit (btUnbenannt).
    readonly property var _btAlle: !btAn ? [] : bt.devices.values
    readonly property var btGeraete: _btAlle.filter(g => g.paired || g.connected || _btBekannt(g)).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || btName(a).localeCompare(btName(b)))
    readonly property int btUnbenannt: _btAlle.length - btGeraete.length
    readonly property var btVerbunden: btGeraete.filter(g => g.connected)
    // Was nur bluetoothctl weiß (Modell, Klasse, Akku), je Adresse. Gelesen, wenn eine Liste offen ist
    // oder sich die Geräte ändern – nie im Takt.
    property var btInfo: ({})
    property var btExperimentell: null // null: unbekannt, sonst ob BlueZ Akkustände von Kopfhörern liefert
    function schalteBt(an) {
        if (bt)
            bt.enabled = an;
    }
    function _lesbar(n) {
        return n && !/^([0-9A-F]{2}[-:_]){5}[0-9A-F]{2}$/i.test(n) ? n : "";
    }
    function _btI(g) {
        return btInfo[(g?.address ?? "").toUpperCase()] ?? null;
    }
    function _btBekannt(g) {
        return _lesbar(g.name) !== "" || _lesbar(g.deviceName) !== "" || (_btI(g)?.anzeige ?? "") !== "" || btTyp(g).symbol !== "bluetooth";
    }
    function btBenannt(g) {
        return (_lesbar(g.name) || _lesbar(g.deviceName) || _lesbar(_btI(g)?.anzeige ?? "")) !== "";
    }
    // Eigener Name (Alias) vor Gerätename vor Modell; ohne alles: Typ und Ende der Adresse.
    function btName(g) {
        const n = _lesbar(g.name) || _lesbar(g.deviceName) || _lesbar(_btI(g)?.anzeige ?? "");
        if (n !== "")
            return n;
        const t = btTyp(g);
        return Sprache.t(t.de, t.en) + " · " + (g.address ?? "").slice(-5);
    }
    // Gerätetyp aus dem Symbol von BlueZ, sonst aus der Klasse (bluetoothctl), sonst aus dem Namen.
    function btTyp(g) {
        const i = ((g.icon || _btI(g)?.icon) ?? "").toLowerCase();
        const n = (_lesbar(g.name) || _lesbar(g.deviceName) || (_btI(g)?.anzeige ?? "")).toLowerCase();
        const passt = (wo, ...w) => w.some(x => wo.includes(x));
        if (passt(i, "headset", "headphone") || passt(n, "airpods", "buds", "headphone", "kopfhörer", "headset", "wh-", "wf-", "earbud", "beats"))
            return { symbol: "headphones", de: "Kopfhörer", en: "Headphones" };
        if (passt(i, "speaker", "audio-card") || passt(n, "speaker", "lautsprecher", "boombox", "soundbar"))
            return { symbol: "speaker", de: "Lautsprecher", en: "Speaker" };
        if (passt(i, "microphone"))
            return { symbol: "mic", de: "Mikrofon", en: "Microphone" };
        if (passt(i, "keyboard") || passt(n, "keyboard", "tastatur"))
            return { symbol: "keyboard", de: "Tastatur", en: "Keyboard" };
        if (passt(i, "mouse") || passt(n, "mouse", "maus", "trackpad"))
            return { symbol: "mouse", de: "Maus", en: "Mouse" };
        if (passt(i, "gaming") || passt(n, "controller", "gamepad", "dualsense", "joy-con"))
            return { symbol: "sports_esports", de: "Controller", en: "Controller" };
        if (passt(i, "tablet"))
            return { symbol: "draw", de: "Grafiktablett", en: "Drawing tablet" };
        if (passt(i, "phone") || passt(n, "iphone", "galaxy", "pixel", "phone", "handy"))
            return { symbol: "smartphone", de: "Telefon", en: "Phone" };
        if (passt(i, "computer") || passt(n, "laptop", "macbook", "thinkpad"))
            return { symbol: "computer", de: "Computer", en: "Computer" };
        if (passt(i, "watch") || passt(n, "watch", "uhr", "band"))
            return { symbol: "watch", de: "Uhr", en: "Watch" };
        if (passt(i, "camera"))
            return { symbol: "photo_camera", de: "Kamera", en: "Camera" };
        if (passt(i, "printer"))
            return { symbol: "print", de: "Drucker", en: "Printer" };
        if (passt(i, "video-display", "tv") || passt(n, " tv", "fernseher"))
            return { symbol: "tv", de: "Bildschirm", en: "Display" };
        return { symbol: "bluetooth", de: "Gerät", en: "Device" };
    }
    function btSymbol(g) {
        return btTyp(g).symbol;
    }
    // Akku von 0 bis 1, -1 wenn unbekannt. Quickshell zuerst, sonst was bluetoothctl meldet.
    function btAkku(g) {
        if (g.batteryAvailable)
            return g.battery;
        const a = _btI(g)?.akku;
        return a === null || a === undefined ? -1 : a / 100;
    }
    // Leerer Name: zurück zum Namen, den das Gerät selbst meldet.
    function btUmbenennen(g, neu) {
        g.name = (neu ?? "").trim();
        btLies();
    }
    function btLies() {
        if (btDa && btAn && _attrappe === "")
            _btTakt.start();
    }
    function btAkkuFreischalten() {
        if (!_btFreischalten.running)
            _btFreischalten.running = true;
    }
    readonly property string _btFrage: btAn ? _btAlle.filter(g => g.paired || g.connected || !_lesbar(g.name)).map(g => g.address + (g.connected ? "+" : "")).join(" ") : ""
    on_BtFrageChanged: if (btSuchende > 0 || btVerbunden.length > 0)
        btLies()
    onBtSuchendeChanged: if (btSuchende > 0)
        btLies()
    Timer {
        id: _btTakt
        interval: 1500 // sammelt die vielen Änderungen während der Suche
        onTriggered: {
            if (_btLesen.running)
                restart();
            else
                _btLesen.exec(["orchard-system", "bluetooth"].concat(wurzel._btAlle.filter(g => g.paired || g.connected || !wurzel._lesbar(g.name)).map(g => g.address).slice(0, 40)));
        }
    }
    Process {
        id: _btLesen
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text);
                    const neu = Object.assign({}, wurzel.btInfo);
                    for (const g of o.geraete ?? [])
                        neu[g.adresse] = g;
                    wurzel.btInfo = neu;
                    wurzel.btExperimentell = o.experimentell ?? null;
                } catch (e) {}
            }
        }
    }
    Process {
        id: _btFreischalten
        command: ["orchard-system", "bluetooth-akku"]
        onExited: wurzel.btLies()
    }
    readonly property string _attrappe: Quickshell.env("ORCHARD_BT_ATTRAPPE") || ""
    LazyLoader {
        id: attrappe
        active: wurzel._attrappe !== ""
        BtAttrappe {
            datei: wurzel._attrappe
        }
    }

    // Flugmodus: alles Funkende aus; beim Ausschalten kommt zurück, was vorher an war.
    // Ohne WLAN-Karte heißt ausgeschaltetes Bluetooth noch nicht Flugmodus.
    readonly property bool flug: (wlanDa || btDa && _vorher !== null) && !(wlanDa && wlanAn) && !btAn
    property var _vorher: null
    function flugUm() {
        if (flug) {
            const v = _vorher ?? { wlan: true, bt: true };
            _vorher = null;
            if (wlanDa)
                schalte(v.wlan);
            schalteBt(v.bt);
        } else {
            _vorher = { wlan: wlanAn, bt: btAn };
            if (wlanDa)
                schalte(false);
            schalteBt(false);
        }
    }

    // Adresse, Band und Tempo: nur, solange jemand zuschaut.
    property int zuschauer: 0
    readonly property string schnittstelle: (kabel ?? (netz ? wlan : null))?.name ?? ""
    property string adresse: ""
    property string band: ""
    property real ab: 0 // Bytes je Sekunde
    property real auf: 0
    readonly property bool _fragt: zuschauer > 0 && schnittstelle !== ""
    readonly property string _frage: _fragt ? schnittstelle + "|" + (netz?.name ?? "") : ""
    on_FrageChanged: {
        adresse = "";
        band = "";
        ab = 0;
        auf = 0;
        zaehler.letzte = null;
        if (_frage !== "")
            einzelheiten.exec(["sh", "-c", 'LC_ALL=C; export LC_ALL; nmcli -g IP4.ADDRESS dev show "$1" | head -n1; nmcli -t -f IN-USE,FREQ dev wifi list ifname "$1" --rescan no 2>/dev/null | sed -n "s/^\\*://p" | head -n1', "sh", schnittstelle]);
    }
    Process {
        id: einzelheiten
        stdout: StdioCollector {
            onStreamFinished: {
                const z = text.split("\n");
                wurzel.adresse = z[0].split(" ")[0].split("/")[0];
                const f = parseInt(z[1]) || 0;
                wurzel.band = f >= 5925 ? "6 GHz" : f >= 4900 ? "5 GHz" : f > 0 ? "2,4 GHz" : "";
            }
        }
    }
    Timer {
        id: zaehler
        property var letzte: null
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: wurzel._fragt && !Flaechen.gesperrt
        onRunningChanged: letzte = null
        onTriggered: {
            rein.reload();
            raus.reload();
            const n = { zeit: Date.now(), rein: parseInt(rein.text()) || 0, raus: parseInt(raus.text()) || 0 };
            if (letzte && n.zeit > letzte.zeit) {
                wurzel.ab = Math.max(0, n.rein - letzte.rein) * 1000 / (n.zeit - letzte.zeit);
                wurzel.auf = Math.max(0, n.raus - letzte.raus) * 1000 / (n.zeit - letzte.zeit);
            }
            letzte = n;
        }
    }
    component Zaehlwerk: FileView {
        blockLoading: true
        printErrors: false
    }
    Zaehlwerk {
        id: rein
        path: wurzel._fragt ? "/sys/class/net/" + wurzel.schnittstelle + "/statistics/rx_bytes" : ""
    }
    Zaehlwerk {
        id: raus
        path: wurzel._fragt ? "/sys/class/net/" + wurzel.schnittstelle + "/statistics/tx_bytes" : ""
    }
    function tempo(b) {
        const z = (v, n) => v.toLocaleString(Sprache.gebiet, "f", n);
        return b >= 1e6 ? z(b / 1e6, 1) + " MB/s" : b >= 1000 ? z(b / 1000, 0) + " kB/s" : "0 kB/s";
    }

    // Verstecktes Netz: der Name muss eingetippt werden. Das Passwort geht über stdin, nie als Argument.
    property bool verstecktLaeuft: false
    signal verstecktFertig(bool ok)
    function verbindeVersteckt(name, passwort) {
        if (versteckt.running || !wlan)
            return;
        verstecktLaeuft = true;
        versteckt.geheim = passwort;
        // Klappt es nicht, verschwindet nur der eben angelegte Eintrag wieder.
        versteckt.command = ["sh", "-c", 'u=$(cat /proc/sys/kernel/random/uuid); if="$1"; id="$2"; shift 2\nnmcli con add type wifi ifname "$if" con-name "$id" ssid "$id" connection.uuid "$u" 802-11-wireless.hidden yes "$@" >/dev/null || exit 1\nnmcli --wait 30 con up uuid "$u" ifname "$if" passwd-file /dev/stdin >/dev/null 2>&1 && exit 0\nnmcli con delete uuid "$u" >/dev/null; exit 1', "sh", wlan.name, name].concat(passwort !== "" ? ["wifi-sec.key-mgmt", "wpa-psk"] : []);
        versteckt.stdinEnabled = true;
        versteckt.running = true;
    }
    Process {
        id: versteckt
        property string geheim: ""
        onStarted: {
            if (geheim !== "")
                write("802-11-wireless-security.psk:" + geheim + "\n");
            geheim = "";
            stdinEnabled = false;
        }
        onExited: code => {
            wurzel.verstecktLaeuft = false;
            wurzel.verstecktFertig(code === 0);
        }
    }

    // Suchen kostet Strom: nur, solange eine Liste offen ist.
    property int suchende: 0
    property int btSuchende: 0
    Timer {
        // Direkt nach dem Einschalten lehnt der Adapter die Suche ab, darum wird nachgefasst,
        // und beendet, sobald niemand mehr zuschaut.
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: (wurzel.bt?.enabled ?? false) && (wurzel.btSuchende > 0) !== wurzel.bt.discovering && (wurzel.btSuchende > 0 || wurzel._btGesucht)
        onTriggered: {
            wurzel._btGesucht = wurzel.btSuchende > 0;
            wurzel.bt.discovering = wurzel._btGesucht;
        }
    }
    property bool _btGesucht: false
    Binding {
        when: wurzel.wlan !== null
        target: wurzel.wlan
        property: "scannerEnabled"
        value: wurzel.suchende > 0 && wurzel.wlanAn
    }
}
