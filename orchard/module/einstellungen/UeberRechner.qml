import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Über diesen Rechner: Name (änderbar), Gerät, Prozessor, Speicher, Grafik, Bildschirm, System.
ColumnLayout {
    id: wurzel

    property var d: null
    property bool benennt: false
    property string fehler: ""
    spacing: 6

    function lies() {
        abfrage.running = true;
    }
    Component.onCompleted: lies()
    Process {
        id: abfrage
        command: ["orchard-system", "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.d = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: umbenennen
        stdout: StdioCollector {
            onStreamFinished: {
                let ok = false;
                try {
                    ok = JSON.parse(text).ok === true;
                } catch (e) {}
                wurzel.fehler = ok ? "" : Sprache.t("Nicht geändert. Erlaubt: Buchstaben a–z, Ziffern und Bindestrich.", "Not changed. Allowed: letters a–z, digits and hyphens.");
                if (ok)
                    wurzel.benennt = false;
                wurzel.lies();
            }
        }
    }
    function gb(b) {
        return (b / 1e9).toLocaleString(Sprache.gebiet, "f", b >= 1e10 ? 0 : 1) + " GB";
    }
    function dauer(s) {
        const t = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return (t > 0 ? t + Sprache.t(" T. ", " d ") : "") + h + " h " + m + " min";
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 16
        SeitenSymbol {
            groesse: 64
            seite: "ueber"
            farbe: "#4b8b5a"
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Schrift {
                visible: !wurzel.benennt
                text: wurzel.d?.rechner ?? ""
                groesse: Optik.gross + 7
                font.weight: Font.DemiBold
            }
            RowLayout {
                visible: wurzel.benennt
                spacing: 8
                Suchfeld {
                    id: name
                    Layout.preferredWidth: 240
                    symbol: "computer"
                    hinweis: Sprache.t("Name des Rechners", "Computer name")
                    onAngenommen: speichern.gedrueckt()
                }
                Knopf {
                    id: speichern
                    aktiv: true
                    text: Sprache.t("Ändern", "Change")
                    enabled: /^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(name.text) && !umbenennen.running
                    onGedrueckt: {
                        if (!enabled)
                            return;
                        umbenennen.command = ["orchard-system", "rechnername", name.text];
                        umbenennen.running = true;
                    }
                }
                Knopf {
                    text: Sprache.t("Abbrechen", "Cancel")
                    onGedrueckt: wurzel.benennt = false
                }
            }
            Schrift {
                leise: true
                text: [wurzel.d?.hersteller ?? "", wurzel.d?.modell ?? ""].filter(t => t !== "").join(" ") || Sprache.t("Rechner", "Computer")
            }
            Knopf {
                visible: !wurzel.benennt
                flach: true
                symbol: "edit"
                text: Sprache.t("Umbenennen …", "Rename …")
                onGedrueckt: {
                    name.text = wurzel.d?.rechner ?? "";
                    wurzel.fehler = "";
                    wurzel.benennt = true;
                    Qt.callLater(() => name.feld.forceActiveFocus());
                }
            }
            Schrift {
                visible: wurzel.fehler !== ""
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Optik.warnung
                text: wurzel.fehler
            }
        }
    }
    Schrift {
        visible: wurzel.benennt
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        leise: true
        groesse: Optik.klein
        text: Sprache.t("Unter diesem Namen sehen andere Geräte im Netz den Rechner. Das System fragt nach deinem Passwort.", "Other devices on the network see the computer under this name. The system asks for your password.")
    }

    Ueberschrift {
        text: Sprache.t("Ausstattung", "Hardware")
    }
    Repeater {
        model: wurzel.d === null ? [] : [
            ["memory", Sprache.t("Prozessor", "Processor"), [wurzel.d.cpu, wurzel.d.kerne > 0 ? wurzel.d.kerne + Sprache.t(" Kerne", " cores") : ""].filter(x => x).join(" · ") || "–"],
            ["memory_alt", Sprache.t("Arbeitsspeicher", "Memory"), wurzel.d.ram > 0 ? wurzel.gb(wurzel.d.ram) : "–"],
            ["developer_board", Sprache.t("Grafik", "Graphics"), wurzel.d.gpu.join(", ") || "–"],
            ["desktop_windows", Sprache.t("Bildschirm", "Display"), Quickshell.screens.map(s => Math.round(s.width * s.devicePixelRatio) + " × " + Math.round(s.height * s.devicePixelRatio)).join(", ")],
            ["hard_drive", Sprache.t("Speicher", "Storage"), wurzel.d.platte.groesse ? wurzel.gb(wurzel.d.platte.frei) + Sprache.t(" frei von ", " free of ") + wurzel.gb(wurzel.d.platte.groesse) : "–"],
            ["battery_full", Sprache.t("Akku", "Battery"), wurzel.d.akku ? (wurzel.d.akku.gesundheit !== null ? Sprache.t("Zustand ", "Health ") + wurzel.d.akku.gesundheit + " %" : "") + (wurzel.d.akku.zyklen !== null ? " · " + wurzel.d.akku.zyklen + Sprache.t(" Ladezyklen", " cycles") : "") : ""]
        ].filter(z => z[2] !== "")
        Zeile {
            required property var modelData
            symbol: modelData[0]
            titel: modelData[1]
            zeile: modelData[2]
        }
    }
    Ueberschrift {
        text: Sprache.t("Software", "Software")
    }
    Repeater {
        model: wurzel.d === null ? [] : [
            ["deployed_code", Sprache.t("System", "System"), wurzel.d.system || "Linux"],
            ["terminal", "Kernel", wurzel.d.kernel],
            ["eco", "Orchard", wurzel.d.orchard !== "" ? Sprache.t("Stand ", "Version ") + wurzel.d.orchard : Sprache.t("Entwicklerstand", "Development copy")],
            ["timer", Sprache.t("Läuft seit", "Up for"), wurzel.dauer(wurzel.d.laufzeit)]
        ]
        Zeile {
            required property var modelData
            symbol: modelData[0]
            titel: modelData[1]
            zeile: modelData[2]
        }
    }
    Knopf {
        Layout.alignment: Qt.AlignRight
        symbol: "content_copy"
        text: Sprache.t("Angaben kopieren", "Copy details")
        enabled: wurzel.d !== null
        onGedrueckt: Quickshell.clipboardText = [wurzel.d.rechner, wurzel.d.hersteller + " " + wurzel.d.modell, wurzel.d.cpu, wurzel.gb(wurzel.d.ram), wurzel.d.gpu.join(", "), wurzel.d.system, "Kernel " + wurzel.d.kernel, "Orchard " + wurzel.d.orchard].join("\n")
    }
}
