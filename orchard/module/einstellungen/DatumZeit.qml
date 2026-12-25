import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Datum und Zeit: Uhrzeit, Zeitabgleich übers Netz, Zeitzone (timedatectl, fragt selbst über polkit).
ColumnLayout {
    id: wurzel

    property var d: ({ zone: "", ntp: false, synchron: false, zonen: [], timedatectl: false })
    property bool waehlt: false
    property date jetzt: new Date()
    spacing: 4

    function lies() {
        abfrage.running = true;
    }
    Component.onCompleted: lies()
    Process {
        id: abfrage
        command: ["orchard-system", "zeit"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.d = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: setzen
        onExited: wurzel.lies()
    }
    function tue(argv) {
        if (setzen.running)
            return;
        setzen.command = ["timedatectl"].concat(argv);
        setzen.running = true;
    }
    Timer {
        running: wurzel.visible
        interval: 1000
        repeat: true
        onTriggered: wurzel.jetzt = new Date()
    }

    Zeile {
        symbol: "schedule"
        an: true
        titel: wurzel.jetzt.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM yyyy · HH:mm:ss" : "dddd, d MMMM yyyy · HH:mm:ss")
        zeile: wurzel.d.zone !== "" ? Sprache.t("Zeitzone ", "Time zone ") + wurzel.d.zone.replace(/_/g, " ") : ""
    }
    Zeile {
        visible: wurzel.d.timedatectl
        symbol: "sync"
        an: wurzel.d.ntp
        titel: Sprache.t("Zeit automatisch stellen", "Set time automatically")
        zeile: wurzel.d.ntp ? (wurzel.d.synchron ? Sprache.t("Mit Zeitservern abgeglichen", "Synchronised with time servers") : Sprache.t("Wartet auf das Netz …", "Waiting for the network …")) : Sprache.t("Aus – die Uhr läuft ohne Abgleich", "Off – the clock runs without synchronisation")
        Schalter {
            enabled: wurzel.d.ntpMoeglich !== false
            an: wurzel.d.ntp
            name: Sprache.t("Zeit automatisch stellen", "Set time automatically")
            onUmgeschaltet: neu => wurzel.tue(["set-ntp", neu ? "true" : "false"])
        }
    }
    Zeile {
        klickbar: true
        symbol: "public"
        titel: Sprache.t("Zeitzone", "Time zone")
        zeile: wurzel.d.zone.replace(/_/g, " ") || Sprache.t("unbekannt", "unknown")
        onGewaehlt: {
            wurzel.waehlt = !wurzel.waehlt;
            if (wurzel.waehlt)
                Qt.callLater(() => zonenSuche.feld.forceActiveFocus());
        }
        Symbol {
            name: wurzel.waehlt ? "expand_less" : "chevron_right"
            color: Optik.leise
        }
    }
    ColumnLayout {
        visible: wurzel.waehlt
        Layout.fillWidth: true
        Layout.leftMargin: 44
        spacing: 2
        Suchfeld {
            id: zonenSuche
            Layout.fillWidth: true
            hinweis: Sprache.t("Stadt suchen, z. B. Berlin", "Search a city, e.g. London")
        }
        Repeater {
            model: {
                const q = zonenSuche.text.trim().toLowerCase().replace(/ /g, "_");
                return q.length < 2 ? [] : wurzel.d.zonen.filter(z => z.toLowerCase().indexOf(q) >= 0).slice(0, 12);
            }
            Zeile {
                required property string modelData
                klickbar: true
                an: modelData === wurzel.d.zone
                titel: modelData.split("/").pop().replace(/_/g, " ")
                zeile: modelData
                onGewaehlt: {
                    wurzel.tue(["set-timezone", modelData]);
                    wurzel.waehlt = false;
                    zonenSuche.text = "";
                }
            }
        }
        Schrift {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Zum Ändern fragt das System nach deinem Passwort. Das Wetter folgt der Zeitzone, wenn dort kein Ort eingetragen ist.", "The system asks for your password to change it. The weather follows the time zone unless a place is set there.")
        }
    }
}
