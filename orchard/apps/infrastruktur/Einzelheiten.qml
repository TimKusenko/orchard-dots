import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Alles zu einem Gerät: Lage, Schnellzugriffe, Kennzahlen, Verlauf mit wählbarer Spanne, Werte und Ereignisse.
// Was etwas verändert, fragt vorher.
Blatt {
    id: wurzel

    property string kennung: ""
    readonly property var g: Infra.nachId[kennung] ?? ({})
    readonly property var art: Infra.art(g.art)
    readonly property string lage: Infra.lage(g)
    readonly property var aktionen: g.aktionen ?? []
    readonly property int stunden: Number(Einstellungen.wert("infrastruktur.spanne", 24)) || 24
    readonly property var punkte: kennung !== "" ? Infra.punkte(kennung, stunden) : []
    readonly property var zahlen: punkte.filter(p => typeof p[1] === "number").map(p => p[1])
    readonly property string kurvenName: Sprache.t(Infra.werte[art.kurve]?.[1] ?? "", Infra.werte[art.kurve]?.[2] ?? "")
    // Neueste zuerst; bei „wieder erreichbar" steht dabei, wie lange der Ausfall dauerte.
    readonly property var ereignisse: {
        const l = Infra.ereignisse[kennung] ?? [], aus = [];
        for (let i = l.length - 1; i >= 0 && aus.length < 8; i--) {
            let dauer = "";
            if (l[i][1] === "zurueck")
                for (let j = i - 1; j >= 0; j--)
                    if (l[j][1] === "weg") {
                        dauer = Infra.dauer(l[i][0] - l[j][0]);
                        break;
                    }
            aus.push({ zeit: l[i][0], art: l[i][1], text: Sprache.t(l[i][2], l[i][3]), dauer: dauer });
        }
        return aus;
    }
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
    function pausiere(an) {
        fehler = "";
        Infra.tue(["pause", kennung, an ? "1" : "0"], null, (ok, l, m) => {
            if (!ok)
                fehler = m;
            Infra.lade();
            if (ok && !an)
                Infra.pruefe(kennung);
        });
    }
    function zahl(w) {
        return Infra.zeige(art.kurve, Math.round(w * 10) / 10);
    }
    titel: g.name ?? ""
    zusatz: Sprache.t(art.de, art.en) + (g.gruppe ? " · " + g.gruppe : "") + (g.geprueft ? Sprache.t(" · geprüft ", " · checked ") + Infra.vor(g.geprueft) : "")
    breite: 620

    // Lage und Adresse
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Rectangle {
            Layout.preferredWidth: lageText.implicitWidth + 30
            Layout.preferredHeight: 26
            radius: 13
            color: Qt.alpha(Infra.lageFarbe(wurzel.lage), 0.15)
            Rectangle {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: Infra.lageFarbe(wurzel.lage)
            }
            Schrift {
                id: lageText
                x: 23
                anchors.verticalCenter: parent.verticalCenter
                text: Infra.lageText(wurzel.lage)
                font.weight: Font.DemiBold
                color: wurzel.lage === "neu" || wurzel.lage === "pause" ? Optik.leise : Infra.lageFarbe(wurzel.lage)
            }
        }
        Schrift {
            Layout.fillWidth: true
            text: Infra.adresse(wurzel.g)
            stufe: "klein"
        }
        Knopf {
            visible: Infra.adresse(wurzel.g) !== ""
            symbol: "content_copy"
            flach: true
            Accessible.name: Sprache.t("Adresse kopieren", "Copy address")
            onGedrueckt: {
                Quickshell.clipboardText = Infra.adresse(wurzel.g);
                Infra.melde(Sprache.t("Adresse kopiert.", "Address copied."), true);
            }
        }
    }
    Hinweis {
        warnt: true
        visible: text !== ""
        text: [wurzel.g.bereit === false ? Sprache.t(wurzel.g.fehler ?? "", wurzel.g.error ?? "") : ""].concat((wurzel.g.warnungen ?? []).filter(w => wurzel.g.bereit || w.regel !== "weg").map(w => Infra.text(w))).filter(t => t !== "").join("\n")
    }
    // Schnellzugriffe
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Knopf {
            visible: wurzel.aktionen.indexOf("oberflaeche") >= 0
            symbol: "open_in_new"
            text: Sprache.t("Weboberfläche", "Web interface")
            onGedrueckt: wurzel.aktion("oberflaeche")
        }
        Knopf {
            visible: wurzel.aktionen.indexOf("terminal") >= 0
            symbol: "terminal"
            text: Sprache.t("Terminal", "Terminal")
            onGedrueckt: wurzel.aktion("terminal")
        }
        Knopf {
            visible: wurzel.aktionen.indexOf("wecken") >= 0
            symbol: "power"
            text: Sprache.t("Aufwecken", "Wake up")
            onGedrueckt: Infra.rueckfrage.frage(Sprache.t("Gerät aufwecken?", "Wake up this device?"), Sprache.t("Ein Wecksignal geht an ", "A wake-up signal is sent to ") + wurzel.g.name + Sprache.t(". Das klappt nur im selben Netz und wenn das Gerät es erlaubt.", ". This only works on the same network and if the device allows it."), Sprache.t("Aufwecken", "Wake up"), false, () => wurzel.aktion("wecken"))
        }
        Knopf {
            visible: wurzel.aktionen.indexOf("neustart") >= 0
            symbol: "restart_alt"
            text: Sprache.t("Neu starten", "Restart")
            onGedrueckt: Infra.rueckfrage.frage(wurzel.g.name + Sprache.t(" neu starten?", ": restart?"), Sprache.t("Alles, was dort läuft, wird beendet und ist einige Minuten weg. Auf dem Gerät wird ausgeführt: shutdown -r now", "Everything running there is stopped and unavailable for a few minutes. This runs on the device: shutdown -r now"), Sprache.t("Neu starten", "Restart"), true, () => wurzel.aktion("neustart"))
        }
        Knopf {
            symbol: wurzel.lage === "pause" ? "play_arrow" : "pause"
            text: wurzel.lage === "pause" ? Sprache.t("Fortsetzen", "Resume") : Sprache.t("Pausieren", "Pause")
            Accessible.description: Sprache.t("Während der Pause wird das Gerät nicht geprüft und meldet nichts, etwa bei Wartung.", "While paused the device is not checked and sends no notifications, e.g. during maintenance.")
            onGedrueckt: wurzel.pausiere(wurzel.lage !== "pause")
        }
    }
    // Kennzahlen
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Repeater {
            model: [[Sprache.t("Erreichbar", "Uptime"), Infra.prozent(Infra.verfuegbar(wurzel.kennung, wurzel.stunden))], [Sprache.t("Jetzt", "Now"), Infra.haupt(wurzel.g)?.[1] ?? "–"], [Sprache.t("Durchschnitt", "Average"), wurzel.zahlen.length > 0 ? wurzel.zahl(wurzel.zahlen.reduce((a, b) => a + b, 0) / wurzel.zahlen.length) : "–"], [Sprache.t("Höchstwert", "Peak"), wurzel.zahlen.length > 0 ? wurzel.zahl(Math.max(...wurzel.zahlen)) : "–"]]
            Karte {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: kachel.implicitHeight + 20
                ColumnLayout {
                    id: kachel
                    x: 12
                    y: 10
                    width: parent.width - 24
                    spacing: 1
                    Schrift {
                        Layout.fillWidth: true
                        text: modelData[0] + (index !== 1 ? " · " + wurzel.stunden + " h" : "")
                        stufe: "klein"
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: modelData[1]
                        stufe: "ueberschrift"
                    }
                }
            }
        }
    }
    // Verlauf mit wählbarer Spanne; beim Zeigen steht der Wert dabei.
    Karte {
        Layout.fillWidth: true
        implicitHeight: 176
        visible: wurzel.kennung !== "" && art.kurve !== ""
        RowLayout {
            x: 14
            y: 10
            width: parent.width - 28
            Schrift {
                Layout.fillWidth: true
                text: zeiger.punkt ? new Date(zeiger.punkt[0] * 1000).toLocaleTimeString(Sprache.gebiet, "HH:mm") + "  ·  " + wurzel.zahl(zeiger.punkt[1]) : wurzel.kurvenName
                font.weight: Font.DemiBold
            }
            Segmente {
                implicitHeight: 30
                werte: [["1", "1 h", "1 h"], ["6", "6 h", "6 h"], ["24", "24 h", "24 h"]]
                wert: String(wurzel.stunden)
                onGewaehlt: id => Einstellungen.setze("infrastruktur.spanne", Number(id))
            }
        }
        Kurve {
            id: kurve
            anchors.fill: parent
            anchors.margins: 14
            anchors.topMargin: 50
            anchors.bottomMargin: 26
            punkte: wurzel.punkte
            spanne: wurzel.stunden * 3600
            hoechstens: Infra.werte[wurzel.art.kurve]?.[3] === "%" ? 100 : 0
            flaeche: true
            raster: true
            zeiger: zeiger.containsMouse ? zeiger.mouseX : -1
            MouseArea {
                id: zeiger
                anchors.fill: parent
                hoverEnabled: true
                readonly property var punkt: containsMouse ? kurve.naechster(mouseX) : null
            }
            Schrift {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: -2
                visible: kurve.gut.length > 1
                text: wurzel.zahl(kurve.oben)
                stufe: "klein"
            }
            Schrift {
                visible: kurve.gut.length < 2
                anchors.centerIn: parent
                text: Sprache.t("Noch zu wenige Messungen für einen Verlauf.", "Not enough measurements for a history yet.")
                stufe: "klein"
            }
        }
        Schrift {
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: Sprache.t("vor ", "") + wurzel.stunden + Sprache.t(" Std.", " h ago")
            stufe: "klein"
        }
        Schrift {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: Sprache.t("jetzt", "now")
            stufe: "klein"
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
        stufe: "abschnitt"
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
                stufe: "klein"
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
    // Ereignisse: Ausfälle, Warnungen, Pausen – die letzten acht.
    Schrift {
        visible: wurzel.ereignisse.length > 0
        text: Sprache.t("Ereignisse", "Events")
        stufe: "abschnitt"
    }
    Repeater {
        model: wurzel.ereignisse
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 10
            Symbol {
                name: modelData.art === "weg" ? "error" : modelData.art === "warnung" ? "warning" : modelData.art === "pause" ? "pause_circle" : modelData.art === "weiter" ? "play_circle" : "check_circle"
                groesse: 18
                voll: true
                color: modelData.art === "weg" ? Optik.warnung : modelData.art === "warnung" ? Optik.vorsicht : modelData.art === "pause" || modelData.art === "weiter" ? Optik.leise : Optik.gut
            }
            Schrift {
                Layout.fillWidth: true
                text: modelData.text + (modelData.dauer !== "" ? Sprache.t(" – nach ", " – after ") + modelData.dauer : "")
            }
            Schrift {
                text: Infra.vor(modelData.zeit)
                stufe: "klein"
            }
        }
    }
    fuss: [
        Knopf {
            symbol: "delete"
            text: Sprache.t("Entfernen", "Remove")
            onGedrueckt: Infra.rueckfrage.frage(wurzel.g.name + Sprache.t(" entfernen?", ": remove?"), Sprache.t("Das Gerät wird nicht mehr geprüft, sein gespeicherter Schlüssel, Verlauf und Ereignisse werden gelöscht. Am Gerät selbst ändert sich nichts.", "The device is no longer checked; its stored key, history and events are deleted. Nothing changes on the device itself."), Sprache.t("Entfernen", "Remove"), true, () => Infra.tue(["loesche", wurzel.kennung], null, (ok, l, m) => {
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
