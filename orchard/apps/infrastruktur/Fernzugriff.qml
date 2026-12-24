import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Zwei Richtungen: zu anderen Rechnern (ssh, aus ~/.ssh/config) und den eigenen Bildschirm teilen
// (geht nur auf Knopfdruck an und von selbst wieder aus).
Item {
    id: wurzel

    property string teil: "ssh"
    property var ziele: []
    property bool zieleGeladen: false
    // Erst die Liste (sofort), dann mit Prüfung (bis 4 s): Die Karten stehen gleich da, nur die Punkte kommen nach.
    function ladeZiele(pruefen) {
        if (ziele.length === 0)
            sshAbfrage.rufe(["orchard-infra", "ssh-ziele"]);
        if (pruefen)
            sshAbfrage.rufe(["orchard-infra", "ssh-ziele", "--pruefe"]);
    }

    property var stand: ({})
    property string adresse: ""
    property string passwort: ""
    property bool sichtbar: false
    property real jetzt: Date.now() / 1000
    readonly property bool an: stand.an === true
    readonly property var adressen: stand.adressen ?? []
    readonly property var gewaehlt: adressen.find(a => a.adresse === adresse) ?? adressen[0] ?? ({})
    readonly property int minuten: Einstellungen.wert("fernzugriff.minuten", 30)
    readonly property bool steuern: Einstellungen.wert("fernzugriff.steuern", true)

    function lade() {
        if (!abfrage.laeuft)
            abfrage.rufe(["orchard-infra", "fern"]);
    }
    function schalteEin() {
        const los = ja => schalter.rufe(["orchard-infra", "fern-an", gewaehlt.adresse, String(minuten), steuern ? "1" : "0"].concat(ja ? ["--ja"] : []));
        if (gewaehlt.art === "netz")
            Infra.rueckfrage.frage(Sprache.t("Im ganzen Netz erreichbar machen?", "Make it reachable on the whole network?"), Sprache.t("Jedes Gerät in diesem WLAN oder Netzwerk kann dann anklopfen. Ohne Passwort kommt niemand hinein und die Verbindung ist verschlüsselt, trotzdem: nur zu Hause, nie in einem fremden WLAN. Sicherer ist ein VPN.", "Every device on this Wi-Fi or network can then knock. Nobody gets in without the password and the connection is encrypted, but still: only at home, never on someone else's Wi-Fi. A VPN is safer."), Sprache.t("Trotzdem einschalten", "Turn on anyway"), true, () => los(true));
        else
            los(false);
    }
    onVisibleChanged: if (visible) {
        lade();
        ladeZiele(true);
    } else
        sichtbar = false
    Component.onCompleted: if (visible) {
        lade();
        ladeZiele(true);
    }
    Ruf {
        id: sshAbfrage
        property var neu: []
        reihe: true
        onZeile: o => neu.push(o)
        onFertig: (code, m) => {
            if (code === 0)
                wurzel.ziele = neu;
            else
                Infra.melde(m);
            wurzel.zieleGeladen = true;
            neu = [];
        }
    }
    onAnChanged: {
        passwort = "";
        sichtbar = false;
        if (an)
            Infra.tue(["fern-passwort"], null, (ok, l, m) => ok ? wurzel.passwort = l[0].passwort : Infra.melde(m));
    }
    Timer {
        interval: 5000
        running: wurzel.visible && wurzel.an
        repeat: true
        onTriggered: {
            wurzel.jetzt = Date.now() / 1000;
            wurzel.lade();
        }
    }
    Ruf {
        id: abfrage
        onZeile: o => {
            wurzel.jetzt = Date.now() / 1000;
            wurzel.stand = o;
        }
        onFertig: (code, m) => {
            if (code !== 0)
                Infra.melde(m);
        }
    }
    Ruf {
        id: schalter
        onFertig: (code, m) => {
            if (code !== 0)
                Infra.melde(m);
            wurzel.lade();
        }
    }
    Kopf {
        id: kopf
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.verticalCenter: wahlTeil.verticalCenter
        titel: Sprache.t("Fernzugriff", "Remote access")
        Knopf {
            visible: wurzel.teil === "ssh" && wurzel.ziele.length > 0
            enabled: !sshAbfrage.laeuft
            symbol: "refresh"
            text: sshAbfrage.laeuft ? Sprache.t("Prüft …", "Checking …") : Sprache.t("Erreichbarkeit prüfen", "Check reachability")
            onGedrueckt: wurzel.ladeZiele(true)
        }
    }
    Auswahl {
        id: wahlTeil
        anchors {
            top: parent.top
            left: parent.left
            right: kopf.left
            leftMargin: 24
            rightMargin: 12
        }
        werte: [["ssh", Sprache.t("Andere Rechner", "Other computers"), "terminal"], ["bildschirm", Sprache.t("Diesen Bildschirm teilen", "Share this screen"), "cast"]]
        wert: wurzel.teil
        onGewaehlt: t => wurzel.teil = t
    }
    // Andere Rechner: jede Verbindung aus ~/.ssh/config als Karte.
    GridView {
        id: sshGitter
        visible: wurzel.teil === "ssh" && wurzel.ziele.length > 0
        anchors {
            top: wahlTeil.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 12
        }
        readonly property int spalten: Math.max(1, Math.floor(width / 260))
        cellWidth: Math.floor(width / spalten)
        cellHeight: 146 + Math.max(0, Optik.gross - 13) * 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: wurzel.ziele
        header: Schrift {
            width: sshGitter.width - 14
            bottomPadding: 12
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Aus deiner ssh-Konfiguration (~/.ssh/config). „Verbinden“ öffnet ein Terminal; geprüft wird nur, ob der Rechner antwortet, angemeldet wird dabei nicht.", "From your ssh configuration (~/.ssh/config). “Connect” opens a terminal; the check only sees whether the computer answers, it does not log in.")
        }
        delegate: Item {
            id: zelle
            required property var modelData
            readonly property var ziel: modelData
            readonly property color ton: ziel.da === true ? Optik.gut : ziel.da === false ? Optik.warnung : Optik.leise
            width: sshGitter.cellWidth
            height: sshGitter.cellHeight
            Karte {
                anchors.fill: parent
                anchors.rightMargin: 12
                anchors.bottomMargin: 12
                Symbol {
                    id: zeichen
                    x: 14
                    y: 14
                    name: zelle.ziel.sprung ? "alt_route" : "terminal"
                    groesse: 22
                    color: Optik.akzent
                }
                Schrift {
                    anchors {
                        left: zeichen.right
                        right: lampe.left
                        leftMargin: 10
                        rightMargin: 8
                        verticalCenter: zeichen.verticalCenter
                    }
                    text: zelle.ziel.name
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    id: lampe
                    anchors.right: parent.right
                    anchors.rightMargin: 15
                    anchors.verticalCenter: zeichen.verticalCenter
                    width: 9
                    height: 9
                    radius: 4.5
                    color: zelle.ton
                }
                Column {
                    x: 14
                    y: 46
                    width: parent.width - 28
                    spacing: 3
                    Schrift {
                        width: parent.width
                        text: (zelle.ziel.benutzer ? zelle.ziel.benutzer + "@" : "") + zelle.ziel.adresse + (zelle.ziel.port !== 22 ? ":" + zelle.ziel.port : "")
                        leise: true
                        groesse: Optik.klein
                        elide: Text.ElideMiddle
                    }
                    Schrift {
                        width: parent.width
                        groesse: Optik.klein
                        color: zelle.ziel.da === false ? Optik.warnung : Optik.leise
                        text: zelle.ziel.sprung ? Sprache.t("Über einen Sprungrechner", "Through a jump host") : zelle.ziel.da === true ? Sprache.t("Antwortet", "Answers") + " · " + (zelle.ziel.ms < 1 ? "< 1" : Math.round(zelle.ziel.ms)) + " ms" : zelle.ziel.da === false ? Sprache.t("Antwortet gerade nicht", "Not answering right now") : sshAbfrage.laeuft ? Sprache.t("Wird geprüft …", "Checking …") : Sprache.t("Nicht geprüft", "Not checked")
                    }
                }
                Row {
                    x: 14
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    spacing: 6
                    Knopf {
                        symbol: "login"
                        text: Sprache.t("Verbinden", "Connect")
                        aktiv: true
                        onGedrueckt: Infra.tue(["ssh-verbinde", zelle.ziel.name])
                    }
                    Knopf {
                        visible: Infra.an && zelle.ziel.geraet === "" && !zelle.ziel.sprung
                        symbol: "monitor_heart"
                        flach: true
                        text: sshGitter.cellWidth >= 330 ? Sprache.t("Im Blick behalten", "Keep an eye on") : ""
                        Accessible.name: Sprache.t("Im Blick behalten", "Keep an eye on")
                        onGedrueckt: Infra.neuesGeraet("ssh", { name: zelle.ziel.name, host: zelle.ziel.name })
                    }
                    Knopf {
                        visible: zelle.ziel.geraet !== ""
                        symbol: "dns"
                        flach: true
                        text: sshGitter.cellWidth >= 300 ? Sprache.t("Zum Gerät", "To the device") : ""
                        Accessible.name: Sprache.t("Zum Gerät", "To the device")
                        onGedrueckt: Infra.zeigeGeraet(zelle.ziel.geraet)
                    }
                }
            }
        }
    }
    Leer {
        anchors.centerIn: parent
        visible: wurzel.teil === "ssh" && wurzel.zieleGeladen && wurzel.ziele.length === 0
        symbol: "terminal"
        titel: Sprache.t("Noch keine ssh-Verbindungen", "No ssh connections yet")
        text: Sprache.t("Trag Rechner in ~/.ssh/config ein, zum Beispiel „Host server“ mit „HostName“ und „User“. Sie erscheinen dann hier als Karten.", "Add computers to ~/.ssh/config, for example “Host server” with “HostName” and “User”. They then show up here as cards.")
        knopf: Sprache.t("Erneut lesen", "Read again")
        knopfSymbol: "refresh"
        onGedrueckt: wurzel.ladeZiele(true)
    }
    Seite {
        visible: wurzel.teil === "bildschirm"
        anchors {
            top: wahlTeil.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 12
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Den Bildschirm dieses Laptops auf Handy oder Tablet sehen und bedienen.", "See and control this laptop's screen on your phone or tablet.")
            leise: true
            wrapMode: Text.Wrap
        }
        Hinweis {
            visible: wurzel.stand.fehlt === true
            warnt: true
            text: Sprache.t("Dafür fehlt das Programm wayvnc. Installieren: sudo pacman -S wayvnc", "This needs the program wayvnc. Install it: sudo pacman -S wayvnc")
        }
        // Eingeschaltet: alles, was man am anderen Gerät eintippen muss.
        Karte {
            visible: wurzel.an
            Layout.fillWidth: true
            implicitHeight: aktiv.implicitHeight + 32
            border.width: 2
            border.color: Optik.warnung
            ColumnLayout {
                id: aktiv
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                RowLayout {
                    spacing: 12
                    Symbol {
                        name: "cast_connected"
                        groesse: 28
                        color: Optik.warnung
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Schrift {
                            Layout.fillWidth: true
                            text: Sprache.t("Der Fernzugriff ist an", "Remote access is on")
                            groesse: Optik.gross + 4
                            font.weight: Font.Bold
                        }
                        Schrift {
                            Layout.fillWidth: true
                            leise: true
                            text: (wurzel.stand.verbunden > 0 ? wurzel.stand.verbunden + Sprache.t(wurzel.stand.verbunden === 1 ? " Gerät verbunden" : " Geräte verbunden", wurzel.stand.verbunden === 1 ? " device connected" : " devices connected") : Sprache.t("Noch niemand verbunden", "Nobody connected yet")) + Sprache.t(" · geht von selbst aus in ", " · turns itself off in ") + Math.max(1, Math.ceil(((wurzel.stand.bis ?? 0) - wurzel.jetzt) / 60)) + " min"
                        }
                    }
                    Knopf {
                        symbol: "stop_circle"
                        text: Sprache.t("Ausschalten", "Turn off")
                        farbe: Optik.warnung
                        enabled: !schalter.laeuft
                        onGedrueckt: schalter.rufe(["orchard-infra", "fern-aus"])
                    }
                }
                Repeater {
                    model: [[Sprache.t("Adresse", "Address"), wurzel.stand.adresse ?? ""], [Sprache.t("Port", "Port"), String(wurzel.stand.port ?? "")], [Sprache.t("Benutzer", "User"), "orchard"], [Sprache.t("Passwort", "Password"), wurzel.passwort]]
                    RowLayout {
                        id: zeile
                        required property var modelData
                        required property int index
                        readonly property bool verdeckt: index === 3 && !wurzel.sichtbar
                        Schrift {
                            Layout.preferredWidth: 110
                            text: zeile.modelData[0]
                            leise: true
                        }
                        Schrift {
                            Layout.fillWidth: true
                            text: zeile.verdeckt ? "••••-••••-••••-••••" : zeile.modelData[1]
                            font.family: "JetBrainsMono Nerd Font"
                            groesse: Optik.gross + 2
                        }
                        Knopf {
                            visible: zeile.index === 3
                            symbol: zeile.verdeckt ? "visibility" : "visibility_off"
                            flach: true
                            Accessible.name: zeile.verdeckt ? Sprache.t("Passwort zeigen", "Show password") : Sprache.t("Passwort verbergen", "Hide password")
                            onGedrueckt: wurzel.sichtbar = !wurzel.sichtbar
                        }
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Fragt die App nach dem Zertifikat, vergleiche den Fingerabdruck (SHA-256):", "If the app asks about the certificate, compare the fingerprint (SHA-256):")
                    leise: true
                    groesse: Optik.klein
                    wrapMode: Text.Wrap
                }
                Schrift {
                    Layout.fillWidth: true
                    text: (wurzel.stand.fingerabdruck ?? "").toUpperCase().replace(/(..)(?=.)/g, "$1:")
                    font.family: "JetBrainsMono Nerd Font"
                    groesse: Optik.klein
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideNone
                }
            }
        }
        // Ausgeschaltet: wo, wie lange, sehen oder steuern.
        Karte {
            visible: !wurzel.an && wurzel.stand.adressen !== undefined
            Layout.fillWidth: true
            implicitHeight: wahl.implicitHeight + 32
            ColumnLayout {
                id: wahl
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 14
                Schrift {
                    text: Sprache.t("Erreichbar über", "Reachable through")
                    font.weight: Font.DemiBold
                }
                Auswahl {
                    Layout.fillWidth: true
                    werte: wurzel.adressen.map(a => [a.adresse, (a.art === "vpn" ? "VPN" : a.art === "lokal" ? Sprache.t("Nur dieser Rechner", "This computer only") : Sprache.t("Ganzes Netz", "Whole network")) + " · " + a.adresse, a.art === "vpn" ? "vpn_lock" : a.art === "lokal" ? "lock" : "wifi"])
                    wert: wurzel.gewaehlt.adresse
                    onGewaehlt: w => wurzel.adresse = w
                }
                Schrift {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: wurzel.gewaehlt.art !== "netz"
                    color: wurzel.gewaehlt.art === "netz" ? Optik.warnung : Optik.leise
                    text: wurzel.gewaehlt.art === "vpn" ? Sprache.t("Nur Geräte in deinem VPN kommen heran. Das ist der sichere Weg, auch von unterwegs.", "Only devices in your VPN can reach it. This is the safe way, also when you are away.") : wurzel.gewaehlt.art === "lokal" ? Sprache.t("Von außen kommt niemand heran, auch dein Handy nicht, außer über einen ssh-Tunnel. Mit einem VPN (WireGuard oder Tailscale) erscheint hier dessen Adresse.", "Nobody outside can reach it, not even your phone, except through an ssh tunnel. With a VPN (WireGuard or Tailscale) its address shows up here.") : Sprache.t("Vorsicht: Jedes Gerät in diesem Netz kann anklopfen. Nur zu Hause benutzen.", "Careful: every device on this network can knock. Use at home only.")
                }
                RowLayout {
                    spacing: 12
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t("Geht aus nach", "Turns off after")
                    }
                    Regler {
                        Layout.preferredWidth: 220
                        Layout.preferredHeight: 22
                        rad: false
                        name: Sprache.t("Geht aus nach", "Turns off after")
                        wert: (wurzel.minuten - 5) / 235
                        schritt: 5 / 235
                        onBewegt: v => {
                            const n = 5 + Math.round(v * 47) * 5;
                            if (n !== wurzel.minuten)
                                Einstellungen.setze("fernzugriff.minuten", n);
                        }
                    }
                    Schrift {
                        Layout.preferredWidth: 62
                        horizontalAlignment: Text.AlignRight
                        text: wurzel.minuten + " min"
                        leise: true
                    }
                }
                RowLayout {
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t("Auch steuern, nicht nur ansehen", "Control it, not just view it")
                    }
                    Schalter {
                        an: wurzel.steuern
                        name: Sprache.t("Auch steuern", "Control")
                        onUmgeschaltet: neu => Einstellungen.setze("fernzugriff.steuern", neu)
                    }
                }
                RowLayout {
                    spacing: 8
                    Knopf {
                        symbol: "cast"
                        text: schalter.laeuft ? Sprache.t("Startet …", "Starting …") : Sprache.t("Einschalten", "Turn on")
                        aktiv: true
                        enabled: !schalter.laeuft && wurzel.stand.fehlt !== true
                        onGedrueckt: wurzel.schalteEin()
                    }
                    Knopf {
                        symbol: "key"
                        text: Sprache.t("Neues Passwort", "New password")
                        onGedrueckt: Infra.rueckfrage.frage(Sprache.t("Neues Passwort erzeugen?", "Create a new password?"), Sprache.t("Geräte, die das alte gespeichert haben, kommen dann nicht mehr hinein.", "Devices that stored the old one can no longer get in."), Sprache.t("Erzeugen", "Create"), false, () => Infra.tue(["fern-passwort", "--neu"], null, (ok, l, m) => Infra.melde(ok ? Sprache.t("Neues Passwort erzeugt. Du siehst es nach dem Einschalten.", "New password created. You see it after turning on.") : m, ok)))
                    }
                }
            }
        }
        Hinweis {
            text: Sprache.t("Am Handy oder Tablet brauchst du eine VNC-App, die verschlüsselte Anmeldung kann (TLS/VeNCrypt oder RSA-AES), zum Beispiel bVNC oder RealVNC Viewer. Bei jeder Verbindung erscheint hier eine Mitteilung.", "On the phone or tablet you need a VNC app with encrypted login (TLS/VeNCrypt or RSA-AES), for example bVNC or RealVNC Viewer. A notification appears here for every connection.")
        }
    }
}
