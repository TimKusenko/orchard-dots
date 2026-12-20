import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Alles zu einem Gerät, mit Aktionen. Was etwas verändert, fragt vorher.
Blatt {
    id: wurzel

    property string kennung: ""
    readonly property var g: Infra.geraete.find(x => x.id === kennung) ?? ({})
    readonly property var art: Infra.art(g.art)
    signal aendern(var g)

    function oeffne(id) {
        kennung = id;
        auf();
    }
    function aktion(name) {
        fehler = "";
        Infra.tue(["aktion", kennung, name, "--ja"], null, (ok, l, m) => {
            if (!ok)
                fehler = m;
            else if (name === "wecken")
                Infra.melde(Sprache.t("Wecksignal gesendet. Das Gerät braucht einen Moment.", "Wake-up signal sent. The device needs a moment."), true);
            else if (name === "neustart")
                Infra.melde(Sprache.t("Das Gerät startet neu.", "The device is restarting."), true);
        });
    }
    titel: g.name ?? ""
    zusatz: Sprache.t(art.de, art.en) + (g.host || g.url ? " · " + (g.host || g.url) : "") + (g.geprueft ? Sprache.t(" · geprüft ", " · checked ") + Infra.vor(g.geprueft) : "")

    Hinweis {
        warnt: true
        visible: text !== ""
        text: [wurzel.g.bereit === false ? Sprache.t(wurzel.g.fehler ?? "", wurzel.g.error ?? "") : ""].concat((wurzel.g.warnungen ?? []).filter(w => wurzel.g.bereit || w.regel !== "weg").map(w => Infra.text(w))).filter(t => t !== "").join("\n")
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        visible: (wurzel.g.aktionen ?? []).length > 0
        Knopf {
            visible: (wurzel.g.aktionen ?? []).indexOf("oberflaeche") >= 0
            symbol: "open_in_new"
            text: Sprache.t("Weboberfläche", "Web interface")
            onGedrueckt: wurzel.aktion("oberflaeche")
        }
        Knopf {
            visible: (wurzel.g.aktionen ?? []).indexOf("terminal") >= 0
            symbol: "terminal"
            text: Sprache.t("Terminal", "Terminal")
            onGedrueckt: wurzel.aktion("terminal")
        }
        Knopf {
            visible: (wurzel.g.aktionen ?? []).indexOf("wecken") >= 0
            symbol: "power"
            text: Sprache.t("Aufwecken", "Wake up")
            onGedrueckt: Infra.rueckfrage.frage(Sprache.t("Gerät aufwecken?", "Wake up this device?"), Sprache.t("Ein Wecksignal geht an ", "A wake-up signal is sent to ") + wurzel.g.name + Sprache.t(". Das klappt nur im selben Netz und wenn das Gerät es erlaubt.", ". This only works on the same network and if the device allows it."), Sprache.t("Aufwecken", "Wake up"), false, () => wurzel.aktion("wecken"))
        }
        Knopf {
            visible: (wurzel.g.aktionen ?? []).indexOf("neustart") >= 0
            symbol: "restart_alt"
            text: Sprache.t("Neu starten", "Restart")
            onGedrueckt: Infra.rueckfrage.frage(wurzel.g.name + Sprache.t(" neu starten?", ": restart?"), Sprache.t("Alles, was dort läuft, wird beendet und ist einige Minuten weg. Auf dem Gerät wird ausgeführt: shutdown -r now", "Everything running there is stopped and unavailable for a few minutes. This runs on the device: shutdown -r now"), Sprache.t("Neu starten", "Restart"), true, () => wurzel.aktion("neustart"))
        }
    }
    Karte {
        Layout.fillWidth: true
        implicitHeight: 92
        visible: (Infra.verlauf[wurzel.kennung] ?? []).filter(p => p[1] !== null).length > 1
        Schrift {
            x: 14
            y: 9
            text: Sprache.t(Infra.werte[wurzel.art.kurve]?.[1] ?? "", Infra.werte[wurzel.art.kurve]?.[2] ?? "") + Sprache.t(", letzte 24 Stunden", ", last 24 hours")
            leise: true
            groesse: Optik.klein
        }
        Kurve {
            anchors.fill: parent
            anchors.margins: 12
            anchors.topMargin: 30
            punkte: Infra.verlauf[wurzel.kennung] ?? []
            hoechstens: Infra.werte[wurzel.art.kurve]?.[3] === "%" ? 100 : 0
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: wurzel.width > 560 ? 2 : 1
        columnSpacing: 28
        rowSpacing: 7
        Repeater {
            model: Infra.zeilen(wurzel.g)
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Schrift {
                    text: modelData[0]
                    leise: true
                }
                Schrift {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: modelData[1]
                }
            }
        }
    }
    Schrift {
        visible: gaeste.count > 0
        text: Sprache.t("VMs und Container", "VMs and containers")
        font.weight: Font.DemiBold
    }
    ListView {
        id: gaeste
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(220, contentHeight)
        visible: count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.g.werte?.gaeste ?? []
        delegate: RowLayout {
            required property var modelData
            width: ListView.view.width
            height: 26
            spacing: 9
            Rectangle {
                implicitWidth: 8
                implicitHeight: 8
                radius: 4
                color: modelData.an ? Optik.gut : Optik.leise
            }
            Schrift {
                Layout.fillWidth: true
                text: modelData.name
            }
            Schrift {
                text: (modelData.art === "VM" ? "VM" : "Container") + " · " + (modelData.an ? Sprache.t("läuft", "running") : Sprache.t("aus", "stopped"))
                leise: true
                groesse: Optik.klein
            }
        }
    }
    Schrift {
        Layout.fillWidth: true
        visible: (wurzel.g.werte?.modellnamen ?? []).length > 0
        text: (wurzel.g.werte?.modellnamen ?? []).join(", ")
        wrapMode: Text.Wrap
        maximumLineCount: 6
        leise: true
    }
    fuss: [
        Knopf {
            symbol: "delete"
            text: Sprache.t("Entfernen", "Remove")
            onGedrueckt: Infra.rueckfrage.frage(wurzel.g.name + Sprache.t(" entfernen?", ": remove?"), Sprache.t("Das Gerät wird nicht mehr geprüft, sein gespeicherter Schlüssel und der Verlauf werden gelöscht. Am Gerät selbst ändert sich nichts.", "The device is no longer checked; its stored key and history are deleted. Nothing changes on the device itself."), Sprache.t("Entfernen", "Remove"), true, () => Infra.tue(["loesche", wurzel.kennung], null, (ok, l, m) => {
                    if (ok)
                        wurzel.zu();
                    else
                        wurzel.fehler = m;
                    Infra.lade();
                }))
        },
        Item {
            Layout.fillWidth: true
        },
        Knopf {
            symbol: "edit"
            text: Sprache.t("Bearbeiten", "Edit")
            onGedrueckt: {
                const g = wurzel.g;
                wurzel.zu();
                wurzel.aendern(g);
            }
        },
        Knopf {
            symbol: "refresh"
            enabled: !Infra.prueft
            text: Sprache.t("Prüfen", "Check")
            aktiv: true
            onGedrueckt: Infra.pruefe(wurzel.kennung)
        }
    ]
}
