import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Das eigene Netz: Router und Internet, Geräte im Netz, Adressen, Verbindungen, offene Ports.
// Den Datenverkehr dieses Rechners zeigt der Monitor; hier geht es um das Netz.
Item {
    id: wurzel

    property string teil: "ueberblick"
    property var netz: ({})
    property var latenz: []
    property var eintraege: []
    property var nachbarn: []
    property string fehler: ""
    property string geladen: ""
    property var umbenennen: null

    function oeffne(t) {
        // Erst leeren, dann umschalten: Die Zeilen der einen Art passen nicht zu den Daten der anderen.
        if (geladen !== t)
            eintraege = [];
        teil = t;
        fehler = "";
        if (t === "ueberblick") {
            abfrage.rufe(["orchard-infra", "netz"]);
            zaehler.rufe(["orchard-infra", "nachbarn"]);
            return;
        }
        _hole(t === "nachbarn" ? "nachbarn" : t);
    }
    function _hole(befehl) {
        abfrage.neu = [];
        geladen = teil;
        abfrage.rufe(["orchard-infra", befehl]);
    }
    function merke(macs, name) {
        const o = { macs: macs };
        if (name !== undefined)
            o.name = name;
        Infra.tue(["nachbar"], o, ok => ok && wurzel._hole("nachbarn"));
    }
    onVisibleChanged: if (visible)
        oeffne(teil)
    Component.onCompleted: if (visible)
        oeffne(teil)
    Ruf {
        id: zaehler
        property var neu: []
        onZeile: o => neu.push(o)
        onFertig: code => {
            if (code === 0)
                wurzel.nachbarn = neu;
            neu = [];
        }
    }
    Ruf {
        id: abfrage
        property var neu: []
        onZeile: o => {
            if (wurzel.teil === "ueberblick")
                wurzel.netz = o;
            else
                neu.push(o);
        }
        onFertig: (code, m) => {
            wurzel.fehler = m;
            if (wurzel.teil !== "ueberblick" && code === 0)
                wurzel.eintraege = neu;
            neu = [];
        }
    }
    Ruf {
        id: messung
        property var neu: []
        onZeile: o => neu.push(o)
        onFertig: {
            wurzel.latenz = neu;
            neu = [];
        }
    }

    Kopf {
        // Aktionen stehen rechts neben der Auswahl, damit oben keine leere Zeile bleibt.
        id: kopf
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.verticalCenter: wahl.verticalCenter
        titel: Sprache.t("Netzwerk", "Network")
        Knopf {
            visible: wurzel.teil === "nachbarn" && wurzel.eintraege.some(e => !e.bekannt)
            symbol: "done_all"
            text: Sprache.t("Alle bekannt", "All known")
            onGedrueckt: wurzel.merke(wurzel.eintraege.filter(e => !e.bekannt).map(e => e.mac))
        }
        Knopf {
            visible: wurzel.teil === "nachbarn"
            enabled: !abfrage.laeuft
            symbol: "travel_explore"
            text: abfrage.laeuft ? Sprache.t("Sucht …", "Searching …") : Sprache.t("Netz absuchen", "Scan network")
            onGedrueckt: wurzel._hole("scan")
        }
        Knopf {
            enabled: !abfrage.laeuft
            symbol: "refresh"
            Accessible.name: Sprache.t("Aktualisieren", "Refresh")
            onGedrueckt: wurzel.oeffne(wurzel.teil)
        }
    }
    Auswahl {
        id: wahl
        anchors {
            top: parent.top
            left: parent.left
            right: kopf.left
            leftMargin: 24
            rightMargin: 12
        }
        werte: [["ueberblick", Sprache.t("Überblick", "Overview"), "speed"], ["nachbarn", Sprache.t("Geräte im Netz", "Devices on the network"), "devices"], ["verbindungen", Sprache.t("Verbindungen", "Connections"), "swap_horiz"], ["ports", Sprache.t("Offene Ports", "Open ports"), "door_open"]]
        wert: wurzel.teil
        onGewaehlt: t => wurzel.oeffne(t)
    }
    Item {
        id: flaeche
        anchors {
            top: wahl.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 24
            rightMargin: 12
            topMargin: 14
        }
        Seite {
            anchors.fill: parent
            visible: wurzel.teil === "ueberblick"
            // Auf einen Blick: Router, Internet, Geräte im Netz.
            GridLayout {
                Layout.fillWidth: true
                columns: width > 620 ? 3 : 1
                columnSpacing: 12
                rowSpacing: 12
                uniformCellWidths: true
                Repeater {
                    model: {
                        const m = z => wurzel.latenz.find(x => x.ziel === z);
                        const r = m("router"), i = m("internet"), da = wurzel.nachbarn.filter(n => n.da), neu = wurzel.nachbarn.filter(n => !n.bekannt);
                        const ms = x => x.ms < 1 ? "< 1 ms" : Math.round(x.ms) + " ms";
                        // Gemessen wird nur auf Wunsch (Karte antippen): Es gehen Signale ins Internet.
                        const offen = messung.laeuft ? "" : Sprache.t("Antippen zum Messen", "Tap to measure");
                        return [
                            { symbol: "router", titel: Sprache.t("Router", "Router"), wert: r ? (r.ms === null ? Sprache.t("Antwortet nicht", "No answer") : ms(r)) : messung.laeuft ? "…" : "–", unten: r ? "" : offen, leise: true, gut: r ? r.ms !== null && r.verlust === 0 : null, teil: "messen" },
                            { symbol: "public", titel: Sprache.t("Internet", "Internet"), wert: i ? (i.ms === null ? Sprache.t("Nicht erreichbar", "Unreachable") : ms(i)) : messung.laeuft ? "…" : "–", unten: i ? "" : offen, leise: true, gut: i ? i.ms !== null && i.verlust === 0 : null, teil: "messen" },
                            { symbol: "devices", titel: Sprache.t("Geräte im Netz", "Devices on the network"), wert: String(da.length), unten: neu.length > 0 ? (neu.length === 1 ? Sprache.t("1 neues", "1 new") : Sprache.t("%1 neue", "%1 new").arg(neu.length)) : "", leise: false, gut: null, teil: "nachbarn" }];
                    }
                    Karte {
                        id: blick
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 96
                        color: blickMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
                        MouseArea {
                            id: blickMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: blick.modelData.teil !== "messen" || !messung.laeuft
                            cursorShape: Qt.PointingHandCursor
                            onClicked: blick.modelData.teil === "messen" ? messung.rufe(["orchard-infra", "latenz"]) : wurzel.oeffne(blick.modelData.teil)
                        }
                        Symbol {
                            id: blickZeichen
                            x: 14
                            y: 14
                            name: blick.modelData.symbol
                            color: Optik.akzent
                        }
                        Schrift {
                            anchors.left: blickZeichen.right
                            anchors.leftMargin: 8
                            anchors.right: blickPunkt.left
                            anchors.verticalCenter: blickZeichen.verticalCenter
                            text: blick.modelData.titel
                            leise: true
                        }
                        Rectangle {
                            id: blickPunkt
                            anchors.right: parent.right
                            anchors.rightMargin: 15
                            anchors.verticalCenter: blickZeichen.verticalCenter
                            visible: blick.modelData.gut !== null
                            width: 9
                            height: 9
                            radius: 4.5
                            color: blick.modelData.gut ? Optik.gut : Optik.warnung
                        }
                        Row {
                            x: 14
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            spacing: 8
                            Schrift {
                                text: blick.modelData.wert
                                groesse: Optik.gross + 8
                                font.weight: Font.DemiBold
                            }
                            Schrift {
                                anchors.baseline: parent.children[0].baseline
                                visible: text !== ""
                                text: blick.modelData.unten ?? ""
                                color: blick.modelData.leise ? Optik.leise : Optik.warnung
                                groesse: Optik.klein
                            }
                        }
                    }
                }
            }
            Karte {
                Layout.fillWidth: true
                implicitHeight: erreich.implicitHeight + 26
                ColumnLayout {
                    id: erreich
                    x: 14
                    y: 13
                    width: parent.width - 28
                    spacing: 8
                    RowLayout {
                        Schrift {
                            Layout.fillWidth: true
                            text: Sprache.t("Erreichbarkeit im Einzelnen", "Reachability in detail")
                            font.weight: Font.DemiBold
                        }
                        Knopf {
                            text: messung.laeuft ? Sprache.t("Misst …", "Measuring …") : Sprache.t("Jetzt messen", "Measure now")
                            enabled: !messung.laeuft
                            onGedrueckt: messung.rufe(["orchard-infra", "latenz"])
                        }
                    }
                    Schrift {
                        Layout.fillWidth: true
                        visible: wurzel.latenz.length === 0
                        text: Sprache.t("Schickt fünf kurze Signale an deinen Router und an ", "Sends five short signals to your router and to ") + Einstellungen.wert("infrastruktur.internetZiel", "ping.archlinux.org") + "."
                        wrapMode: Text.Wrap
                        leise: true
                    }
                    Repeater {
                        model: wurzel.latenz
                        RowLayout {
                            required property var modelData
                            spacing: 9
                            Symbol {
                                name: modelData.ms === null ? "cancel" : "check_circle"
                                color: modelData.ms === null || modelData.verlust > 0 ? Optik.warnung : Optik.gut
                            }
                            Schrift {
                                text: modelData.ziel === "router" ? Sprache.t("Router", "Router") : Sprache.t("Internet", "Internet")
                            }
                            Schrift {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                leise: true
                                text: modelData.ms === null ? Sprache.t(modelData.hinweis, modelData.note) : modelData.ms.toLocaleString(Sprache.gebiet, "f", 1) + " ms" + (modelData.verlust > 0 ? " · " + modelData.verlust + Sprache.t(" % verloren", " % lost") : "") + Sprache.t(" · schwankt um ", " · varies by ") + modelData.schwankung.toLocaleString(Sprache.gebiet, "f", 1) + " ms"
                            }
                        }
                    }
                }
            }
            Karte {
                Layout.fillWidth: true
                visible: (wurzel.netz.schnittstellen ?? []).length > 0
                implicitHeight: adressen.implicitHeight + 26
                ColumnLayout {
                    id: adressen
                    x: 14
                    y: 13
                    width: parent.width - 28
                    spacing: 7
                    Schrift {
                        text: Sprache.t("Deine Verbindung", "Your connection")
                        font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: {
                            const n = wurzel.netz, l = [], art = { wlan: Sprache.t("WLAN", "Wi-Fi"), kabel: Sprache.t("Kabel", "Cable"), vpn: "VPN" };
                            for (const s of n.schnittstellen ?? []) {
                                l.push([(art[s.art] ?? s.art) + " (" + s.name + ")", s.ipv4 ? s.ipv4 + "/" + s.praefix : s.ipv6.length > 0 ? s.ipv6[0] : Sprache.t("keine Adresse", "no address")]);
                                if (s.ipv4 && s.ipv6.length > 0)
                                    l.push(["IPv6", s.ipv6[0]]);
                            }
                            if (n.router)
                                l.push([Sprache.t("Router", "Router"), n.router]);
                            if ((n.dns ?? []).length > 0)
                                l.push([Sprache.t("Namensauflösung (DNS)", "Name resolution (DNS)"), n.dns.join(", ")]);
                            if (n.wlan?.name) {
                                l.push([Sprache.t("WLAN-Netz", "Wi-Fi network"), n.wlan.name + " · " + (n.wlan.schutz || Sprache.t("ungeschützt!", "unprotected!"))]);
                                l.push([Sprache.t("Empfang", "Signal"), n.wlan.signal + " % · " + n.wlan.freq + " · " + n.wlan.rate]);
                            }
                            return l;
                        }
                        RowLayout {
                            required property var modelData
                            Schrift {
                                text: modelData[0]
                                leise: true
                            }
                            Schrift {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideMiddle
                                text: modelData[1]
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 10
                Symbol {
                    name: "monitoring"
                    color: Optik.leise
                }
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Wie viel dieser Rechner gerade sendet und empfängt, zeigt der Monitor.", "How much this computer is sending and receiving right now is shown in the Monitor.")
                    leise: true
                    wrapMode: Text.Wrap
                }
                Knopf {
                    symbol: "open_in_new"
                    text: Sprache.t("Monitor öffnen", "Open Monitor")
                    onGedrueckt: Quickshell.execDetached(["orchard-app", "monitor", "leistung"])
                }
            }
        }
        Schrift {
            anchors.centerIn: parent
            width: parent.width - 60
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: text !== "" && wurzel.teil !== "ueberblick"
            leise: wurzel.fehler === ""
            color: wurzel.fehler !== "" ? Optik.warnung : Optik.leise
            text: wurzel.fehler !== "" ? wurzel.fehler : wurzel.eintraege.length > 0 ? "" : abfrage.laeuft ? Sprache.t("Einen Moment …", "One moment …") : wurzel.teil === "verbindungen" ? Sprache.t("Gerade gibt es keine Verbindungen.", "There are no connections right now.") : wurzel.teil === "ports" ? Sprache.t("Dieser Rechner lauscht auf keinem Port.", "This computer is not listening on any port.") : Sprache.t("Noch keine Geräte gesehen. Such das Netz ab.", "No devices seen yet. Scan the network.")
        }
        ListView {
            id: liste
            anchors.fill: parent
            visible: wurzel.teil !== "ueberblick" && wurzel.fehler === ""
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            model: wurzel.eintraege
            header: Schrift {
                width: liste.width - 14
                bottomPadding: 10
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                leise: true
                groesse: Optik.klein
                text: wurzel.teil === "nachbarn" ? Sprache.t("Gesucht wird nur auf Knopfdruck und nur in deinem eigenen Netz. Handys zeigen oft eine wechselnde Adresse und tauchen dann als neu auf.", "Scanning only happens when you press the button, and only on your own network. Phones often use a changing address and then show up as new.") : wurzel.teil === "ports" ? Sprache.t("Über offene Ports nehmen Programme Verbindungen an. „Im Netz“ heißt: Auch andere Geräte können anklopfen, wenn keine Firewall davor ist.", "Programs accept connections through open ports. “On the network” means other devices can knock too, unless a firewall is in the way.") : Sprache.t("Welche Programme gerade mit wem verbunden sind. Verbindungen des Systems erscheinen ohne Namen.", "Which programs are connected to whom right now. Connections of the system appear without a name.")
            }
            delegate: wurzel.teil === "nachbarn" ? nachbar : wurzel.teil === "ports" ? port : verbindung
        }
    }
    component Zeile: Karte {
        id: zeile
        property string symbol: ""
        property string oben: ""
        property string unten: ""
        property bool warnt: false
        default property alias rechts: reihe.data
        width: ListView.view ? ListView.view.width - 14 : 0
        height: 56
        Symbol {
            id: zeichen
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            name: zeile.symbol
            groesse: 20
            color: zeile.warnt ? Optik.warnung : Optik.akzent
        }
        Column {
            anchors {
                left: zeichen.right
                right: reihe.left
                leftMargin: 12
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            spacing: 2
            Schrift {
                width: parent.width
                text: zeile.oben
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                text: zeile.unten
                leise: true
                groesse: Optik.klein
            }
        }
        Row {
            id: reihe
            anchors.right: parent.right
            anchors.rightMargin: 11
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
        }
    }
    Component {
        id: nachbar
        Zeile {
            id: n
            required property var modelData
            symbol: modelData.router ? "router" : modelData.wechselnd ? "smartphone" : "devices"
            warnt: !modelData.bekannt
            opacity: modelData.da ? 1 : 0.55
            oben: modelData.name || (modelData.router ? Sprache.t("Router", "Router") : modelData.rechnername || modelData.ip || modelData.ipv6[0] || modelData.mac)
            unten: [modelData.ip || modelData.ipv6[0] || "", modelData.mac, modelData.da ? (modelData.wechselnd ? Sprache.t("wechselnde Adresse", "changing address") : "") : Sprache.t("gerade nicht da", "not here right now")].filter(t => t).join(" · ")
            Schrift {
                visible: !n.modelData.bekannt
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Neu", "New")
                color: Optik.warnung
                font.weight: Font.DemiBold
            }
            Knopf {
                visible: !n.modelData.bekannt
                symbol: "check"
                text: Sprache.t("Kenne ich", "I know it")
                onGedrueckt: wurzel.merke([n.modelData.mac])
            }
            Knopf {
                symbol: "edit"
                flach: true
                Accessible.name: Sprache.t("Name vergeben", "Give a name")
                onGedrueckt: {
                    wurzel.umbenennen = n.modelData;
                    namensfeld.text = n.modelData.name ?? "";
                    namensblatt.auf();
                    namensfeld.feld.forceActiveFocus();
                }
            }
        }
    }
    Component {
        id: port
        Zeile {
            id: p
            required property var modelData
            symbol: modelData.offen ? "public" : "lock"
            warnt: false
            oben: modelData.port + "/" + modelData.proto + (modelData.de ? " · " + Sprache.t(modelData.de, modelData.en) : "")
            unten: modelData.programm || Sprache.t("Systemdienst oder anderer Benutzer", "System service or another user")
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: p.modelData.offen ? Sprache.t("Im Netz", "On the network") : Sprache.t("Nur dieser Rechner", "This computer only")
                color: p.modelData.offen ? Optik.text : Optik.leise
                groesse: Optik.klein
            }
        }
    }
    Component {
        id: verbindung
        Zeile {
            id: v
            required property var modelData
            symbol: "swap_horiz"
            oben: modelData.programm || Sprache.t("System", "System")
            unten: modelData.ziele.join(", ")
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: v.modelData.anzahl
                leise: true
            }
        }
    }
    Blatt {
        id: namensblatt
        breite: 420
        titel: Sprache.t("Name vergeben", "Give a name")
        zusatz: wurzel.umbenennen ? [wurzel.umbenennen.ip, wurzel.umbenennen.mac].filter(t => t).join(" · ") : ""
        function speichere() {
            wurzel.merke([wurzel.umbenennen.mac], namensfeld.text);
            zu();
        }
        Feld {
            id: namensfeld
            titel: Sprache.t("Name", "Name")
            hinweis: Sprache.t("z. B. Fernseher", "e.g. TV")
            onAngenommen: namensblatt.speichere()
        }
        fuss: [
            Item {
                Layout.fillWidth: true
            },
            Knopf {
                text: Sprache.t("Speichern", "Save")
                aktiv: true
                onGedrueckt: namensblatt.speichere()
            }
        ]
    }
}
