import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.dienste
import qs.bausteine

// Bildschirmsperre über das Wayland-Protokoll: Stürzt die Shell ab, bleibt der Bildschirm gesperrt.
// Eine Marke auf der Platte sorgt dafür, dass die neu gestartete Shell sofort wieder sperrt.
Scope {
    id: wurzel

    property string eingabe: ""
    property string meldung: ""
    property bool prueft: pam.active
    property string hinweis: "" // was das System dazu sagt, etwa „Konto gesperrt, noch 9 Minuten“
    property bool gehtAuf: false // Passwort stimmt, die Ansicht blendet aus, dann wird freigegeben
    signal falsch

    // Rechnerstart + Anmeldung: Gilt auch noch, wenn Hyprland abstürzt und neu startet, aber nicht
    // nach einem Neustart des Rechners – da hat man sich gerade erst angemeldet.
    readonly property string sitzung: (start.text() || "").trim() + " " + (Quickshell.env("XDG_SESSION_ID") || Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
    FileView {
        id: start
        path: "/proc/sys/kernel/random/boot_id"
        blockLoading: true
    }

    // Anpassen (SperreAnpassen.qml): nur aus der entsperrten Sitzung. Es ist keine Sperre, nur eine Fläche darüber;
    // beim Sperren geht es sofort zu, und die echte Sperre unten bleibt, wie sie ist.
    property bool anpassen: false
    function oeffneAnpassen() {
        if (sperre.locked || Flaechen.gesperrt)
            return false;
        Flaechen.schliesse();
        anpassen = true;
        return true;
    }
    LazyLoader {
        active: wurzel.anpassen && !sperre.locked && !Flaechen.gesperrt
        SperreAnpassen {
            onFertig: wurzel.anpassen = false
        }
    }

    function sperren() {
        anpassen = false;
        if (sperre.locked || !Einstellungen.wert("sperre.an", true))
            return;
        eingabe = "";
        meldung = "";
        gehtAuf = false;
        Flaechen.schliesse();
        // Der Passwort-Tresor geht mit dem Bildschirm zu (läuft die App nicht, passiert nichts).
        if (Einstellungen.wert("passwoerter.mitBildschirm", true))
            Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("passwoerter.qml"), "ipc", "call", "passwoerter", "sperren"]);
        marke.setText(sitzung);
        sperre.locked = true;
        Flaechen.gesperrt = true;
        Klang.spiele("sperren");
    }
    function freigeben() {
        marke.setText("");
        sperre.locked = false;
        Flaechen.gesperrt = false;
        gehtAuf = false;
    }
    // Erst nach erfolgreicher Prüfung: kurze Ausblende-Bewegung, dann frei.
    Timer {
        id: ausblenden
        interval: Einstellungen.wert("sperre.animation", "zoom") === "aus" ? 1 : 400
        onTriggered: wurzel.freigeben()
    }
    function pruefe() {
        if (pam.active || eingabe === "" || gehtAuf)
            return;
        meldung = "";
        hinweis = "";
        if (!pam.start())
            meldung = Sprache.t("Anmeldung nicht möglich.", "Cannot check the password.");
    }

    FileView {
        id: marke
        path: Einstellungen.zustandOrdner + "/gesperrt"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: {
            const t = (text() || "").trim();
            if (t !== "" && t === wurzel.sitzung) {
                sperre.locked = true;
                Flaechen.gesperrt = true;
            }
        }
    }
    Connections {
        target: Energie
        function onSperreGewuenscht() {
            wurzel.sperren();
        }
    }
    // Nicht per Binding: Das Entsperren kam darüber nicht an, und Leiste, Ränder und Dienste
    // blieben danach für immer im Sperrzustand.
    Connections {
        target: sperre
        function onLockedChanged() {
            Flaechen.gesperrt = sperre.locked;
        }
    }
    IpcHandler {
        target: "sperre"
        function sperren(): void {
            wurzel.sperren();
        }
        function gesperrt(): bool {
            return sperre.locked;
        }
        // Bearbeiten-Modus öffnen; gesperrt geht das nicht („gesperrt“).
        function anpassen(): string {
            return wurzel.oeffneAnpassen() ? "ok" : "gesperrt";
        }
        function fertig(): void {
            wurzel.anpassen = false;
        }
    }

    PamContext {
        id: pam
        config: "orchard"
        configDirectory: Quickshell.shellPath("pam")
        onPamMessage: if (responseRequired) {
            respond(wurzel.eingabe);
        } else if (message !== "") {
            wurzel.hinweis = (wurzel.hinweis + " " + message).trim();
        }
        onCompleted: ergebnis => {
            wurzel.eingabe = "";
            if (ergebnis === PamResult.Success) {
                Klang.spiele("entsperrt");
                wurzel.gehtAuf = true;
                ausblenden.restart();
                return;
            }
            wurzel.meldung = wurzel.hinweis !== "" ? wurzel.hinweis : ergebnis === PamResult.MaxTries ? Sprache.t("Zu viele Versuche. Kurz warten.", "Too many tries. Please wait.") : Sprache.t("Falsches Passwort", "Wrong password");
            wurzel.falsch();
        }
    }

    WlSessionLock {
        id: sperre
        WlSessionLockSurface {
            id: flaeche
            color: Optik.grund
            Sperransicht {
                id: bild
                anchors.fill: parent
                eingabe: wurzel.eingabe
                meldung: wurzel.meldung
                beschaeftigt: wurzel.prueft
                entsperrt: wurzel.gehtAuf
                name: Einstellungen.wert("anmeldung.anzeigeName", "") || Quickshell.env("USER") || ""
                onGetippt: t => wurzel.eingabe = t
                onFertig: wurzel.pruefe()
                Connections {
                    target: wurzel
                    function onFalsch() {
                        bild.wackle();
                    }
                }
            }
            // Klingelt ein Wecker oder Timer, liegt sein Hinweis über der Sperre (Stopp geht ohne Entsperren).
            Loader {
                anchors.fill: parent
                active: Wecker.klingelt.length > 0
                source: "../uhr/Klingeln.qml"
            }
        }
    }

    // Nach Zeit sperren, Bildschirm aus, schlafen.
    IdleMonitor {
        readonly property real minuten: Einstellungen.wert("sperre.nachMinuten", 10)
        enabled: minuten > 0 && !Energie.wach
        timeout: Math.max(1, minuten) * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            wurzel.sperren()
    }
    IdleMonitor {
        readonly property real minuten: Einstellungen.wert("energie.bildschirmAusMinuten", 12)
        enabled: minuten > 0 && !Energie.wach
        timeout: Math.max(1, minuten) * 60
        respectInhibitors: true
        onIsIdleChanged: Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"" + (isIdle ? "off" : "on") + "\" })"])
    }
    IdleMonitor {
        readonly property real minuten: Einstellungen.wert("energie.schlafMinuten", 30)
        enabled: minuten > 0 && !Energie.wach && Akku.da && (!Akku.amNetz || !Einstellungen.wert("energie.schlafNurAkku", true))
        timeout: Math.max(1, minuten) * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Energie.tue("schlafen")
    }
    // Vor dem Schlafen (auch beim Zuklappen) sperren: hält den Schlaf kurz auf, bis die Sperre steht.
    Process {
        running: Einstellungen.wert("sperre.beimZuklappen", true)
        command: ["orchard-vor-dem-schlafen"]
        stdout: SplitParser {
            onRead: zeile => {
                if (zeile === "schlaf")
                    wurzel.sperren();
            }
        }
    }
}
