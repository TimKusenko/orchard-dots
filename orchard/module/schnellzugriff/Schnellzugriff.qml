import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import qs.dienste
import qs.bausteine

Klappe {
    id: fenster

    name: "schnellzugriff"
    lage: "rechts"
    breite: 380
    hoehe: Math.min(inhalt.implicitHeight + 28, 760)

    // "" = Übersicht, sonst "wlan", "bluetooth", "ton"
    property string ansicht: ""
    onGeoeffnet: ansicht = Flaechen.seite

    Flickable {
        id: rolle
        anchors.fill: parent
        anchors.margins: 14
        contentHeight: inhalt.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: inhalt
            width: rolle.width
            spacing: 10

            Loader {
                Layout.fillWidth: true
                sourceComponent: fenster.ansicht === "wlan" ? wlan : fenster.ansicht === "bluetooth" ? bluetooth : fenster.ansicht === "ton" ? ton : uebersicht
                // Ist das Fenster zu, gibt es auch keine Liste: kein Suchlauf, kein Speicher.
                active: fenster.visible
            }
        }
    }

    component Kopf: RowLayout {
        id: kopf
        property string titel
        property bool schalterDa: false
        property bool an: false
        signal umgeschaltet(bool neu)
        spacing: 8
        Knopf {
            symbol: "arrow_back"
            flach: true
            Accessible.name: Sprache.t("Zurück", "Back")
            onGedrueckt: fenster.ansicht = ""
        }
        Schrift {
            Layout.fillWidth: true
            text: kopf.titel
            groesse: Optik.gross + 3
            font.weight: Font.DemiBold
        }
        Schalter {
            visible: kopf.schalterDa
            an: kopf.an
            name: kopf.titel
            onUmgeschaltet: neu => kopf.umgeschaltet(neu)
        }
    }

    component Kachel: Item {
        id: kachel
        property string symbol
        property string titel
        property string zeile: ""
        property bool an: false
        property bool mehr: false
        signal umschalten
        signal oeffnen
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: 58
        activeFocusOnTab: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: titel
        Accessible.checked: an
        Keys.onSpacePressed: umschalten()
        Keys.onReturnPressed: mehr ? oeffnen() : umschalten()
        Karte {
            anchors.fill: parent
            color: kachelMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
            border.width: kachel.activeFocus ? 2 : 0
            border.color: Optik.akzent
        }
        MouseArea {
            id: kachelMaus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: kachel.mehr ? kachel.oeffnen() : kachel.umschalten()
        }
        Rectangle {
            id: kreis
            x: 11
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 36
            radius: 18
            color: kachel.an ? Optik.akzent : Optik.beruehrt
            scale: kreisMaus.pressed ? 0.9 : 1
            Behavior on color {
                ColorAnimation {
                    duration: Bewegung.effekt
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Symbol {
                anchors.centerIn: parent
                name: kachel.symbol
                voll: kachel.an
                color: kachel.an ? Optik.aufAkzent : Optik.text
            }
            MouseArea {
                id: kreisMaus
                anchors.fill: parent
                onClicked: kachel.umschalten()
            }
        }
        Column {
            anchors {
                left: kreis.right
                right: parent.right
                leftMargin: 9
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            Schrift {
                width: parent.width
                text: kachel.titel
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                text: kachel.zeile
                leise: true
                groesse: Optik.klein
            }
        }
    }

    Component {
        id: uebersicht
        ColumnLayout {
            spacing: 10
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 10
                columnSpacing: 10
                Kachel {
                    visible: Netz.wlanDa && Einstellungen.wert("schnellzugriff.wlan", true)
                    symbol: Netz.wlanAn ? "wifi" : "wifi_off"
                    titel: "WLAN"
                    zeile: !Netz.wlanAn ? Sprache.t("Aus", "Off") : Netz.netz?.name ?? Sprache.t("Nicht verbunden", "Not connected")
                    an: Netz.wlanAn
                    mehr: true
                    onUmschalten: Netz.schalte(!Netz.wlanAn)
                    onOeffnen: fenster.ansicht = "wlan"
                }
                Kachel {
                    visible: Netz.kabel !== null
                    symbol: "lan"
                    titel: Sprache.t("Kabel", "Wired")
                    zeile: Sprache.t("Verbunden", "Connected")
                    an: true
                }
                Kachel {
                    readonly property var adapter: Bluetooth.defaultAdapter
                    visible: adapter !== null && Einstellungen.wert("schnellzugriff.bluetooth", true)
                    symbol: an ? "bluetooth" : "bluetooth_disabled"
                    titel: "Bluetooth"
                    zeile: !an ? Sprache.t("Aus", "Off") : adapter.devices.values.filter(g => g.connected).map(g => g.name).join(", ") || Sprache.t("An", "On")
                    an: adapter?.enabled ?? false
                    mehr: true
                    onUmschalten: adapter.enabled = !adapter.enabled
                    onOeffnen: fenster.ansicht = "bluetooth"
                }
                Kachel {
                    visible: Einstellungen.wert("schnellzugriff.ruhe", true)
                    symbol: "do_not_disturb_on"
                    titel: Sprache.t("Nicht stören", "Do not disturb")
                    an: Mitteilungen.ruhe
                    onUmschalten: Einstellungen.setze("mitteilungen.ruhe", !Mitteilungen.ruhe)
                }
                Kachel {
                    visible: Energie.nachtDa && Einstellungen.wert("schnellzugriff.nachtlicht", true)
                    symbol: "nightlight"
                    titel: Sprache.t("Nachtlicht", "Night light")
                    an: Energie.nacht
                    onUmschalten: Energie.nacht = !Energie.nacht
                }
                Kachel {
                    visible: Einstellungen.wert("schnellzugriff.wach", true)
                    symbol: "coffee"
                    titel: Sprache.t("Wach bleiben", "Keep awake")
                    an: Energie.wach
                    onUmschalten: Energie.wach = !Energie.wach
                }
                Kachel {
                    symbol: Optik.dunkel ? "dark_mode" : "light_mode"
                    titel: Optik.dunkel ? Sprache.t("Dunkel", "Dark") : Sprache.t("Hell", "Light")
                    an: Optik.dunkel
                    onUmschalten: Einstellungen.setze("optik.modus", Optik.dunkel ? "hell" : "dunkel")
                }
            }

            Karte {
                visible: Ton.da || Helligkeit.da
                Layout.fillWidth: true
                Layout.preferredHeight: regler.implicitHeight + 24
                ColumnLayout {
                    id: regler
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        margins: 12
                    }
                    spacing: 10
                    Regler {
                        visible: Helligkeit.da
                        Layout.fillWidth: true
                        symbol: "light_mode"
                        name: Sprache.t("Helligkeit", "Brightness")
                        wert: Helligkeit.wert
                        onBewegt: v => Helligkeit.setze(v)
                    }
                    RowLayout {
                        visible: Ton.da
                        spacing: 8
                        Regler {
                            Layout.fillWidth: true
                            symbol: Ton.symbol
                            name: Sprache.t("Lautstärke", "Volume")
                            wert: Ton.stumm ? 0 : Ton.laut
                            onBewegt: v => Ton.setze(v)
                            onSymbolGedrueckt: Ton.stummUm()
                        }
                        Knopf {
                            symbol: "tune"
                            Accessible.name: Sprache.t("Ausgabegerät wählen", "Choose output")
                            onGedrueckt: fenster.ansicht = "ton"
                        }
                    }
                }
            }

            Karte {
                id: musik
                visible: Medien.da && Einstellungen.wert("schnellzugriff.musik", true)
                Layout.fillWidth: true
                Layout.preferredHeight: 76
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        radius: 10
                        color: Optik.beruehrt
                        clip: true
                        Symbol {
                            anchors.centerIn: parent
                            name: "music_note"
                            groesse: 26
                            color: Optik.leise
                        }
                        Image {
                            anchors.fill: parent
                            source: Medien.spieler?.trackArtUrl ?? ""
                            sourceSize: Qt.size(112, 112)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                    Column {
                        Layout.fillWidth: true
                        Schrift {
                            width: parent.width
                            text: Medien.spieler?.trackTitle ?? ""
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            width: parent.width
                            text: Medien.spieler?.trackArtist || Medien.spieler?.identity || ""
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Knopf {
                        flach: true
                        symbol: "skip_previous"
                        enabled: Medien.spieler?.canGoPrevious ?? false
                        Accessible.name: Sprache.t("Zurück", "Previous")
                        onGedrueckt: Medien.spieler.previous()
                    }
                    Knopf {
                        flach: true
                        symbol: Medien.spieler?.isPlaying ? "pause" : "play_arrow"
                        symbolGroesse: 24
                        enabled: Medien.spieler?.canTogglePlaying ?? false
                        Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
                        onGedrueckt: Medien.spieler.togglePlaying()
                    }
                    Knopf {
                        flach: true
                        symbol: "skip_next"
                        enabled: Medien.spieler?.canGoNext ?? false
                        Accessible.name: Sprache.t("Weiter", "Next")
                        onGedrueckt: Medien.spieler.next()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: Mitteilungen.verlauf.length > 0
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Mitteilungen", "Notifications")
                    font.weight: Font.DemiBold
                }
                Knopf {
                    flach: true
                    text: Sprache.t("Alle löschen", "Clear all")
                    onGedrueckt: Mitteilungen.raeumeAuf()
                }
            }
            Repeater {
                model: ScriptModel {
                    values: Mitteilungen.verlauf.slice(0, 20)
                }
                MitteilungsKarte {
                    required property var modelData
                    Layout.fillWidth: true
                    m: modelData
                    onWeg: m.dismiss()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Schrift {
                    Layout.fillWidth: true
                    visible: Akku.da
                    leise: true
                    text: Akku.prozent + " %" + (Akku.rest ? " · " + Akku.rest : "")
                }
                Item {
                    Layout.fillWidth: !Akku.da
                }
                Knopf {
                    symbol: "wallpaper"
                    Accessible.name: Sprache.t("Hintergrundbild", "Wallpaper")
                    onGedrueckt: Flaechen.oeffne("bilder")
                }
                Knopf {
                    symbol: "settings"
                    Accessible.name: Sprache.t("Einstellungen", "Settings")
                    onGedrueckt: Flaechen.oeffne("einstellungen")
                }
                Knopf {
                    symbol: "lock"
                    Accessible.name: Sprache.t("Sperren", "Lock")
                    onGedrueckt: {
                        Flaechen.schliesse();
                        Energie.sperren();
                    }
                }
                Knopf {
                    symbol: "power_settings_new"
                    Accessible.name: Sprache.t("Ausschalten", "Power")
                    onGedrueckt: Flaechen.oeffne("ausschalten")
                }
            }
        }
    }

    Component {
        id: wlan
        ColumnLayout {
            id: wlanAnsicht
            property var gewaehlt: null
            property string fehler: ""
            spacing: 6
            Component.onCompleted: Netz.suchende++
            Component.onDestruction: Netz.suchende--

            Kopf {
                Layout.fillWidth: true
                titel: "WLAN"
                schalterDa: true
                an: Netz.wlanAn
                onUmgeschaltet: neu => Netz.schalte(neu)
            }
            Schrift {
                visible: Netz.netze.length === 0
                Layout.fillWidth: true
                Layout.margins: 12
                leise: true
                wrapMode: Text.Wrap
                text: !Netz.wlanAn ? Sprache.t("WLAN ist aus.", "Wi-Fi is off.") : Sprache.t("Suche Netze …", "Looking for networks …")
            }
            Repeater {
                model: ScriptModel {
                    values: Netz.netze.slice(0, 25)
                }
                ColumnLayout {
                    id: zeile
                    required property var modelData
                    readonly property bool offen: wlanAnsicht.gewaehlt === modelData
                    Layout.fillWidth: true
                    spacing: 6
                    Connections {
                        target: zeile.modelData
                        function onConnectionFailed(grund) {
                            wlanAnsicht.gewaehlt = zeile.modelData;
                            wlanAnsicht.fehler = grund === ConnectionFailReason.NoSecrets || grund === ConnectionFailReason.WifiAuthTimeout ? Sprache.t("Das Passwort stimmt nicht.", "Wrong password.") : Sprache.t("Verbindung fehlgeschlagen.", "Could not connect.");
                        }
                        function onConnectedChanged() {
                            if (zeile.modelData.connected && zeile.offen)
                                wlanAnsicht.gewaehlt = null;
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: zeile.modelData.name
                        Keys.onReturnPressed: waehle()
                        function waehle() {
                            const n = zeile.modelData;
                            wlanAnsicht.fehler = "";
                            if (zeile.offen)
                                wlanAnsicht.gewaehlt = null;
                            else if (n.connected || Netz.brauchtKonto(n) && !n.known)
                                wlanAnsicht.gewaehlt = n;
                            else if (n.known || Netz.offenesNetz(n))
                                n.connect();
                            else
                                wlanAnsicht.gewaehlt = n;
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: zeile.modelData.connected ? Qt.alpha(Optik.akzent, 0.28) : netzMaus.containsMouse ? Optik.beruehrt : "transparent"
                            border.width: parent.activeFocus ? 2 : 0
                            border.color: Optik.akzent
                        }
                        MouseArea {
                            id: netzMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: parent.waehle()
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10
                            Symbol {
                                name: Netz.balken(zeile.modelData.signalStrength)
                            }
                            Schrift {
                                Layout.fillWidth: true
                                text: zeile.modelData.name
                            }
                            Schrift {
                                leise: true
                                groesse: Optik.klein
                                text: zeile.modelData.stateChanging ? Sprache.t("Verbinde …", "Connecting …") : zeile.modelData.connected ? Sprache.t("Verbunden", "Connected") : zeile.modelData.known ? Sprache.t("Bekannt", "Saved") : ""
                            }
                            Symbol {
                                visible: !Netz.offenesNetz(zeile.modelData)
                                name: "lock"
                                groesse: 14
                                color: Optik.leise
                            }
                        }
                    }
                    ColumnLayout {
                        visible: zeile.offen
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        Layout.bottomMargin: 8
                        Schrift {
                            visible: wlanAnsicht.fehler !== ""
                            text: wlanAnsicht.fehler
                            color: Optik.warnung
                        }
                        Schrift {
                            visible: Netz.brauchtKonto(zeile.modelData) && !zeile.modelData.known
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            leise: true
                            text: Sprache.t("Dieses Netz braucht Benutzername und Passwort. Einmal im Terminal einrichten: nmtui", "This network needs a user name and password. Set it up once in a terminal: nmtui")
                        }
                        RowLayout {
                            visible: !zeile.modelData.connected && !Netz.offenesNetz(zeile.modelData) && !Netz.brauchtKonto(zeile.modelData)
                            Suchfeld {
                                id: passwort
                                Layout.fillWidth: true
                                symbol: "key"
                                geheim: true
                                hinweis: Sprache.t("Passwort", "Password")
                                onVisibleChanged: if (visible)
                                    feld.forceActiveFocus()
                                onAngenommen: verbinden.gedrueckt()
                            }
                            Knopf {
                                id: verbinden
                                text: Sprache.t("Verbinden", "Connect")
                                aktiv: true
                                enabled: passwort.text.length >= 8
                                onGedrueckt: {
                                    if (passwort.text.length < 8)
                                        return;
                                    wlanAnsicht.fehler = "";
                                    zeile.modelData.connectWithPsk(passwort.text);
                                    passwort.text = "";
                                }
                            }
                        }
                        RowLayout {
                            Knopf {
                                visible: zeile.modelData.connected
                                text: Sprache.t("Trennen", "Disconnect")
                                onGedrueckt: zeile.modelData.disconnect()
                            }
                            Knopf {
                                visible: zeile.modelData.known
                                text: Sprache.t("Vergessen", "Forget")
                                onGedrueckt: {
                                    zeile.modelData.forget();
                                    wlanAnsicht.gewaehlt = null;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: bluetooth
        ColumnLayout {
            id: bt
            readonly property var adapter: Bluetooth.defaultAdapter
            readonly property bool an: adapter?.enabled ?? false
            spacing: 6
            property string fehler: ""
            Component.onCompleted: Netz.btSuchende++
            Component.onDestruction: Netz.btSuchende--
            Kopf {
                Layout.fillWidth: true
                titel: "Bluetooth"
                schalterDa: true
                an: bt.an
                onUmgeschaltet: neu => bt.adapter.enabled = neu
            }
            Schrift {
                visible: !bt.an || liste.count === 0
                Layout.margins: 12
                leise: true
                text: bt.an ? Sprache.t("Suche Geräte …", "Looking for devices …") : Sprache.t("Bluetooth ist aus.", "Bluetooth is off.")
            }
            Schrift {
                visible: bt.fehler !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 12
                wrapMode: Text.Wrap
                color: Optik.warnung
                text: bt.fehler
            }
            Repeater {
                id: liste
                model: ScriptModel {
                    // Geräte ohne Namen melden nur ihre Adresse: uninteressant, außer sie sind gekoppelt.
                    values: !bt.an ? [] : bt.adapter.devices.values.filter(g => g.paired || g.deviceName !== "").sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
                }
                Item {
                    id: geraet
                    required property var modelData
                    readonly property bool beschaeftigt: modelData.pairing || modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: geraet.modelData.connected ? Qt.alpha(Optik.akzent, 0.28) : geraetMaus.containsMouse ? Optik.beruehrt : "transparent"
                    }
                    MouseArea {
                        id: geraetMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !geraet.beschaeftigt
                        onClicked: {
                            const g = geraet.modelData;
                            if (g.connected)
                                g.disconnect();
                            else if (g.paired)
                                g.connect();
                            else {
                                bt.fehler = "";
                                g.trusted = true;
                                g.pair();
                            }
                        }
                    }
                    Connections {
                        target: geraet.modelData
                        function onPairingChanged() {
                            const g = geraet.modelData;
                            if (!g.pairing && !g.paired)
                                bt.fehler = Sprache.t("Koppeln hat nicht geklappt. Geräte mit PIN gehen im Terminal: bluetoothctl", "Pairing failed. Devices with a PIN work in the terminal: bluetoothctl");
                        }
                        function onPairedChanged() {
                            bt.fehler = "";
                            if (geraet.modelData.paired && !geraet.modelData.connected)
                                geraet.modelData.connect();
                        }
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 6
                        spacing: 10
                        Symbol {
                            readonly property string i: geraet.modelData.icon
                            name: i.includes("headset") || i.includes("headphone") ? "headphones" : i.includes("audio") ? "speaker" : i.includes("keyboard") ? "keyboard" : i.includes("mouse") ? "mouse" : i.includes("phone") ? "smartphone" : i.includes("gaming") ? "sports_esports" : "bluetooth"
                        }
                        Schrift {
                            Layout.fillWidth: true
                            text: geraet.modelData.name
                        }
                        Schrift {
                            leise: true
                            groesse: Optik.klein
                            text: geraet.modelData.pairing ? Sprache.t("Kopple …", "Pairing …") : geraet.beschaeftigt ? "…" : geraet.modelData.connected ? (geraet.modelData.batteryAvailable ? Math.round(geraet.modelData.battery * 100) + " %" : Sprache.t("Verbunden", "Connected")) : geraet.modelData.paired ? Sprache.t("Gekoppelt", "Paired") : ""
                        }
                        Knopf {
                            visible: geraet.modelData.paired
                            flach: true
                            symbol: "delete"
                            symbolGroesse: 16
                            Accessible.name: Sprache.t("Vergessen", "Forget")
                            onGedrueckt: geraet.modelData.forget()
                        }
                    }
                }
            }
        }
    }

    Component {
        id: ton
        ColumnLayout {
            spacing: 6
            Kopf {
                Layout.fillWidth: true
                titel: Sprache.t("Ton", "Sound")
            }
            Repeater {
                model: ScriptModel {
                    values: Ton.ausgaenge
                }
                Knopf {
                    required property var modelData
                    Layout.fillWidth: true
                    aktiv: Ton.ausgang === modelData
                    text: modelData.description || modelData.name
                    onGedrueckt: Ton.nimm(modelData)
                }
            }
            RowLayout {
                visible: Ton.mikroDa
                Layout.fillWidth: true
                Layout.topMargin: 8
                Symbol {
                    name: Ton.mikroStumm ? "mic_off" : "mic"
                }
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Mikrofon", "Microphone")
                }
                Schalter {
                    an: !Ton.mikroStumm
                    name: Sprache.t("Mikrofon", "Microphone")
                    onUmgeschaltet: Ton.mikroUm()
                }
            }
        }
    }
}
