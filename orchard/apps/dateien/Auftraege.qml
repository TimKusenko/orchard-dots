import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Kopieren, Verschieben, Löschen …: immer eins nach dem anderen, mit Fortschritt und Abbrechen.
// neu({ befehl, auftrag, text, danach(ergebnisse) })
Rectangle {
    id: wurzel

    property var warten: []
    property var jetzt: null
    property var stand: null
    property var _konflikte: []
    property var _probleme: []
    property var _ergebnisse: []
    readonly property bool laeuft: jetzt !== null
    readonly property real anteil: !stand ? 0 : stand.gesamt > 0 ? stand.bytes / stand.gesamt : stand.dateienGesamt > 0 ? stand.dateien / stand.dateienGesamt : 0
    property bool _sichtbar: false
    signal konflikte(var auftrag, var liste)
    signal meldung(string text, bool schlimm)
    signal erledigt

    function neu(a) {
        warten.push(a);
        warten = warten.slice();
        _naechster();
    }
    // Tempo über die letzten Sekunden geglättet, daraus die Restzeit – erst nach 2 s, damit nichts springt.
    property real _t0: 0
    property real _b0: 0
    property real tempo: 0 // Bytes je Sekunde
    function messe(b) {
        const jetzt = Date.now();
        if (_t0 === 0 || b < _b0) {
            _t0 = jetzt;
            _b0 = b;
            tempo = 0;
            _start = jetzt;
            return;
        }
        const dt = (jetzt - _t0) / 1000;
        if (dt >= 0.5) {
            const neu = (b - _b0) / dt;
            tempo = tempo === 0 ? neu : tempo * 0.7 + neu * 0.3;
            _t0 = jetzt;
            _b0 = b;
        }
    }
    property real _start: 0
    readonly property string restText: {
        const s = stand;
        if (!s || !(s.gesamt > 0) || tempo <= 0 || Date.now() - _start < 2000)
            return "";
        const rest = Math.max(0, (s.gesamt - s.bytes) / tempo);
        const zeit = rest < 60 ? Sprache.t("noch %1 s", "%1 s left").arg(Math.max(1, Math.round(rest))) : rest < 3600 ? Sprache.t("noch etwa %1 Min.", "about %1 min left").arg(Math.round(rest / 60)) : Sprache.t("noch etwa %1 Std.", "about %1 h left").arg((rest / 3600).toLocaleString(Sprache.gebiet, "f", 1));
        return Pfad.groesse(tempo, Sprache.gebiet) + "/s  ·  " + zeit;
    }
    function _naechster() {
        if (jetzt !== null || warten.length === 0)
            return;
        jetzt = warten[0];
        warten = warten.slice(1);
        stand = null;
        _t0 = 0;
        tempo = 0;
        _konflikte = [];
        _probleme = [];
        _ergebnisse = [];
        spaeter.restart();
        ruf.rufe(["orchard-dateien", jetzt.befehl, "-"], Pfad.json(jetzt.auftrag));
    }

    visible: laeuft && _sichtbar
    height: 62
    color: Optik.dunkel ? "#24262c" : "#ffffff"
    radius: Math.min(16, Optik.rundung)
    border.width: 1
    border.color: Optik.linie

    // Was in einem Augenblick fertig ist, blinkt nicht erst auf.
    Timer {
        id: spaeter
        interval: 350
        onTriggered: wurzel._sichtbar = true
    }
    Ruf {
        id: ruf
        onZeile: o => {
            if (o.fortschritt) {
                wurzel.stand = o.fortschritt;
                wurzel.messe(o.fortschritt.bytes ?? 0);
            }
            else if (o.konflikt)
                wurzel._konflikte.push(o.konflikt);
            else if (o.problem)
                wurzel._probleme.push(Pfad.zeige(Pfad.name(o.problem.pfad)) + ": " + Sprache.t(o.problem.de, o.problem.en));
            else if (o.ergebnis)
                wurzel._ergebnisse.push(o.ergebnis);
            else if (o.hinweis)
                wurzel.meldung(Sprache.t(o.hinweis.de, o.hinweis.en), false);
        }
        onFertig: (code, meldung) => {
            const a = wurzel.jetzt, k = wurzel._konflikte, e = wurzel._ergebnisse, p = wurzel._probleme;
            spaeter.stop();
            wurzel._sichtbar = false;
            wurzel.jetzt = null;
            if (code !== 0) {
                const mehr = p.length > 4 ? "\n…" : "";
                wurzel.meldung([meldung || Sprache.t("Das hat nicht geklappt.", "That did not work."), ...p.slice(0, 4)].join("\n") + mehr, true);
            }
            a.danach?.(e, code === 0);
            wurzel.erledigt();
            if (k.length > 0)
                wurzel.konflikte(a, k);
            wurzel._naechster();
        }
    }

    Schrift {
        id: zeile
        anchors {
            left: parent.left
            right: halt.left
            top: parent.top
            leftMargin: 16
            rightMargin: 10
            topMargin: 9
        }
        text: (wurzel.jetzt?.text ?? "") + (wurzel.stand?.name ? "  ·  " + Pfad.zeige(wurzel.stand.name) : "") + (wurzel.warten.length > 0 ? "  ·  " + Sprache.t("%1 warten", "%1 waiting").arg(wurzel.warten.length) : "")
        elide: Text.ElideMiddle
    }
    Rectangle {
        anchors {
            left: zeile.left
            right: zeile.right
            bottom: parent.bottom
            bottomMargin: 14
        }
        height: 6
        radius: 3
        color: Optik.erhoben
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, wurzel.anteil))
            height: parent.height
            radius: 3
            color: Optik.akzent
        }
    }
    Schrift {
        anchors {
            right: zeile.right
            top: zeile.bottom
            topMargin: 1
        }
        visible: (wurzel.stand?.gesamt ?? 0) > 0
        leise: true
        groesse: Optik.klein - 1
        text: (wurzel.restText !== "" ? wurzel.restText + "  ·  " : "") + Pfad.groesse(wurzel.stand?.bytes ?? 0, Sprache.gebiet) + " / " + Pfad.groesse(wurzel.stand?.gesamt ?? 0, Sprache.gebiet)
    }
    Knopf {
        id: halt
        anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        symbol: "close"
        Accessible.name: Sprache.t("Abbrechen", "Cancel")
        onGedrueckt: ruf.abbrechen()
    }
}
