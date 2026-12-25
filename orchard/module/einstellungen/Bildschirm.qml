import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Bildschirm: je Bildschirm Auflösung und Bildwiederholrate (Hyprland), Helligkeit, Nachtlicht.
// Eine neue Auflösung gilt erst nach „Behalten“; ohne Antwort geht es nach 15 s von selbst zurück.
ColumnLayout {
    id: wurzel

    property var monitore: [] // aus hyprctl -j monitors
    readonly property var modi: Einstellungen.wert("bildschirm.modi", ({}))
    // Laufende Probe: { name, vorher } – vorher ist der alte Eintrag oder undefined.
    property var probe: null
    property int rest: 0
    spacing: 4

    function lies() {
        abfrage.running = true;
    }
    Component.onCompleted: lies()
    Process {
        id: abfrage
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const l = JSON.parse(text);
                    wurzel.monitore = Array.isArray(l) ? l : [];
                } catch (e) {
                    wurzel.monitore = [];
                }
            }
        }
    }
    Timer {
        id: nachlesen
        interval: 1500
        onTriggered: wurzel.lies()
    }

    // „1920x1080@60.00Hz“ → { b, h, hz }
    function zerlege(m) {
        const t = /^(\d+)x(\d+)@([\d.]+)/.exec(String(m));
        return t ? { b: parseInt(t[1]), h: parseInt(t[2]), hz: parseFloat(t[3]) } : null;
    }
    function aufloesungen(mon) {
        const g = {};
        for (const m of mon.availableModes ?? []) {
            const z = zerlege(m);
            if (z)
                g[z.b + "x" + z.h] = z;
        }
        return Object.values(g).sort((a, b) => b.b * b.h - a.b * a.h);
    }
    function raten(mon, b, h) {
        const r = [];
        for (const m of mon.availableModes ?? []) {
            const z = zerlege(m);
            if (z && z.b === b && z.h === h && r.indexOf(z.hz) < 0)
                r.push(z.hz);
        }
        return r.sort((x, y) => y - x);
    }
    function setze(name, modus) {
        const alt = wurzel.modi[name];
        const neu = Object.assign({}, wurzel.modi);
        if (modus === "")
            delete neu[name];
        else
            neu[name] = modus;
        if (!wurzel.probe)
            wurzel.probe = { name: name, vorher: alt };
        wurzel.rest = 15;
        Einstellungen.setze("bildschirm.modi", neu);
        nachlesen.restart();
    }
    function behalte() {
        wurzel.probe = null;
    }
    function zurueck() {
        const p = wurzel.probe;
        wurzel.probe = null;
        if (!p)
            return;
        const neu = Object.assign({}, wurzel.modi);
        if (p.vorher === undefined)
            delete neu[p.name];
        else
            neu[p.name] = p.vorher;
        Einstellungen.setze("bildschirm.modi", neu);
        nachlesen.restart();
    }
    Timer {
        running: wurzel.probe !== null
        interval: 1000
        repeat: true
        onTriggered: {
            wurzel.rest--;
            if (wurzel.rest <= 0)
                wurzel.zurueck();
        }
    }

    // Probe läuft: deutlich fragen.
    Rectangle {
        visible: wurzel.probe !== null
        Layout.fillWidth: true
        implicitHeight: probeZeile.implicitHeight + 20
        radius: Math.max(8, Optik.kartenRundung - 6)
        color: Qt.alpha(Optik.akzent, 0.14)
        border.width: 1
        border.color: Optik.akzent
        RowLayout {
            id: probeZeile
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10
            Schrift {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: Sprache.t("Neue Anzeige behalten? Sonst geht es in " + wurzel.rest + " s zurück.", "Keep the new display mode? Otherwise reverting in " + wurzel.rest + " s.")
            }
            Knopf {
                text: Sprache.t("Zurück", "Revert")
                onGedrueckt: wurzel.zurueck()
            }
            Knopf {
                aktiv: true
                text: Sprache.t("Behalten", "Keep")
                onGedrueckt: wurzel.behalte()
            }
        }
    }

    // Ohne Hyprland (oder bevor es antwortet): wenigstens zeigen, was Quickshell weiß.
    Repeater {
        model: wurzel.monitore.length === 0 ? Quickshell.screens : []
        Zeile {
            required property var modelData
            symbol: "desktop_windows"
            titel: modelData.model && modelData.model !== "Unknown" ? modelData.model : modelData.name
            zeile: modelData.name + " · " + Math.round(modelData.width * modelData.devicePixelRatio) + " × " + Math.round(modelData.height * modelData.devicePixelRatio) + " · " + Sprache.t("Auflösung wählen geht unter Hyprland.", "Choosing a resolution works under Hyprland.")
        }
    }

    Repeater {
        model: wurzel.monitore
        ColumnLayout {
            id: mon
            required property var modelData
            readonly property var m: modelData
            readonly property var liste: wurzel.aufloesungen(m)
            readonly property string eigen: wurzel.modi[m.name] ?? ""
            Layout.fillWidth: true
            spacing: 6
            Zeile {
                symbol: mon.m.name.startsWith("eDP") || mon.m.name.startsWith("LVDS") ? "laptop" : "desktop_windows"
                an: true
                titel: [mon.m.make, mon.m.model].filter(t => t && t !== "Unknown").join(" ") || mon.m.name
                zeile: mon.m.name + " · " + mon.m.width + " × " + mon.m.height + " · " + Number(mon.m.refreshRate).toLocaleString(Sprache.gebiet, "f", 0) + " Hz" + (mon.m.scale !== 1 ? " · " + Math.round(mon.m.scale * 100) + " %" : "")
            }
            Schrift {
                Layout.leftMargin: 44
                leise: true
                groesse: Optik.klein
                text: Sprache.t("Auflösung", "Resolution")
            }
            Flow {
                Layout.fillWidth: true
                Layout.leftMargin: 44
                spacing: 6
                Knopf {
                    text: Sprache.t("Automatisch", "Automatic")
                    aktiv: mon.eigen === ""
                    onGedrueckt: if (mon.eigen !== "")
                        wurzel.setze(mon.m.name, "")
                }
                Repeater {
                    model: mon.liste.slice(0, 10)
                    Knopf {
                        required property var modelData
                        text: modelData.b + " × " + modelData.h
                        aktiv: mon.eigen !== "" && mon.m.width === modelData.b && mon.m.height === modelData.h
                        onGedrueckt: {
                            const r = wurzel.raten(mon.m, modelData.b, modelData.h);
                            wurzel.setze(mon.m.name, modelData.b + "x" + modelData.h + "@" + r[0].toFixed(2));
                        }
                    }
                }
            }
            Schrift {
                Layout.leftMargin: 44
                visible: hz.count > 1
                leise: true
                groesse: Optik.klein
                text: Sprache.t("Bildwiederholrate", "Refresh rate")
            }
            Flow {
                Layout.fillWidth: true
                Layout.leftMargin: 44
                visible: hz.count > 1
                spacing: 6
                Repeater {
                    id: hz
                    model: wurzel.raten(mon.m, mon.m.width, mon.m.height)
                    Knopf {
                        required property real modelData
                        text: modelData.toLocaleString(Sprache.gebiet, "f", modelData % 1 > 0.05 && modelData % 1 < 0.95 ? 2 : 0) + " Hz"
                        aktiv: Math.abs(mon.m.refreshRate - modelData) < 0.05
                        onGedrueckt: wurzel.setze(mon.m.name, mon.m.width + "x" + mon.m.height + "@" + modelData.toFixed(2))
                    }
                }
            }
        }
    }

    Ueberschrift {
        visible: Helligkeit.da || Energie.nachtDa
        text: Sprache.t("Licht", "Light")
    }
    RowLayout {
        visible: Helligkeit.da
        Layout.fillWidth: true
        spacing: 12
        Zeile {
            Layout.fillWidth: false
            Layout.preferredWidth: 200
            symbol: "light_mode"
            titel: Sprache.t("Helligkeit", "Brightness")
        }
        Schieber {
            Layout.fillWidth: true
            name: Sprache.t("Helligkeit", "Brightness")
            wert: Helligkeit.wert
            schritt: 0.05
            onBewegt: v => Helligkeit.setze(v)
        }
        Schrift {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            leise: true
            font.features: ({ tnum: 1 })
            text: Math.round(Helligkeit.wert * 100) + " %"
        }
    }
    Zeile {
        visible: Energie.nachtDa
        symbol: "nightlight"
        an: Energie.nacht
        titel: Sprache.t("Nachtlicht", "Night light")
        zeile: Sprache.t("Wärmere Farben schonen abends die Augen. Die Farbe stellst du unten ein.", "Warmer colours are easier on the eyes in the evening. Set the colour below.")
        Schalter {
            an: Energie.nacht
            name: Sprache.t("Nachtlicht", "Night light")
            onUmgeschaltet: neu => Energie.nacht = neu
        }
    }
}
