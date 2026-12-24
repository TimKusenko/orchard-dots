//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import qs.dienste
import qs.bausteine
import qs.module.sperre

// Login-Oberfläche für greetd, sieht aus wie die Sperre (Einstellungen → Anmeldung).
ShellRoot {
    id: wurzel

    property var nutzer: []
    property int wer: 0
    property string eingabe: ""
    property string meldung: ""
    property string hinweis: "" // was das System dazu sagt, etwa „Konto gesperrt“
    property bool prueft: false
    readonly property string name: nutzer[wer]?.name ?? ""
    readonly property string marke: Quickshell.env("ORCHARD_LOGIN_MARKE") || "/tmp/orchard-login"
    signal falsch

    function pruefe() {
        if (prueft || name === "" || eingabe === "")
            return;
        meldung = "";
        hinweis = "";
        prueft = true;
        Greetd.createSession(name);
    }
    function gescheitert(text) {
        prueft = false;
        eingabe = "";
        meldung = text;
        falsch();
    }

    FileView {
        path: "/etc/passwd"
        blockLoading: true
        Component.onCompleted: wurzel.nutzer = text().split("\n").map(z => z.split(":")).filter(f => f.length >= 7 && Number(f[2]) >= 1000 && Number(f[2]) < 60000 && !/(nologin|false)$/.test(f[6])).map(f => ({ name: f[0], voll: f[4].split(",")[0] || f[0] }))
    }
    FileView {
        id: letzter
        path: Einstellungen.zustandOrdner + "/letzter"
        blockLoading: true
        blockWrites: true
        printErrors: false
        Component.onCompleted: {
            const i = wurzel.nutzer.findIndex(n => n.name === (text() || "").trim());
            if (i >= 0)
                wurzel.wer = i;
        }
    }
    FileView {
        id: fertig
        path: wurzel.marke + ".fertig"
        blockWrites: true
        printErrors: false
    }

    Connections {
        target: Greetd
        function onAuthMessage(text, istFehler, brauchtAntwort, sichtbar) {
            if (brauchtAntwort)
                Greetd.respond(wurzel.eingabe);
            else if (text !== "")
                wurzel.hinweis = (wurzel.hinweis + " " + text).trim();
        }
        function onAuthFailure(text) {
            wurzel.gescheitert(wurzel.hinweis || Sprache.t("Falsches Passwort", "Wrong password"));
        }
        function onError(text) {
            // Nach einem falschen Passwort beendet greetd die Verbindung; das ist kein neuer Fehler.
            if (wurzel.prueft)
                wurzel.gescheitert(text);
        }
        function onReadyToLaunch() {
            letzter.setText(wurzel.name);
            fertig.setText("1");
            Greetd.launch([Quickshell.env("ORCHARD_SITZUNG") || "start-hyprland"]);
        }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: fenster
            required property var modelData
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-login"
            WlrLayershell.keyboardFocus: modelData === Quickshell.screens[0] ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: Optik.grund
            // Erst melden, wenn wirklich etwas gezeichnet wurde.
            onBackingWindowVisibleChanged: if (backingWindowVisible)
                gezeigt.start()
            Timer {
                id: gezeigt
                interval: 300
                onTriggered: Quickshell.execDetached(["touch", wurzel.marke + ".da"])
            }
            // Dieselbe Ansicht wie die Sperre, mit allen Einstellungen unter „Anmeldung“.
            Sperransicht {
                id: bild
                anchors.fill: parent
                login: true
                name: wurzel.nutzer[wurzel.wer]?.voll ?? ""
                eingabe: wurzel.eingabe
                meldung: wurzel.meldung
                beschaeftigt: wurzel.prueft
                onGetippt: t => wurzel.eingabe = t
                onFertig: wurzel.pruefe()
                Connections {
                    target: wurzel
                    function onFalsch() {
                        bild.wackle();
                    }
                }
                unten: [
                    Knopf {
                        visible: wurzel.nutzer.length > 1
                        flach: true
                        symbol: "group"
                        Accessible.name: Sprache.t("Anderer Benutzer", "Switch user")
                        onGedrueckt: wurzel.wer = (wurzel.wer + 1) % wurzel.nutzer.length
                    },
                    Knopf {
                        flach: true
                        symbol: "bedtime"
                        Accessible.name: Sprache.t("Schlafen", "Sleep")
                        onGedrueckt: Quickshell.execDetached(["systemctl", "suspend"])
                    },
                    Knopf {
                        flach: true
                        symbol: "restart_alt"
                        Accessible.name: Sprache.t("Neustart", "Restart")
                        onGedrueckt: Quickshell.execDetached(["systemctl", "reboot"])
                    },
                    Knopf {
                        flach: true
                        symbol: "power_settings_new"
                        Accessible.name: Sprache.t("Ausschalten", "Shut down")
                        onGedrueckt: Quickshell.execDetached(["systemctl", "poweroff"])
                    }
                ]
            }
        }
    }
}
